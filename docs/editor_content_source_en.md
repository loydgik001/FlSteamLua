# JavaScript content-source development guide

Content sources run in an isolated QuickJS environment and return Lua, depot manifests or manifest request codes through host APIs. Configuration and authorization are stored per source. Clicking a source opens its configuration; editing is a separate action. Scripts have no direct filesystem bridge.

## Online query sources and database sources

Online query sources declare `// @type query` and fetch game content by AppID on demand. Repository templates are online query sources. Configure `repository` (`owner/repo`) and the optional password parameter `token` (GitHub Token), then `download(ctx)` fetches Lua or manifests for `ctx.params.appid` and returns the file objects described in this guide. Template scripts own repository URLs, headers, decoding and provider differences.

Online query sources created from templates or imported by you can be renamed in their configuration page. Saving writes the name to the script's `@name` metadata, so it remains available when you reopen the app.

Use a database source declaring `// @type database` when you need a persistent key database, scheduled updates and offline Lua generation. Database sources implement `update`, `query` and `download`; the app protects and saves their databases per source. Their result contract differs from online query sources. See the [database-source guide](editor_subscription_url_en.md).

## Upgrading old query scripts

Custom online query scripts saved by version 0.1.47 or earlier may have no type declaration. Exit the app before upgrading, back up `data/manifest-scripts/*.js` in the current storage directory, and use a text editor to add `// @type query` at the top of each script that lacks a type declaration. Do not add a duplicate declaration.

The new version requires an explicit type. An old script without it prevents online query sources from initializing. Bundled scripts already declare their type. Apply the same steps to built-in scripts you edited. Reconfigure old URL subscriptions using [the database-source guide](editor_subscription_url_en.md#upgrading-from-0147-or-earlier).

## A complete Lua source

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

`example.org` is a placeholder. Replace it with your service and enter credentials in the source configuration. The example contains no real keys. After importing or saving the script, configure its parameters, then test and download. A source without `test` is not reported as connection-tested.

## Metadata and parameters

Metadata uses separate `// @...` comment lines. `@id` is required: 1–64 characters, starting with a letter or digit, followed by letters, digits, `_`, `.` or `-`. IDs are unique, and saving an existing source cannot change its ID. `@name` defaults to the ID and `@version` to `2.0.0`. Optional fields include `@description`, `@author` and `@homepage`.

| Declaration | Purpose |
| --- | --- |
| `@type query` | Online query source, fetching game content on demand |
| `@type database` | Database source, persisting data and updating it on a schedule |
| `@provides lua` | Returns Lua |
| `@provides manifest` | Returns manifest data; requires manifest types below |
| `@provides lua,manifest` | Supplies both content categories |
| `@manifest-types files` | Returns manifest files or archives containing them |
| `@manifest-types ids` | Returns depot/manifest version bindings |
| `@manifest-types codes` | Returns manifest request codes |

Declare `@type` explicitly as `database` or `query`, without repeating it. Combine manifest types with commas. `@manifest-types` requires the `manifest` capability. Do not repeat the `@provides` or `@manifest-types` declaration. New scripts should declare capabilities explicitly.

`@param` uses `name attribute=value...`; quote values containing spaces. Names start with a letter or underscore, contain only letters, digits and underscores, and must be unique. Attributes include `type`, `label`, `description` (or `desc`), `required=true` and `default`.

| Parameter type | Value in `ctx.params` |
| --- | --- |
| `text` (default) | String |
| `password` | String, encrypted using the current Windows user's DPAPI |
| `number` (aliases `integer`, `int`) | Parsed number; empty becomes `null`. The aliases do not enforce integer values |
| `boolean` (alias `bool`) | `true` for case-insensitive `true` or `1`; otherwise `false` |

The download task supplies `appid`; it should not be a fixed target parameter that users must configure.

## Entrypoints and context

The download entrypoint is `async function download(ctx)`. Optional entrypoints are `test(ctx)`, authorization status `authorization(ctx)` and authorization submission `authorize(ctx)`. Return values must be JSON-serializable. Do not return `BigInt`, functions or circular objects.

| Field or API | Contents |
| --- | --- |
| `ctx.params` | Parsed source settings, plus numeric `appid` during downloads |
| `ctx.params.requestedCapabilities` | Requested capability names or `null`: `lua`, `manifestFiles`, `manifestIds`, `manifestRequestCodes` |
| `ctx.params.manifestPins` | `[{depotId: number, manifestId: decimalString}]` |
| `ctx.params.depotid`, `ctx.params.gid` | Numeric DepotID and decimal GID string for an exact manifest request |
| `ctx.locale`, `ctx.now` | App language and invocation time in Unix milliseconds |
| `ctx.session` | This source's persisted session object, or `{}` |
| `ctx.input` | Authorization input such as `refresh`, `code` or `callback` |
| `ctx.log(message)` | Appends task output; the host redacts known credentials |

Keep large GIDs, request codes and tokens as decimal strings to retain precision. DepotIDs and AppIDs are numbers. Do not convert every ID into a JavaScript number. `TextEncoder`, `TextDecoder`, `atob`, `btoa` and `URL` are available. Use `ctx.http` for networking instead of Node.js, `require` or browser file APIs.

## HTTP

`await ctx.http.get(url, options)` and `await ctx.http.post(url, options)` use the host's HTTP/HTTPS client. For POST, put a string or JSON object in `options.body`. Set `contentType` explicitly when needed; otherwise it follows the body type.

Options include string-valued `headers`, `responseType` (`text`, `json`, `base64`), `timeout` in seconds, `maxBytes` and `allowNonSuccess`. The default timeout is 60 seconds, configurable from 1–300 seconds. Responses are limited to 128 MiB. Non-2xx responses throw by default; set `allowNonSuccess: true` to handle HTTP status codes yourself.

Responses contain `status`, `ok`, `url`, `headers`, `contentType` and `text`. JSON mode also supplies parsed `data`. Base64 mode supplies binary data in `base64` and an empty `text`.

The built-in SteamManifestCache (SAI) source uses the service's HTTP API and sends the configured GitHub token to `smd.1024dream.net`. This connection does not encrypt data in transit. Configure a dedicated token without repository access for this source.

## Download results

Return a single file object or `{artifacts: [...]}`. File fields are `filename`, nonempty `content`, `encoding` (`text` by default, or `base64`), and optional `contentType` and `capability`. Names must be basenames without directories or reserved device names. Supported extensions are `.lua`, `.bin`, `.manifest`, `.zip`, `.7z` and `.rar`. Each decoded file is limited to 128 MiB.

An artifact's `capability` can be `lua` or `manifestFiles` to identify mixed results and archives. Use the following top-level fields for manifest IDs and request codes. A result must include at least one artifact, pin or request code.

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

These numbers illustrate field types only. Returned content must match the declared capabilities and requested target. Report failure as `{error: "Description", errorKind: "category", statusCode: 403}`; `statusCode` is optional. `test` returns `{ok, message, errorKind?, statusCode?}`. Keep credentials and private server response bodies out of error messages.

## Sessions and authorization

A top-level `session: {...}` returned by any entrypoint replaces this source's session. `session: null` clears it; omitting the field preserves it. Sessions are stored per source using Windows DPAPI, with a 64 KiB JSON limit.

Implement both `authorization` and `authorize` to use the shared authorization form:

1. When `ctx.input.refresh === false`, `authorization(ctx)` reads local state only and returns `{authorized, expiresAt?}` without network requests. This path restores status at startup.
2. An explicit refresh returns an HTTPS `link`, optional `description` and ISO `publishedAt`. Set `inputType: "apiKey"` for a masked key field or `inputType: "cookie"` for a masked Cookie field; both show a website link without a QR code. The default form accepts a verification code.
3. `authorize(ctx)` reads `ctx.input.code`, verifies it with the service and returns `{authorized, expiresAt?, session?}`. Use the server's actual ISO expiry time instead of starting a new lifetime when a value is entered locally.

Browser callback authorization may include `browser: {port, origin, callbackPath, probes}` in the refresh result. The host listens on IPv4 loopback and accepts one JSON POST from the exact HTTPS origin. `authorize` reads `ctx.input.callback` and must verify credentials with its service before reporting authorization. Completion, cancellation or timeout closes the receiver.

Store passwords and tokens in encrypted sessions or password parameters. Do not embed them in scripts, logs or published examples.

### LuaTools login Cookie

Open the LuaTools source configuration and choose authorization. Sign in with Discord at [lua.tools](https://lua.tools), open the browser's **Network** developer tools, and check an AppID on the website. Copy the complete **Cookie** request-header value into the masked Cookie field, including all `sb-db-auth-token` chunks such as `.0` and `.1`.

LuaTools verifies the Cookie through `/api/manifest/check?appid=440` and stores it in an encrypted source session. Connection testing uses this authenticated endpoint without downloading content; the public supporter-status response does not verify login. Provider and optional game-name settings remain separate, and the default provider is **Luie**. Server cookie rotation updates the saved session. An HTTP 401 clears it and requires authorization again; permission and quota errors preserve it. Startup status restoration remains offline.

Check which providers are available for the AppID on the website, then choose one in the source configuration. Finding a game's card does not guarantee that the selected provider has a downloadable file. Providers may return either UTF-8 Lua text or an archive; LuaTools handles both and downloads from the provider you selected.

## Crypto helpers and runtime limits

`ctx.crypto` offers asynchronous `randomHex`, `sha256`, `hmacSha256`, `verifyEd25519`, `encryptChaCha20Poly1305`, `decryptChaCha20Poly1305`, `decryptAesCbc` and `decryptAesGcm`.

| API | Arguments and result |
| --- | --- |
| `randomHex(count)` | 1–64 bytes; returns hexadecimal text |
| `sha256({data, encoding})` | `utf8`, `hex` or `base64` input; returns a hexadecimal digest |
| `hmacSha256({keyHex, data, encoding})` | Hexadecimal key; returns a hexadecimal digest |
| `verifyEd25519({publicKeyHex, message, signatureBase64})` | UTF-8 message; returns a boolean |
| `encryptChaCha20Poly1305({keyHex, nonceHex, dataBase64, aadBase64})` | 32-byte key, 12-byte nonce; returns base64 ciphertext with an appended 16-byte tag |
| `decryptChaCha20Poly1305(...)` | Same fields; `dataBase64` contains ciphertext and tag; returns base64 plaintext |
| `decryptAesCbc({keyHex, ivHex, dataBase64})` | 16-, 24- or 32-byte key, 16-byte IV and positive whole-block ciphertext, with PKCS7 padding, returns base64 plaintext |
| `decryptAesGcm({keyHex, nonceHex, dataBase64, aadBase64})` | 16-, 24- or 32-byte key and 12-byte nonce; `dataBase64` contains ciphertext and a 16-byte tag; returns base64 plaintext after successful authentication |

The default outer invocation timeout is five minutes, the QuickJS execution limit is 5000 ms, and the heap limit is 256 MiB. Use asynchronous host requests. Avoid synchronous busy-waits, large computation loops and binary dumps in logs.
