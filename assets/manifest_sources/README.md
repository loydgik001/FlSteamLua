# Manifest source scripts

The LuaTools, Ryuu, Hubcap and ManifestHub2 sources are adapted from Fluent-Steam-Lua under its zlib license. Sources use the asynchronous FlSteamLua host; previous synchronous scripts are not supported.

Each script declares an ID, display name and editable parameters in `// @` metadata. Place additional scripts in `%LOCALAPPDATA%\FlSteamLua\data\manifest-scripts` or import them from the source settings page. IDs must be unique.

```javascript
// @id my-source
// @name My source
// @version 2.0.0
// @param token type=password label="Access token" required=true

async function download(ctx) {
  const response = await ctx.http.get('https://example.org/' + ctx.params.appid, {
    headers: {Authorization: 'Bearer ' + ctx.params.token},
    responseType: 'base64'
  });
  return {
    filename: ctx.params.appid + '.zip',
    encoding: 'base64',
    content: response.base64,
    contentType: response.contentType
  };
}

async function test(ctx) {
  const response = await ctx.http.get('https://example.org/status');
  return {ok: response.ok, message: response.ok ? 'Connected' : 'Connection failed'};
}
```

- `ctx.params`: parsed source settings plus the requested numeric `appid` during downloads. Kernel request-code and manifest-monitor calls additionally provide numeric `depotid` and decimal-string `gid`; use the string unchanged to retain the complete uint64 value.
- A separate manifest source receives the preceding Lua's `manifestPins` as
  `[{depotId, manifestId}]`; manifest IDs remain decimal strings.
- The manifest monitor also sends its exact target in a single-item
  `manifestPins` list. Sources declaring `manifestFiles` can be selected for
  monitoring. Only the requested depot/version is saved from the returned
  files or archive; an unavailable version is reported as a failed task.
- `ctx.log(message)`: appends a task log, with configured secret values redacted by the host.
- `ctx.http.get(url, options)` and `ctx.http.post(url, options)`: return Promises. HTTP/HTTPS only; the host performs all network access.
- HTTP options: string `headers`, `responseType` (`text`, `json`, `base64`), `timeout` in seconds, `allowNonSuccess`, `maxBytes`; POST also accepts `body` and `contentType`.
- Responses contain `status`, `ok`, `contentType`, `headers`, `url`, and `text`, plus `data` for JSON or `base64` for binary responses.
- Downloads return `filename`, `content`, `encoding` (`text` or `base64`), and optional `contentType`; failures return `{error, errorKind, statusCode}`. Files must use `.lua`, `.bin`, `.manifest`, `.zip`, `.7z` or `.rar` names without directories.
- A source that resolves kernel manifest request codes declares `// @provides manifest` with `// @manifest-types codes` and may return `manifestRequestCodes: [{depotId, manifestId, requestCode}]`. This is the same content-source system used by the kernel local proxy; all IDs are decimal strings.
- Optional `test(ctx)` returns `{ok, message, errorKind?, statusCode?}`. A source without `test` is not reported as connection-tested.

QuickJS runs in a separate Dart isolate with a bounded JS heap and execution limit. Scripts receive no filesystem bridge. Source password fields are stored with current-user Windows DPAPI rather than in the public source settings JSON.

## LuaTools

LuaTools uses the website's login Cookie, including all `sb-db-auth-token`
chunks, for its authenticated requests. Open this source's configuration and
choose authorization:

1. Sign in with Discord at [lua.tools](https://lua.tools).
2. Open the browser's developer tools, select **Network**, and check an AppID
   on the website to generate a manifest-source request.
3. Copy the complete **Cookie** request-header value and paste it into the
   source's masked Cookie field. Include every chunk when the login cookie has
   names such as `sb-db-auth-token.0` and `sb-db-auth-token.1`.

The app verifies the Cookie through `/api/manifest/check?appid=440` and stores
it in this source's encrypted session. Connection testing uses the same
authenticated check without downloading content. The public supporter-status
endpoint does not establish that a user is signed in. The source retains its
provider and optional game-name settings, with **Luie** as the default provider.

Check which providers are available for the AppID on the website, then choose
one in the source configuration. Finding a game's card does not guarantee that
the selected provider has a downloadable file. Providers may return either
UTF-8 Lua text or an archive; LuaTools handles both and downloads from the
provider you selected.

When the service rotates its login cookies, the source updates its saved
session. An HTTP 401 clears the session and requires authorization again;
permission or download-quota errors preserve it. Startup status restoration
does not make network requests. Keep the Cookie out of public source settings,
scripts and logs.

## Tingyu Cloud (liushuile)

The built-in **听雨的蛙云清单** source downloads Lua by AppID from
`https://yun.liushuile.dpdns.org/`. Open this source's configuration and choose
browser authorization, then sign in with Steam. The website returns the
credentials to a temporary local callback; the source verifies them and saves
its session using the app's encrypted storage. Connection testing checks
the account's library revision without downloading or uploading game content.
This source provides Lua only; the site's “清单” endpoint returns Lua text.

## ManifestHub2

Open the shared authorization form, visit the source website to complete its
verification, and paste the generated API Key. Free keys expire 24 hours after
the website issues them. The source checks the key when the authorization form
is refreshed and during testing/downloads; rejected keys clear the session.
The opaque key does not expose its issuance time, so the app does not start a
new 24-hour countdown when it is pasted.

Depot and manifest IDs come from the selected Lua. If that Lua does not contain
IDs, the source queries public SteamCMD app metadata and downloads the matching
manifest files. These download targets are not persistent user configuration.
When selected in the manifest monitor, it uses the IDs from Steam's content
log directly, without querying public app metadata.

## Source authorization

Sources may implement both `async function authorization(ctx)` and
`async function authorize(ctx)`. The app then opens its shared authorization
form when the source is configured. Protocol URLs, verification rules and
source-specific messages belong to the script.

- `ctx.locale` supplies the app language; `ctx.now` is the invocation's Unix
  time in milliseconds.
- `ctx.session` is this source's persisted object, or `{}`. Returning a
  top-level `session` object replaces it; `session: null` clears it; omitting
  the field preserves it. The host stores sessions with Windows DPAPI,
  separately from source settings, and never passes them to other sources.
- `authorization(ctx)` returns `{authorized, expiresAt?}`. When
  `ctx.input.refresh` is false it must read local session state without
  making network requests. This path runs on app initialization.
- When `ctx.input.refresh` is true, `authorization(ctx)` also returns an HTTPS
  `link` for the QR code, optional ISO `publishedAt`, and optional localized
  `description`. Refresh may update the session.
- Returning `inputType: "apiKey"` selects the shared masked key input;
  `inputType: "cookie"` selects a masked Cookie input. Both use a website link
  instead of the QR-code form. `authorize(ctx)` still receives the entered
  value as `ctx.input.code`. The default input type remains `code`.
- `authorize(ctx)` receives `ctx.input.code` and returns
  `{authorized, expiresAt?, session?}`. `expiresAt` is an ISO date-time string.
  Use the server's expiry. Errors use `{error, errorKind, statusCode?}` and
  are shown through the shared feedback system.
- `download` and `test` receive the same session and may clear it if the
  server revokes access. Signing out clears this source's session locally.
- Never log codes, tickets, or secrets. The host additionally redacts known
  session values from messages and logs.

### Browser callback authorization

For sources with a local browser callback, `authorization(ctx)` may include
`browser` alongside its HTTPS `link` when `ctx.input.refresh` is true:

```javascript
browser: {
  port: 8801,
  origin: "https://source.example",
  callbackPath: "/bind",
  probes: {
    "/ping": {ok: true},
    "/health": {ok: true, bind: {bound: false}}
  }
}
```

The shared form offers browser authorization instead of a QR/code input. The
host listens on IPv4 loopback before opening the link. It serves the declared
GET probes and accepts one JSON POST at `callbackPath` from the exact HTTPS
origin, then calls `authorize(ctx)` with `ctx.input.callback`. The script must
validate the callback and verify credentials with its server before returning
`{authorized: true, session: {...}}`. Passwords and tokens belong in the session,
not in required form parameters. Startup status remains an offline operation.

The callback receiver closes on completion, cancellation or timeout. Closing
the authorization form cancels pending verification. Unsupported paths are
not forwarded to local application or game operations.

`ctx.crypto` exposes asynchronous operations, with no source-specific keys:

| Operation | Argument | Result |
| --- | --- | --- |
| `randomHex` | Byte count, 1–64 | Lowercase hex |
| `sha256` | `{data, encoding}` | Lowercase hex |
| `hmacSha256` | `{keyHex, data, encoding}` | Lowercase hex |
| `verifyEd25519` | `{publicKeyHex, message, signatureBase64}` | Boolean |
| `encryptChaCha20Poly1305` | `{keyHex, nonceHex, dataBase64, aadBase64}` | Base64 ciphertext and appended 16-byte tag |
| `decryptChaCha20Poly1305` | Same fields, with ciphertext and tag in `dataBase64` | Base64 plaintext |
| `decryptAesCbc` | `{keyHex, ivHex, dataBase64}`, 16-, 24- or 32-byte key, 16-byte IV, complete ciphertext blocks and PKCS7 padding | Base64 plaintext |

Hash input encoding is `utf8`, `hex`, or `base64`. Ed25519 messages are UTF-8.
ChaCha20-Poly1305 uses a 32-byte key and a 12-byte nonce. Scripts can use
`TextEncoder`, `TextDecoder`, `atob`, `btoa`, and `URL`; HTTP remains routed
through `ctx.http`.
