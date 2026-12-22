# Cloud saves and plugin integration

[中文](CLOUD_SAVES.md)

FlSteamLua manages CloudRedirect installation, storage profiles, credentials, backups and explicit save operations. The plugin synchronizes automatically inside Steam. Client configuration and file-write results are distinct from actual synchronization.

## Storage profiles and browsing

Profiles target folders, remote services or plugin-provided Steam 760 storage. Browsing and automatic synchronization targets are independent; saving a new profile does not activate it. Activation updates provider, credential paths and folder synchronization paths. Configuration changes generally apply after restarting Steam.

The save page groups the browsed storage by account and game, with search, account filtering, file details, backup, export, deletion and restoration. Unchanged profiles reuse the session inventory; manual refresh queries again, and remote failures preserve previous results. Details load file inventories on demand. Plugin relay caches are separate from storage copies, and maintenance can list cache-only games.

The plugin reports layout and runtime requirements. Repository layouts support manifest pulls and migration; native-file layouts use their file operations. Browsing or deletion does not establish that a game successfully loaded its saves.

## Plugin sources and installation

New configuration defaults to Gitee `LoyDgIk/CloudRedirect`, with upstream GitHub `huanyuejue/CloudRedirect` and custom GitHub/Gitee repositories available. Existing source settings remain unchanged. Releases must include `cloud_redirect.dll` and its `.sha256`; replacement verifies the digest, records source, tag, path and SHA-256, and preserves the prior DLL.

Cache identities include source, version and digest, so identical tags from different repositories are not the same artifact. The client sets `auto_update_dll:false` to keep updates with the selected source. The plugin path comes from the active kernel's `[cloud].library`, absolute or relative to that kernel.

Native commands run through `cloud_sync_worker.exe` with dedicated result files. Workers receive the explicit `CLOUDREDIRECT_CONFIG_DIR`; default configuration is under `%APPDATA%/CloudRedirect`. Flutter does not load the hook DLL into its own process.

## Single-game pulls and backups

Ordinary repository pulls require Steam closed. The client snapshots the local cache and checks CLI completion, persisted change numbers and file digests. Failure or cancellation restores the cache. This establishes plugin/cache completion, not game-level save validity.

Backups bind storage, account, location and target identity, and validate all files before restoration. Current destinations are saved before overwrite; failures roll back. If remote unavailability prevents rollback, a complete local recovery copy remains. Retention cleanup previews per-game counts or sizes and excludes pinned backups. See [operation backups](BACKUP_RECOVERY.en.md) for other recovery entries.

## Independent Steam 760 file management

Installation includes `cloud_sync_worker.exe` and independent `cloud760_tool.exe`, following application → worker → helper. Management requires no CloudRedirect installation and loads no plugin DLL. The helper binds AppID 760 and verifies the signed-in account; Steam must remain running.

Files group by exact `st/<AppID>/` prefixes, with other paths separate. Operations include search, details, shared quota, filtered selection, per-game and full cleanup. Shared quota uses `provider-quota steam760` when the installed plugin supports it; an unavailable, unsupported or invalid provider result falls back to bundled `cloud760_tool.exe`. Select-all toggles filtered results while retaining selections outside the filter. Deletion binds the account that supplied the inventory and confirms server results and absence in a refreshed list; failed items can be selected again.

CloudRedirect's `steam760` automatic synchronization provider is a separate plugin capability. Path or DLL changes trigger probing. Losing support cancels related plugin work while independent management remains available. An active `steam760` profile does not switch automatically; changing to an incompatible DLL first requires an explicit synchronization target change.

## Achievements, statistics and playtime

The plugin's `achievement_sync_mode` selects JSON or per-game `stats.bin` for future uploads. JSON stores achievements and statistic values; binary also carries definitions present on the source device. Missing definitions cannot be supplied. Both merge unlocked achievements; account JSON continues merging playtime per device.

Downloads follow each game's cloud format independently of the receiver's upload setting. Format changes apply to future uploads after Steam restart. Account JSON records game formats; missing or damaged files referenced by a binary marker are errors. These records are not submitted to each game's official Steam statistics service.

The independent cloud statistics page reads achievements, statistics and playtime by account/game through plugin `list-all-stats`, separately from the local achievement editor. 760 metadata reads require Steam running and signed in.

## Storage migration

Migration selects source and destination, scans games and account statistics metadata, then previews files, sizes, digests and conflicts. Identical content is skipped; different destination content receives a verified conflict backup. Writes are read back, and game data must succeed before token, manifest and change-number metadata is published.

Cancellation retains verified completed items and permits retrying unfinished ones. Results preserve errors and conflict backups under `backups/cloud-migration`. Migration neither deletes the source nor activates the destination. Repository layouts are supported; native-file layouts retain separate management.

## Maintenance and configuration

- SteamTools contamination repair handles Lua games' local remote files and indexes only; see [repair](CLOUD_CLEANUP.en.md).
- Each Google Drive profile stores a `24–64 MiB` upload buffer, default `24 MiB`; activation writes `upload_inflight_mb`, effective after Steam restart.
- Closing or cancelling authorization cancels browser/callback/token work, preventing cancelled results from replacing drafts or writing credentials.
- Family playtime switches preserve provider, upload limits and other configuration, with independent DLL updates disabled.
- Plugin-cache reset requires Steam closed and previews `cloud_redirect/storage`, `blobs` and `saves` under Steam and a separate kernel. Configuration, credentials, folder storage, statistics, conflicts and Steam userdata remain; unsent cache changes are removed.
- Diagnostics read selected-save `state.cloudredirect`, `cn.cloudredirect`, `root_token.cloudredirect` and `file_tokens.cloudredirect` without rewriting, limited to 16 MiB per file.

See [native/cloud760_tool](../native/cloud760_tool/README.md) for helper interfaces and builds, and [upstream records](UPSTREAMS.en.md) for licenses.
