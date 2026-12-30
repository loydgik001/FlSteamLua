# 上游来源与许可

[English](UPSTREAMS.en.md)

FlSteamLua 的界面、Steam 功能、协议与外部工具使用不同来源。本页记录其用途和固定参考，完整版权与许可文本见[第三方声明](../THIRD-PARTY-NOTICES.md)及所列原始文件。

## 界面与字体

[FlClash](https://github.com/concord-net/FlClash) 是界面参考。完整 Prism 包以 FlClash v0.9.5 的子模块为基线，分段控件及玻璃渲染同步自 v0.9.6。通用组件位于 `packages/prism_ui`，应用扩展位于 `packages/flapp_ui`。各组件的固定修订和本地差异见[组件适配](UPSTREAM_COMPONENTS.md)，依赖职责见 [UI 架构](UI_ARCHITECTURE.md)。

改编文件保留 GPL-3.0 原始声明。FlClash 的代理、VPN 和后端业务不属于 FlSteamLua。JetBrains Mono 和 Twemoji Mozilla 字体保持原文件，许可位于 `assets/fonts/JetBrainsMono-OFL.txt` 与 `Twemoji-Mozilla-LICENSE.md`，并在应用许可页登记。

CodeForge 来源为官方 [9.10.0](https://pub.dev/packages/code_forge/versions/9.10.0)，使用 MIT 许可。源码与原始资源位于 `third_party/code_forge`，维护差异见其 [PATCHES](../third_party/code_forge/PATCHES.md)。SDK 配置统一见[Windows 开发与调试](DEBUGGING.md)。

## 功能与内核

| 来源 | 参考与用途 |
| --- | --- |
| [Fluent-Steam-Lua](https://github.com/huanyuejue/Fluent-Steam-Lua) | 基线 `aeec310a536506304bdd16420bbe1601595abad3` 及采用的本地功能修改；Steam 库、Lua、成就、存档和工具行为参考。原 zlib 声明在 `assets/licenses/Fluent-Steam-Lua-zlib.txt`。WPF 应用不作为运行时依赖。 |
| [OpenSteam001/OpenSteamTool](https://github.com/OpenSteam001/OpenSteamTool) | 原官方内核项目，已停止维护。 |
| [huanyuejue/OpenSteamTool](https://github.com/huanyuejue/OpenSteamTool) | 社区维护分支，客户端新配置的默认内核发行来源。 |
| [LoyDgIk/OpenSteamTool](https://gitee.com/LoyDgIk/OpenSteamTool) | FlSteamLua 自维护分支，可在内核设置中选择。 |
| [CloudRedirect](https://github.com/huanyuejue/CloudRedirect) | 同步插件与部分存档维护规则；采用的业务源码基线为 `d00e36704873ac580c18b326eadd5a3a35bacfc1`，MIT 声明在 `assets/licenses/CloudRedirect-MIT.txt`。 |

内核和插件的发行来源各自可配置，与应用更新来源独立。配置与安装流程见[内核管理](KERNEL_MANAGEMENT.md)和[云存档](CLOUD_SAVES.md)。

## 原生接口与协议

订阅数据库使用 [sqlite3](https://pub.dev/packages/sqlite3) 的 Dart 接口和包提供的 SQLCipher 4 原生构建。数据库以索引记录保存来源数据，密钥由 Windows DPAPI 保护。SQLCipher 的 BSD 与 OpenSSL 的 Apache 2.0 原始许可保留在 `assets/licenses` 并在应用中展示，Dart 包的 MIT 许可由 Flutter 登记。

[SteamAchievementManager](https://github.com/gibbed/SteamAchievementManager) 提供成就接口参考，zlib 声明位于 `assets/licenses/SteamAchievementManager-zlib.txt`。[SteamKit2](https://github.com/SteamRE/SteamKit) 提供 Steam 协议与清单表示参考，LGPL-2.1 声明位于 `assets/licenses/SteamKit2-LGPL-2.1.txt`。协议来源与实现边界详见 [Steam protocol sources](../lib/features/steam_protocol/SOURCES.md)，绑定生成见[原生绑定](NATIVE_BINDINGS.md)。

Steam 兼容数据生成参考 [steam-monitor](https://github.com/huanyuejue/steam-monitor/tree/ac09fad0496f351e2752f0b1bdd8bed4157f25aa) 的 PE 索引、字符串锚点、调用关系和 RTTI/vtable 定位。Dart 实现在 isolate 中读取当前 DLL，不依赖 Python。链式 `.pdata` 的 `UNWIND_INFO` 用于回溯主函数入口，签名生成拒绝指向链式片段的 hook。`DepotLicenseGate` 通过 `BuildDepotDependency` 同属片段和 `CheckAppOwnership` 的直接调用关系定位；x64 指令解码区分真实调用与立即数中的相似字节。IPC 按 wrapper 引用的方法名定位当前虚表槽位，并从实际 DWORD 立即数写入读取 `funcHash` 和 `fencepost`。

`native/cloud760_tool` 独立构建 760 管理 helper，不依赖另一个 CloudRedirect checkout。其 MIT 与 miniz 原始许可保留在该目录并随安装分发。Rust 局域网引擎与 LocalSend 参考的原始许可保留在 `assets/licenses`。

## 游戏补丁外部工具

Goldberg 来自 [Detanup01/gbe_fork](https://github.com/Detanup01/gbe_fork)。部署结构和设置参考 `release-2026_09_27` 的发布说明、experimental loader 与 `steam_settings.EXAMPLE`；应用从发行历史按需安装未捆绑的外部包。

资料生成中的 AppInfo 和 controller 数据转换参考 Goldberg 示例及 `SteamAutoCrack.Core/Utils/EMUGameInfo.cs`。配置组织还参考 [SteamToolPlus](https://github.com/Jingluohi/SteamToolPlus) 修订 `47ae73a916cf5f4a51a72e7f7dd6363df81e8ac9`。实际收集、编辑和部署由 Dart 服务实现，不依赖这些应用的进程。

[Steamless](https://github.com/atom0s/Steamless) 的 CLI 参数参考 `Steamless.v3.1.0.5.zip` 与上游 `Steamless.CLI/Program.cs`。CC BY-NC-ND 4.0 条款仍适用；FlSteamLua 不复制或修改 unpacker 源码，而是在明确的 EXE 操作中调用独立安装的原版 CLI。行为及备份说明见[游戏补丁](GAME_PATCHES.md)。

RAR/7z 解码使用独立的官方 7-Zip 命令行包。版本、摘要、LGPL/BSD 声明与 unRAR 限制见 [7-Zip 来源](../native/patch_archive/third_party/7zip/UPSTREAM.md)。

## Steam 客户端版本数据

客户端版本目录的初始事实元数据参考 SteamVault 1.0.0 内嵌目录。应用以 Dart 实现版本查询、缓存和安装，不分发 SteamVault 程序或其捆绑的 Steam 二进制。

包格式以 Valve 官方 `https://media.steampowered.com/client` 清单为准，历史快照来自配置的 Wayback 地址。初始目录只提供候选版本；选择后仍需解析并校验实际架构、Build 和包摘要，目录存在不表示历史文件持续可下载。实现流程见[架构概览](ARCHITECTURE.md)。
