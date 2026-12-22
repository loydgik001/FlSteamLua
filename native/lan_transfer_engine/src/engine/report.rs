use super::*;

impl Engine {
    pub(super) fn start_report_monitor(self: &Arc<Self>, runtime: Arc<Runtime>, generation: u64) {
        let (cancel, mut previous_bytes) = {
            let mut state = runtime.state.lock().unwrap();
            if !state.report_enabled {
                return;
            }
            if let Some(cancel) = state.report_cancel.take() {
                cancel.cancel();
            }
            let cancel = state.cancel.child_token();
            state.report_cancel = Some(cancel.clone());
            (cancel, state.session.network_bytes)
        };
        let engine = self.clone();
        self.workers.spawn(async move {
            let mut interval = tokio::time::interval(Duration::from_secs(5));
            interval.set_missed_tick_behavior(tokio::time::MissedTickBehavior::Skip);
            interval.tick().await;
            loop {
                tokio::select! {_=cancel.cancelled()=>break,_=interval.tick()=>{}}
                let active = {
                    let state = runtime.state.lock().unwrap();
                    if !state.report_enabled
                        || state.generation != generation
                        || !state.running
                        || terminal(&state.session.status)
                        || state.stop_status.is_some()
                    {
                        false
                    } else {
                        if state.session.status == "transferring"
                            && state.session.network_bytes == previous_bytes
                        {
                            state.metrics.stall(Duration::from_secs(5));
                        }
                        previous_bytes = state.session.network_bytes;
                        true
                    }
                };
                if !active {
                    break;
                }
                engine.emit_report(&runtime, generation).await;
            }
        });
    }

    pub(super) async fn emit_report(&self, runtime: &Runtime, generation: u64) {
        let (session, peer, base_bytes) = {
            let state = runtime.state.lock().unwrap();
            if !state.report_enabled || state.generation != generation || state.history_removed {
                return;
            }
            let mut session = state.session.clone();
            session.metrics = state.metrics.snapshot();
            (session, state.peer.clone(), state.report_base_network_bytes)
        };
        let m = &session.metrics;
        let observed_bytes = session.network_bytes.saturating_sub(base_bytes);
        let rate = if m.transfer_ms > 0.0 {
            observed_bytes as f64 / (1024.0 * 1024.0) / (m.transfer_ms / 1000.0)
        } else {
            0.0
        };
        let overall = if m.total_elapsed_ms > 0.0 {
            observed_bytes as f64 / (1024.0 * 1024.0) / (m.total_elapsed_ms / 1000.0)
        } else {
            0.0
        };
        let mut message = format!(
            concat!(
                "Transfer report | {} | attempt {} | {} | {}:{}\n",
                "Probe-window payload {:.2} MiB/s; overall {:.2} MiB/s; logical {}/{} bytes; encoded/raw {}/{} bytes; chunks {}/{}; cached {}\n",
                "Elapsed stages (ms): queue {:.1}, prepare {:.1}, approval {:.1}, receive prepare {:.1}, transfer {:.1}, verify {:.1}, Steam wait {:.1}, commit {:.1}, total {:.1}\n",
                "Concurrent work sums (ms): source read/hash {:.1}/{:.1}, receiver read/hash {:.1}/{:.1}, compression/decompression {:.1}/{:.1}, disk write/flush {:.1}/{:.1}, queue {:.1}, request {:.1}\n",
                "Pipeline: configured/active/peak streams {}/{}/{}, raw in-flight/peak {}/{} bytes; sender cache {} hits/{} bytes\n",
                "ACK mean/max {:.1}/{:.1} ms ({} samples); no completed chunks {:.1} ms; timeouts {}; runtime workers/logical CPU {}/{}\n",
                "Transport: {} | {} | {}\n",
                "Request latency includes receiver work. Work durations sum across concurrent operations; payload bytes exclude HTTP/TLS/IP headers."
            ),
            session.direction,
            generation,
            session.status,
            peer.address,
            peer.port,
            rate,
            overall,
            session.transferred_bytes,
            session.total_bytes,
            session.network_bytes,
            session.raw_network_bytes,
            session.completed_chunks,
            session.total_chunks,
            session.cached_chunks,
            m.queued_ms,
            m.preparation_ms,
            m.approval_wait_ms,
            m.receiving_preparation_ms,
            m.transfer_ms,
            m.verification_ms,
            m.steam_wait_ms,
            m.commit_ms,
            m.total_elapsed_ms,
            m.source_read_ms,
            m.source_hash_ms,
            m.receiver_read_ms,
            m.receiver_hash_ms,
            m.compression_ms,
            m.decompression_ms,
            m.disk_write_ms,
            m.disk_flush_ms,
            m.queue_wait_ms,
            m.network_request_ms,
            m.stream_concurrency,
            m.active_streams,
            m.max_active_streams,
            m.in_flight_raw_bytes,
            m.max_in_flight_raw_bytes,
            m.cache_hits,
            m.cache_hit_bytes,
            m.mean_chunk_ack_ms,
            m.max_chunk_ack_ms,
            m.ack_samples,
            m.network_stall_ms,
            m.timeouts,
            m.worker_threads,
            m.logical_processors,
            m.protocol,
            m.tls_version,
            m.tls_cipher
        );
        if !session.error.is_empty() {
            message.push_str(&format!("\nError: {}", session.error));
        }
        let _ = self
            .emit_required(
                "task.log",
                json!({"sessionId":session.id,"message":message,"metrics":m}),
            )
            .await;
    }

    pub(super) async fn final_report(&self, runtime: &Runtime, generation: u64) {
        self.emit_report(runtime, generation).await;
    }
}
