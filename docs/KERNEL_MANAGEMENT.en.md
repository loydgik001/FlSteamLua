# OpenSteamTool kernel management

[中文](KERNEL_MANAGEMENT.md)

FlSteamLua prepares kernel files, injection entries and configuration. OpenSteamTool loads Lua, handles manifests and tickets, and hosts CloudRedirect inside Steam. Configuration writes and kernel runtime results are shown separately.

## Sources and packages

New configuration defaults to GitHub `huanyuejue/OpenSteamTool`. Settings also offer the maintained Gitee `LoyDgIk/OpenSteamTool` fork, discontinued `OpenSteam001/OpenSteamTool` and custom repositories. An `owner/repository` shorthand means GitHub.

Release queries, attachments and TOML files use the selected source. Gitee bypasses GitHub mirror rewriting, and same-named versions from different sources have separate identities. Automatic source archives and Source packages are excluded. Local ZIPs and downloads share the kernel cache.

Operations include version refresh, download, import, cache deletion, installation, switching, enable/disable and removal. Packages validate allowed files, DLLs, paths and sizes. Kernel or injection changes require Steam closed. The primary injection entry is chosen from the `dwmapi.dll` and `version.dll` files the installed package actually carries, and the two cannot be enabled together. When the package carries `xinput1_4.dll`, it appears as an independently toggleable backup entry that can run alongside the primary entry.

## Installation location

Installation can use Steam or the application's dedicated `ost` directory. The latter follows the application data root, defaulting to `%LOCALAPPDATA%/FlSteamLua/ost`.

Public kernels still read configuration and data beside `steam.exe`. Dedicated mode starts Steam suspended through FlSteamLua's launcher and bridges runtime configuration to the Steam root, restoring originals and removing generated copies after exit. Use FlSteamLua or its generated shortcut to start Steam in this mode.

## Backups and restoration

Switching, enable/disable, injection changes and removal create recovery snapshots first. Ordinary snapshots retain 10 by default, configurable to 5, 10, 20 or 50. A successful subsequent operation prunes excess snapshots; manual pruning is also available.

Failed/interrupted recovery backups are exempt from ordinary limits and can be individually deleted when no longer needed. Automatic pruning preserves residue-cleanup backups and snapshots needed by the current operation. Data management can inspect and open `kernel-packages/backup`.

Residue cleanup and installation overwrite use their own or the central recovery entry, preview destinations, save current contents and roll back failure. Ordinary setting edits use atomic writes without continuous TOML history. See [operation backups](BACKUP_RECOVERY.en.md).

## Steam purification

Both the Steam client page and the bottom of the Core & plugins panel offer Purify Steam. After confirmation, it closes Steam, cleans client files and remnants from other library tools, restores the installed OpenSteamTool and CloudRedirect components, allows Steam updates and restarts Steam. Components retain their current files and enabled state; purification does not download or switch their versions.

Game libraries, `userdata`, account records, Lua directories, manifest caches, core configuration and configured cloud-save folders are preserved. Other unprotected client and custom files are deleted without a cleanup backup. The task center shows progress, logs, and removed and skipped counts. Cancellation during cleanup restores the captured components before stopping, and leaves Steam closed. Completion means Steam has been asked to start; Steam continues the client update itself.

## Steam compatibility data

Steam version compatibility selects repository, branch and format, previewing/downloading TOML by current DLL fingerprint. The same source serves automatic and manual downloads; cancelling edits preserves configuration. Writes require Steam closed.

Local generation reads DLLs directly, locating targets through strings, call relations and import tables and creating unique signatures. IPC resolves RTTI/vtables and reads actual constants. No Python, network or historical TOML is needed. Ambiguous targets, unsupported structures or incomplete matches preserve existing files.

Manifest request-code sources are configured separately. Residue scans distinguish OpenSteamTool, SteamTools, TB/BIAO and Steam configuration, previewing paths, types, sizes and cleanup eligibility. See [upstream records](UPSTREAMS.en.md) for sources and licenses.
