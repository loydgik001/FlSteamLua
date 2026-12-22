use crate::metrics::{MetricRecorder, MetricSpan, WorkMetric};
use crate::model::Plan;
use crate::plan::{self, Vdf, VdfValue};
use anyhow::{Context, Result, bail, ensure};
use bytes::Bytes;
use sha1::{Digest, Sha1};
use sha2::Sha256;
use std::collections::HashMap;
use std::fs::{self, File, Metadata, OpenOptions};
use std::io::{self, Read};
use std::path::{Component, Path, PathBuf};
use std::sync::atomic::{AtomicBool, AtomicU8, Ordering};
use std::sync::{Arc, Mutex, OnceLock};
use std::time::{Duration, Instant};
use tokio_util::sync::CancellationToken;

const HANDLE_LIMIT: usize = 64;
const PROGRESS_INTERVAL: Duration = Duration::from_millis(50);

#[derive(Default, Clone)]
pub struct ReceiveProgress {
    pub status: String,
    pub transferred_bytes: u64,
    pub disk_bytes: u64,
    pub installed_bytes: u64,
    pub installed_files: u32,
    pub completed_chunks: u32,
    pub cached_chunks: u32,
}

pub type Progress = Arc<dyn Fn(ReceiveProgress) + Send + Sync>;

pub struct ReceiveContext {
    pub cancel: CancellationToken,
    pub progress: Progress,
    pub metrics: Arc<MetricRecorder>,
}

type CommitGuard = Arc<dyn Fn() -> bool + Send + Sync>;

#[derive(Clone, Copy)]
struct ChunkReference {
    file: usize,
    offset: u64,
    size: u64,
}

#[derive(Clone, Copy)]
struct ChunkSource {
    file: usize,
    staged: bool,
    offset: u64,
}

struct FilePaths {
    staged: PathBuf,
    target: PathBuf,
}

struct CachedFile {
    handle: Arc<File>,
    writable: bool,
    used: u64,
}

#[derive(Default)]
struct FileCache {
    files: HashMap<PathBuf, CachedFile>,
    clock: u64,
}

struct State {
    progress: ReceiveProgress,
    pending: Vec<u32>,
    emitted: Instant,
}

pub struct Incoming {
    plan: Arc<Plan>,
    target: PathBuf,
    lua_root: PathBuf,
    session_id: String,
    stage: PathBuf,
    game_stage: PathBuf,
    game_target: PathBuf,
    paths: Vec<FilePaths>,
    references: Vec<Vec<ChunkReference>>,
    staged: OnceLock<Vec<bool>>,
    present: Vec<AtomicU8>,
    cache: Mutex<FileCache>,
    state: Mutex<State>,
    cancel: CancellationToken,
    progress: Progress,
    metrics: Arc<MetricRecorder>,
    commit_guard: Mutex<Option<CommitGuard>>,
    owns_stage: AtomicBool,
    closed: AtomicBool,
    committed: AtomicBool,
}

impl Incoming {
    pub async fn prepare(
        plan: Arc<Plan>,
        target: PathBuf,
        lua_root: PathBuf,
        session_id: String,
        resume: bool,
        context: ReceiveContext,
    ) -> Result<Arc<Self>> {
        let ReceiveContext {
            cancel,
            progress,
            metrics,
        } = context;
        plan::safe_name(&session_id)?;
        let stage = target
            .join("steamapps/.flsteamlua-staging")
            .join(&session_id);
        let game_stage = stage.join("game");
        let game_target = target.join("steamapps/common").join(&plan.install_dir);
        check_target(&target, &stage)?;
        check_target(&target, &game_target)?;
        if !plan.lua_content.is_empty() {
            check_target(&lua_root, &lua_root.join(format!("{}.lua", plan.app_id)))?;
            check_target(
                &lua_root,
                &lua_root
                    .join("Disable")
                    .join(format!("{}.lua", plan.app_id)),
            )?;
        }
        let mut references = vec![Vec::new(); plan.chunks.len()];
        let mut paths = Vec::with_capacity(plan.files.len());
        let mut pending = Vec::with_capacity(plan.files.len());
        for (index, file) in plan.files.iter().enumerate() {
            let (staged, destination) = if file.category == "depotManifest" {
                let name = Path::new(&file.relative_path).file_name().unwrap();
                (
                    stage.join("depotcache").join(name),
                    target.join("steamapps/depotcache").join(name),
                )
            } else {
                (
                    game_stage.join(&file.relative_path),
                    game_target.join(&file.relative_path),
                )
            };
            check_target(&target, &staged)?;
            check_target(&target, &destination)?;
            paths.push(FilePaths {
                staged,
                target: destination,
            });
            pending.push(file.chunks.len() as u32);
            for reference in &file.chunks {
                references[reference.chunk_index as usize].push(ChunkReference {
                    file: index,
                    offset: reference.offset,
                    size: reference.size,
                });
            }
        }
        let installed_files = pending.iter().filter(|count| **count == 0).count() as u32;
        let incoming = Arc::new(Self {
            present: (0..plan.chunks.len()).map(|_| AtomicU8::new(0)).collect(),
            plan,
            target,
            lua_root,
            session_id,
            stage,
            game_stage,
            game_target,
            paths,
            references,
            staged: OnceLock::new(),
            cache: Mutex::default(),
            state: Mutex::new(State {
                progress: ReceiveProgress {
                    status: "preparing".to_owned(),
                    installed_files,
                    ..ReceiveProgress::default()
                },
                pending,
                emitted: Instant::now(),
            }),
            cancel,
            progress,
            metrics,
            commit_guard: Mutex::new(None),
            owns_stage: AtomicBool::new(false),
            closed: AtomicBool::new(false),
            committed: AtomicBool::new(false),
        });
        let preparing = incoming.clone();
        let result = tokio::task::spawn_blocking(move || preparing.prepare_local(resume)).await?;
        if let Err(error) = result {
            incoming.clear_handles();
            if !resume && incoming.owns_stage.load(Ordering::Acquire) {
                check_target(&incoming.target, &incoming.stage)?;
                fs::remove_dir_all(&incoming.stage)
                    .context("remove incomplete receive preparation")?;
            }
            return Err(error);
        }
        incoming.report(Some("transferring"), true);
        Ok(incoming)
    }

    pub fn missing(&self) -> Vec<u32> {
        self.present
            .iter()
            .enumerate()
            .filter_map(|(index, present)| {
                (present.load(Ordering::Acquire) != 2).then_some(index as u32)
            })
            .collect()
    }

    pub fn set_commit_guard(&self, guard: Arc<dyn Fn() -> bool + Send + Sync>) {
        *self.commit_guard.lock().unwrap() = Some(guard);
    }

    pub async fn write_chunk(self: &Arc<Self>, index: u32, bytes: Bytes) -> Result<()> {
        self.check_cancelled()?;
        ensure!(
            !self.closed.load(Ordering::Acquire),
            "receive session is closed"
        );
        let incoming = self.clone();
        tokio::task::spawn_blocking(move || incoming.write_chunk_local(index, bytes)).await?
    }

    pub async fn finish(self: &Arc<Self>, skip_steam_running_check: bool) -> Result<()> {
        if self.committed.load(Ordering::Acquire) {
            return Ok(());
        }
        self.check_cancelled()?;
        ensure!(
            self.missing().is_empty(),
            "receive session still has missing chunks"
        );
        self.report(Some("verifying"), true);
        self.clear_handles();
        let incoming = self.clone();
        tokio::task::spawn_blocking(move || incoming.verify_files(true)).await??;
        let mut waited = false;
        if !skip_steam_running_check {
            loop {
                self.check_cancelled()?;
                if !tokio::task::spawn_blocking(steam_running).await?? {
                    break;
                }
                waited = true;
                self.report(Some("waitingForSteamExit"), true);
                tokio::select! {
                    _ = self.cancel.cancelled() => bail!("receive session cancelled"),
                    _ = tokio::time::sleep(Duration::from_secs(2)) => {}
                }
            }
        }
        if waited {
            let incoming = self.clone();
            tokio::task::spawn_blocking(move || incoming.verify_files(false)).await??;
        }
        self.clear_handles();
        let guard = self.commit_guard.lock().unwrap().clone();
        if let Some(guard) = guard {
            ensure!(guard(), "receive session cancelled before installation");
        } else {
            self.check_cancelled()?;
        }
        self.report(Some("committing"), true);
        let incoming = self.clone();
        tokio::task::spawn_blocking(move || incoming.install()).await??;
        self.committed.store(true, Ordering::Release);
        self.report(Some("completed"), true);
        Ok(())
    }

    pub async fn close(self: &Arc<Self>, discard: bool) -> Result<()> {
        self.closed.store(true, Ordering::Release);
        self.clear_handles();
        if self.committed.load(Ordering::Acquire) {
            return Ok(());
        }
        let incoming = self.clone();
        tokio::task::spawn_blocking(move || {
            check_target(&incoming.target, &incoming.stage)?;
            if discard {
                match fs::remove_dir_all(&incoming.stage) {
                    Ok(()) => {}
                    Err(error) if error.kind() == io::ErrorKind::NotFound => {}
                    Err(error) => return Err(error).context("discard cancelled receive data"),
                }
            } else if let Some(staged) = incoming.staged.get() {
                for (index, required) in staged.iter().enumerate() {
                    if !required {
                        continue;
                    }
                    let path = &incoming.paths[index].staged;
                    check_target(&incoming.target, path)?;
                    match open_file(path, true, None) {
                        Ok(handle) => {
                            let _span = incoming
                                .metrics
                                .span(WorkMetric::DiskFlush, handle.metadata()?.len());
                            handle.sync_data().context("save resumable receive data")?;
                        }
                        Err(error)
                            if error
                                .downcast_ref::<io::Error>()
                                .is_some_and(|error| error.kind() == io::ErrorKind::NotFound) => {}
                        Err(error) => return Err(error),
                    }
                }
            }
            Ok(())
        })
        .await?
    }

    fn prepare_local(&self, resume: bool) -> Result<()> {
        self.check_cancelled()?;
        self.report(None, true);
        check_target(&self.target, &self.stage)?;
        let saved_stage = if resume {
            match fs::symlink_metadata(&self.stage) {
                Ok(metadata) => {
                    ensure!(
                        metadata.is_dir() && !linked(&metadata),
                        "invalid saved receive staging"
                    );
                    true
                }
                Err(error) if error.kind() == io::ErrorKind::NotFound => false,
                Err(error) => return Err(error).context("inspect saved receive staging"),
            }
        } else {
            false
        };
        if saved_stage {
            let marker = self.stage.join("plan-id");
            check_target(&self.target, &marker)?;
            let handle = open_file(&marker, false, None).context("resume data is unavailable")?;
            ensure!(
                handle.metadata()?.len() <= 128,
                "invalid saved receive plan identity"
            );
            let mut identity = String::new();
            handle
                .take(129)
                .read_to_string(&mut identity)
                .context("read saved receive plan identity")?;
            ensure!(
                identity == self.plan.id,
                "resume data belongs to a different transfer plan"
            );
        } else {
            fs::create_dir_all(self.stage.parent().unwrap())
                .context("create receive staging parent")?;
            check_target(&self.target, &self.stage)?;
            fs::create_dir(&self.stage)
                .context("new receive session staging already exists or cannot be created")?;
            self.owns_stage.store(true, Ordering::Release);
            fs::write(self.stage.join("plan-id"), self.plan.id.as_bytes())
                .context("save receive plan identity")?;
        }
        fs::create_dir_all(&self.game_stage)?;
        fs::create_dir_all(self.stage.join("depotcache"))?;
        let mut complete = Vec::with_capacity(self.paths.len());
        let mut target_available = Vec::with_capacity(self.paths.len());
        let mut stage_available = Vec::with_capacity(self.paths.len());
        for (index, paths) in self.paths.iter().enumerate() {
            check_target(&self.target, &paths.target)?;
            let (available, exact) = match fs::symlink_metadata(&paths.target) {
                Ok(metadata) => (
                    metadata.is_file() && !linked(&metadata),
                    metadata.is_file()
                        && !linked(&metadata)
                        && metadata.len() == self.plan.files[index].size,
                ),
                Err(error)
                    if error.kind() == io::ErrorKind::NotFound
                        || error.kind() == io::ErrorKind::PermissionDenied =>
                {
                    (false, false)
                }
                Err(error) => return Err(error).context("inspect existing game content"),
            };
            complete.push(exact);
            target_available.push(available);
            stage_available.push(
                resume
                    && fs::symlink_metadata(&paths.staged)
                        .is_ok_and(|metadata| metadata.is_file() && !linked(&metadata)),
            );
        }
        let mut sources = vec![None; self.plan.chunks.len()];
        let mut buffer = vec![
            0;
            self.plan
                .chunks
                .iter()
                .map(|chunk| chunk.size)
                .max()
                .unwrap_or(0) as usize
        ];
        for (index, references) in self.references.iter().enumerate() {
            self.check_cancelled()?;
            for reference in references {
                if stage_available[reference.file] && sources[index].is_none() {
                    let source = ChunkSource {
                        file: reference.file,
                        staged: true,
                        offset: reference.offset,
                    };
                    if self.read_candidate(index, source, &mut buffer)? {
                        sources[index] = Some(source);
                    }
                }
                if target_available[reference.file]
                    && (complete[reference.file] || sources[index].is_none())
                {
                    let source = ChunkSource {
                        file: reference.file,
                        staged: false,
                        offset: reference.offset,
                    };
                    if self.read_candidate(index, source, &mut buffer)? {
                        if sources[index].is_none() {
                            sources[index] = Some(source);
                        }
                    } else {
                        complete[reference.file] = false;
                    }
                }
            }
        }
        let staged = complete
            .iter()
            .map(|complete| !complete)
            .collect::<Vec<_>>();
        let mut required = 0_u64;
        for (index, needs_staging) in staged.iter().enumerate() {
            if !needs_staging {
                continue;
            }
            let existing = fs::metadata(&self.paths[index].staged)
                .map(|metadata| metadata.len())
                .unwrap_or(0);
            required += self.plan.files[index].size.saturating_sub(existing);
        }
        check_free_space(&self.target, required)?;
        self.staged.set(staged).unwrap();
        for (index, needs_staging) in self.staged.get().unwrap().iter().enumerate() {
            let planned_size = self.plan.files[index].size;
            let resize_resume = resume
                && fs::metadata(&self.paths[index].staged)
                    .is_ok_and(|metadata| metadata.len() != planned_size);
            if *needs_staging && (planned_size == 0 || resize_resume) {
                self.check_cancelled()?;
                self.file(&self.paths[index].staged, true, Some(planned_size))?;
            }
        }
        for (index, source) in sources.into_iter().enumerate() {
            let Some(source) = source else {
                continue;
            };
            self.check_cancelled()?;
            if !self.read_candidate(index, source, &mut buffer)? {
                continue;
            }
            self.write_data(
                index,
                &buffer[..self.plan.chunks[index].size as usize],
                Some(source),
            )?;
            self.check_cancelled()?;
            self.mark_present(index, true);
        }
        Ok(())
    }

    fn write_chunk_local(&self, index: u32, bytes: Bytes) -> Result<()> {
        self.check_cancelled()?;
        let chunk = self
            .plan
            .chunks
            .get(index as usize)
            .context("unknown receive chunk")?;
        ensure!(
            bytes.len() as u64 == chunk.size,
            "receive chunk size does not match transfer plan"
        );
        let matches = {
            let _span = self
                .metrics
                .span(WorkMetric::ReceiverHash, bytes.len() as u64);
            digest_matches(&chunk.sha1, &bytes)
        };
        ensure!(matches, "receive chunk checksum mismatch");
        let present = &self.present[index as usize];
        match present.compare_exchange(0, 1, Ordering::AcqRel, Ordering::Acquire) {
            Ok(_) => {}
            Err(2) => return Ok(()),
            Err(_) => bail!("receive chunk is already being written"),
        }
        let mut claim = ChunkClaim {
            present,
            completed: false,
        };
        self.write_data(index as usize, &bytes, None)?;
        self.check_cancelled()?;
        self.mark_present(index as usize, false);
        claim.completed = true;
        Ok(())
    }

    fn read_candidate(&self, index: usize, source: ChunkSource, buffer: &mut [u8]) -> Result<bool> {
        self.check_cancelled()?;
        let path = self.source_path(source);
        let handle = match self.file(path, false, None) {
            Ok(handle) => handle,
            Err(error) if error.downcast_ref::<io::Error>().is_some() => return Ok(false),
            Err(error) => return Err(error),
        };
        let size = self.plan.chunks[index].size;
        if handle.metadata()?.len() < source.offset + size {
            return Ok(false);
        }
        let bytes = &mut buffer[..size as usize];
        let read = {
            let mut span = self.metrics.span(WorkMetric::ReceiverRead, 0);
            read_at_exact(&handle, bytes, source.offset, &mut span)
        };
        if read.is_err() {
            return Ok(false);
        }
        let _span = self.metrics.span(WorkMetric::ReceiverHash, size);
        Ok(digest_matches(&self.plan.chunks[index].sha1, bytes))
    }

    fn source_path(&self, source: ChunkSource) -> &Path {
        if source.staged {
            &self.paths[source.file].staged
        } else {
            &self.paths[source.file].target
        }
    }

    fn write_data(&self, index: usize, bytes: &[u8], source: Option<ChunkSource>) -> Result<()> {
        let mut writes = DiskWrites {
            incoming: self,
            bytes: 0,
        };
        for reference in &self.references[index] {
            self.check_cancelled()?;
            if !self.staged.get().unwrap()[reference.file] {
                continue;
            }
            if source.is_some_and(|source| {
                source.staged && source.file == reference.file && source.offset == reference.offset
            }) {
                continue;
            }
            let file = &self.plan.files[reference.file];
            let handle = self.file(&self.paths[reference.file].staged, true, Some(file.size))?;
            {
                let mut span = self.metrics.span(WorkMetric::DiskWrite, 0);
                write_at_all(&handle, bytes, reference.offset, &mut span)
                    .with_context(|| format!("write received file {}", file.relative_path))?;
            }
            writes.bytes += reference.size;
        }
        Ok(())
    }

    fn mark_present(&self, index: usize, cached: bool) {
        {
            let mut state = self.state.lock().unwrap();
            state.progress.completed_chunks += 1;
            if cached {
                state.progress.cached_chunks += 1;
            }
            for reference in &self.references[index] {
                state.progress.transferred_bytes += reference.size;
                state.progress.installed_bytes += reference.size;
                state.pending[reference.file] -= 1;
                if state.pending[reference.file] == 0 {
                    state.progress.installed_files += 1;
                }
            }
        }
        self.present[index].store(2, Ordering::Release);
        self.report(None, index == 0);
    }

    fn file(&self, path: &Path, writable: bool, size: Option<u64>) -> Result<Arc<File>> {
        let mut cache = self.cache.lock().unwrap();
        cache.clock += 1;
        let used = cache.clock;
        if let Some(entry) = cache.files.get_mut(path)
            && (!writable || entry.writable)
        {
            entry.used = used;
            return Ok(entry.handle.clone());
        }
        check_target(&self.target, path)?;
        if writable {
            fs::create_dir_all(path.parent().unwrap())?;
            check_target(&self.target, path)?;
        }
        let handle = Arc::new(open_file(path, writable, size)?);
        if cache.files.len() >= HANDLE_LIMIT {
            let oldest = cache
                .files
                .iter()
                .min_by_key(|(_, entry)| entry.used)
                .map(|(path, _)| path.clone())
                .unwrap();
            cache.files.remove(&oldest);
        }
        cache.files.insert(
            path.to_path_buf(),
            CachedFile {
                handle: handle.clone(),
                writable,
                used,
            },
        );
        Ok(handle)
    }

    fn verify_files(&self, sync: bool) -> Result<()> {
        let mut buffer = vec![0; 1024 * 1024];
        for (index, planned) in self.plan.files.iter().enumerate() {
            self.check_cancelled()?;
            let staged = self.staged.get().unwrap()[index];
            let path = if staged {
                &self.paths[index].staged
            } else {
                &self.paths[index].target
            };
            check_target(&self.target, path)?;
            let mut handle = open_file(path, staged, None)
                .with_context(|| format!("verify received file {}", planned.relative_path))?;
            ensure!(
                handle.metadata()?.len() == planned.size,
                "received file size mismatch: {}",
                planned.relative_path
            );
            if sync && staged {
                let _span = self.metrics.span(WorkMetric::DiskFlush, planned.size);
                handle
                    .sync_all()
                    .context("flush received file before installation")?;
            }
            let mut sha1 = Sha1::new();
            let mut sha256 = Sha256::new();
            let mut remaining = planned.size;
            while remaining > 0 {
                self.check_cancelled()?;
                let length = remaining.min(buffer.len() as u64) as usize;
                {
                    let mut span = self.metrics.span(WorkMetric::ReceiverRead, 0);
                    handle.read_exact(&mut buffer[..length])?;
                    span.set_bytes(length as u64);
                }
                {
                    let _span = self.metrics.span(WorkMetric::ReceiverHash, length as u64);
                    sha1.update(&buffer[..length]);
                    if !planned.sha256.is_empty() {
                        sha256.update(&buffer[..length]);
                    }
                }
                remaining -= length as u64;
            }
            ensure!(
                hex::encode(sha1.finalize()).eq_ignore_ascii_case(&planned.sha1),
                "received file checksum mismatch: {}",
                planned.relative_path
            );
            if !planned.sha256.is_empty() {
                ensure!(
                    hex::encode(sha256.finalize()).eq_ignore_ascii_case(&planned.sha256),
                    "received file SHA256 mismatch: {}",
                    planned.relative_path
                );
            }
            ensure!(
                handle.metadata()?.len() == planned.size,
                "received file changed during verification: {}",
                planned.relative_path
            );
        }
        Ok(())
    }

    fn install(&self) -> Result<()> {
        check_target(&self.target, &self.game_target)?;
        let existing = match fs::symlink_metadata(&self.game_target) {
            Ok(metadata) => {
                ensure!(
                    metadata.is_dir() && !linked(&metadata),
                    "game installation target is not an ordinary directory"
                );
                true
            }
            Err(error) if error.kind() == io::ErrorKind::NotFound => false,
            Err(error) => return Err(error).context("inspect game installation target"),
        };
        for (index, planned) in self.plan.files.iter().enumerate() {
            if !self.staged.get().unwrap()[index]
                || (!existing && planned.category != "depotManifest")
            {
                continue;
            }
            let paths = &self.paths[index];
            check_target(&self.target, &paths.staged)?;
            check_target(&self.target, &paths.target)?;
            fs::create_dir_all(paths.target.parent().unwrap())?;
            check_target(&self.target, &paths.target)?;
            replace_file(&paths.staged, &paths.target)
                .with_context(|| format!("install received file {}", planned.relative_path))?;
        }
        if !existing {
            check_target(&self.target, &self.game_stage)?;
            fs::create_dir_all(self.game_target.parent().unwrap())?;
            check_target(&self.target, &self.game_target)?;
            fs::rename(&self.game_stage, &self.game_target)
                .context("publish verified game directory")?;
        }
        if !self.plan.lua_content.is_empty() {
            let active = self.lua_root.join(format!("{}.lua", self.plan.app_id));
            let disabled = self
                .lua_root
                .join("Disable")
                .join(format!("{}.lua", self.plan.app_id));
            let (destination, other) = if self.plan.lua_enabled {
                (active, disabled)
            } else {
                (disabled, active)
            };
            write_metadata(
                &self.lua_root,
                &destination,
                self.plan.lua_content.as_bytes(),
                &self.session_id,
            )?;
            check_target(&self.lua_root, &other)?;
            match fs::remove_file(other) {
                Ok(()) => {}
                Err(error) if error.kind() == io::ErrorKind::NotFound => {}
                Err(error) => return Err(error).context("remove opposite Lua enabled state"),
            }
        }
        let manifest = sanitized_manifest(&self.plan)?;
        let destination = self
            .target
            .join("steamapps")
            .join(format!("appmanifest_{}.acf", self.plan.app_id));
        write_metadata(
            &self.target,
            &destination,
            manifest.as_bytes(),
            &self.session_id,
        )?;
        {
            let mut state = self.state.lock().unwrap();
            state.progress.installed_bytes = self.plan.files.iter().map(|file| file.size).sum();
            state.progress.installed_files = self.plan.files.len() as u32;
        }
        check_target(&self.target, &self.stage)?;
        // The app manifest already published the installation. Remaining staging
        // can be removed by cache control without changing that completed result.
        if let Err(error) = fs::remove_dir_all(&self.stage) {
            eprintln!("Unable to remove committed receive staging: {error}");
        }
        Ok(())
    }

    fn check_cancelled(&self) -> Result<()> {
        ensure!(!self.cancel.is_cancelled(), "receive session cancelled");
        Ok(())
    }

    fn clear_handles(&self) {
        self.cache.lock().unwrap().files.clear();
    }

    fn report(&self, status: Option<&str>, force: bool) {
        let snapshot = {
            let mut state = self.state.lock().unwrap();
            if let Some(status) = status {
                state.progress.status = status.to_owned();
            }
            if !force && state.emitted.elapsed() < PROGRESS_INTERVAL {
                return;
            }
            state.emitted = Instant::now();
            state.progress.clone()
        };
        (self.progress)(snapshot);
    }
}

struct ChunkClaim<'a> {
    present: &'a AtomicU8,
    completed: bool,
}

impl Drop for ChunkClaim<'_> {
    fn drop(&mut self) {
        if !self.completed {
            self.present.store(0, Ordering::Release);
        }
    }
}

struct DiskWrites<'a> {
    incoming: &'a Incoming,
    bytes: u64,
}

impl Drop for DiskWrites<'_> {
    fn drop(&mut self) {
        if self.bytes != 0 {
            self.incoming.state.lock().unwrap().progress.disk_bytes += self.bytes;
        }
    }
}

fn digest_matches(expected: &str, bytes: &[u8]) -> bool {
    hex::encode(Sha1::digest(bytes)).eq_ignore_ascii_case(expected)
}

fn open_file(path: &Path, writable: bool, size: Option<u64>) -> Result<File> {
    let mut options = OpenOptions::new();
    options
        .read(true)
        .write(writable)
        .create(writable && size.is_some());
    #[cfg(windows)]
    {
        use std::os::windows::fs::OpenOptionsExt;
        use windows_sys::Win32::Storage::FileSystem::{
            FILE_FLAG_OPEN_REPARSE_POINT, FILE_SHARE_DELETE, FILE_SHARE_READ, FILE_SHARE_WRITE,
        };
        options
            .custom_flags(FILE_FLAG_OPEN_REPARSE_POINT)
            .share_mode(FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE);
    }
    let handle = options.open(path)?;
    let metadata = handle.metadata()?;
    ensure!(
        metadata.is_file() && !linked(&metadata),
        "receive content must be an ordinary file"
    );
    if let Some(size) = size {
        handle.set_len(size)?;
    }
    Ok(handle)
}

fn linked(metadata: &Metadata) -> bool {
    #[cfg(windows)]
    {
        use std::os::windows::fs::MetadataExt;
        metadata.file_attributes() & 0x400 != 0
    }
    #[cfg(not(windows))]
    {
        metadata.file_type().is_symlink()
    }
}

pub fn check_target(root: &Path, target: &Path) -> Result<()> {
    ensure!(
        root.is_absolute() && target.is_absolute(),
        "receive directories must be absolute paths"
    );
    ensure!(
        !root
            .components()
            .any(|component| matches!(component, Component::ParentDir)),
        "invalid selected receive directory"
    );
    let relative = target
        .strip_prefix(root)
        .context("receive path escapes selected directory")?;
    let mut current = root.to_path_buf();
    for component in relative.components() {
        let Component::Normal(component) = component else {
            bail!("receive path escapes selected directory");
        };
        current.push(component);
        match fs::symlink_metadata(&current) {
            Ok(metadata) => ensure!(
                !linked(&metadata),
                "linked receive content is not supported"
            ),
            Err(error) if error.kind() == io::ErrorKind::NotFound => {}
            Err(error) => return Err(error).context("inspect receive destination"),
        }
    }
    Ok(())
}

pub fn replace_file(source: &Path, target: &Path) -> Result<()> {
    #[cfg(windows)]
    {
        use windows_sys::Win32::Storage::FileSystem::{
            MOVEFILE_REPLACE_EXISTING, MOVEFILE_WRITE_THROUGH, MoveFileExW,
        };
        let source = wide_path(source)?;
        let target = wide_path(target)?;
        if unsafe {
            MoveFileExW(
                source.as_ptr(),
                target.as_ptr(),
                MOVEFILE_REPLACE_EXISTING | MOVEFILE_WRITE_THROUGH,
            )
        } == 0
        {
            return Err(io::Error::last_os_error()).context("replace received file");
        }
        Ok(())
    }
    #[cfg(not(windows))]
    {
        fs::rename(source, target).context("replace received file")
    }
}

fn write_metadata(root: &Path, target: &Path, bytes: &[u8], session: &str) -> Result<()> {
    use std::io::Write;
    check_target(root, target)?;
    fs::create_dir_all(target.parent().unwrap())?;
    let mut name = target.file_name().unwrap().to_os_string();
    name.push(format!(".{session}.tmp"));
    let temporary = target.with_file_name(name);
    check_target(root, &temporary)?;
    let mut handle = open_file(&temporary, true, Some(0))?;
    handle.write_all(bytes)?;
    handle.sync_all()?;
    drop(handle);
    check_target(root, target)?;
    replace_file(&temporary, target)
}

fn sanitized_manifest(plan: &Plan) -> Result<String> {
    let mut state = if plan.source_app_manifest.is_empty() {
        Vdf::new()
    } else {
        let root = plan::parse_vdf(&plan.source_app_manifest)?;
        plan::object(&root, "appstate").unwrap_or(&root).clone()
    };
    for key in [
        "lastowner",
        "lastplayed",
        "lastupdated",
        "sharedconfig",
        "bytestodownload",
        "bytesdownloaded",
        "bytestostage",
        "bytesstaged",
        "stagingsize",
        "updateresult",
        "updateerror",
        "scheduledautoupdate",
        "autoupdatebehavior",
        "allowotherdownloadswhilerunning",
    ] {
        state.remove(key);
    }
    for (key, value) in [
        ("appid", plan.app_id.to_string()),
        ("name", plan.game_name.clone()),
        ("installdir", plan.install_dir.clone()),
        ("stateflags", "4".to_owned()),
        (
            "sizeondisk",
            plan.files
                .iter()
                .map(|file| file.size)
                .sum::<u64>()
                .to_string(),
        ),
        ("stagingsize", "0".to_owned()),
        ("bytestodownload", "0".to_owned()),
        ("bytesdownloaded", "0".to_owned()),
        ("updateresult", "0".to_owned()),
    ] {
        state.insert(key.to_owned(), VdfValue::Text(value));
    }
    state
        .entry("installeddepots".to_owned())
        .or_insert_with(|| VdfValue::Object(Vdf::new()));
    let mut root = Vdf::new();
    root.insert("appstate".to_owned(), VdfValue::Object(state));
    Ok(plan::stringify_vdf(&root))
}

fn read_at_exact(
    handle: &File,
    mut bytes: &mut [u8],
    mut offset: u64,
    span: &mut MetricSpan,
) -> io::Result<()> {
    let mut completed = 0;
    while !bytes.is_empty() {
        #[cfg(windows)]
        let result = {
            use std::os::windows::fs::FileExt;
            handle.seek_read(bytes, offset)
        };
        #[cfg(unix)]
        let result = {
            use std::os::unix::fs::FileExt;
            handle.read_at(bytes, offset)
        };
        match result {
            Ok(0) => return Err(io::ErrorKind::UnexpectedEof.into()),
            Ok(length) => {
                completed += length as u64;
                span.set_bytes(completed);
                offset += length as u64;
                bytes = &mut bytes[length..];
            }
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            Err(error) => return Err(error),
        }
    }
    Ok(())
}

fn write_at_all(
    handle: &File,
    mut bytes: &[u8],
    mut offset: u64,
    span: &mut MetricSpan,
) -> io::Result<()> {
    let mut completed = 0;
    while !bytes.is_empty() {
        #[cfg(windows)]
        let result = {
            use std::os::windows::fs::FileExt;
            handle.seek_write(bytes, offset)
        };
        #[cfg(unix)]
        let result = {
            use std::os::unix::fs::FileExt;
            handle.write_at(bytes, offset)
        };
        match result {
            Ok(0) => return Err(io::ErrorKind::WriteZero.into()),
            Ok(length) => {
                completed += length as u64;
                span.set_bytes(completed);
                offset += length as u64;
                bytes = &bytes[length..];
            }
            Err(error) if error.kind() == io::ErrorKind::Interrupted => {}
            Err(error) => return Err(error),
        }
    }
    Ok(())
}

#[cfg(windows)]
fn wide_path(path: &Path) -> Result<Vec<u16>> {
    use std::os::windows::ffi::OsStrExt;
    ensure!(path.is_absolute(), "native receive path must be absolute");
    let path = path
        .as_os_str()
        .encode_wide()
        .map(|unit| {
            if unit == b'/' as u16 {
                b'\\' as u16
            } else {
                unit
            }
        })
        .collect::<Vec<_>>();
    ensure!(
        !path.contains(&0),
        "native receive path contains a null character"
    );
    let mut result = if path.starts_with(&[92, 92, 63, 92]) {
        path
    } else if path.starts_with(&[92, 92]) {
        "\\\\?\\UNC\\"
            .encode_utf16()
            .chain(path[2..].iter().copied())
            .collect()
    } else {
        "\\\\?\\".encode_utf16().chain(path).collect()
    };
    result.push(0);
    Ok(result)
}

#[cfg(windows)]
fn check_free_space(root: &Path, required: u64) -> Result<()> {
    use windows_sys::Win32::Storage::FileSystem::GetDiskFreeSpaceExW;
    if required == 0 {
        return Ok(());
    }
    let path = wide_path(root)?;
    let mut available = 0;
    if unsafe {
        GetDiskFreeSpaceExW(
            path.as_ptr(),
            &mut available,
            std::ptr::null_mut(),
            std::ptr::null_mut(),
        )
    } == 0
    {
        return Err(io::Error::last_os_error()).context("query selected Steam library free space");
    }
    ensure!(
        available >= required.saturating_add(128 * 1024 * 1024),
        "not enough free space in selected Steam library"
    );
    Ok(())
}

#[cfg(not(windows))]
fn check_free_space(_root: &Path, _required: u64) -> Result<()> {
    Ok(())
}

#[cfg(windows)]
fn steam_running() -> Result<bool> {
    use windows_sys::Win32::Foundation::{
        CloseHandle, ERROR_NO_MORE_FILES, GetLastError, HANDLE, INVALID_HANDLE_VALUE,
    };
    use windows_sys::Win32::System::Diagnostics::ToolHelp::{
        CreateToolhelp32Snapshot, PROCESSENTRY32W, Process32FirstW, Process32NextW,
        TH32CS_SNAPPROCESS,
    };
    struct Snapshot(HANDLE);
    impl Drop for Snapshot {
        fn drop(&mut self) {
            unsafe {
                CloseHandle(self.0);
            }
        }
    }
    let snapshot = unsafe { CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0) };
    if snapshot == INVALID_HANDLE_VALUE {
        return Err(io::Error::last_os_error()).context("inspect Steam process");
    }
    let snapshot = Snapshot(snapshot);
    let mut entry: PROCESSENTRY32W = unsafe { std::mem::zeroed() };
    entry.dwSize = std::mem::size_of::<PROCESSENTRY32W>() as u32;
    let mut found = unsafe { Process32FirstW(snapshot.0, &mut entry) };
    while found != 0 {
        let end = entry
            .szExeFile
            .iter()
            .position(|unit| *unit == 0)
            .unwrap_or(entry.szExeFile.len());
        if String::from_utf16_lossy(&entry.szExeFile[..end]).eq_ignore_ascii_case("steam.exe") {
            return Ok(true);
        }
        found = unsafe { Process32NextW(snapshot.0, &mut entry) };
    }
    if unsafe { GetLastError() } != ERROR_NO_MORE_FILES {
        return Err(io::Error::last_os_error()).context("enumerate Steam processes");
    }
    Ok(false)
}

#[cfg(not(windows))]
fn steam_running() -> Result<bool> {
    Ok(false)
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::model::{Chunk, FileChunkRef, PlanFile};

    struct Fixture {
        root: PathBuf,
        library: PathBuf,
        lua: PathBuf,
    }

    impl Fixture {
        fn new() -> Self {
            let root = Path::new(env!("CARGO_MANIFEST_DIR"))
                .parent()
                .unwrap()
                .parent()
                .unwrap()
                .join(".temp/lan-rust/receive")
                .join(uuid::Uuid::new_v4().to_string());
            let library = root.join("library");
            let lua = root.join("lua");
            fs::create_dir_all(library.join("steamapps/common")).unwrap();
            fs::create_dir_all(&lua).unwrap();
            Self { root, library, lua }
        }

        fn payload_plan(&self) -> Arc<Plan> {
            let mut plan = Plan {
                app_id: 5,
                game_name: "Fixture".to_owned(),
                install_dir: "Fixture".to_owned(),
                files: vec![file(
                    "payload",
                    "payload.bin",
                    "official",
                    b"aaaabbbb",
                    &[(0, 0, 4), (1, 4, 4)],
                )],
                chunks: vec![chunk(b"aaaa"), chunk(b"bbbb")],
                ..Plan::default()
            };
            plan.id = plan::plan_id(&plan).unwrap();
            plan::validate_wire(&plan).unwrap();
            Arc::new(plan)
        }

        fn stage(&self, session: &str) -> PathBuf {
            self.library
                .join("steamapps/.flsteamlua-staging")
                .join(session)
        }
    }

    impl Drop for Fixture {
        fn drop(&mut self) {
            fs::remove_dir_all(&self.root).unwrap();
        }
    }

    fn chunk(body: &[u8]) -> Chunk {
        let sha1 = hex::encode(Sha1::digest(body));
        Chunk {
            id: format!("f-{sha1}"),
            size: body.len() as u64,
            sha1,
            ..Chunk::default()
        }
    }

    fn file(
        id: &str,
        relative: &str,
        category: &str,
        body: &[u8],
        references: &[(u32, u64, u64)],
    ) -> PlanFile {
        PlanFile {
            id: id.to_owned(),
            relative_path: relative.to_owned(),
            category: category.to_owned(),
            selected: true,
            size: body.len() as u64,
            sha1: hex::encode(Sha1::digest(body)),
            sha256: hex::encode(Sha256::digest(body)),
            chunks: references
                .iter()
                .map(|(chunk_index, offset, size)| FileChunkRef {
                    chunk_index: *chunk_index,
                    offset: *offset,
                    size: *size,
                })
                .collect(),
            ..PlanFile::default()
        }
    }

    fn quiet_progress() -> Progress {
        Arc::new(|_| {})
    }

    #[tokio::test]
    async fn delta_and_shared_chunks_install_all_references_without_losing_other_content() {
        let fixture = Fixture::new();
        let game = fixture.library.join("steamapps/common/Fixture");
        fs::create_dir_all(&game).unwrap();
        fs::write(game.join("first.bin"), b"abcdxxxx").unwrap();
        fs::write(game.join("empty.bin"), b"old").unwrap();
        fs::write(game.join("local-mod.bin"), b"keep").unwrap();
        fs::write(fixture.lua.join("5.lua"), b"old active").unwrap();
        let mut plan = Plan {
            app_id: 5, game_name: "Fixture".to_owned(), install_dir: "Fixture".to_owned(),
            source_app_manifest: "\"AppState\" { \"appid\" \"5\" \"lastowner\" \"private owner\" \"sharedconfig\" { \"user\" \"private\" } \"InstalledDepots\" { \"9\" { \"manifest\" \"10\" } } }".to_owned(),
            lua_content: "addappid(5)".to_owned(), lua_enabled: false,
            chunks: vec![chunk(b"abcd"), chunk(b"EFGH"), chunk(b"manifest")],
            files: vec![
                file("first", "first.bin", "official", b"abcdEFGH", &[(0, 0, 4), (1, 4, 4)]),
                file("second", "sub/second.bin", "patched", b"abcdEFGH", &[(0, 0, 4), (1, 4, 4)]),
                file("empty", "empty.bin", "extra", b"", &[]),
                file("manifest", "depotcache/9_10.manifest", "depotManifest", b"manifest", &[(2, 0, 8)]),
            ], ..Plan::default()
        };
        plan.id = plan::plan_id(&plan).unwrap();
        plan::validate_wire(&plan).unwrap();
        let reports = Arc::new(Mutex::new(Vec::new()));
        let sink = reports.clone();
        let progress: Progress = Arc::new(move |report| sink.lock().unwrap().push(report));
        let incoming = Incoming::prepare(
            Arc::new(plan),
            fixture.library.clone(),
            fixture.lua.clone(),
            uuid::Uuid::new_v4().to_string(),
            false,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress,
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        assert_eq!(incoming.missing(), vec![1, 2]);
        assert!(
            incoming
                .write_chunk(1, Bytes::from_static(b"WRONG"))
                .await
                .is_err()
        );
        incoming
            .write_chunk(1, Bytes::from_static(b"EFGH"))
            .await
            .unwrap();
        incoming
            .write_chunk(2, Bytes::from_static(b"manifest"))
            .await
            .unwrap();
        incoming.finish(true).await.unwrap();
        assert_eq!(fs::read(game.join("first.bin")).unwrap(), b"abcdEFGH");
        assert_eq!(fs::read(game.join("sub/second.bin")).unwrap(), b"abcdEFGH");
        assert_eq!(fs::metadata(game.join("empty.bin")).unwrap().len(), 0);
        assert_eq!(fs::read(game.join("local-mod.bin")).unwrap(), b"keep");
        assert_eq!(
            fs::read(fixture.library.join("steamapps/depotcache/9_10.manifest")).unwrap(),
            b"manifest"
        );
        assert_eq!(
            fs::read_to_string(fixture.lua.join("Disable/5.lua")).unwrap(),
            "addappid(5)"
        );
        assert!(!fixture.lua.join("5.lua").exists());
        let manifest = plan::parse_vdf(
            &fs::read_to_string(fixture.library.join("steamapps/appmanifest_5.acf")).unwrap(),
        )
        .unwrap();
        let state = plan::object(&manifest, "appstate").unwrap();
        assert_eq!(plan::text(state, "lastowner"), "");
        assert!(!state.contains_key("sharedconfig"));
        assert!(
            plan::object(state, "installeddepots")
                .unwrap()
                .contains_key("9")
        );
        let reports = reports.lock().unwrap();
        let final_progress = reports.last().unwrap();
        assert_eq!(final_progress.status, "completed");
        assert_eq!(final_progress.cached_chunks, 1);
        assert_eq!(final_progress.completed_chunks, 3);
        assert_eq!(final_progress.transferred_bytes, 24);
        assert_eq!(final_progress.disk_bytes, 24);
        assert_eq!(final_progress.installed_bytes, 24);
        assert_eq!(final_progress.installed_files, 4);
    }

    #[tokio::test]
    async fn owner_commit_guard_rejects_installation_before_any_metadata_is_published() {
        let fixture = Fixture::new();
        let incoming = Incoming::prepare(
            fixture.payload_plan(),
            fixture.library.clone(),
            fixture.lua.clone(),
            uuid::Uuid::new_v4().to_string(),
            false,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        incoming
            .write_chunk(0, Bytes::from_static(b"aaaa"))
            .await
            .unwrap();
        incoming
            .write_chunk(1, Bytes::from_static(b"bbbb"))
            .await
            .unwrap();
        let permission = Arc::new(AtomicBool::new(false));
        let owner = permission.clone();
        incoming.set_commit_guard(Arc::new(move || owner.load(Ordering::Acquire)));
        assert!(
            incoming
                .finish(true)
                .await
                .unwrap_err()
                .to_string()
                .contains("cancelled before installation")
        );
        assert!(!fixture.library.join("steamapps/appmanifest_5.acf").exists());
        assert!(
            !fixture
                .library
                .join("steamapps/common/Fixture/payload.bin")
                .exists()
        );
        permission.store(true, Ordering::Release);
        incoming.finish(true).await.unwrap();
        assert_eq!(
            fs::read(fixture.library.join("steamapps/common/Fixture/payload.bin")).unwrap(),
            b"aaaabbbb"
        );
    }

    #[tokio::test]
    async fn resuming_before_receive_preparation_creates_zero_progress_staging() {
        let fixture = Fixture::new();
        let plan = fixture.payload_plan();
        let session = uuid::Uuid::new_v4().to_string();
        assert!(!fixture.stage(&session).exists());
        let resumed = Incoming::prepare(
            plan.clone(),
            fixture.library.clone(),
            fixture.lua.clone(),
            session.clone(),
            true,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        assert_eq!(resumed.missing(), vec![0, 1]);
        assert_eq!(
            fs::read_to_string(fixture.stage(&session).join("plan-id")).unwrap(),
            plan.id
        );
        resumed
            .write_chunk(0, Bytes::from_static(b"aaaa"))
            .await
            .unwrap();
        resumed
            .write_chunk(1, Bytes::from_static(b"bbbb"))
            .await
            .unwrap();
        resumed.finish(true).await.unwrap();
        assert_eq!(
            fs::read(fixture.library.join("steamapps/common/Fixture/payload.bin")).unwrap(),
            b"aaaabbbb"
        );
    }

    #[tokio::test]
    async fn cancelled_session_resumes_only_explicitly_and_fresh_sessions_have_independent_staging()
    {
        let fixture = Fixture::new();
        let plan = fixture.payload_plan();
        let session = uuid::Uuid::new_v4().to_string();
        let cancel = CancellationToken::new();
        let incoming = Incoming::prepare(
            plan.clone(),
            fixture.library.clone(),
            fixture.lua.clone(),
            session.clone(),
            false,
            ReceiveContext {
                cancel: cancel.clone(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        incoming
            .write_chunk(0, Bytes::from_static(b"aaaa"))
            .await
            .unwrap();
        cancel.cancel();
        assert!(
            incoming
                .write_chunk(1, Bytes::from_static(b"bbbb"))
                .await
                .is_err()
        );
        incoming.close(false).await.unwrap();
        let marker = fixture.stage(&session).join("plan-id");
        assert!(
            Incoming::prepare(
                plan.clone(),
                fixture.library.clone(),
                fixture.lua.clone(),
                session.clone(),
                false,
                ReceiveContext {
                    cancel: CancellationToken::new(),
                    progress: quiet_progress(),
                    metrics: MetricRecorder::new(true)
                },
            )
            .await
            .is_err()
        );
        assert_eq!(fs::read_to_string(&marker).unwrap(), plan.id);
        let fresh_id = uuid::Uuid::new_v4().to_string();
        let fresh = Incoming::prepare(
            plan.clone(),
            fixture.library.clone(),
            fixture.lua.clone(),
            fresh_id.clone(),
            false,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        assert_eq!(fresh.missing(), vec![0, 1]);
        fresh.close(true).await.unwrap();
        assert!(!fixture.stage(&fresh_id).exists());
        assert!(marker.exists());
        let resumed = Incoming::prepare(
            plan,
            fixture.library.clone(),
            fixture.lua.clone(),
            session.clone(),
            true,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        assert_eq!(resumed.missing(), vec![1]);
        resumed
            .write_chunk(1, Bytes::from_static(b"bbbb"))
            .await
            .unwrap();
        resumed.finish(true).await.unwrap();
        assert_eq!(
            fs::read(fixture.library.join("steamapps/common/Fixture/payload.bin")).unwrap(),
            b"aaaabbbb"
        );
        assert!(!fixture.stage(&session).exists());
    }

    #[tokio::test]
    async fn final_verification_prevents_publishing_corrupted_files_and_resume_rechecks_staged_bytes()
     {
        let fixture = Fixture::new();
        let plan = fixture.payload_plan();
        let session = uuid::Uuid::new_v4().to_string();
        let incoming = Incoming::prepare(
            plan.clone(),
            fixture.library.clone(),
            fixture.lua.clone(),
            session.clone(),
            false,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        incoming
            .write_chunk(0, Bytes::from_static(b"aaaa"))
            .await
            .unwrap();
        incoming
            .write_chunk(1, Bytes::from_static(b"bbbb"))
            .await
            .unwrap();
        fs::write(
            fixture.stage(&session).join("game/payload.bin"),
            b"XXXXbbbb",
        )
        .unwrap();
        assert!(
            incoming
                .finish(true)
                .await
                .unwrap_err()
                .to_string()
                .contains("checksum mismatch")
        );
        assert!(!fixture.library.join("steamapps/appmanifest_5.acf").exists());
        assert!(
            !fixture
                .library
                .join("steamapps/common/Fixture/payload.bin")
                .exists()
        );
        incoming.close(false).await.unwrap();
        let resumed = Incoming::prepare(
            plan,
            fixture.library.clone(),
            fixture.lua.clone(),
            session,
            true,
            ReceiveContext {
                cancel: CancellationToken::new(),
                progress: quiet_progress(),
                metrics: MetricRecorder::new(true),
            },
        )
        .await
        .unwrap();
        assert_eq!(resumed.missing(), vec![0]);
        resumed
            .write_chunk(0, Bytes::from_static(b"aaaa"))
            .await
            .unwrap();
        resumed.finish(true).await.unwrap();
        assert_eq!(
            fs::read(fixture.library.join("steamapps/common/Fixture/payload.bin")).unwrap(),
            b"aaaabbbb"
        );
    }
}
