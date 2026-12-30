# Changelog

各版本先列出中文说明，再列出英文说明。发布说明取自对应的版本章节。
Each release lists Chinese notes first, followed by English.

## [0.1.50] - 2026-12-31

### 中文

#### 改进

- 联机任务记录插件诊断、连接结束原因和退出码。
- 日志页在多来源记录达到上限时保留各来源的最近记录。

#### 修复

- 数据库源配置不兼容时提供清理配置的选项。
- 修复联机错误在任务面板和日志页中重复或丢失的问题。

### English

#### Improved

- Multiplayer tasks record plugin diagnostics, connection end reasons and exit codes.
- The log page keeps recent records from each source when the shared limit is reached.

#### Fixed

- Offer a configuration cleanup option when database source settings are incompatible.
- Prevent multiplayer errors from being duplicated or lost between task and log views.

## [0.1.49] - 2026-12-30

### 中文

#### 修复

- 修复采用 Windows 换行格式的模板无法创建内容源的问题。

### English

#### Fixed

- Fixed content-source creation from templates using Windows line endings.

## [0.1.48] - 2026-12-30

### 中文

#### 新增

- 数据库源支持自定义更新、查询和 Lua 生成脚本。
- 可从模板创建数据库源和仓库查询源。
- 支持通过 URL 导入内容源脚本。
- 数据库详情显示记录数和最近更新统计。

#### 改进

- 数据库源使用加密索引存储，按需读取密钥。
- 入库和 DLC 管理根据共享内容或独立仓库判断 DLC 是否可添加。
- 应用、内核和插件更新查询可在接口限流时读取发行页。
- GitHub 智能下载在首个可用镜像就绪后开始。

#### 修复

- 修复直连模式仍受系统代理开关影响的问题。
- 修复联机房间在窄窗口或大字体下聊天输入和端口面板被遮挡的问题。

#### 升级说明

- 旧密钥订阅需先备份并移走旧配置，再重新创建数据库源和更新缓存。
- 旧自定义或编辑过的查询源脚本需补充 `// @type query` 声明。

### English

#### Added

- Database sources support custom scripts for updates, queries and Lua generation.
- Create database sources and repository query sources from templates.
- Import content-source scripts from a URL.
- Database details show record counts and statistics from the latest update.

#### Improved

- Database sources use encrypted indexed storage to read keys on demand.
- Library imports and DLC management check shared content and separate depots when deciding whether a DLC can be added.
- Update checks for the app, kernels and plugins can read release pages when the API is rate limited.
- Smart GitHub downloads start as soon as the first working mirror is ready.

#### Fixed

- Fixed direct connections still being affected by the system proxy switch.
- Fixed hidden chat inputs and port panels in multiplayer rooms with narrow windows or large text.

#### Upgrade notes

- Back up and move the old key subscription configuration, then recreate database sources and update their caches.
- Add a `// @type query` declaration to old custom or edited query-source scripts.

## [0.1.47] - 2026-12-29

### 中文

#### 新增

- 可将默认游戏启动方式设为 Steam 启动、Steam 就绪后启动程序或仅启动程序。
- 游戏详情页和联机房间可在「其他启动方式」中选择适合当前游戏版本的启动项。
- 可单次启用 Goldberg 局域网联机，游戏退出后自动还原临时补丁。
- Goldberg 手动部署新增兼容 OnlineFix 的局域网联机预设。
- 「玩家资料」可按联机插件管理账号、昵称和头像。
- 房间成员列表显示直连、中继或经房主转发的连接方式。
- 支持单独或批量测试房间成员的端到端延迟。
- 可从标题栏的联机实况卡片复制邀请码。

#### 改进

- 使用 EasyTier 或 Tailscale 插件 0.2.0 时，可根据邀请码自动选择联机模式。
- EasyTier 的 Scaffolding 兼容房间支持为语音模组等服务共享额外端口。
- 创建和加入房间的任务在房间就绪时完成。
- 游戏详情页优先显示本地安装信息和缓存图片，后台刷新应用资料。
- 联机期间执行 Steam 净化前会提示先退出房间。

#### 修复

- 修复部分带外层目录的补丁包安装到错误位置的问题。
- 修复滚动任务列表时卡片越过面板顶部的问题。

### English

#### Added

- Set the default to launch through Steam, run the game once Steam is ready, or run the game directly.
- Choose launch options for the installed game version from Other launch methods in game details or a multiplayer room.
- Enable Goldberg LAN play for a single launch. The app restores the original files when the game exits.
- Manual Goldberg deployment now offers an OnlineFix-compatible LAN preset.
- Manage accounts, nicknames and avatars for each multiplayer plugin in Player profile.
- The member list shows whether connections are direct, relayed or routed through the host.
- Test end-to-end latency for one room member or everyone at once.
- Copy the invite code from the multiplayer activity card in the title bar.

#### Improved

- With version 0.2.0 of the EasyTier or Tailscale plugin, invite codes automatically select the multiplayer mode.
- EasyTier Scaffolding rooms support extra ports for services such as voice chat mods.
- Tasks for creating or joining a room finish when the room is ready.
- Game details show local installation data and cached artwork while app information refreshes in the background.
- Purify Steam prompts you to leave the active multiplayer room first.

#### Fixed

- Fixed incorrect installation paths for some patches packaged inside an extra folder.
- Fixed task cards scrolling past the top of the panel.

## [0.1.46] - 2026-12-27

### 中文

#### 新增

- 工具页新增游戏联机，内置 Steam 端口共享和虚拟局域网两种模式。
- 支持从游戏库详情创建房间，自动跟踪游戏进程打开的端口。
- 可先创建空房间，再选择共享端口。
- 加入者可逐项批准共享端口，遇到冲突时更改本机端口。
- 支持浏览 Steam 大厅、邀请好友和使用邀请码加入房间。
- 房间支持成员管理、聊天和密码保护。
- 可用游戏海报设置房间背景，自定义本机名片外观。
- 标题栏显示联机状态，可随时返回房间。
- 任务中心支持查看联机日志和取消插件下载。
- 支持从 GitHub 仓库或本地安装 EasyTier、Tailscale 等联机插件。

#### 修复

- 修复横向滑动任务卡片时边缘被裁切的问题。

### English

#### Added

- Added multiplayer to Tools with built-in Steam port sharing and virtual LAN modes.
- Create a room from a game's library page and automatically track ports opened by the game.
- Start an empty room and choose ports to share later.
- Guests can approve ports individually and remap busy local ports.
- Browse Steam lobbies, invite friends or join with an invite code.
- Rooms support member management, chat and password protection.
- Use game artwork as a room background and customize your local nameplate.
- Check connection status and return to the room from the title bar.
- View multiplayer logs and cancel plugin downloads in the task center.
- Install multiplayer plugins such as EasyTier and Tailscale from GitHub or local packages.

#### Fixed

- Fixed clipped edges when swiping task cards horizontally.

## [0.1.45] - 2026-12-18

### 中文

#### 新增

- 游戏库详情支持对照本地版本、Steam 分支和 Depot 清单。
- 游戏库详情增加应用信息页。
- 游戏库详情增加官方素材图库。
- 商店详情支持预告片播放。
- 商店详情增加购买版本与试玩版入口。
- 内容源脚本增加 AES-GCM 解密接口。
- KeySteam 内容源支持新版 `shiki~` 加密 Lua 参数。

#### 改进

- 重新设计游戏库与商店详情的布局和滚动导航。
- 商店详情展示完整官方图文介绍。
- 商店详情补充系统配置、语言和内容评级信息。
- 游戏库 DLC 展示增加分页和已安装标记。

### English

#### Added

- Library game details compare installed builds, Steam branches and depot manifests.
- Added an application information tab to library game details.
- Added an official artwork gallery to library game details.
- Store details support trailer playback.
- Added purchase edition and demo links to store details.
- Added AES-GCM decryption to content-source scripts.
- KeySteam supports the newer `shiki~` encrypted Lua parameters.

#### Improved

- Redesigned layouts and scrolling navigation for library and store details.
- Store details display full official descriptions and illustrations.
- Expanded store details with system requirements, languages and content ratings.
- Library DLC browsing now has pagination and installed-content indicators.

## [0.1.44] - 2026-12-18

### 中文

#### 新增

- Goldberg 部署自动读取本机 ETicket 并写入配置。
- Goldberg 配置编辑器支持从 TXT、CW 文件或注册表导入 ETicket。

#### 改进

- 游戏库支持保存视图、排序、间距、大小、页签和筛选设置。
- 优化游戏库表格加载及分组、布局切换动效。
- 工具中心按功能分组，支持列表和图标网格。
- 游戏专用操作和版本固定集中到游戏库菜单。
- 日志与环境诊断移至“设置 → 其他”。
- 优化任务卡片、内容源和成就列表的交互与动效。

#### 修复

- 修复重复导出延长 ETicket 有效期的问题，统一按提取时间计算 30 分钟有效期。

#### 移除

- 移除 SteamTools 本地云存档污染修复入口。
- 移除独立封面下载工具。

### English

#### Added

- Goldberg deployment automatically reads the local ETicket and writes it to configuration.
- The Goldberg configuration editor imports ETickets from TXT/CW files or the registry.

#### Improved

- Library saves view, sorting, spacing, size, tab and filter settings.
- Improved Library table loading and transitions between groups and layouts.
- Tools are grouped by function with list and icon-grid views.
- Game-specific actions and version pinning are now in Library menus.
- Logs and environment diagnostics moved to Settings → Other.
- Improved interactions and animations in task cards, Content Sources and achievement lists.

#### Fixed

- Fixed repeated exports extending ETicket validity. The 30-minute window now starts at extraction time.

#### Removed

- Removed SteamTools local cloud-save pollution repair.
- Removed the standalone cover-download tool.

## [0.1.43] - 2026-12-18

### 中文

#### 新增

- 局域网传输增加设置面板，可调整设备名称、传输端口、发现端口、组播地址和并行流数量，配置可信设备自动接受，并将性能报告写入任务日志。
- 内核注入设置根据安装包提供的文件显示可选主入口，支持独立启停备用 `xinput1_4.dll`，保留主入口与备用入口各自的选择。

#### 改进

- 局域网传输改用 Rust 引擎和 LocalSend HTTPS 接口，支持并行块传输、暂停续传、多设备独立处理和已验证内容复用；游戏数据仍由独立进程直接处理。
- GitHub 智能下载根据系统代理、VPN 路由和公网区域决定是否探测镜像，并发选择较快来源、复用选择结果，下载失败或持续较慢时重新选择。补充预置镜像及仅用于 raw 文件的 jsDelivr 来源。
- 开源许可证按组件分组、去重和搜索，可分别查看完整许可文本；补齐 Rust 引擎依赖的原始许可证和声明。
- 统一表单错误反馈，云存档、清理和统计页面的空状态融入页面滚动区域，改善长内容与窄窗口下的使用。

#### 修复

- 修复 Goldberg 配置位置与实际 Steam API DLL 不一致的问题。配置按 DLL 所在目录独立部署和编辑，SteamClient 模式使用根目录 loader 配置。
- 修复 Steam Cloud 760 共享配额查询与已安装插件能力不一致的问题，优先读取插件提供的配额，插件不可用或不支持时使用内置管理工具。

#### 升级说明

- 局域网协议已更换，两端需同时升级到本版。旧版未完成传输需要重新发起，首次连接时重新确认设备身份。

### English

#### Added

- Added LAN transfer settings for device name, transfer and discovery ports, multicast address, parallel streams, automatic acceptance of trusted devices, and performance reports in task logs.
- Kernel injection settings now show primary entries supplied by the installed package and allow the backup `xinput1_4.dll` entry to be toggled independently, preserving both selections.

#### Improved

- LAN transfers now use a Rust engine and LocalSend HTTPS endpoints, supporting parallel chunk transfers, pause and resume, independent handling of multiple devices and reuse of verified content. The independent process continues to handle game bytes directly.
- Smart GitHub downloads use system proxy, VPN routes and public-IP region to decide whether to probe mirrors. Candidates are probed concurrently, selections are reused, and failures or persistently slow downloads trigger reselection. Added preset mirrors and a jsDelivr source for raw files.
- Open-source licenses are grouped by component, deduplicated and searchable, with separate views for complete license texts. Added original licenses and notices for the Rust engine dependencies.
- Unified form error feedback and integrated empty states into the scrolling areas of cloud-save, cleanup and statistics pages, improving long content and narrow-window layouts.

#### Fixed

- Fixed Goldberg configuration locations differing from the actual Steam API DLL locations. Configuration is deployed and edited independently beside each DLL; SteamClient mode uses the root loader configuration.
- Fixed Steam Cloud 760 shared-quota queries not following installed plugin capabilities. Queries now prefer the plugin quota interface and use the built-in management tool when the plugin is unavailable or unsupported.

#### Upgrade note

- The LAN protocol has changed; both devices must upgrade to this release. Start unfinished transfers from the previous version again and confirm device identities on the first connection.

## [0.1.42] - 2026-12-18

### 中文

#### 新增

- Steam 兼容签名支持启动检查更新，侧栏显示更新提示并提供更新入口；兼容性页面增加删除签名操作。下载或本地生成后清理同组件的旧 TOML，保留当前版本签名，更新与清理前按需确认关闭 Steam。
- Steam 客户端设置增加“触发 Steam 更新”，在允许客户端更新时关闭 Steam、请求重新检查更新并启动客户端。

#### 改进

- 关闭 Steam 时先请求客户端正常退出，超时后再处理仍运行的进程，改善切换账号、更新和维护操作的退出过程。
- 云存档重定向开关直接保存设置并显示重启生效提示，减少切换时的确认步骤。

#### 修复

- 修复部分 Steam 组件生成本地兼容性 TOML 时，函数入口、调用关系和 IPC 方法索引匹配不准确的问题。识别链式函数片段，按实际 x64 指令与当前接口方法定位，提高签名生成准确性。
- 修复 Steam 版本安装因文件索引元数据或引导程序退出码而误报失败的问题，安装结果以实际版本和文件校验为准。
- 修复仍有本机应用清单但安装未完成的游戏不显示“清理清单”入口的问题，并纳入相关 Depot 清单缓存。

### English

#### Added

- Steam compatibility signatures now support update checks at startup, with notifications and an update entry in the sidebar. The compatibility page also offers signature deletion. Downloads and local generation remove older TOML files for the same component while retaining the current version, and update or deletion operations request confirmation to close Steam when needed.
- Added Trigger Steam Update to Steam client settings. When client updates are allowed, it closes Steam, requests another update check and starts the client.

#### Improved

- Steam shutdown now requests a normal client exit before handling processes that remain after the timeout, improving account switching, updates and maintenance operations.
- The cloud-save redirection switch saves its setting directly and explains that it takes effect after restarting Steam, reducing confirmation steps.

#### Fixed

- Fixed inaccurate function entries, call relationships and IPC method indexes when generating local compatibility TOML for some Steam components. Chained function fragments, actual x64 instructions and current interface methods now guide resolution to improve signature accuracy.
- Fixed Steam version installation reporting failure because of file-index metadata or bootstrap exit codes. The result now follows validation of the installed version and files.
- Fixed the Clear Manifests entry being unavailable for games that still have a local application manifest but have not completed installation, and included their related depot manifest caches.

## [0.1.41] - 2026-12-16

### 中文

#### 新增

- Lua 提取支持输入多个 AppID 排队处理，并为每次提取保存历史记录。可选择本机账号或单独登录提取账号，查看密钥、清单和警告，分享 Lua 或包含全部输出文件的 ZIP，重新提取及批量删除记录与对应文件。
- Denuvo 工单提取增加历史管理，可查看工单并进入授权页面，导出或分享 TXT/CW、重新提取及批量删除。CW 文件显示剩余有效时间，重新导出 CW 时更新文件的有效期。
- 开发构建增加 `build.env` 本机环境配置和可提交的样例，支持指定工具入口及自动查找；提供独立的 Debug/Release 程序构建脚本和完整发布包脚本，无需在项目内创建 Flutter SDK 链接。

#### 改进

- Steam 账号管理支持搜索、网格与列表视图，以及在线或离线切换账号、打开用户数据目录、复制 SteamID 和移除本机登录记录。提取账号的登录会话独立保存，保留默认账号。
- Lua 和 Denuvo 提取任务接入任务中心与实况活动，显示排队、连接、读取、提取和写入阶段，关闭提取页面后继续执行，并可从任务中心取消或重试。

#### 修复

- 修复 Lua 提取下载部分 Steam 公共分支清单失败的问题，按服务器能力选择内容地址与协议，并支持解密包含换行或空白的清单文件名。
- 修复较长任务日志撑出窗口的问题，日志区域限制高度并支持独立滚动。

### English

#### Added

- Lua extraction now accepts multiple AppIDs in a queue and saves a history record for each extraction. Choose a local account or sign in separately for extraction, review keys, manifests and warnings, share the Lua file or a ZIP containing all output files, extract again, and delete records and their files in batches.
- Added history management to Denuvo ticket extraction, with ticket review and access to authorization, TXT/CW export and sharing, repeat extraction, and batch deletion. CW files show their remaining validity, and exporting CW again renews the file's validity period.
- Added local build environment configuration through `build.env` and a versioned example, with explicit tool paths and automatic discovery. Separate scripts build the Debug/Release application or a complete release package without requiring a Flutter SDK link inside the project.

#### Improved

- Steam account management now supports search, grid and list views, online or offline account switching, opening userdata, copying SteamIDs and removing local login records. Extraction sessions are saved separately while preserving the default account.
- Lua and Denuvo extraction tasks now appear in the task center and Live Activities, showing waiting, connecting, reading, extracting and writing stages. Tasks continue after leaving the extraction page and can be cancelled or retried from the task center.

#### Fixed

- Fixed failures downloading some Steam public-branch manifests during Lua extraction. Content addresses and protocols now follow server capabilities, and encrypted manifest filenames accept line breaks and whitespace.
- Fixed long task logs extending beyond the window. The log area now has a height limit and scrolls independently.

## [0.1.40] - 2026-12-16

### 中文

#### 新增

- 游戏库和内容源支持自定义分组，可新建、重命名、删除分组及管理成员。游戏库提供“喜欢”分组入口，并支持将多选游戏批量加入或移出分组。
- 标题栏加入“实况活动”，集中显示 Steam、内核、云插件状态及下载、更新、传输和备份进度。点击胶囊可展开卡片、切换查看活动并取消任务；主题设置可调整展开数量。
- 内置 SteamManifestCache（SAI）内容源，配置 GitHub Personal Access Token 后可获取游戏配置 Lua、Depot 密钥和清单版本。

#### 改进

- 任务中心新增悬浮堆叠卡片样式，已结束任务可横向滑走，进行中任务保持可见；主题设置支持在堆叠卡片和侧边栏之间切换。
- LuaTools 改用网站登录 Cookie 授权，支持按所选清单来源下载 Lua 文本或压缩包，并更新轮换后的登录会话；默认来源调整为 Luie。
- 更新液态玻璃折射、背景采样和镜片动效，分段控件支持拖动切换及弹性反馈。弹窗、侧栏、任务中心和实况卡片共享可调整的背景模糊效果。
- 日志级别筛选显示记录数量，窄窗口使用菜单选择；仪表盘采用波浪任务进度条，数据管理采用比例条呈现容量分布。

#### 升级说明

- 原 LuaTools Bearer Token 授权需要使用网站登录 Cookie 重新授权。
- SAI 来源使用服务的 HTTP 接口，将配置的 GitHub Token 提交给 `smd.1024dream.net`；请仅配置无仓库访问权限的专用令牌。

### English

#### Added

- Added custom groups to Library and Content Sources, with creation, renaming, deletion and membership management. Library provides a Favorites group and supports adding or removing selected games in batches.
- Added Live Activities to the title bar, bringing together Steam, core and cloud-plugin status with download, update, transfer and backup progress. Open the capsule to browse activity cards and cancel tasks; theme settings control how many activities remain expanded.
- Added the built-in SteamManifestCache (SAI) source. Configure a GitHub Personal Access Token to obtain game-configuration Lua, depot keys and manifest IDs.

#### Improved

- Added floating stacked cards to the task center. Finished tasks can be swiped away while running tasks remain visible. Theme settings offer a choice between stacked cards and a sidebar.
- LuaTools now uses the website's login Cookie for authorization, downloads Lua text or archives from the selected provider, and updates rotated login sessions. Luie is now the default provider.
- Updated liquid-glass refraction, backdrop sampling and lens motion. Segmented controls support dragging and elastic feedback. Dialogs, side sheets, the task center and Live Activity cards share configurable backdrop blur.
- Log-level filters now show record counts and use a menu in narrow windows. Dashboard tasks use wavy progress bars, and Data Management uses a proportion bar for storage usage.

#### Upgrade note

- Existing LuaTools Bearer Token users need to authorize again with the website's login Cookie.
- The SAI source uses the service's HTTP API and sends the configured GitHub token to `smd.1024dream.net`. Use a dedicated token without repository access.

## [0.1.39] - 2026-12-12

### 中文

#### 新增

- “Steam 客户端”页面和“内核与插件”面板增加“净化 Steam”。保留游戏、用户数据、账号记录、Lua、内核配置及已配置的云存档目录，清理客户端文件和其它工具残留，按原版本和启用状态恢复已安装的内核与云插件，再允许 Steam 更新并请求重新启动。未受保护的文件直接删除，不创建清理备份。
- 云存档页面增加存档重定向开关，可直接启用或停用重定向；操作前按需确认并关闭 Steam。

#### 改进

- “内核与插件”面板改为网格快捷入口，集中访问 Steam、内核、云插件、存储和净化操作。
- CloudRedirect 更新、回退或外部更换后重新检查存储能力；当前存储不受支持时自动停用重定向并保留配置。存储列表和编辑表单保留不可用配置、显示切换提示，并支持编辑、删除和排序。

#### 修复

- 云插件状态加载失败后显示失败状态，避免一直停留在加载指示，并允许再次刷新。

### English

#### Added

- Added Purify Steam to the Steam client page and Core & plugins panel. It preserves games, user data, account records, Lua scripts, core configuration and configured cloud-save folders, removes client files and other tool remnants, restores installed core and cloud-plugin files with their original versions and enabled states, then allows Steam updates and requests a restart. Unprotected files are deleted without a cleanup backup.
- Added a save-redirection switch to Cloud Saves, allowing redirection to be enabled or disabled directly. The operation requests confirmation and closes Steam when needed.

#### Improved

- Reorganized Core & plugins into a shortcut grid for Steam, the core, the cloud plugin, storage and purification.
- CloudRedirect updates, rollbacks and external replacements now refresh storage capabilities. Unsupported active storage disables redirection while preserving its configuration. Storage lists and forms retain unavailable configurations, explain how to switch providers, and support editing, deletion and reordering.

#### Fixed

- Failed cloud-plugin status loads now show a failure state instead of leaving the loading indicator active, and can be refreshed again.

## [0.1.38] - 2026-12-11

### 中文

#### 新增

- 项目文档补充英文版本，并按使用、开发、上游来源和脚本接口重新整理入口；新增游戏补丁与离线配置的完整说明。

#### 改进

- 重构主要页面工具栏，按功能分组游戏库、成就、云存档、内容源、家庭共享、日志、游戏补丁、商店、Steam 版本、修改器、快捷方式和相关工具操作。搜索与操作组协同工作，点击组内按钮或菜单时保持查询和焦点，窄窗口下自动调整搜索布局。
- 数据管理将清理缓存移入工具栏，并直接显示应用缓存与局域网缓存的合计占用。
- Windows 版升级到包含 ANGLE 并发锁修复的 Flutter SDK，移除临时 Skia 兼容开关并恢复 Impeller，液态玻璃效果恢复完整呈现。
- 调整受限宽度下的操作按钮布局，工单提取和文件转换等页面的标签在按压时保持稳定。

#### 修复

- 改进 Windows 无障碍语义更新。控件、菜单或浮层更换父节点时使用新的原生节点标识，避免旧父子引用进入失效的引擎重挂载路径。

#### 升级说明

- Windows 开发和发布构建现在使用固定版本 Flutter `3.51.0-1.0.pre-702` 与 Dart `3.15.0-235.0.dev`；现有用户数据无需迁移。

### English

#### Added

- Added English counterparts to the project documentation and reorganized the index around usage, development, upstream sources and script interfaces. Added a complete guide for game patches and offline configuration.

#### Improved

- Reorganized toolbar actions into functional groups across Library, Achievements, Cloud Saves, Content Sources, Family Sharing, Logs, Game Patches, Store, Steam Versions, Trainers, Shortcut Icons and related tools. Search now works alongside action groups, retains its query and focus when grouped actions or menus are used, and adapts its layout in narrow windows.
- Moved cache clearing into the Data Management toolbar and now show the combined application and LAN cache size directly.
- Windows now uses a Flutter SDK containing the ANGLE concurrency-lock fix. Removed the temporary Skia switch, restored Impeller, and re-enabled the full liquid-glass effects.
- Stabilized action-button layout at constrained widths so labels in Ticket Extraction, File Conversion and similar pages no longer deform during press feedback.

#### Fixed

- Improved Windows accessibility semantics updates. Controls, menus and overlays that change parents now receive fresh native node identities, avoiding stale parent-child references in the engine's reparent transaction.

#### Upgrade note

- Windows development and release builds now use pinned Flutter `3.51.0-1.0.pre-702` and Dart `3.15.0-235.0.dev`. Existing user data requires no migration.

## [0.1.37] - 2026-12-10

### 中文

#### 修复

- Windows 版临时改用 Skia，避开 Flutter 3.50.2 中 Impeller/ANGLE 的并发 GPU 状态问题，修复冷启动后快速进入游戏补丁页面时可能卡死或闪退的问题。液态玻璃效果会有所降级。

#### 兼容说明

- Skia 是等待新版 Flutter SDK 的临时兼容措施；后续 SDK 包含 ANGLE 并发修复并完成实机验证后再恢复 Impeller。

### English

#### Fixed

- Windows now temporarily uses Skia to avoid the concurrent GPU state issue between Impeller and ANGLE in Flutter 3.50.2. This fixes freezes or crashes when rapidly opening the game patch page after a cold start. Liquid-glass effects are somewhat reduced.

#### Compatibility note

- Skia remains a temporary compatibility measure until a newer Flutter SDK includes the ANGLE concurrency fix and passes real-machine validation. Impeller will be restored afterward.

## [0.1.36] - 2026-12-10

### 中文

#### 改进

- 更新全局界面与控件，统一工具栏、侧栏、按钮、开关、输入框、菜单和弹窗的样式及交互；悬浮侧栏采用紧凑导航。
- 改进页面切换、加载与空状态的动效衔接，子菜单在窗口边缘随展开调整位置，滚动定位提示采用胶囊样式与等宽数字。
- 优化启动顺序，先显示主界面或快速开始，再完成其余服务初始化；玻璃效果在首帧后加载，并优化 Windows 下首次使用时的着色器编译。
- Lua、JavaScript 和配置编辑器采用统一的文本选择菜单与弹出界面，更新记录和开发说明采用统一的 Markdown 排版。
- CloudRedirect 默认使用 Gitee 社区仓库作为插件来源。

#### 修复

- 修复部分已发布云插件不支持能力查询或 Steam Cloud 760 时，状态检查及一键配置失败的问题；不支持的 Steam Cloud 760 步骤会跳过，并保留现有存储设置。

### English

#### Improved

- Updated the application interface with consistent styles and interactions across toolbars, sidebars, buttons, switches, text fields, menus and dialogs. The floating sidebar now uses compact navigation.
- Refined transitions between pages, loading states and empty states. Submenus near window edges adjust their position as they expand, and scroll-position hints use a pill shape with tabular numerals.
- Improved startup sequencing to show the main interface or Quick Start before completing remaining service initialization. Glass effects load after the first frame, with optimized first-use shader compilation on Windows.
- Lua, JavaScript and configuration editors use consistent text-selection menus and popup presentation. Release notes and development guides share the same Markdown styling.
- CloudRedirect now uses the Gitee community repository as its default plugin source.

#### Fixed

- Fixed status checks and automatic setup failing with published cloud plugins that lack capability queries or Steam Cloud 760 support. Unsupported Steam Cloud 760 steps are skipped while preserving existing storage settings.

## [0.1.35] - 2026-12-08

### 中文

#### 改进

- Lua 启停、保存、导入、删除和版本固定仅更新相关游戏，文件监听复用局部核对，减少整库扫描与重复刷新。
- 云存档按游戏和存储目标协调操作，无冲突的游戏可并行处理，已接受的操作在关闭页面后继续完成。
- 最小化或隐藏窗口后进入后台空闲状态，暂停不可见动画、画面捕获和日志刷新，降低状态轮询频率；返回窗口后同步状态。
- 优化封面加载和密钥订阅缓存处理，减少不必要的全尺寸解码、重复读取和中间数据占用。

#### 修复

- 修复家庭共享加载圈铺满页面及保存时反复加载的问题；修复 Lua、Steam 更新控制、普通偏好与外观开关等待文件写入才响应的问题，失败恢复对应状态并保留后续选择。
- 修复内核更新后侧栏更新标记未清除，以及云插件手动检查发现更新后侧栏没有提示的问题；关闭自动检查仍保留手动检查结果。
- 修复云存档切换到另一存储再返回时，仍在读取的结果丢失或加载状态不结束的问题，并减少操作后的重复加载。
- 修复家庭共享、好友状态等配置同时保存时互相覆盖的问题；目录切换或整体存储迁移后，等待中的旧文件提交会核对目标，避免继续写入旧位置。

### English

#### Improved

- Lua toggles, saves, imports, deletions and version pinning update only the affected games. File watching reuses local reconciliation to reduce full-library scans and duplicate refreshes.
- Cloud-save operations coordinate by game and storage target, allowing nonconflicting games to run in parallel. Accepted operations continue after their page closes.
- Minimized or hidden windows enter a background idle state that pauses invisible animations, frame capture and log refreshes, and reduces status polling. State is synchronized when the window returns.
- Optimized cover loading and key-subscription cache processing to reduce unnecessary full-size decoding, repeated reads and intermediate data allocations.

#### Fixed

- Fixed the Family Sharing loading circle expanding across the page and repeated loading during saves. Fixed Lua, Steam update control, preference and appearance switches waiting for disk writes before responding; failed changes restore the corresponding state while preserving later choices.
- Fixed the sidebar update badge remaining after a kernel update, and missing after a manual cloud-plugin check found an update. Manual check results remain available when automatic checks are disabled.
- Fixed pending cloud-storage results being lost or loading not ending after switching to another storage target and returning, and reduced duplicate loading after operations.
- Fixed simultaneous configuration saves, including Family Sharing and friend presence, overwriting each other. Queued file commits recheck their targets after directory changes or storage relocation to avoid writing to the old location.

## [0.1.34] - 2026-12-07

### 中文

#### 新增

- 局域网传输历史支持工具栏批量清除和逐条移除，已结束的多设备发送可按整批清除。记录删除后重启不会恢复，活动和暂停任务、续传暂存、游戏文件及信任设备均保留。
- 密钥订阅更新完成后，任务结果分别显示 Depot 密钥与 App 访问令牌的总数，以及相较上次新增、移除、变更和跳过的条目数量。

#### 改进

- 数据管理使用统一基本路径，应用数据、缓存、下载、备份、日志及工具包可整体迁移，显示实际复制进度并支持取消；迁移后同步更新相关服务、专用内核、快捷方式和已注册的浏览器扩展路径。
- Steam 客户端版本下载按总字节显示进度，计入已校验文件与保留的断点数据；失败或取消后可从任务列表重试，关闭详情页后仍可继续使用该入口。
- Steam 版本管理中的下载、校验、安装、打开目录和删除操作，根据当前任务和本地文件状态显示可用状态，并使用统一的操作反馈。
- Goldberg 配置生成期间显示加载遮罩与退出中断提示，离开页面会取消生成；配置分类切换使用胶囊样式。
- 统一工具栏与侧栏的边缘渐隐和滚动间距，调整家庭共享与任务入口图标，家庭共享选中时显示填充图标。

#### 修复

- 修复部分密钥订阅数据格式不一致或含无效条目时无法更新的问题，统一处理密钥大小写、空白和令牌格式，更新失败时保留原有缓存。
- 修复云存档插件更新完成后侧边栏仍提示更新的问题，安装、卸载或恢复后根据实际安装版本同步更新提示。
- 修复多处折叠分组收起时内容裁剪、列表高度回收和动画衔接异常。

#### 升级说明

- 存储目录改为统一基本路径，不再读取旧版各分类单独设置的路径。原目录中的文件会保留，不会自动合并。

### English

#### Added

- LAN transfer history supports bulk clearing from the toolbar and individual removal. Finished multi-device sends are removed as a batch. Cleared records stay removed after restart, while active and paused transfers, resume data, game files and trusted devices are retained.
- Key subscription updates report depot-key and app-access-token totals, along with added, removed, changed and skipped entries compared with the previous cache.

#### Improved

- Data Management uses one base path for app data, caches, downloads, backups, logs and tool packages. Move them together with copy progress and cancellation, updating related services, the dedicated kernel, shortcuts and registered browser-extension paths.
- Steam client version downloads track total bytes, including verified packages and retained partial downloads. Failed or cancelled downloads can be retried from the task list after closing their details.
- Steam version download, verification, installation, folder-opening and removal actions reflect the current task and local-file state, with consistent operation feedback.
- Goldberg configuration generation shows a loading overlay and warns that leaving the page interrupts generation. Leaving cancels the task, and configuration categories use capsule controls.
- Unified toolbar and side-sheet edge fades and scrolling insets. Updated Family Sharing and Tasks icons, including a filled Family Sharing selection state.

#### Fixed

- Fixed key updates failing when subscription data uses differing formats or contains invalid entries. Keys and tokens are normalized, and failed updates preserve the previous cache.
- Fixed the sidebar continuing to show a cloud-save plugin update after installation. Update notices follow the actual installed version after installation, removal or restoration.
- Corrected clipping, height collapse and transition behavior when closing expandable groups.

#### Upgrade notes

- Storage uses one base path and no longer reads separate per-category paths from earlier versions. Files in the original directories are retained and are not merged automatically.

## [0.1.33] - 2026-12-06

### 中文

#### 改进

- 统一账号选择器显示 Steam 本机缓存的真实头像，账号按钮与选择列表保持一致。
- Goldberg 配置可通过统一账号选择器选取头像，保存后应用到当前配置目录，并支持通过 `.bak` 还原；选择头像不会改动已填写的账号信息。
- Goldberg 配置默认打开游戏根目录，仍可切换到其他实际配置位置并分别保存。
- 本地、OnlineFix 与 V38 补丁安装统一使用相邻 `<文件名>.bak` 保存原件，重复部署保留首次备份，并继续支持分层补丁还原。

#### 修复

- 卸载或还原时遇到原件备份缺失，将保留对应文件并继续处理其余文件，完成后提示未还原内容，避免单个备份缺失中断整个操作。
- 缺少备份时，仅禁用对应文件的还原操作，配置编辑与重新部署仍可使用。
- 修复离线补丁页面打开目录的调用方式。

### English

#### Improved

- The shared account picker now displays real avatars cached by the local Steam client, consistently in the account button and selection list.
- Goldberg configuration can select an avatar through the shared account picker. Saving applies it to the current configuration directory with `.bak` restore support, without changing the configured account identity.
- Goldberg configuration now opens the game root by default, while other actual configuration locations remain independently selectable and editable.
- Local, OnlineFix and V38 patch installation now stores originals beside each file as `<filename>.bak`, preserving the first backup on redeployment and retaining layered patch restoration.

#### Fixed

- Missing original backups no longer abort the entire uninstall or restore operation. The affected files are retained, remaining files are processed, and incomplete restoration is reported afterward.
- A missing backup disables only that file's restore action; configuration editing and redeployment remain available.
- Fixed folder opening from the Offline Patch page.

## [0.1.32] - 2026-12-06

### 中文

#### 新增

- 原 Goldberg 页面重构为“离线补丁”，整合工具下载、基础部署、配置管理、手动脱壳和还原。Goldberg 与 Steamless 可分别从上游 GitHub 历史发布中选择版本安装，切换版本直接更新工具缓存。
- 离线部署支持单机 Steam API、局域网 Steam API 和 SteamClient 注入三种方式，按程序架构匹配文件，并自动填写可取得的游戏、账号和语言信息。
- 新增完整的 Goldberg 配置管理页，直接编辑游戏实际使用的配置目录，支持分类搜索、配置位置切换、可视化与原文编辑、字段说明和格式示例；成就、统计、物品、控制器、排行榜等资料可通过结构化界面编辑。
- 新增一键生成配置信息，获取可用的语言、Depot、分支、DLC、成就与统计定义、物品定义、手柄映射和成就图标，并补充本机安装 Build、明确挂载的分支、应用路径、账号及原始 Steam 接口版本。各类资料分别报告结果，不保证全部获取。
- 新增独立 Steamless 手动脱壳，执行前可配置保留 `.bind`、保留 DOS stub、节重对齐、重算校验和及实验性功能，确认后执行并记住选项。
- 新增 OnlineFix666 联机补丁来源，支持游戏搜索、连续分页、详情与原文说明，以及网盘跳转和提取码复制。

#### 改进

- 配置生成显示当前阶段、百分比、条目处理进度和加载动效；关闭侧栏后任务继续运行，可从任务列表重新查看进度及结果，运行中再次点击生成入口会打开原任务。
- 生成内容先补入当前配置位置的草稿，保留已有配置、注释与未保存修改，点击保存后写入。单机预设中不适用的联机与覆盖层设置保持禁用，原文编辑采用相同限制。
- 离线部署、配置保存和手动脱壳统一使用相邻 `.bak` 备份，保留首次原件；还原时恢复原文件并移除本应用记录的新增文件。
- 480 联机侧栏新增联机语言选择，同时更新 Spacewar 的两处语言配置，退出并重启 Steam 后生效；补充 `-onlinefix -realappid` 的用途说明。
- 统一配置页的圆角分组、渐变边缘、分类选择动效和按需帮助，保存与取消集中到工具栏；完善 JSON、INI 和纯文本编辑，优化窄窗及大字号下的参数标签。

#### 修复

- 修复配置 `-onlinefix` 启动参数后，已安装游戏直接启动 EXE 而绕过 Steam 的问题，改为通过 Steam 启动并传递参数。
- 修复生成任务期间搜索文字与正文筛选不同步，以及关闭生成侧栏后无法回到原进度的问题。
- 保留用户已有的 Steam 接口版本选择，避免生成时追加同一接口的其他版本。

### English

#### Added

- Rebuilt the former Goldberg page as Offline Patch, combining tool downloads, basic deployment, configuration, manual unpacking and restore. Select Goldberg and Steamless versions independently from their upstream GitHub release history; switching versions updates the tool cache directly.
- Offline deployment supports single-player Steam API, LAN Steam API and SteamClient injection, selects binaries for the target architecture, and fills available game, account and language information.
- Added a full Goldberg configuration manager that edits the game's actual configuration directories, with category search, location selection, visual and raw editors, field help and format examples. Structured editors cover achievements, statistics, items, controllers, leaderboards and other definitions.
- Added one-click configuration generation for available languages, depots, branches, DLCs, achievement and statistics definitions, item definitions, controller mappings and achievement icons. It also fills local installation builds, explicitly mounted branches, application paths, account details and original Steam interface versions. Each category reports its own result; complete retrieval is not guaranteed.
- Added independent manual Steamless unpacking, with options to retain `.bind`, retain the DOS stub, realign sections, recalculate the checksum and enable experimental features. Options are saved and execution starts only after confirmation.
- Added the OnlineFix666 patch source with game search, continuous pagination, details, original descriptions, cloud-drive links and extraction-code copying.

#### Improved

- Configuration generation shows its current stage, percentage, item progress and loading animation. Closing the sheet keeps the task running; reopen progress and results from the task list, or reopen the active task from the Generate action.
- Generated content fills the current location's draft while preserving existing configuration, comments and unsaved edits. Files are written on Save. Unsupported LAN and overlay settings remain disabled in the single-player preset, with the same restrictions in raw editing.
- Offline deployment, configuration saves and manual unpacking share adjacent `.bak` backups that preserve the first original. Restore recovers original files and removes additions tracked by the application.
- Added a multiplayer language selector to the Spacewar 480 sheet, updating both language entries after Steam exits; restart Steam to apply it. Clarified the purpose of `-onlinefix -realappid`.
- Refined rounded groups, gradient edges, animated category selection and on-demand help, with Save and Cancel in the toolbar. Improved JSON, INI and plain-text editing, including option labels in narrow windows and at larger text sizes.

#### Fixed

- Fixed installed games with `-onlinefix` launch options starting their EXE directly and bypassing Steam. They now launch through Steam with the configured arguments.
- Fixed search text and filtered content becoming inconsistent during generation, and generation progress becoming inaccessible after closing the sheet.
- Preserve existing Steam interface selections rather than appending another version of the same interface during generation.

## [0.1.31] - 2026-12-05

### 中文

#### 新增

- 已安装的联机补丁包含 OnlineFix.ini 时可直接配置，支持常用语言选择、手动填写，以及保留所选语言的独立启用开关。
- 联机补丁与 V38 配置新增字段翻译按钮，按软件语言显示已知字段和分组；布尔选项使用开关，保存保留原配置格式。
- 本地补丁管理支持一次拖入多个补丁包，并自动绑定当前游戏。
- GitHub 下载新增默认启用的智能模式，每次下载前检测节点可用性并选择下载地址。

#### 改进

- 重新规划首次启动引导，首页设置语言，分步完成基础设置与内核插件初始化；支持一键配置、逐项完成标记和点击已完成步骤返回。
- 更新快速开始插图及进出场动画，修复返回时闪白、切页边缘露色和异步内容引起的布局跳动。
- 内核与云存档插件状态图标可随时打开初始化侧栏，并保留悬浮状态说明；统一设置分组，在工具栏增加常用操作快捷入口。
- 云存档添加配置与连通性检验分开，保存配置无需启动 Steam；点击配置选中目标，编辑与检验移入菜单，切换目标使用居中弹窗。
- 优化日志增量读取、筛选及大量日志下的刷新，调整游戏库卡片布局与长文本换行。
- 整理数据目录管理、好友状态设置和 Steam 原生接口绑定，补充相应回归检查。

#### 修复

- 修复插件能力读取异常导致已配置的云存档插件被误判为未就绪的问题。
- 修复在补丁管理页面拖入归档时被底层 Lua 库接收的问题。

### English

#### Added

- Installed online patches containing OnlineFix.ini can be configured directly, with common language presets, manual entry and an independent override switch that retains the selected language.
- OnlineFix and V38 configuration sheets can display known fields and sections in the app language. Boolean options use switches while preserving their original file encoding.
- Local patch management accepts multiple dropped archives and associates them with the current game.
- Added a default smart mode for GitHub downloads that checks available nodes before each download.

#### Improved

- Redesigned first-run setup with language selection on the first page, guided core and plugin initialization, one-click setup, completion indicators and navigation back to completed steps.
- Updated Quick Start illustrations and transitions, fixing white flashes on backward navigation, exposed page edges and layout shifts during asynchronous loading.
- Core and cloud plugin status icons now open the initialization side sheet in every state while retaining status tooltips. Settings use consistent groups and toolbar shortcuts for common actions.
- Separated cloud storage configuration from connection checks. Saving a configuration no longer requires Steam to be running; clicking selects a target, editing and checks are available in its menu, and switching targets uses a centered dialog.
- Improved incremental log reading, filtering and refresh performance with large logs, and refined library card layout and long-text wrapping.
- Refactored storage management, friend presence settings and native Steam bindings, with focused regression coverage.

#### Fixed

- Fixed plugin capability output causing an already configured cloud plugin to appear unready.
- Fixed patch archives dropped on Patch Manager being handled by the underlying Lua library.

## [0.1.30] - 2026-12-05

### 中文

#### 修复

- 修正首次设置、内核更新和云存档页面的发布回归检查，等待设置保存和面板打开完成，并提前准备测试封面，避免磁盘响应较慢时误报失败。

### English

#### Fixed

- Fixed release regression checks for first-run setup, kernel updates and cloud saves. Checks wait for settings to save and the update sheet to open, and prepare cover fixtures before use, preventing failures caused by slower disk operations.

## [0.1.29] - 2026-12-05

### 中文

#### 新增

- 局域网传输支持一次向多台设备发送同一游戏，共用内容选择，每台接收设备独立确认目标游戏库；最多同时向 4 台设备传输，其余设备自动排队。
- 新增多设备传输详情和批次任务入口，可查看总进度、总网速及各设备结果，支持逐设备控制、批量暂停、继续暂停的设备、取消未完成传输，以及仅重试失败或拒绝的设备。
- 新增可选的 LZ4 传输压缩，默认关闭；开启后仅压缩能有效减少传输量的数据块，其余数据保持原样传输。

#### 改进

- 发送与接收端安装独立处理：接收端收齐并校验文件后，发送任务即可完成；后续等待 Steam 退出和安装由接收端继续执行，发送端可退出应用，接收端安装失败也不会改变已完成的发送结果。
- 优化发送预读、网络读写与接收端校验写盘，减少重复磁盘读取、内存分配和小批次写入开销；多设备共享内容块的读取与压缩结果，等待确认、暂停或失败的设备不阻塞其他设备传输。
- 优化暂存复用和断点扫描，暂存内容经校验已完整时跳过不必要的本地文件扫描；重启后保留批次成员和各设备结果，未完成的发送可分别继续。
- 加快局域网发送准备，只扫描清单、文件结构和大小；传输时自动处理已修改的游戏文件，并按实际内容校验和重传，支持补丁文件及所选附加文件传输。
- 局域网传输优先使用当前已安装的 depot 清单，避免 Lua 中其他版本、平台或共享运行库的引用影响游戏文件识别。
- 游戏库和补丁卸载后的“验证游戏文件”统一交由 Steam 执行，并提供相同的确认与反馈。
- 完善发送完成和等待 Steam 退出的状态提示；发送完成后收起暂停、继续和取消操作，接收端持续显示退出 Steam 后自动安装的说明。

#### 修复

- 修复进度刷新反复触发开始、暂停按钮动画，以及暂停、校验或等待安装时速度曲线继续滚动的问题。
- 修复旧状态消息覆盖较新传输状态、已完成任务回退，以及批次尚未收到全部设备状态就提前显示完成的问题。
- 修正网络速度与传输进度统计：网速按实际发送的数据量更新，区分压缩后的网络流量、接收确认进度与本地文件写入，避免接收端写盘或确认延迟造成网速误判。

#### 版本兼容

- 局域网传输协议升级为 v8，与旧协议版本不互通；发送端和接收端均需更新应用及内置传输引擎。

### English

#### Added

- LAN transfers can send the same game to multiple devices in one operation, sharing the content selection while each recipient confirms its own destination library. Up to four recipients transfer data concurrently; additional recipients queue automatically.
- Added batch details and a shared task entry with overall progress, total network speed and per-device results. Control devices individually, pause active transfers, resume paused devices, cancel unfinished transfers, or retry only failed or rejected devices.
- Added optional LZ4 transfer compression, disabled by default. When enabled, only blocks that benefit from compression are compressed; other blocks are sent unchanged.

#### Improved

- Separated sending from installation on the recipient. Once the recipient has received and verified all files, the send task completes and the sender can exit the application. Waiting for Steam to exit and installing the game continue on the recipient; installation errors do not change a completed send result.
- Improved sender read-ahead, network reads and writes, and verification and disk writes on the recipient, reducing repeated disk reads, memory allocations and small writes. Recipients share prepared block data and compression results; devices awaiting approval, paused or failed do not block other recipients.
- Improved staging reuse and resume scans. Fully verified staging content skips unnecessary local file scans. Batch membership and per-device results survive restarts, and unfinished sends can resume individually.
- Faster LAN send preparation scans manifests, file structure and sizes. Transfers automatically handle modified game files, verify their actual contents and resend when needed, supporting patched files and selected attachments.
- LAN transfers prioritize currently installed depot manifests, preventing references to other versions, platforms or shared runtimes in Lua scripts from affecting game-file selection.
- Game Library and patch-uninstall file validation now use Steam's validation with shared confirmation and feedback.
- Clarified send-completion and Steam-exit notices. Completed sends hide pause, resume and cancel actions, while recipients keep the instruction to exit Steam before automatic installation visible.

#### Fixed

- Fixed progress updates repeatedly triggering play/pause animations and speed charts continuing to scroll while paused, verifying or waiting for installation.
- Fixed older state messages overwriting newer transfer state, completed tasks reverting to an earlier state, and batches appearing complete before all device states arrive.
- Corrected network speed and progress accounting. Network speed follows bytes actually sent, while compressed network traffic, acknowledged progress and local file writes are tracked separately, avoiding misleading speed readings caused by recipient disk-write or acknowledgement delays.

#### Compatibility

- Upgraded the LAN transfer protocol to v8. It cannot communicate with earlier protocol versions; both sender and recipient must update the application and its bundled transfer engine.

## [0.1.28] - 2026-12-04

### 中文

#### 新增

- 日志页新增应用日志捕获开关，并支持导出、分享当前筛选的日志。
- 侧栏新增应用、内核和云存档插件的可用更新入口；侧栏收起时仍显示更新和任务数量。

#### 改进

- 优化局域网传输的数据读写，下载期间校验并写入文件，分别显示网络传输与文件写入进度；发布游戏文件前等待接收端 Steam 退出。
- 局域网接收每次均可确认目标游戏库，信任设备后也保留安装位置确认。
- 补丁管理统一列出各游戏的已安装补丁，安装、配置或卸载后自动刷新列表。
- 内核来源快捷项的默认标识与实际默认仓库保持一致。

#### 修复

- 修复退出应用或传输引擎停止后接收任务残留、等待 Steam 退出时无法取消的问题，并同步仪表盘与任务面板的取消操作。
- 修复引擎关闭时未完成请求无法及时结束，以及 Windows 游戏库路径大小写差异导致重复列表的问题。

### English

#### Added

- Added an application log capture toggle and options to export or share the currently filtered logs.
- Added a sidebar entry for application, kernel and cloud plugin updates, with update and task counts visible when the sidebar is collapsed.

#### Improved

- Improved LAN transfer reads and writes. Downloads verify and write files as data arrives, show separate network and file-writing progress, and wait for Steam on the receiving device to exit before publishing game files.
- Every LAN receive operation now confirms the destination library, including transfers from trusted devices.
- Patch Manager lists installed patches across games and refreshes after installation, configuration or removal.
- The default marker on kernel repository shortcuts now matches the actual default repository.

#### Fixed

- Fixed receive tasks remaining active after application or engine shutdown, cancellation while waiting for Steam to exit, and cancellation from the dashboard and task panel.
- Fixed outstanding requests not settling promptly when the engine closes and duplicate Windows library entries caused by differences in path casing.

## [0.1.27] - 2026-12-04

### 中文

#### 新增

- 新增家庭共享管理页，可搜索、排序并维护共享游戏名单；需要 OpenSteamTool 1.5.8 或更高版本。
- CloudRedirect 新增成就同步格式选择，可使用 JSON 或二进制格式上传。
- 在线补丁来源会按所选游戏名称预填搜索；内置 7-Zip 支持 RAR/7z 归档，可下载后直接安装，并在安装前自动匹配游戏文件路径、预览变更。

#### 改进

- Cloud 760 管理页可独立于插件能力使用，并由应用工作进程管理辅助进程；下载会处理 Steam 单文件传输封装，同时保持 ZIP 存档内容不变。
- 库页面的元数据警告改为工具栏通知，并可单独重试失败的请求。
- 修正 Heybox 游戏信息请求参数，并针对业务失败响应提供明确提示。
- 工具栏搜索可与外部查询状态同步，支持初始化、更新和清除搜索内容。

### English

#### Added

- Added a Family Sharing page to search, sort, and maintain the shared game list. OpenSteamTool 1.5.8 or later is required.
- Added a JSON or binary upload format setting for CloudRedirect achievement sync.
- Online patch search is prefilled with the selected game's name. The bundled 7-Zip runtime supports RAR and 7z archives for direct download and installation, with automatic game-file path matching and a change preview beforehand.

#### Improved

- The Cloud 760 management page now works independently of plugin capabilities and manages its helper process through the application worker. Downloads handle Steam's single-file transfer wrapper while leaving ZIP archives unchanged.
- Moved library metadata warnings to a toolbar notice, with an option to retry failed requests individually.
- Corrected Heybox game metadata request parameters and clarified errors returned for unsuccessful responses.
- Toolbar search now stays in sync with external query state and supports initialization, updates and clearing.

## [0.1.26] - 2026-12-03

### 中文

#### 新增

- 新增 Steam 商店扩展接入与管理页，可从游戏商品页发送 AppID 并打开应用内导入预览；提供 Steam、Chrome 和 Edge 的部署准备与操作指引。
- 新增记住上次打开页面和保存仪表盘面板显示设置。

#### 改进

- 改进 Cloud 760 云端管理，使用服务器文件清单和共享配额；上传后检查服务端提交结果，下载时校验内容，删除请求绑定当前账号并在服务器确认后更新列表和配额。
- 调整多个窗口、表单、对话框、侧栏和滚动区域的布局与交互，提升不同窗口尺寸和显示缩放下的使用体验。
- 优化 Steam 商店、局域网传输、游戏选择和 Lua 结构预览等页面的显示与交互。

#### 修复

- 修复商店封面在非整数显示缩放下的边缘渐隐问题。
- 修复自定义 Steam 状态启停时的在线状态同步问题。

### English

#### Added

- Added Steam Store extension integration and a management page to send an AppID from a game page to FlSteamLua and open an in-app import preview, with setup guidance for Steam, Chrome, and Edge.
- Added options to reopen the last selected page and preserve dashboard panel visibility.

#### Improved

- Improved Cloud 760 management with server inventory and shared quota. Uploads check the server commit result, downloads verify file contents, and deletions are bound to the current account and reflected after server confirmation.
- Refined layouts and interactions across windows, forms, dialogs, side sheets, and scrolling areas for different window sizes and display scales.
- Improved display and interactions in the Steam Store, LAN transfer, game selection, and Lua structure preview.

#### Fixed

- Fixed the Steam Store cover fade at non-integer display scales.
- Fixed online status synchronization when starting or stopping a custom Steam status.

## [0.1.25] - 2026-12-02

### 中文

#### 修复

- 修复 Windows 路径别名被误判为符号链接，导致云缓存重置和内核备份恢复失败的问题。
- 增加路径别名与真实链接的回归覆盖，并修正快捷方式图标测试对规范路径的比较。

### English

#### Fixed

- Fixed Windows path aliases being mistaken for symbolic links, which could block cloud cache resets and kernel backup recovery.
- Added regression coverage for path aliases and real links, and corrected the shortcut icon test to compare canonical paths.

## [0.1.24] - 2026-12-02

### 中文

#### 改进

- 统一应用页面、滚动区域和操作菜单的布局细节，优化不同窗口尺寸下的使用体验。
- 重设计项目介绍网站，调整功能说明、发行版入口和页面交互。
- 更新项目文档、应用内项目信息和发布渠道说明。

#### 修复

- 调整悬浮菜单滚动条与菜单内容的间距，避免滚动条挤压菜单项。
- 修复多处页面、搜索、编辑与滚动布局中的显示和交互问题。

### English

#### Improved

- Refined page, scrolling and action-menu layouts across the application, including different window sizes.
- Redesigned the project website and updated its feature overview, release links and interactions.
- Updated project documentation, in-app project details and release channel information.

#### Fixed

- Adjusted spacing between floating-menu scrollbars and menu content to prevent menu items from being crowded.
- Fixed display and interaction issues across several pages, search and editing flows, and scrolling layouts.

## [0.1.23] - 2026-12-01

### 中文

#### 新增

- 扩展内置内容来源与本地文件转换能力，支持批量处理和可选输出策略。
- 编辑器补充开发说明，桌面端新增便捷主题切换与预览。

#### 改进

- 优化内容导入预览、游戏相关信息展示、文件转换流程和代码编辑体验。
- 调整游戏库操作菜单与页面布局，提升不同窗口尺寸下的可读性。

#### 修复

- 修复编辑、搜索、菜单和滚动布局中的交互与显示问题。

### English

#### Added

- Expanded built-in content sources and local file conversion, including batch processing and optional output handling.
- Added editor guidance and convenient desktop theme controls with previews.

#### Improved

- Improved import previews, game-related information, file conversion flows and code editing.
- Refined library actions and page layouts for clearer use at different window sizes.

#### Fixed

- Fixed interaction and display issues in editing, search, menus and scrolling layouts.

## [0.1.22] - 2026-12-01

### 中文

#### 新增

- 游戏库和游戏详情菜单新增 Lua DLC 管理，可并排查看当前 Lua 与官方商店、订阅或 Lua 内容源提供的候选 DLC，并补充订阅来源中的可用密钥。
- 入库预览新增 Lua 结构、Lua 原文、清单缓存和待写入文件页面，可对照 Steam 商店 DLC 列表查看 Lua 中的游戏与 DLC，并选择要包含的 DLC。
- Steam 商店和游戏详情页标记 DLC；从商店或 DLC 详情尝试入库时会提示并打开主体游戏。

#### 改进

- 入库时跳过内容相同的文件，显示文件冲突，并在写入失败后恢复原文件；只有 Lua 内容发生变化时才请求 Steam 验证。
- 优化 DLC 列表的排列和滚动效果、表单分页浏览、按钮悬停反馈及日志筛选布局。

### English

#### Added

- Added Lua DLC management to the library and game-detail menus. It shows the current Lua beside DLC candidates from the Steam store, subscriptions or Lua content sources, and can find available keys from a subscription.
- Added import-preview pages for Lua structure, raw Lua, manifest cache and pending files. The structure view compares Lua entries with the Steam store DLC list and lets users choose which DLC to include.
- The Steam store and game-detail page now identify DLC. Trying to add a DLC from the store or its detail page explains that the base game is required and opens that game.

#### Improved

- Import skips identical files, reports conflicts and restores original files after a failed write. Steam validation runs only when Lua content changes.
- Improved DLC list ordering and scrolling, paged form navigation, button hover feedback and log-filter layout.

## [0.1.21] - 2026-11-29

### 中文

#### 新增

- 内置“听雨的蛙云清单”内容源，通过浏览器完成网站的 Steam 登录和授权后下载 Lua；授权会话加密保存，关闭授权页或超时会停止等待。
- 清单监听支持选择已启用的清单文件内容源，保留默认请求码与 Steam CDN 下载方式。选择器位于状态卡片右侧，可跳转内容源配置；监听期间锁定选择。

#### 修复与改进

- ManifestHub2 使用统一 API Key 授权表单，支持跳转网站获取密钥、校验和退出授权；不再要求在来源配置中手填 Depot 和清单 ID。无效或过期密钥会清除授权状态。
- 升级后，原 ManifestHub2 配置中的 API Key 需要在新的授权表单中重新粘贴并验证。
- 分别选择 Lua 来源和清单来源时，将 Lua 中的固定清单传给清单来源，保留完整版本号；ManifestHub2 在 Lua 缺少清单信息时查询公开游戏元数据。
- 清单监听按 Steam 日志指定的 Depot 和版本获取文件，只校验并保存匹配目标；版本不存在时明确报错。停止监听会取消其活动下载并清除队列，重启监听不再沿用上一轮的读取结果。
- 内容源授权支持网站回调和 API Key 两种交互，完善取消、重新授权失败状态及授权输入脱敏。
- 日志页直接显示来源和级别筛选，空间不足的选项移入顶栏菜单，改善窄窗口与大字号布局。
- 修复仪表盘 Steam 操作区对齐，以及卡片标题压缩圆形工具按钮和图标的问题；清单监听记录数移到日志标题栏，与清空操作并列。

### English

#### Added

- Added the built-in Tingyu Cloud Lua source with browser-based website Steam sign-in and authorization. Sessions use encrypted storage, and closing the form or reaching the timeout stops waiting.
- The manifest monitor can use enabled manifest-file content sources alongside its default request-code and Steam CDN route. The selector sits in the status card, links to source configuration and is locked while monitoring.

#### Fixed and improved

- ManifestHub2 now uses the shared API-key authorization form with a website link, validation and sign-out. Depot and manifest IDs are no longer persistent configuration fields. Rejected or expired keys clear the authorization state.
- After upgrading, paste and validate the API key from the previous ManifestHub2 configuration in the new authorization form.
- When Lua and manifests use different sources, the resolver passes the Lua's exact manifest pins to the manifest source without losing version precision. ManifestHub2 queries public game metadata when the Lua contains no pins.
- Monitoring fetches the depot/version requested in Steam's log, validates and saves only the matching file, and reports unavailable versions. Stopping cancels the active monitor download and queue; restarting discards reads from the previous session.
- Shared content-source authorization supports browser callbacks and API keys, with improved cancellation, failed reauthorization status and sensitive-input redaction.
- Log source and level filters are directly visible, with excess options moved into the toolbar menu for narrow windows and enlarged text.
- Fixed Steam-control alignment on the dashboard and circular toolbar buttons being compressed by card headers. The monitor's record count now sits beside the clear action in the log header.

## [0.1.20] - 2026-11-29

### 中文

#### 新增

- 游戏库右键菜单新增“清除票据”。确认页列出当前游戏的注册表票据及 Lua 票据语句，清理前创建加密备份，完成后可进入现有恢复页面；没有可清理内容时不创建备份。
- 新增通用 Steam 账号选择器，供离线成就、云存档及云存档统计使用。离线成就可在游戏列表和编辑页切换账号，切换前确认未保存修改，并向所选账号保存。
- AppID 输入增加本地游戏选择入口，合并 Lua 库和本地已安装游戏，支持按名称或 AppID 搜索，保留手动填写。覆盖内容获取、文件转换、Lua/票据提取、自定义状态、修改器绑定、DLC 分析及 GBE 配置。
- 工具页新增统一日志页面，查看应用、内核和云存档插件日志，支持搜索、来源与级别筛选、排序、调整列宽、暂停或跟随、详情及复制。清空仅清除当前视图，后续日志继续显示。

#### 修复与改进

- 修复 Lua 库“打开 Lua 目录”的位置，补充 SteamDB、票据注册表和 Steam 商店快捷入口。
- 仪表盘按内容重新组织概览、客户端控制、最近游戏、任务与工具，改善窗口缩放时的布局；最近游戏排除已展示的主游戏，隐藏面板后自动收拢空位。
- 仪表盘加入云存档插件开关，沿用确认、Steam 状态处理和重启提示；插件缺失时禁用开关，并可进入云存档管理。
- 应用日志接入启动、任务和运行异常，支持日志轮转与敏感字段脱敏。
- DLC 分析手动更换 AppID 时清除原游戏自动填入的 Lua 路径，保留用户明确选择的路径；GBE 配置的 AppID 选择不改变原安装目标。

### English

#### Added

- Added Clear tickets to the library context menu. The confirmation lists only the selected game's registry tickets and Lua ticket statements, creates an encrypted backup before cleanup, and links to the existing recovery page. Empty cleanup does not create a backup.
- Added a shared Steam account picker for offline achievements, cloud saves and cloud statistics. Offline achievement accounts can be changed from both the game browser and editor, with confirmation for unsaved edits and saves targeting the selected account.
- Added a local game picker beside AppID inputs, combining Lua-library and installed games with name/AppID search while retaining manual entry. Integrated it into content retrieval, file conversion, Lua/ticket extraction, custom status, trainer binding, DLC analysis and GBE configuration.
- Added unified application, kernel and cloud-plugin logs under Tools, with search, source/level filters, sorting, resizable columns, pause/follow, details and copying. Clearing removes the current view while subsequent records continue to appear.

#### Fixed and improved

- Fixed the Lua library's Open Lua directory location and added shortcuts to SteamDB, the ticket registry and the Steam store.
- Reorganized the dashboard's overview, client controls, recent games, tasks and tools to improve resizing. Recent games omit the featured game, and hidden panels close their layout gaps.
- Added a cloud-save plugin switch to the dashboard, using the existing confirmation, Steam-state handling and restart feedback. The switch is disabled when the plugin is absent, with navigation to cloud management.
- Connected application logging to startup, tasks and runtime errors, with log rotation and sensitive-field redaction.
- Changing the AppID in DLC analysis clears a Lua path populated for the previous game while preserving explicitly selected paths. The GBE configuration picker retains the original installation target.

## [0.1.19] - 2026-11-28

### 中文

#### 新增

- 成就管理支持离线与在线双模式。离线模式可选择本地账号，修改成就状态、统计值与解锁时间；在线模式保留 Steam 接口编辑和保存后读取确认。
- 顶栏新增 Steam 图标，绿色表示正在运行，红色表示未运行；点击可启动或重启 Steam。
- 工具页新增“空白图标修复”，扫描 Steam 快捷方式、勾选补齐缺失或无效图标，并支持单独刷新 Windows 图标缓存。
- 工具页新增“自定义状态”，支持非 Steam 游戏文本和指定游戏 AppID，提供草稿、连接账号、开始、更新和停止操作。关闭面板后保持状态，退出应用时停止。
- 内置 KeySteam JavaScript 内容源，支持扫码获取验证码、按来源保存授权状态及下载 Lua；内容源配置使用统一授权表单显示二维码、授权有效期和退出授权操作。

#### 修复与改进

- 修复部分游戏成就图片地址；图片按可见行加载并复用现有缓存。
- 离线成就保留未修改的文件内容，区分未知状态与未解锁状态；已有成就缺少时间时不自动填充，并在保存前检测外部文件变化。
- 将 Steam 根目录的 `wsock32.dll` 纳入 KeySteamTool / MoeGhost 高风险残留扫描及内核安装冲突清理。普通与专用目录安装均保留恢复途径，安装失败时恢复原文件。
- 自定义状态遇其他游戏会话占用时撤回本连接的状态，不强制结束其他会话；断线后不自动重新广播。
- 云存档恢复在 Windows 短暂占用目录时进行有限重试；持续占用仍会报错并执行原有回滚。

### English

#### Added

- Achievement management now supports offline and online editing. Offline mode selects a local account and edits achievement states, statistics and unlock times; online mode retains Steam API editing and read-back confirmation.
- Added a Steam title-bar icon: green while running and red while stopped. Click it to start or restart Steam.
- Added Repair blank icons to Tools, with Steam shortcut scanning, selected icon repair and a separate Windows icon-cache refresh action.
- Added Custom status with non-Steam game text or a selected AppID, saved drafts, explicit account connection, start, update and stop actions. Status remains active after the form closes and stops when the application exits.
- Added a built-in KeySteam JavaScript content source with QR verification, per-source authorization and Lua downloads. The shared authorization form shows the QR code, expiry and sign-out action.

#### Fixed and improved

- Fixed achievement image URLs for affected games. Images load for visible rows through the existing cache.
- Offline editing preserves untouched file contents, distinguishes unknown from locked states, avoids inventing missing unlock times and detects external file changes before saving.
- Added Steam-root `wsock32.dll` to KeySteamTool / MoeGhost residual detection and kernel installation conflict cleanup. Both installation modes retain recovery paths and restore original files after a failed installation.
- Custom status revokes this connection's game list when another session occupies the playing slot, without forcefully ending that session. Disconnected status is not automatically restarted.
- Cloud-save restoration briefly retries Windows directory-sharing errors while retaining atomic promotion and rollback for persistent failures.

## [0.1.18] - 2026-11-28

### 中文

#### 新增

- 补丁安装确认支持逐个选择 EXE 是否覆盖，显示当前文件与补丁文件大小；其他文件按操作汇总数量，避免大补丁包铺满确认页。同一补丁包重装时记住保留选择。
- 已安装补丁新增“管理文件”侧栏，支持搜索、检查实际文件状态、单文件恢复安装前状态和重新应用补丁文件。操作前确认具体文件，完成后同步更新安装记录。
- 已安装的本地补丁包可以直接“修复安装”，无需先卸载。

#### 修复与改进

- 同包重装会检查磁盘实际文件，修复被 Steam 验证恢复的文件和缺失文件；保留用户选择与未知外部修改，继续保留已编辑的 V38 配置。安装结果显示实际写入及保留数量。
- 单文件恢复复用已有备份和部署快照，支持补丁叠加时恢复下层文件；文件管理侧栏补齐信息卡片与文件列表间距。
- 内核默认仓库改为 `huanyuejue/OpenSteamTool`。原 Gitee 仓库保留为可选来源，已保存的仓库设置保持原选择。
- 云存档比较直接读取本地缓存文件并按内容摘要和大小比较，排除同步元数据，避免仅时间不同导致误报差异。
- 云存档时间优先使用存档内容或仓库清单记录的时间，避免使用容器目录、同步标记及元数据对象更新时间；刷新详情时同步更新缓存存档时间。

### English

#### Added

- Patch installation previews now offer per-EXE replacement choices and show current and package file sizes. Other files are summarized by operation, and preservation choices are remembered for the same package.
- Installed patches now have a searchable file-management side sheet with actual file-state checks, per-file restoration and patch reapplication. Confirmed changes update the installation record together with the files.
- Installed local packages can be repaired directly without uninstalling first.

#### Fixed and improved

- Reinstalling the same package checks the actual files and repairs missing files or files restored by Steam verification. User preservation choices, unknown external edits and managed V38 configuration edits are retained. Results report actual write and preservation counts.
- Per-file restoration reuses original backups and deployed snapshots, supports underlying patch layers, and keeps restoration records consistent. Added spacing between the file-management information card and file list.
- Changed the default kernel repository to `huanyuejue/OpenSteamTool`. The Gitee source remains available as a shortcut, and saved repository choices are retained.
- Cloud-save comparison reads local cache files and compares content hashes and sizes while excluding synchronization metadata, preventing timestamp-only differences from being reported as content changes.
- Cloud-save dates now use save-content or repository-manifest timestamps instead of container-directory, synchronization-marker or metadata-object modification times. Loading file details also updates the local cache save timestamp.

## [0.1.17] - 2026-11-27

### 中文

#### 新增

- Lua 库已安装游戏的右键菜单新增“验证游戏文件”，确认后请求 Steam 按当前生效清单检查并下载所需文件。
- 拖入 Lua 或压缩包导入、编辑 Lua 保存后，新增或修改生效的清单 ID 会自动请求 Steam 验证。自动验证仅适用于已安装、Lua 已启用且内核已启用的游戏；普通配置、注释、格式修改和解除固定不会触发。
- Lua 游戏右键菜单新增“复制下载指令”，按当前脚本中的有效清单生成 `download_depot` 命令，多个 Depot 分行输出，保留完整清单 ID。没有有效清单时提示并保留原剪贴板内容。
- Steam 客户端设置新增“打开 Steam 控制台”入口，便于手动执行下载指令。

#### 改进

- 连续清单修改按游戏合并验证请求，并为内核热重载预留时间。游戏运行中或内核不可用时跳过自动验证并显示原因。
- Lua 写入结果与验证请求结果分别反馈。验证请求失败不会撤销已经保存或导入的内容，可从右键菜单重试。

#### 使用说明

- 提示“已请求验证”表示请求已交给 Steam；验证和下载进度在 Steam 中查看，不代表版本切换已经完成。验证可能同时下载共享运行库。
- 自动清单识别限于顶层直接填写的 `setManifestid` 调用。通过变量、函数或条件计算清单的脚本可使用右键手动验证。
- “复制下载指令”只复制命令，不会自动执行。

### English

#### Added

- Added Verify game files to the context menu of installed Lua games. After confirmation, Steam checks and downloads files for the currently active manifests.
- Importing Lua files or archives and saving Lua edits now requests Steam verification when a literal manifest target is added or changed. Automatic requests require an installed game, enabled Lua and an enabled kernel; ordinary settings, comments, formatting changes and removed pins do not trigger verification.
- Added Copy download commands to Lua game context menus. It generates one `download_depot` command per effective depot target, preserves full manifest IDs, and leaves the clipboard unchanged when no valid targets are available.
- Added an Open Steam console entry to Steam client settings for running download commands manually.

#### Improved

- Rapid manifest edits are coalesced per game, with time reserved for kernel hot reload. Automatic verification is skipped with an explanation when the game is running or the kernel is unavailable.
- Lua write results and verification request results are reported separately. A failed verification request does not undo a successful save or import; the context menu provides a manual retry.

#### Usage notes

- Verification requested means the request was handed to Steam, not that the version switch has finished. View verification and download progress in Steam; shared runtimes may also be downloaded.
- Automatic detection supports top-level literal `setManifestid` calls. Scripts that calculate targets using variables, functions or conditions can use manual verification.
- Copy download commands only copies text and does not execute the commands.

## [0.1.16] - 2026-11-27

### 中文

#### 新增

- 数据管理新增“操作备份恢复”入口，补齐 Lua 编辑、DLC 修改、导入覆盖、内核残留清理、安装目录覆盖、云存档迁移及云插件的恢复途径；相关页面也可直接查看备份。恢复前展示目标和影响范围，覆盖前保留当前内容，写入失败时回滚。
- 内核操作备份默认保留最近 10 份，可调整数量、查看占用空间、手动清理或删除。失败及中断操作的恢复快照单独保护，避免被自动清理。
- 顶栏分别显示内核和云存档插件状态：缺失为红色，禁用或异常为黄色，正常为绿色；悬浮查看详情并进入对应管理页。
- 已安装的 V38 补丁增加配置侧栏，支持编辑常用配置及一键写入当前 Steam 账号名称和 SteamID；安装确认中也可选择写入账号信息。
- 云存档插件加入自动检查更新任务，可独立设置检查间隔。

#### 改进

- 应用、内核和云插件统一使用更新侧栏，下载操作放在标题栏。应用已是最新版时仅提示；内核和插件仍展示发行说明及“已安装最新版”，并允许重装。
- Steam 版本适配统一管理数据来源、在线下载和本地生成；本地生成直接分析当前 Steam DLL，无需额外 Python 环境。
- 普通设置、Steam 更新开关、账号和离线状态、好友状态、版本锁定及云存储配置不再持续生成低价值备份；已有备份保留。相同云插件 DLL 重装不再重复备份。
- 数据管理单独统计内核操作备份，清理缓存时保留备份数据。

#### 修复

- 修复云端上传和恢复失败时回滚范围过大，以及关闭应用时请求取消妨碍回滚的问题；保留未受本次操作影响的文件。
- 修复云存档单游戏刷新丢失其他游戏缓存条目，以及浏览存储与活动缓存归属混淆的问题。
- 修复自定义 Lua 父子目录中启用、禁用后无法返回原目录的问题。
- 缓存目录迁移拒绝非空目标及互相包含的目录，避免覆盖已有数据。
- 补丁安装前校验 TAR/TGZ 归档及 gzip 完整性，拒绝截断或损坏的文件。

### English

#### Added

- Added an operation-backup recovery entry to Data Management and direct history actions on related pages. Recovery covers Lua edits, DLC changes, import overwrites, kernel cleanup, installation-directory overwrites, cloud-save migration and cloud plugins, with destination previews, pre-restore backups and rollback after write failures.
- Kernel operations now retain the latest 10 backups by default, with configurable retention, storage usage and manual cleanup or deletion. Recovery snapshots from failed or interrupted operations are protected from automatic cleanup.
- Added separate title-bar status icons for the kernel and cloud-save plugin: red for missing, yellow for disabled or abnormal, and green for healthy. Hover for details or open the corresponding management page.
- Installed V38 patches now have a configuration side sheet with current Steam account name and SteamID import. Installation confirmation also offers account-information writing.
- Added automatic cloud-plugin update checks with an independent interval.

#### Improved

- Application, kernel and cloud-plugin updates share a release side sheet with a header download action. An up-to-date application shows a notification; current kernels and plugins still show release details and allow reinstallation.
- Steam compatibility management combines source settings, online downloads and local generation. Local generation analyzes the current Steam DLLs without a separate Python installation.
- Routine settings, Steam update controls, account and offline state, friend presence, version pins and cloud-storage configuration no longer produce low-value historical backups. Existing backups remain available on disk, and reinstalling identical cloud-plugin DLL bytes avoids duplicate backups.
- Data Management reports kernel backup usage separately and preserves these backups during cache cleanup.

#### Fixed

- Fixed overly broad rollback after failed cloud uploads or restores, and request cancellation interfering with rollback during application shutdown. Unaffected files remain intact.
- Fixed per-game cloud refresh dropping other games' cached entries and confusing the browsed storage with the active cache owner.
- Fixed Lua enable/disable operations losing the original directory when custom Lua roots overlap.
- Cache migration now rejects nonempty destinations and overlapping directories to protect existing data.
- Patch installation verifies TAR/TGZ archive and gzip integrity and rejects truncated or corrupt files.

## [0.1.15] - 2026-11-27

### 中文

#### 新增

- 云存档新增 Steam 760 文件管理，可查看共享配额、按游戏浏览和筛选文件、批量删除、按游戏清理及全部清理。以实际安装的 CloudRedirect 接口探测结果决定是否显示入口。
- Steam 760 由 CloudRedirect 作为原生供应商接入，复用常规存档列表、文件详情、备份、导出、删除和恢复流程。FlSteamLua 内置并管理独立的 760 工具进程，插件发行包只需提供 DLL 和校验文件。
- 新增云端统计页面，按账号和游戏查看云端时长、成就及统计，与本地 Steam 成就编辑分别呈现。当前修改版插件也支持将这些元数据保存到 Steam 760；该存储不会修改各游戏官方 Steam 统计。
- 新增 SteamTools 本地存档污染扫描、按游戏分类预览、选择清理、`remotecache.vdf` 修正，以及经过校验的备份和恢复。
- 新增跨存储迁移，可选择源与目标、筛选游戏、预览差异和覆盖冲突，校验复制结果，取消或重试失败项。源数据保留，迁移后由用户显式启用目标存储。
- CloudRedirect 支持切换 GitHub/Gitee 插件更新仓库，提供 Gitee 自维护仓库快捷项。安装前校验 DLL 的 SHA256，记录来源、标签和文件哈希，关闭插件独立自动更新。
- 游戏补丁新增统一入口，管理目录补丁、OnlineFix 和本地导入包，区分已下载文件、待绑定资源与游戏内安装记录。
- 补丁安装支持文件预览、原文件备份、分层部署和卸载恢复；Goldberg 可选择实际 Steam API DLL 位置和架构，并分别管理配置与 DLL 部署。
- 完成的下载任务支持直接打开下载目录或定位输出文件。

#### 改进

- 云存档及新增管理页面统一使用透明渐变工具栏、搜索、状态组件和侧边工作流；插件入口移入工具栏，操作按钮按用途分组。
- 云存档列表使用游戏封面，最近检查时间显示在顶部存储状态区域。返回页面和修改本地设置时复用已有清单及发行查询，手动刷新或切换来源时再请求，减少重复网络访问。
- Google Drive 上传缓冲按供应商分别设置；家庭时长选项直接显示在插件页，并新增本地插件缓存重置和同步诊断信息。
- 下载统一接入任务中心，改进取消、进度、临时文件和完成路径处理；Steam 版本下载保留断点续传与内容校验。
- 快速配置页加入云存档、供应商和插件配置入口，更新步骤展示与进入动画。

#### 修复

- 修复云存储登录过程中取消无效的问题，取消后释放回调监听并停止后续授权和凭据写入。
- 修复空状态引入多余滚动条、错误反馈重复占用页面和内容避让不一致的问题。
- Windows 打开文件夹改为独立启动资源管理器，避免等待 Shell 调用时阻塞应用窗口。
- 修复切换内核安装目录时的部分失败恢复，并在退出专用目录模式时清理对应快捷方式。
- 修复专用 Steam 启动器退出时运行数据未回存，以及部分桥接失败时原文件恢复不完整的问题。

#### 使用说明

- 760 操作需要 Steam 正在运行并已登录；普通单游戏拉取仍要求先退出 Steam。
- 760 删除结果表示原生接口接受操作，不代表已确认远端永久删除。
- 本次未进行真实远端删除或跨机器存档恢复验收。

### English

#### Added

- Added Steam 760 file management with shared quota, game grouping and filtering, selected deletion, per-game cleanup and full cleanup. Entries appear only after probing the installed CloudRedirect interface.
- Integrated Steam 760 as a native CloudRedirect provider, reusing the regular save list, file details, backup, export, deletion and restore workflows. FlSteamLua bundles and manages the independent 760 helper; plugin releases need only the DLL and checksum file.
- Added a cloud statistics page for account/game playtime, achievements and statistics, separate from local Steam achievement editing. The current modified plugin can also store this metadata in Steam 760; this does not update each game's official Steam statistics.
- Added SteamTools local save contamination scanning, grouped previews, selected cleanup, `remotecache.vdf` repair, and verified backup and restoration.
- Added cross-storage migration with source/destination selection, game filtering, difference and overwrite previews, copy verification, cancellation and failed-item retries. Source data remains intact, and activating the destination is an explicit action.
- Added GitHub/Gitee repository selection for CloudRedirect updates, including a shortcut to the maintained Gitee fork. Installation verifies the DLL's SHA256, records its source, tag and digest, and disables the plugin's independent updater.
- Added a unified game patch entry for directory patches, OnlineFix and local imports, with separate records for downloads, unbound resources and in-game installations.
- Added patch file previews, original-file backups, layered deployment and uninstall restoration. Goldberg supports selecting the actual Steam API DLL path and architecture, with configuration and DLL deployment managed separately.
- Completed downloads can open their output directory or reveal the output file.

#### Improved

- Cloud-save management pages now share the transparent gradient toolbar, search, status components and side-sheet workflows. Plugin management moved to the toolbar, with actions split into groups by purpose.
- Save rows use game covers, and the last check time appears in the storage status row. Returning to a page or changing local settings reuses inventory and release queries; manual refresh and source changes request fresh data.
- Google Drive upload buffers are configured per provider. Family playtime options appear directly on the plugin page, alongside local plugin-cache reset and synchronization diagnostics.
- Downloads use the task center consistently, improving cancellation, progress, temporary-file handling and output paths. Steam version downloads retain resumable transfers and content verification.
- Quick setup includes cloud-save, provider and plugin configuration entries, with updated step presentation and entry animation.

#### Fixed

- Fixed cloud-storage login cancellation, releasing callback listeners and preventing further authorization or credential writes after cancellation.
- Fixed unnecessary empty-state scrollbars, duplicate inline error space and inconsistent toolbar insets.
- Opening Windows folders now launches Explorer independently, avoiding UI blocking while waiting for Shell calls.
- Fixed partial-failure recovery when switching kernel installation directories and removed the dedicated shortcut when leaving dedicated-directory mode.
- Fixed runtime data not being copied back after the dedicated Steam launcher exits, and incomplete original-file restoration after some bridge failures.

#### Usage notes

- Steam 760 operations require Steam to be running and signed in; ordinary single-game pulls still require Steam to be closed.
- An accepted 760 deletion reports native API acceptance, not confirmed permanent server deletion.
- Real remote deletion and cross-machine save restoration were not acceptance-tested for this release.

## [0.1.14] - 2026-11-25

### 中文

#### 新增

- 新增安装方式设置，可在 Steam 目录和 `%LOCALAPPDATA%\FlSteamLua\ost` 专用目录之间切换。切换会迁移内核与 CloudRedirect 数据、同步 `diversion.enabled`、保留 Lua 路径和 CloudRedirect 相对路径，并在失败时恢复目标位置原文件。
- 新增专用 Steam 启动器和桌面快捷方式。启动器会挂起 Steam 并注入外置 `OpenSteamTool.dll`，只为本次运行临时桥接公共内核需要读取的 TOML、数据和 CloudRedirect DLL，退出后恢复原文件及 `bin\diversion64.dll`。库页安装、启动游戏和 Steam URI 操作也会先经过该启动器。
- 主页新增 Steam 客户端启动/停止卡片，并将 Lua 库与 Steam 游戏库合并为一张库概览卡片。
- 库页新增批量模式。选择一个或多个条目后，工具栏切换为筛选、全选、清空、启用、禁用、导出和删除操作，搜索与筛选仍可继续使用。
- 网络封面新增持久化磁盘缓存。封面在应用重启后可直接从缓存读取，并优先使用已保存封面地址，避免先显示中文封面再切换成英文封面；商店、游戏库和成就页共用该缓存。

#### 改进

- 当前安装根目录现在统一用于 CloudRedirect、Lua 扫描、DLC 分析、授权 Lua 查找、诊断和备份范围，本地 TOML 也会写入对应配置目录。
- 库页的网格、列表和表格统一增加内容边距；批量模式下隐藏与批量操作无关的卡片按钮和右键菜单，普通工具栏与批量工具栏使用平滑切换动画。
- 删除 Lua 不再创建无意义备份；单条和批量删除确认明确说明只删除 Lua 文件，不会卸载游戏或删除存档。
- 商店搜索防抖从 350 毫秒调整为 800 毫秒，输入变化时会取消旧请求，减少逐字符搜索和旧结果覆盖新结果。
- 成就页为顶部渐变预留空间，封面改用统一网络封面缓存；全局滚动条与内容之间增加间距。
- 确认对话框的普通按钮与强调按钮采用一致尺寸和主题样式，较长操作文本不再挤压或改变按钮高度。

#### 修复

- 修复启动配置错误被固定内联卡片占用页面空间的问题。错误现在通过可关闭、可查看详情的统一反馈显示。
- 修复补丁下载进度不断新增任务详情的问题，进度现在更新同一条任务状态。
- 修复核心配置目标父目录不存在时，临时 TOML 无法写入的问题。

### English

#### Added

- Added an installation mode selector for the Steam directory and the dedicated `%LOCALAPPDATA%\FlSteamLua\ost` directory. Switching migrates kernel files and CloudRedirect data, synchronizes `diversion.enabled`, preserves Lua and relative CloudRedirect paths, and restores conflicting target files after a failure.
- Added a dedicated Steam launcher and desktop shortcut. It starts Steam suspended, injects the external `OpenSteamTool.dll`, and is also used before library install, game launch and Steam URI actions. It temporarily bridges only the TOML, data and CloudRedirect DLL required by the public kernel, then restores the original files and `bin\diversion64.dll` after Steam exits.
- Added a Steam start/stop card to the dashboard and combined the Lua and Steam library metrics into one library overview card.
- Added a library batch mode. Selecting one or more entries replaces the normal toolbar with filter, select-all, clear, enable, disable, export and delete actions while search and filtering remain available.
- Added a persistent network cover cache. Covers survive application restarts and use the stored cover URL first so the UI no longer flashes a Chinese cover before switching to English; the store, game library and achievements reuse the cache.

#### Improved

- The selected installation root now consistently owns CloudRedirect, Lua scanning, DLC analysis, authorization Lua lookup, diagnostics and backup scope, and local TOML output follows the same root.
- Library grid, list and table layouts now use consistent content margins. Batch mode hides unrelated card actions and context menus, while normal and batch toolbars transition smoothly.
- Deleting Lua files no longer creates redundant backups. Single and batch confirmations now state that only Lua files are removed and Steam games and saves remain intact.
- Store search debounce increased from 350 ms to 800 ms; input changes cancel the previous request, reducing per-keystroke requests and stale result updates.
- Achievements reserve space for the top fade, reuse the shared cover cache, and scrollbars now keep additional spacing from page content.
- Confirmation dialogs now give regular and emphasized actions a consistent size and theme, so long labels no longer squeeze or change button height.

#### Fixed

- Fixed startup configuration errors occupying the page through a permanent inline card. Errors now use dismissible feedback with a details dialog.
- Fixed patch downloads creating a new task detail for every progress update. Progress now updates the same task status.
- Fixed temporary TOML writes failing when the target configuration directory does not exist.

## [0.1.13] - 2026-11-14

### 中文

#### 改进

- 应用更新发布侧栏将“下载更新”移到标题栏，并使用独立强调色按钮；更新说明正文不再被下载操作占用。
- “可用更新”保持原有的选择菜单：应用更新打开应用发布侧栏，内核更新打开对应版本的确认弹窗，确认后可直接安装或切换。
- 内核更新不再先跳转到内核管理页或可用内核列表。
- 增加侧栏标题栏操作按钮之间的间距，刷新、导入等多按钮入口更易区分。

#### 修复

- Gitee 内核更新检查优先读取公开 Release 页面，避开匿名 API 的 `403 Rate Limit Exceeded`；页面解析失败时仍保留 API 回退。
- 移除内核管理页底部的内联仓库警告位，失败信息继续通过现有通知反馈显示。

### English

#### Improved

- Moved Download Update into the application release sheet toolbar as an emphasized action, leaving the release notes body free for content.
- Kept the Available Updates selector: application updates open the release sheet, while kernel updates open the matching version confirmation and can be installed directly after confirmation.
- Kernel updates no longer navigate to Kernel Management or the available-kernel list first.
- Increased spacing between actions in side-sheet toolbars so refresh, import and related controls are easier to distinguish.

#### Fixed

- Gitee kernel update checks now read the public release page first, avoiding anonymous API `403 Rate Limit Exceeded` responses while retaining the API as a fallback.
- Removed the inline repository warning slot from Kernel Management; failures continue to use the existing notification feedback.

## [0.1.12] - 2026-11-14

### 中文

#### 新增

- 授权页支持导入和导出 CloudRedirect CW 3.0 加密授权文件，并自动区分 TXT、CW 格式。
- 授权页支持拖入授权文件；Lua 库页面也可直接拖入 TXT、CW 授权文件并打开授权页面。
- 原“授权备份”调整为用户可见的“授权记录”，仅保存游戏、AppID、账号、来源、应用时间和有效期，不保存票据凭据。
- CW 授权信息现在展示授权文件格式、创建时间及有效期；过期授权会明确提示仍需实际启动游戏验证。

#### 改进

- 授权票据写入默认只替换 `AppTicket` 和 `ETicket`，保留当前缓存的 SteamID，避免导入票据时意外改变游戏存档身份。
- 授权确认页集中展示当前 Steam 登录账号、票据所属账号和此游戏缓存的授权身份。
- 身份不一致时可显式选择保留现有身份、同步为票据身份或清除缓存身份，并提示身份变化可能影响按 SteamID 区分的游戏存档。
- 应用授权前会加密备份该 AppID 原有的 `AppTicket`、`ETicket` 和 SteamID；任一写入失败时整组恢复，不只恢复部分凭据。
- 应用前检测目标 Lua 中的旧 `setAppTicket`、`setETicket`，经确认并备份 Lua 后清理，防止核心热加载旧票据。
- 授权页的工具操作集中到二级菜单，“使用授权”保留为右上角独立强调按钮，并在加载和写入期间保持与商店页一致的状态着色。
- CloudRedirect 管理页可识别已安装插件版本与维护支线最新版本，并在有更新时显示独立更新入口。
- CloudRedirect 更新改为按固定版本标签下载并记录版本、SHA-256 和安装时间，不再依赖会移动的 `latest/download` 地址。
- 切换云存储或迁移到其他机器后，失效的旧凭据路径会自动切换为当前用户的 CloudRedirect 凭据路径。
- 开启禁止 Steam 自动更新或强制更新后，`Steam.cfg` 会同步设置为只读；关闭对应选项时恢复正常写入权限。
- 停用内核时同时处理 `dwmapi.dll` 与 `version.dll` 两类注入入口，并清理重复残留文件，避免旧入口继续生效。

#### 修复

- 改进授权票据 AppID 解析，兼容非默认描述符偏移、非对齐位置及需要回退扫描的票据，降低 AppID 识别错误。
- 同步 `huanyuejue/OpenSteamTool` 维护支线至上游 `1.5.5.4` 的改动，本地 OST 合入后构建版本为 `1.5.5.5`。
- OST `1.5.5.5` 包含家庭共享 Lua 入库、SteamStub 退出码 54、家庭库归属显示和 Lua 来源镜像等维护支线修正。
- 保留首次 Depot License 处理完成后再进入 Beta License 回退的修复，避免过早回退导致授权或下载状态异常。

### English

#### Added

- The authorization page can now import and export CloudRedirect CW 3.0 encrypted authorization files and automatically distinguishes TXT and CW formats.
- Authorization files can be dragged into the authorization page; the Lua library can also accept dragged TXT and CW files and open the authorization page directly.
- The former authorization backup module is now a user-facing authorization record containing game metadata, AppID, account, source, applied time and expiry time without storing credential payloads.
- CW authorization details now show the file format, creation time and expiry time, with an explicit warning when the authorization has expired.

#### Improved

- Applying a ticket now replaces only `AppTicket` and `ETicket` by default while preserving the cached SteamID, preventing accidental save-identity changes.
- The confirmation sheet shows the current Steam account, ticket owner and cached authorization identity together for the selected game.
- Identity mismatches can be handled explicitly by preserving the current identity, synchronizing to the ticket owner or clearing the cached identity, with a warning about SteamID-based save folders.
- Before applying, the previous `AppTicket`, `ETicket` and SteamID are encrypted as one backup set and restored together if any write fails.
- Existing `setAppTicket` and `setETicket` statements in the target Lua are detected, previewed and removed after confirmation and backup.
- Authorization tools are grouped in a secondary menu, while Use Authorization remains a separate emphasized toolbar action and retains its selected color during loading and writes.
- CloudRedirect management now detects the installed plugin tag and the latest maintained-branch release, with a dedicated update row when they differ.
- CloudRedirect updates use a pinned release tag and record the version, SHA-256 and installation time instead of relying on a moving `latest/download` URL.
- Missing credential paths left by provider changes or machine migrations now fall back to the current user's CloudRedirect credential location.
- Enabling Steam's update-blocking options now marks `Steam.cfg` read-only and restores writable access when those options are disabled.
- Disabling the kernel now reconciles both `dwmapi.dll` and `version.dll` injection entries and removes stale duplicates that could remain active.

#### Fixed

- Authorization ticket AppID detection now supports descriptor offsets, unaligned values and fallback scanning, reducing incorrect AppID detection.
- Synced the maintained `huanyuejue/OpenSteamTool` branch through upstream `1.5.5.4`; the merged local OST build is now identified as `1.5.5.5`.
- OST `1.5.5.5` includes maintained-branch fixes for family-sharing Lua entry, SteamStub exit code 54, family-library ownership display and Lua source mirrors.
- Preserved the fix that waits for initial Depot License processing before falling back to a Beta License.

## [0.1.11] - 2026-11-13

### 中文

#### 新增

- 网络设置新增代理模式：默认跟随 Windows 系统代理，可手动配置 HTTP/HTTPS 代理地址，也可选择完全直连。
- 商店页新增“直接获取内容”入口：输入 AppID 或 Steam 商店链接自动提取 AppID，不查询 Steam，直接进入入库弹窗。
- 云存档主页显示上次存档时间；侧边栏统一为“仓库 / 插件中转缓存”分组，仓库操作移入卡片右键菜单。
- 云存档清单对比兼容新版 `state.cloudredirect`，修复远端缺少旧清单时对比不可用的问题。
- “插件本地缓存”更名为“插件中转缓存”。

#### 改进

- 游戏文件校验改为后台执行，界面不再卡死；进度按阶段更新并支持取消。
- 优化校验算法：单次扫描目录，按大小快速排除，并发处理需要哈希的文件。
- 商店卡片图片贴合圆角、右侧增加透明渐变，移除卡片内“详细”按钮与顶部数量行。
- 库卡片右键菜单拆分为“Lua / 清单”分组；列表模式增加卡片间距，副标题改为显示安装、版本固定与运行状态。
- 设置页分组调整：首个分组改为“常规”，Lua 目录移到设置首页，“Steam 与游戏文件”更名为“Steam 客户端”，Steam 离线模式归入该页；后台偏好页更名为“后台与启动”。
- 成就列表顶部增加与透明过渡一致的避让空间，避免首项被遮挡。

### English

#### Added

- Added proxy modes to Network settings: follow the Windows system proxy, configure a manual HTTP/HTTPS proxy, or bypass proxies with direct connections.
- Added Direct Content Access to the Store page. Enter an AppID or paste a Steam store link, then open the content import flow without querying Steam.
- Cloud saves now show the last save time on the home page; repositories and the plugin relay cache are grouped in the side sheet with right-click actions.
- Repository comparison supports the new `state.cloudredirect` metadata and no longer fails when the legacy manifest is absent.
- Renamed “Plugin local cache” to “Plugin relay cache”.

#### Improved

- Game file verification now runs off the UI thread with phase-based progress and cooperative cancellation.
- Verification scans the directory once, rejects size mismatches early, and hashes matching files concurrently.
- Store cards align the image with the card corners, add a transparent edge gradient, and remove redundant detail buttons and count rows.
- Library context menus split Lua and manifest actions into separate groups; list mode gains row spacing and more meaningful subtitles.
- Settings now group the first row set as General, move Lua directories to the top-level settings page, rename the Steam page to Steam Client, and move Steam offline mode and background preferences accordingly.
- Achievement lists reserve space for the top fade so the first row is no longer covered.

## [0.1.10] - 2026-11-10

### 中文

#### 新增

- 增加 Gitee 一键发布脚本，支持本地加密保存发布令牌、自动打包提交及附件续传。

#### 修复

- 修复 Hubcap 与 Ryuu 同时返回 Lua 和清单压缩包时，压缩包内第二份 Lua 导致导入失败的问题。
- Lua 来源同时提供清单时锁定同源清单；Lua-only 来源只显示纯清单来源。
- 移除导入页重复的内嵌错误条，统一使用带详情的通知反馈。
- 库页支持按刮削来源获取名称与图片；小黑盒可直接返回名称和图片，仅图片来源使用 Steam 获取名称。
- 打开 Steam 游戏详情不再覆盖已刮削的库名称和图片。

### English

#### Added

- Added a one-command Gitee release script with encrypted local credentials, build and commit orchestration, and resumable attachment uploads.

#### Fixed

- Fixed Hubcap and Ryuu imports failing when a manifest ZIP contained a second Lua configuration alongside the separately requested Lua.
- Manifest selection is locked to a Lua source that also provides manifests; Lua-only sources show manifest-only providers.
- Removed duplicate inline import error banners in favor of the shared notification with details.
- Library metadata now follows the selected scraping source; Heybox supplies names and images directly, while image-only sources use Steam for names.
- Opening Steam game details no longer overwrites scraped library names and images.

## [0.1.9] - 2026-11-09

### 中文

#### 改进

- 应用更新默认使用 Gitee，在关于设置中可切换到 GitHub；Gitee 下载使用原始地址，不经过 GitHub 镜像代理。
- 内核默认来源切换为 Gitee 上自维护的 `LoyDgIk/OpenSteamTool`，支持配置 Gitee 和 GitHub 仓库，并提供社区维护分支和已停更官方仓库的快捷填入入口。
- 内核来源状态会区分仓库版本、社区分支和已归档仓库，避免把当前选中的发行来源误称为官方版本。
- 切换应用更新来源时清除旧来源的更新结果；内核缓存按仓库区分，避免不同来源的同名版本混用。

### English

#### Improved

- Application updates now use Gitee by default, with a GitHub option in About settings. Gitee downloads use their original URLs without GitHub mirror rewriting.
- The default kernel source now uses the maintained `LoyDgIk/OpenSteamTool` repository on Gitee. Both Gitee and GitHub repositories are supported, with shortcuts for the maintained community fork and the archived official repository.
- Kernel source status now distinguishes repository packages, community forks, and archived repositories so the selected release source is not mislabeled as official.
- Switching the application update source clears the previous result. Kernel caches distinguish repositories to prevent mixing identically named versions from different sources.

## [0.1.8] - 2026-11-07

### 中文

#### 新增

- 应用更新和内核更新统一移到后台自动化设置，可分别选择 1 小时、6 小时、1 天或 7 天检测间隔，默认每天一次，并按上次检查时间避免重复启动检测。
- Steam 游戏库增加联机启动入口，可选择 `-onlinefix` 或 `-onlinefix -realappid`。
- 密钥订阅支持用户自定义动态地址 JavaScript，每次更新前执行 `async function download(ctx)` 获取最新地址；SteamToolbox 使用可编辑的内置脚本并自动升级旧配置。

#### 改进

- 库页 Lua / Steam 切换改为 FlClash 标题下拉菜单，内容源使用统一工具图标和右键菜单，取消卡片三点菜单及冗余错误横幅。
- 应用更新包完成校验后自动清理旧安装包，仅保留最新版本。

### English

#### Added

- Moved application and kernel update automation into Background preferences with independent 1-hour, 6-hour, 1-day and 7-day intervals. Checks default to daily and use the persisted last-check time across launches.
- Added online launch options for Steam games using `-onlinefix` or `-onlinefix -realappid`.
- Key subscriptions now support editable JavaScript address resolvers. Each update runs `async function download(ctx)` for fresh URLs; SteamToolbox ships an editable built-in script and upgrades old profiles automatically.

#### Improved

- The library scope uses FlClash's title dropdown, while content sources use shared tool icons and context menus without per-card overflow menus or redundant inline error banners.
- Verified application update downloads prune older installers and retain only the newest package.

## [0.1.7] - 2026-11-06

### 中文

#### 修复

- 内核安装、更新或修复前会根据当前 Steam DLL 指纹自动补齐三份签名文件；远程签名不可用时会尝试本地生成，全部准备成功后才替换内核，避免安装后弹出 Steam 版本不受支持。
- “安装或更新内核”扩展为“安装、更新或修复内核”，已安装同一版本的客户端也可以直接修复缺失签名和冲突环境。
- 内核切换会先备份，再清理旧内核入口、旧 `.disabled`/`.off` 副本以及 SteamTools、TB/BIAO、GreenLuma 等已知不兼容注入文件；安装失败时完整恢复原状。

### English

#### Fixed

- Kernel install, update and repair now prepare all three signature files from the installed Steam DLL fingerprints before touching kernel files. Remote signatures are preferred, local generation is used as fallback, and installation stops if signatures cannot be completed.
- The install/update action now also repairs an already installed version instead of stopping when no newer release is available.
- Kernel switching backs up and removes old entry copies plus known incompatible SteamTools, TB/BIAO and GreenLuma injectors, then restores the complete preimage on failure.

## [0.1.6] - 2026-11-06

### 中文

#### 修复

- 修正从应用内启动更新时，安装器结束应用进程树而把自己一并关闭的问题。现在只结束应用及明确列出的工作进程，保留正在运行的安装器。
- 安装前同时关闭云同步工作进程，避免更新时文件仍被占用；新增隔离的 Windows 父子进程回归测试。

#### 新增

- 关于页整合应用更新检查与完整历史更新日志；版本说明统一在侧栏阅读，不再占用设置页布局。
- App 与内核在自动检查发现新版本时会显示全局提示，并在侧栏提供“可用更新”入口，避免只在首页或设置中才能看见。
- 关于页增加 QQ 反馈群与支持作者入口，主页和库页工具栏提供咖啡图标快捷入口；微信与支付宝支持码在统一侧栏中展示。
- 重新设计应用图标，统一应用、窗口、任务栏、托盘与安装器的品牌资源，并提供适配小尺寸的多分辨率 ICO。
- 发布全新的 [应用介绍页](https://loydgik001.github.io/FlSteamLua/)，包含实际客户端截图、功能说明和响应式布局，由 GitHub Pages 自动部署。

### English

#### Fixed

- Fixed the installer closing itself when an update was launched from the app. Setup now stops only the application and explicitly listed workers, preserving the installer process.
- Added the cloud-sync worker to installation cleanup and a Windows regression test with isolated parent/child processes.

#### Added

- Consolidated app update checks and the complete changelog history into About; release notes now open in side sheets without consuming page layout.
- Automatic checks for the app and kernel now show a global notice and a persistent Available updates entry in the sidebar.
- Added QQ feedback group and author support entries to About, plus coffee shortcut buttons in the Home and Library toolbars with the supplied WeChat and Alipay codes in a shared side sheet.
- Redesigned the app icon across the application, window, taskbar, tray and installer, with multiple ICO resolutions for small sizes.
- Published a new [application website](https://loydgik001.github.io/FlSteamLua/) with actual client screenshots and responsive feature pages, deployed through GitHub Pages.

## [0.1.5] - 2026-11-06

### 中文

#### 新增

- **快速开始引导**：首次进入可选择语言、主题、配色与侧栏样式，再配置 Steam、Lua、内核和内容来源；支持跳过，设置中可再次打开。
- **Lua 多目录**：对接内核 `lua.paths`，固定目录置顶，自定义目录集中在设置中管理；通过排序侧栏调整顺序，第一项作为默认写入目录。
- **Steam 版本库**：提供历史版本目录、在线发现、清单按需获取、安装前校验和备份恢复；版本操作保留独立的自动更新设置。
- **云存档管理**：支持多套存储配置、草稿连接测试、账号筛选与头像、位置详情，以及带备注、固定保留和恢复前快照的备份管理。

#### 改进

- 应用更新日志、在线版本说明和内核安装/切换说明统一渲染 Markdown，支持标题、列表、代码、表格和可点击链接。
- 票据默认仅写入 `AppTicket`、`ETicket`，保留已有授权身份；明确区分登录账号、票据账号和缓存身份，只有用户显式选择时才同步 SteamID。
- 每次应用票据前以 DPAPI 加密备份整组凭据；失败时回滚，支持完整恢复，并在确认后备份、清理 Lua 中可能覆盖新票据的旧语句。
- 游玩时长和最近游玩时间直接读取 Steam 账号记录，客户端停止自行计时；缺失记录与实际零时长分别显示。
- 局域网传输改进差量校验、断点恢复、暂停/取消、接收确认和小文件安装，传输卡片显示实际网络与磁盘进度。
- 完善内容来源配置、清单请求上下文与内核请求码配置，统一设置与工具中的相关入口。

#### 修复

- 修正默认 Lua 路径与核心加载目录不一致、插件开关写入示例配置、云缓存与远端仓库混淆等问题。
- 修正侧栏展开和窗口缩放时隐藏页面重复布局、无关设置触发整窗主题过渡，以及每帧重复查询头像的问题。
- 保留顶部加载条，并消除加载期间正文位移；修正失败提示与条目分组的圆角、间距和文字颜色。
- 修正数据管理占用条宽度和数值对齐、云存档筛选布局、部分对话框和导航交互。

### English

#### Added

- **Quick start** guides first-time users through language, appearance, Steam, Lua, core and content-source setup. It can be skipped and reopened from Settings.
- **Multiple Lua directories** follow the core's `lua.paths`. The fixed directory appears first; custom paths are managed in Settings and reordered in a side sheet, with the first custom path used for new files.
- **Steam version library** adds historical releases, online discovery, on-demand manifests, verified installation and backup recovery while preserving update-control settings.
- **Cloud-save management** adds multiple storage profiles, draft connection tests, account filtering and avatars, location details, and backups with notes, retention pins and pre-restore snapshots.

#### Changed

- Bundled changelogs, application release notes and kernel installation/switch notes render Markdown headings, lists, code, tables and links.
- Ticket application updates `AppTicket` and `ETicket` while preserving the existing authorization identity by default. Login, ticket and cached identities are shown separately; SteamID changes require an explicit choice.
- Ticket operations save complete DPAPI-encrypted credential backups, roll back failures, support full recovery, and back up/remove conflicting Lua ticket calls after confirmation.
- Playtime and last-played dates come directly from Steam account records. The client no longer accumulates its own time and distinguishes missing data from zero minutes.
- LAN transfer improves delta verification, resume, pause/cancel, receiver approval and small-file installation, with actual network and disk progress on transfer cards.
- Content-source configuration, manifest request context and kernel request-code settings are connected consistently across settings and tools.

#### Fixed

- Corrected Lua loading paths, writes to example rather than active plugin configuration, and confusion between cloud caches and remote repositories.
- Removed hidden-page relayout during sidebar/window resizing, unrelated full-window theme transitions and per-frame avatar lookups.
- Kept loading indicators while eliminating content movement, and corrected failure-card grouping, spacing, corners and text colors.
- Corrected storage-usage bars, numeric alignment, cloud-filter layout and several dialog/navigation interactions.

## [0.1.4] - 2026-11-04

### 中文

- 修正游戏管理中的清单缓存清理：覆盖所选游戏各 depot 在所有 Steam 库中的 `depotcache` 和 `steamapps\depotcache`。

### English

#### Fixed

- Game management now clears all manifest files for the selected game's depots
  from every Steam library's `depotcache` and `steamapps\depotcache`.

## [0.1.3] - 2026-11-04

### 中文

- Lua 库卡片显示清单版本固定状态。
- 游戏管理支持清理所选 AppID 下载的清单包，不改动 Steam depotcache 或 Lua 配置。
- 游戏详情不再显示账号拥有状态。

### English

#### Added

- Lua library cards show when a manifest version is pinned.
- Game management can clear downloaded manifest packages for the selected
  AppID without changing Steam depotcache or Lua configuration.

#### Changed

- Game detail pages no longer show account ownership status.

## [0.1.2] - 2026-11-04

### 中文

- Windows 安装器支持简体中文和英文，默认优先显示简体中文。
- 安装器在替换文件前关闭正在运行的应用、工作进程和局域网传输引擎。

### English

#### Changed

- The Windows installer now offers Simplified Chinese and English, with
  Simplified Chinese selected first.
- Setup force-closes a running FlSteamLua application, worker and LAN transfer
  engine before replacing installed files.

## [0.1.1] - 2026-11-04

### 中文

- 应用更新页新增当前版本更新日志。
- DLC 刷新移到工具栏和空状态，移除冗余操作区与 Lua 拥有状态说明。
- 发布验证采用定向测试集；可通过 `build-release.ps1 -FullTests` 执行全套测试。
- 修正 Windows 短路径导致修改器无法停止或解除绑定的问题。
- 更新来源固定为 `LoyDgIk/FlSteamLua`，不再展示多余的仓库设置。

### English

#### Added

- The application update page now displays the current release changelog.

#### Changed

- DLC refresh is available from the top toolbar and the empty state; the
  redundant full-width action area has been removed.
- Release validation now runs a focused high-value test set. Use
  `build-release.ps1 -FullTests` when the complete suite is required.

#### Fixed

- Removed the redundant Lua ownership caption from DLC analysis results.
- Windows short-path aliases no longer prevent a running trainer from stopping
  or its binding from being removed.
- The update source remains fixed to `LoyDgIk/FlSteamLua` without exposing a
  redundant repository row.

## [0.1.0] - 2026-11-04

### 中文

- 首个 Windows Flutter 桌面版本，提供 Steam 库、Lua、成就、云存档、商店和游戏工具。
- 引入基于 FlClash 的共享界面、侧栏、分组列表、搜索、主题和动画。
- 统一订阅、JavaScript、Lua、清单和本地导入的内容来源管理。
- 支持 OpenSteamTool 内核管理、注入入口、备份恢复与残留清理。
- 提供 TLS 局域网传输、差量分块、断点恢复、清单校验和 Steam 库安装。
- 新增票据提取与导入、DPAPI 备份、DLC、校验、补丁、修改器、联机辅助和数据管理。
- GitHub 更新下载增加校验，并接入自动构建发布流程。
- 修正跨库清单查找、加载进度显示和云存档目录打开行为。

### English

#### Added

- Windows Flutter desktop app for Steam libraries, Lua management, achievements,
  cloud saves, store browsing and game tools.
- FlClash-based shared UI framework, side sheets, grouped lists, search,
  transitions and theme controls.
- Unified content-source architecture for subscriptions, JavaScript sources,
  Lua, manifests and local imports.
- Native OpenSteamTool kernel management, package repository, local packages,
  injection entries, snapshots and residual cleanup.
- Go LAN transfer engine with TLS, discovery, delta chunks, resumable staging,
  manifest verification and Steam library installation.
- D encryption authorization tool with ticket extraction, `tickets.txt` import,
  DPAPI backups and explicit registry application.
- DLC management, game file verification, patch tools, trainers, online fixes,
  cloud-save backups and data/cache management.
- Checksum-verified GitHub release updates and this automated release workflow.

#### Changed

- Replaced legacy Material and native dialogs with the shared FlClash-style
  presentation layer.
- All visible strings use generated ARB localization.
- Cloud saves use a single searchable save list while backup history is grouped
  by game in a side sheet.

#### Fixed

- Game verification searches all Steam libraries and falls back to an explicit
  unverified inventory when exact depot manifests are unavailable.
- Indeterminate progress bars show a full track with a moving sweep.
- Cloud-save folders open through a detached Explorer process.
