# Architecture

[中文](ARCHITECTURE.md)

FlSteamLua is a Windows 10/11 x64 Flutter desktop application. Flutter owns presentation, Dart services own business operations, files, protocols and tasks, and isolated native interfaces run in dedicated workers or engines.

## Modules and responsibilities

| Location | Responsibility |
| --- | --- |
| `lib/app` | Shared-service composition, navigation and desktop entry points. |
| `lib/core` | Settings, paths, tasks, downloads and resource coordination. |
| `lib/features` | Libraries, content sources, kernels, saves, achievements, patches and tools. |
| `lib/platform/desktop` | Windows windowing, lifecycle, accessibility and native integration. |
| `packages/prism_ui`, `packages/flapp_ui` | Generic presentation and application UI extensions; see [UI architecture](UI_ARCHITECTURE.en.md). |
| `native` | Steam bridge, 760 helper, LAN engine, messaging host and other native components. |

## Services and application lifetime

`AppServices` constructs shared services exposed through the root Riverpod container. Pages observe services rather than creating separate download clients, installers or task owners. `TaskCenter` retains progress, cancellation requests, results and errors; tasks remain accessible after navigation.

`SettingsStore` serializes JSON commits in the default application directory. `AppPaths` resolves one data root from `storageBasePath`, with storage categories below it. Credentials and secret caches persist through Windows DPAPI. See [data management](DATA_MANAGEMENT.en.md) for paths and migration.

Shutdown first cancels supported tasks and network requests, waits for accepted commits and rollback, then releases services, observers and native workers. Storage migration drains relevant work, exclusively copies and commits paths, then resumes services against the new root.

## Operation state and resource coordination

A setting's target is the latest accepted user choice; its confirmed value is the last successful commit or system read. `AsyncSetting` and `SettingsController` track target, confirmation and waiting/running/failure state. An earlier failure cannot overwrite a later target. Appearance can preview targets immediately while background services read confirmed settings.

Services declare read/write resources at public execution entries. `ResourceCoordinator` acquires the complete set together, queues conflicts in acceptance order and allows independent work to proceed. File resources include directory hierarchy and Windows path normalization; logical scopes identify kernel/AppID or cloud-storage/account/game resources. Notifications run outside held locks.

`KernelConfig.edit` serializes read, modify, validate and atomic replace by actual path. `TaskCenter` owns progress while business services retain resource decisions. Ordinary settings need no additional task record; drafts and confirmation pages do not hold commit locks.

`DownloadManager` handles HTTP cancellation, redirects, byte limits, progress, partial files and atomic promotion on completion. Callers provide destinations, digest checks, extraction or installation. `TaskProgress.outputPath` identifies the final result that can be opened.

## Libraries and content sources

`GameEntry.appId` is the catalogue key. Steam installation, Lua and ownership remain independent; file presence or successful import does not establish account ownership. Pages own selection state, while shared services own accepted edits.

Lua writes and filesystem events reconcile by AppID, including both sides of a rename. Unchanged state does not replace an entry or notify pages. Removing the last Lua retains games with Steam installation records. Full scans and local reads share result sequencing to prevent stale results replacing newer catalogues.

Playtime and last-played timestamps come from the selected account's `userdata/<accountId>/config/localconfig.vdf`. Account selection follows recent-use, auto-login and timestamp data in `loginusers.vdf`; missing values remain unknown. Process observation updates running state only, matching complete EXE paths for games and trainers.

Lua paths come from `[lua].paths` in the Steam root's `opensteamtool.toml`. The first custom path is the default for new imports and LAN receives; without custom paths, the fixed directory is used. The core's permanent `config/lua` and the client's `Disable` directory participate in detection. Reordering paths does not move existing scripts.

`ContentSourceRegistry` exposes Lua, manifest-ID and manifest-file capabilities. Each import plan selects its sources independently; there is no global active subscription. A source providing Lua and manifests supplies both; otherwise manifest-only sources supply manifests. Explicit artifact capabilities survive nested archive resolution so a manifest archive's Lua cannot replace requested content.

`ContentResolver` validates artifacts, merges manifest pins and builds Lua without executing it. `ContentImportService` previews, backs up, stages and commits transactionally, rolling back failures. Manifest monitoring and the core's loopback request-code bridge share the resolver; custom HTTP/script proxies require the client to remain running. See [JavaScript sources](editor_content_source_en.md) and [subscription URLs](editor_subscription_url_en.md) for script interfaces.

## Native and external boundaries

| Boundary | Execution |
| --- | --- |
| Steam CM, authentication, PICS and depot protocols | Dart wire codecs and services. |
| Achievements and tickets | Per-AppID `steam_worker.exe`, named pipes and the `steam_bridge.dll` C ABI. |
| JavaScript content scripts | QuickJS isolate; Promise HTTP and file commits owned by the Dart host. |
| WebDAV NTLM/Negotiate | Windows WinHTTP FFI in a worker isolate; see [WebDAV](WEBDAV_TRANSPORT.en.md). |
| CloudRedirect | Automatic synchronization inside Steam; explicit commands in `cloud_sync_worker.exe`. |
| Steam 760 management | Application → cloud worker → independent `cloud760_tool.exe`, without loading the plugin DLL. |
| LAN transfer | Dedicated Rust engine owns discovery, TLS, plans, chunks and installation; Dart uses JSON-RPC. |
| Store import | Extension calls `store_native_host.exe` through Native Messaging to start or wake the application. |

See [native bindings](NATIVE_BINDINGS.en.md), [cloud saves](CLOUD_SAVES.en.md) and [LAN transfer](LAN_TRANSFER.en.md) for their detailed interfaces and operations.

## Saves, backups and tickets

Cloud profiles have independent IDs and DPAPI credentials. Browsing and automatic synchronization targets are separate. Activation writes plugin configuration; saving a new profile does not activate it. Ordinary single-game pulls require Steam closed and verify CLI completion, change numbers and download digests; failure or cancellation restores the local cache. 760 management requires Steam running and signed in.

Backups bind storage, account and target fingerprints and include file digests. Restoration validates the complete backup, snapshots current targets and stages writes. A failed remote rollback preserves a local recovery copy. Migration copies data before publishing game metadata, without changing the active storage or deleting the source. See [operation backups](BACKUP_RECOVERY.en.md) for entry points and retention.

Ticket application displays the active Steam account, ticket owner and cached authorization identity separately. It preserves cached SteamID unless identity switching is explicitly selected. AppTicket, ETicket, SteamID and absence states are stored in DPAPI snapshots under `backups/tickets`. Matching standalone Lua ticket statements are backed up before cleanup; transaction failure restores all affected values and files. Restoration also snapshots current contents and only replaces Lua still matching its recorded state.

## Game patches

`PatchLibrary` owns sources, download inventory and immutable packages. `PatchingService` owns game-bound plans, layered installation, deployment snapshots and recovery. Installation-list reads do not recover transactions; an explicit recovery failure blocks subsequent writes. A resource can update its content version, with content and game Build rechecked during preview and commit.

Shared services independently own Goldberg deployment, game configuration and manual Steamless operations. Information generation changes drafts only; explicit Save writes game files, preserving first originals in adjacent `.bak` files. [Game patches and offline configuration](GAME_PATCHES.en.md) is the authoritative guide to workflows, storage and restoration.

## Steam client versions

The version tool uses Valve manifests and a configured Wayback HTTPS endpoint. The seed catalogue provides offline candidates. Parsed manifests deduplicate by architecture/Build and persist snapshot mappings. Historical indexes cache for 24 hours, successful manifests cache indefinitely, and startup does not scan the network.

Downloads retain partial files and validate Content-Range, lengths, SHA-256 and PE architecture. Installation runs Steam's updater in a temporary client directory, serving verified packages through a loopback allowlist, then checking the selected manifest, line-based `.installed` inventory and updater exit result.

Promotion changes only staged client files and obsolete paths named by the old installed inventory. Games, userdata, Lua, account files and known kernel/plugin paths are excluded. Original bytes, hashes and absence states are saved before writes; failures roll back and manual restoration snapshots the current state first. Steam-closed checks repeat after staging and backup. Steam.cfg and existing update settings retain their semantics.
