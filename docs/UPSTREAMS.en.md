# Upstream sources and licenses

[中文](UPSTREAMS.md)

FlSteamLua's UI, Steam features, protocols and external tools have distinct sources. This page records their roles and fixed references. Complete copyright and license texts are in the [third-party notices](../THIRD-PARTY-NOTICES.en.md) and the original files listed there.

## UI and fonts

[FlClash](https://github.com/concord-net/FlClash) is the UI reference. FlSteamLua vendors the complete Prism package from the FlClash v0.9.5 submodule, with the segmented control and glass rendering from v0.9.6. Generic components live in `packages/prism_ui` and application extensions in `packages/flapp_ui`. See [component adaptations](UPSTREAM_COMPONENTS.en.md) for pinned revisions and local changes and [UI architecture](UI_ARCHITECTURE.en.md) for dependency responsibilities.

Adapted files retain original GPL-3.0 notices. FlClash proxy, VPN and backend features are not part of FlSteamLua. JetBrains Mono and Twemoji Mozilla retain their original font files, with licenses in `assets/fonts/JetBrainsMono-OFL.txt` and `Twemoji-Mozilla-LICENSE.md`, registered in the application's license page.

CodeForge comes from the official [9.10.0](https://pub.dev/packages/code_forge/versions/9.10.0) release under MIT. Source and original resources remain in `third_party/code_forge`; maintenance differences are in its [PATCHES](../third_party/code_forge/PATCHES.md). SDK configuration is documented in [Windows development and debugging](DEBUGGING.en.md).

## Features and kernels

| Source | Reference and purpose |
| --- | --- |
| [Fluent-Steam-Lua](https://github.com/huanyuejue/Fluent-Steam-Lua) | Baseline `aeec310a536506304bdd16420bbe1601595abad3` and adopted local functional changes; behavior reference for Steam libraries, Lua, achievements, saves and tools. Original zlib notice: `assets/licenses/Fluent-Steam-Lua-zlib.txt`. The WPF application is not a runtime dependency. |
| [OpenSteam001/OpenSteamTool](https://github.com/OpenSteam001/OpenSteamTool) | Original official kernel project, no longer maintained. |
| [huanyuejue/OpenSteamTool](https://github.com/huanyuejue/OpenSteamTool) | Maintained community fork and default kernel release source for new client configuration. |
| [LoyDgIk/OpenSteamTool](https://gitee.com/LoyDgIk/OpenSteamTool) | FlSteamLua maintained fork, selectable in kernel settings. |
| [CloudRedirect](https://github.com/huanyuejue/CloudRedirect) | Synchronization plugin and some save-maintenance rules; adopted business-source baseline `d00e36704873ac580c18b326eadd5a3a35bacfc1`, with MIT notice in `assets/licenses/CloudRedirect-MIT.txt`. |

Kernel and plugin release sources are independently configurable and separate from application updates. See [kernel management](KERNEL_MANAGEMENT.en.md) and [cloud saves](CLOUD_SAVES.en.md) for configuration and installation.

## Native interfaces and protocols

The subscription database uses the Dart interface from [sqlite3](https://pub.dev/packages/sqlite3) and the package's SQLCipher 4 native build. Indexed records store source data, and Windows DPAPI protects the database key. Original SQLCipher BSD and OpenSSL Apache 2.0 license texts remain in `assets/licenses` and are shown in the application. Flutter registers the Dart package's MIT license.

[SteamAchievementManager](https://github.com/gibbed/SteamAchievementManager) supplies achievement interface references, with its zlib notice in `assets/licenses/SteamAchievementManager-zlib.txt`. [SteamKit2](https://github.com/SteamRE/SteamKit) supplies Steam protocol and manifest references, with LGPL-2.1 text in `assets/licenses/SteamKit2-LGPL-2.1.txt`. See [Steam protocol sources](../lib/features/steam_protocol/SOURCES.md) for provenance and implementation limits, and [native bindings](NATIVE_BINDINGS.en.md) for binding generation.

Steam compatibility generation follows PE indexes, string anchors, call relations and RTTI/vtable resolution from [steam-monitor](https://github.com/huanyuejue/steam-monitor/tree/ac09fad0496f351e2752f0b1bdd8bed4157f25aa). The Dart implementation reads current DLLs in an isolate without Python. Chained `.pdata` records use `UNWIND_INFO` to recover the primary function entry, and signature generation rejects hooks targeting chained fragments. `DepotLicenseGate` is located through direct calls between the fragments of `BuildDepotDependency` and `CheckAppOwnership`; x64 instruction decoding distinguishes actual calls from similar bytes inside immediates. IPC locates current vtable slots by the method names referenced by wrappers and reads `funcHash` and `fencepost` from their DWORD immediate stores.

`native/cloud760_tool` independently builds the 760 management helper without another CloudRedirect checkout. Its MIT and miniz licenses remain in that directory and are distributed with installation. Original licenses for the Rust LAN engine and its LocalSend reference remain in `assets/licenses`.

## External game-patch tools

Goldberg comes from [Detanup01/gbe_fork](https://github.com/Detanup01/gbe_fork). Deployment layouts and settings reference the `release-2026_09_27` release documentation, experimental loader and `steam_settings.EXAMPLE`. The application installs external packages from release history on demand; they are not bundled.

AppInfo and controller conversions for information generation reference Goldberg examples and `SteamAutoCrack.Core/Utils/EMUGameInfo.cs`. Configuration organization also references [SteamToolPlus](https://github.com/Jingluohi/SteamToolPlus) revision `47ae73a916cf5f4a51a72e7f7dd6363df81e8ac9`. Dart services implement collection, editing and deployment without those applications' processes.

[Steamless](https://github.com/atom0s/Steamless) CLI arguments reference `Steamless.v3.1.0.5.zip` and upstream `Steamless.CLI/Program.cs`. Its CC BY-NC-ND 4.0 terms remain applicable. FlSteamLua does not copy or modify unpacker source; an explicit EXE operation invokes an independently installed original CLI. See [game patches](GAME_PATCHES.en.md) for behavior and backups.

RAR/7z decoding uses a separate official 7-Zip command-line package. See [7-Zip provenance](../native/patch_archive/third_party/7zip/UPSTREAM.md) for versions, hashes, LGPL/BSD notices and the unRAR restriction.

## Steam client version data

Initial factual metadata in the client version catalogue references the embedded SteamVault 1.0.0 catalogue. FlSteamLua implements lookup, caching and installation in Dart and does not distribute SteamVault or its bundled Steam binaries.

Package formats follow Valve manifests at `https://media.steampowered.com/client`; historical snapshots come from the configured Wayback endpoint. The seed catalogue provides candidates only. Selecting a version still parses and verifies its architecture, Build and package digests; catalogue membership does not guarantee historical availability. See [architecture](ARCHITECTURE.en.md) for the implementation flow.
