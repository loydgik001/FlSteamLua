# 数据库内容源

数据库源用 `// @type database` 声明类型，由 JavaScript 负责获取、解析、查询数据并生成 Lua。应用按来源保存数据库和配置，提供 HTTP、通用密码操作及 Steam 游戏元数据接口。手动更新和自动任务执行同一套脚本。JavaScript 是实现语言，来源类型只有数据库源和在线查询源。

数据库源持久保存数据，使用 `update`、`query`、`download` 三个入口。在线查询源用 `// @type query` 声明类型，在需要时按 AppID 获取游戏内容。仓库模板属于在线查询源：获取 Lua 或清单文件，在配置中填写 `repository`（`owner/repo`）和可选密码参数 `token`（GitHub Token）。缺失、重复或不支持的 `@type` 声明都会被拒绝。

## 从 0.1.47 及更早版本升级

旧版地址订阅配置和 JSON 密钥缓存不再读取。升级前退出应用，在当前存储目录中将 `data/key-cache-subscriptions.json` 备份为 `data/key-cache-subscriptions.json.v0.1.47.bak`，移走原文件。默认存储目录为 `%LOCALAPPDATA%\FlSteamLua`，自定义存储位置以应用设置为准。

启动新版本后，在内容源页从数据库模板重新创建来源，填写原有 Depot 密钥和 App 令牌地址，再执行更新。旧配置仍位于备份文件中，数据库源不会自动读取或转换它。

自行导入或修改过的在线查询脚本按 [内容源开发说明](editor_content_source_zh.md#旧查询脚本升级) 补充类型声明。

## 配置与入口

每个数据库源有自己的名称、脚本、参数、启用状态和更新间隔。脚本使用 `// @param` 声明参数，配置值在 `ctx.params` 中提供。参数与数据库按来源隔离。

内容源页的加号菜单提供空白数据库源、空白在线查询源和模板创建，也可从本地 JS 文件或 URL 导入。创建和导入后都会打开对应配置，编辑脚本是配置中的明确操作。取消新建会移除本次创建的来源，取消导入后的配置会保留已导入来源。随包的 FLS数据库使用脚本元数据中的名称，配置、编辑、测试和更新都使用普通数据库源流程。

内置数据库源每次初始化都从随包脚本注册，来源配置保存名称、参数、启用状态和更新间隔。显式编辑的内置脚本单独保存，恢复内置脚本只移除这份编辑内容，保留来源配置和数据库。内置源可以禁用，删除操作用于自行创建或导入的来源。

| 入口 | 执行时机 | 返回内容 |
| --- | --- | --- |
| `async function update(ctx)` | 手动更新、连接测试及到期自动任务 | `{statistics}` |
| `async function query(ctx)` | 读取密钥缓存或查询指定 ID | `{depotKeys, appTokens}` |
| `async function download(ctx)` | 为指定 AppID 获取 Lua | `{filename, content, logs}` |

三个入口都返回可序列化为 JSON 的对象。错误通过 `throw new Error("简短原因")` 报告，不在错误、日志或脚本示例中写入密钥、token、Cookie 或私密响应正文。每次调用获得新的 `ctx`，持续状态由来源的数据库保存。

## 查看数据库详情

在内容源页右键点击数据库源，选择“数据库详情”打开侧栏。侧栏按来源展示本地已提交数据的记录数、集合统计、最近一次成功更新的新增、移除、变更和跳过数量，以及更新时间。禁用的来源也可查看，尚未成功更新的来源显示空数据。

侧栏的刷新只重新读取本地统计，不执行来源脚本或下载新数据。获取新数据需要使用数据库源的更新操作。

记录值大小按已保存 JSON 值的 UTF-8 字节计算，不包含记录键和数据库文件开销。文件大小统计所有数据库源共用的 SQLite 主文件，不包含 WAL 文件，不能用于判断当前来源单独占用的空间。

## 索引存储与事务

数据库源更新成功后在 SQLCipher 加密数据库中建立或替换数据，数据库密钥由 Windows DPAPI 保护。记录按来源、集合名和键建立索引。集合名与 JSON 值的结构由脚本决定，宿主提供通用存储接口。每次调用独立执行 JavaScript，运行结束后释放运行器。

`ctx.storage` 的方法均需 `await`：

| 方法 | 返回值与用途 |
| --- | --- |
| `get(collection, key)` | `{found, value}`，读取一个键 |
| `getMany(collection, keys)` | 仅包含命中条目的键值表，按索引批量读取 |
| `all(collection)` | 完整键值表，按需全量读取 |
| `count(collection)` | 已保存的记录数量 |
| `replace(collection, records)` | 暂存集合的完整替换，返回 `{total, added, removed, changed}` |

`replace` 内部每批写入最多 2000 条记录。所有替换属于同一次更新事务，读取始终使用此前已提交的数据。脚本成功返回、更新结果通过校验后，数据、统计和更新时间一起提交；失败或取消保留已提交的版本。索引查询和批量写入在本次 JavaScript 执行的 isolate 中完成。

## 更新数据库

先获取并校验全部新数据，再调用 `replace`。数据库模板使用 `depotKeys` 和 `appTokens` 两个集合：

```javascript
// @id example-database
// @name Example database
// @type database
// @provides lua
// @param depotKeysUrl type=text label="Depot 密钥地址" required=true
// @param tokenKeysUrl type=text label="App 令牌地址" required=true

async function update(ctx) {
  const depots = await ctx.http.get(ctx.params.depotKeysUrl, {responseType: "json"});
  const tokens = await ctx.http.get(ctx.params.tokenKeysUrl, {responseType: "json"});
  if (!Object.keys(depots.data).length || !Object.keys(tokens.data).length) {
    throw new Error("No valid keys or tokens were returned");
  }
  const depotStatistics = await ctx.storage.replace("depotKeys", depots.data);
  const tokenStatistics = await ctx.storage.replace("appTokens", tokens.data);
  return {
    statistics: {
      depotKeys: {...depotStatistics, skipped: 0},
      appTokens: {...tokenStatistics, skipped: 0}
    }
  };
}
```

示例假设服务返回规范的键值表。实际脚本需要先验证远端结构、归一化有效记录并统计跳过项，再暂存替换。脚本自行设置每次请求的 URL、headers、解码或解密过程。

`statistics.depotKeys` 与 `statistics.appTokens` 都包含 `total`、`added`、`removed`、`changed`、`skipped` 五个非负整数。应与本次数据和上次成功保存的数据比较，完成摘要使用这些统计。

`ctx.database` 是显式读取 SQL 数据库完整快照的同步属性，首次访问时加载本来源的全部数据。修改只影响本次调用的局部对象。脚本可返回 `{data, statistics}`，其中 `data` 通过同一 SQL 存储事务写入。读取完整快照会把整库加载进 JavaScript，数据量大时优先使用索引接口。保存脚本和参数本身不会下载数据。

## 查询标准视图

`query` 将来源自己的数据库转换成通用密钥视图，不发网络请求。下例假设来源已验证这两张表：

```javascript
async function query(ctx) {
  async function select(collection, ids) {
    return ids === undefined
      ? ctx.storage.all(collection)
      : ctx.storage.getMany(collection, ids.map(String));
  }
  return {
    depotKeys: await select("depotKeys", ctx.input.depotIds),
    appTokens: await select("appTokens", ctx.input.appIds)
  };
}
```

| 字段 | ID | 值 |
| --- | --- | --- |
| `depotKeys` | 正十进制 DepotID 字符串，最大 uint32 | 64 字符十六进制密钥 |
| `appTokens` | 十进制 AppID 字符串，最大 uint32 | 规范的十进制 uint64 字符串 |

token 和 GID 保留字符串形式，不能经过 JavaScript `Number` 转换。网络数据的清洗由脚本完成；应用对 `query` 返回值严格校验，不能通过无效值或不同字符串 ID 归一化到同一 ID 绕过校验。

`ctx.input.depotIds`、`ctx.input.appIds` 可用于按 ID 查询。指定 ID 时通过索引批量读取，无需扫描整张表。未提供过滤条件时返回完整视图。读取一个来源的数据库不应影响其他来源。数据库模板校验读取到的记录，重复规范化 ID、损坏的密钥或令牌会报错。

## 生成 Lua

`download` 接收 `ctx.params.appid` 和 `ctx.input` 中的 `dlcIds`、`pinManifests`、`refreshMetadata`。返回文件名为该 AppID 的 `.lua` 文件，`content` 是非空 Lua 内容，`logs` 是字符串数组。`encoding` 默认为 `text`，也可使用 `base64` 返回编码后的 Lua。

入库和 DLC 管理使用相同的附加规则。入库先补齐未知的 DLC 元数据，再按当前数据库源查询相关 AppID 和 DepotID，管理页按同一规则检查已获取的 DLC 条目。共用本体内容的 DLC 可直接附加 AppID，独立仓库的 DLC 必须具有全部所需 Depot 密钥，元数据待确认或缺少密钥的项不能勾选。选择页列出具体缺失的 DepotID，全选只包含可附加项。

切换 Lua 来源会清空 DLC 选择和已有预览。预览前会重新检查已选项，失效项被清除后需重新确认，当前预览不会继续生成。生成的 Lua 必须包含所选 DLC AppID 和所需仓库密钥，预览与写入都会校验；错误只列出 DLC 和 Depot ID。未选择 DLC 时，主游戏预览可以在公开元数据尚未加载完成时继续。

```javascript
async function download(ctx) {
  const appId = ctx.params.appid;
  const storedToken = await ctx.storage.get("appTokens", String(appId));
  const token = storedToken.found ? storedToken.value : undefined;
  const info = await ctx.steam.getAppInfo(appId, {
    accessToken: token,
    refresh: ctx.input.refreshMetadata
  });
  const ids = [appId, ...info.depots.map(depot => depot.depotId)];
  const keys = await ctx.storage.getMany("depotKeys", ids.map(String));
  const mainKey = keys[String(appId)];
  const lines = [mainKey ? 'addappid(' + appId + ', 1, "' + mainKey + '")' : "addappid(" + appId + ")"];
  if (token) lines.push('addtoken(' + appId + ', "' + token + '")');
  for (const depot of info.depots) {
    const key = keys[String(depot.depotId)];
    if (key) lines.push('addappid(' + depot.depotId + ', 1, "' + key + '")');
  }
  return {filename: appId + ".lua", content: lines.join("\n") + "\n", logs: []};
}
```

这是基本生成示例。内置模板先读取 App token 和游戏元数据，再筛选 DLC，按实际 AppID、DepotID 批量读取密钥，同时处理缺失密钥提示和清单锁定。密钥按 DepotID 匹配，token 按 AppID 匹配，DLC AppID 不应普遍当作 DepotID 使用。共用本体内容的 DLC 可仅包含 AppID，独立仓库的 DLC 需要包含全部所需密钥。

`ctx.steam.getAppInfo(appId, {accessToken, refresh})` 返回：

```json
{
  "appId": 100000,
  "name": "Example game",
  "depots": [{"depotId": 100010, "appId": 100000, "name": "Content", "dlcAppId": null, "hasContent": true, "manifestGid": "1234567890123456789"}],
  "dlcAppIds": []
}
```

`manifestGid` 为十进制字符串或 `null`。`hasContent` 表示 Depot 是否有已发布内容，包含其他分支、加密清单和由其他 AppID 提供的内容；仅登记 ID 的占位 Depot 为 `false`。检查 DLC 必需密钥时使用该标记，避免要求占位 Depot 的密钥。

`refreshMetadata: false` 表示离线生成：只读取已缓存的游戏元数据，HTTP 请求和元数据刷新会失败，缺少缓存时报告错误。生成 Lua 不会直接写入 Steam；导入和保存仍由用户发起。

## 宿主 API 与运行限制

可使用 `ctx.http.get`、`ctx.http.post`、`ctx.crypto`、`ctx.log`、`ctx.now`、`ctx.locale` 和 JavaScript 的 `JSON`、`URL`、`TextEncoder`、`TextDecoder`、`atob`、`btoa`。不提供 Node.js 文件系统或浏览器 DOM。

HTTP 请求支持 `http`/`https`，options 包含字符串 headers、`responseType`（`text`、`json`、`base64`）、秒数 `timeout`、`maxBytes`、`allowNonSuccess`。POST 的正文放在 `body`，可设置 `contentType`。默认 60 秒，可设 1–300 秒，每次响应最大 128 MiB。非 2xx 默认抛错；自行检查状态时设置 `allowNonSuccess: true`。JSON 结果在 `response.data`，二进制在 `response.base64`，文本在 `response.text`。

通用密码接口包括 `sha256`、`hmacSha256`、Ed25519、ChaCha20-Poly1305、AES-CBC 和 AES-GCM，均为异步调用。接口字段详见 [JavaScript 内容源说明](editor_content_source_zh.md)。来源格式与协议处理应写在脚本内。

一次调用总超时为 5 分钟，数据库源的 QuickJS 同步执行时限为 30 秒，堆上限 256 MiB。数据库源的预算用于处理整库数据，在线查询源使用 5 秒预算。使用异步请求，避免同步忙等待、无限循环和把数据库展开到日志。更新间隔为 0 时不自动更新，仍可手动更新；禁用来源不能更新、查询或生成内容。
