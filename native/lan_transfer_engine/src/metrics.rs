use serde::{Deserialize, Serialize};
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use std::sync::{Arc, Mutex, MutexGuard, OnceLock};
use std::time::{Duration, Instant};

#[derive(Default, Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(default, rename_all = "camelCase")]
pub struct TransferMetrics {
    pub enabled: bool,
    pub phase: String,
    pub queued_ms: f64,
    pub preparation_ms: f64,
    pub approval_wait_ms: f64,
    pub receiving_preparation_ms: f64,
    pub transfer_ms: f64,
    pub verification_ms: f64,
    pub steam_wait_ms: f64,
    pub commit_ms: f64,
    pub total_elapsed_ms: f64,
    pub work_time_semantics: String,
    pub source_read_ms: f64,
    pub source_read_bytes: u64,
    pub source_hash_ms: f64,
    pub source_hash_bytes: u64,
    pub receiver_read_ms: f64,
    pub receiver_read_bytes: u64,
    pub receiver_hash_ms: f64,
    pub receiver_hash_bytes: u64,
    pub disk_write_ms: f64,
    pub disk_write_bytes: u64,
    pub disk_flush_ms: f64,
    pub disk_flush_bytes: u64,
    pub network_request_ms: f64,
    pub network_request_bytes: u64,
    pub network_requests: u64,
    pub compression_ms: f64,
    pub compression_bytes: u64,
    pub decompression_ms: f64,
    pub decompression_bytes: u64,
    pub queue_wait_ms: f64,
    pub cache_hit_bytes: u64,
    pub cache_hits: u64,
    pub stream_concurrency: u32,
    pub active_streams: u32,
    pub max_active_streams: u32,
    pub in_flight_raw_bytes: u64,
    pub max_in_flight_raw_bytes: u64,
    pub max_chunk_ack_ms: f64,
    pub mean_chunk_ack_ms: f64,
    pub ack_samples: u64,
    pub ack_total_ms: f64,
    pub network_stall_ms: f64,
    pub timeouts: u64,
    pub worker_threads: u32,
    pub logical_processors: u32,
    pub protocol: String,
    pub tls_version: String,
    pub tls_cipher: String,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
pub enum WorkMetric {
    SourceRead,
    SourceHash,
    ReceiverRead,
    ReceiverHash,
    DiskWrite,
    DiskFlush,
    NetworkRequest,
    Compression,
    Decompression,
    QueueWait,
}

#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum Phase {
    Queued,
    Preparation,
    ApprovalWait,
    ReceivingPreparation,
    Transfer,
    Verification,
    SteamWait,
    Commit,
}

impl Phase {
    fn from_name(name: &str) -> Option<Self> {
        match name {
            "queued" => Some(Self::Queued),
            "preparation" => Some(Self::Preparation),
            "approvalWait" => Some(Self::ApprovalWait),
            "receivingPreparation" => Some(Self::ReceivingPreparation),
            "transfer" => Some(Self::Transfer),
            "verification" => Some(Self::Verification),
            "steamWait" => Some(Self::SteamWait),
            "commit" => Some(Self::Commit),
            _ => None,
        }
    }

    fn accumulate(self, metrics: &mut TransferMetrics, elapsed: Duration) {
        let milliseconds = elapsed.as_secs_f64() * 1000.0;
        match self {
            Self::Queued => metrics.queued_ms += milliseconds,
            Self::Preparation => metrics.preparation_ms += milliseconds,
            Self::ApprovalWait => metrics.approval_wait_ms += milliseconds,
            Self::ReceivingPreparation => metrics.receiving_preparation_ms += milliseconds,
            Self::Transfer => metrics.transfer_ms += milliseconds,
            Self::Verification => metrics.verification_ms += milliseconds,
            Self::SteamWait => metrics.steam_wait_ms += milliseconds,
            Self::Commit => metrics.commit_ms += milliseconds,
        }
    }
}

struct State {
    epoch: u64,
    started: Instant,
    metrics: TransferMetrics,
    active_phase: Option<(Phase, Instant)>,
    finished: Option<Instant>,
}

pub struct MetricRecorder {
    enabled: AtomicBool,
    // The low bit publishes a ready window; other bits invalidate old guards.
    epoch: AtomicU64,
    state: OnceLock<Mutex<State>>,
}

impl MetricRecorder {
    pub fn new(enabled: bool) -> Arc<Self> {
        let recorder = Arc::new(Self {
            enabled: AtomicBool::new(false),
            epoch: AtomicU64::new(0),
            state: OnceLock::new(),
        });
        if enabled {
            recorder.set_enabled(true);
        }
        recorder
    }

    pub fn set_enabled(self: &Arc<Self>, enabled: bool) {
        self.enabled.store(false, Ordering::Release);
        let previous = self
            .epoch
            .try_update(Ordering::AcqRel, Ordering::Acquire, |epoch| {
                Some((epoch & !1).wrapping_add(2))
            })
            .unwrap();
        let epoch = (previous & !1).wrapping_add(2);
        if !enabled {
            return;
        }
        if self.epoch.load(Ordering::Acquire) != epoch {
            return;
        }
        let metrics = TransferMetrics {
            enabled: true,
            work_time_semantics: "sumAcrossConcurrentOperations".to_owned(),
            worker_threads: tokio::runtime::Handle::try_current()
                .map(|runtime| runtime.metrics().num_workers() as u32)
                .unwrap_or(0),
            logical_processors: std::thread::available_parallelism()
                .map(|count| count.get() as u32)
                .unwrap_or(0),
            ..TransferMetrics::default()
        };
        let mut next = Some(State {
            epoch: epoch | 1,
            started: Instant::now(),
            metrics,
            active_phase: None,
            finished: None,
        });
        let store = self.state.get_or_init(|| Mutex::new(next.take().unwrap()));
        let mut state = store.lock().unwrap();
        if self.epoch.load(Ordering::Acquire) != epoch {
            return;
        }
        if let Some(next) = next {
            *state = next;
        }
        if self
            .epoch
            .compare_exchange(epoch, epoch | 1, Ordering::AcqRel, Ordering::Acquire)
            .is_ok()
        {
            self.enabled.store(true, Ordering::Release);
        }
    }

    pub fn enabled(&self) -> bool {
        self.current_epoch().is_some()
    }

    fn current_epoch(&self) -> Option<u64> {
        if !self.enabled.load(Ordering::Acquire) {
            return None;
        }
        let epoch = self.epoch.load(Ordering::Acquire);
        (epoch & 1 == 1).then_some(epoch)
    }

    fn matches(&self, epoch: u64) -> bool {
        self.current_epoch() == Some(epoch)
    }

    fn lock_epoch(&self, epoch: u64) -> Option<MutexGuard<'_, State>> {
        if !self.matches(epoch) {
            return None;
        }
        let state = self.state.get().unwrap().lock().unwrap();
        if state.epoch != epoch || !self.matches(epoch) {
            return None;
        }
        Some(state)
    }

    /// Phase names describe operation ownership rather than UI status. A paused
    /// or terminal attempt freezes elapsed time; enabling starts a fresh window.
    pub fn phase(&self, name: &str) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        let next = Phase::from_name(name);
        let terminal = matches!(
            name,
            "completed" | "failed" | "cancelled" | "rejected" | "paused"
        );
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        if state.finished.is_some() || state.metrics.phase == name {
            return;
        }
        let now = Instant::now();
        if let Some((phase, started)) = state.active_phase.take() {
            phase.accumulate(&mut state.metrics, now.duration_since(started));
        }
        state.metrics.phase = name.to_owned();
        if terminal {
            state.finished = Some(now);
        } else {
            state.active_phase = next.map(|phase| (phase, now));
        }
    }

    /// Work durations sum across concurrent operations and may exceed elapsed
    /// time. Their byte counts describe processed work, not unique file or wire bytes.
    pub fn observe(&self, work: WorkMetric, elapsed: Duration, bytes: u64) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        self.observe_epoch(epoch, work, elapsed, bytes);
    }

    fn observe_epoch(&self, epoch: u64, work: WorkMetric, elapsed: Duration, bytes: u64) {
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        let metrics = &mut state.metrics;
        let milliseconds = elapsed.as_secs_f64() * 1000.0;
        match work {
            WorkMetric::SourceRead => {
                metrics.source_read_ms += milliseconds;
                metrics.source_read_bytes += bytes;
            }
            WorkMetric::SourceHash => {
                metrics.source_hash_ms += milliseconds;
                metrics.source_hash_bytes += bytes;
            }
            WorkMetric::ReceiverRead => {
                metrics.receiver_read_ms += milliseconds;
                metrics.receiver_read_bytes += bytes;
            }
            WorkMetric::ReceiverHash => {
                metrics.receiver_hash_ms += milliseconds;
                metrics.receiver_hash_bytes += bytes;
            }
            WorkMetric::DiskWrite => {
                metrics.disk_write_ms += milliseconds;
                metrics.disk_write_bytes += bytes;
            }
            WorkMetric::DiskFlush => {
                metrics.disk_flush_ms += milliseconds;
                metrics.disk_flush_bytes += bytes;
            }
            WorkMetric::NetworkRequest => {
                metrics.network_request_ms += milliseconds;
                metrics.network_request_bytes += bytes;
                metrics.network_requests += 1;
            }
            WorkMetric::Compression => {
                metrics.compression_ms += milliseconds;
                metrics.compression_bytes += bytes;
            }
            WorkMetric::Decompression => {
                metrics.decompression_ms += milliseconds;
                metrics.decompression_bytes += bytes;
            }
            WorkMetric::QueueWait => metrics.queue_wait_ms += milliseconds,
        }
    }

    pub fn span(self: &Arc<Self>, work: WorkMetric, bytes: u64) -> MetricSpan {
        let Some(epoch) = self.current_epoch() else {
            return MetricSpan {
                active: None,
                work,
                bytes: 0,
            };
        };
        MetricSpan {
            active: Some(ActiveSpan {
                recorder: self.clone(),
                epoch,
                started: Instant::now(),
            }),
            work,
            bytes,
        }
    }

    pub fn ack_span(self: &Arc<Self>) -> AckSpan {
        let Some(epoch) = self.current_epoch() else {
            return AckSpan {
                active: None,
                confirmed: false,
            };
        };
        AckSpan {
            active: Some(ActiveSpan {
                recorder: self.clone(),
                epoch,
                started: Instant::now(),
            }),
            confirmed: false,
        }
    }

    pub fn ack(&self, elapsed: Duration) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        self.ack_epoch(epoch, elapsed);
    }

    fn ack_epoch(&self, epoch: u64, elapsed: Duration) {
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        let milliseconds = elapsed.as_secs_f64() * 1000.0;
        state.metrics.ack_samples += 1;
        state.metrics.ack_total_ms += milliseconds;
        state.metrics.max_chunk_ack_ms = state.metrics.max_chunk_ack_ms.max(milliseconds);
    }

    pub fn timeout(&self) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        state.metrics.timeouts += 1;
    }

    pub fn stall(&self, elapsed: Duration) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        state.metrics.network_stall_ms += elapsed.as_secs_f64() * 1000.0;
    }

    pub fn cache_hit(&self, bytes: u64) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        state.metrics.cache_hits += 1;
        state.metrics.cache_hit_bytes += bytes;
    }

    pub fn in_flight(self: &Arc<Self>, raw_bytes: u64) -> InFlightGuard {
        let Some(epoch) = self.current_epoch() else {
            return InFlightGuard { active: None };
        };
        let Some(mut state) = self.lock_epoch(epoch) else {
            return InFlightGuard { active: None };
        };
        state.metrics.in_flight_raw_bytes += raw_bytes;
        state.metrics.max_in_flight_raw_bytes = state
            .metrics
            .max_in_flight_raw_bytes
            .max(state.metrics.in_flight_raw_bytes);
        state.metrics.active_streams += 1;
        state.metrics.max_active_streams = state
            .metrics
            .max_active_streams
            .max(state.metrics.active_streams);
        InFlightGuard {
            active: Some((self.clone(), epoch, raw_bytes)),
        }
    }

    pub fn set_stream_concurrency(&self, streams: usize) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        state.metrics.stream_concurrency = streams as u32;
    }

    pub fn set_transport(&self, protocol: &str, tls_version: &str, cipher: &str) {
        let Some(epoch) = self.current_epoch() else {
            return;
        };
        let Some(mut state) = self.lock_epoch(epoch) else {
            return;
        };
        state.metrics.protocol = protocol.to_owned();
        state.metrics.tls_version = tls_version.to_owned();
        state.metrics.tls_cipher = cipher.to_owned();
    }

    pub fn snapshot(&self) -> TransferMetrics {
        let Some(epoch) = self.current_epoch() else {
            return TransferMetrics::default();
        };
        let Some(state) = self.lock_epoch(epoch) else {
            return TransferMetrics::default();
        };
        let now = Instant::now();
        let mut metrics = state.metrics.clone();
        if let Some((phase, started)) = state.active_phase {
            phase.accumulate(&mut metrics, now.duration_since(started));
        }
        metrics.total_elapsed_ms = state
            .finished
            .unwrap_or(now)
            .duration_since(state.started)
            .as_secs_f64()
            * 1000.0;
        if metrics.ack_samples > 0 {
            metrics.mean_chunk_ack_ms = metrics.ack_total_ms / metrics.ack_samples as f64;
        }
        metrics
    }
}

struct ActiveSpan {
    recorder: Arc<MetricRecorder>,
    epoch: u64,
    started: Instant,
}

#[must_use]
pub struct MetricSpan {
    active: Option<ActiveSpan>,
    work: WorkMetric,
    bytes: u64,
}

impl MetricSpan {
    pub fn set_bytes(&mut self, bytes: u64) {
        if self
            .active
            .as_ref()
            .is_some_and(|active| active.recorder.matches(active.epoch))
        {
            self.bytes = bytes;
        }
    }

    pub fn elapsed(&self) -> Option<Duration> {
        self.active
            .as_ref()
            .filter(|active| active.recorder.matches(active.epoch))
            .map(|active| active.started.elapsed())
    }
}

impl Drop for MetricSpan {
    fn drop(&mut self) {
        if let Some(active) = &self.active
            && active.recorder.matches(active.epoch)
        {
            active.recorder.observe_epoch(
                active.epoch,
                self.work,
                active.started.elapsed(),
                self.bytes,
            );
        }
    }
}

#[must_use]
pub struct AckSpan {
    active: Option<ActiveSpan>,
    confirmed: bool,
}

impl AckSpan {
    pub fn confirm(&mut self) {
        if self
            .active
            .as_ref()
            .is_some_and(|active| active.recorder.matches(active.epoch))
        {
            self.confirmed = true;
        }
    }
}

impl Drop for AckSpan {
    fn drop(&mut self) {
        if !self.confirmed {
            return;
        }
        if let Some(active) = &self.active
            && active.recorder.matches(active.epoch)
        {
            active
                .recorder
                .ack_epoch(active.epoch, active.started.elapsed());
        }
    }
}

#[must_use]
pub struct InFlightGuard {
    active: Option<(Arc<MetricRecorder>, u64, u64)>,
}

impl Drop for InFlightGuard {
    fn drop(&mut self) {
        if let Some((recorder, epoch, raw_bytes)) = &self.active {
            let Some(mut state) = recorder.lock_epoch(*epoch) else {
                return;
            };
            state.metrics.in_flight_raw_bytes -= *raw_bytes;
            state.metrics.active_streams -= 1;
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reports_independent_work_costs_and_releases_owned_in_flight_bytes() {
        let recorder = MetricRecorder::new(true);
        recorder.phase("queued");
        recorder.phase("preparation");
        recorder.observe(WorkMetric::SourceRead, Duration::from_millis(12), 8192);
        recorder.observe(WorkMetric::SourceHash, Duration::from_millis(30), 8192);
        recorder.observe(WorkMetric::ReceiverRead, Duration::from_millis(21), 4096);
        recorder.observe(WorkMetric::ReceiverHash, Duration::from_millis(5), 4096);
        recorder.observe(WorkMetric::DiskWrite, Duration::from_millis(4), 4096);
        recorder.observe(WorkMetric::DiskFlush, Duration::from_millis(7), 4096);
        recorder.observe(WorkMetric::NetworkRequest, Duration::from_millis(8), 2048);
        recorder.observe(WorkMetric::Compression, Duration::from_millis(6), 4096);
        recorder.observe(WorkMetric::Decompression, Duration::from_millis(9), 2048);
        recorder.observe(WorkMetric::QueueWait, Duration::from_millis(3), 0);
        recorder.set_stream_concurrency(8);
        recorder.set_transport("http2", "TLSv1_3", "TLS_AES_128_GCM_SHA256");
        recorder.phase("transfer");
        let first = recorder.in_flight(4096);
        let second = recorder.in_flight(8192);
        assert_eq!(recorder.snapshot().in_flight_raw_bytes, 12288);
        drop(first);
        drop(second);
        recorder.ack(Duration::from_millis(5));
        recorder.ack(Duration::from_millis(15));
        recorder.cache_hit(4096);
        recorder.stall(Duration::from_millis(11));
        recorder.timeout();
        recorder.phase("verification");
        recorder.phase("steamWait");
        recorder.phase("completed");
        let metrics = recorder.snapshot();
        assert!(recorder.enabled() && metrics.enabled);
        assert_eq!(
            metrics.total_elapsed_ms,
            recorder.snapshot().total_elapsed_ms
        );
        assert_eq!(metrics.source_read_ms, 12.0);
        assert_eq!(metrics.source_hash_ms, 30.0);
        assert_eq!(metrics.receiver_read_ms, 21.0);
        assert_eq!(metrics.receiver_read_bytes, 4096);
        assert_eq!(metrics.compression_ms, 6.0);
        assert_eq!(metrics.compression_bytes, 4096);
        assert_eq!(metrics.decompression_ms, 9.0);
        assert_eq!(metrics.decompression_bytes, 2048);
        assert_eq!(metrics.receiver_hash_ms, 5.0);
        assert_eq!(metrics.disk_write_ms, 4.0);
        assert_eq!(metrics.disk_flush_ms, 7.0);
        assert_eq!(metrics.network_request_ms, 8.0);
        assert_eq!(metrics.queue_wait_ms, 3.0);
        assert_eq!(metrics.source_read_bytes, 8192);
        assert_eq!(metrics.receiver_hash_bytes, 4096);
        assert_eq!(metrics.disk_write_bytes, 4096);
        assert_eq!(metrics.network_request_bytes, 2048);
        assert_eq!(metrics.in_flight_raw_bytes, 0);
        assert_eq!(metrics.max_in_flight_raw_bytes, 12288);
        assert_eq!(metrics.active_streams, 0);
        assert_eq!(metrics.max_active_streams, 2);
        assert_eq!(metrics.max_chunk_ack_ms, 15.0);
        assert_eq!(metrics.mean_chunk_ack_ms, 10.0);
        assert_eq!(metrics.ack_samples, 2);
        assert_eq!(metrics.network_stall_ms, 11.0);
        assert_eq!(metrics.timeouts, 1);
        let json = serde_json::to_value(&metrics).unwrap();
        assert_eq!(json["workTimeSemantics"], "sumAcrossConcurrentOperations");
        assert_eq!(json["maxInFlightRawBytes"], 12288);
        assert_eq!(json["tlsCipher"], "TLS_AES_128_GCM_SHA256");

        let active_span = recorder.span(WorkMetric::QueueWait, 0);
        assert!(active_span.elapsed().is_some());
        drop(active_span);
        let mut ack = recorder.ack_span();
        ack.confirm();
        drop(ack);
        assert_eq!(recorder.snapshot().ack_samples, 3);

        let disabled = MetricRecorder::new(false);
        assert!(!disabled.enabled());
        for phase in [
            "queued",
            "preparation",
            "approvalWait",
            "receivingPreparation",
            "transfer",
            "verification",
            "steamWait",
            "commit",
            "completed",
        ] {
            disabled.phase(phase);
        }
        for work in [
            WorkMetric::SourceRead,
            WorkMetric::SourceHash,
            WorkMetric::ReceiverRead,
            WorkMetric::ReceiverHash,
            WorkMetric::DiskWrite,
            WorkMetric::DiskFlush,
            WorkMetric::NetworkRequest,
            WorkMetric::Compression,
            WorkMetric::Decompression,
            WorkMetric::QueueWait,
        ] {
            disabled.observe(work, Duration::from_millis(20), 8192);
            let mut span = disabled.span(work, 8192);
            span.set_bytes(16384);
            assert_eq!(span.elapsed(), None);
            drop(span);
        }
        disabled.ack(Duration::from_millis(9));
        disabled.cache_hit(4096);
        disabled.stall(Duration::from_millis(12));
        disabled.timeout();
        disabled.set_stream_concurrency(16);
        disabled.set_transport("http2", "TLSv1_3", "TLS_AES_128_GCM_SHA256");
        let raw = disabled.in_flight(u64::MAX);
        let mut ack = disabled.ack_span();
        ack.confirm();
        assert_eq!(Arc::strong_count(&disabled), 1);
        assert_eq!(disabled.snapshot(), TransferMetrics::default());
        drop(raw);
        drop(ack);
        assert_eq!(disabled.snapshot(), TransferMetrics::default());

        let empty_span = disabled.span(WorkMetric::ReceiverRead, 2048);
        let empty_raw = disabled.in_flight(2048);
        let empty_ack = disabled.ack_span();
        let same_recorder = disabled.clone();
        same_recorder.set_enabled(true);
        assert!(disabled.enabled());
        drop(empty_span);
        drop(empty_raw);
        drop(empty_ack);
        let old_span = disabled.span(WorkMetric::SourceRead, 1111);
        let mut old_ack = disabled.ack_span();
        old_ack.confirm();
        let old_raw = disabled.in_flight(4096);
        disabled.observe(WorkMetric::DiskWrite, Duration::from_millis(1), 99);
        same_recorder.set_enabled(false);
        assert!(!disabled.enabled());
        assert_eq!(old_span.elapsed(), None);
        assert_eq!(disabled.snapshot(), TransferMetrics::default());
        disabled.set_enabled(true);
        assert!(same_recorder.enabled());
        assert_eq!(old_span.elapsed(), None);
        let fresh_raw = disabled.in_flight(8192);
        drop(old_raw);
        drop(old_span);
        drop(old_ack);
        let fresh = disabled.snapshot();
        assert_eq!(fresh.source_read_ms, 0.0);
        assert_eq!(fresh.source_read_bytes, 0);
        assert_eq!(fresh.receiver_read_bytes, 0);
        assert_eq!(fresh.disk_write_bytes, 0);
        assert_eq!(fresh.ack_samples, 0);
        assert_eq!(fresh.in_flight_raw_bytes, 8192);
        assert_eq!(fresh.max_in_flight_raw_bytes, 8192);
        assert_eq!(fresh.active_streams, 1);
        drop(fresh_raw);
        assert_eq!(disabled.snapshot().in_flight_raw_bytes, 0);
        same_recorder.set_enabled(false);
        assert_eq!(disabled.snapshot(), TransferMetrics::default());

        let acknowledgements = MetricRecorder::new(true);
        let failed = acknowledgements.ack_span();
        drop(failed);
        assert_eq!(acknowledgements.snapshot().ack_samples, 0);
        let mut successful = acknowledgements.ack_span();
        successful.confirm();
        drop(successful);
        assert_eq!(acknowledgements.snapshot().ack_samples, 1);
    }
}
