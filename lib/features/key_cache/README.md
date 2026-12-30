# 数据库内容源

[English](README.en.md)

数据库源通过 `// @type database` 声明类型，用 JavaScript 的 `update`、`query`、`download` 获取、解析、查询密钥数据库并生成 Lua。`KeyCacheService` 负责来源配置、加密数据库持久化、定期更新、取消操作和 Steam 元数据访问。在线查询源声明 `// @type query`，按需获取游戏内容，仓库模板属于这一类。JavaScript 是实现语言，不是第三种来源类型。

`KeyCacheService.readCache(sourceId)` 从来源的 `query` 入口返回经过校验的密钥视图。`queryKeys` 按 ID 读取，`fetch(sourceId, appId, ...)` 按游戏元数据批量查询并通过统一内容源接口返回 Lua。密钥、token 和来源元数据使用明确的来源 ID。公开游戏元数据与来源凭据独立。

[DatabaseContentSourceAdapter](../content_sources/adapters/database_content_source.dart) 将数据库服务接入统一内容源接口，[QueryContentSourceAdapter](../content_sources/adapters/query_content_source.dart) 连接在线查询服务。随包的 FLS数据库由 JS 元数据定义名称，使用与其他数据库源相同的管理流程。

内置数据库源在每次初始化时注册，参数配置不会保存随包脚本副本。显式脚本编辑单独持久化，恢复内置脚本保留来源配置和 SQL 数据。内置源可以禁用，自行创建或导入的来源可以删除。

`ctx.storage` 在本次脚本执行的 isolate 中访问 SQLCipher 数据库，按来源、集合和键建立索引。数据库模板先校验新数据，再批量暂存替换，数据、统计和更新时间在同一事务中提交。`ctx.database` 显式读取 SQL 数据库的完整快照，返回 `data` 也使用同一 SQL 存储事务。

只有完整成功的更新才保存新数据库和更新时间。失败或取消的更新保留原状态。离线获取使用已缓存的游戏元数据，禁止网络请求和元数据刷新，缺少元数据缓存时报告错误。生成内容不会自动写入 Steam。

入库与 DLC 管理共用 [DlcAttachmentService](../dlc_management/dlc_attachment_service.dart)，先补未知元数据，再从当前数据库源按相关 ID 查询密钥。共用本体内容的 DLC 可附加 AppID，独立仓库要求全部对应密钥，待确认或缺密钥的项不可选。预览前重新评估已选项，失效选择被清除后需要重新确认。预览及写入都验证生成的 Lua 与所选 DLC 计划一致，失败信息只包含 DLC 和 Depot ID。

统一内容源页提供新建、模板创建、本地 JS 文件及 URL 导入。创建和导入后打开对应配置，取消新建只移除本次创建的来源，取消导入后的配置保留已导入来源。来源的编辑、测试、更新、启用和删除都在同一页面完成，导入计划按操作选择来源。数据库源提供 Lua，不声明独立清单文件能力。脚本接口详见 [数据库源指南](../../../docs/editor_subscription_url_zh.md) 和 [内容源指南](../../../docs/editor_content_source_zh.md)。
