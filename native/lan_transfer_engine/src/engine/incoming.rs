use super::rpc::selected_bytes;
use super::*;
use crate::{
    model::OfferSummary,
    receive::{Incoming, ReceiveContext, ReceiveProgress},
    runtime::{AcceptDecision, ReceiveEntry},
    transport::{HttpError, Remote},
    wire::{PrepareUpload, SessionQuery, TransferReady, UploadDecision, UploadQuery},
};
use axum::{
    body::{Body, to_bytes},
    http::{HeaderMap, StatusCode},
};
use std::collections::BTreeMap;
use tokio::sync::oneshot;

fn error(status: StatusCode, message: impl ToString) -> HttpError {
    HttpError(status, message.to_string())
}

impl Engine {
    pub(crate) async fn prepare_upload(
        self: &Arc<Self>,
        remote: Remote,
        request: PrepareUpload,
    ) -> Result<UploadDecision, HttpError> {
        request.info.validate()?;
        ensure_http(
            request
                .info
                .fingerprint
                .eq_ignore_ascii_case(&remote.fingerprint),
            "Device certificate does not match offer",
        )?;
        crate::wire::validate_id(&request.fl_steam_lua.sender_session_id)?;
        crate::wire::validate_id(&request.fl_steam_lua.control_token)?;
        crate::wire::validate_id(&request.fl_steam_lua.bundle_id)?;
        crate::plan::validate_wire(&request.fl_steam_lua.plan)?;
        let plan = Arc::new(request.fl_steam_lua.plan.clone());
        ensure_http(
            request.files.len() == plan.chunks.len(),
            "Upload metadata does not match game chunks",
        )?;
        for chunk in &plan.chunks {
            let file = request
                .files
                .get(&chunk.id)
                .ok_or_else(|| error(StatusCode::BAD_REQUEST, "Missing chunk metadata"))?;
            ensure_http(
                file.id == chunk.id
                    && file.size == chunk.size
                    && file.file_type == "application/octet-stream",
                "Invalid chunk metadata",
            )?;
        }
        let config = self.config();
        if !config.receive_enabled {
            return Err(error(
                StatusCode::FORBIDDEN,
                "This device is not accepting transfers",
            ));
        }
        let peer = self.register_peer(request.info, remote.address.ip().to_string())?;
        let _launch = self.launch_lock.lock().await;
        if self.state.lock().unwrap().receiving.len() >= 16 {
            return Err(error(
                StatusCode::TOO_MANY_REQUESTS,
                "Too many active game transfers",
            ));
        }
        {
            let mut state = self.state.lock().unwrap();
            state
                .cancelled_offers
                .retain(|_, (_, at)| now_ms() - *at < 300000);
            let key = (
                request.fl_steam_lua.sender_session_id.clone(),
                request.fl_steam_lua.control_token.clone(),
                remote.fingerprint.clone(),
            );
            if state.cancelled_offers.contains_key(&key) {
                return Err(error(
                    StatusCode::CONFLICT,
                    "Transfer was stopped before confirmation",
                ));
            }
        }
        let resume_id = request.fl_steam_lua.resume_session_id.as_deref();
        let runtime = if let Some(id) = resume_id {
            crate::wire::validate_id(id)?;
            let runtime = self.session(id)?;
            {
                let state = runtime.state.lock().unwrap();
                ensure_http(
                    state.session.direction == "receive"
                        && !state.running
                        && matches!(state.session.status.as_str(), "paused" | "failed"),
                    "Receive session cannot be resumed",
                )?;
                ensure_http(
                    state.peer.fingerprint == remote.fingerprint
                        && state.session.bundle_id == request.fl_steam_lua.bundle_id
                        && state.plan.as_ref().is_some_and(|p| p.id == plan.id),
                    "Resume identity or game plan does not match",
                )?;
            }
            runtime
        } else {
            let session = Session {
                id: uuid::Uuid::new_v4().to_string(),
                bundle_id: request.fl_steam_lua.bundle_id.clone(),
                app_id: plan.app_id,
                game_name: plan.game_name.clone(),
                cover_url: plan.cover_url.clone(),
                direction: "receive".to_owned(),
                peer_id: peer.id.clone(),
                peer_alias: peer.alias.clone(),
                peer_address: peer.address.clone(),
                peer_fingerprint: peer.fingerprint.clone(),
                status: "waitingForApproval".to_owned(),
                total_bytes: selected_bytes(&plan),
                total_files: plan.files.len() as u32,
                total_chunks: plan.chunks.len() as u32,
                compression_enabled: request.fl_steam_lua.compression_enabled,
                can_pause: true,
                created_at: now_sec(),
                ..Session::default()
            };

            Runtime::new(session, peer.clone(), Some(plan.clone()))
        };
        {
            let state = self.state.lock().unwrap();
            let duplicate = state.receiving.values().any(|entry| {
                let previous = entry.runtime.state.lock().unwrap();
                previous.session.app_id == plan.app_id
                    && previous.stop_status.is_none()
                    && previous.running
            });
            if duplicate {
                return Err(error(
                    StatusCode::CONFLICT,
                    "Another transfer for this game is still active",
                ));
            }
        }
        let (decision, receiver) = oneshot::channel();
        let token = uuid::Uuid::new_v4().to_string();
        let mut tokens = HashMap::new();
        for chunk in &plan.chunks {
            tokens.insert(chunk.id.clone(), uuid::Uuid::new_v4().to_string());
        }
        let (id, generation, cancel) = {
            let mut state = runtime.state.lock().unwrap();
            state.running = true;
            state.generation += 1;
            state.cancel = self.lifecycle.child_token();
            state.stop_status = None;
            state.plan = Some(plan.clone());
            state.peer = peer.clone();
            state.metrics = crate::metrics::MetricRecorder::new(config.report_enabled);
            state.report_enabled = config.report_enabled;
            state.parallel_streams = config.parallel_streams;
            state
                .metrics
                .set_stream_concurrency(config.parallel_streams as usize);
            state
                .metrics
                .set_transport(&remote.protocol, &remote.tls_version, &remote.tls_cipher);
            state.transport = (
                remote.protocol.clone(),
                remote.tls_version.clone(),
                remote.tls_cipher.clone(),
            );
            state.report_base_network_bytes = 0;
            state.metrics.phase("approvalWait");
            runtime.io_tasks.reopen();
            state.session.status = "waitingForApproval".to_owned();
            state.session.error.clear();
            state.session.network_bytes = 0;
            state.session.raw_network_bytes = 0;
            state.session.disk_bytes = 0;
            state.session.installed_bytes = 0;
            state.session.installed_files = 0;
            state.remote_session_id = Some(request.fl_steam_lua.sender_session_id.clone());
            state.remote_token = Some(request.fl_steam_lua.control_token.clone());
            state.control_token = Some(token.clone());
            (
                state.session.id.clone(),
                state.generation,
                state.cancel.clone(),
            )
        };
        let entry = Arc::new(ReceiveEntry {
            runtime: runtime.clone(),
            generation,
            incoming: tokio::sync::Mutex::new(None),
            gate: tokio::sync::RwLock::new(()),
            token: token.clone(),
            tokens,
            remote_fingerprint: remote.fingerprint,
            chunk_indices: plan
                .chunks
                .iter()
                .enumerate()
                .map(|(index, chunk)| (chunk.id.clone(), index as u32))
                .collect(),
            remote_session_id: request.fl_steam_lua.sender_session_id,
            remote_token: request.fl_steam_lua.control_token,
            decision: Mutex::new(Some(decision)),
        });
        {
            let mut state = self.state.lock().unwrap();
            state.sessions.insert(id.clone(), runtime.clone());
            state.receiving.insert(id.clone(), entry.clone());
        }
        self.emit("session.updated", self.snapshot(&runtime));
        self.start_report_monitor(runtime.clone(), generation);
        drop(_launch);
        let (prepared, completion) = oneshot::channel();
        let engine = self.clone();
        let work_entry = entry.clone();
        let resume = resume_id.is_some();
        self.workers.spawn(async move {
            let result = engine
                .receive_offer(work_entry.clone(), plan, receiver, resume, generation)
                .await;
            match result {
                Ok(incoming) => {
                    let _gate = work_entry.gate.write().await;
                    let stopped = work_entry.runtime.state.lock().unwrap().stop_status.clone();
                    if let Some(status) = stopped {
                        let _ = incoming.close(status == "cancelled").await;
                        engine
                            .finish_receive(&work_entry, generation, &status, None)
                            .await;
                        let _ = prepared.send(Err("Transfer was stopped".to_owned()));
                    } else {
                        *work_entry.incoming.lock().await = Some(incoming);
                        let _ = prepared.send(Ok(()));
                    }
                }
                Err(failure) => {
                    let _gate = work_entry.gate.write().await;
                    let cancelled = work_entry.runtime.state.lock().unwrap().stop_status.clone();
                    let status = cancelled.unwrap_or_else(|| {
                        if failure.to_string().starts_with("Rejected:") {
                            "rejected".to_owned()
                        } else {
                            "failed".to_owned()
                        }
                    });
                    engine
                        .finish_receive(&work_entry, generation, &status, Some(failure.to_string()))
                        .await;
                    let _ = prepared.send(Err(failure.to_string()));
                }
            }
        });
        match completion.await {
            Ok(Ok(())) => {}
            Ok(Err(message)) => {
                return Err(error(
                    if message.starts_with("Rejected:") {
                        StatusCode::FORBIDDEN
                    } else {
                        StatusCode::CONFLICT
                    },
                    message,
                ));
            }
            Err(_) => {
                return Err(error(
                    StatusCode::INTERNAL_SERVER_ERROR,
                    "Receive preparation stopped",
                ));
            }
        }
        if cancel.is_cancelled() {
            return Err(error(StatusCode::CONFLICT, "Transfer was cancelled"));
        }
        let incoming = entry.incoming.lock().await.clone().ok_or_else(|| {
            error(
                StatusCode::INTERNAL_SERVER_ERROR,
                "Receive staging is unavailable",
            )
        })?;
        let missing = incoming.missing();
        let mut files = BTreeMap::new();
        let plan = runtime.state.lock().unwrap().plan.clone().unwrap();
        for index in &missing {
            let chunk = &plan.chunks[*index as usize];
            files.insert(chunk.id.clone(), entry.tokens[&chunk.id].clone());
        }
        Ok(UploadDecision {
            session_id: id,
            files,
            fl_steam_lua: TransferReady {
                token,
                missing_chunks: missing,
                session: self.snapshot(&runtime),
            },
        })
    }

    async fn receive_offer(
        self: &Arc<Self>,
        entry: Arc<ReceiveEntry>,
        plan: Arc<Plan>,
        receiver: oneshot::Receiver<AcceptDecision>,
        resume: bool,
        generation: u64,
    ) -> Result<Arc<Incoming>> {
        let config = self.config();
        let runtime = entry.runtime.clone();
        let cancel = runtime.state.lock().unwrap().cancel.clone();
        let trusted = self
            .state
            .lock()
            .unwrap()
            .trusted
            .get(&entry.remote_fingerprint)
            .cloned();
        let remembered = trusted.as_ref().filter(|p| {
            config.auto_accept_trusted && p.auto_accept && !p.default_library_root.is_empty()
        });
        let existing = {
            let state = runtime.state.lock().unwrap();
            if resume && !state.session.target_library.is_empty() {
                Some((
                    PathBuf::from(&state.session.target_library),
                    state
                        .receive_lua_root
                        .clone()
                        .unwrap_or_else(|| PathBuf::from(&config.lua_root)),
                ))
            } else {
                None
            }
        };
        let accepted = if let Some((target, lua_root)) = existing {
            AcceptDecision {
                accepted: true,
                target,
                lua_root,
                remember: false,
                reason: String::new(),
            }
        } else if let Some(peer) = remembered {
            AcceptDecision {
                accepted: true,
                target: PathBuf::from(&peer.default_library_root),
                lua_root: PathBuf::from(&config.lua_root),
                remember: false,
                reason: String::new(),
            }
        } else {
            let data = self.snapshot(&runtime);
            self.emit_required("session.updated", &data).await?;
            let offer = OfferSummary {
                session_id: data.id.clone(),
                bundle_id: data.bundle_id.clone(),
                app_id: plan.app_id,
                game_name: plan.game_name.clone(),
                install_dir: plan.install_dir.clone(),
                cover_url: plan.cover_url.clone(),
                total_bytes: data.total_bytes,
                selected_bytes: data.total_bytes,
                file_count: plan.files.len() as u32,
                chunk_count: plan.chunks.len() as u32,
                lua_enabled: plan.lua_enabled,
                manifest_available: plan.manifest_available,
                warnings: plan.warnings.clone(),
                peer: runtime.state.lock().unwrap().peer.clone(),
                trusted: trusted.is_some(),
                received_at: now_ms(),
            };
            let _gate = entry.gate.read().await;
            ensure!(!cancel.is_cancelled(), "Transfer was cancelled");
            self.emit_required("offer.received", &offer).await?;
            drop(_gate);
            tokio::select! {
                _ = cancel.cancelled() => anyhow::bail!("Transfer was cancelled"),
                decision = tokio::time::timeout(Duration::from_secs(300), receiver) => decision.context("Receive confirmation timed out")?.context("Receive confirmation closed")?,
            }
        };
        ensure!(accepted.accepted, "Rejected: {}", accepted.reason);
        self.validate_target(&accepted.target)?;
        ensure!(
            accepted.lua_root.is_absolute(),
            "Absolute Lua directory is required"
        );
        {
            let mut state = runtime.state.lock().unwrap();
            state.session.target_library = accepted.target.to_string_lossy().into_owned();
            state.receive_lua_root = Some(accepted.lua_root.clone());
        }
        if accepted.remember {
            let alias = runtime.state.lock().unwrap().peer.alias.clone();
            self.save_trust(TrustedPeer {
                fingerprint: entry.remote_fingerprint.clone(),
                alias,
                default_library_root: accepted.target.to_string_lossy().into_owned(),
                auto_accept: true,
                last_seen: now_ms(),
            })
            .await?;
        }
        self.update(&runtime, generation, true, |session| {
            session.status = "preparing".to_owned()
        });
        let weak = Arc::downgrade(self);
        let progress_runtime = runtime.clone();
        let progress = Arc::new(move |progress: ReceiveProgress| {
            if let Some(engine) = weak.upgrade() {
                let force = !progress.status.is_empty() && progress.status != "transferring";
                engine.update(&progress_runtime, generation, force, |session| {
                    if !progress.status.is_empty() {
                        session.status = progress.status;
                    }
                    session.transferred_bytes = progress.transferred_bytes;
                    session.disk_bytes = progress.disk_bytes;
                    session.installed_bytes = progress.installed_bytes;
                    session.installed_files = progress.installed_files;
                    session.completed_chunks = progress.completed_chunks;
                    session.cached_chunks = progress.cached_chunks;
                });
            }
        });
        let id = runtime.state.lock().unwrap().session.id.clone();
        let metrics = runtime.state.lock().unwrap().metrics.clone();
        let incoming = Incoming::prepare(
            plan,
            accepted.target,
            accepted.lua_root,
            id,
            resume,
            ReceiveContext {
                cancel: cancel.clone(),
                progress,
                metrics,
            },
        )
        .await?;
        let commit_runtime = runtime.clone();
        incoming.set_commit_guard(Arc::new(move || {
            let mut state = commit_runtime.state.lock().unwrap();
            if state.generation != generation
                || !state.running
                || state.stop_status.is_some()
                || state.cancel.is_cancelled()
            {
                return false;
            }
            state.session.status = "committing".to_owned();
            true
        }));
        ensure!(!cancel.is_cancelled(), "Transfer was cancelled");
        self.persist(&runtime).await?;
        self.update(&runtime, generation, true, |session| {
            session.status = "transferring".to_owned()
        });
        Ok(incoming)
    }

    pub(super) fn validate_target(&self, target: &Path) -> Result<()> {
        ensure!(
            target.is_absolute() && target.join("steamapps").is_dir(),
            "Select an existing Steam library"
        );
        let target = fs::canonicalize(target)?;
        let config = self.config();
        let allowed = config
            .library_roots
            .iter()
            .any(|root| fs::canonicalize(root).is_ok_and(|root| root == target));
        ensure!(
            allowed,
            "Selected Steam library is not configured on this device"
        );
        crate::receive::check_target(&target, &target.join("steamapps"))
    }

    fn receive_entry(
        &self,
        remote: &Remote,
        query: &SessionQuery,
    ) -> Result<Arc<ReceiveEntry>, HttpError> {
        crate::wire::validate_id(&query.session_id)?;
        let state = self.state.lock().unwrap();
        let entry = state
            .receiving
            .get(&query.session_id)
            .cloned()
            .or_else(|| {
                state
                    .receiving
                    .values()
                    .find(|entry| entry.remote_session_id == query.session_id)
                    .cloned()
            })
            .ok_or_else(|| error(StatusCode::CONFLICT, "Transfer is no longer active"))?;
        let valid = if query.session_id == entry.remote_session_id {
            query.token == entry.remote_token
        } else {
            query.token == entry.token
        };
        if remote.fingerprint != entry.remote_fingerprint || !valid {
            return Err(error(
                StatusCode::FORBIDDEN,
                "Invalid transfer token or device",
            ));
        }
        Ok(entry)
    }

    pub(crate) async fn upload(
        self: &Arc<Self>,
        remote: Remote,
        query: UploadQuery,
        headers: HeaderMap,
        body: Body,
    ) -> Result<(), HttpError> {
        let entry = self
            .state
            .lock()
            .unwrap()
            .receiving
            .get(&query.session_id)
            .cloned()
            .ok_or_else(|| error(StatusCode::CONFLICT, "Transfer is no longer active"))?;
        if remote.fingerprint != entry.remote_fingerprint
            || entry.tokens.get(&query.file_id) != Some(&query.token)
        {
            return Err(error(
                StatusCode::FORBIDDEN,
                "Invalid upload token or device",
            ));
        }
        let engine = self.clone();
        let tasks = entry.runtime.io_tasks.clone();
        tasks
            .spawn(async move { engine.upload_inner(entry, query, headers, body).await })
            .await
            .map_err(|failure| error(StatusCode::INTERNAL_SERVER_ERROR, failure))?
    }

    async fn upload_inner(
        self: &Arc<Self>,
        entry: Arc<ReceiveEntry>,
        query: UploadQuery,
        headers: HeaderMap,
        body: Body,
    ) -> Result<(), HttpError> {
        let _gate = entry.gate.read().await;
        let (plan, cancel, generation, compress, status) = {
            let state = entry.runtime.state.lock().unwrap();
            if state.generation != entry.generation {
                return Err(error(
                    StatusCode::CONFLICT,
                    "Upload belongs to an earlier transfer attempt",
                ));
            }
            (
                state.plan.clone().unwrap(),
                state.cancel.clone(),
                state.generation,
                state.session.compression_enabled,
                state.session.status.clone(),
            )
        };
        if cancel.is_cancelled() || status != "transferring" {
            return Err(error(
                StatusCode::CONFLICT,
                "Transfer is not accepting chunks",
            ));
        }
        let index = *entry
            .chunk_indices
            .get(&query.file_id)
            .ok_or_else(|| error(StatusCode::BAD_REQUEST, "Unknown game chunk"))?
            as usize;
        let chunk = &plan.chunks[index];
        let units = chunk.size.div_ceil(1024 * 1024).max(1) as u32;
        let metrics = entry.runtime.state.lock().unwrap().metrics.clone();
        let queue = metrics.span(crate::metrics::WorkMetric::QueueWait, 0);
        let _memory = tokio::select! { _ = cancel.cancelled() => return Err(error(StatusCode::CONFLICT, "Transfer was cancelled")),
        permit = self.memory.clone().acquire_many_owned(units) => permit.map_err(|e| error(StatusCode::INTERNAL_SERVER_ERROR, e))? };
        drop(queue);
        let _in_flight = metrics.in_flight(chunk.size);
        let encoding = headers
            .get("x-flsteamlua-encoding")
            .map(|v| v.to_str())
            .transpose()
            .map_err(|e| error(StatusCode::BAD_REQUEST, e))?
            .unwrap_or("raw");
        if encoding != "raw" && (encoding != "lz4" || !compress) {
            return Err(error(StatusCode::BAD_REQUEST, "Unsupported chunk encoding"));
        }
        let mut network = metrics.span(crate::metrics::WorkMetric::NetworkRequest, 0);
        let bytes = tokio::select! { _ = cancel.cancelled() => return Err(error(StatusCode::CONFLICT, "Transfer was cancelled")),
        bytes = tokio::time::timeout(Duration::from_secs(60), to_bytes(body, chunk.size as usize + 64)) => bytes.map_err(|_| {metrics.timeout();error(StatusCode::REQUEST_TIMEOUT, "Upload stalled")})?.map_err(|e| error(StatusCode::BAD_REQUEST, e))? };
        let network_bytes = bytes.len() as u64;
        network.set_bytes(network_bytes);
        drop(network);
        let bytes = if encoding == "lz4" {
            let size = chunk.size as usize;
            let metrics = metrics.clone();
            tokio::task::spawn_blocking(move || {
                let _span = metrics.span(crate::metrics::WorkMetric::Decompression, size as u64);
                lz4_flex::block::decompress(&bytes, size)
            })
            .await
            .map_err(|e| error(StatusCode::INTERNAL_SERVER_ERROR, e))?
            .map(bytes::Bytes::from)
            .map_err(|e| error(StatusCode::UNPROCESSABLE_ENTITY, e))?
        } else {
            bytes
        };
        ensure_http(bytes.len() as u64 == chunk.size, "Chunk length mismatch")?;
        let incoming = entry
            .incoming
            .lock()
            .await
            .clone()
            .ok_or_else(|| error(StatusCode::CONFLICT, "Receive preparation is incomplete"))?;
        incoming
            .write_chunk(index as u32, bytes)
            .await
            .map_err(|e| error(StatusCode::UNPROCESSABLE_ENTITY, e))?;
        self.update(&entry.runtime, generation, false, |session| {
            session.network_bytes += network_bytes;
            session.raw_network_bytes += chunk.size;
        });
        Ok(())
    }

    pub(crate) fn remote_status(
        &self,
        remote: Remote,
        query: SessionQuery,
    ) -> Result<Session, HttpError> {
        if let Ok(entry) = self.receive_entry(&remote, &query) {
            return Ok(self.snapshot(&entry.runtime));
        }
        let runtime = self.session(&query.session_id)?;
        let state = runtime.state.lock().unwrap();
        let expected = state.control_token.as_ref();
        if state.peer.fingerprint != remote.fingerprint || expected != Some(&query.token) {
            return Err(error(
                StatusCode::FORBIDDEN,
                "Invalid transfer token or device",
            ));
        }
        drop(state);
        Ok(self.snapshot(&runtime))
    }

    pub(crate) async fn cancel_remote(
        self: &Arc<Self>,
        remote: Remote,
        query: SessionQuery,
    ) -> Result<Session, HttpError> {
        let mode = match query.action.as_str() {
            "" | "cancel" => "cancelled",
            "pause" => "paused",
            _ => {
                return Err(error(
                    StatusCode::BAD_REQUEST,
                    "Invalid transfer control action",
                ));
            }
        };
        crate::wire::validate_id(&query.session_id)?;
        crate::wire::validate_id(&query.token)?;
        let known = {
            let state = self.state.lock().unwrap();
            state.sessions.contains_key(&query.session_id)
                || state
                    .receiving
                    .values()
                    .any(|entry| entry.remote_session_id == query.session_id)
        };
        if !known {
            let mut state = self.state.lock().unwrap();
            if state.cancelled_offers.len() >= 512 {
                return Err(error(
                    StatusCode::TOO_MANY_REQUESTS,
                    "Too many stopped offers",
                ));
            }
            state.cancelled_offers.insert(
                (query.session_id.clone(), query.token, remote.fingerprint),
                (mode.to_owned(), now_ms()),
            );
            return Ok(Session {
                id: query.session_id,
                status: mode.to_owned(),
                ..Session::default()
            });
        }
        let status = self.remote_status(remote, query)?;
        self.stop(&status.id, mode, false)
            .await
            .map_err(HttpError::from)
    }

    pub(crate) async fn finish_remote(
        self: &Arc<Self>,
        remote: Remote,
        query: SessionQuery,
    ) -> Result<(), HttpError> {
        let entry = self.receive_entry(&remote, &query)?;
        let (generation, cancel) = {
            let mut state = entry.runtime.state.lock().unwrap();
            if matches!(
                state.session.status.as_str(),
                "verifying" | "waitingForSteamExit" | "committing" | "completed"
            ) {
                return Ok(());
            }
            if state.stop_status.is_some() {
                return Err(error(StatusCode::CONFLICT, "Transfer was stopped"));
            }
            state.session.status = "verifying".to_owned();
            (state.generation, state.cancel.clone())
        };
        if cancel.is_cancelled() {
            return Err(error(StatusCode::CONFLICT, "Transfer was cancelled"));
        }
        self.update(&entry.runtime, generation, true, |s| {
            s.status = "verifying".to_owned()
        });
        let engine = self.clone();
        self.workers.spawn(async move {
            let _gate = entry.gate.write().await;
            let incoming = entry.incoming.lock().await.clone();
            let outcome = if let Some(incoming) = incoming {
                let session = engine.snapshot(&entry.runtime);
                let key = format!("{}:{}", session.target_library.to_ascii_lowercase(), session.app_id);
                let install = {
                    let mut locks = engine.install_locks.lock().unwrap();
                    let lock = locks.get(&key).and_then(std::sync::Weak::upgrade).unwrap_or_else(|| Arc::new(tokio::sync::Mutex::new(())));
                    locks.insert(key, Arc::downgrade(&lock)); lock
                };
                let lock = tokio::select! { _ = cancel.cancelled() => None, guard = install.lock() => Some(guard) };
                if let Some(_lock) = lock { incoming.finish(engine.config().skip_steam_running_check).await }
                else { Err(anyhow::anyhow!("Transfer was cancelled")) }
            } else { Err(anyhow::anyhow!("Receive staging is unavailable")) };
            let stopped = entry.runtime.state.lock().unwrap().stop_status.clone();
            let status = stopped.unwrap_or_else(|| if outcome.is_ok() { "completed".to_owned() } else { "failed".to_owned() });
            engine.finish_receive(&entry, generation, &status, outcome.err().map(|e| e.to_string())).await;
        });
        Ok(())
    }

    pub(super) async fn finish_receive(
        self: &Arc<Self>,
        entry: &Arc<ReceiveEntry>,
        generation: u64,
        status: &str,
        failure: Option<String>,
    ) {
        {
            let state = entry.runtime.state.lock().unwrap();
            if state.generation != generation || !state.running {
                return;
            }
        }
        if let Some(incoming) = entry.incoming.lock().await.take()
            && let Err(error) = incoming.close(status == "cancelled").await
        {
            eprintln!("Receive cleanup failed: {error}");
        }
        let id = entry.runtime.state.lock().unwrap().session.id.clone();
        {
            let mut state = self.state.lock().unwrap();
            if state
                .receiving
                .get(&id)
                .is_some_and(|current| Arc::ptr_eq(current, entry))
            {
                state.receiving.remove(&id);
            }
        }
        {
            let mut state = entry.runtime.state.lock().unwrap();
            if state.generation != generation {
                return;
            }
            state.session.status = status.to_owned();
            state.session.speed = 0.0;
            state.session.disk_speed = 0.0;
            state.session.error = if status == "failed" {
                failure.unwrap_or_default()
            } else {
                String::new()
            };
            state.metrics.phase(status);
            state.session.metrics = state.metrics.snapshot();
        }
        if let Err(error) = self.persist(&entry.runtime).await {
            eprintln!("Cannot save receive history: {error}");
        }
        let data = self.snapshot(&entry.runtime);
        let _ = self.emit_required("session.updated", data).await;
        self.final_report(&entry.runtime, generation).await;
        {
            let mut state = entry.runtime.state.lock().unwrap();
            state.running = false;
            state.cancel.cancel();
        }
        entry.runtime.done.notify_waiters();
    }
}

fn ensure_http(condition: bool, message: &str) -> Result<(), HttpError> {
    if condition {
        Ok(())
    } else {
        Err(error(StatusCode::BAD_REQUEST, message))
    }
}
