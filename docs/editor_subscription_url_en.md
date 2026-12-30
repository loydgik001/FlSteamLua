# Database content sources

Database sources declare their type with `// @type database`. JavaScript owns fetching, decoding, querying data and generating Lua. The app stores each source's database and configuration and provides HTTP, shared crypto operations and Steam game metadata. Manual updates and scheduled tasks run the same script. JavaScript is the implementation language; the two source types are database and online query.

A database source persists data and implements `update`, `query` and `download`. Online query sources declare `// @type query` and fetch game content by AppID on demand. Repository templates are online query sources: they fetch Lua or manifests and take `repository` (`owner/repo`) and the optional password parameter `token` (GitHub Token) through source configuration. Missing, duplicate or unsupported `@type` declarations are rejected.

## Upgrading from 0.1.47 or earlier

The old URL subscription configuration and JSON key caches are no longer read. If an upgrade makes the database-source configuration incompatible, the app asks for confirmation. Choosing **Not now** keeps `data/key-cache-subscriptions.json`, and database sources cannot load until the configuration is handled. Choosing **Remove old configuration** deletes that file and reloads the built-in database sources. Custom sources and their parameters must be configured again. This action does not delete saved databases or script files.

The configuration file is in the current storage directory. The default location is `%LOCALAPPDATA%\FlSteamLua`; use the location in app settings if you configured a custom directory.

For query scripts you imported or edited, add the type declaration described in [the content-source guide](editor_content_source_en.md#upgrading-old-query-scripts).

## Configuration and entrypoints

Each database source has its own name, script, parameters, enabled state and update interval. Declare parameters with `// @param`; configured values are available in `ctx.params`. Parameters and databases are isolated per source.

The content-source page's add menu creates blank database sources, blank online query sources and sources from templates. It also imports local JS files or URLs. Creation and import open the matching configuration, with an explicit action to edit the script. Cancelling creation removes only the source just created; cancelling configuration after an import keeps the imported source. The bundled FLS database uses the name from its script metadata and follows the normal database-source configuration, editing, testing and update workflow.

Built-in database sources register from bundled scripts at every initialization. Source configuration stores the name, parameters, enabled state and update interval. Explicit edits to built-in scripts are stored separately. Restoring a built-in script removes only that edit and keeps its configuration and database. Built-in sources can be disabled; deletion applies to sources you create or import.

| Entrypoint | Invocation | Result |
| --- | --- | --- |
| `async function update(ctx)` | Manual update, connection test or scheduled update | `{statistics}` |
| `async function query(ctx)` | Read cached keys or query selected IDs | `{depotKeys, appTokens}` |
| `async function download(ctx)` | Fetch Lua for a selected AppID | `{filename, content, logs}` |

Return JSON-serializable objects. Report failures with `throw new Error("Brief reason")`; keep keys, tokens, cookies and private response bodies out of errors, logs and published examples. Each invocation gets a new `ctx`. Persistent state lives in the source's database.

## Viewing database details

Right-click a database source on the content-source page and choose **Database details** to open its side sheet. The sheet shows the source's locally committed record counts and collection statistics, the numbers added, removed, changed and skipped in the last successful update, and the update time. Disabled sources can also be inspected. A source with no successful update shows empty data.

Refresh only rereads local statistics. It does not run the source script or download new data. Use the database source's update action to fetch new data.

Record value size counts the UTF-8 bytes of stored JSON values, excluding record keys and database overhead. File size covers the SQLite main file shared by all database sources, excluding the WAL file. It does not represent the disk space used by just the selected source.

## Indexed storage and transactions

Successful database-source updates create or replace data in a SQLCipher encrypted database, whose key is protected by Windows DPAPI. Records are indexed by source, collection and key. The script defines collection names and JSON value structures; the host provides generic storage operations. Each call runs JavaScript independently and releases its runtime on completion.

Use `await` with each `ctx.storage` method:

| Method | Result and purpose |
| --- | --- |
| `get(collection, key)` | `{found, value}` for one key |
| `getMany(collection, keys)` | A map containing only matching records, read in bulk through the index |
| `all(collection)` | The complete map, loaded when needed |
| `count(collection)` | The number of saved records |
| `replace(collection, records)` | Stage a complete collection replacement and return `{total, added, removed, changed}` |

`replace` writes batches of at most 2,000 records internally. All replacements belong to one update transaction. Reads continue to use previously committed data. When the script succeeds and its result passes validation, data, statistics and the update timestamp commit together. Errors or cancellation preserve the committed version. Indexed reads and bulk writes run in the isolate executing this JavaScript call.

## Updating the database

Fetch and validate all new data before calling `replace`. Database templates use the `depotKeys` and `appTokens` collections:

```javascript
// @id example-database
// @name Example database
// @type database
// @provides lua
// @param depotKeysUrl type=text label="Depot keys URL" required=true
// @param tokenKeysUrl type=text label="App tokens URL" required=true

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

The example assumes that both services already return normalized maps. A real script validates remote structure, normalizes valid records and counts skipped entries before staging replacements. It sets each request's URL and headers and handles decoding or decryption itself.

Both `statistics.depotKeys` and `statistics.appTokens` contain five nonnegative integers: `total`, `added`, `removed`, `changed`, `skipped`. Compare the new tables with the last successfully persisted data. Completion summaries use these statistics.

`ctx.database` is a synchronous property for explicitly reading a complete SQL database snapshot. Its first access loads all data for the current source. Changes affect only the current call's local object. Scripts may return `{data, statistics}`, with `data` saved through the same SQL storage transaction. Reading a complete snapshot loads the whole database into JavaScript; use indexed methods for large datasets. Saving script text and parameters does not download data.

## Querying a standard view

`query` converts the source's database into the shared key view without making network requests. This example assumes that the source has already validated both tables:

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

| Field | ID | Value |
| --- | --- | --- |
| `depotKeys` | Positive decimal DepotID string, up to uint32 | A 64-character hexadecimal key |
| `appTokens` | Decimal AppID string, up to uint32 | A canonical decimal uint64 string |

Keep tokens and GIDs as strings; do not pass them through JavaScript `Number`. The script normalizes network data. The app strictly validates the `query` result, including invalid values and different string IDs that normalize to the same ID.

Use `ctx.input.depotIds` and `ctx.input.appIds` to query selected IDs. Bulk reads use the index without scanning the full table. Return the full view when filters are absent. Reading one source must not affect another. Database templates validate the records they read and reject duplicate normalized IDs, damaged keys or invalid tokens.

## Generating Lua

`download` receives `ctx.params.appid` and `dlcIds`, `pinManifests`, `refreshMetadata` in `ctx.input`. Return that AppID's `.lua` filename, nonempty Lua content in `content` and a string array in `logs`. `encoding` defaults to `text`; use `base64` to return encoded Lua content.

Import and DLC management use the same attachment rules. Import resolves unknown DLC metadata before querying relevant AppIDs and DepotIDs from the selected database source, and management checks the DLC entries it has retrieved against the same rules. DLCs sharing the base game's content can attach their AppID directly. DLCs with separate depots need every required Depot key. Entries with unconfirmed metadata or missing keys cannot be selected. The picker shows the missing DepotIDs, and Select all includes only attachable entries.

Changing the Lua source clears DLC selections and existing previews. Preview rechecks selected entries, clears invalid selections and stops until the user confirms a new selection. Generated Lua must contain each selected DLC AppID and its required Depot keys; preview and commit both validate it. Errors list only DLC and Depot IDs. With no DLC selected, the main-game preview can continue while public metadata is still loading.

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

This is a basic generator. The built-in templates read app tokens and game metadata, select DLC, and fetch keys in bulk for the actual AppIDs and DepotIDs. They also handle missing-key messages and manifest pins. Match keys by DepotID and tokens by AppID; a DLC AppID is not generally a DepotID. DLCs sharing the base game's content can include only their AppID, while DLCs with separate depots need all required keys.

`ctx.steam.getAppInfo(appId, {accessToken, refresh})` returns:

```json
{
  "appId": 100000,
  "name": "Example game",
  "depots": [{"depotId": 100010, "appId": 100000, "name": "Content", "dlcAppId": null, "hasContent": true, "manifestGid": "1234567890123456789"}],
  "dlcAppIds": []
}
```

`manifestGid` is a decimal string or `null`. `hasContent` indicates published depot content, including other branches, encrypted manifests, and content supplied by another AppID. A registered ID with no content has `hasContent: false`. Use this flag when checking required DLC keys so placeholder depots do not require a key.

`refreshMetadata: false` means offline generation: only cached game metadata is available; HTTP requests and metadata refresh fail, and missing metadata is reported. Generating Lua does not write to Steam directly. Import and save remain explicit user actions.

## Host APIs and runtime limits

Available APIs are `ctx.http.get`, `ctx.http.post`, `ctx.crypto`, `ctx.log`, `ctx.now`, `ctx.locale` and JavaScript `JSON`, `URL`, `TextEncoder`, `TextDecoder`, `atob`, `btoa`. There is no Node.js filesystem or browser DOM.

HTTP supports `http`/`https`. Options include string-valued headers, `responseType` (`text`, `json`, `base64`), `timeout` in seconds, `maxBytes` and `allowNonSuccess`. POST takes `body` and optional `contentType`. Requests default to 60 seconds and accept 1–300 seconds; each response is limited to 128 MiB. Non-2xx responses throw by default. Set `allowNonSuccess: true` to inspect the status yourself. JSON is available in `response.data`, binary data in `response.base64`, and text in `response.text`.

Shared async crypto helpers include `sha256`, `hmacSha256`, Ed25519, ChaCha20-Poly1305, AES-CBC and AES-GCM. See the [JavaScript content-source guide](editor_content_source_en.md) for argument contracts. Put source-specific format and protocol handling in the script.

The outer invocation timeout is five minutes, the synchronous QuickJS limit for database sources is 30 seconds, and the heap limit is 256 MiB. The database-source budget allows processing whole databases; online query sources use a five-second budget. Use asynchronous requests and avoid busy-waits, endless loops and database dumps in logs. An interval of zero disables scheduled updates while allowing manual updates. Disabled sources cannot update, query or generate content.
