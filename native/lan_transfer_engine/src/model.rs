use crate::metrics::TransferMetrics;
use serde::{Deserialize, Serialize};
use std::path::PathBuf;

#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(default, rename_all = "camelCase")]
pub struct Config {
    pub data_dir: String,
    pub steam_path: String,
    pub lua_root: String,
    pub key_cache_root: String,
    pub display_name: String,
    pub receive_enabled: bool,
    pub auto_accept_trusted: bool,
    pub library_roots: Vec<String>,
    pub skip_steam_running_check: bool,
    pub port: u16,
    pub discovery_port: u16,
    pub multicast_address: String,
    pub parallel_streams: u16,
    pub report_enabled: bool,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            data_dir: String::new(),
            steam_path: String::new(),
            lua_root: String::new(),
            key_cache_root: String::new(),
            display_name: String::new(),
            receive_enabled: false,
            auto_accept_trusted: false,
            library_roots: Vec::new(),
            skip_steam_running_check: false,
            port: 47821,
            discovery_port: 53317,
            multicast_address: "224.0.0.167".to_owned(),
            parallel_streams: 8,
            report_enabled: false,
        }
    }
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Peer {
    pub id: String,
    pub alias: String,
    pub address: String,
    pub port: u16,
    pub fingerprint: String,
    pub trusted: bool,
    pub last_seen: i64,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct TrustedPeer {
    pub fingerprint: String,
    pub alias: String,
    pub default_library_root: String,
    pub auto_accept: bool,
    pub last_seen: i64,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(default, rename_all = "camelCase")]
pub struct GameInput {
    pub app_id: u32,
    pub name: String,
    pub install_path: String,
    pub library_path: String,
    pub lua_path: String,
    pub lua_enabled: bool,
    pub cover_url: String,
    pub size_on_disk: u64,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FileChunkRef {
    pub chunk_index: u32,
    pub offset: u64,
    pub size: u64,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PlanFile {
    pub id: String,
    pub relative_path: String,
    pub size: u64,
    pub sha1: String,
    pub sha256: String,
    pub category: String,
    pub selected: bool,
    pub source_modified: i64,
    pub hash_pending: bool,
    pub source_unverified: bool,
    pub expected_size: u64,
    pub patch_reason: String,
    pub chunks: Vec<FileChunkRef>,
    #[serde(skip)]
    pub source_path: PathBuf,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Chunk {
    pub id: String,
    pub size: u64,
    pub sha1: String,
    pub crc: u32,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Plan {
    pub id: String,
    pub app_id: u32,
    pub game_name: String,
    pub install_dir: String,
    pub cover_url: String,
    pub source_app_manifest: String,
    pub lua_content: String,
    pub lua_enabled: bool,
    pub manifest_available: bool,
    pub total_candidate_bytes: u64,
    pub warnings: Vec<String>,
    pub files: Vec<PlanFile>,
    pub chunks: Vec<Chunk>,
    pub created_at: i64,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct FileSummary {
    pub id: String,
    pub relative_path: String,
    pub size: u64,
    pub category: String,
    pub expected_size: u64,
    pub actual_size: u64,
    pub reason: String,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct PlanSummary {
    pub id: String,
    pub app_id: u32,
    pub game_name: String,
    pub install_dir: String,
    pub cover_url: String,
    pub lua_enabled: bool,
    pub lua_available: bool,
    pub manifest_available: bool,
    pub selected_bytes: u64,
    pub official_bytes: u64,
    pub manifest_bytes: u64,
    pub optional_bytes: u64,
    pub official_files: u32,
    pub manifest_files: u32,
    pub chunk_count: u32,
    pub warnings: Vec<String>,
    pub optional_files: Vec<FileSummary>,
    pub patched_bytes: u64,
    pub patched_files: Vec<FileSummary>,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct OfferSummary {
    pub session_id: String,
    pub bundle_id: String,
    pub app_id: u32,
    pub game_name: String,
    pub install_dir: String,
    pub cover_url: String,
    pub total_bytes: u64,
    pub selected_bytes: u64,
    pub file_count: u32,
    pub chunk_count: u32,
    pub lua_enabled: bool,
    pub manifest_available: bool,
    pub warnings: Vec<String>,
    pub peer: Peer,
    pub trusted: bool,
    pub received_at: i64,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct Session {
    pub id: String,
    pub revision: u64,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub batch_id: String,
    pub batch_size: u32,
    pub compression_enabled: bool,
    pub bundle_id: String,
    pub app_id: u32,
    pub game_name: String,
    pub cover_url: String,
    pub direction: String,
    pub peer_id: String,
    pub peer_alias: String,
    pub peer_address: String,
    pub peer_fingerprint: String,
    pub status: String,
    pub total_bytes: u64,
    pub transferred_bytes: u64,
    pub network_bytes: u64,
    pub raw_network_bytes: u64,
    pub disk_bytes: u64,
    pub disk_speed: f64,
    pub installed_bytes: u64,
    pub installed_files: u32,
    pub total_files: u32,
    pub speed: f64,
    pub peak_speed: f64,
    pub message: String,
    pub calculation_file: String,
    pub patch_files: Vec<FileSummary>,
    pub patched_bytes: u64,
    pub error: String,
    pub target_library: String,
    pub can_pause: bool,
    pub total_chunks: u32,
    pub completed_chunks: u32,
    pub cached_chunks: u32,
    pub created_at: i64,
    #[serde(default, skip_serializing_if = "metrics_disabled")]
    pub metrics: TransferMetrics,
}

fn metrics_disabled(metrics: &TransferMetrics) -> bool {
    !metrics.enabled
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SendBatchResult {
    pub batch_id: String,
    pub bundle_id: String,
    pub sessions: Vec<Session>,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct BatchSessionError {
    pub session_id: String,
    pub error: String,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct BatchActionResult {
    pub batch_id: String,
    pub sessions: Vec<Session>,
    pub errors: Vec<BatchSessionError>,
}

#[derive(Clone, Debug, Default, Deserialize, Serialize)]
pub struct CacheStats {
    pub bytes: u64,
    pub files: u64,
}
