use super::*;
use crate::{
    ENGINE_PROTOCOL, LAN_PROTOCOL,
    model::{BatchActionResult, BatchSessionError, GameInput},
    runtime::AcceptDecision,
};
use serde::Deserialize;

#[derive(Deserialize)]
#[serde(rename_all = "camelCase")]
struct SendInput {
    plan_id: String,
    #[serde(default)]
    peer_id: String,
    #[serde(default)]
    peer_ids: Vec<String>,
    #[serde(default)]
    selected_optional_ids: Vec<String>,
    #[serde(default)]
    compression_enabled: bool,
}

impl Engine {
    pub async fn execute(self: &Arc<Self>, method: &str, params: Value) -> Result<Value> {
        ensure!(
            !self.closed.load(Ordering::Acquire) || method == "hello",
            "Transfer engine is closed"
        );
        match method {
            "hello" => Ok(
                json!({"engineProtocol": ENGINE_PROTOCOL, "lanProtocol": LAN_PROTOCOL, "implementation":"rust", "version":env!("CARGO_PKG_VERSION")}),
            ),
            "configure" => self.configure(serde_json::from_value(params)?).await,
            "discovery.start" => {
                let config = self.config();
                let mut network = self.network.lock().await;
                let network = network
                    .as_mut()
                    .context("Transfer engine is not configured")?;
                if network.discovery.is_none() {
                    let address = config.multicast_address.parse()?;
                    let socket = multicast_socket(address, config.discovery_port)?;
                    network.discovery =
                        Some(self.launch_discovery(socket, address, config.discovery_port));
                }
                Ok(json!({"running":true}))
            }
            "discovery.stop" => {
                if let Some(network) = self.network.lock().await.as_mut()
                    && let Some((cancel, task)) = network.discovery.take()
                {
                    cancel.cancel();
                    let _ = task.await;
                }
                Ok(json!({"running":false}))
            }
            "peer.probe" => {
                let address = string(&params, "address")?;
                let port: u16 = serde_json::from_value(
                    params
                        .get("port")
                        .cloned()
                        .context("Device port is required")?,
                )?;
                Ok(serde_json::to_value(
                    self.probe(address, port, None).await?,
                )?)
            }
            "plan.prepare" => {
                let game: GameInput = serde_json::from_value(params)?;
                let config = self.config();
                let plan = tokio::task::spawn_blocking(move || crate::plan::build(&config, game))
                    .await??;
                let summary = crate::plan::summary(&plan);
                self.state
                    .lock()
                    .unwrap()
                    .plans
                    .insert(plan.id.clone(), Arc::new(plan));
                self.emit("plan.ready", &summary);
                Ok(serde_json::to_value(summary)?)
            }
            "plan.discard" => {
                self.state
                    .lock()
                    .unwrap()
                    .plans
                    .remove(&string(&params, "planId")?);
                Ok(json!({"discarded":true}))
            }
            "session.list" => {
                let sessions: Vec<_> = self
                    .state
                    .lock()
                    .unwrap()
                    .sessions
                    .values()
                    .cloned()
                    .collect();
                let mut sessions: Vec<_> = sessions.iter().map(|r| self.snapshot(r)).collect();
                sessions.sort_by(|a, b| b.created_at.cmp(&a.created_at).then(a.id.cmp(&b.id)));
                Ok(json!({"sessions":sessions}))
            }
            "send.start" | "send.batch.start" => {
                let input: SendInput = serde_json::from_value(params)?;
                let peers = if method == "send.start" {
                    vec![input.peer_id]
                } else {
                    input.peer_ids
                };
                let result = self
                    .start_batch(
                        input.plan_id,
                        peers,
                        input.selected_optional_ids,
                        input.compression_enabled,
                    )
                    .await?;
                if method == "send.start" {
                    Ok(serde_json::to_value(
                        result.sessions.into_iter().next().unwrap(),
                    )?)
                } else {
                    Ok(serde_json::to_value(result)?)
                }
            }
            "session.pause" | "session.cancel" => {
                let status = if method == "session.pause" {
                    "paused"
                } else {
                    "cancelled"
                };
                Ok(serde_json::to_value(
                    self.stop(&string(&params, "sessionId")?, status, true)
                        .await?,
                )?)
            }
            "session.resume" => Ok(serde_json::to_value(
                self.resume(&string(&params, "sessionId")?).await?,
            )?),
            "batch.pause" | "batch.resume" | "batch.cancel" => {
                let id = string(&params, "batchId")?;
                let sessions: Vec<_> = self
                    .state
                    .lock()
                    .unwrap()
                    .sessions
                    .values()
                    .filter(|r| r.state.lock().unwrap().session.batch_id == id)
                    .cloned()
                    .collect();
                ensure!(!sessions.is_empty(), "Unknown transfer batch");
                let mut result = BatchActionResult {
                    batch_id: id,
                    ..BatchActionResult::default()
                };
                for runtime in sessions {
                    let id = runtime.state.lock().unwrap().session.id.clone();
                    let action = if method == "batch.resume" {
                        self.resume(&id).await
                    } else {
                        self.stop(
                            &id,
                            if method == "batch.pause" {
                                "paused"
                            } else {
                                "cancelled"
                            },
                            true,
                        )
                        .await
                    };
                    match action {
                        Ok(session) => result.sessions.push(session),
                        Err(error) => result.errors.push(BatchSessionError {
                            session_id: id,
                            error: error.to_string(),
                        }),
                    }
                }
                Ok(serde_json::to_value(result)?)
            }
            "offer.accept" => {
                let id = string(&params, "sessionId")?;
                let target = PathBuf::from(string(&params, "targetLibrary")?);
                self.validate_target(&target)?;
                let lua_root = PathBuf::from(string(&params, "luaRoot")?);
                ensure!(lua_root.is_absolute(), "Absolute Lua directory is required");
                let remember = bool_param(&params, "remember", false)?;
                let entry = self
                    .state
                    .lock()
                    .unwrap()
                    .receiving
                    .get(&id)
                    .cloned()
                    .context("Offer is no longer available")?;
                let decision = entry
                    .decision
                    .lock()
                    .unwrap()
                    .take()
                    .context("Offer decision has already been submitted")?;
                decision
                    .send(AcceptDecision {
                        accepted: true,
                        target,
                        lua_root,
                        remember,
                        reason: String::new(),
                    })
                    .map_err(|_| anyhow::anyhow!("Offer is no longer available"))?;
                Ok(json!({"accepted":true}))
            }
            "offer.reject" => {
                let id = string(&params, "sessionId")?;
                let reason = params
                    .get("reason")
                    .map(|r| serde_json::from_value(r.clone()))
                    .transpose()?
                    .unwrap_or_else(String::new);
                let entry = self
                    .state
                    .lock()
                    .unwrap()
                    .receiving
                    .get(&id)
                    .cloned()
                    .context("Offer is no longer available")?;
                let decision = entry
                    .decision
                    .lock()
                    .unwrap()
                    .take()
                    .context("Offer decision has already been submitted")?;
                decision
                    .send(AcceptDecision {
                        accepted: false,
                        target: PathBuf::new(),
                        lua_root: PathBuf::new(),
                        remember: false,
                        reason,
                    })
                    .map_err(|_| anyhow::anyhow!("Offer is no longer available"))?;
                Ok(json!({"accepted":false}))
            }
            "trust.set" => {
                if bool_param(&params, "remove", false)? {
                    let mut fingerprint = string(&params, "fingerprint")?;
                    crate::wire::validate_fingerprint(&fingerprint)?;
                    fingerprint.make_ascii_lowercase();
                    self.state.lock().unwrap().trusted.remove(&fingerprint);
                    self.persist_trusted().await?;
                } else {
                    let peer: TrustedPeer = serde_json::from_value(
                        params
                            .get("peer")
                            .cloned()
                            .context("Trusted device is required")?,
                    )?;
                    self.save_trust(peer).await?;
                }
                let trusted: Vec<_> = self
                    .state
                    .lock()
                    .unwrap()
                    .trusted
                    .values()
                    .cloned()
                    .collect();
                Ok(json!({"trusted":trusted}))
            }
            "history.clear" => self.clear_history(params).await,
            "cache.stats" => self.cache_stats().await,
            "cache.clear" => {
                ensure!(
                    !self.state.lock().unwrap().sessions.values().any(|r| r
                        .state
                        .lock()
                        .unwrap()
                        .running),
                    "Cannot clear transfer staging while transfers are active"
                );
                *self.chunks.lock().unwrap() = ChunkCache::default();
                let config = self.config();
                for root in config.library_roots {
                    let root = PathBuf::from(root);
                    let staging = root.join("steamapps/.flsteamlua-staging");
                    crate::receive::check_target(&root, &staging)?;
                    if staging.exists() {
                        tokio::fs::remove_dir_all(staging).await?;
                    }
                }
                Ok(json!({"cleared":true}))
            }
            "shutdown" => {
                self.close().await?;
                Ok(json!({"stopping":true}))
            }
            _ => anyhow::bail!("Unknown engine method: {method}"),
        }
    }

    pub(super) async fn stop(
        self: &Arc<Self>,
        id: &str,
        status: &str,
        notify: bool,
    ) -> Result<Session> {
        let runtime = self.session(id)?;
        let _control = runtime.control.lock().await;
        let (direction, generation, batch_id, running) = {
            let mut state = runtime.state.lock().unwrap();
            if state.session.status == "committing" || terminal(&state.session.status) {
                drop(state);
                return Ok(self.snapshot(&runtime));
            }
            state.stop_status = Some(status.to_owned());
            state.cancel.cancel();
            (
                state.session.direction.clone(),
                state.generation,
                state.session.batch_id.clone(),
                state.running,
            )
        };
        if !batch_id.is_empty()
            && let Some(batch) = self.state.lock().unwrap().batches.get(&batch_id).cloned()
            && batch.members.lock().unwrap().iter().all(|r| {
                let s = r.state.lock().unwrap();
                s.stop_status.is_some() || terminal(&s.session.status)
            })
        {
            batch.cancel.cancel();
        }
        if notify {
            self.notify_stop(&runtime, status).await;
        }
        if direction == "receive" && running {
            let entry = self.state.lock().unwrap().receiving.get(id).cloned();
            if let Some(entry) = entry {
                entry.decision.lock().unwrap().take();
                let _gate = entry.gate.write().await;
                if entry.incoming.lock().await.is_some() {
                    self.finish_receive(&entry, generation, status, None).await;
                }
            }
        }
        runtime.wait().await;
        {
            let mut state = runtime.state.lock().unwrap();
            state.session.status = status.to_owned();
            state.session.error.clear();
            state.session.speed = 0.0;
            state.session.disk_speed = 0.0;
            if status == "cancelled" {
                state.plan = None;
            }
        }
        self.persist(&runtime).await?;
        let session = self.snapshot(&runtime);
        self.emit_required("session.updated", &session).await?;
        Ok(session)
    }

    pub(super) async fn resume(self: &Arc<Self>, id: &str) -> Result<Session> {
        let _launch = self.launch_lock.lock().await;
        let runtime = self.session(id)?;
        let _control = runtime.control.lock().await;
        runtime.wait().await;
        let (plan, peer) = {
            let mut state = runtime.state.lock().unwrap();
            ensure!(
                state.session.direction == "send",
                "Resume this transfer from the sending device"
            );
            ensure!(
                matches!(
                    state.session.status.as_str(),
                    "paused" | "failed" | "rejected"
                ),
                "Transfer cannot be resumed"
            );
            let plan = state
                .plan
                .clone()
                .context("Transfer plan is no longer available")?;
            state.session.status = "queued".to_owned();
            state.session.error.clear();
            state.session.message.clear();
            state.session.network_bytes = 0;
            state.session.raw_network_bytes = 0;
            state.session.disk_bytes = 0;
            state.stop_status = None;
            (plan, state.peer.clone())
        };
        self.launch_send(runtime.clone(), peer, plan, None);
        self.persist(&runtime).await?;
        Ok(self.snapshot(&runtime))
    }

    pub(super) async fn notify_stop(&self, runtime: &Runtime, status: &str) {
        let (peer, remote_id, token) = {
            let state = runtime.state.lock().unwrap();
            (
                state.peer.clone(),
                state
                    .remote_session_id
                    .clone()
                    .unwrap_or_else(|| state.session.id.clone()),
                state.remote_token.clone(),
            )
        };
        let Some(token) = token else {
            return;
        };
        let Ok(client) = self.client(&peer) else {
            return;
        };
        let url = peer_url(&peer, "/api/localsend/v2/cancel");
        let action = if status == "cancelled" {
            "cancel"
        } else {
            "pause"
        };
        let response = client
            .post(url)
            .query(&[
                ("sessionId", remote_id),
                ("token", token),
                ("action", action.to_owned()),
            ])
            .timeout(Duration::from_secs(3))
            .send()
            .await;
        if let Err(error) = response {
            eprintln!("Cannot notify transfer stop: {}", error.without_url());
        }
    }

    pub(super) async fn save_trust(&self, mut peer: TrustedPeer) -> Result<()> {
        crate::wire::validate_fingerprint(&peer.fingerprint)?;
        peer.fingerprint.make_ascii_lowercase();
        if !peer.default_library_root.is_empty() {
            self.validate_target(Path::new(&peer.default_library_root))?;
        }
        peer.last_seen = now_ms();
        self.state
            .lock()
            .unwrap()
            .trusted
            .insert(peer.fingerprint.clone(), peer);
        self.persist_trusted().await
    }

    async fn persist_trusted(&self) -> Result<()> {
        let _store = self.store_lock.lock().await;
        let peers: Vec<_> = self
            .state
            .lock()
            .unwrap()
            .trusted
            .values()
            .cloned()
            .collect();
        let payload = serde_json::to_vec(&peers)?;
        let root = self.root.clone();
        tokio::task::spawn_blocking(move || -> Result<()> {
            let temp = root.join("trusted.tmp");
            fs::write(&temp, payload)?;
            crate::receive::replace_file(&temp, &root.join("trusted.json"))
        })
        .await??;
        let mut state = self.state.lock().unwrap();
        let trusted = state.trusted.clone();
        for peer in state.peers.values_mut() {
            peer.trusted = trusted.contains_key(&peer.fingerprint);
        }
        let peers = sorted_peers(&state.peers);
        drop(state);
        self.emit("peers.changed", peers);
        Ok(())
    }

    async fn clear_history(&self, params: Value) -> Result<Value> {
        let _launch = self.launch_lock.lock().await;
        let _store = self.store_lock.lock().await;
        let selected: Option<Vec<String>> = params
            .get("sessionIds")
            .cloned()
            .map(serde_json::from_value)
            .transpose()?;
        let entries: Vec<_> = self
            .state
            .lock()
            .unwrap()
            .sessions
            .values()
            .cloned()
            .collect();
        let mut removed = Vec::new();
        for runtime in &entries {
            let state = runtime.state.lock().unwrap();
            if state.running
                || !terminal(&state.session.status)
                || selected
                    .as_ref()
                    .is_some_and(|ids| !ids.contains(&state.session.id))
            {
                continue;
            }
            if !state.session.batch_id.is_empty()
                && entries.iter().any(|r| {
                    if Arc::ptr_eq(r, runtime) {
                        return false;
                    }
                    let other = r.state.lock().unwrap();
                    other.session.batch_id == state.session.batch_id
                        && (other.running || !terminal(&other.session.status))
                })
            {
                continue;
            }
            removed.push(state.session.id.clone());
        }
        for id in &removed {
            let path = self.root.join("history").join(format!("{id}.json"));
            match tokio::fs::remove_file(path).await {
                Ok(()) => {}
                Err(error) if error.kind() == std::io::ErrorKind::NotFound => {}
                Err(error) => return Err(error.into()),
            }
        }
        let mut state = self.state.lock().unwrap();
        for id in &removed {
            if let Some(runtime) = state.sessions.remove(id) {
                runtime.state.lock().unwrap().history_removed = true;
            }
        }
        state.batches.retain(|_, b| {
            !b.members
                .lock()
                .unwrap()
                .iter()
                .all(|r| r.state.lock().unwrap().history_removed)
        });
        let revision = self.revision.fetch_add(1, Ordering::Relaxed) + 1;
        Ok(json!({"removedIds": removed, "revision":revision}))
    }

    async fn cache_stats(&self) -> Result<Value> {
        let roots = self.config().library_roots;
        let (bytes, files) = tokio::task::spawn_blocking(move || -> Result<(u64, u64)> {
            let mut bytes = 0;
            let mut files = 0;
            for root in roots {
                let root = PathBuf::from(root);
                let staging = root.join("steamapps/.flsteamlua-staging");
                crate::receive::check_target(&root, &staging)?;
                if !staging.exists() {
                    continue;
                }
                for entry in walkdir::WalkDir::new(staging).follow_links(false) {
                    let entry = entry?;
                    if entry.file_type().is_file() {
                        bytes += entry.metadata()?.len();
                        files += 1;
                    }
                }
            }
            Ok((bytes, files))
        })
        .await??;
        Ok(json!({"bytes":bytes,"files":files}))
    }
}

pub(super) fn string(params: &Value, key: &str) -> Result<String> {
    let value = params
        .get(key)
        .and_then(Value::as_str)
        .with_context(|| format!("{key} must be a string"))?;
    ensure!(!value.trim().is_empty(), "{key} is required");
    Ok(value.to_owned())
}

fn bool_param(params: &Value, key: &str, default: bool) -> Result<bool> {
    params
        .get(key)
        .map(|v| {
            v.as_bool()
                .with_context(|| format!("{key} must be a boolean"))
        })
        .unwrap_or(Ok(default))
}

pub(super) fn peer_url(peer: &Peer, route: &str) -> String {
    let address: std::net::IpAddr = peer.address.parse().expect("validated device address");
    format!(
        "https://{}{route}",
        std::net::SocketAddr::new(address, peer.port)
    )
}

pub(super) fn selected_bytes(plan: &Plan) -> u64 {
    plan.files
        .iter()
        .filter(|f| f.selected)
        .map(|f| f.size)
        .sum()
}
