use anyhow::{Context, Result, bail, ensure};
use lan_transfer_engine::engine::{Engine, Event};
use serde_json::{Value, json};
use std::collections::HashMap;
use std::fs::{self, File, OpenOptions};
use std::io::{Read, Seek, SeekFrom, Write};
use std::net::{TcpListener, UdpSocket};
use std::path::{Path, PathBuf};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::{Duration, Instant};
use tokio::sync::{Notify, mpsc};
use tokio::task::JoinHandle;

const MIB: u64 = 1024 * 1024;
const PAYLOAD_BYTES: u64 = 128 * MIB;
const WAIT: Duration = Duration::from_secs(60);
const APP_ID: u32 = 997;

#[derive(Clone)]
struct Observed {
    event: Event,
    at: Instant,
}

#[derive(Default)]
struct EventState {
    events: Vec<Observed>,
    sessions: HashMap<String, Observed>,
    closed: bool,
}

struct Events {
    state: Arc<Mutex<EventState>>,
    changed: Arc<Notify>,
    task: JoinHandle<()>,
}

impl Events {
    fn new(mut source: mpsc::Receiver<Event>) -> Self {
        let state = Arc::new(Mutex::new(EventState::default()));
        let changed = Arc::new(Notify::new());
        let captured = state.clone();
        let notify = changed.clone();
        let task = tokio::spawn(async move {
            while let Some(event) = source.recv().await {
                let observed = Observed {
                    event,
                    at: Instant::now(),
                };
                {
                    let mut state = captured.lock().unwrap();
                    if observed.event.name == "session.updated"
                        && let Some(id) = observed.event.data.get("id").and_then(Value::as_str)
                    {
                        state.sessions.insert(id.to_owned(), observed.clone());
                    }
                    state.events.push(observed);
                }
                notify.notify_waiters();
            }
            captured.lock().unwrap().closed = true;
            notify.notify_waiters();
        });
        Self {
            state,
            changed,
            task,
        }
    }

    async fn wait_for(
        &self,
        description: &str,
        find: impl Fn(&EventState) -> Result<Option<Observed>>,
    ) -> Result<Observed> {
        tokio::time::timeout(WAIT, async {
            loop {
                let changed = self.changed.notified();
                tokio::pin!(changed);
                changed.as_mut().enable();
                {
                    let state = self.state.lock().unwrap();
                    if let Some(error) = state
                        .events
                        .iter()
                        .find(|value| value.event.name == "engine.error")
                    {
                        bail!("Engine failed while {description}: {}", error.event.data);
                    }
                    if let Some(found) = find(&state)? {
                        return Ok(found);
                    }
                    ensure!(!state.closed, "Engine events closed while {description}");
                }
                changed.await;
            }
        })
        .await
        .with_context(|| {
            format!(
                "Timed out while {description}; sessions: {:?}",
                self.snapshots()
            )
        })?
    }

    fn snapshots(&self) -> Vec<Value> {
        self.state
            .lock()
            .unwrap()
            .sessions
            .values()
            .map(|value| value.event.data.clone())
            .collect()
    }

    fn phases(&self, id: &str, started: Instant) -> Value {
        let state = self.state.lock().unwrap();
        let events: Vec<_> = state
            .events
            .iter()
            .filter(|value| {
                value.event.name == "session.updated"
                    && value.at >= started
                    && value.event.data.get("id").and_then(Value::as_str) == Some(id)
            })
            .collect();
        let status_at = |status: &str| {
            events
                .iter()
                .find(|value| {
                    value.event.data.get("status").and_then(Value::as_str) == Some(status)
                })
                .map(|value| value.at)
        };
        let transferring = status_at("transferring");
        let verifying = status_at("verifying");
        let committing = status_at("committing");
        let completed = status_at("completed");
        let first_chunk = events
            .iter()
            .find(|value| {
                value
                    .event
                    .data
                    .get("completedChunks")
                    .and_then(Value::as_u64)
                    .is_some_and(|count| count > 0)
            })
            .map(|value| value.at);
        let all_chunks = events
            .iter()
            .find(|value| {
                let total = value.event.data.get("totalChunks").and_then(Value::as_u64);
                total.is_some_and(|total| {
                    total > 0
                        && value
                            .event
                            .data
                            .get("completedChunks")
                            .and_then(Value::as_u64)
                            == Some(total)
                })
            })
            .map(|value| value.at);
        let first_ack = events
            .iter()
            .find(|value| {
                value
                    .event
                    .data
                    .get("networkBytes")
                    .and_then(Value::as_u64)
                    .is_some_and(|bytes| bytes > 0)
            })
            .map(|value| value.at);
        let all_acks = events
            .iter()
            .find(|value| {
                value
                    .event
                    .data
                    .get("networkBytes")
                    .and_then(Value::as_u64)
                    .is_some_and(|bytes| bytes >= PAYLOAD_BYTES)
            })
            .map(|value| value.at);
        let milliseconds =
            |at: Option<Instant>| at.map(|at| at.duration_since(started).as_secs_f64() * 1000.0);
        let span = |from: Option<Instant>, to: Option<Instant>| {
            from.zip(to)
                .map(|(from, to)| to.saturating_duration_since(from).as_secs_f64() * 1000.0)
        };
        let data_ms = span(transferring, verifying.or(all_acks));
        json!({
            "observation": "session-event-receipt",
            "transferringMs": milliseconds(transferring),
            "firstChunkObservedMs": milliseconds(first_chunk),
            "allChunksObservedMs": milliseconds(all_chunks),
            "firstUploadAckObservedMs": milliseconds(first_ack),
            "allUploadsAckObservedMs": milliseconds(all_acks),
            "verifyingMs": milliseconds(verifying),
            "committingMs": milliseconds(committing),
            "completedMs": milliseconds(completed),
            "acceptToTransferringMs": milliseconds(transferring),
            "dataPhaseMs": data_ms,
            "dataPhaseMiBps": data_ms.filter(|ms| *ms > 0.0).map(|ms| 128_000.0 / ms),
            "verificationPhaseMs": span(verifying, committing),
            "installationPhaseMs": span(committing, completed),
        })
    }

    async fn offer(&self, bundle: &str) -> Result<Value> {
        Ok(self
            .wait_for("waiting for transfer approval", |state| {
                Ok(state
                    .events
                    .iter()
                    .find(|value| {
                        value.event.name == "offer.received"
                            && value.event.data.get("bundleId").and_then(Value::as_str)
                                == Some(bundle)
                    })
                    .cloned())
            })
            .await?
            .event
            .data)
    }

    async fn session(&self, id: &str, expected: &str) -> Result<Observed> {
        self.wait_for(
            &format!("waiting for session {id} to become {expected}"),
            |state| {
                let Some(value) = state.sessions.get(id) else {
                    return Ok(None);
                };
                let status = field(&value.event.data, "status")?;
                if status == expected {
                    return Ok(Some(value.clone()));
                }
                ensure!(
                    !matches!(status, "completed" | "failed" | "rejected" | "cancelled"),
                    "Session ended as {status} instead of {expected}: {}",
                    value.event.data
                );
                Ok(None)
            },
        )
        .await
    }

    async fn partial(&self, id: &str) -> Result<Value> {
        Ok(self
            .wait_for(
                "waiting for an incomplete transfer with received chunks",
                |state| {
                    let Some(value) = state.sessions.get(id) else {
                        return Ok(None);
                    };
                    let data = &value.event.data;
                    let status = field(data, "status")?;
                    ensure!(
                        !matches!(status, "completed" | "failed" | "rejected" | "cancelled"),
                        "Transfer ended before cancellation could be exercised: {data}"
                    );
                    let completed = number(data, "completedChunks")?;
                    let total = number(data, "totalChunks")?;
                    if status == "transferring"
                        && completed >= 2
                        && completed < total
                        && number(data, "transferredBytes")? < number(data, "totalBytes")?
                    {
                        return Ok(Some(value.clone()));
                    }
                    Ok(None)
                },
            )
            .await?
            .event
            .data)
    }

    async fn stop(self) {
        self.task.abort();
        let _ = self.task.await;
    }
}

struct Device {
    engine: Arc<Engine>,
    events: Events,
    library: PathBuf,
    lua: PathBuf,
    port: u16,
}

impl Device {
    async fn start(fixture: &Fixture, name: &str, streams: u16) -> Result<Self> {
        let root = fixture.root.join(name);
        let data = root.join("data");
        let library = root.join("library");
        let lua = root.join("lua");
        fs::create_dir_all(library.join("steamapps/common"))?;
        fs::create_dir_all(&lua)?;
        fs::create_dir_all(&data)?;
        let port = TcpListener::bind(("127.0.0.1", 0))?.local_addr()?.port();
        let discovery_port = UdpSocket::bind(("127.0.0.1", 0))?.local_addr()?.port();
        let (engine, source) = Engine::new(&data)?;
        let events = Events::new(source);
        let configured = rpc(
            &engine,
            "configure",
            json!({
                "dataDir": data,
                "steamPath": root.join("steam"),
                "luaRoot": lua,
                "displayName": name,
                "receiveEnabled": true,
                "autoAcceptTrusted": false,
                "libraryRoots": [library],
                "skipSteamRunningCheck": true,
                "port": port,
                "discoveryPort": discovery_port,
                "multicastAddress": "224.0.0.167",
                "parallelStreams": streams,
            }),
        )
        .await;
        if let Err(error) = configured {
            let _ = engine.close().await;
            events.stop().await;
            return Err(error);
        }
        Ok(Self {
            engine,
            events,
            library,
            lua,
            port,
        })
    }

    async fn accept(&self, session_id: &str) -> Result<()> {
        rpc(
            &self.engine,
            "offer.accept",
            json!({
                "sessionId": session_id, "targetLibrary": self.library,
                "luaRoot": self.lua, "remember": false,
            }),
        )
        .await?;
        Ok(())
    }

    async fn close(self) -> Result<()> {
        let result = self.engine.close().await;
        self.events.stop().await;
        result
    }

    fn installed(&self, relative: &str) -> PathBuf {
        self.library.join("steamapps/common/Fixture").join(relative)
    }
}

struct Fixture {
    root: PathBuf,
    base: PathBuf,
}

impl Fixture {
    fn new() -> Result<Self> {
        let base = repository()?.join(".temp/lan-rust/integration");
        fs::create_dir_all(&base)?;
        let base = fs::canonicalize(base)?;
        let root = base.join(uuid::Uuid::new_v4().to_string());
        fs::create_dir(&root)?;
        Ok(Self { root, base })
    }

    fn source(&self, name: &str, files: usize, modified: bool) -> Result<PathBuf> {
        let library = self.root.join(name).join("library");
        let install = library.join("steamapps/common/Fixture");
        fs::create_dir_all(&install)?;
        fs::write(
            library.join(format!("steamapps/appmanifest_{APP_ID}.acf")),
            format!(
                "\"AppState\" {{ \"appid\" \"{APP_ID}\" \"name\" \"Fixture\" \"installdir\" \"Fixture\" \"stateflags\" \"4\" \"InstalledDepots\" {{ }} }}"
            ),
        )?;
        let mut input = File::open(throughput_payload()?)?;
        let mut buffer = vec![0; MIB as usize];
        let per_file = PAYLOAD_BYTES / files as u64;
        for file in 0..files {
            let relative = if files == 1 {
                "payload.bin".to_owned()
            } else {
                format!("payload-{file:03}.bin")
            };
            let mut output = File::create(install.join(relative))?;
            for block in 0..(per_file / MIB) {
                input.read_exact(&mut buffer)?;
                if modified && file == 0 && block == 0 {
                    buffer[0] ^= 0xff;
                }
                output.write_all(&buffer)?;
            }
        }
        Ok(install)
    }

    fn remove(&self) -> Result<()> {
        ensure!(
            self.root.starts_with(&self.base) && self.root != self.base,
            "Invalid test fixture cleanup path"
        );
        if self.root.exists() {
            fs::remove_dir_all(&self.root)?;
        }
        Ok(())
    }
}

impl Drop for Fixture {
    fn drop(&mut self) {
        let _ = self.remove();
    }
}

fn repository() -> Result<PathBuf> {
    let manifest = Path::new(env!("CARGO_MANIFEST_DIR"));
    Ok(manifest
        .parent()
        .and_then(Path::parent)
        .context("Native crate has no repository root")?
        .to_path_buf())
}

fn throughput_payload() -> Result<PathBuf> {
    static PAYLOAD: OnceLock<Result<PathBuf, String>> = OnceLock::new();
    PAYLOAD
        .get_or_init(|| create_throughput_payload().map_err(|error| error.to_string()))
        .as_ref()
        .cloned()
        .map_err(|error| anyhow::anyhow!(error.clone()))
}

fn create_throughput_payload() -> Result<PathBuf> {
    let path = repository()?.join(".temp/lan-rust/repro/throughput-payload.bin");
    if path.exists() {
        ensure!(
            fs::metadata(&path)?.len() == PAYLOAD_BYTES,
            "Existing throughput fixture is not 128 MiB"
        );
        return Ok(path);
    }
    fs::create_dir_all(path.parent().unwrap())?;
    let mut output = OpenOptions::new()
        .write(true)
        .create_new(true)
        .open(&path)?;
    let mut buffer = vec![0; MIB as usize];
    for (index, byte) in buffer.iter_mut().enumerate() {
        *byte = (index * 31 + index / 256) as u8;
    }
    for index in 0..128_u64 {
        buffer[..8].copy_from_slice(&index.to_le_bytes());
        output.write_all(&buffer)?;
    }
    Ok(path)
}

fn field<'a>(data: &'a Value, key: &str) -> Result<&'a str> {
    data.get(key)
        .and_then(Value::as_str)
        .with_context(|| format!("Missing string field {key}: {data}"))
}

fn number(data: &Value, key: &str) -> Result<u64> {
    data.get(key)
        .and_then(Value::as_u64)
        .with_context(|| format!("Missing numeric field {key}: {data}"))
}

struct TransferPlan {
    id: String,
    selected: Vec<String>,
}

async fn rpc(engine: &Arc<Engine>, method: &str, params: Value) -> Result<Value> {
    tokio::time::timeout(WAIT, engine.execute(method, params))
        .await
        .with_context(|| format!("Engine request {method} timed out"))?
}

async fn prepare(engine: &Arc<Engine>, install: &Path) -> Result<TransferPlan> {
    let library = install
        .parent()
        .and_then(Path::parent)
        .and_then(Path::parent)
        .context("Invalid source game directory")?;
    let summary = rpc(
        engine,
        "plan.prepare",
        json!({
            "appId": APP_ID, "name": "Fixture", "installPath": install,
            "libraryPath": library, "luaEnabled": false,
        }),
    )
    .await?;
    let optional = summary
        .get("optionalFiles")
        .and_then(Value::as_array)
        .context("Plan has no optional file list")?;
    Ok(TransferPlan {
        id: field(&summary, "id")?.to_owned(),
        selected: optional
            .iter()
            .map(|file| field(file, "id").map(str::to_owned))
            .collect::<Result<_>>()?,
    })
}

async fn probe(sender: &Arc<Engine>, target: &Device) -> Result<String> {
    let peer = rpc(
        sender,
        "peer.probe",
        json!({ "address": "127.0.0.1", "port": target.port }),
    )
    .await?;
    Ok(field(&peer, "fingerprint")?.to_owned())
}

async fn send(sender: &Arc<Engine>, plan: &TransferPlan, peer: &str) -> Result<Value> {
    rpc(
        sender,
        "send.start",
        json!({ "planId": plan.id, "peerId": peer,
        "selectedOptionalIds": plan.selected, "compressionEnabled": false }),
    )
    .await
}

fn compare_files(source: &Path, target: &Path) -> Result<()> {
    ensure!(
        fs::metadata(source)?.len() == fs::metadata(target)?.len(),
        "Installed file size mismatch"
    );
    let mut expected = File::open(source)?;
    let mut actual = File::open(target)?;
    let mut left = vec![0; 64 * 1024];
    let mut right = vec![0; left.len()];
    loop {
        let length = expected.read(&mut left)?;
        if length == 0 {
            break;
        }
        actual.read_exact(&mut right[..length])?;
        ensure!(
            left[..length] == right[..length],
            "Installed file content mismatch"
        );
    }
    Ok(())
}

async fn finish_case<T>(result: Result<T>, devices: Vec<Device>, fixture: Fixture) -> Result<T> {
    let mut cleanup = Ok(());
    for device in devices {
        let closed = tokio::time::timeout(WAIT, device.close())
            .await
            .context("Test engine shutdown timed out")
            .and_then(|result| result);
        if let Err(error) = closed
            && cleanup.is_ok()
        {
            cleanup = Err(error);
        }
    }
    if let Err(error) = fixture.remove()
        && cleanup.is_ok()
    {
        cleanup = Err(error);
    }
    let value = result?;
    cleanup?;
    Ok(value)
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn remote_cancel_then_a_new_transfer_of_the_same_game_completes() -> Result<()> {
    let fixture = Fixture::new()?;
    let mut devices = Vec::new();
    let result = async {
        let source = fixture.source("source-one", 1, false)?;
        let replacement = fixture.source("source-two", 1, true)?;
        devices.push(Device::start(&fixture, "sender", 1).await?);
        devices.push(Device::start(&fixture, "receiver", 1).await?);
        let sender = devices[0].engine.clone();
        let peer = probe(&sender, &devices[1]).await?;
        let first_plan = prepare(&sender, &source).await?;
        let replacement_plan = prepare(&sender, &replacement).await?;
        ensure!(
            first_plan.id != replacement_plan.id,
            "Distinct source drafts have the same plan identity"
        );
        let first = send(&sender, &first_plan, &peer).await?;
        let first_offer = devices[1].events.offer(field(&first, "bundleId")?).await?;
        let first_receive = field(&first_offer, "sessionId")?.to_owned();
        ensure!(
            first_receive != field(&first, "id")?,
            "Receiver must own a distinct session identity"
        );
        devices[1].accept(&first_receive).await?;
        devices[1].events.partial(&first_receive).await?;
        let stopped = rpc(
            &sender,
            "session.cancel",
            json!({ "sessionId": field(&first, "id")? }),
        )
        .await?;
        ensure!(
            field(&stopped, "status")? == "cancelled",
            "Sender did not acknowledge cancellation"
        );
        let second = send(&sender, &replacement_plan, &peer).await?;
        ensure!(
            field(&second, "bundleId")? != field(&first, "bundleId")?,
            "New transfer reused the cancelled bundle"
        );
        let offer = devices[1].events.offer(field(&second, "bundleId")?).await?;
        let receive = field(&offer, "sessionId")?.to_owned();
        ensure!(
            receive != first_receive,
            "New transfer reused cancelled staging ownership"
        );
        devices[1].accept(&receive).await?;
        devices[1].events.session(&receive, "completed").await?;
        devices[0]
            .events
            .session(field(&second, "id")?, "completed")
            .await?;
        devices[1]
            .events
            .session(&first_receive, "cancelled")
            .await?;
        compare_files(
            &replacement.join("payload.bin"),
            &devices[1].installed("payload.bin"),
        )?;
        Ok(())
    }
    .await;
    finish_case(result, devices, fixture).await
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn pause_resume_rechecks_staging_and_downloads_a_corrupted_chunk() -> Result<()> {
    let fixture = Fixture::new()?;
    let mut devices = Vec::new();
    let result = async {
        let source = fixture.source("source", 1, false)?;
        devices.push(Device::start(&fixture, "sender", 1).await?);
        devices.push(Device::start(&fixture, "receiver", 1).await?);
        let sender = devices[0].engine.clone();
        let peer = probe(&sender, &devices[1]).await?;
        let plan = prepare(&sender, &source).await?;
        let sent = send(&sender, &plan, &peer).await?;
        let send_id = field(&sent, "id")?.to_owned();
        let offer = devices[1].events.offer(field(&sent, "bundleId")?).await?;
        let receive = field(&offer, "sessionId")?.to_owned();
        devices[1].accept(&receive).await?;
        devices[1].events.partial(&receive).await?;
        let paused = rpc(&sender, "session.pause", json!({ "sessionId": send_id })).await?;
        ensure!(
            field(&paused, "status")? == "paused",
            "Sender did not acknowledge pause"
        );
        devices[1].events.session(&receive, "paused").await?;
        let staged = devices[1]
            .library
            .join("steamapps/.flsteamlua-staging")
            .join(&receive)
            .join("game/payload.bin");
        let mut file = OpenOptions::new().read(true).write(true).open(staged)?;
        let mut first = [0];
        file.read_exact(&mut first)?;
        first[0] ^= 0xff;
        file.seek(SeekFrom::Start(0))?;
        file.write_all(&first)?;
        drop(file);
        let resumed = rpc(&sender, "session.resume", json!({ "sessionId": send_id })).await?;
        ensure!(
            field(&resumed, "id")? == send_id
                && field(&resumed, "bundleId")? == field(&sent, "bundleId")?,
            "Resume changed transfer identity"
        );
        let completed = devices[1]
            .events
            .session(&receive, "completed")
            .await?
            .event
            .data;
        devices[0].events.session(&send_id, "completed").await?;
        ensure!(
            number(&completed, "cachedChunks")? > 0,
            "Resume did not reuse verified staged chunks"
        );
        ensure!(
            number(&completed, "networkBytes")? > 0
                && number(&completed, "networkBytes")? < PAYLOAD_BYTES,
            "Resume downloaded the entire transfer"
        );
        ensure!(
            number(&completed, "completedChunks")? == number(&completed, "totalChunks")?,
            "Resume left missing chunks"
        );
        compare_files(
            &source.join("payload.bin"),
            &devices[1].installed("payload.bin"),
        )?;
        Ok(())
    }
    .await;
    finish_case(result, devices, fixture).await
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn cancelling_one_receiver_does_not_cancel_the_other_batch_member() -> Result<()> {
    let fixture = Fixture::new()?;
    let mut devices = Vec::new();
    let result = async {
        let source = fixture.source("source", 1, false)?;
        devices.push(Device::start(&fixture, "sender", 1).await?);
        devices.push(Device::start(&fixture, "receiver-one", 1).await?);
        devices.push(Device::start(&fixture, "receiver-two", 1).await?);
        let sender = devices[0].engine.clone();
        let peers = vec![
            probe(&sender, &devices[1]).await?,
            probe(&sender, &devices[2]).await?,
        ];
        let plan = prepare(&sender, &source).await?;
        let batch = rpc(
            &sender,
            "send.batch.start",
            json!({ "planId": plan.id,
            "peerIds": peers, "selectedOptionalIds": plan.selected, "compressionEnabled": false }),
        )
        .await?;
        let bundle = field(&batch, "bundleId")?;
        let first = devices[1].events.offer(bundle).await?;
        let second = devices[2].events.offer(bundle).await?;
        let first_id = field(&first, "sessionId")?.to_owned();
        let second_id = field(&second, "sessionId")?.to_owned();
        devices[1].accept(&first_id).await?;
        devices[2].accept(&second_id).await?;
        devices[1].events.partial(&first_id).await?;
        let cancelled = rpc(
            &devices[1].engine,
            "session.cancel",
            json!({ "sessionId": first_id }),
        )
        .await?;
        ensure!(
            field(&cancelled, "status")? == "cancelled",
            "Receiver did not acknowledge cancellation"
        );
        devices[2].events.session(&second_id, "completed").await?;
        let sessions = batch
            .get("sessions")
            .and_then(Value::as_array)
            .context("Batch has no child sessions")?;
        for session in sessions {
            let expected = if field(session, "peerId")? == peers[0] {
                "cancelled"
            } else {
                "completed"
            };
            devices[0]
                .events
                .session(field(session, "id")?, expected)
                .await?;
        }
        compare_files(
            &source.join("payload.bin"),
            &devices[2].installed("payload.bin"),
        )?;
        ensure!(
            !devices[1].installed("payload.bin").exists(),
            "Cancelled receiver published incomplete content"
        );
        Ok(())
    }
    .await;
    finish_case(result, devices, fixture).await
}

async fn throughput_sample(files: usize, recipients: usize, repetition: usize) -> Result<Value> {
    let fixture = Fixture::new()?;
    let mut devices = Vec::new();
    let result = async {
        let source = fixture.source("source", files, false)?;
        devices.push(Device::start(&fixture, "sender", 8).await?);
        for receiver in 0..recipients {
            devices.push(Device::start(&fixture, &format!("receiver-{receiver}"), 8).await?);
        }
        let sender = devices[0].engine.clone();
        let mut peers = Vec::new();
        for target in &devices[1..] { peers.push(probe(&sender, target).await?); }
        let draft_started = Instant::now();
        let plan = prepare(&sender, &source).await?;
        let draft_preparation = draft_started.elapsed();
        let offer_started = Instant::now();
        let batch = rpc(&sender, "send.batch.start", json!({ "planId": plan.id,
            "peerIds": peers, "selectedOptionalIds": plan.selected, "compressionEnabled": false })).await?;
        let mut offers = Vec::new();
        for target in &devices[1..] { offers.push(target.events.offer(field(&batch, "bundleId")?).await?); }
        let started = Instant::now();
        for (target, offer) in devices[1..].iter().zip(&offers) { target.accept(field(offer, "sessionId")?).await?; }
        let mut completed = Vec::new();
        for (target, offer) in devices[1..].iter().zip(&offers) {
            let event = target.events.session(field(offer, "sessionId")?, "completed").await?;
            ensure!(number(&event.event.data, "networkBytes")? == PAYLOAD_BYTES
                && number(&event.event.data, "rawNetworkBytes")? == PAYLOAD_BYTES
                && number(&event.event.data, "cachedChunks")? == 0,
                "Fresh throughput transfer has incomplete counters: {}", event.event.data);
            completed.push(event);
        }
        let elapsed = completed.iter().map(|value| value.at.duration_since(started)).max().context("No receiver completed")?;
        let sessions = batch.get("sessions").and_then(Value::as_array).context("Batch has no sessions")?;
        for session in sessions { devices[0].events.session(field(session, "id")?, "completed").await?; }
        for target in &devices[1..] {
            for file in 0..files {
                let relative = if files == 1 { "payload.bin".to_owned() } else { format!("payload-{file:03}.bin") };
                compare_files(&source.join(&relative), &target.installed(&relative))?;
            }
        }
        Ok(json!({
            "kernel": "rust", "measurement": "loopback-tls-receiver-install", "compression": false,
            "files": files, "recipients": recipients, "repeat": repetition,
            "payloadBytes": PAYLOAD_BYTES, "deliveredBytes": PAYLOAD_BYTES * recipients as u64,
            "elapsedMs": elapsed.as_secs_f64() * 1000.0,
            "aggregateMiBps": (128 * recipients) as f64 / elapsed.as_secs_f64(),
            "draftPreparationMs": draft_preparation.as_secs_f64() * 1000.0,
            "preApprovalPreparationAndOfferMs": started.duration_since(offer_started).as_secs_f64() * 1000.0,
            "runtimeWorkerThreads": tokio::runtime::Handle::current().metrics().num_workers(),
            "engineInstancesInSharedRuntime": recipients + 1,
            "logicalParallelism": std::thread::available_parallelism().ok().map(|count| count.get()),
            "cpuFeatures": cpu_features(),
            "receivers": completed.iter().enumerate().map(|(index, event)| json!({
                "elapsedMs": event.at.duration_since(started).as_secs_f64() * 1000.0,
                "networkBytes": event.event.data["networkBytes"],
                "rawNetworkBytes": event.event.data["rawNetworkBytes"],
                "diskBytes": event.event.data["diskBytes"],
                "completedChunks": event.event.data["completedChunks"],
                "totalChunks": event.event.data["totalChunks"],
                "phases": devices[index + 1].events.phases(field(&offers[index], "sessionId").unwrap(), started),
            })).collect::<Vec<_>>(),
            "senders": sessions.iter().map(|session|
                devices[0].events.phases(field(session, "id").unwrap(), started)).collect::<Vec<_>>(),
        }))
    }.await;
    finish_case(result, devices, fixture).await
}

#[tokio::test(flavor = "multi_thread")]
#[ignore = "Run explicitly to measure the 128 MiB TLS and installation workload"]
async fn loopback_throughput_128_mib() -> Result<()> {
    let selected = match std::env::var("FLSTEAMLUA_BENCH_SCENE") {
        Ok(value) => Some(value),
        Err(std::env::VarError::NotPresent) => None,
        Err(error) => return Err(error.into()),
    };
    let repetitions = match std::env::var("FLSTEAMLUA_BENCH_REPETITIONS") {
        Ok(value) => value.parse::<usize>()?,
        Err(std::env::VarError::NotPresent) => 3,
        Err(error) => return Err(error.into()),
    };
    ensure!(
        (1..=3).contains(&repetitions),
        "Benchmark repetitions must be between 1 and 3"
    );
    let scenes = [
        ("single", 1, 1),
        ("many-files", 128, 1),
        ("two-receivers", 1, 2),
        ("four-receivers", 1, 4),
    ];
    ensure!(
        selected
            .as_ref()
            .is_none_or(|selected| scenes.iter().any(|scene| scene.0 == selected.as_str())),
        "Unknown benchmark scene"
    );
    for (name, files, recipients) in scenes {
        if selected.as_ref().is_some_and(|selected| selected != name) {
            continue;
        }
        for repetition in 1..=repetitions {
            println!(
                "{}",
                throughput_sample(files, recipients, repetition).await?
            );
        }
    }
    Ok(())
}

fn cpu_features() -> Value {
    #[cfg(any(target_arch = "x86", target_arch = "x86_64"))]
    {
        json!({
            "sha": std::is_x86_feature_detected!("sha"),
            "ssse3": std::is_x86_feature_detected!("ssse3"),
            "sse41": std::is_x86_feature_detected!("sse4.1"),
        })
    }
    #[cfg(not(any(target_arch = "x86", target_arch = "x86_64")))]
    {
        Value::Null
    }
}
