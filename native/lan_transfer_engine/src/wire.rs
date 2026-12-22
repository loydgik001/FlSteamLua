use crate::model::{Plan, Session};
use anyhow::{Result, ensure};
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct DeviceInfo {
    pub alias: String,
    pub version: String,
    pub device_model: String,
    pub device_type: String,
    pub fingerprint: String,
    pub port: u16,
    pub protocol: String,
    pub download: bool,
    pub announce: bool,
    pub fl_steam_lua: u32,
    pub receiving: bool,
}

impl DeviceInfo {
    pub fn validate(&self) -> Result<()> {
        ensure!(
            self.version.split('.').next() == Some("2"),
            "Unsupported LocalSend protocol"
        );
        ensure!(
            self.fl_steam_lua == 1,
            "The device does not support FlSteamLua game transfers"
        );
        ensure!(self.protocol == "https", "Encrypted transfer is required");
        ensure!(self.port > 0, "Invalid transfer port");
        ensure!(
            !self.alias.trim().is_empty()
                && self.alias.len() <= 256
                && !self.alias.chars().any(char::is_control),
            "Invalid device name"
        );
        validate_fingerprint(&self.fingerprint)
    }
}

pub fn validate_fingerprint(value: &str) -> Result<()> {
    ensure!(
        value.len() == 64 && value.bytes().all(|v| v.is_ascii_hexdigit()),
        "Invalid device fingerprint"
    );
    Ok(())
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct FileMetadata {
    pub id: String,
    pub file_name: String,
    pub size: u64,
    pub file_type: String,
    pub sha256: String,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct GameTransfer {
    pub sender_session_id: String,
    pub control_token: String,
    pub bundle_id: String,
    pub resume_session_id: Option<String>,
    pub plan: Plan,
    pub compression_enabled: bool,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct PrepareUpload {
    pub info: DeviceInfo,
    pub files: BTreeMap<String, FileMetadata>,
    pub fl_steam_lua: GameTransfer,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct UploadDecision {
    pub session_id: String,
    pub files: BTreeMap<String, String>,
    pub fl_steam_lua: TransferReady,
}

#[derive(Clone, Debug, Serialize, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct TransferReady {
    pub token: String,
    pub missing_chunks: Vec<u32>,
    pub session: Session,
}

#[derive(Clone, Debug, Default, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct SessionQuery {
    pub session_id: String,
    pub token: String,
    pub action: String,
}

#[derive(Clone, Debug, Deserialize)]
#[serde(rename_all = "camelCase")]
pub struct UploadQuery {
    pub session_id: String,
    pub file_id: String,
    pub token: String,
}

pub fn validate_id(id: &str) -> Result<()> {
    ensure!(
        uuid::Uuid::parse_str(id).is_ok(),
        "Invalid session identifier"
    );
    Ok(())
}
