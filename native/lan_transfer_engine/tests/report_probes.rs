use anyhow::{Context, Result, ensure};
use lan_transfer_engine::{
    engine::{Engine, Event},
    metrics::TransferMetrics,
    model::Session,
};
use serde_json::{Value, json};
use std::{
    fs,
    net::{TcpListener, UdpSocket},
    path::{Path, PathBuf},
    sync::{Arc, Mutex},
    time::Duration,
};
use tokio::{
    sync::{Notify, mpsc, oneshot},
    task::JoinHandle,
};

const WAIT: Duration = Duration::from_secs(30);
const BYTES: usize = 4 * 1024 * 1024;

struct Capture {
    events: Arc<Mutex<Vec<Event>>>,
    changed: Arc<Notify>,
    flush: mpsc::Sender<oneshot::Sender<()>>,
    task: JoinHandle<()>,
}

impl Capture {
    fn new(mut source: mpsc::Receiver<Event>) -> Self {
        let events = Arc::new(Mutex::new(Vec::new()));
        let changed = Arc::new(Notify::new());
        let (flush, mut commands) = mpsc::channel::<oneshot::Sender<()>>(2);
        let captured = events.clone();
        let notify = changed.clone();
        let task = tokio::spawn(async move {
            loop {
                tokio::select! {
                    event = source.recv() => {
                        let Some(event) = event else { break; };
                        captured.lock().unwrap().push(event);
                        notify.notify_waiters();
                    }
                    reply = commands.recv() => {
                        let Some(reply) = reply else { break; };
                        while let Ok(event) = source.try_recv() { captured.lock().unwrap().push(event); }
                        notify.notify_waiters();
                        let _ = reply.send(());
                    }
                }
            }
        });
        Self {
            events,
            changed,
            flush,
            task,
        }
    }

    async fn drain(&self) -> Result<()> {
        let (reply, complete) = oneshot::channel();
        self.flush
            .send(reply)
            .await
            .context("Event collector stopped")?;
        tokio::time::timeout(WAIT, complete)
            .await
            .context("Event collector did not drain")??;
        Ok(())
    }

    async fn wait(&self, find: impl Fn(&[Event]) -> Option<Value>) -> Result<Value> {
        tokio::time::timeout(WAIT, async {
            loop {
                let changed = self.changed.notified();
                tokio::pin!(changed);
                changed.as_mut().enable();
                {
                    let events = self.events.lock().unwrap();
                    if let Some(failure) = events.iter().find(|event| {
                        event.name == "engine.error"
                            || (event.name == "session.updated"
                                && matches!(
                                    event.data["status"].as_str(),
                                    Some("failed" | "rejected" | "cancelled")
                                ))
                    }) {
                        anyhow::bail!("Engine failed: {}", failure.data);
                    }
                    if let Some(found) = find(&events) {
                        return Ok(found);
                    }
                }
                changed.await;
            }
        })
        .await
        .context("Timed out waiting for report transfer events")?
    }

    fn task_logs(&self) -> usize {
        self.events
            .lock()
            .unwrap()
            .iter()
            .filter(|event| event.name == "task.log")
            .count()
    }

    async fn report(&self, id: &str) -> Result<Value> {
        self.wait(|events| {
            events
                .iter()
                .find(|event| {
                    event.name == "task.log"
                        && event.data["sessionId"].as_str() == Some(id)
                        && event.data["message"].as_str().is_some_and(|message| {
                            message.contains("Transfer report")
                                && message.contains(" | completed |")
                        })
                })
                .map(|event| event.data.clone())
        })
        .await
    }

    async fn stop(self) {
        self.task.abort();
        let _ = self.task.await;
    }
}

struct Device {
    engine: Arc<Engine>,
    events: Capture,
    config: Value,
    library: PathBuf,
    lua: PathBuf,
    port: u16,
}

impl Device {
    async fn new(root: &Path, name: &str) -> Result<Self> {
        let data = root.join("data");
        let library = root.join("library");
        let lua = root.join("lua");
        fs::create_dir_all(library.join("steamapps/common"))?;
        fs::create_dir_all(&lua)?;
        let port = TcpListener::bind(("127.0.0.1", 0))?.local_addr()?.port();
        let discovery_port = UdpSocket::bind(("127.0.0.1", 0))?.local_addr()?.port();
        let (engine, source) = Engine::new(&data)?;
        let events = Capture::new(source);
        let config = json!({
            "dataDir": data, "steamPath": root.join("steam"), "luaRoot": lua,
            "libraryRoots": [library], "displayName": name, "receiveEnabled": true,
            "skipSteamRunningCheck": true, "port": port, "discoveryPort": discovery_port,
            "parallelStreams": 8, "reportEnabled": false,
        });
        let configured = async {
            engine.execute("configure", config.clone()).await?;
            engine.execute("discovery.stop", json!({})).await?;
            Ok::<(), anyhow::Error>(())
        }
        .await;
        if let Err(error) = configured {
            let _ = engine.close().await;
            events.stop().await;
            return Err(error);
        }
        Ok(Self {
            engine,
            events,
            config,
            library,
            lua,
            port,
        })
    }

    async fn reporting(&mut self, enabled: bool) -> Result<()> {
        self.config["reportEnabled"] = json!(enabled);
        self.engine
            .execute("configure", self.config.clone())
            .await?;
        Ok(())
    }

    async fn session(&self, id: &str) -> Result<Value> {
        let list = self.engine.execute("session.list", json!({})).await?;
        list["sessions"]
            .as_array()
            .context("No session list")?
            .iter()
            .find(|session| session["id"].as_str() == Some(id))
            .cloned()
            .context("Missing active report test session")
    }

    async fn close(self) -> Result<()> {
        let result = self.engine.close().await;
        self.events.stop().await;
        result
    }
}

struct Fixture {
    root: PathBuf,
    base: PathBuf,
}

impl Fixture {
    fn new() -> Result<Self> {
        let base = Path::new(env!("CARGO_MANIFEST_DIR"))
            .parent()
            .and_then(Path::parent)
            .context("Missing repository root")?
            .join(".temp/lan-rust/report-probes");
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

fn no_report_files(root: &Path) -> Result<()> {
    for entry in fs::read_dir(root)? {
        let entry = entry?;
        let kind = entry.file_type()?;
        let name = entry.file_name().to_string_lossy().to_ascii_lowercase();
        ensure!(
            !(kind.is_dir() && name.contains("reports"))
                && !(kind.is_file() && (name == "report.json" || name.ends_with(".report.json"))),
            "Report output was written to the filesystem: {}",
            entry.path().display()
        );
        if kind.is_dir() {
            no_report_files(&entry.path())?;
        }
    }
    Ok(())
}

async fn exercise(sender: &mut Device, receiver: &mut Device) -> Result<()> {
    let install = sender.library.join("steamapps/common/Fixture");
    fs::create_dir(&install)?;
    let payload = vec![0x5a; BYTES];
    fs::write(install.join("payload.bin"), &payload)?;
    let peer = sender
        .engine
        .execute(
            "peer.probe",
            json!({"address": "127.0.0.1", "port": receiver.port}),
        )
        .await?;
    let plan = sender.engine.execute("plan.prepare", json!({
        "appId": 997, "name": "Report probe", "installPath": install, "libraryPath": sender.library,
    })).await?;
    let optional: Vec<_> = plan["optionalFiles"]
        .as_array()
        .context("No optional plan files")?
        .iter()
        .map(|file| file["id"].clone())
        .collect();
    let send = sender
        .engine
        .execute(
            "send.start",
            json!({"planId": plan["id"], "peerId": peer["id"], "selectedOptionalIds": optional}),
        )
        .await?;
    let sender_id = send["id"]
        .as_str()
        .context("No sender session ID")?
        .to_owned();
    let offer = receiver
        .events
        .wait(|events| {
            events
                .iter()
                .find(|event| {
                    event.name == "offer.received" && event.data["bundleId"] == send["bundleId"]
                })
                .map(|event| event.data.clone())
        })
        .await?;
    let receiver_id = offer["sessionId"]
        .as_str()
        .context("No receiver session ID")?
        .to_owned();
    for enabled in [true, false, true] {
        sender.reporting(enabled).await?;
        receiver.reporting(enabled).await?;
        sender.events.drain().await?;
        receiver.events.drain().await?;
        let before_logs = (sender.events.task_logs(), receiver.events.task_logs());
        for (device, id) in [
            (&*sender, sender_id.as_str()),
            (&*receiver, receiver_id.as_str()),
        ] {
            let session = device.session(id).await?;
            ensure!(
                session["id"].as_str() == Some(id) && session["status"] == "waitingForApproval",
                "Report setting replaced or stopped the active attempt: {session}"
            );
            let decoded: Session = serde_json::from_value(session.clone())?;
            ensure!(
                decoded.metrics.enabled == enabled,
                "Report setting did not update the active probe: {session}"
            );
            if !enabled {
                ensure!(
                    decoded.metrics == TransferMetrics::default(),
                    "Disabled probes retained measurements: {session}"
                );
            }
        }
        sender.events.drain().await?;
        receiver.events.drain().await?;
        if !enabled {
            ensure!(
                before_logs == (sender.events.task_logs(), receiver.events.task_logs()),
                "Disabled report probes emitted task logs"
            );
        }
    }
    receiver.engine.execute("offer.accept", json!({"sessionId": receiver_id, "targetLibrary": receiver.library, "luaRoot": receiver.lua, "remember": false})).await?;
    for (device, id) in [
        (&*sender, sender_id.as_str()),
        (&*receiver, receiver_id.as_str()),
    ] {
        device
            .events
            .wait(|events| {
                events
                    .iter()
                    .find(|event| {
                        event.name == "session.updated"
                            && event.data["id"].as_str() == Some(id)
                            && event.data["status"] == "completed"
                    })
                    .map(|event| event.data.clone())
            })
            .await?;
    }
    let sent = sender.events.report(&sender_id).await?;
    let received = receiver.events.report(&receiver_id).await?;
    ensure!(
        sent["metrics"]["sourceReadMs"]
            .as_f64()
            .is_some_and(|value| value > 0.0)
            && sent["metrics"]["sourceReadBytes"]
                .as_u64()
                .is_some_and(|value| value >= BYTES as u64),
        "Sender report omitted real source I/O: {sent}"
    );
    ensure!(
        received["metrics"]["receiverHashMs"]
            .as_f64()
            .is_some_and(|value| value > 0.0)
            && received["metrics"]["receiverHashBytes"]
                .as_u64()
                .is_some_and(|value| value >= BYTES as u64)
            && received["metrics"]["diskWriteMs"]
                .as_f64()
                .is_some_and(|value| value > 0.0)
            && received["metrics"]["diskWriteBytes"]
                .as_u64()
                .is_some_and(|value| value >= BYTES as u64),
        "Receiver report omitted real verification/writes: {received}"
    );
    ensure!(
        fs::read(
            receiver
                .library
                .join("steamapps/common/Fixture/payload.bin")
        )? == payload,
        "Report probe changed transferred data"
    );
    for device in [&*sender, &*receiver] {
        ensure!(
            !device
                .events
                .events
                .lock()
                .unwrap()
                .iter()
                .any(|event| event.name == "session.report"),
            "Report bypassed task logs"
        );
    }
    Ok(())
}

#[tokio::test(flavor = "multi_thread", worker_threads = 4)]
async fn report_setting_controls_the_same_active_attempt_and_emits_only_task_logs() -> Result<()> {
    let fixture = Fixture::new()?;
    let mut sender = Device::new(&fixture.root.join("sender"), "Report sender").await?;
    let receiver = Device::new(&fixture.root.join("receiver"), "Report receiver").await;
    let mut receiver = match receiver {
        Ok(receiver) => receiver,
        Err(error) => {
            sender.close().await?;
            return Err(error);
        }
    };
    let result = tokio::time::timeout(WAIT, exercise(&mut sender, &mut receiver))
        .await
        .context("Active report setting regression timed out")
        .and_then(|result| result);
    let sender_closed = sender.close().await;
    let receiver_closed = receiver.close().await;
    result?;
    sender_closed?;
    receiver_closed?;
    no_report_files(&fixture.root)?;
    Ok(())
}
