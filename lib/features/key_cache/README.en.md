# Database content sources

[简体中文](README.md)

Database sources declare `// @type database` and use JavaScript's `update`, `query` and `download` to fetch, parse and query key databases and generate Lua. `KeyCacheService` owns per-source configuration, encrypted database persistence, scheduling, cancellation and Steam metadata access. Online query sources declare `// @type query` and fetch game content on demand; repository templates belong to this type. JavaScript is the implementation language, not a third source type.

`KeyCacheService.readCache(sourceId)` returns a validated key view from the source's `query` entrypoint. `queryKeys` reads selected IDs, and `fetch(sourceId, appId, ...)` reads keys in bulk using game metadata and returns Lua content through the unified content-source contract. Keys, tokens and source metadata use explicit source IDs. Public app metadata remains independent of source credentials.

[DatabaseContentSourceAdapter](../content_sources/adapters/database_content_source.dart) connects the database service to the unified content-source interface, while [QueryContentSourceAdapter](../content_sources/adapters/query_content_source.dart) connects the online query service. The bundled FLS database gets its name from JS metadata and follows the same management workflow as other database sources.

Built-in database sources register at each initialization. Parameter configuration does not save copies of bundled scripts. Explicit script edits are persisted separately, and restoring a built-in script keeps its configuration and SQL data. Built-in sources can be disabled; sources you create or import can be deleted.

`ctx.storage` accesses the SQLCipher database in the isolate executing the current script. Records are indexed by source, collection and key. Database templates validate new data before staging bulk replacements, then commit data, statistics and the update timestamp in one transaction. `ctx.database` explicitly reads a complete SQL database snapshot, and returned `data` uses the same SQL storage transaction.

Only successful complete updates publish databases and update timestamps. Failed or cancelled updates preserve the previous state. Offline fetch uses cached game metadata and rejects network requests or metadata refresh; missing cached metadata is an error. Generating content does not save it into Steam automatically.

Import and DLC management share [DlcAttachmentService](../dlc_management/dlc_attachment_service.dart). It resolves unknown metadata, then queries relevant keys from the selected database source. DLCs sharing the base game's content can attach their AppID, while separate depots require every matching key. Unconfirmed entries and entries with missing keys cannot be selected. Preview re-evaluates selected entries and asks for confirmation after clearing invalid selections. Preview and commit both verify that generated Lua matches the selected DLC plan; failures contain only DLC and Depot IDs.

The unified content-source page creates blank sources or sources from templates and imports local JS files or URLs. Creation and import open the matching configuration. Cancelling creation removes only the newly created source; cancelling configuration after import keeps the imported source. The page owns editing, testing, updating, enabling and deleting sources, and import plans select sources per operation. Database sources provide Lua and do not claim standalone manifest-file capability. Script contracts are in [the database-source guide](../../../docs/editor_subscription_url_en.md) and [the content-source guide](../../../docs/editor_content_source_en.md).
