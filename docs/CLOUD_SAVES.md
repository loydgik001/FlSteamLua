# 云存档与插件

[English](CLOUD_SAVES.en.md)

FlSteamLua 管理 CloudRedirect 插件、存储方案、凭据、备份和明确的存档操作。插件在 Steam 进程内负责自动同步，客户端的配置或文件写入结果与实际同步结果分开。

## 存储方案与浏览

存储方案可指向本地文件夹、远端服务或插件提供的 Steam 760 存储。浏览方案与自动同步目标独立；保存新方案不自动激活。激活会更新插件 provider、凭据路径和文件夹同步路径，配置更改通常在 Steam 重启后生效。

存档页按账号和游戏列出所浏览存储的内容，支持搜索、账号筛选、文件详情、备份、导出、删除和恢复。未变更的方案复用当前会话列表，手动刷新重新查询；远端读取失败保留原结果。游戏详情按需加载文件清单，插件中转缓存与存储副本分别显示，维护菜单也可查看仅存在缓存的游戏。

插件报告存储布局和运行条件。仓库布局支持清单拉取与存储迁移，原生文件布局使用相应文件操作；浏览或删除不能被解释为游戏已成功加载存档。

## 插件来源与安装

新配置默认使用 Gitee `LoyDgIk/CloudRedirect`，也可选择上游 GitHub `huanyuejue/CloudRedirect` 或自定义 GitHub/Gitee 仓库。已有来源设置保持不变。发行必须包含 `cloud_redirect.dll` 与同名 `.sha256`；替换前校验摘要，记录来源、tag、路径与 SHA-256，并保留原 DLL。

缓存身份包含来源、版本和摘要，不把不同仓库的同名 tag 当成同一文件。客户端设置 `auto_update_dll:false`，由所选来源管理更新。插件路径来自活动内核 `[cloud].library`，支持相对内核目录或绝对路径。

原生命令通过 `cloud_sync_worker.exe` 执行，结果写入独立文件。工作者使用显式配置目录 `CLOUDREDIRECT_CONFIG_DIR`；默认配置位于 `%APPDATA%/CloudRedirect`。Flutter 不把 hook DLL 加载进自己的进程。

## 单游戏拉取与备份

普通仓库存档拉取要求关闭 Steam。客户端备份本地缓存，检查 CLI 完成结果、持久化 change number 和文件摘要；失败或取消恢复缓存。此结果表示插件/cache 操作完成，不保证游戏存档语义有效。

备份带存储、账号、位置和目标身份，恢复前校验全部文件。覆盖前另存当前目标，失败回滚；远端不可用导致回滚失败时保留完整本地恢复副本。保留清理按游戏数量或大小预览，固定的备份不自动清除。其他恢复入口见[操作备份](BACKUP_RECOVERY.md)。

## 独立 Steam 760 文件管理

应用安装包自带 `cloud_sync_worker.exe` 和独立 `cloud760_tool.exe`，管理链路为应用 → worker → helper。管理页不要求安装 CloudRedirect，也不加载插件 DLL。helper 使用 AppID 760，检查已登录的 Steam 账号；Steam 必须保持运行。

文件按准确的 `st/<AppID>/` 前缀分组，其他路径单列，支持搜索、文件详情、共享配额、筛选选择、逐游戏及全部清理。共享配额优先由已安装插件通过 `provider-quota steam760` 查询；插件不可用、不支持或返回无效结果时，再回退到内置 `cloud760_tool.exe`。选择全部只切换当前筛选结果，保留筛选外的选择。每次删除绑定提供列表的账号，并以服务器结果及刷新后的缺失状态确认；失败项可再次选择。

CloudRedirect 的 `steam760` 自动同步存储是另一项插件能力。路径或 DLL 变化后会重新探测；丢失能力时取消相关插件工作，独立管理继续可用。使用中的 `steam760` 方案不会自动切换，换成不兼容 DLL 前需明确更改同步目标。

## 成就、统计与游玩时间

插件的 `achievement_sync_mode` 决定未来上传采用 JSON 或每游戏 `stats.bin`。JSON 保存成就与统计值，binary 同时携带来源设备已有定义；缺失定义不会凭空补齐。两种格式合并已解锁成就，游玩时间继续在账号 JSON 中按设备合并。

下载按云端每游戏格式读取，不受接收端上传设置影响；切换格式在 Steam 重启后应用于后续上传。账号 JSON 记录每游戏格式，binary 标记对应文件缺失或损坏时报告错误。数据不提交到游戏官方 Steam 统计服务。

独立云端统计页按账号和游戏只读展示成就、统计与游玩时间，通过插件 `list-all-stats` 读取；与本机成就编辑器分开。760 元数据读取需要 Steam 运行并登录。

## 存储迁移

迁移页选择来源与目标，扫描游戏和账号统计元数据，再预览文件、大小、摘要及覆盖冲突。相同内容跳过；不同内容先创建可验证冲突备份。每份写入读回检查，游戏数据成功后才写 token、manifest 和 change number 等元数据。

取消保留已验证完成项，未完成项可重试；结果保留错误和 `backups/cloud-migration` 下的冲突备份路径。迁移不删除来源，也不激活目标。只支持仓库布局，原生文件布局保留独立管理流程。

## 维护与配置

- SteamTools 本地污染修复只处理 Lua 游戏本地 remote 和污染索引，见[污染修复](CLOUD_CLEANUP.md)。
- Google Drive 每方案保存 `24–64 MiB` 上传缓冲，默认 `24 MiB`；激活后写入 `upload_inflight_mb`，Steam 重启生效。
- 存储授权表单关闭或取消会取消浏览器/回调/token 流程，不让取消结果替换草稿或写入凭据。
- 家庭游玩时间开关保留 provider、上传限制及其他配置，并保持独立 DLL 更新关闭。
- 重置插件缓存要求关闭 Steam，预览 Steam 与独立内核下的 `cloud_redirect/storage`、`blobs`、`saves`。保留配置、凭据、文件夹存储、统计、冲突副本和 Steam userdata；未上传的缓存改动会被移除。
- 诊断读取所选存档的 `state.cloudredirect`、`cn.cloudredirect`、`root_token.cloudredirect`、`file_tokens.cloudredirect`，不改写文件，每份最多 16 MiB。

helper 的构建与接口说明见 [native/cloud760_tool](../native/cloud760_tool/README.md)，来源许可见[上游记录](UPSTREAMS.md)。
