# JavaScript 内容源开发说明

内容源在独立 QuickJS 运行环境中执行，通过宿主 API 返回 Lua、仓库清单或清单请求码。每个来源分别保存配置和授权状态；脚本点击配置，编辑是单独操作。脚本不能直接访问本地文件系统。

## 在线查询源与数据库源

在线查询源声明 `// @type query`，在需要时按 AppID 获取游戏内容。仓库模板属于在线查询源。在来源配置中填写 `repository`（`owner/repo`）和可选密码参数 `token`（GitHub Token）后，`download(ctx)` 根据 `ctx.params.appid` 获取 Lua 或清单文件，返回本指南规定的文件对象。仓库地址、headers、解码和来源差异由模板脚本处理。

从模板创建或自行导入的在线查询源，可在配置页修改名称。保存时名称写入脚本的 `@name`，再次打开应用后继续使用该名称。

需要长期保存密钥数据库、定期更新并离线生成 Lua 时，使用声明了 `// @type database` 的数据库源。数据库源实现 `update`、`query`、`download`，由应用按来源保护和保存数据库，其返回值与在线查询源不同。详情见 [数据库源说明](editor_subscription_url_zh.md)。

## 旧查询脚本升级

0.1.47 及更早版本保存的自定义在线查询脚本可能没有类型声明。升级前退出应用，备份当前存储目录的 `data/manifest-scripts/*.js`，用文本编辑器在缺少类型声明的脚本顶部添加一行 `// @type query`。已声明类型的脚本不重复添加。

新版本要求脚本明确声明类型，缺少声明的旧脚本会使在线查询源初始化失败。随包脚本已经包含声明，自行编辑过的内置脚本也按上述步骤处理。旧地址订阅按 [数据库源指南](editor_subscription_url_zh.md#从-0147-及更早版本升级) 重新配置。

## 一个完整的 Lua 来源

```javascript
// @id example-lua
// @type query
// @name Example Lua source
// @version 2.0.0
// @description Download Lua from your own service
// @author Example
// @homepage https://example.org
// @provides lua
// @param baseUrl type=text label="Service URL" default="https://example.org" required=true
// @param token type=password label="Access token" required=true

async function download(ctx) {
  const base = ctx.params.baseUrl.replace(/\/+$/, "");
  const response = await ctx.http.get(base + "/lua/" + ctx.params.appid, {
    headers: { Authorization: "Bearer " + ctx.params.token },
    responseType: "text"
  });
  return {
    filename: ctx.params.appid + ".lua",
    encoding: "text",
    content: response.text,
    contentType: "text/plain",
    capability: "lua"
  };
}

async function test(ctx) {
  const base = ctx.params.baseUrl.replace(/\/+$/, "");
  const response = await ctx.http.get(base + "/status", {
    headers: { Authorization: "Bearer " + ctx.params.token }
  });
  return { ok: response.ok, message: "Connected" };
}
```

`example.org` 是占位服务地址；改为自己的接口，并在来源配置中输入凭据。示例不包含真实密钥。导入或保存后，先配置参数，再测试和下载。没有 `test` 函数的来源不会被当作已通过连接测试。

## 元数据与参数

元数据使用独立的 `// @...` 注释行。`@id` 必填，长度 1–64，首位为字母或数字，其余允许字母、数字、`_`、`.`、`-`；所有来源 ID 唯一，编辑已保存来源不能更改其 ID。`@name` 缺省为 ID，`@version` 缺省为 `2.0.0`。可选信息包括 `@description`、`@author`、`@homepage`。

| 声明 | 用途 |
| --- | --- |
| `@type query` | 在线查询源，按需获取游戏内容 |
| `@type database` | 数据库源，持久保存数据并定期更新 |
| `@provides lua` | 返回 Lua |
| `@provides manifest` | 返回清单相关数据，必须同时声明下列类型 |
| `@provides lua,manifest` | 同时提供两类内容 |
| `@manifest-types files` | 返回清单文件或含清单的压缩包 |
| `@manifest-types ids` | 返回仓库与清单版本绑定 |
| `@manifest-types codes` | 返回清单请求码 |

`@type` 必须明确声明为 `database` 或 `query`，且不能重复。`@manifest-types` 可用逗号组合多种类型，它只能用于声明了 `manifest` 的来源。不要重复声明 `@provides` 或 `@manifest-types`。新脚本应显式声明能力。

`@param` 格式为 `名称 属性=值...`，带空格的值需使用引号。名称采用字母或下划线开头的字母、数字、下划线组合且不得重复。属性包括 `type`、`label`、`description`（或 `desc`）、`required=true` 和 `default`。

| 参数类型 | `ctx.params` 中的值 |
| --- | --- |
| `text`（默认） | 字符串 |
| `password` | 字符串，按当前 Windows 用户 DPAPI 加密保存 |
| `number`（也接受 `integer`、`int`） | 解析为数字；空值为 `null`，名称别名不会限制成整数 |
| `boolean`（也接受 `bool`） | 配置为 `true`（忽略大小写）或 `1` 时是 `true`，其余为 `false` |

`appid` 由下载任务传入，不应作为需要用户填写的固定目标参数。

## 入口与上下文

下载入口是 `async function download(ctx)`。可选入口包括 `test(ctx)`、授权状态 `authorization(ctx)` 和授权提交 `authorize(ctx)`。所有返回值必须可序列化为 JSON，不要返回 `BigInt`、函数或循环引用对象。

| 字段或 API | 内容 |
| --- | --- |
| `ctx.params` | 当前来源解析后的参数；下载时额外包含数字 `appid` |
| `ctx.params.requestedCapabilities` | 请求的能力名称数组或 `null`：`lua`、`manifestFiles`、`manifestIds`、`manifestRequestCodes` |
| `ctx.params.manifestPins` | `[{depotId: 数字, manifestId: 十进制字符串}]` |
| `ctx.params.depotid`、`ctx.params.gid` | 精确清单任务的数字 DepotID 和十进制 GID 字符串 |
| `ctx.locale`、`ctx.now` | 当前语言、调用时的 Unix 毫秒时间戳 |
| `ctx.session` | 当前来源保存的会话对象；无会话时为 `{}` |
| `ctx.input` | 授权操作输入，例如 `refresh`、`code` 或 `callback` |
| `ctx.log(message)` | 写入任务日志，宿主会遮蔽已知凭据 |

大整数 GID、请求码和 token 使用十进制字符串保留精度；DepotID 和 AppID 使用数字。不要自行把全部 ID 转成 JavaScript 数字。可使用 `TextEncoder`、`TextDecoder`、`atob`、`btoa`、`URL`；网络访问使用 `ctx.http`，不依赖 Node.js、`require` 或浏览器文件 API。

## HTTP

`await ctx.http.get(url, options)` 与 `await ctx.http.post(url, options)` 通过宿主访问 HTTP/HTTPS。POST 的正文放在 `options.body`，可为字符串或 JSON 对象；`contentType` 可显式指定，缺省按正文类型设置。

选项包括字符串值的 `headers`、`responseType`（`text`、`json`、`base64`）、秒数 `timeout`、`maxBytes` 和 `allowNonSuccess`。默认超时 60 秒，可设置 1–300 秒；响应最多 128 MiB。默认非 2xx 响应会抛错；需要自行处理 HTTP 错误码时设置 `allowNonSuccess: true`。

响应对象包含 `status`、`ok`、`url`、`headers`、`contentType` 和 `text`。JSON 模式额外提供已解析的 `data`；base64 模式的二进制内容在 `base64`，`text` 为空。

内置 SteamManifestCache（SAI）来源使用服务的 HTTP 接口，将配置的 GitHub Token 提交给 `smd.1024dream.net`。该连接不提供传输加密；只为此来源配置无仓库访问权限的专用令牌。

## 返回下载结果

可直接返回单个文件对象，也可返回 `{artifacts: [...]}`。文件字段为 `filename`、非空 `content`、`encoding`（默认 `text` 或 `base64`），以及可选的 `contentType`、`capability`。文件名只能是文件本名，不允许目录或保留设备名称；支持 `.lua`、`.bin`、`.manifest`、`.zip`、`.7z`、`.rar`，每个解码文件最多 128 MiB。

`capability` 可为 `lua` 或 `manifestFiles`，用于区分混合结果和压缩包的内容。清单 ID 与请求码使用以下顶层字段；一个结果至少返回一个文件、绑定或请求码。

```javascript
return {
  manifestPins: [
    { depotId: 100010, manifestId: "1234567890123456789" }
  ],
  manifestRequestCodes: [
    { depotId: 100010, manifestId: "1234567890123456789", requestCode: "123456" }
  ]
};
```

此示例数字仅演示字段类型。返回内容必须与声明能力及任务目标一致。失败可返回 `{error: "说明", errorKind: "类别", statusCode: 403}`；`statusCode` 可省略。`test` 返回 `{ok, message, errorKind?, statusCode?}`。错误信息不要包含凭据或服务器返回的私密正文。

## 会话与授权

在任意入口的顶层返回 `session: {...}` 替换当前来源会话，返回 `session: null` 清除，省略则保留。会话按来源以 Windows DPAPI 加密保存，JSON 最大 64 KiB。

同时实现 `authorization` 与 `authorize` 可接入统一授权表单：

1. `authorization(ctx)` 在 `ctx.input.refresh === false` 时仅读取本地状态，返回 `{authorized, expiresAt?}`，不发网络请求；该路径用于启动恢复状态。
2. 主动刷新时返回 HTTPS `link`，可附 `description`、ISO 时间 `publishedAt`；`inputType: "apiKey"` 切换为隐藏密钥的输入框，`inputType: "cookie"` 切换为隐藏 Cookie 的输入框，两者显示网站链接，不显示二维码；默认使用验证码输入。
3. `authorize(ctx)` 读取 `ctx.input.code`，向服务核验后返回 `{authorized, expiresAt?, session?}`。到期时间使用服务器的真实 ISO 时间，不以本地输入时间重新计时。

浏览器回调模式可在刷新结果中提供 `browser: {port, origin, callbackPath, probes}`。宿主在 IPv4 回环地址监听指定端口，仅接收精确 HTTPS 来源的一次 JSON POST；`authorize` 从 `ctx.input.callback` 读取结果，并必须向服务核验凭据后再声明授权。取消、完成或超时会关闭接收器。

密码和 token 放在加密会话或密码参数中；不要写进脚本、返回日志或发布的示例。

### LuaTools 登录 Cookie

打开 LuaTools 来源配置并选择授权。在 [lua.tools](https://lua.tools) 用 Discord 登录，打开浏览器开发者工具的 **Network（网络）** 面板，再在网站上查询一个 AppID。复制请求头中完整的 **Cookie** 值并粘贴到隐藏 Cookie 的输入框；若 `sb-db-auth-token` 拆分为 `.0`、`.1` 等多个分块，须全部包含。

LuaTools 通过 `/api/manifest/check?appid=440` 核验 Cookie，并将其保存到当前来源的加密会话。连接测试使用同一个受保护接口，不下载内容；公开的 supporter-status 响应不能证明已登录。清单来源和可选游戏名仍分别配置，默认清单来源为 **Luie**。服务器轮换登录 Cookie 时会更新保存的会话；HTTP 401 会清除会话，需要重新授权，权限或额度错误则保留会话。启动恢复授权状态不发网络请求。

先在网站检查该 AppID 的可用清单来源，再在来源配置中选择相应项。网站能搜索到游戏并不表示所选清单来源有可下载文件。不同来源可能返回 UTF-8 Lua 文本或压缩包，LuaTools 均可处理，下载使用你选择的清单来源。

## 加密工具与运行限制

`ctx.crypto` 提供异步的 `randomHex`、`sha256`、`hmacSha256`、`verifyEd25519`、`encryptChaCha20Poly1305`、`decryptChaCha20Poly1305`、`decryptAesCbc`、`decryptAesGcm`。

| API | 参数与返回 |
| --- | --- |
| `randomHex(count)` | 1–64 字节，返回十六进制字符串 |
| `sha256({data, encoding})` | 编码为 `utf8`、`hex`、`base64`，返回十六进制摘要 |
| `hmacSha256({keyHex, data, encoding})` | 十六进制密钥，返回十六进制摘要 |
| `verifyEd25519({publicKeyHex, message, signatureBase64})` | UTF-8 消息，返回布尔值 |
| `encryptChaCha20Poly1305({keyHex, nonceHex, dataBase64, aadBase64})` | 32 字节密钥、12 字节 nonce，返回密文及尾随 16 字节 tag 的 base64 |
| `decryptChaCha20Poly1305(...)` | 相同字段，`dataBase64` 为密文与 tag，返回明文 base64 |
| `decryptAesCbc({keyHex, ivHex, dataBase64})` | 16、24 或 32 字节密钥，16 字节 IV，密文长度为 16 的正整数倍，使用 PKCS7 填充，返回明文 base64 |
| `decryptAesGcm({keyHex, nonceHex, dataBase64, aadBase64})` | 16、24 或 32 字节密钥，12 字节 nonce；`dataBase64` 为密文与 16 字节 tag，认证成功后返回明文 base64 |

默认一次调用总超时为 5 分钟，QuickJS 执行时限为 5000 ms，堆上限 256 MiB。使用异步宿主请求；避免同步忙等待、大型循环或把二进制内容展开到日志。
