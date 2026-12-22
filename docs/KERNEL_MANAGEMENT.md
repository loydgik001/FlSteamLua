# OpenSteamTool 内核管理

[English](KERNEL_MANAGEMENT.en.md)

FlSteamLua 准备内核、注入入口与配置；OpenSteamTool 在 Steam 内加载 Lua、处理清单和票据并承载 CloudRedirect。配置写入与内核运行结果分开显示。

## 来源与包管理

新配置的默认仓库是 GitHub `huanyuejue/OpenSteamTool`。设置也提供 Gitee `LoyDgIk/OpenSteamTool` 自维护分支、已停止维护的 `OpenSteam001/OpenSteamTool` 和自定义仓库；简写 `owner/repository` 表示 GitHub。

发行查询、附件与 TOML 使用所选来源。Gitee 不参与 GitHub 镜像重写；不同来源的同名版本不共享包身份。发行列表排除自动源码包和 Source 压缩包，本地 ZIP 与下载包都进入内核缓存。

可刷新版本、下载、导入、删除缓存、安装、切换、启停和卸载。包检查允许文件、DLL、路径与大小；修改内核或注入入口前要求 Steam 退出。主注入入口从内核实际携带的 `dwmapi.dll` 与 `version.dll` 中选择，二者不能同时启用；内核携带 `xinput1_4.dll` 时，它作为可独立开关的备用入口显示，并与主入口同时启用。

## 安装位置

安装可使用 Steam 目录或应用专用 `ost` 目录。专用目录位于应用数据根目录下，默认 `%LOCALAPPDATA%/FlSteamLua/ost`，随统一存储根目录解析。

公开内核仍从 `steam.exe` 所在目录读取配置和数据。专用模式通过 FlSteamLua 启动器挂起启动 Steam，再桥接运行配置到 Steam 根目录；Steam 退出后恢复原文件并移除本次副本。此模式应通过 FlSteamLua 或其创建的快捷方式启动 Steam。

## 备份与恢复

切换、启停、入口调整和卸载前保存恢复快照。普通快照默认保留 10 份，可选择 5、10、20 或 50；下一次成功操作自动清理超额，也可手动清理。

失败/中断的恢复备份不受普通数量限制，确认不再需要后可单独删除。自动清理不删除残留清理备份或当前操作所需快照。数据管理可统计和打开 `kernel-packages/backup`。

残留清理与安装覆盖通过各自恢复入口或集中恢复管理，预览目标、另存当前内容，失败回滚。普通设置编辑使用原子写入而不创建持续 TOML 历史。范围见[操作备份](BACKUP_RECOVERY.md)。

## 净化 Steam

“Steam 客户端”页面和“内核与插件”面板底部都提供“净化 Steam”。确认后会关闭 Steam，清理客户端文件及其它入库工具残留，恢复已安装的 OpenSteamTool 与 CloudRedirect，再允许 Steam 更新并重新启动。组件按当前文件和启用状态恢复，不在净化中下载或更换版本。

游戏库、`userdata`、账号记录、Lua 目录、清单缓存、内核配置及已配置的云存档目录会保留。其它未受保护的客户端文件和自定义文件直接删除，不创建清理备份。任务中心显示进度、日志及删除和跳过数量；清理中取消后会先恢复已保存的组件，并保持 Steam 关闭。任务完成表示已请求启动 Steam，客户端更新由 Steam 自己继续完成。

## Steam 兼容数据

“Steam 版本适配”选择数据仓库、分支与格式，按当前 DLL 指纹预览和下载 TOML。来源同时供自动获取与手动下载，取消编辑不改变配置；写入要求 Steam 退出。

本地生成直接读取 DLL，通过字符串、调用关系和导入表定位函数并生成唯一特征；IPC 通过 RTTI/vtable 定位并读取实际常量。无需 Python、网络或历史 TOML。目标不唯一、结构不支持或匹配不完整时不替换现有文件。

清单请求码来源独立配置。残留扫描区分 OpenSteamTool、SteamTools、TB/BIAO 和 Steam 配置，清理前展示路径、类型、大小及可清理状态。来源与许可见[上游记录](UPSTREAMS.md)。
