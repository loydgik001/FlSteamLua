# Feature overview

[中文](FEATURES.md)

FlSteamLua combines Lua content, Steam libraries, achievements, cloud saves, kernels and desktop tools. These are its main entry points; linked guides provide operating details.

| Feature | Capabilities |
| --- | --- |
| Dashboard | Libraries, kernel, sources, recent games, tasks and common controls/tools. |
| Lua library | Import, edit, export, batch enable/disable/delete, save management and Steam verification. |
| Steam library | Browse installed games, choose the default or another launch method, compare local and Steam-branch builds and depot manifests, view application information, DLC and official artwork, and manage Lua, achievements and saves. |
| Store | Search/filter Steam products, view official descriptions, illustrations, screenshots, trailers, system requirements and DLC, and open purchase editions or demos. The [extension](STEAM_STORE_EXTENSION.en.md) opens import previews. Steam handles purchases and installation. |
| Achievements | Read/edit achievements and statistics, verify commits by reading back, and extract tickets. |
| Kernel management | Configure sources, import/download, install, switch, enable/disable, restore and remove; see [kernels](KERNEL_MANAGEMENT.en.md). |
| Steam versions | Browse clients by architecture, verify cached packages, install and restore client backups. |
| Content sources | Unified subscriptions, JavaScript and local sources, with Lua/manifest capabilities, tests, updates, previews and commits. |
| Cloud saves | Plugins, profiles, backup, pulls, statistics and migration, plus independent 760 management. See [cloud saves](CLOUD_SAVES.en.md). |
| WebDAV | Basic, Auto, Digest, Bearer, None, NTLM/Negotiate; see [authentication](WEBDAV_TRANSPORT.en.md). |
| DLC and keys | DLC depots, subscription keys, missing-key notices, offline Lua/DLC generation and manifest pins. |
| Ticket credentials | Import AppID tickets, distinguish active/ticket/cached identities, back up and write Steam credentials. |
| Game patches | Online acquisition, local packages, layered installation, Goldberg configuration and manual Steamless; see [patches](GAME_PATCHES.en.md). |
| Tools | Browse tools by function in a list or icon grid. Tools open with no AppID selected. Use a game's library menu to open tools for that game or pin its version. |
| Extraction and files | Local session recovery, Lua/manifest/ticket extraction, Lua/VDF conversion and batch processing. |
| Manifest monitoring | Observe Steam requests and obtain/verify selected Depot/version manifests through request codes/CDN or chosen sources. |
| LAN transfer | Rust-engine discovery, TLS, delta reconstruction, multiple devices, resume and installation; see [transfer](LAN_TRANSFER.en.md). |
| Multiplayer | Host or join rooms with the built-in Steam plugin or external plugins, track game ports or create a virtual LAN. See [Multiplayer and plugins](MULTIPLAYER.en.md). |
| Settings and desktop | Default game launch method, data locations, themes, language, updates, tray, startup, network and licenses. Find logs and environment diagnostics under Settings → Other. |

## Steam file verification

Lua-library verification and incomplete patch restoration delegate checks to Steam against the active manifest, with progress shown in Steam.

Automatic requests occur only when import/edit adds or changes valid manifest IDs for installed games with Lua and kernel enabled. Comments, formatting, other settings and unpinning do not trigger them. Running games are skipped and can be verified manually later. Lua saves and verification requests report separately; request failure does not undo a save.

Automatic detection covers directly written top-level `setManifestid` calls. Scripts calculating values through functions, conditions or variables can use manual verification. Steam may also download shared redistributables; a request does not establish completed version switching.

## Game launch

Settings → General provides three default launch methods. **Steam launch** lets Steam queue the launch with its configured options. **Steam ready, then launch program** starts Steam, waits for the registry to report a live client process and signed-in user, then runs the game program directly. **Program only** neither starts nor checks Steam and is intended for offline patches that do not use the Steam client. The existing behavior, Steam ready then launch program, remains the default until changed.

The game details page and multiplayer room share the **Other launch methods** menu. It includes the three modes above, [Goldberg LAN play](GAME_PATCHES.en.md) for a single session, `-onlinefix` arguments and launch entries loaded asynchronously from game metadata. `default` and `optionN` entries use the matching Steam launch option. Historical configurations that cannot be mapped to a Steam option run their exact executable, arguments and working directory. Launch entries are filtered by Windows platform, architecture and the currently installed branch.

Dedicated-kernel mode still runs the bundled launcher first to bridge files and inject the kernel before any Steam launch or Steam launch option. Steam-ready mode performs the same injection before checking registry readiness.

## Game detail data

Game details first show available app metadata, the local installation manifest and Steam's cached artwork, then add remote information. The local manifest remains authoritative for the installation directory, disk usage, installed build, branch, language and installed depots. Steam's local AppInfo supplies launch entries and basic configuration. Remote app metadata uses Steam PICS first and falls back to `api.steamcmd.net` when PICS cannot provide it. These reads do not require the desktop Steam client to be running.

App metadata stays fresh for 24 hours. Reopening a detail page reuses a fresh cache when local AppInfo has not changed. Missing or expired metadata, or a change to local AppInfo, triggers a background refresh. Manual refresh requests remote information again. When offline or a refresh fails, existing local and cached content stays visible with its cache source indicated.

## Operating conditions

Accounts, game ownership, plugin capabilities, remote services and device networks affect actual operations. Import, configuration save and download success each establish their own step. See [architecture](ARCHITECTURE.en.md) for modules and business ownership.
