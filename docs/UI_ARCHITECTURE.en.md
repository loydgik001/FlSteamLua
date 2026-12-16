# UI architecture

[中文](UI_ARCHITECTURE.md)

FlSteamLua's interface combines Prism UI, Flapp UI and application pages. This document describes layer responsibilities, component selection and desktop integration. See [upstream components and adaptations](UPSTREAM_COMPONENTS.en.md) for source provenance and local differences.

## Packages and dependencies

```mermaid
flowchart LR
    App[Application pages and workflows] --> Prism[packages/prism_ui]
    App --> Flapp[packages/flapp_ui]
    Flapp --> Prism
```

| Location | Responsibility |
| --- | --- |
| `packages/prism_ui` | The complete vendored generic UI library: controls, layout, motion, themes, typography, shapes and surfaces. |
| `packages/flapp_ui` | Presentation capabilities absent from Prism and application UI extensions. |
| `lib/app`, `lib/features` | Page composition, business state, settings, persistence, tasks and navigation intent. |
| `lib/platform/desktop` | Windows windowing, lifecycle, accessibility and native integration. |

Pages use existing Prism capabilities directly and use Flapp where a capability is missing. Flapp may compose Prism, but does not forward its entire interface or depend on application services or generated application localization. Application `lib/` does not import Material or Cupertino directly; a Flapp extension may use a necessary SDK implementation internally for a real gap.

## Components, themes and text

Prism provides `AppTextStyle`, `AppShape`, `AppCorner`, `AppRadius` and `SurfaceLevel`. Pages reuse these types and semantic colors rather than maintaining parallel generic sizes, corners and surfaces. Resources and license notices remain with their owning packages.

Application text comes from `lib/l10n/app_zh.arb` and `app_en.arb`, accessed through generated `AppLocalizations`. Flapp receives the labels, data and callbacks it needs. Generic Prism labels use Prism's own localization interface.

Shared scaffolds own the toolbar, search and initial body inset. Each primary sidebar destination retains its own navigation stack. Secondary pages use their source page's Navigator; global entries such as tray actions use the root Navigator. Forms and side sheets retain their shared route's geometry, scrim, focus and dismissal behavior.

## Buttons in constrained layouts

Prism's elastic buttons paint beyond their resting bounds while pressed or dragged. Parent layouts must provide room for displacement and stretch, accounting for neighboring controls and ancestor clips.

Actions that cannot provide this room may use Flapp's `ActionButton`. It composes fixed-surface Prism buttons while preserving press, focus, disabled and callback semantics. A page can select `ActionButtonGroup` through `AppScaffold.actionGroupBuilder`; other groups retain the default Prism presentation. `SideSheetScaffold` does not expose this option.

## Tasks and activity cards

`TaskCenter` owns execution, progress, cancellation, retries and task history. `TaskActivity` is a pure Dart marker interface. A task holds its business description object while the task center maintains the set of activities currently presented.

`LiveActivityCard` and `LiveActivityDeck` provide card layout, paging and front-card visibility. The application's `LiveActivityBar` connects task titles, progress messages and cancellation. `TaskActivityPresenter<A>` receives the corresponding typed activity description and provides its glyph and animation. The application composition registers these implementations in `app/task_activity_registry.dart`.

Standard progress presentation lives in `features/tasks`. Extraction stages, descriptions and the Steam-to-folder animation live in `features/tools/extraction`. The protocol reports its own typed extraction phases, which the extraction service maps to business activity state. A new business implements its description and presenter in its own directory and registers it at the application entry. Actual operations update business stages; animation clocks drive only visual motion.

## State and lifecycle

UI packages render explicit state and invoke callbacks. Application services own filesystem, network, Steam and native operations. Animation holds are presentation state and do not replace actual success, failure or cancellation. Closing a page removes observation without automatically ending work accepted by a business service.

The application caches themes by appearance inputs and uses `PrismApp.themeTransitionBuilder` for its lifecycle-aware transition. Desktop integration coordinates background hiding, reduced motion and restoration; Prism's default theme transition remains independently available.

Windows uses `FlSteamLuaBinding` and `WindowsSemanticsUpdateBuilder` for single-view semantics updates. Moved or reappearing subtrees receive fresh native node IDs, with affected parent/child references updated together. Native actions map back to valid Flutter nodes before dispatch. This boundary adapter does not change component labels, actions, shapes or drawing implementations.

## Development checks

Generic control tests live in `packages/prism_ui/test`, UI extension tests in `packages/flapp_ui/test`, and application composition tests in root `test`. Analyze and test each package from its own directory, selecting scope by core behavior and actual impact. Commands are in [Windows development and debugging](DEBUGGING.en.md).

Wording and simple styles assessable from source need no routine screenshots. Use [optional visual validation](VISUAL_VALIDATION.en.md) when layout, clipping, animation timing or native interaction needs observation.
