# LAN game transfer

[中文](LAN_TRANSFER.md)

The independent Rust `lan_transfer_engine.exe` owns discovery, TLS, manifests, chunks, staging and installation. Flutter handles device confirmation, target libraries and task presentation; game bytes do not pass through Dart.

## Workflow

1. Run matching protocol versions on both devices and enable receiving on the destination.
2. Select the game, devices and optional files on the sender; multiple destinations are supported.
3. Confirm the device and Steam library on the receiver. The engine verifies existing content and requests missing chunks.
4. Verified reception proceeds to installation, waiting for the user to close Steam, including its tray instance.
5. Installation writes game files, ACF, Lua and depot manifests, preserving Lua enabled state and files outside the plan.

Optional files are unselected by default and can include mods, configuration or saves inside the game directory. Review them before selecting. Leaving details does not stop transfer; TaskCenter can reopen it.

## Discovery and identity

UDP discovery defaults to `224.0.0.167:53317`, and HTTPS transfer uses `47821`; manual IP entry is also available. Settings control device name, transfer and discovery ports, multicast address, parallel streams and automatic acceptance of trusted devices. End current transfers before changing network parameters.

The protocol identifier is `localsend/2.2+flsteamlua/1`. It extends LocalSend discovery, registration and upload endpoints with game plans, chunk verification and installation. Both game-transfer endpoints need matching protocol versions; these extensions do not allow ordinary LocalSend clients to install games. Start unfinished transfers using the old `flsteamlua-lan/8` protocol again.

Devices generate certificates and verify identities through TLS and SHA-256 fingerprints. Unknown devices require confirmation; trust, target libraries and automatic acceptance can be remembered. The Rust engine uses new identity records, so confirm devices again on the first connection after upgrading. Files and chunks travel over HTTPS connections.

## Engine and IPC

The engine is single-instance per data directory, starts on demand for transfer, starts with the application when receiving is enabled, and exits with the application. Dart uses line-delimited JSON-RPC over inherited stdin/stdout, responses carry `id`, events use `event/data`, and logs go to stderr.

Responses and `session.updated` carry increasing `revision` values; pages accept only newer session snapshots. Plans remain in the engine by `planId`; Dart receives classifications, sizes, counts and attachment summaries.

Main commands include `hello`, `configure`, `discovery.start/stop`, `peer.probe`, `plan.prepare/discard`, `send.start`, `send.batch.start`, `offer.accept/reject`, `session.pause/resume/cancel/list`, `batch.pause/resume/cancel`, `history.clear`, `trust.set`, `cache.stats/clear` and `shutdown`.

## Plans and verification

Plans prefer ACF `InstalledDepots`, then `MountedDepots`, using Lua pins only when depot installation metadata is absent. Preparation reads manifests and file metadata without hashing the whole game. Missing manifest-listed files fail; unlisted files are optional attachments.

Before sending, selected files receive actual hashes and checks for changes during reading. Official files matching their original hashes retain manifest chunks; changed files are marked as patched and use fixed 4 MiB chunks. Original depot manifests are not replaced by patch hashes.

Receivers read and verify local candidates before returning missing bitmaps; matching paths and sizes do not establish content equality. Pause/restart rechecks staging. Same-position chunks can be reused in place; relocated or cross-file chunks write to same-volume staging.

Device registration, transfer preparation, progress and completion acknowledgments use HTTPS endpoints; chunk uploads use binary request bodies. FlSteamLua extension fields carry game plans and missing-chunk information. Chunks verify SHA-1, and manifest attachments verify SHA-256.

Network/persistence boundaries validate paths, reserved names, ADS, chunk ranges and hashes. Junctions/symlinks below the target library are excluded from writing and cleanup. Encoding and original lengths validate before decompression; resulting lengths and hashes must match.

## Multiple devices and limits

`bundleId` identifies content, `batchId` a fixed device set, and `sessionId` one device. A batch shares its plan, while connections, bitmaps, pause and errors remain independent. Waiting, rejected or failed devices do not block others.

Each transfer defaults to 8 parallel streams, configurable from 1 to 16. Sending limits in-flight chunks by stream count and uses a shared memory allowance for reading and encoding. Chunks are at most 8 MiB, with fixed rechunking at 4 MiB.

The shared source-chunk cache merges matching reads and encodings, and reception reuses a bounded file-handle cache. The performance-report setting writes phase, network, disk and transfer metrics to task logs to help identify actual bottlenecks.

Compression defaults off. When enabled, LZ4 is attempted and used only when it saves more than 64 bytes. Compare total duration with actual networks and content. Network speed counts encoded chunk bytes; logical progress includes local reuse, and disk progress counts actual staging writes.

## Pause, installation and history

After chunks are received, verified and staged, the receiver confirms data completion and the sender releases its connection. Waiting for Steam, final verification and installation continue independently on the receiver. New games move the verified directory; existing games update planned files while preserving other mods/saves, then commit ACF, Lua and manifests.

Pause or disconnection retains staged content under `steamapps/.flsteamlua-staging/<sessionId>/`, with task history under `history/` in the engine data directory. Unfinished tasks from this release recover paused after restart; the sender resumes, and the receiver rechecks and requests missing chunks only. File commit cannot be cancelled midway.

Batch continuation resumes paused devices only; failed/rejected devices can retry individually. Cancellation preserves ended results. History clearing removes ended task metadata while retaining games, staging and trusted devices. Active/paused tasks remain, and a batch must fully end. Staging cleanup requires ending its task and discards resume data.

See [LAN engine](../native/lan_transfer_engine/README.md) for native interfaces and builds, and [upstream records](UPSTREAMS.en.md) for licenses.
