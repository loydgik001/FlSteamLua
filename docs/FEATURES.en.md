# Feature overview

[中文](FEATURES.md)

FlSteamLua combines Lua content, Steam libraries, achievements, cloud saves, kernels and desktop tools. These are its main entry points; linked guides provide operating details.

| Feature | Capabilities |
| --- | --- |
| Dashboard | Libraries, kernel, sources, recent games, tasks and common controls/tools. |
| Lua library | Import, edit, export, batch enable/disable/delete, save management and Steam verification. |
| Steam library | Browse installed games, compare local and Steam-branch builds and depot manifests, view application information, DLC and official artwork, and manage Lua, achievements and saves. |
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
| Settings and desktop | Data locations, themes, language, updates, tray, startup, network and licenses. Find logs and environment diagnostics under Settings → Other. |

## Steam file verification

Lua-library verification and incomplete patch restoration delegate checks to Steam against the active manifest, with progress shown in Steam.

Automatic requests occur only when import/edit adds or changes valid manifest IDs for installed games with Lua and kernel enabled. Comments, formatting, other settings and unpinning do not trigger them. Running games are skipped and can be verified manually later. Lua saves and verification requests report separately; request failure does not undo a save.

Automatic detection covers directly written top-level `setManifestid` calls. Scripts calculating values through functions, conditions or variables can use manual verification. Steam may also download shared redistributables; a request does not establish completed version switching.

## Operating conditions

Accounts, game ownership, plugin capabilities, remote services and device networks affect actual operations. Import, configuration save and download success each establish their own step. See [architecture](ARCHITECTURE.en.md) for modules and business ownership.
