use crate::model::{
    Chunk, Config, FileChunkRef, FileSummary, GameInput, Plan, PlanFile, PlanSummary,
};
use aes::cipher::{BlockDecrypt, BlockDecryptMut, KeyInit, block_padding::Pkcs7};
use anyhow::{Context, Result, bail, ensure};
use base64::Engine as _;
use prost::Message;
use regex::Regex;
use sha1::{Digest, Sha1};
use sha2::Sha256;
use std::collections::{BTreeMap, HashMap, HashSet};
use std::fs::{self, File, Metadata};
use std::io::{Cursor, Read};
use std::path::{Path, PathBuf};
use std::time::UNIX_EPOCH;
use walkdir::WalkDir;

pub const FIXED_CHUNK_SIZE: u64 = 4 * 1024 * 1024;
pub const MAX_CHUNK_SIZE: u64 = 8 * 1024 * 1024;
const MAX_MANIFEST_SIZE: u64 = 128 * 1024 * 1024;
// The cache combines two downloads of at most 256 MiB before DPAPI and Base64.
const MAX_KEY_CACHE_SIZE: u64 = (2 * 256 * 1024 * 1024_u64 + 64 * 1024).div_ceil(3) * 4;
const PAYLOAD_MAGIC: u32 = 0x71f617d0;
const METADATA_MAGIC: u32 = 0x1f4812be;
const SIGNATURE_MAGIC: u32 = 0x1b81b817;
const END_MAGIC: u32 = 0x32c415ab;

pub fn build(config: &Config, game: GameInput) -> Result<Plan> {
    ensure!(
        game.app_id != 0 && !game.install_path.trim().is_empty(),
        "installed game and AppID are required"
    );
    let root = Path::new(&game.install_path);
    let root_meta = fs::symlink_metadata(root).context("inspect installed game")?;
    ensure!(
        root_meta.is_dir() && !linked(&root_meta),
        "game source must be an ordinary directory"
    );
    let install_dir = root
        .file_name()
        .and_then(|name| name.to_str())
        .context("game directory name must be UTF-8")?
        .to_owned();
    safe_name(&install_dir)?;
    let acf_path = Path::new(&game.library_path)
        .join("steamapps")
        .join(format!("appmanifest_{}.acf", game.app_id));
    let acf = read_optional_text(&acf_path, 8 * 1024 * 1024)?;
    let lua = if game.lua_path.is_empty() {
        String::new()
    } else {
        read_optional_text(Path::new(&game.lua_path), 8 * 1024 * 1024)?
    };
    let references = manifest_references(&acf, &lua)?;
    let keys = load_depot_keys(&config.key_cache_root)?;
    let mut manifests = Vec::new();
    let mut warnings = Vec::new();
    for (depot, gid) in references {
        let name = format!("{depot}_{gid}.manifest");
        let candidates = [
            Path::new(&game.library_path)
                .join("steamapps")
                .join("depotcache")
                .join(&name),
            Path::new(&config.steam_path).join("depotcache").join(&name),
        ];
        let source = candidates.iter().find(|path| path.is_file());
        let Some(source) = source else {
            warnings.push(format!("Missing depot manifest {depot}_{gid}."));
            continue;
        };
        let bytes = read_bounded(source, MAX_MANIFEST_SIZE)?;
        let mut manifest = parse_manifest(&bytes, keys.get(&depot).map(Vec::as_slice))
            .with_context(|| format!("read depot manifest {depot}_{gid}"))?;
        ensure!(
            manifest.metadata.depot_id == depot && manifest.metadata.manifest_gid == gid,
            "depot manifest identity does not match its filename"
        );
        manifest.source_path = source.to_path_buf();
        manifests.push(manifest);
    }
    let mut official = BTreeMap::new();
    let mut encrypted = 0;
    for manifest in &manifests {
        if manifest.metadata.filenames_encrypted {
            encrypted += 1;
            continue;
        }
        for file in &manifest.payload.files {
            if file.flags & (64 | 256) != 0 {
                continue;
            }
            let relative = safe_relative_path(&file.file_name)?;
            official.insert(relative.to_lowercase(), file);
        }
    }
    let mut files = Vec::new();
    let mut chunks = Vec::new();
    let mut chunk_index = HashMap::new();
    let mut seen_official = HashSet::new();
    let mut paths = Vec::new();
    for entry in WalkDir::new(root).follow_links(false) {
        let entry = entry.context("enumerate game source")?;
        let metadata = fs::symlink_metadata(entry.path())?;
        ensure!(
            !linked(&metadata),
            "linked game content is not supported: {}",
            entry.path().display()
        );
        if metadata.is_dir() {
            continue;
        }
        ensure!(metadata.is_file(), "unsupported game source file");
        paths.push(entry.into_path());
        ensure!(paths.len() <= 2_000_000, "game contains too many files");
    }
    paths.sort_by_key(|path| path.to_string_lossy().to_lowercase());
    for source in paths {
        let relative = source
            .strip_prefix(root)?
            .to_str()
            .context("game filenames must be UTF-8")?
            .replace('\\', "/");
        let relative = safe_relative_path(&relative)?;
        let metadata = fs::metadata(&source)?;
        let mut file = PlanFile {
            id: file_id(&relative),
            relative_path: relative.clone(),
            size: metadata.len(),
            source_modified: modified(&metadata)?,
            source_path: source,
            ..PlanFile::default()
        };
        if let Some(manifest_file) = official.get(&relative.to_lowercase()) {
            seen_official.insert(relative.to_lowercase());
            file.selected = true;
            file.expected_size = manifest_file.size;
            if file.size == manifest_file.size {
                file.category = "official".to_owned();
                file.sha1 = hex::encode(&manifest_file.sha);
                file.source_unverified = true;
                append_manifest_chunks(&mut file, manifest_file, &mut chunks, &mut chunk_index)?;
            } else {
                file.category = "patched".to_owned();
                file.hash_pending = true;
                file.patch_reason = "size".to_owned();
            }
        } else {
            file.category = "extra".to_owned();
            file.hash_pending = true;
        }
        files.push(file);
    }
    for relative in official.keys() {
        ensure!(
            seen_official.contains(relative),
            "official source file is missing: {relative}"
        );
    }
    for manifest in &manifests {
        let source = &manifest.source_path;
        let metadata = fs::metadata(source)?;
        let relative = format!(
            "depotcache/{}",
            source
                .file_name()
                .and_then(|name| name.to_str())
                .context("manifest filename must be UTF-8")?
        );
        let file = PlanFile {
            id: format!(
                "manifest-{}",
                &hex::encode(Sha256::digest(format!(
                    "{}_{}",
                    manifest.metadata.depot_id, manifest.metadata.manifest_gid
                )))[..16]
            ),
            relative_path: relative,
            size: metadata.len(),
            category: "depotManifest".to_owned(),
            selected: true,
            source_modified: modified(&metadata)?,
            source_path: source.clone(),
            ..PlanFile::default()
        };
        let (file, local_chunks) = prepare_file(file, &[], &|| false)?;
        append_prepared(
            file,
            &local_chunks,
            &mut files,
            &mut chunks,
            &mut chunk_index,
        )?;
    }
    if acf.is_empty() {
        warnings.push("Source app manifest is unavailable.".to_owned());
    }
    if manifests.is_empty() {
        warnings.push(
            "No local depot manifests were found; only local files are available.".to_owned(),
        );
    }
    if encrypted > 0 {
        warnings.push(format!(
            "{encrypted} depot manifests could not be decrypted."
        ));
    }
    let mut plan = Plan {
        app_id: game.app_id,
        game_name: game.name,
        install_dir,
        cover_url: game.cover_url,
        source_app_manifest: acf,
        lua_enabled: game.lua_enabled && !lua.is_empty(),
        lua_content: lua,
        manifest_available: !manifests.is_empty() && encrypted == 0,
        total_candidate_bytes: files.iter().map(|file| file.size).sum(),
        files,
        chunks,
        warnings,
        created_at: std::time::SystemTime::now()
            .duration_since(UNIX_EPOCH)?
            .as_secs() as i64,
        ..Plan::default()
    };
    plan.id = plan_id(&plan)?;
    validate_draft(&plan)?;
    Ok(plan)
}

pub fn summary(plan: &Plan) -> PlanSummary {
    let mut summary = PlanSummary {
        id: plan.id.clone(),
        app_id: plan.app_id,
        game_name: plan.game_name.clone(),
        install_dir: plan.install_dir.clone(),
        cover_url: plan.cover_url.clone(),
        lua_enabled: plan.lua_enabled,
        lua_available: !plan.lua_content.is_empty(),
        manifest_available: plan.manifest_available,
        chunk_count: plan.chunks.len() as u32,
        warnings: plan.warnings.clone(),
        ..PlanSummary::default()
    };
    for file in &plan.files {
        match file.category.as_str() {
            "official" => {
                summary.official_files += 1;
                summary.official_bytes += file.size;
                summary.selected_bytes += file.size;
            }
            "patched" => {
                summary.patched_bytes += file.size;
                summary.selected_bytes += file.size;
                summary.patched_files.push(file_summary(file));
            }
            "depotManifest" => {
                summary.manifest_files += 1;
                summary.manifest_bytes += file.size;
                summary.selected_bytes += file.size;
            }
            "extra" => {
                summary.optional_bytes += file.size;
                summary.optional_files.push(file_summary(file));
            }
            _ => {}
        }
    }
    summary
}

pub fn file_summary(file: &PlanFile) -> FileSummary {
    FileSummary {
        id: file.id.clone(),
        relative_path: file.relative_path.clone(),
        size: file.size,
        category: file.category.clone(),
        expected_size: file.expected_size,
        actual_size: file.size,
        reason: file.patch_reason.clone(),
    }
}

pub fn select(plan: &Plan, optional_ids: &[String]) -> Result<Plan> {
    let optional = optional_ids.iter().collect::<HashSet<_>>();
    let available = plan
        .files
        .iter()
        .filter(|file| file.category == "extra")
        .map(|file| &file.id)
        .collect::<HashSet<_>>();
    ensure!(
        optional.iter().all(|id| available.contains(id)),
        "unknown optional transfer file"
    );
    let mut result = plan.clone();
    result.files.clear();
    result.chunks.clear();
    let mut index = HashMap::new();
    for original in &plan.files {
        let mut file = original.clone();
        file.selected = match file.category.as_str() {
            "official" | "patched" | "depotManifest" => true,
            "extra" => optional.contains(&file.id),
            _ => false,
        };
        if file.selected {
            append_prepared(
                file,
                &plan.chunks,
                &mut result.files,
                &mut result.chunks,
                &mut index,
            )?;
        }
    }
    ensure!(
        !result.files.is_empty(),
        "select at least one file to transfer"
    );
    result.id = plan_id(&result)?;
    Ok(result)
}

pub fn prepare(plan: &Plan, cancelled: impl Fn() -> bool, progress: impl Fn(&str)) -> Result<Plan> {
    let mut result = plan.clone();
    result.files.clear();
    result.chunks.clear();
    let mut index = HashMap::new();
    for original in &plan.files {
        ensure!(!cancelled(), "transfer preparation cancelled");
        progress(&original.relative_path);
        let (file, local_chunks) = prepare_file(original.clone(), &plan.chunks, &cancelled)?;
        append_prepared(
            file,
            &local_chunks,
            &mut result.files,
            &mut result.chunks,
            &mut index,
        )?;
    }
    result.id = plan_id(&result)?;
    validate_wire(&result)?;
    Ok(result)
}

fn prepare_file(
    mut file: PlanFile,
    previous_chunks: &[Chunk],
    cancelled: &impl Fn() -> bool,
) -> Result<(PlanFile, Vec<Chunk>)> {
    ensure!(!cancelled(), "transfer preparation cancelled");
    ensure!(
        !file.source_path.as_os_str().is_empty(),
        "source file is required"
    );
    let metadata = fs::symlink_metadata(&file.source_path).context("inspect transfer source")?;
    ensure!(
        metadata.is_file() && !linked(&metadata),
        "transfer source must be an ordinary file"
    );
    if file.source_modified != 0 {
        ensure!(
            modified(&metadata)? == file.source_modified && metadata.len() == file.size,
            "source file changed after transfer planning: {}",
            file.relative_path
        );
    }
    let expected_sha = file.sha1.clone();
    let expected_refs = file.chunks.clone();
    let mut source = File::open(&file.source_path)
        .with_context(|| format!("open source file {}", file.relative_path))?;
    file.size = metadata.len();
    file.source_modified = modified(&metadata)?;
    let mut whole1 = Sha1::new();
    let mut whole256 = Sha256::new();
    let mut buffer = vec![0; FIXED_CHUNK_SIZE.min(file.size) as usize];
    let mut fixed_chunks = Vec::new();
    let mut fixed_refs = Vec::new();
    let mut offset = 0;
    while offset < file.size {
        ensure!(!cancelled(), "transfer preparation cancelled");
        let length = FIXED_CHUNK_SIZE.min(file.size - offset);
        let data = &mut buffer[..length as usize];
        source
            .read_exact(data)
            .with_context(|| format!("read source file {}", file.relative_path))?;
        whole1.update(&*data);
        whole256.update(&*data);
        let sha = hex::encode(Sha1::digest(&*data));
        fixed_refs.push(FileChunkRef {
            chunk_index: fixed_chunks.len() as u32,
            offset,
            size: length,
        });
        fixed_chunks.push(Chunk {
            id: format!("f-{sha}"),
            size: length,
            sha1: sha,
            crc: crc32fast::hash(data),
        });
        offset += length;
    }
    let after = source.metadata()?;
    ensure!(
        after.len() == metadata.len() && modified(&after)? == modified(&metadata)?,
        "source file changed while preparing: {}",
        file.relative_path
    );
    file.sha1 = hex::encode(whole1.finalize());
    file.sha256 = hex::encode(whole256.finalize());
    file.hash_pending = false;
    let retain_manifest =
        file.category == "official" && file.source_unverified && file.sha1 == expected_sha;
    if file.category == "official" && file.source_unverified && file.sha1 != expected_sha {
        file.category = "patched".to_owned();
        file.patch_reason = "checksum".to_owned();
    }
    file.source_unverified = false;
    if retain_manifest {
        let mut chunks = Vec::with_capacity(expected_refs.len());
        file.chunks.clear();
        for mut reference in expected_refs {
            let mut chunk = previous_chunks[reference.chunk_index as usize].clone();
            chunk.id = format!("m-{}", chunk.sha1);
            reference.chunk_index = chunks.len() as u32;
            chunks.push(chunk);
            file.chunks.push(reference);
        }
        Ok((file, chunks))
    } else {
        file.chunks = fixed_refs;
        Ok((file, fixed_chunks))
    }
}

fn append_prepared(
    mut file: PlanFile,
    local: &[Chunk],
    files: &mut Vec<PlanFile>,
    chunks: &mut Vec<Chunk>,
    index: &mut HashMap<String, u32>,
) -> Result<()> {
    for reference in &mut file.chunks {
        let chunk = &local[reference.chunk_index as usize];
        let mapped = if let Some(existing) = index.get(&chunk.id) {
            *existing
        } else {
            let mapped = u32::try_from(chunks.len())?;
            index.insert(chunk.id.clone(), mapped);
            chunks.push(chunk.clone());
            mapped
        };
        reference.chunk_index = mapped;
    }
    files.push(file);
    Ok(())
}

fn append_manifest_chunks(
    file: &mut PlanFile,
    manifest: &ManifestFile,
    chunks: &mut Vec<Chunk>,
    index: &mut HashMap<String, u32>,
) -> Result<()> {
    ensure!(manifest.sha.len() == 20, "invalid depot file checksum");
    let mut ordered = manifest
        .chunks
        .iter()
        .filter(|chunk| chunk.original_size != 0)
        .collect::<Vec<_>>();
    ordered.sort_by_key(|chunk| chunk.offset);
    let mut end = 0;
    for chunk in ordered {
        ensure!(
            chunk.offset == end
                && u64::from(chunk.original_size) <= manifest.size.saturating_sub(end)
                && u64::from(chunk.original_size) <= MAX_CHUNK_SIZE
                && chunk.sha.len() == 20,
            "invalid depot chunk coverage: {}",
            file.relative_path
        );
        let sha = hex::encode(&chunk.sha);
        let id = format!("m-{sha}-{}-{}", file.id, chunk.offset);
        let mapped = u32::try_from(chunks.len())?;
        index.insert(id.clone(), mapped);
        chunks.push(Chunk {
            id,
            size: chunk.original_size.into(),
            sha1: sha,
            crc: chunk.crc,
        });
        file.chunks.push(FileChunkRef {
            chunk_index: mapped,
            offset: chunk.offset,
            size: chunk.original_size.into(),
        });
        end += u64::from(chunk.original_size);
    }
    ensure!(
        end == manifest.size,
        "depot chunks do not cover source file: {}",
        file.relative_path
    );
    Ok(())
}

pub fn validate_wire(plan: &Plan) -> Result<()> {
    validate_common(plan)?;
    let mut chunk_ids = HashSet::new();
    for chunk in &plan.chunks {
        safe_name(&chunk.id)?;
        ensure!(
            chunk_ids.insert(&chunk.id)
                && chunk.size > 0
                && chunk.size <= MAX_CHUNK_SIZE
                && valid_digest(&chunk.sha1, 20),
            "invalid transfer chunk"
        );
    }
    let mut used = vec![false; plan.chunks.len()];
    for file in &plan.files {
        ensure!(
            file.selected
                && !file.hash_pending
                && !file.source_unverified
                && valid_digest(&file.sha1, 20)
                && valid_digest(&file.sha256, 32),
            "invalid or unprepared transfer file"
        );
        let mut refs = file.chunks.iter().collect::<Vec<_>>();
        refs.sort_by_key(|reference| reference.offset);
        let mut end = 0;
        for reference in refs {
            let chunk = plan
                .chunks
                .get(reference.chunk_index as usize)
                .context("invalid transfer chunk reference")?;
            ensure!(
                reference.offset == end
                    && reference.size > 0
                    && reference.size <= file.size.saturating_sub(end)
                    && reference.size == chunk.size,
                "invalid transfer chunk coverage"
            );
            end += reference.size;
            used[reference.chunk_index as usize] = true;
        }
        ensure!(end == file.size, "transfer chunks do not cover file");
    }
    ensure!(
        used.iter().all(|value| *value),
        "transfer plan contains an unreferenced chunk"
    );
    ensure!(
        plan.id == plan_id(plan)?,
        "transfer plan content ID does not match metadata"
    );
    if !plan.source_app_manifest.is_empty() {
        let root = parse_vdf(&plan.source_app_manifest)?;
        let state = object(&root, "appstate").unwrap_or(&root);
        ensure!(
            text(state, "appid").parse::<u32>()? == plan.app_id,
            "source app manifest AppID mismatch"
        );
    }
    Ok(())
}

fn validate_draft(plan: &Plan) -> Result<()> {
    validate_common(plan)?;
    for file in &plan.files {
        if file.hash_pending {
            ensure!(
                file.chunks.is_empty()
                    && file.sha1.is_empty()
                    && file.sha256.is_empty()
                    && matches!(file.category.as_str(), "extra" | "patched"),
                "invalid pending draft file"
            );
        } else if file.source_unverified {
            ensure!(
                file.category == "official" && valid_digest(&file.sha1, 20),
                "invalid unverified official file"
            );
        }
    }
    Ok(())
}

fn validate_common(plan: &Plan) -> Result<()> {
    ensure!(
        plan.app_id != 0
            && !plan.files.is_empty()
            && plan.files.len() <= 2_000_000
            && plan.chunks.len() <= 10_000_000,
        "invalid transfer plan"
    );
    safe_name(&plan.id)?;
    safe_name(&plan.install_dir)?;
    ensure!(
        plan.source_app_manifest.len() <= 8 * 1024 * 1024
            && plan.lua_content.len() <= 8 * 1024 * 1024,
        "transfer metadata exceeds limit"
    );
    let mut ids = HashSet::new();
    let mut paths = HashSet::new();
    let mut total = 0_u64;
    for file in &plan.files {
        safe_name(&file.id)?;
        ensure!(ids.insert(&file.id), "duplicate transfer file ID");
        let relative = safe_relative_path(&file.relative_path)?;
        ensure!(
            relative == file.relative_path,
            "transfer paths must use forward slashes"
        );
        ensure!(
            matches!(
                file.category.as_str(),
                "official" | "patched" | "extra" | "depotManifest"
            ),
            "invalid transfer file category"
        );
        let key = if file.category == "depotManifest" {
            ensure!(
                relative.starts_with("depotcache/")
                    && relative.matches('/').count() == 1
                    && relative.ends_with(".manifest"),
                "invalid depot manifest destination"
            );
            format!("depot/{relative}")
        } else {
            format!("game/{relative}")
        };
        ensure!(
            paths.insert(key.to_lowercase()),
            "duplicate transfer destination"
        );
        total = total
            .checked_add(file.size)
            .context("transfer size overflow")?;
    }
    Ok(())
}

pub fn safe_relative_path(value: &str) -> Result<String> {
    let value = value.replace('\\', "/");
    ensure!(
        !value.is_empty() && !value.starts_with('/') && value.len() <= 32_000,
        "unsafe transfer path"
    );
    for component in value.split('/') {
        ensure!(
            !component.is_empty()
                && component != "."
                && component != ".."
                && !component.ends_with(['.', ' '])
                && !component
                    .chars()
                    .any(|c| c.is_control() || "<>:\"|?*".contains(c)),
            "unsafe transfer path"
        );
        let base = component
            .split('.')
            .next()
            .unwrap_or_default()
            .to_uppercase();
        let suffix = base
            .strip_prefix("COM")
            .or_else(|| base.strip_prefix("LPT"));
        let device = matches!(
            base.as_str(),
            "CON" | "PRN" | "AUX" | "NUL" | "CONIN$" | "CONOUT$"
        ) || suffix.is_some_and(|suffix| {
            matches!(
                suffix,
                "1" | "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" | "¹" | "²" | "³"
            )
        });
        ensure!(!device, "reserved Windows transfer path");
    }
    Ok(value)
}

pub fn safe_name(value: &str) -> Result<()> {
    let relative = safe_relative_path(value)?;
    ensure!(!relative.contains('/'), "invalid transfer directory name");
    Ok(())
}

pub fn hash_file(path: &Path) -> Result<(String, String)> {
    let mut source = File::open(path)?;
    let mut h1 = Sha1::new();
    let mut h256 = Sha256::new();
    let mut buffer = vec![0; 1024 * 1024];
    loop {
        let length = source.read(&mut buffer)?;
        if length == 0 {
            break;
        }
        h1.update(&buffer[..length]);
        h256.update(&buffer[..length]);
    }
    Ok((hex::encode(h1.finalize()), hex::encode(h256.finalize())))
}

pub fn plan_id(plan: &Plan) -> Result<String> {
    let mut identity = plan.clone();
    identity.id.clear();
    identity.created_at = 0;
    Ok(hex::encode(Sha256::digest(serde_json::to_vec(&identity)?)))
}

fn file_id(relative: &str) -> String {
    hex::encode(Sha256::digest(relative))[..24].to_owned()
}
fn valid_digest(value: &str, size: usize) -> bool {
    value.len() == size * 2
        && value
            .bytes()
            .all(|byte| byte.is_ascii_hexdigit() && !byte.is_ascii_uppercase())
}
fn modified(metadata: &Metadata) -> Result<i64> {
    Ok(i64::try_from(
        metadata.modified()?.duration_since(UNIX_EPOCH)?.as_millis(),
    )?)
}

fn linked(metadata: &Metadata) -> bool {
    #[cfg(windows)]
    {
        use std::os::windows::fs::MetadataExt;
        metadata.file_attributes() & 0x400 != 0
    }
    #[cfg(not(windows))]
    {
        metadata.file_type().is_symlink()
    }
}

fn read_bounded(path: &Path, limit: u64) -> Result<Vec<u8>> {
    let metadata = fs::symlink_metadata(path)?;
    let name = path.file_name().unwrap_or_default().to_string_lossy();
    ensure!(
        metadata.is_file(),
        "transfer metadata file '{name}' is not a regular file"
    );
    ensure!(
        !linked(&metadata),
        "transfer metadata file '{name}' is a linked file"
    );
    ensure!(
        metadata.len() <= limit,
        "transfer metadata file '{name}' is {} bytes; the limit is {limit} bytes",
        metadata.len()
    );
    let mut bytes = Vec::new();
    File::open(path)?.take(limit + 1).read_to_end(&mut bytes)?;
    ensure!(
        bytes.len() as u64 <= limit,
        "transfer metadata file '{name}' exceeds the {limit}-byte limit while reading"
    );
    Ok(bytes)
}

fn read_optional_text(path: &Path, limit: u64) -> Result<String> {
    match fs::symlink_metadata(path) {
        Ok(_) => Ok(String::from_utf8(read_bounded(path, limit)?)
            .context("transfer metadata must be UTF-8")?),
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => Ok(String::new()),
        Err(error) => Err(error.into()),
    }
}

#[derive(Clone, PartialEq, Message)]
struct ManifestPayload {
    #[prost(message, repeated, tag = "1")]
    files: Vec<ManifestFile>,
}

#[derive(Clone, PartialEq, Message)]
struct ManifestFile {
    #[prost(string, tag = "1")]
    file_name: String,
    #[prost(uint64, tag = "2")]
    size: u64,
    #[prost(uint32, tag = "3")]
    flags: u32,
    #[prost(bytes = "vec", tag = "4")]
    file_name_sha: Vec<u8>,
    #[prost(bytes = "vec", tag = "5")]
    sha: Vec<u8>,
    #[prost(message, repeated, tag = "6")]
    chunks: Vec<ManifestChunk>,
    #[prost(string, tag = "7")]
    link_target: String,
}

#[derive(Clone, PartialEq, Message)]
struct ManifestChunk {
    #[prost(bytes = "vec", tag = "1")]
    sha: Vec<u8>,
    #[prost(fixed32, tag = "2")]
    crc: u32,
    #[prost(uint64, tag = "3")]
    offset: u64,
    #[prost(uint32, tag = "4")]
    original_size: u32,
    #[prost(uint32, tag = "5")]
    compressed_size: u32,
}

#[derive(Clone, PartialEq, Message)]
struct ManifestMetadata {
    #[prost(uint32, tag = "1")]
    depot_id: u32,
    #[prost(uint64, tag = "2")]
    manifest_gid: u64,
    #[prost(uint64, tag = "3")]
    creation_time: u64,
    #[prost(bool, tag = "4")]
    filenames_encrypted: bool,
    #[prost(uint64, tag = "5")]
    original_size: u64,
    #[prost(uint64, tag = "6")]
    compressed_size: u64,
    #[prost(uint32, tag = "8")]
    encrypted_crc: u32,
}

struct Manifest {
    payload: ManifestPayload,
    metadata: ManifestMetadata,
    source_path: PathBuf,
}

fn parse_manifest(input: &[u8], key: Option<&[u8]>) -> Result<Manifest> {
    ensure!(
        input.len() as u64 <= MAX_MANIFEST_SIZE,
        "depot manifest exceeds 128 MiB"
    );
    let extracted;
    let data = if input.starts_with(b"PK") {
        let mut zip = zip::ZipArchive::new(Cursor::new(input)).context("read manifest ZIP")?;
        let mut index = None;
        for current in 0..zip.len() {
            if !zip.by_index(current)?.is_dir() {
                ensure!(index.is_none(), "manifest ZIP contains multiple files");
                index = Some(current);
            }
        }
        let mut entry = zip.by_index(index.context("manifest ZIP is empty")?)?;
        ensure!(
            entry.size() <= MAX_MANIFEST_SIZE,
            "manifest ZIP entry exceeds limit"
        );
        let mut bytes = Vec::new();
        (&mut entry)
            .take(MAX_MANIFEST_SIZE + 1)
            .read_to_end(&mut bytes)?;
        ensure!(
            bytes.len() as u64 <= MAX_MANIFEST_SIZE,
            "manifest ZIP entry exceeds limit"
        );
        extracted = bytes;
        extracted.as_slice()
    } else {
        input
    };
    let mut cursor = 0;
    let mut payload = None;
    let mut metadata = None;
    let mut signature = false;
    let mut ended = false;
    while cursor < data.len() {
        let marker = read_u32(data, &mut cursor)?;
        if marker == END_MAGIC {
            ended = true;
            break;
        }
        let size = read_u32(data, &mut cursor)? as usize;
        ensure!(size <= data.len() - cursor, "truncated manifest section");
        let section = &data[cursor..cursor + size];
        cursor += size;
        match marker {
            PAYLOAD_MAGIC => {
                ensure!(payload.is_none(), "duplicate manifest payload");
                payload = Some(ManifestPayload::decode(section)?);
            }
            METADATA_MAGIC => {
                ensure!(metadata.is_none(), "duplicate manifest metadata");
                metadata = Some(ManifestMetadata::decode(section)?);
            }
            SIGNATURE_MAGIC => {
                ensure!(!signature, "duplicate manifest signature");
                signature = true;
            }
            _ => bail!("unsupported manifest marker"),
        }
    }
    ensure!(
        ended && signature && cursor == data.len(),
        "incomplete depot manifest"
    );
    let mut manifest = Manifest {
        payload: payload.context("missing manifest payload")?,
        metadata: metadata.context("missing manifest metadata")?,
        source_path: PathBuf::new(),
    };
    ensure!(
        manifest.payload.files.len() <= 2_000_000,
        "depot manifest contains too many files"
    );
    if manifest.metadata.filenames_encrypted
        && let Some(key) = key
    {
        ensure!(key.len() == 32, "depot key must be 32 bytes");
        for file in &mut manifest.payload.files {
            file.file_name = decrypt_name(&file.file_name, key)?;
            if !file.link_target.is_empty() {
                file.link_target = decrypt_name(&file.link_target, key)?;
            }
        }
        manifest.metadata.filenames_encrypted = false;
    }
    Ok(manifest)
}

fn read_u32(data: &[u8], offset: &mut usize) -> Result<u32> {
    ensure!(data.len() - *offset >= 4, "truncated manifest marker");
    let value = u32::from_le_bytes(data[*offset..*offset + 4].try_into()?);
    *offset += 4;
    Ok(value)
}

fn decrypt_name(encoded: &str, key: &[u8]) -> Result<String> {
    let encrypted = base64::engine::general_purpose::STANDARD.decode(encoded)?;
    ensure!(
        encrypted.len() >= 32 && encrypted.len() % 16 == 0,
        "invalid encrypted manifest filename"
    );
    let cipher =
        aes::Aes256::new_from_slice(key).map_err(|_| anyhow::anyhow!("invalid depot key"))?;
    let mut iv = aes::cipher::Block::<aes::Aes256>::default();
    iv.copy_from_slice(&encrypted[..16]);
    cipher.decrypt_block(&mut iv);
    let mut data = encrypted[16..].to_vec();
    let decryptor =
        <cbc::Decryptor<aes::Aes256> as aes::cipher::KeyIvInit>::new_from_slices(key, &iv)
            .map_err(|_| anyhow::anyhow!("invalid manifest cipher"))?;
    let plaintext = decryptor
        .decrypt_padded_mut::<Pkcs7>(&mut data)
        .map_err(|_| anyhow::anyhow!("invalid encrypted manifest filename padding"))?;
    let plaintext = plaintext.strip_suffix(&[0]).unwrap_or(plaintext);
    Ok(std::str::from_utf8(plaintext)?.replace('\\', "/"))
}

fn load_depot_keys(root: &str) -> Result<HashMap<u32, Vec<u8>>> {
    let mut result = HashMap::new();
    if root.trim().is_empty() || !Path::new(root).exists() {
        return Ok(result);
    }
    #[derive(serde::Deserialize)]
    #[serde(rename_all = "camelCase")]
    struct Keys {
        depot_keys: HashMap<String, String>,
    }
    for entry in WalkDir::new(root).follow_links(false) {
        let entry = entry?;
        if !entry.file_type().is_file() || entry.file_name() != "keys.json.dpapi" {
            continue;
        }
        let encrypted = {
            let encoded = read_bounded(entry.path(), MAX_KEY_CACHE_SIZE)?;
            base64::engine::general_purpose::STANDARD
                .decode(std::str::from_utf8(&encoded)?.trim())?
        };
        let bytes = unprotect(&encrypted)?;
        drop(encrypted);
        let keys: Keys =
            serde_json::from_slice(&bytes).context("invalid decrypted depot key cache")?;
        for (id, value) in keys.depot_keys {
            let id = id.parse::<u32>()?;
            let bytes = hex::decode(value)?;
            ensure!(id != 0 && bytes.len() == 32, "invalid cached depot key");
            result.insert(id, bytes);
        }
    }
    Ok(result)
}

#[cfg(windows)]
fn unprotect(encrypted: &[u8]) -> Result<Vec<u8>> {
    use windows_sys::Win32::Foundation::LocalFree;
    use windows_sys::Win32::Security::Cryptography::{CRYPT_INTEGER_BLOB, CryptUnprotectData};
    ensure!(!encrypted.is_empty(), "empty DPAPI payload");
    let entropy = b"FlSteamLua:key-cache";
    let input = CRYPT_INTEGER_BLOB {
        cbData: u32::try_from(encrypted.len())?,
        pbData: encrypted.as_ptr().cast_mut(),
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
        CryptUnprotectData(
            &input,
            std::ptr::null_mut(),
            &entropy,
            std::ptr::null(),
            std::ptr::null(),
            1,
            &mut output,
        )
    };
    ensure!(
        success != 0,
        "DPAPI depot key decrypt failed: {}",
        std::io::Error::last_os_error()
    );
    let bytes = if output.cbData == 0 {
        Vec::new()
    } else {
        unsafe { std::slice::from_raw_parts(output.pbData, output.cbData as usize).to_vec() }
    };
    unsafe {
        LocalFree(output.pbData.cast());
    }
    Ok(bytes)
}

#[cfg(not(windows))]
fn unprotect(_encrypted: &[u8]) -> Result<Vec<u8>> {
    bail!("DPAPI depot key cache requires Windows")
}

pub type Vdf = BTreeMap<String, VdfValue>;

#[derive(Clone, Debug, PartialEq)]
pub enum VdfValue {
    Text(String),
    Object(Vdf),
}

pub fn parse_vdf(input: &str) -> Result<Vdf> {
    ensure!(input.len() <= 8 * 1024 * 1024, "VDF exceeds limit");
    let mut parser = VdfParser {
        chars: input.trim_start_matches('\u{feff}').chars().collect(),
        offset: 0,
    };
    parser.space();
    let root = if parser.consume('{') {
        parser.object(0)?
    } else {
        parser.root()?
    };
    parser.space();
    ensure!(
        parser.offset == parser.chars.len() && !root.is_empty(),
        "invalid trailing or empty VDF data"
    );
    Ok(root)
}

pub fn object<'a>(root: &'a Vdf, key: &str) -> Option<&'a Vdf> {
    match root.get(&key.to_lowercase()) {
        Some(VdfValue::Object(value)) => Some(value),
        _ => None,
    }
}

pub fn text<'a>(root: &'a Vdf, key: &str) -> &'a str {
    match root.get(&key.to_lowercase()) {
        Some(VdfValue::Text(value)) => value,
        _ => "",
    }
}

pub fn stringify_vdf(root: &Vdf) -> String {
    fn escaped(value: &str) -> String {
        value.replace('\\', "\\\\").replace('"', "\\\"")
    }
    fn write(root: &Vdf, depth: usize, output: &mut String) {
        for (key, value) in root {
            let indent = "\t".repeat(depth);
            match value {
                VdfValue::Text(text) => output.push_str(&format!(
                    "{indent}\"{}\"\t\t\"{}\"\n",
                    escaped(key),
                    escaped(text)
                )),
                VdfValue::Object(value) => {
                    output.push_str(&format!("{indent}\"{}\"\n{indent}{{\n", escaped(key)));
                    write(value, depth + 1, output);
                    output.push_str(&format!("{indent}}}\n"));
                }
            }
        }
    }
    let mut result = String::new();
    write(root, 0, &mut result);
    result
}

struct VdfParser {
    chars: Vec<char>,
    offset: usize,
}

impl VdfParser {
    fn root(&mut self) -> Result<Vdf> {
        let mut root = Vdf::new();
        while self.offset < self.chars.len() {
            self.space();
            if self.offset == self.chars.len() {
                break;
            }
            let key = self.token()?.to_lowercase();
            self.space();
            ensure!(self.consume('{'), "VDF root value must be an object");
            ensure!(
                root.insert(key, VdfValue::Object(self.object(0)?))
                    .is_none(),
                "duplicate VDF root key"
            );
        }
        Ok(root)
    }

    fn object(&mut self, depth: usize) -> Result<Vdf> {
        ensure!(depth <= 64, "VDF nesting exceeds limit");
        let mut object = Vdf::new();
        loop {
            self.space();
            if self.consume('}') {
                return Ok(object);
            }
            ensure!(self.offset < self.chars.len(), "unterminated VDF object");
            let key = self.token()?.to_lowercase();
            self.space();
            let value = if self.consume('{') {
                VdfValue::Object(self.object(depth + 1)?)
            } else {
                VdfValue::Text(self.token()?)
            };
            ensure!(object.insert(key, value).is_none(), "duplicate VDF key");
        }
    }

    fn token(&mut self) -> Result<String> {
        self.space();
        ensure!(self.offset < self.chars.len(), "unexpected end of VDF");
        let mut value = String::new();
        if self.consume('"') {
            while self.offset < self.chars.len() {
                let character = self.chars[self.offset];
                self.offset += 1;
                if character == '"' {
                    return Ok(value);
                }
                if character == '\\' {
                    ensure!(self.offset < self.chars.len(), "truncated VDF escape");
                    let next = self.chars[self.offset];
                    self.offset += 1;
                    value.push(match next {
                        'n' => '\n',
                        't' => '\t',
                        other => other,
                    });
                } else {
                    value.push(character);
                }
            }
            bail!("unterminated VDF string");
        }
        while self.offset < self.chars.len() {
            let character = self.chars[self.offset];
            if character.is_whitespace() || character == '{' || character == '}' {
                break;
            }
            value.push(character);
            self.offset += 1;
        }
        ensure!(!value.is_empty(), "empty VDF token");
        Ok(value)
    }

    fn space(&mut self) {
        while self.offset < self.chars.len() {
            if self.chars[self.offset].is_whitespace() {
                self.offset += 1;
                continue;
            }
            if self.chars[self.offset] == '/' && self.chars.get(self.offset + 1) == Some(&'/') {
                self.offset += 2;
                while self.offset < self.chars.len() && self.chars[self.offset] != '\n' {
                    self.offset += 1;
                }
                continue;
            }
            break;
        }
    }

    fn consume(&mut self, character: char) -> bool {
        if self.chars.get(self.offset) == Some(&character) {
            self.offset += 1;
            true
        } else {
            false
        }
    }
}

fn manifest_references(acf: &str, lua: &str) -> Result<BTreeMap<u32, u64>> {
    let mut references = BTreeMap::new();
    if !acf.trim().is_empty() {
        let root = parse_vdf(acf)?;
        let state = object(&root, "appstate").unwrap_or(&root);
        for key in ["installeddepots", "mounteddepots"] {
            if let Some(depots) = object(state, key) {
                for (id, value) in depots {
                    let id = id.parse::<u32>().context("invalid installed depot ID")?;
                    let value = match value {
                        VdfValue::Text(value) => value.as_str(),
                        VdfValue::Object(value) => {
                            let manifest = text(value, "manifest");
                            if manifest.is_empty() {
                                text(value, "gid")
                            } else {
                                manifest
                            }
                        }
                    };
                    let gid = value
                        .parse::<u64>()
                        .context("invalid installed depot manifest ID")?;
                    ensure!(id != 0 && gid != 0, "invalid installed depot reference");
                    references.insert(id, gid);
                }
            }
            if !references.is_empty() {
                return Ok(references);
            }
        }
    }
    let pattern = Regex::new(r#"(?i)setManifestid\s*\(\s*(\d+)\s*,\s*["'](\d+)["']"#)?;
    for capture in pattern.captures_iter(lua) {
        let depot = capture[1].parse::<u32>()?;
        let gid = capture[2].parse::<u64>()?;
        ensure!(
            depot != 0 && gid != 0,
            "invalid Lua depot manifest reference"
        );
        references.insert(depot, gid);
    }
    Ok(references)
}

#[cfg(test)]
mod tests {
    use super::*;

    struct Fixture(PathBuf);

    impl Fixture {
        fn new() -> Self {
            let root = Path::new(env!("CARGO_MANIFEST_DIR"))
                .join("../../.temp/lan-rust/planner")
                .join(uuid::Uuid::new_v4().to_string());
            fs::create_dir_all(&root).unwrap();
            Self(root)
        }

        fn game(&self, body: &[u8]) -> GameInput {
            let install = self.0.join("steamapps/common/Fixture");
            fs::create_dir_all(install.join("platform")).unwrap();
            fs::write(install.join("platform/game.exe"), body).unwrap();
            GameInput {
                app_id: 42,
                name: "Fixture".to_owned(),
                install_path: install.to_str().unwrap().to_owned(),
                library_path: self.0.to_str().unwrap().to_owned(),
                ..GameInput::default()
            }
        }

        fn manifest(&self, depot: u32, gid: u64, relative: &str, body: &[u8]) {
            let payload = ManifestPayload {
                files: vec![ManifestFile {
                    file_name: relative.to_owned(),
                    size: body.len() as u64,
                    sha: Sha1::digest(body).to_vec(),
                    chunks: if body.is_empty() {
                        vec![]
                    } else {
                        vec![ManifestChunk {
                            sha: Sha1::digest(body).to_vec(),
                            original_size: body.len() as u32,
                            crc: crc32fast::hash(body),
                            ..ManifestChunk::default()
                        }]
                    },
                    ..ManifestFile::default()
                }],
            };
            let metadata = ManifestMetadata {
                depot_id: depot,
                manifest_gid: gid,
                ..ManifestMetadata::default()
            };
            let mut bytes = Vec::new();
            for (marker, section) in [
                (PAYLOAD_MAGIC, payload.encode_to_vec()),
                (METADATA_MAGIC, metadata.encode_to_vec()),
                (SIGNATURE_MAGIC, vec![]),
            ] {
                bytes.extend(marker.to_le_bytes());
                bytes.extend((section.len() as u32).to_le_bytes());
                bytes.extend(section);
            }
            bytes.extend(END_MAGIC.to_le_bytes());
            let cache = self.0.join("steamapps/depotcache");
            fs::create_dir_all(&cache).unwrap();
            fs::write(cache.join(format!("{depot}_{gid}.manifest")), bytes).unwrap();
        }

        fn acf(&self) {
            fs::write(self.0.join("steamapps/appmanifest_42.acf"),
                "\"AppState\" { \"appid\" \"42\" \"InstalledDepots\" { \"99\" { \"manifest\" \"123\" } } }").unwrap();
        }
    }

    impl Drop for Fixture {
        fn drop(&mut self) {
            fs::remove_dir_all(&self.0).unwrap();
        }
    }

    #[test]
    fn steam_manifest_fixed32_chunk_checksums_are_accepted() {
        let fixture = Fixture::new();
        let body = b"LAN";
        let game = fixture.game(body);
        fixture.acf();
        let checksum = 0x1234abcd_u32;
        let mut chunk = vec![0x0a, 20];
        chunk.extend(Sha1::digest(body));
        chunk.push(0x15);
        chunk.extend(checksum.to_le_bytes());
        chunk.extend([0x20, body.len() as u8]);
        let mut file = ManifestFile {
            file_name: "platform/game.exe".to_owned(),
            size: body.len() as u64,
            sha: Sha1::digest(body).to_vec(),
            ..ManifestFile::default()
        }
        .encode_to_vec();
        file.extend([0x32, chunk.len() as u8]);
        file.extend(chunk);
        let mut payload = vec![0x0a, file.len() as u8];
        payload.extend(file);
        let metadata = ManifestMetadata {
            depot_id: 99,
            manifest_gid: 123,
            ..ManifestMetadata::default()
        };
        let mut bytes = Vec::new();
        for (marker, section) in [
            (PAYLOAD_MAGIC, payload),
            (METADATA_MAGIC, metadata.encode_to_vec()),
            (SIGNATURE_MAGIC, vec![]),
        ] {
            bytes.extend(marker.to_le_bytes());
            bytes.extend((section.len() as u32).to_le_bytes());
            bytes.extend(section);
        }
        bytes.extend(END_MAGIC.to_le_bytes());
        let cache = fixture.0.join("steamapps/depotcache");
        fs::create_dir_all(&cache).unwrap();
        fs::write(cache.join("99_123.manifest"), bytes).unwrap();
        let plan = build(&Config::default(), game).unwrap();
        assert_eq!(summary(&plan).official_files, 1);
        assert_eq!(plan.chunks[0].crc, checksum);
    }

    #[test]
    fn installed_depots_control_selection_and_same_size_patch_is_detected_at_prepare() {
        let fixture = Fixture::new();
        let mut game = fixture.game(b"modified bytes");
        fixture.acf();
        fixture.manifest(99, 123, "platform/game.exe", b"official bytes");
        fixture.manifest(99, 999, "stale.bin", b"stale bytes");
        fixture.manifest(228990, 456, "shared/runtime.exe", b"runtime bytes");
        let lua = fixture.0.join("42.lua");
        fs::write(
            &lua,
            "addappid(42)\nsetManifestid(99, \"999\")\nsetManifestid(228990, \"456\")\n",
        )
        .unwrap();
        game.lua_path = lua.to_str().unwrap().to_owned();
        game.lua_enabled = true;
        let draft = build(&Config::default(), game).unwrap();
        assert!(draft.warnings.is_empty());
        assert!(draft.lua_enabled);
        assert_eq!(draft.files.len(), 2);
        let original = &draft.files[0];
        assert!(original.source_unverified);
        assert_eq!(original.category, "official");
        assert_eq!(original.sha1, hex::encode(Sha1::digest(b"official bytes")));
        let selected = select(&draft, &[]).unwrap();
        let actual = prepare(&selected, || false, |_| {}).unwrap();
        let patched = actual
            .files
            .iter()
            .find(|file| file.relative_path == "platform/game.exe")
            .unwrap();
        assert_eq!(patched.category, "patched");
        assert_eq!(patched.patch_reason, "checksum");
        assert_eq!(patched.sha1, hex::encode(Sha1::digest(b"modified bytes")));
        assert_eq!(summary(&actual).patched_bytes, 14);
        assert!(draft.files[0].source_unverified);
        let json = serde_json::to_string(&actual).unwrap();
        assert!(!json.contains("sourcePath"));
        assert!(!json.contains(fixture.0.to_str().unwrap()));
        validate_wire(&actual).unwrap();
    }

    #[test]
    fn selected_files_share_content_chunks_and_unselected_files_are_not_read() {
        let fixture = Fixture::new();
        let game = fixture.game(b"identical bytes");
        let second = Path::new(&game.install_path).join("second.bin");
        let excluded = Path::new(&game.install_path).join("excluded.bin");
        fs::write(&second, b"identical bytes").unwrap();
        fs::write(&excluded, b"do not send").unwrap();
        let draft = build(&Config::default(), game).unwrap();
        assert!(draft.files.iter().all(|file| file.hash_pending));
        assert!(draft.chunks.is_empty());
        let ids = draft
            .files
            .iter()
            .filter(|file| file.relative_path != "excluded.bin")
            .map(|file| file.id.clone())
            .collect::<Vec<_>>();
        let selected = select(&draft, &ids).unwrap();
        fs::remove_file(excluded).unwrap();
        let actual = prepare(&selected, || false, |_| {}).unwrap();
        assert_eq!(actual.files.len(), 2);
        assert_eq!(actual.chunks.len(), 1);
        assert_eq!(
            actual.files[0].chunks[0].chunk_index,
            actual.files[1].chunks[0].chunk_index
        );
        assert_eq!(draft.files.len(), 3);
        assert!(select(&draft, &["unknown".to_owned()]).is_err());
        validate_wire(&actual).unwrap();
    }

    #[test]
    fn preparing_rejects_changed_sources_and_observes_cancellation() {
        let fixture = Fixture::new();
        let game = fixture.game(b"original");
        let source = Path::new(&game.install_path).join("platform/game.exe");
        let draft = build(&Config::default(), game).unwrap();
        let selected = select(&draft, &[draft.files[0].id.clone()]).unwrap();
        assert!(
            prepare(&selected, || true, |_| {})
                .unwrap_err()
                .to_string()
                .contains("cancelled")
        );
        fs::write(source, b"changed and longer").unwrap();
        assert!(
            prepare(&selected, || false, |_| {})
                .unwrap_err()
                .to_string()
                .contains("changed after transfer planning")
        );
    }

    #[test]
    fn windows_paths_and_incomplete_manifests_fail_at_the_boundary() {
        for unsafe_path in [
            "../file",
            "/root/file",
            "C:/file",
            "a//b",
            "a/CON.txt",
            "file.",
            "a/LPT².txt",
            "file:stream",
            "a\\..\\b",
        ] {
            assert!(
                safe_relative_path(unsafe_path).is_err(),
                "accepted {unsafe_path}"
            );
        }
        assert_eq!(
            safe_relative_path("platform\\game.exe").unwrap(),
            "platform/game.exe"
        );
        let fixture = Fixture::new();
        fixture.manifest(99, 123, "platform/game.exe", b"payload");
        let mut bytes = fs::read(fixture.0.join("steamapps/depotcache/99_123.manifest")).unwrap();
        bytes.pop();
        assert!(parse_manifest(&bytes, None).is_err());
        let root = parse_vdf("\"AppState\" { \"name\" \"游戏\" \"appid\" \"42\" }").unwrap();
        assert_eq!(parse_vdf(&stringify_vdf(&root)).unwrap(), root);
    }
}
