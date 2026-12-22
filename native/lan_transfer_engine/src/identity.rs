use anyhow::{Context, Result, ensure};
use rcgen::{CertificateParams, ExtendedKeyUsagePurpose, KeyPair, KeyUsagePurpose};
use rustls::{
    ClientConfig, DigitallySignedStruct, DistinguishedName, ServerConfig, SignatureScheme,
    client::danger::{HandshakeSignatureValid, ServerCertVerified, ServerCertVerifier},
    pki_types::{CertificateDer, PrivateKeyDer, PrivatePkcs8KeyDer, ServerName, UnixTime},
    server::danger::{ClientCertVerified, ClientCertVerifier},
};
use serde::{Deserialize, Serialize};
use sha2::{Digest, Sha256};
use std::{
    fs,
    path::Path,
    sync::{Arc, OnceLock},
};

#[derive(Deserialize, Serialize)]
struct StoredIdentity {
    cert: Vec<u8>,
    key: Vec<u8>,
}

#[allow(
    deprecated,
    reason = "ring keeps the standalone Windows engine independent of a CMake toolchain"
)]
fn provider() -> Arc<rustls::crypto::CryptoProvider> {
    static PROVIDER: OnceLock<Arc<rustls::crypto::CryptoProvider>> = OnceLock::new();
    PROVIDER
        .get_or_init(|| {
            let mut provider = rustls::crypto::ring::default_provider();
            provider
                .cipher_suites
                .sort_by_key(|suite| match suite.suite() {
                    rustls::CipherSuite::TLS13_AES_128_GCM_SHA256 => 0,
                    rustls::CipherSuite::TLS13_AES_256_GCM_SHA384 => 1,
                    _ => 2,
                });
            Arc::new(provider)
        })
        .clone()
}

pub struct Identity {
    cert: Vec<u8>,
    key: Vec<u8>,
    pub fingerprint: String,
}

impl Identity {
    pub fn load(root: &Path) -> Result<Arc<Self>> {
        fs::create_dir_all(root)?;
        let identity_path = root.join("identity.json");
        let stored = match fs::symlink_metadata(&identity_path) {
            Err(error) if error.kind() == std::io::ErrorKind::NotFound => {
                let key = KeyPair::generate()?;
                let mut params = CertificateParams::new(vec!["flsteamlua.local".to_owned()])?;
                params.key_usages = vec![KeyUsagePurpose::DigitalSignature];
                params.extended_key_usages = vec![
                    ExtendedKeyUsagePurpose::ServerAuth,
                    ExtendedKeyUsagePurpose::ClientAuth,
                ];
                let cert = params.self_signed(&key)?;
                let cert = cert.der().to_vec();
                let key = key.serialize_der();
                let stored = StoredIdentity { cert, key };
                let temporary = root.join(format!("{}.tmp", uuid::Uuid::new_v4()));
                fs::write(&temporary, serde_json::to_vec(&stored)?)?;
                fs::rename(temporary, &identity_path)?;
                stored
            }
            Ok(metadata) => {
                ensure!(
                    metadata.is_file()
                        && !metadata.file_type().is_symlink()
                        && metadata.len() <= 256 * 1024,
                    "Invalid transfer identity file"
                );
                serde_json::from_slice(&fs::read(identity_path)?)?
            }
            Err(error) => return Err(error.into()),
        };
        let StoredIdentity { cert, key } = stored;
        ensure!(
            cert.len() <= 64 * 1024 && key.len() <= 16 * 1024,
            "Invalid transfer identity"
        );
        let fingerprint = hex::encode(Sha256::digest(&cert));
        let identity = Arc::new(Self {
            cert,
            key,
            fingerprint,
        });
        identity
            .server_config()
            .context("Invalid transfer certificate or private key")?;
        Ok(identity)
    }

    fn certificates(&self) -> Vec<CertificateDer<'static>> {
        vec![CertificateDer::from(self.cert.clone())]
    }

    fn private_key(&self) -> PrivateKeyDer<'static> {
        PrivatePkcs8KeyDer::from(self.key.clone()).into()
    }

    pub fn server_config(&self) -> Result<Arc<ServerConfig>> {
        let mut config = ServerConfig::builder_with_provider(provider())
            .with_safe_default_protocol_versions()?
            .with_client_cert_verifier(Arc::new(PeerVerifier::default()))
            .with_single_cert(self.certificates(), self.private_key())?;
        config.alpn_protocols = vec![b"h2".to_vec(), b"http/1.1".to_vec()];
        Ok(Arc::new(config))
    }

    pub fn client(&self, expected: Option<String>) -> Result<reqwest::Client> {
        let mut config = ClientConfig::builder_with_provider(provider())
            .with_safe_default_protocol_versions()?
            .dangerous()
            .with_custom_certificate_verifier(Arc::new(PeerVerifier { expected }))
            .with_client_auth_cert(self.certificates(), self.private_key())?;
        config.alpn_protocols = vec![b"h2".to_vec(), b"http/1.1".to_vec()];
        Ok(reqwest::Client::builder()
            .use_preconfigured_tls(config)
            .connect_timeout(std::time::Duration::from_secs(8))
            .pool_idle_timeout(std::time::Duration::from_secs(60))
            .pool_max_idle_per_host(16)
            .tcp_nodelay(true)
            .no_proxy()
            .tls_info(true)
            .http2_initial_stream_window_size(8 * 1024 * 1024)
            .http2_initial_connection_window_size(64 * 1024 * 1024)
            .build()?)
    }
}

// Certificate pinning replaces public CA trust on an isolated LAN. Handshake
// signatures still prove possession of the pinned certificate's private key.
#[derive(Debug, Default)]
struct PeerVerifier {
    expected: Option<String>,
}

impl PeerVerifier {
    fn check(&self, cert: &CertificateDer<'_>) -> Result<(), rustls::Error> {
        if let Some(expected) = &self.expected {
            let actual = hex::encode(Sha256::digest(cert.as_ref()));
            if !actual.eq_ignore_ascii_case(expected) {
                return Err(rustls::Error::General(
                    "Device certificate fingerprint changed".to_owned(),
                ));
            }
        }
        Ok(())
    }

    fn schemes(&self) -> Vec<SignatureScheme> {
        provider()
            .signature_verification_algorithms
            .supported_schemes()
    }

    fn tls12(
        &self,
        message: &[u8],
        cert: &CertificateDer<'_>,
        signature: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        rustls::crypto::verify_tls12_signature(
            message,
            cert,
            signature,
            &provider().signature_verification_algorithms,
        )
    }

    fn tls13(
        &self,
        message: &[u8],
        cert: &CertificateDer<'_>,
        signature: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        rustls::crypto::verify_tls13_signature(
            message,
            cert,
            signature,
            &provider().signature_verification_algorithms,
        )
    }
}

impl ServerCertVerifier for PeerVerifier {
    fn verify_server_cert(
        &self,
        end_entity: &CertificateDer<'_>,
        _: &[CertificateDer<'_>],
        _: &ServerName<'_>,
        _: &[u8],
        _: UnixTime,
    ) -> Result<ServerCertVerified, rustls::Error> {
        self.check(end_entity)?;
        Ok(ServerCertVerified::assertion())
    }
    fn verify_tls12_signature(
        &self,
        m: &[u8],
        c: &CertificateDer<'_>,
        s: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        self.tls12(m, c, s)
    }
    fn verify_tls13_signature(
        &self,
        m: &[u8],
        c: &CertificateDer<'_>,
        s: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        self.tls13(m, c, s)
    }
    fn supported_verify_schemes(&self) -> Vec<SignatureScheme> {
        self.schemes()
    }
}

impl ClientCertVerifier for PeerVerifier {
    fn root_hint_subjects(&self) -> &[DistinguishedName] {
        &[]
    }
    fn verify_client_cert(
        &self,
        end_entity: &CertificateDer<'_>,
        _: &[CertificateDer<'_>],
        _: UnixTime,
    ) -> Result<ClientCertVerified, rustls::Error> {
        self.check(end_entity)?;
        Ok(ClientCertVerified::assertion())
    }
    fn verify_tls12_signature(
        &self,
        m: &[u8],
        c: &CertificateDer<'_>,
        s: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        self.tls12(m, c, s)
    }
    fn verify_tls13_signature(
        &self,
        m: &[u8],
        c: &CertificateDer<'_>,
        s: &DigitallySignedStruct,
    ) -> Result<HandshakeSignatureValid, rustls::Error> {
        self.tls13(m, c, s)
    }
    fn supported_verify_schemes(&self) -> Vec<SignatureScheme> {
        self.schemes()
    }
}
