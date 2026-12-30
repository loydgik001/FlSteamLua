# 第三方声明

[English](THIRD-PARTY-NOTICES.en.md)

FlSteamLua 以 GNU GPL v3 分发。界面、功能与原生组件使用不同上游来源，原作者保留各自权利；本项目不是这些上游项目的官方发行。下列说明不替代所保留的原始许可文本。

## FlClash UI

- 来源：[concord-net/FlClash](https://github.com/concord-net/FlClash)。
- 当前参考：`deba70d80d2af509171f9c6465de9d14719f0399`，Prism UI 为 `cae9a43572bddb9b20b9350ef7fde3f434a758c7`。早期 Flapp 适配保留 `7fd417fb9a9a277c6a9339a8ac87f907df7c25f7` 文件声明。
- 许可：GNU GPL v3；完整文本在 `LICENSE` 和 `assets/licenses/FlClash-GPL-3.0.txt`。
- 归属：chen08209 与 FlClash 贡献者。
- 使用：侧栏、卡片、分组行、形状、表面、字体、菜单、spring 对话框、玻璃、页面过渡、拖动返回、主题与预览、状态反馈和许可浏览等呈现。完整 Prism 包与 Flapp 应用扩展由应用服务提供 Steam 数据，Clash/VPN 后端不包含在内。来源映射见[上游记录](docs/UPSTREAMS.md)。
- 字体：JetBrains Mono（SIL OFL 1.1）和 Twemoji Mozilla（原许可含 Apache 2.0 代码与 CC BY 4.0 artwork）未修改，原声明保留在 `assets/fonts` 并在应用中展示。

## Fluent-Steam-Lua

来源：[huanyuejue/Fluent-Steam-Lua](https://github.com/huanyuejue/Fluent-Steam-Lua)，基线 `aeec310a536506304bdd16420bbe1601595abad3` 及采用的本地功能修改。Copyright (c) 2024 SteamLuaManager，zlib 原声明位于 `assets/licenses/Fluent-Steam-Lua-zlib.txt`。

用于 Steam 库、Lua、成就、清单、存档和工具行为及源码参考。FlSteamLua 是修改后的 Dart 实现，不包含或冒充原 WPF 应用。

## SteamAchievementManager 与 SteamKit2

[SteamAchievementManager](https://github.com/gibbed/SteamAchievementManager) 提供成就接口参考，Copyright (c) 2024 Rick (rick 'at' gibbed 'dot' us)，zlib 文本在 `assets/licenses/SteamAchievementManager-zlib.txt`。SAM GUI 与 C# 运行时不包含在 Flutter UI 中。

[SteamKit2](https://github.com/SteamRE/SteamKit) 提供 Dart Steam 协议参考，LGPL-2.1 原文本在 `assets/licenses/SteamKit2-LGPL-2.1.txt`，不作为 .NET 程序或 assembly 分发。

## CloudRedirect 与 miniz

[CloudRedirect](https://github.com/huanyuejue/CloudRedirect)，Copyright (c) 2026 Selectively11，MIT 完整声明在 `assets/licenses/CloudRedirect-MIT.txt`。插件 DLL 从所选仓库下载并校验 SHA-256；原 CloudRedirect 前端不包含。

760 helper、请求解析、JSON 和清理回归源码来自基于 `d00e36704873ac580c18b326eadd5a3a35bacfc1` 的本地扩展，MIT 声明位于 `native/cloud760_tool/LICENSE`，安装到 `data/licenses/cloud760_tool/LICENSE`。配置、OAuth、部署与备份管理使用 Dart，原生 DLL 与 helper 源码保留 MIT。

[miniz](https://github.com/richgel999/miniz) 3.1.0 来自 CloudRedirect 的 vendored source，用于 helper 的 ZIP 内存解压。版权为 2013–2014 RAD Game Tools and Valve Software、2010–2014 Rich Geldreich and Tenacious Software LLC、2016 Martin Raiber。MIT 文本保留在 `native/cloud760_tool/third_party/miniz/LICENSE` 并随安装分发。

## 7-Zip

[7-Zip](https://www.7-zip.org/download.html) 26.06 Windows x64 的 `7z.exe` 与 `7z.dll` 未修改。Copyright (C) 1999–2026 Igor Pavlov。原许可含 LGPL-2.1 或更高版本、BSD 声明及 unRAR 解压限制。

它作为独立命令行进程解码补丁压缩包。原声明、LGPL、readme 和来源保留在 `native/patch_archive/third_party/7zip`，随工具安装于 `data/tools/7zip`。

## CodeForge 与 Markdown

[CodeForge 9.10.0](https://pub.dev/packages/code_forge/versions/9.10.0)，Copyright (c) 2025 Athul A S，MIT 文本位于 `third_party/code_forge/LICENSE` 并进入 Flutter 许可注册。Lua、内容源与订阅编辑器使用它；源码、资源和 manifest 进入源码包，本地差异见 [PATCHES](third_party/code_forge/PATCHES.md)。

Markdown 来源参考 [flutter_markdown_plus](https://github.com/foresightmobile/flutter_markdown_plus) 与 [dart-lang/markdown](https://github.com/dart-lang/markdown)，BSD 3-Clause。许可通过 Flutter 注册及应用许可页展示，用于发行说明的 GitHub-flavored Markdown 呈现。

## SQLite、SQLCipher 与 OpenSSL

订阅存储使用 [sqlite3](https://pub.dev/packages/sqlite3) 的 Dart 接口，其 MIT 许可由 Flutter 的许可登记包含。原生数据库采用该包提供的 SQLCipher 4 构建，SQLCipher 的 Copyright (c) 2025 ZETETIC LLC 与 BSD 原始声明保留在 `assets/licenses/SQLCipher-BSD.txt`。构建所使用的 OpenSSL 采用 Apache 2.0，原始许可位于 `assets/licenses/OpenSSL-Apache-2.0.txt`。两个原生依赖的许可均在应用许可页展示。

## 游戏联机

联机核心和内置插件的 Rust 依赖声明见 `third_party/meridian/THIRD-PARTY.txt`。Steam 插件通过 steamworks-rs 使用 Valve 的 Steamworks API，随插件提供 Steamworks SDK 运行库 steam_api64.dll。Steam 和 Steamworks 为 Valve Corporation 的商标。

联机 SDK 的虚拟局域网模块使用 [Wintun 0.14.1](https://www.wintun.net/builds/wintun-0.14.1.zip) 的原版 AMD64 动态库。归档 SHA-256 为 `07c256185d6ee3652e09fa55c0b673e2624b565e02c4b9091c79ca7d2f24ef51`。WireGuard LLC 的二进制许可随插件提供，见 [LICENSE.txt](third_party/meridian/crates/sdk/wintun/LICENSE.txt)。

## LocalSend 与 Rust 局域网引擎

[LocalSend](https://github.com/localsend/localsend/tree/c9c3e3fc01fbf96a835838b067a30f51787344bc)，固定修订 `c9c3e3fc01fbf96a835838b067a30f51787344bc`，Copyright 2022–2026 Tien Nam Do，使用 Apache-2.0。原始许可在 `assets/licenses/LocalSend-Apache-2.0.txt`。它提供设备发现、HTTPS 身份、接收确认、文件令牌和取消生命周期参考。协议参考、游戏扩展和实现边界见[上游记录](docs/UPSTREAMS.md)。

独立 `lan_transfer_engine.exe` 使用 Rust 运行时。Copyright (c) The Rust Project Contributors，MIT 与 Apache-2.0 原始许可分别保留在 `assets/licenses/Rust-MIT.txt` 和 `assets/licenses/Rust-Apache-2.0.txt`。依赖由 `native/lan_transfer_engine/Cargo.lock` 锁定，原始版权、许可和 NOTICE 收录在 `assets/licenses/Rust-LAN-Third-Party.txt` 并进入应用许可页。

Tokio 提供异步任务与 I/O，Axum/Reqwest 提供并行 HTTPS 传输，Rustls/ring 处理 TLS，`lz4_flex` 提供可选块压缩和有界解压，SHA1/SHA256 用于 Steam 数据与安装文件校验。依赖许可产物由 `scripts/collect-lan-licenses.py` 从 Cargo 包原始文件生成。

## Inno Setup 中文翻译

来源：[jrsoftware/issrc](https://github.com/jrsoftware/issrc)，文件 `packaging/windows/ChineseSimplified.isl`，原文件署名 Zhenghan Yang (Kira)。用于 Windows 安装程序简体中文信息。

## Steamless、Flutter 与外部数据

Steamless unpacker 使用 CC BY-NC-ND 4.0，不作为 MIT 源码移植或包含。FlSteamLua 不捆绑 Steamless 二进制；独立工具的使用见[上游记录](docs/UPSTREAMS.md)。

Flutter framework、animations 与其他依赖保留各自许可，通过 Flutter 注册和应用许可页展示。项目 GPL 不重新授权游戏封面、Steam artwork 或独立原生工具。分发 GPL 修改须按许可提供对应源码和声明。
