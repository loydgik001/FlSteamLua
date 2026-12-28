# 游戏补丁与离线配置

[English](GAME_PATCHES.en.md)

补丁入口管理在线获取、本地包、游戏部署和恢复；离线补丁入口另行管理 Goldberg 与 Steamless。下载文件、工具安装和游戏修改各有独立生命周期，位置见[数据管理](DATA_MANAGEMENT.md)。

## 下载与安装计划

下载库存区分 catalogue、OnlineFix 和本地来源，记录稳定 `resourceId` 与包含 SHA-256 的内容版本。同一路径导入的新内容可更新同一资源；不同目录的同名文件是不同资源。本地包复制进受管目录，VBS/VNS 作为配置脚本管理，不自动安装或运行。

有明确游戏上下文的下载可绑定游戏，一般浏览需在安装时选择目标。目标包含 AppID、安装目录和已安装 Build；文章名称不是 AppID。OnlineFix 搜索可解析 SteamCMD 名称，但不会覆盖手动查询。

所有来源的补丁在准备阶段先根据已有游戏文件对齐路径，去除匹配成功的外层包装目录，保留实际游戏子目录和包根目录的说明文件。无法确定唯一映射时，按压缩包原结构安装；也可指定 `archiveRoot` 作为解压起点。确认展示目标、对齐后的文件映射、可执行文件选择和已知兼容性。提交使用同一计划，再检查游戏 Build、安装记录、包和受影响文件摘要。

直接安装支持 ZIP（含密码）、TAR、TAR.GZ/TGZ、RAR 和 7z。RAR/7z 使用随应用分发的独立 7-Zip。多卷包和 EXE 安装程序仍可下载、导入和打开所在目录，但不直接部署。

## 分层安装与恢复

`.flsteamlua-patches.json` 保存游戏 Build、安装顺序、资源和部署摘要。首次修改已有文件时保留相邻 `<file>.bak`，后续层不覆盖首次原件；包不能部署到 `.bak` 目标。每层另存已部署字节快照。

移除一层后重放仍有效的最上层快照；最后一层移除后恢复原件并消费对应 `.bak`，或删除未被外部修改的新增文件。恢复不重新打开原下载包，也不依赖包密码。已有安装记录只使用它明确引用的原件快照。

游戏目录操作与明确恢复共享所有权。读取列表不会自动恢复事务；恢复失败会阻止后续写入。写入前持久化 undo journal 和快照，可靠替换安装 manifest 是提交点；此前失败或取消回滚，此后的清理失败保留已提交状态与待恢复日志。

外部修改、游戏 Build 变化和缺失原件会保留相应文件，并报告未完整恢复。缺失一个原件不会阻止其他原件恢复或未修改新增文件删除。官方文件可另行交给 Steam 验证，验证请求与补丁恢复结果分开。

## 已安装包配置

包含 `OnlineFix.ini` 的包提供配置入口，包括本地导入包。编辑保留无关 INI 字段和注释；语言覆盖开关控制相应值是否注释，支持常用语言码和手动输入。库存保留来源链接、说明和密码；下载成功不代表包可安装。

## Goldberg 部署与草稿

### 临时局域网联机

先在「补丁工具 → 离线补丁 → Goldberg 版本」下载 Goldberg。打开游戏详情页或已就绪的联机房间，在「其他启动方式」中选择「Goldberg 局域网联机」。此选项只对本次启动生效，适用于使用 Steam API 且支持相应联机接口的游戏。

应用使用 OnlineFix 兼容预设，按游戏目录中各个 Steam API DLL 的架构临时部署，随后直接运行游戏。启动失败、取消部署或游戏目录内的进程全部退出后，应用还原本次改动的 DLL、AppID 和配置。已有补丁和存档可继续使用。若先退出 FlSteamLua，下次扫描游戏库时会检查未完成的还原，等待游戏退出后再处理。

若其他程序改写了临时文件，应用会跳过冲突文件，并在游戏库中提示。可在数据目录的 `backups/goldberg-lan/<AppID>/launch.json` 查看原件摘要和相对路径。将冲突文件另存并移出原位置后，重新启动游戏即可重试还原。

### 手动部署

Goldberg 与 Steamless 从各自发行历史独立安装，不随应用捆绑。替换工具版本只改工具目录。部署表单可填写游戏目录、AppID、账号、语言和存档路径，并选择 `regular`、`experimental`、`onlineFix` 或 `steamClient` 布局。

服务检查 PE 架构，安装对应 Steam API DLL 或 loader，读取原始接口版本，记录实际 `steam_settings` 位置与文件摘要。`regular` 与 `experimental` 分别在每个实际 Steam API DLL 旁部署配置；`steamClient` 使用根目录 loader 对应的配置。`regular` 是 FlSteamLua 的单人预设，限制 LAN/overlay 类别；这些限制不代表所有上游 regular 二进制都没有 LAN 能力。`onlineFix` 使用 `experimental` 二进制，预设 `disable_lan_only=1`、`disable_networking=0` 和 `offline=0`，默认开启 GBE 实验性覆盖层，供支持 Steam 邀请接口的游戏邀请局域网好友，并允许联机补丁访问外网完成登录。`experimental` 与 `steamClient` 显式写入 `disable_lan_only=0`。

四种 GBE 部署方式每次部署都会按 AppID 读取 `HKCU\Software\Valve\Steam\Apps\<AppID>` 的 `REG_BINARY` 值 `ETicket`，将完整字节编码为 Base64 后写入各实际配置位置的 `steam_settings/configs.user.ini` 中 `[user::general]` 的 `ticket`。注册表值缺失或为空时使用已有 `ticket`，SteamID 采用部署表单所选值。

编辑器中「加密应用票据」行的获取图标打开侧栏，可拖入或选择 TXT／CW 授权文件，也可按当前游戏 AppID 从注册表查找。票据先填入所选配置位置的草稿，点击保存后写入，账号采用当前编辑值。

编辑器默认打开记录中的第一个实际 DLL/loader 配置位置；存在多个活动位置时可在其间切换。每处独立保存，视觉与原文模式共享草稿，打开不会创建缺失文件或部署示例。保存只验证和写入所选位置的改动，保留未编辑注释、未知属性和原类型；离开或切换位置前确认未保存内容。

账号、AppID、语言和头像操作都先进入草稿。账号和头像来自本机 Steam 配置与 avatarcache，语言优先读游戏 `UserConfig.language`。选择头像不改变账号或头像开关；保存处理 PNG/JPEG 竞争格式，并使用同一 `.bak` 事务。

## 资料生成

生成通过应用自己的 Steam CM 与官方 HTTP 获取 AppInfo、成就定义、统计定义、库存定义、控制器 VDF 和图片。在线 schema 不可用时，可读取 AppID 匹配的共享 schema 缓存；不导出玩家统计值、解锁状态或已拥有库存。

本地 manifest 提供已安装 Build、挂载分支和实际安装路径；接口版本只读取所选位置的原始 Steam API `.bak`。各类别独立报告完整、部分、不可用或空结果，不保证全部获取。

生成任务和结果由 TaskCenter 保留，关闭报告不会取消，重新打开不重复获取或合并。现有值和未保存修改优先，缺失定义才合入所选草稿。控制器文本和图片字节也保留在内存，显式保存才与其他配置一起写入。

## 离线恢复与 Steamless

`.flsteamlua-offline-patch.json` 记录受管路径、原存在状态、创建目录和部署元数据，不保存一份原文件内容。首次 `.bak` 在重复部署后仍保留；恢复复制原件、删除受管新增文件和空目录，再移除已消费的备份与 manifest。无关 `.bak` 不作为递归恢复列表。

Steamless 是选择 EXE 后的明确手动操作。选项表单控制 keepbind、keepstub、realign、recalcchecksum 和 exp；取消不保存选项或修改游戏。确认后独立 CLI 以 `--quiet` 和所选开关处理临时副本，校验 `<input>.unpacked.exe` 后通过同一备份事务替换 EXE，与 Goldberg 共用游戏恢复入口。
