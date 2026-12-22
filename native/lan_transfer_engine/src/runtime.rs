use crate::metrics::MetricRecorder;
use crate::model::{Peer, Plan, Session};
use crate::receive::Incoming;
use serde::{Deserialize, Serialize};
use std::{
    collections::HashMap,
    path::PathBuf,
    sync::{Arc, Mutex},
    time::Instant,
};
use tokio::sync::{Notify, RwLock, oneshot};
use tokio_util::sync::CancellationToken;

#[derive(Clone, Debug, Deserialize, Serialize)]
#[serde(rename_all = "camelCase")]
pub struct SavedSession {
    pub session: Session,
    pub plan: Option<Plan>,
    pub peer: Peer,
    pub remote_session_id: Option<String>,
    pub receive_lua_root: Option<PathBuf>,
    pub source_paths: HashMap<String, PathBuf>,
}

pub struct RunState {
    pub session: Session,
    pub plan: Option<Arc<Plan>>,
    pub peer: Peer,
    pub remote_session_id: Option<String>,
    pub remote_token: Option<String>,
    pub control_token: Option<String>,
    pub receive_lua_root: Option<PathBuf>,
    pub stop_status: Option<String>,
    pub running: bool,
    pub generation: u64,
    pub cancel: CancellationToken,
    pub last_progress: Instant,
    pub last_emit: Instant,
    pub last_bytes: u64,
    pub last_disk_bytes: u64,
    pub history_removed: bool,
    pub metrics: Arc<MetricRecorder>,
    pub report_enabled: bool,
    pub parallel_streams: u16,
    pub report_cancel: Option<CancellationToken>,
    pub report_base_network_bytes: u64,
    pub transport: (String, String, String),
}

pub struct Runtime {
    pub state: Mutex<RunState>,
    pub done: Notify,
    pub control: tokio::sync::Mutex<()>,
    pub io_tasks: tokio_util::task::TaskTracker,
}

impl Runtime {
    pub fn new(session: Session, peer: Peer, plan: Option<Arc<Plan>>) -> Arc<Self> {
        Arc::new(Self {
            state: Mutex::new(RunState {
                session,
                peer,
                plan,
                remote_session_id: None,
                remote_token: None,
                control_token: None,
                receive_lua_root: None,
                stop_status: None,
                running: false,
                generation: 0,
                cancel: CancellationToken::new(),
                last_progress: Instant::now(),
                last_emit: Instant::now(),
                last_bytes: 0,
                last_disk_bytes: 0,
                history_removed: false,
                metrics: MetricRecorder::new(false),
                report_enabled: false,
                parallel_streams: 8,
                report_cancel: None,
                report_base_network_bytes: 0,
                transport: (String::new(), String::new(), String::new()),
            }),
            done: Notify::new(),
            control: tokio::sync::Mutex::new(()),
            io_tasks: tokio_util::task::TaskTracker::new(),
        })
    }

    pub async fn wait(&self) {
        loop {
            let completed = self.done.notified();
            tokio::pin!(completed);
            completed.as_mut().enable();
            if !self.state.lock().unwrap().running {
                return;
            }
            completed.await;
        }
    }

    pub fn saved(&self) -> SavedSession {
        let state = self.state.lock().unwrap();
        let source_paths = state
            .plan
            .as_ref()
            .map(|p| {
                p.files
                    .iter()
                    .map(|f| (f.id.clone(), f.source_path.clone()))
                    .collect()
            })
            .unwrap_or_default();
        let mut session = state.session.clone();
        session.metrics = crate::metrics::TransferMetrics::default();
        SavedSession {
            session,
            plan: state.plan.as_deref().cloned(),
            peer: state.peer.clone(),
            remote_session_id: state.remote_session_id.clone(),
            receive_lua_root: state.receive_lua_root.clone(),
            source_paths,
        }
    }
}

#[derive(Clone)]
pub struct AcceptDecision {
    pub accepted: bool,
    pub target: PathBuf,
    pub lua_root: PathBuf,
    pub remember: bool,
    pub reason: String,
}

pub struct ReceiveEntry {
    pub runtime: Arc<Runtime>,
    pub generation: u64,
    pub incoming: tokio::sync::Mutex<Option<Arc<Incoming>>>,
    pub gate: RwLock<()>,
    pub token: String,
    pub tokens: HashMap<String, String>,
    pub chunk_indices: HashMap<String, u32>,
    pub remote_fingerprint: String,
    pub remote_session_id: String,
    pub remote_token: String,
    pub decision: Mutex<Option<oneshot::Sender<AcceptDecision>>>,
}

pub fn terminal(status: &str) -> bool {
    matches!(status, "completed" | "failed" | "rejected" | "cancelled")
}
