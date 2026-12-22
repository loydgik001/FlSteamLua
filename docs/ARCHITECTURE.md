# 架构概览

[English](ARCHITECTURE.en.md)

FlSteamLua 是 Windows 10/11 x64 Flutter 桌面应用。Flutter 负责呈现，Dart 服务负责业务、文件、协议与任务；需要隔离的原生接口由独立 worker 或引擎执行。

## 模块与职责

| 位置 | 职责 |
| --- | --- |
| `lib/app` | 应用服务组装、页面导航与桌面入口。 |
| `lib/core` | 设置、路径、任务、下载及资源协调。 |
| `lib/features` | 游戏库、内容源、内核、存档、成就、补丁和工具业务。 |
| `lib/platform/desktop` | Windows 窗口、生命周期、无障碍及原生集成。 |
| `packages/prism_ui`、`packages/flapp_ui` | 通用呈现与应用界面扩展，详见 [UI 架构](UI_ARCHITECTURE.md)。 |
| `native` | Steam bridge、760 helper、局域网引擎、消息宿主等原生组件。 |

## 服务与应用生命周期

`AppServices` 构造共享服务，通过根 Riverpod 容器提供给页面。页面观察服务，不另建下载客户端、安装器或任务所有者。`TaskCenter` 保留进度、取消请求、结果和错误，导航离开后任务仍可从任务中心打开。

`SettingsStore` 串行提交 JSON 设置，文件固定在默认应用目录。`AppPaths` 根据 `storageBasePath` 解析统一数据根目录，各存储分类位于该根目录之下。凭据与秘密缓存通过 Windows DPAPI 持久化。路径与迁移见[数据管理](DATA_MANAGEMENT.md)。

退出时先取消可取消的任务和网络请求，等待已接受的提交及回滚，再释放服务、观察器和原生 worker。存储迁移先排空相关工作，独占复制与路径提交阶段，随后服务在新路径恢复。

## 操作状态与资源协调

设置的目标值表示最新接受的用户选择，确认值表示最近一次成功提交或系统读取。`AsyncSetting` 与 `SettingsController` 分别记录目标、确认及等待/运行/失败状态；较早失败不覆盖较晚目标。外观可立即预览目标值，后台服务继续读取已确认设置。

服务在公共执行入口声明读写资源。`ResourceCoordinator` 一次获取完整集合，冲突按接受顺序排队，无冲突工作可并行。文件资源包含目录层级和 Windows 路径归一化；逻辑资源可标识内核/AppID 或云存储/账号/游戏。通知在资源锁之外发布。

`KernelConfig.edit` 按实际文件路径串行化读取、修改、校验与原子替换。任务进度由 `TaskCenter` 管理，资源决定仍在业务服务；普通设置无需额外任务记录，编辑草稿和确认页面也不持有提交锁。

`DownloadManager` 统一处理 HTTP 下载取消、重定向、大小限制、进度、断点文件和完成时的原子提升。调用方提供目标、摘要检查、解压或安装步骤；`TaskProgress.outputPath` 指向可打开的最终结果。

## 游戏库与内容源

`GameEntry.appId` 是目录主键，Steam 安装、Lua 和授权状态独立。文件存在或导入成功不代表账号拥有游戏。页面持有选择状态，已接受的业务编辑由共享服务持有。

Lua 写入和文件事件按 AppID 局部对账，重命名同时处理两端路径。无变化不替换条目或通知页面；删除最后一份 Lua 后，仍有 Steam 安装记录的游戏保留。完整扫描与局部读取共享结果序列，防止旧结果覆盖新目录。

游玩时间和最近游玩时间读取所选账号的 `userdata/<accountId>/config/localconfig.vdf`。账号根据 `loginusers.vdf` 的最近使用、自动登录及时间信息选择；缺失数据保持未知。进程观察只更新运行状态，按完整 EXE 路径匹配游戏和修改器。

Lua 加载路径以 Steam 根目录 `opensteamtool.toml` 的 `[lua].paths` 为准。首个自定义路径是新导入和 LAN 接收的默认目标；无自定义路径时使用固定目录。内核永久 `config/lua` 与客户端 `Disable` 目录参与识别，排序不会移动已有脚本。

`ContentSourceRegistry` 按 Lua、清单 ID、清单文件能力提供来源。每份导入计划独立选择来源，没有全局活动订阅。来源同时提供 Lua 和清单时，清单来源跟随该 Lua；否则由清单专用来源提供。显式 artifact capability 保留到嵌套压缩包解析，避免清单包中的 Lua 替换请求内容。

`ContentResolver` 校验 artifact、合并固定清单并构造 Lua，不执行 Lua。`ContentImportService` 预览、备份、暂存和事务提交，失败回滚。清单监听与内核 loopback 请求码桥共享 resolver；自定义 HTTP/脚本代理需要客户端运行。脚本接口见[JavaScript 内容源](editor_content_source_zh.md)和[订阅动态地址](editor_subscription_url_zh.md)。

## 原生与外部边界

| 边界 | 执行方式 |
| --- | --- |
| Steam CM、认证、PICS 与 depot 协议 | Dart wire codec 与业务服务。 |
| 成就与票据 | 每 AppID 隔离的 `steam_worker.exe`，named pipe 和 `steam_bridge.dll` C ABI。 |
| JavaScript 内容脚本 | QuickJS isolate；Promise HTTP 和文件提交由 Dart 宿主负责。 |
| WebDAV NTLM/Negotiate | worker isolate 中的 Windows WinHTTP FFI，详见 [WebDAV](WEBDAV_TRANSPORT.md)。 |
| CloudRedirect | 插件在 Steam 内自动同步；显式命令在 `cloud_sync_worker.exe` 中执行。 |
| Steam 760 管理 | 应用 → cloud worker →独立 `cloud760_tool.exe`，不加载插件 DLL。 |
| 局域网传输 | 独立 Rust 引擎拥有发现、TLS、计划、块传输与安装，Dart 使用 JSON-RPC。 |
| 商店导入 | 扩展通过 Native Messaging 调用 `store_native_host.exe`，启动或唤醒应用。 |

绑定生成见[原生绑定](NATIVE_BINDINGS.md)，存档操作见[云存档](CLOUD_SAVES.md)，LAN 协议见[局域网传输](LAN_TRANSFER.md)。

## 存档、备份与票据

云存储 profile 有独立 ID 和 DPAPI 凭据，浏览目标与自动同步目标分开。激活写入插件配置，保存新 profile 不自动激活。普通单游戏拉取要求关闭 Steam，并校验 CLI 完成结果、change number 和下载摘要；失败或取消恢复本地缓存。760 管理则要求 Steam 运行并登录。

备份绑定存储、账号与目标指纹，带文件摘要；恢复先验证完整备份，再备份当前目标并暂存写入。远端回滚失败时保留本地恢复副本。迁移先复制数据再发布游戏元数据，不改变活动存储，也不删除来源。具体入口与保留范围见[操作备份](BACKUP_RECOVERY.md)。

票据应用分别展示当前 Steam 账号、票据所有者与缓存授权身份。默认保留缓存 SteamID，仅显式身份切换修改它。AppTicket、ETicket、SteamID 及原不存在状态保存在 `backups/tickets` 的 DPAPI 快照中。匹配的独立 Lua 票据语句在清理前一起备份；事务失败恢复全部受影响值与文件。恢复同样备份当前内容，且只覆盖仍符合记录的 Lua。

## 游戏补丁

`PatchLibrary` 管理来源、下载库存和不可变包，`PatchingService` 管理游戏绑定计划、分层安装、部署快照与恢复。读取安装列表不执行事务恢复；明确的恢复失败会阻止后续写入。相同资源可更新版本，不同内容与游戏 Build 在预览和提交时重新核对。

Goldberg 部署、游戏配置与 Steamless 手动操作分别由共享服务负责。资料生成只修改草稿，显式保存才写入游戏；首次原件保存在相邻 `.bak`。完整流程、存储与恢复语义集中见[游戏补丁与离线配置](GAME_PATCHES.md)。

## Steam 客户端版本

版本工具从 Valve 官方 manifest 和配置的 Wayback HTTPS 地址获取版本。内置目录提供离线候选，实际 manifest 解析后按架构/Build 去重并保存映射。历史索引缓存 24 小时，成功解析的 manifest 长期缓存；不在启动时扫描网络。

下载保留部分文件并校验 Content-Range、长度、SHA-256 与 PE 架构。安装在临时客户端目录运行 Steam updater，通过 loopback allowlist 提供已验证包，再核对选中 manifest、行式 `.installed` 文件索引及 updater 退出结果。

提升只修改暂存客户端文件和旧安装索引列出的过期路径，排除游戏、userdata、Lua、账号文件与已知内核/插件路径。写入前保存原字节、摘要与不存在状态，失败回滚；手动恢复先备份当前状态。Steam 退出检查在暂存与备份后再次执行，Steam.cfg 与现有更新设置保持原有语义。
