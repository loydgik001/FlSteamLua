use super::rpc::{peer_url, selected_bytes};
use super::*;
use crate::{
    model::{FileSummary, SendBatchResult},
    wire::{FileMetadata, GameTransfer, PrepareUpload, UploadDecision},
};
use bytes::Bytes;
use futures_util::{StreamExt, stream};
use sha1::{Digest, Sha1};
use std::collections::{BTreeMap, HashSet};

impl Engine {
    pub(super) async fn start_batch(
        self: &Arc<Self>,
        plan_id: String,
        peer_ids: Vec<String>,
        optional: Vec<String>,
        compression: bool,
    ) -> Result<SendBatchResult> {
        let _launch = self.launch_lock.lock().await;
        ensure!(
            !peer_ids.is_empty() && peer_ids.len() <= 16,
            "Select between 1 and 16 receiving devices"
        );
        let mut seen = HashSet::new();
        let peers: Vec<_> = peer_ids
            .into_iter()
            .map(|id| {
                ensure!(
                    seen.insert(id.clone()),
                    "Receiving device was selected more than once"
                );
                self.peer(&id)
            })
            .collect::<Result<_>>()?;
        let draft = self
            .state
            .lock()
            .unwrap()
            .plans
            .get(&plan_id)
            .cloned()
            .context("Transfer plan is no longer available")?;
        let plan = Arc::new(crate::plan::select(&draft, &optional)?);
        let batch_id = uuid::Uuid::new_v4().to_string();
        let bundle_id = uuid::Uuid::new_v4().to_string();
        let batch = Arc::new(Batch {
            id: batch_id.clone(),
            plan: plan.clone(),
            prepared: OnceCell::new(),
            ready: tokio::sync::Notify::new(),
            cancel: self.lifecycle.child_token(),
            members: Mutex::new(Vec::new()),
        });
        let mut runtimes = Vec::new();
        for peer in peers {
            let session = Session {
                id: uuid::Uuid::new_v4().to_string(),
                batch_id: batch_id.clone(),
                batch_size: peer_ids_len(&seen),
                bundle_id: bundle_id.clone(),
                app_id: plan.app_id,
                game_name: plan.game_name.clone(),
                cover_url: plan.cover_url.clone(),
                direction: "send".to_owned(),
                peer_id: peer.id.clone(),
                peer_alias: peer.alias.clone(),
                peer_address: peer.address.clone(),
                peer_fingerprint: peer.fingerprint.clone(),
                status: "queued".to_owned(),
                compression_enabled: compression,
                total_bytes: selected_bytes(&plan),
                total_files: plan.files.len() as u32,
                can_pause: true,
                created_at: now_sec(),
                ..Session::default()
            };
            let runtime = Runtime::new(session, peer, Some(plan.clone()));
            runtimes.push(runtime);
        }
        *batch.members.lock().unwrap() = runtimes.clone();
        {
            let mut state = self.state.lock().unwrap();
            state.batches.insert(batch_id.clone(), batch.clone());
            for runtime in &runtimes {
                state.sessions.insert(
                    runtime.state.lock().unwrap().session.id.clone(),
                    runtime.clone(),
                );
            }
        }
        for runtime in &runtimes {
            let peer = runtime.state.lock().unwrap().peer.clone();
            self.launch_send(runtime.clone(), peer, plan.clone(), Some(batch.clone()));
        }
        self.launch_preparation(batch);
        let sessions = runtimes
            .iter()
            .map(|runtime| self.snapshot(runtime))
            .collect();
        Ok(SendBatchResult {
            batch_id,
            bundle_id,
            sessions,
        })
    }

    pub(super) fn launch_send(
        self: &Arc<Self>,
        runtime: Arc<Runtime>,
        peer: Peer,
        plan: Arc<Plan>,
        batch: Option<Arc<Batch>>,
    ) {
        let config = self.config();
        let (generation, cancel) = {
            let mut state = runtime.state.lock().unwrap();
            state.running = true;
            state.generation += 1;
            state.cancel = self.lifecycle.child_token();
            state.stop_status = None;
            state.control_token = Some(uuid::Uuid::new_v4().to_string());
            state.metrics = crate::metrics::MetricRecorder::new(config.report_enabled);
            state.metrics.phase("queued");
            state
                .metrics
                .set_stream_concurrency(config.parallel_streams as usize);
            state.report_enabled = config.report_enabled;
            state.parallel_streams = config.parallel_streams;
            runtime.io_tasks.reopen();
            state.report_base_network_bytes = state.session.network_bytes;
            (state.generation, state.cancel.clone())
        };
        let engine = self.clone();
        self.emit("session.updated", self.snapshot(&runtime));
        self.start_report_monitor(runtime.clone(), generation);
        self.workers.spawn(async move {
            let outcome = engine
                .run_send(
                    runtime.clone(),
                    peer,
                    plan,
                    batch.clone(),
                    generation,
                    cancel,
                )
                .await;
            if outcome
                .as_ref()
                .err()
                .and_then(|error| error.downcast_ref::<reqwest::Error>())
                .is_some_and(reqwest::Error::is_timeout)
            {
                runtime.state.lock().unwrap().metrics.timeout();
            }
            runtime.io_tasks.close();
            runtime.io_tasks.wait().await;
            let stopped = runtime.state.lock().unwrap().stop_status.clone();
            let status = stopped.unwrap_or_else(|| {
                if outcome.is_ok() {
                    "completed".to_owned()
                } else if outcome
                    .as_ref()
                    .err()
                    .is_some_and(|e| e.to_string().contains("HTTP 403"))
                {
                    "rejected".to_owned()
                } else {
                    "failed".to_owned()
                }
            });
            if outcome.is_err() && status == "failed" {
                engine.notify_stop(&runtime, "paused").await;
            }
            {
                let mut state = runtime.state.lock().unwrap();
                if state.generation != generation {
                    return;
                }
                state.session.status = status.clone();
                state.session.speed = 0.0;
                state.session.disk_speed = 0.0;
                state.session.error = if status == "failed" {
                    outcome.err().map(|e| e.to_string()).unwrap_or_default()
                } else {
                    String::new()
                };
                state.metrics.phase(&status);
                state.session.metrics = state.metrics.snapshot();
            }
            if let Err(error) = engine.persist(&runtime).await {
                eprintln!("Cannot save send history: {error}");
            }
            let _ = engine
                .emit_required("session.updated", engine.snapshot(&runtime))
                .await;
            engine.final_report(&runtime, generation).await;
            {
                let mut state = runtime.state.lock().unwrap();
                state.running = false;
                state.cancel.cancel();
            }
            runtime.done.notify_waiters();
            if let Some(batch) = batch
                && batch.members.lock().unwrap().iter().all(|r| {
                    let s = r.state.lock().unwrap();
                    !s.running && terminal(&s.session.status)
                })
            {
                engine.state.lock().unwrap().batches.remove(&batch.id);
            }
        });
    }

    fn launch_preparation(self: &Arc<Self>, batch: Arc<Batch>) {
        let engine = Arc::downgrade(self);
        let members: Vec<_> = batch
            .members
            .lock()
            .unwrap()
            .iter()
            .map(|runtime| (runtime.clone(), runtime.state.lock().unwrap().generation))
            .collect();
        self.workers.spawn(async move {
            let plan = batch.plan.clone();
            let cancel = batch.cancel.clone();
            let result = tokio::task::spawn_blocking(move || {
                crate::plan::prepare(
                    &plan,
                    || cancel.is_cancelled(),
                    |file| {
                        if let Some(engine) = engine.upgrade() {
                            for (runtime, generation) in &members {
                                engine.update(runtime, *generation, false, |s| {
                                    s.status = "preparing".to_owned();
                                    s.calculation_file = file.to_owned();
                                });
                            }
                        }
                    },
                )
            })
            .await;
            let result = match result {
                Ok(Ok(plan)) => Ok(Arc::new(plan)),
                Ok(Err(error)) => Err(error.to_string()),
                Err(error) => Err(error.to_string()),
            };
            let _ = batch.prepared.set(result);
            batch.ready.notify_waiters();
        });
    }

    async fn prepared(self: &Arc<Self>, batch: &Arc<Batch>) -> Result<Arc<Plan>> {
        loop {
            let ready = batch.ready.notified();
            tokio::pin!(ready);
            ready.as_mut().enable();
            if let Some(plan) = batch.prepared.get() {
                return plan.clone().map_err(anyhow::Error::msg);
            }
            ready.await;
        }
    }

    async fn run_send(
        self: &Arc<Self>,
        runtime: Arc<Runtime>,
        peer: Peer,
        plan: Arc<Plan>,
        batch: Option<Arc<Batch>>,
        generation: u64,
        cancel: CancellationToken,
    ) -> Result<()> {
        self.update(&runtime, generation, true, |s| {
            s.status = "preparing".to_owned()
        });
        let plan = if let Some(batch) = batch {
            tokio::select! {_ = cancel.cancelled()=>anyhow::bail!("Transfer stopped"), plan=self.prepared(&batch)=>plan?}
        } else {
            ensure!(
                !plan.chunks.is_empty() || selected_bytes(&plan) == 0,
                "Transfer was interrupted before its plan was prepared; start a new transfer"
            );
            crate::plan::validate_wire(&plan)?;
            plan
        };
        let (session_id, bundle_id, resume_id, control_token, compression) = {
            let mut state = runtime.state.lock().unwrap();
            state.plan = Some(plan.clone());
            (
                state.session.id.clone(),
                state.session.bundle_id.clone(),
                state.remote_session_id.clone(),
                state.control_token.clone().unwrap(),
                state.session.compression_enabled,
            )
        };
        self.update(&runtime, generation, true, |s| {
            s.total_bytes = selected_bytes(&plan);
            s.total_chunks = plan.chunks.len() as u32;
            s.total_files = plan.files.len() as u32;
            s.calculation_file.clear();
            s.patch_files = plan
                .files
                .iter()
                .filter(|f| !f.patch_reason.is_empty())
                .map(|f| FileSummary {
                    id: f.id.clone(),
                    relative_path: f.relative_path.clone(),
                    size: f.size,
                    category: f.category.clone(),
                    expected_size: f.expected_size,
                    actual_size: f.size,
                    reason: f.patch_reason.clone(),
                })
                .collect();
            s.patched_bytes = s.patch_files.iter().map(|f| f.size).sum();
            s.status = "waitingForApproval".to_owned();
        });
        self.persist(&runtime).await?;
        let client = self.client(&peer)?;
        let files: BTreeMap<_, _> = plan
            .chunks
            .iter()
            .map(|chunk| {
                (
                    chunk.id.clone(),
                    FileMetadata {
                        id: chunk.id.clone(),
                        file_name: format!("{}.bin", chunk.id),
                        size: chunk.size,
                        file_type: "application/octet-stream".to_owned(),
                        sha256: String::new(),
                    },
                )
            })
            .collect();
        let request = PrepareUpload {
            info: self.info(false),
            files,
            fl_steam_lua: GameTransfer {
                sender_session_id: session_id.clone(),
                control_token: control_token.clone(),
                bundle_id,
                resume_session_id: resume_id,
                plan: (*plan).clone(),
                compression_enabled: compression,
            },
        };
        {
            let mut state = runtime.state.lock().unwrap();
            if state.remote_session_id.is_none() {
                state.remote_token = Some(control_token);
            }
        }
        let prepared = client
            .post(peer_url(&peer, "/api/localsend/v2/prepare-upload"))
            .json(&request)
            .timeout(Duration::from_secs(1800))
            .send();
        let response = tokio::select! {_ = cancel.cancelled()=>anyhow::bail!("Transfer stopped"),response=prepared=>response.map_err(reqwest::Error::without_url)?};
        let decision: UploadDecision = transport::response_json(response).await?;
        crate::wire::validate_id(&decision.session_id)?;
        crate::wire::validate_id(&decision.fl_steam_lua.token)?;
        let mut seen = HashSet::new();
        for index in &decision.fl_steam_lua.missing_chunks {
            ensure!(
                (*index as usize) < plan.chunks.len() && seen.insert(*index),
                "Receiver returned invalid chunk selection"
            );
            let id = &plan.chunks[*index as usize].id;
            let token = decision
                .files
                .get(id)
                .context("Receiver omitted an upload token")?;
            crate::wire::validate_id(token)?;
        }
        ensure!(
            decision.files.len() == seen.len(),
            "Receiver returned unexpected upload tokens"
        );
        {
            let mut state = runtime.state.lock().unwrap();
            state.remote_session_id = Some(decision.session_id.clone());
            state.remote_token = Some(decision.fl_steam_lua.token.clone());
            let remote_metrics = &decision.fl_steam_lua.session.metrics;
            state.metrics.set_transport(
                &remote_metrics.protocol,
                &remote_metrics.tls_version,
                &remote_metrics.tls_cipher,
            );
            state.transport = (
                remote_metrics.protocol.clone(),
                remote_metrics.tls_version.clone(),
                remote_metrics.tls_cipher.clone(),
            );
        }
        self.copy_receiver_progress(&runtime, generation, &decision.fl_steam_lua.session);
        self.persist(&runtime).await?;
        self.update(&runtime, generation, true, |s| {
            s.status = "transferring".to_owned()
        });
        let parallel = runtime.state.lock().unwrap().parallel_streams as usize;
        let sources = chunk_sources(&plan);
        let mut uploads=stream::iter(decision.fl_steam_lua.missing_chunks.iter().copied().map(|index|{
            let engine=self.clone();let runtime=runtime.clone();let peer=peer.clone();let client=client.clone();let plan=plan.clone();let sources=sources.clone();let cancel=cancel.clone();let decision=&decision;
            async move{
                let chunk=&plan.chunks[index as usize];
                let units=chunk.size.div_ceil(1024*1024).max(1)as u32;
                let metrics=runtime.state.lock().unwrap().metrics.clone();let queue=metrics.span(crate::metrics::WorkMetric::QueueWait,0);
                let _memory=tokio::select!{_ = cancel.cancelled()=>anyhow::bail!("Transfer stopped"),permit=engine.memory.clone().acquire_many_owned(units)=>permit?};
                drop(queue);let in_flight=metrics.in_flight(chunk.size);
                let reader=engine.clone();let chunk_for_read=chunk.clone();let source_for_read=sources[index as usize].clone();
                let read_metrics=metrics.clone();
                let read=runtime.io_tasks.spawn(async move{
                    let payload=reader.read_chunk(chunk_for_read,source_for_read,compression,read_metrics).await?;
                    Ok::<_,anyhow::Error>((payload,_memory,in_flight))
                });
                let (payload,_memory,_in_flight)=read.await??;
                let(encoded,encoding)=match &payload.encoded{Some(bytes)=>(bytes.clone(),"lz4"),None=>(payload.raw.clone(),"raw")};
                let network_bytes=encoded.len()as u64;
                let mut ack=metrics.ack_span();let network=metrics.span(crate::metrics::WorkMetric::NetworkRequest,network_bytes);
                let body=client.post(peer_url(&peer,"/api/localsend/v2/upload"))
                    .query(&[("sessionId",decision.session_id.as_str()),("fileId",chunk.id.as_str()),("token",decision.files[&chunk.id].as_str())])
                    .header("x-flsteamlua-encoding",encoding).body(encoded).timeout(Duration::from_secs(60)).send();
                let response=tokio::select!{_ = cancel.cancelled()=>anyhow::bail!("Transfer stopped"),response=body=>response.map_err(reqwest::Error::without_url)?};
                if !response.status().is_success(){let _:Value=transport::response_json(response).await?;}
                ack.confirm();drop(ack);drop(network);
                engine.update(&runtime,generation,false,|s|{s.network_bytes+=network_bytes;s.raw_network_bytes+=chunk.size;});
                Ok::<(),anyhow::Error>(())
            }
        })).buffer_unordered(parallel);
        let mut progress = Box::pin(stream::unfold((), |()| async {
            tokio::time::sleep(Duration::from_millis(100)).await;
            Some((self.receiver_status(&client, &peer, &decision).await, ()))
        }));
        loop {
            tokio::select! {
                _ = cancel.cancelled()=>anyhow::bail!("Transfer stopped"),
                upload=uploads.next()=>match upload{Some(result)=>result?,None=>break},
                remote = progress.next()=>{
                    let remote=remote.unwrap()?;
                    self.copy_receiver_progress(&runtime,generation,&remote);
                    ensure!(!matches!(remote.status.as_str(),"failed"|"cancelled"|"paused"),"Receiver stopped transfer: {} {}",remote.status,remote.error);
                }
            }
        }
        drop(uploads);
        drop(progress);
        let finish = client
            .post(peer_url(&peer, "/api/flsteamlua/v1/finish"))
            .query(&[
                ("sessionId", decision.session_id.as_str()),
                ("token", decision.fl_steam_lua.token.as_str()),
            ])
            .timeout(Duration::from_secs(10))
            .send();
        let response = tokio::select! {_ = cancel.cancelled()=>anyhow::bail!("Transfer stopped"),response=finish=>response.map_err(reqwest::Error::without_url)?};
        if !response.status().is_success() {
            let _: Value = transport::response_json(response).await?;
        }
        self.update(&runtime, generation, true, |s| {
            s.transferred_bytes = s.total_bytes;
            s.completed_chunks = s.total_chunks;
        });
        Ok(())
    }

    async fn receiver_status(
        &self,
        client: &reqwest::Client,
        peer: &Peer,
        decision: &UploadDecision,
    ) -> Result<Session> {
        let response = client
            .get(peer_url(peer, "/api/flsteamlua/v1/status"))
            .query(&[
                ("sessionId", decision.session_id.as_str()),
                ("token", decision.fl_steam_lua.token.as_str()),
            ])
            .timeout(Duration::from_secs(10))
            .send()
            .await
            .map_err(reqwest::Error::without_url)?;
        let status: Session = transport::response_json(response).await?;
        ensure!(
            status.id == decision.session_id && status.direction == "receive",
            "Receiver returned invalid session progress"
        );
        Ok(status)
    }

    fn copy_receiver_progress(&self, runtime: &Runtime, generation: u64, remote: &Session) {
        self.update(runtime, generation, false, |s| {
            s.transferred_bytes = remote.transferred_bytes;
            s.completed_chunks = remote.completed_chunks;
            s.cached_chunks = remote.cached_chunks;
            s.disk_bytes = remote.disk_bytes;
            s.disk_speed = remote.disk_speed;
            s.installed_bytes = remote.installed_bytes;
            s.installed_files = remote.installed_files;
        });
    }

    async fn read_chunk(
        self: &Arc<Self>,
        chunk: crate::model::Chunk,
        source: ChunkSource,
        compress: bool,
        metrics: Arc<crate::metrics::MetricRecorder>,
    ) -> Result<Arc<CachedChunk>> {
        let key = format!("{}:{}:{compress}", chunk.id, chunk.size);
        let (cell, shared) = {
            let mut cache = self.chunks.lock().unwrap();
            if let Some(cell) = cache.values.get(&key) {
                (cell.clone(), true)
            } else {
                let cell = Arc::new(OnceCell::new());
                cache.values.insert(key.clone(), cell.clone());
                cache.order.push_back(key.clone());
                (cell, false)
            }
        };
        let chunk_size = chunk.size;
        let value = cell
            .get_or_init(|| async {
                let reader = self.clone();
                let metrics = metrics.clone();
                let queued = metrics.span(crate::metrics::WorkMetric::QueueWait, 0);
                let result = tokio::task::spawn_blocking(move || -> Result<Arc<CachedChunk>> {
                    drop(queued);
                    let file = reader.source_file(&source)?;
                    let metadata = file.metadata()?;
                    ensure!(
                        metadata.is_file()
                            && metadata.len() == source.file_size
                            && modified_time(&metadata) == source.modified,
                        "Source file changed after preparation: {}",
                        source
                            .path
                            .file_name()
                            .unwrap_or_default()
                            .to_string_lossy()
                    );
                    let mut raw = vec![0; chunk.size as usize];
                    {
                        let _read =
                            metrics.span(crate::metrics::WorkMetric::SourceRead, chunk.size);
                        read_source(&file, &mut raw, source.offset)?;
                    }
                    let hash = metrics.span(crate::metrics::WorkMetric::SourceHash, chunk.size);
                    ensure!(
                        hex::encode(Sha1::digest(&raw)) == chunk.sha1,
                        "Source chunk changed after preparation"
                    );
                    drop(hash);
                    let encoded = if compress {
                        let _compression =
                            metrics.span(crate::metrics::WorkMetric::Compression, chunk.size);
                        let encoded = lz4_flex::block::compress(&raw);
                        if encoded.len() + 64 < raw.len() {
                            Some(Bytes::from(encoded))
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    Ok(Arc::new(CachedChunk {
                        raw: Bytes::from(raw),
                        encoded,
                    }))
                })
                .await;
                match result {
                    Ok(Ok(value)) => Ok(value),
                    Ok(Err(error)) => Err(error.to_string()),
                    Err(error) => Err(error.to_string()),
                }
            })
            .await
            .clone();
        let value = match value {
            Ok(value) => value,
            Err(failure) => {
                let mut cache = self.chunks.lock().unwrap();
                cache.values.remove(&key);
                cache.order.retain(|item| item != &key);
                return Err(anyhow::Error::msg(failure));
            }
        };
        if shared {
            metrics.cache_hit(chunk_size);
        }
        {
            let mut cache = self.chunks.lock().unwrap();
            cache.bytes = cache
                .values
                .values()
                .filter_map(|c| c.get())
                .filter_map(|v| v.as_ref().ok())
                .map(|v| v.raw.len() as u64 + v.encoded.as_ref().map_or(0, |v| v.len() as u64))
                .sum();
            while cache.bytes > 64 * 1024 * 1024 {
                let Some(old) = cache.order.pop_front() else {
                    break;
                };
                if let Some(cell) = cache.values.remove(&old)
                    && let Some(Ok(v)) = cell.get()
                {
                    cache.bytes = cache.bytes.saturating_sub(
                        v.raw.len() as u64 + v.encoded.as_ref().map_or(0, |v| v.len() as u64),
                    );
                }
            }
        }
        Ok(value)
    }

    fn source_file(&self, source: &ChunkSource) -> Result<Arc<File>> {
        let mut cache = self.source_files.lock().unwrap();
        cache.clock += 1;
        let clock = cache.clock;
        if let Some((file, used)) = cache.files.get_mut(&source.path) {
            *used = clock;
            return Ok(file.clone());
        }
        let metadata = fs::symlink_metadata(&source.path)?;
        ensure!(
            metadata.is_file() && !metadata.file_type().is_symlink(),
            "Transfer source must be an ordinary file"
        );
        let file = Arc::new(File::open(&source.path)?);
        if cache.files.len() >= 64 {
            let oldest = cache
                .files
                .iter()
                .min_by_key(|(_, (_, used))| *used)
                .map(|(path, _)| path.clone())
                .unwrap();
            cache.files.remove(&oldest);
        }
        cache
            .files
            .insert(source.path.clone(), (file.clone(), clock));
        Ok(file)
    }
}

#[derive(Clone)]
struct ChunkSource {
    path: PathBuf,
    offset: u64,
    file_size: u64,
    modified: i64,
}

fn chunk_sources(plan: &Plan) -> Arc<Vec<ChunkSource>> {
    let mut sources: Vec<Option<ChunkSource>> = vec![None; plan.chunks.len()];
    for file in &plan.files {
        for chunk in &file.chunks {
            let index = chunk.chunk_index as usize;
            if sources[index].is_none() {
                sources[index] = Some(ChunkSource {
                    path: file.source_path.clone(),
                    offset: chunk.offset,
                    file_size: file.size,
                    modified: file.source_modified,
                });
            }
        }
    }
    Arc::new(
        sources
            .into_iter()
            .map(|s| s.expect("validated plan has a source for every chunk"))
            .collect(),
    )
}

fn modified_time(metadata: &fs::Metadata) -> i64 {
    metadata
        .modified()
        .ok()
        .and_then(|t| t.duration_since(UNIX_EPOCH).ok())
        .map_or(0, |t| t.as_millis() as i64)
}
fn peer_ids_len(peers: &HashSet<String>) -> u32 {
    peers.len() as u32
}

fn read_source(file: &File, mut bytes: &mut [u8], mut offset: u64) -> std::io::Result<()> {
    while !bytes.is_empty() {
        #[cfg(windows)]
        let read = {
            use std::os::windows::fs::FileExt;
            file.seek_read(bytes, offset)?
        };
        #[cfg(unix)]
        let read = {
            use std::os::unix::fs::FileExt;
            file.read_at(bytes, offset)?
        };
        if read == 0 {
            return Err(std::io::ErrorKind::UnexpectedEof.into());
        }
        offset += read as u64;
        bytes = &mut bytes[read..];
    }
    Ok(())
}
