mod incoming;
mod report;
mod rpc;
mod send;

use crate::{
    identity::Identity,
    model::{Config, Peer, Plan, Session, TrustedPeer},
    runtime::{ReceiveEntry, Runtime, SavedSession, terminal},
    transport,
    wire::DeviceInfo,
};
use anyhow::{Context, Result, ensure};
use fs2::FileExt;
use serde_json::{Value, json};
use std::{
    collections::{HashMap, VecDeque},
    fs::{self, File, OpenOptions},
    net::Ipv4Addr,
    path::{Path, PathBuf},
    sync::{
        Arc, Mutex,
        atomic::{AtomicBool, AtomicU64, Ordering},
    },
    time::{Duration, Instant, SystemTime, UNIX_EPOCH},
};
use tokio::{
    net::{TcpListener, UdpSocket},
    sync::{OnceCell, Semaphore, mpsc},
    task::JoinHandle,
};
use tokio_util::sync::CancellationToken;

#[derive(Clone, Debug)]
pub struct Event {
    pub name: String,
    pub data: Value,
}

pub(super) struct Network {
    cancel: CancellationToken,
    server: JoinHandle<()>,
    discovery: Option<(CancellationToken, JoinHandle<()>)>,
}

pub(super) struct Batch {
    pub id: String,
    pub plan: Arc<Plan>,
    pub prepared: OnceCell<Result<Arc<Plan>, String>>,
    pub ready: tokio::sync::Notify,
    pub cancel: CancellationToken,
    pub members: Mutex<Vec<Arc<Runtime>>>,
}

pub(super) struct CachedChunk {
    raw: bytes::Bytes,
    encoded: Option<bytes::Bytes>,
}

#[derive(Default)]
pub(super) struct ChunkCache {
    values: HashMap<String, ChunkCell>,
    order: VecDeque<String>,
    bytes: u64,
}

type ChunkCell = Arc<OnceCell<Result<Arc<CachedChunk>, String>>>;

#[derive(Default)]
pub(super) struct SourceFiles {
    files: HashMap<PathBuf, (Arc<File>, u64)>,
    clock: u64,
}

#[derive(Default)]
pub(super) struct State {
    config: Config,
    peers: HashMap<String, Peer>,
    trusted: HashMap<String, TrustedPeer>,
    plans: HashMap<String, Arc<Plan>>,
    sessions: HashMap<String, Arc<Runtime>>,
    batches: HashMap<String, Arc<Batch>>,
    receiving: HashMap<String, Arc<ReceiveEntry>>,
    cancelled_offers: HashMap<(String, String, String), (String, i64)>,
}

pub struct Engine {
    pub(crate) identity: Arc<Identity>,
    pub(super) root: PathBuf,
    _instance: File,
    pub(super) state: Mutex<State>,
    pub(super) lifecycle: CancellationToken,
    pub(super) closed: AtomicBool,
    events: mpsc::Sender<Event>,
    pub(super) revision: AtomicU64,
    pub(super) network: tokio::sync::Mutex<Option<Network>>,
    pub(super) configure_lock: tokio::sync::Mutex<()>,
    pub(super) launch_lock: tokio::sync::Mutex<()>,
    pub(super) store_lock: tokio::sync::Mutex<()>,
    pub(super) memory: Arc<Semaphore>,
    pub(super) chunks: Mutex<ChunkCache>,
    pub(super) clients: Mutex<HashMap<String, reqwest::Client>>,
    pub(super) install_locks: Mutex<HashMap<String, std::sync::Weak<tokio::sync::Mutex<()>>>>,
    pub(super) workers: tokio_util::task::TaskTracker,
    pub(crate) preparations: Arc<Semaphore>,
    pub(super) source_files: Mutex<SourceFiles>,
}

impl Engine {
    pub fn new(data_dir: &Path) -> Result<(Arc<Self>, mpsc::Receiver<Event>)> {
        ensure!(
            data_dir.is_absolute(),
            "Absolute engine data directory is required"
        );
        fs::create_dir_all(data_dir)?;
        let root = fs::canonicalize(data_dir)?;
        let instance = OpenOptions::new()
            .create(true)
            .truncate(false)
            .read(true)
            .write(true)
            .open(root.join("engine.lock"))?;
        instance
            .try_lock_exclusive()
            .context("Another transfer engine is using this data directory")?;
        let identity = Identity::load(&root.join("identity"))?;
        let (events, receiver) = mpsc::channel(512);
        let engine = Arc::new(Self {
            identity,
            root,
            _instance: instance,
            state: Mutex::new(State::default()),
            lifecycle: CancellationToken::new(),
            closed: AtomicBool::new(false),
            events,
            revision: AtomicU64::new(0),
            network: tokio::sync::Mutex::new(None),
            configure_lock: tokio::sync::Mutex::new(()),
            launch_lock: tokio::sync::Mutex::new(()),
            store_lock: tokio::sync::Mutex::new(()),
            memory: Arc::new(Semaphore::new(64)),
            chunks: Mutex::new(ChunkCache::default()),
            clients: Mutex::new(HashMap::new()),
            install_locks: Mutex::new(HashMap::new()),
            workers: tokio_util::task::TaskTracker::new(),
            preparations: Arc::new(Semaphore::new(4)),
            source_files: Mutex::new(SourceFiles::default()),
        });
        engine.load_history()?;
        Ok((engine, receiver))
    }

    pub fn info(&self, announce: bool) -> DeviceInfo {
        let config = self.config();
        DeviceInfo {
            alias: config.display_name,
            version: "2.2".to_owned(),
            device_model: "Windows".to_owned(),
            device_type: "desktop".to_owned(),
            fingerprint: self.identity.fingerprint.clone(),
            port: config.port,
            protocol: "https".to_owned(),
            download: false,
            announce,
            fl_steam_lua: 1,
            receiving: config.receive_enabled,
        }
    }

    pub(super) fn config(&self) -> Config {
        self.state.lock().unwrap().config.clone()
    }

    pub(super) fn emit(&self, name: &str, data: impl serde::Serialize) {
        if self.closed.load(Ordering::Acquire) {
            return;
        }
        match serde_json::to_value(data) {
            Ok(data) => {
                if self
                    .events
                    .try_send(Event {
                        name: name.to_owned(),
                        data,
                    })
                    .is_err()
                {
                    eprintln!("Transfer event queue is full: {name}");
                }
            }
            Err(error) => eprintln!("Cannot encode transfer event: {error}"),
        }
    }

    pub(super) async fn emit_required(
        &self,
        name: &str,
        data: impl serde::Serialize,
    ) -> Result<()> {
        if self.closed.load(Ordering::Acquire) {
            return Ok(());
        }
        self.events
            .send(Event {
                name: name.to_owned(),
                data: serde_json::to_value(data)?,
            })
            .await
            .map_err(|_| anyhow::anyhow!("Transfer event consumer is closed"))
    }

    pub(super) fn snapshot(&self, runtime: &Runtime) -> Session {
        let mut state = runtime.state.lock().unwrap();
        state.session.metrics = state.metrics.snapshot();
        state.session.revision = self.revision.fetch_add(1, Ordering::Relaxed) + 1;
        state.session.clone()
    }

    pub(super) fn update(
        &self,
        runtime: &Runtime,
        generation: u64,
        force: bool,
        change: impl FnOnce(&mut Session),
    ) {
        let (data, log_phase) = {
            let mut state = runtime.state.lock().unwrap();
            if state.generation != generation
                || state.history_removed
                || state.stop_status.is_some()
            {
                return;
            }
            let previous = state.session.status.clone();
            change(&mut state.session);
            state.metrics.phase(metric_phase(&state.session));
            state.session.metrics = state.metrics.snapshot();
            let log_phase = state.report_enabled && previous != state.session.status;
            if !force && state.last_emit.elapsed() < Duration::from_millis(100) {
                return;
            }
            let elapsed = state.last_progress.elapsed().as_secs_f64();
            if elapsed > 0.0 {
                let speed =
                    state.session.network_bytes.saturating_sub(state.last_bytes) as f64 / elapsed;
                let disk_speed = state
                    .session
                    .disk_bytes
                    .saturating_sub(state.last_disk_bytes) as f64
                    / elapsed;
                state.session.speed = if state.session.status == "transferring" {
                    speed
                } else {
                    0.0
                };
                state.session.disk_speed = disk_speed;
                state.session.peak_speed = state.session.peak_speed.max(speed);
            }
            state.last_bytes = state.session.network_bytes;
            state.last_disk_bytes = state.session.disk_bytes;
            state.last_progress = Instant::now();
            state.last_emit = Instant::now();
            state.session.revision = self.revision.fetch_add(1, Ordering::Relaxed) + 1;
            (state.session.clone(), log_phase)
        };
        self.emit("session.updated", &data);
        if log_phase {
            self.emit(
                "task.log",
                json!({"sessionId":data.id,"message":format!("Transfer phase: {}",data.status)}),
            );
        }
    }

    pub(super) fn session(&self, id: &str) -> Result<Arc<Runtime>> {
        self.state
            .lock()
            .unwrap()
            .sessions
            .get(id)
            .cloned()
            .context("Unknown transfer session")
    }

    pub(super) fn peer(&self, id: &str) -> Result<Peer> {
        self.state
            .lock()
            .unwrap()
            .peers
            .get(&id.to_ascii_lowercase())
            .cloned()
            .context("Transfer device is no longer available")
    }

    pub fn register_peer(&self, mut info: DeviceInfo, address: String) -> Result<Peer> {
        info.validate()?;
        info.fingerprint.make_ascii_lowercase();
        ensure!(
            info.fingerprint != self.identity.fingerprint,
            "Cannot transfer to this device"
        );
        let mut state = self.state.lock().unwrap();
        let peer = Peer {
            id: info.fingerprint.clone(),
            alias: info.alias,
            address,
            port: info.port,
            fingerprint: info.fingerprint,
            trusted: false,
            last_seen: now_ms(),
        };
        let mut peer = peer;
        peer.trusted = state.trusted.contains_key(&peer.fingerprint);
        if info.receiving {
            state.peers.insert(peer.id.clone(), peer.clone());
        } else {
            state.peers.remove(&peer.id);
        }
        let peers = sorted_peers(&state.peers);
        drop(state);
        self.emit("peers.changed", peers);
        Ok(peer)
    }

    pub(super) fn client(&self, peer: &Peer) -> Result<reqwest::Client> {
        let key = format!("{}@{}:{}", peer.fingerprint, peer.address, peer.port);
        let mut clients = self.clients.lock().unwrap();
        if let Some(client) = clients.get(&key) {
            return Ok(client.clone());
        }
        let client = self.identity.client(Some(peer.fingerprint.clone()))?;
        clients.insert(key, client.clone());
        Ok(client)
    }

    pub(super) async fn configure(self: &Arc<Self>, mut config: Config) -> Result<Value> {
        let _configuration = self.configure_lock.lock().await;
        let _launch = self.launch_lock.lock().await;
        ensure!(
            !self.closed.load(Ordering::Acquire),
            "Transfer engine is closed"
        );
        config.display_name = config.display_name.trim().to_owned();
        ensure!(
            !config.display_name.is_empty()
                && config.display_name.len() <= 256
                && !config.display_name.chars().any(char::is_control),
            "Invalid device name"
        );
        ensure!(
            config.port > 0 && config.discovery_port > 0,
            "Network ports must be between 1 and 65535"
        );
        ensure!(
            (1..=16).contains(&config.parallel_streams),
            "Parallel transfers must be between 1 and 16"
        );
        let address: Ipv4Addr = config
            .multicast_address
            .parse()
            .context("Invalid multicast address")?;
        ensure!(
            address.is_multicast(),
            "Discovery address must be an IPv4 multicast address"
        );
        ensure!(
            Path::new(&config.data_dir).is_absolute()
                && fs::canonicalize(&config.data_dir)? == self.root,
            "Configured data directory does not match this engine"
        );
        for root in &config.library_roots {
            ensure!(
                Path::new(root).is_absolute(),
                "Absolute Steam library path is required"
            );
        }
        if !config.lua_root.is_empty() {
            ensure!(
                Path::new(&config.lua_root).is_absolute(),
                "Absolute Lua directory is required"
            );
        }
        let previous = self.config();
        let network_changed = previous.port != config.port
            || previous.discovery_port != config.discovery_port
            || previous.multicast_address != config.multicast_address;
        if network_changed {
            ensure!(
                !self.state.lock().unwrap().sessions.values().any(|r| {
                    let state = r.state.lock().unwrap();
                    state.running || !terminal(&state.session.status)
                }),
                "Network settings cannot change while transfers are active"
            );
        }
        let mut network = self.network.lock().await;
        if network.is_none() || previous.port != config.port {
            let listener = TcpListener::bind((Ipv4Addr::UNSPECIFIED, config.port))
                .await
                .with_context(|| format!("Cannot listen on transfer port {}", config.port))?;
            let socket = multicast_socket(address, config.discovery_port)?;
            if let Some(old) = network.take() {
                old.cancel.cancel();
                if let Some((cancel, task)) = old.discovery {
                    cancel.cancel();
                    let _ = task.await;
                }
                let _ = old.server.await;
            }
            self.state.lock().unwrap().config = config.clone();
            let cancel = self.lifecycle.child_token();
            let server_engine = self.clone();
            let server_cancel = cancel.clone();
            let server = tokio::spawn(async move {
                if let Err(error) =
                    transport::serve(server_engine.clone(), listener, server_cancel).await
                {
                    server_engine.emit("engine.error", json!({"message": error.to_string()}));
                }
            });
            let discovery = self.launch_discovery(socket, address, config.discovery_port);
            *network = Some(Network {
                cancel,
                server,
                discovery: Some(discovery),
            });
        } else {
            if network_changed {
                let socket = multicast_socket(address, config.discovery_port)?;
                let current = network.as_mut().unwrap();
                if let Some((cancel, task)) = current.discovery.take() {
                    cancel.cancel();
                    let _ = task.await;
                }
                current.discovery =
                    Some(self.launch_discovery(socket, address, config.discovery_port));
            }
            self.state.lock().unwrap().config = config.clone();
        }
        let sessions: Vec<_> = self
            .state
            .lock()
            .unwrap()
            .sessions
            .values()
            .cloned()
            .collect();
        for runtime in sessions {
            let start = {
                let mut state = runtime.state.lock().unwrap();
                if !state.running || state.report_enabled == config.report_enabled {
                    None
                } else {
                    state.report_enabled = config.report_enabled;
                    state.metrics.set_enabled(config.report_enabled);
                    if let Some(cancel) = state.report_cancel.take() {
                        cancel.cancel();
                    }
                    if config.report_enabled {
                        state.report_base_network_bytes = state.session.network_bytes;
                        state.metrics.phase(metric_phase(&state.session));
                        state
                            .metrics
                            .set_stream_concurrency(state.parallel_streams as usize);
                        state.metrics.set_transport(
                            &state.transport.0,
                            &state.transport.1,
                            &state.transport.2,
                        );
                        Some(state.generation)
                    } else {
                        None
                    }
                }
            };
            if let Some(generation) = start {
                self.start_report_monitor(runtime.clone(), generation);
            }
        }
        Ok(
            json!({"displayName": config.display_name, "fingerprint": self.identity.fingerprint,
            "receiving": config.receive_enabled, "port": config.port}),
        )
    }

    fn launch_discovery(
        self: &Arc<Self>,
        socket: UdpSocket,
        address: Ipv4Addr,
        port: u16,
    ) -> (CancellationToken, JoinHandle<()>) {
        let cancel = self.lifecycle.child_token();
        let task_cancel = cancel.clone();
        let engine = self.clone();
        let task = tokio::spawn(async move {
            let mut packet = vec![0; 65536];
            let mut interval = tokio::time::interval(Duration::from_secs(5));
            interval.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
            let mut probes = tokio::task::JoinSet::new();
            let probe_limit = Arc::new(Semaphore::new(8));
            loop {
                tokio::select! {
                    _ = task_cancel.cancelled() => break,
                    _ = interval.tick() => {
                        if let Ok(data) = serde_json::to_vec(&engine.info(true))
                            && let Err(error) = socket.send_to(&data, (address, port)).await {
                                engine.emit("engine.error", json!({"message": format!("Discovery announcement failed: {error}")}));
                            }
                        let mut state = engine.state.lock().unwrap();
                        let before = state.peers.len();
                        state.peers.retain(|_, peer| now_ms() - peer.last_seen < 20000);
                        if state.peers.len() != before { engine.emit("peers.changed", sorted_peers(&state.peers)); }
                    }
                    received = socket.recv_from(&mut packet) => {
                        let Ok((length, remote)) = received else { break; };
                        let Ok(info) = serde_json::from_slice::<DeviceInfo>(&packet[..length]) else { continue; };
                        if info.fingerprint == engine.identity.fingerprint || info.validate().is_err() { continue; }
                        if info.announce
                            && let Ok(data) = serde_json::to_vec(&engine.info(false)) { let _ = socket.send_to(&data, (address, port)).await; }
                        let Ok(permit) = probe_limit.clone().try_acquire_owned() else { continue; };
                        let engine = engine.clone();
                        let cancel = task_cancel.clone();
                        probes.spawn(async move {
                            let _permit = permit;
                            tokio::select! { _ = cancel.cancelled() => {}, _ = engine.probe(remote.ip().to_string(), info.port, Some(info.fingerprint)) => {} }
                        });
                    }
                    _ = probes.join_next(), if !probes.is_empty() => {}
                }
            }
            probes.abort_all();
            while probes.join_next().await.is_some() {}
        });
        (cancel, task)
    }

    pub(super) async fn probe(
        self: &Arc<Self>,
        address: String,
        port: u16,
        expected: Option<String>,
    ) -> Result<Peer> {
        let address: std::net::IpAddr = address
            .parse()
            .context("Enter a valid IPv4 or IPv6 address")?;
        ensure!(
            port > 0 && !address.is_unspecified() && !address.is_multicast(),
            "Invalid device address or port"
        );
        let client = self.identity.client(expected.clone())?;
        let response = client
            .post(format!(
                "https://{}/api/localsend/v2/register",
                std::net::SocketAddr::new(address, port)
            ))
            .json(&self.info(false))
            .timeout(Duration::from_secs(10))
            .send()
            .await
            .map_err(reqwest::Error::without_url)?;
        let cert = response
            .extensions()
            .get::<reqwest::tls::TlsInfo>()
            .and_then(|i| i.peer_certificate())
            .context("Device did not provide an encrypted identity")?;
        use sha2::Digest;
        let fingerprint = hex::encode(sha2::Sha256::digest(cert));
        let info: DeviceInfo = transport::response_json(response).await?;
        info.validate()?;
        ensure!(
            info.fingerprint.eq_ignore_ascii_case(&fingerprint),
            "Device certificate does not match its identity"
        );
        if let Some(expected) = expected {
            ensure!(
                expected.eq_ignore_ascii_case(&fingerprint),
                "Device certificate changed"
            );
        }
        ensure!(info.receiving, "The device is not accepting game transfers");
        self.register_peer(info, address.to_string())
    }

    pub(super) async fn persist(&self, runtime: &Runtime) -> Result<()> {
        let _store = self.store_lock.lock().await;
        let data = runtime.saved();
        if runtime.state.lock().unwrap().history_removed {
            return Ok(());
        }
        let root = self.root.join("history");
        let id = data.session.id.clone();
        let payload = serde_json::to_vec(&data)?;
        tokio::task::spawn_blocking(move || -> Result<()> {
            fs::create_dir_all(&root)?;
            let target = root.join(format!("{id}.json"));
            let temp = root.join(format!("{id}.tmp"));
            fs::write(&temp, payload)?;
            crate::receive::replace_file(&temp, &target)
        })
        .await??;
        Ok(())
    }

    fn load_history(&self) -> Result<()> {
        let trusted_path = self.root.join("trusted.json");
        let trusted: Vec<TrustedPeer> = read_json_optional(&trusted_path)?.unwrap_or_default();
        let mut state = self.state.lock().unwrap();
        for mut peer in trusted {
            crate::wire::validate_fingerprint(&peer.fingerprint)?;
            peer.fingerprint.make_ascii_lowercase();
            state.trusted.insert(peer.fingerprint.clone(), peer);
        }
        let history = self.root.join("history");
        if !history.exists() {
            return Ok(());
        }
        for entry in fs::read_dir(history)? {
            let path = entry?.path();
            if path.extension().and_then(|e| e.to_str()) != Some("json") {
                continue;
            }
            let saved: SavedSession =
                read_json_optional(&path)?.context("Empty transfer history")?;
            crate::wire::validate_id(&saved.session.id)?;
            ensure!(
                path.file_stem().and_then(|v| v.to_str()) == Some(saved.session.id.as_str()),
                "Transfer history identity mismatch"
            );
            let mut session = saved.session;
            if !terminal(&session.status) {
                session.status = "paused".to_owned();
            }
            session.speed = 0.0;
            session.disk_speed = 0.0;
            let mut plan = saved.plan;
            if let Some(plan) = &mut plan {
                if !plan.chunks.is_empty() {
                    crate::plan::validate_wire(plan)?;
                }
                for file in &mut plan.files {
                    if let Some(path) = saved.source_paths.get(&file.id) {
                        file.source_path = path.clone();
                    }
                }
            }
            let runtime = Runtime::new(session, saved.peer, plan.map(Arc::new));
            runtime.state.lock().unwrap().remote_session_id = saved.remote_session_id;
            runtime.state.lock().unwrap().receive_lua_root = saved.receive_lua_root;
            state.sessions.insert(
                runtime.state.lock().unwrap().session.id.clone(),
                runtime.clone(),
            );
        }
        Ok(())
    }

    pub async fn close(self: &Arc<Self>) -> Result<()> {
        if self.closed.swap(true, Ordering::AcqRel) {
            return Ok(());
        }
        self.lifecycle.cancel();
        let sessions: Vec<_> = self
            .state
            .lock()
            .unwrap()
            .sessions
            .values()
            .cloned()
            .collect();
        for runtime in &sessions {
            let mut state = runtime.state.lock().unwrap();
            if state.running && state.session.status != "committing" {
                state.stop_status = Some("paused".to_owned());
                state.cancel.cancel();
            }
        }
        for runtime in sessions {
            let id = runtime.state.lock().unwrap().session.id.clone();
            self.stop(&id, "paused", true).await?;
            runtime.wait().await;
            runtime.io_tasks.close();
            runtime.io_tasks.wait().await;
            self.persist(&runtime).await?;
        }
        if let Some(network) = self.network.lock().await.take() {
            network.cancel.cancel();
            if let Some((cancel, task)) = network.discovery {
                cancel.cancel();
                let _ = task.await;
            }
            let _ = network.server.await;
        }
        self.workers.close();
        self.workers.wait().await;
        *self.chunks.lock().unwrap() = ChunkCache::default();
        self.clients.lock().unwrap().clear();
        self.source_files.lock().unwrap().files.clear();
        Ok(())
    }
}

fn metric_phase(session: &Session) -> &str {
    match session.status.as_str() {
        "queued" => "queued",
        "preparing" if session.direction == "receive" => "receivingPreparation",
        "preparing" => "preparation",
        "waitingForApproval" => "approvalWait",
        "transferring" => "transfer",
        "verifying" => "verification",
        "waitingForSteamExit" => "steamWait",
        "committing" => "commit",
        status => status,
    }
}

pub(super) fn now_ms() -> i64 {
    SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap_or_default()
        .as_millis() as i64
}
pub(super) fn now_sec() -> i64 {
    now_ms() / 1000
}

pub(super) fn sorted_peers(peers: &HashMap<String, Peer>) -> Vec<Peer> {
    let mut peers: Vec<_> = peers.values().cloned().collect();
    peers.sort_by(|a, b| a.alias.cmp(&b.alias));
    peers
}

pub(super) fn read_json_optional<T: serde::de::DeserializeOwned>(path: &Path) -> Result<Option<T>> {
    let metadata = match fs::symlink_metadata(path) {
        Ok(metadata) => metadata,
        Err(error) if error.kind() == std::io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(error.into()),
    };
    ensure!(
        metadata.is_file()
            && !metadata.file_type().is_symlink()
            && metadata.len() <= 64 * 1024 * 1024,
        "Invalid transfer data file"
    );
    Ok(Some(serde_json::from_slice(&fs::read(path)?)?))
}

fn multicast_socket(address: Ipv4Addr, port: u16) -> Result<UdpSocket> {
    let socket = socket2::Socket::new(
        socket2::Domain::IPV4,
        socket2::Type::DGRAM,
        Some(socket2::Protocol::UDP),
    )?;
    socket.set_reuse_address(true)?;
    socket.bind(&std::net::SocketAddrV4::new(Ipv4Addr::UNSPECIFIED, port).into())?;
    socket.join_multicast_v4(&address, &Ipv4Addr::UNSPECIFIED)?;
    socket.set_multicast_ttl_v4(1)?;
    socket.set_multicast_loop_v4(false)?;
    socket.set_nonblocking(true)?;
    Ok(UdpSocket::from_std(socket.into())?)
}
