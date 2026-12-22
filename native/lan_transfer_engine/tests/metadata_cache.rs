#![cfg(windows)]

use anyhow::{Context, Result, ensure};
use base64::Engine as _;
use lan_transfer_engine::{
    model::{Config, GameInput},
    plan,
};
use std::fmt::Write as _;
use std::fs;
use std::path::{Path, PathBuf};
use windows_sys::Win32::Foundation::LocalFree;
use windows_sys::Win32::Security::Cryptography::{CRYPT_INTEGER_BLOB, CryptProtectData};

struct Fixture {
    root: PathBuf,
    base: PathBuf,
}

impl Fixture {
    fn new() -> Result<Self> {
        let repository = Path::new(env!("CARGO_MANIFEST_DIR"))
            .parent()
            .and_then(Path::parent)
            .context("Native crate has no repository root")?;
        let base = repository.join(".temp/lan-rust/metadata-cache");
        fs::create_dir_all(&base)?;
        let base = fs::canonicalize(base)?;
        let root = base.join(uuid::Uuid::new_v4().to_string());
        fs::create_dir(&root)?;
        Ok(Self { root, base })
    }
}

impl Drop for Fixture {
    fn drop(&mut self) {
        if self.root.starts_with(&self.base) && self.root != self.base {
            let _ = fs::remove_dir_all(&self.root);
        }
    }
}

fn protect_cache(plain: &[u8]) -> Result<Vec<u8>> {
    let entropy = b"FlSteamLua:key-cache";
    let input = CRYPT_INTEGER_BLOB {
        cbData: u32::try_from(plain.len())?,
        pbData: plain.as_ptr().cast_mut(),
    };
    let entropy = CRYPT_INTEGER_BLOB {
        cbData: entropy.len() as u32,
        pbData: entropy.as_ptr().cast_mut(),
    };
    let mut output = CRYPT_INTEGER_BLOB {
        cbData: 0,
        pbData: std::ptr::null_mut(),
    };
    let success = unsafe {
        CryptProtectData(
            &input,
            std::ptr::null(),
            &entropy,
            std::ptr::null(),
            std::ptr::null(),
            1,
            &mut output,
        )
    };
    ensure!(
        success != 0,
        "Cannot protect synthetic key cache: {}",
        std::io::Error::last_os_error()
    );
    let encrypted =
        unsafe { std::slice::from_raw_parts(output.pbData, output.cbData as usize).to_vec() };
    unsafe {
        LocalFree(output.pbData.cast());
    }
    Ok(encrypted)
}

#[test]
fn large_valid_subscription_cache_does_not_block_game_planning() -> Result<()> {
    let fixture = Fixture::new()?;
    let library = fixture.root.join("library");
    let install = library.join("steamapps/common/Fixture");
    let key_root = fixture.root.join("keys");
    let source = key_root.join("source");
    fs::create_dir_all(&install)?;
    fs::create_dir_all(&source)?;
    fs::write(install.join("payload.bin"), b"LAN")?;
    fs::write(
        library.join("steamapps/appmanifest_42.acf"),
        "\"AppState\" { \"appid\" \"42\" \"name\" \"Fixture\" \"installdir\" \"Fixture\" \"InstalledDepots\" { } }",
    )?;

    let mut plain = String::with_capacity(16 * 1024 * 1024);
    plain.push_str("{\"depotKeys\":{\"99\":\"");
    plain.push_str(&"0".repeat(64));
    plain.push_str("\"},\"appTokens\":{");
    for id in 1..=450_000_u32 {
        if id != 1 {
            plain.push(',');
        }
        write!(plain, "\"{id}\":\"{}\"", u64::MAX)?;
    }
    plain.push_str("}}");
    let protected = protect_cache(plain.as_bytes())?;
    drop(plain);
    let encoded = base64::engine::general_purpose::STANDARD.encode(&protected);
    drop(protected);
    ensure!(
        encoded.len() > 16 * 1024 * 1024,
        "Synthetic protected cache does not exercise the previous limit"
    );
    fs::write(source.join("keys.json.dpapi"), encoded)?;

    let draft = plan::build(
        &Config {
            key_cache_root: key_root.to_string_lossy().into_owned(),
            ..Config::default()
        },
        GameInput {
            app_id: 42,
            name: "Fixture".to_owned(),
            install_path: install.to_string_lossy().into_owned(),
            library_path: library.to_string_lossy().into_owned(),
            ..GameInput::default()
        },
    )
    .context("A valid large protected subscription cache prevented game planning")?;
    let summary = plan::summary(&draft);
    assert_eq!(summary.app_id, 42);
    assert_eq!(summary.optional_files.len(), 1);
    assert_eq!(summary.optional_files[0].relative_path, "payload.bin");
    assert_eq!(summary.optional_files[0].size, 3);
    assert_eq!(summary.optional_bytes, 3);
    assert_eq!(summary.selected_bytes, 0);
    Ok(())
}
