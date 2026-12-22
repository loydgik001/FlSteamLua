# Architecture and Product Invariants

## UI package responsibilities

- Application pages use `package:prism_ui/prism_ui.dart` directly for capabilities Prism provides. They import `package:flapp_ui/flapp_ui.dart` only for actual extensions. There is no mandatory application-to-Flapp-to-Prism wrapper chain.
- `packages/prism_ui` is the complete vendored upstream package at the pinned revision. Prefer upstream capability before adding local code. A necessary patch stays small and is recorded with its source and reason.
- `packages/flapp_ui` contains capabilities absent from Prism and real application presentation extensions. It may depend on Prism. Its public entry point exports its own extensions, never Prism's barrel or the SDK's Material/Cupertino libraries.
- Do not move the old `lib/ui` wholesale into Flapp, wrap every Prism control under an old name, or retain duplicate token, animation, popup, input, or layout implementations. Adapt callers to Prism's real interface when Prism owns the capability.
- Material may be used inside a Flapp extension only when Prism lacks the required capability. Keep that implementation private and expose a purposeful typed interface; a renamed `Material*` export is not an extension.
- Neither UI package imports the root application's services, feature controllers, generated application localization, storage, or native bridge. Pass typed labels, data, callbacks, and explicit presentation state at the call site. The application owns business work and navigation decisions.
- `AppTextStyle`, `AppShape`, `AppCorner`, `AppRadius`, and `SurfaceLevel` have a single source in Prism. Flapp and the application reuse them rather than publishing parallel scales.

The package contract and selection examples are in [UI_ARCHITECTURE](../../docs/UI_ARCHITECTURE.md).

## Product invariants

- FlSteamLua targets Windows desktop. FlClash determines presentation and interaction patterns; Fluent-Steam-Lua is a functional reference where parity is requested.
- The library has exactly the two required tabs: Lua library first, Steam game library second. Preserve Lua import, drag/drop, context management, save management, and game actions.
- Content sources are one concept. Subscriptions, JavaScript scripts, and local content are source types, not separate top-level subscription and JavaScript tabs.
- There is no global active subscription. Selection and configuration belong to each source.
- Clicking a JavaScript source opens that source's configuration. Opening its editor is an explicit edit action.
- A presentation migration preserves working management and game functions. A new design does not authorize removing behavior.

## Data and state

- Validate untrusted files, network payloads, process arguments, persisted state, and user input once at their system boundary. Internal calls receive typed, trusted values without repeated null, range, or type guards.
- Do not add speculative fallback paths, catch-all wrappers, compatibility aliases, or legacy-data migrations. Before the first release, migration work requires an explicit request. For a later requested upgrade, establish the actual shipped format before designing a migration.
- Domain state records the real operation outcome. Minimum spinner durations, transition holds, and other presentation state stay local to the control that needs them. Do not rewrite domain state to smooth motion.
- Decide how a setting reaches its reader: immediate display update, explicit save/apply, or an existing restart workflow. Follow the owning service's semantics; moving a setting to another page does not change when it takes effect.

## Resource and process ownership

- Each operation, controller, subscription, timer, stream, and process has an explicit owner. A caller releases resources it creates; resources received from another owner follow the interface's ownership contract.
- Keep `State.dispose()` synchronous and call `super.dispose()` in that synchronous lifecycle. Work that must await process or service shutdown belongs in the owning service's `shutdown()` or `close()` flow.
- Pages submit operation intent and render state. Existing services own start, cancel, stop, and close; do not add a second lifecycle owner in a widget or provider.
- Close remains safe to call again. Once closure begins, a late asynchronous result must not resurrect the owned worker. Apply latest-intent semantics only to operations whose contract allows an earlier intent to be superseded; ordered writes remain ordered.
- Tests release owned resources and restore overridden global state. Observe completion futures or state changes rather than guessing a sleep duration.

## Native and protocol changes

- Keep protocol parsing and validation at the Dart/Rust/C++ process or FFI boundary. Pass parsed typed data internally.
- A protocol change checks its producer and consumer together: field names and types, encoding, errors, cancellation, completion, and ownership. Do not change only one end or double-encode JSON values.
- Verify the affected existing protocol tests and native build, in addition to Dart tests that consume the changed interface. A portable test cannot establish real Windows process, registry, Steam, or device behavior.
- Live Steam/game checks are low-frequency: one isolated smoke when needed, with another run only after a new change or concrete failure justifies it.
