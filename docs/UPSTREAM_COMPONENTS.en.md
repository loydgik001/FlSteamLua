# Upstream UI components and local adaptations

[中文](UPSTREAM_COMPONENTS.md)

This document records fixed UI source baselines, application extensions and necessary local differences for maintenance and upstream synchronization. See [UI architecture](UI_ARCHITECTURE.en.md) for package responsibilities and [upstream sources](UPSTREAMS.en.md) for other sources and licenses.

## Fixed source baselines

| Source | Revision | Purpose |
| --- | --- | --- |
| [concord-net/FlClash](https://github.com/concord-net/FlClash) v0.9.6 | `dc3f620159197a3bfeb99f6d70185266d314de42` | Live activities, group tabs, log filters and wavy dashboard progress. |
| v0.9.6 `plugins/prism_ui` | `be311026e8951345a39a9152559aa924fd9dc021` | Incremental update to the segmented control, lens and glass rendering. |
| FlClash v0.9.5 | `deba70d80d2af509171f9c6465de9d14719f0399` | Reference for other desktop pages and component composition. |
| v0.9.5 `plugins/prism_ui` | `cae9a43572bddb9b20b9350ef7fde3f434a758c7` | Baseline for the complete package vendored in `packages/prism_ui`. |
| Earlier FlClash presentation adaptations | `7fd417fb9a9a277c6a9339a8ac87f907df7c25f7` | Source of some Flapp forms, records, glyphs, feedback and theme extensions; file headers retain their provenance. |

Prism and files adapted from FlClash retain their GPL-3.0 copyright and SPDX notices. The pinned baseline and individual file notices establish provenance; a historical migration checklist does not describe the current implementation.

## Application extension mapping

| Capability | Local location | Source or reason for extension |
| --- | --- | --- |
| Toolbars, search, forms and side-sheet composition | `packages/flapp_ui/lib/scaffold.dart`, `toolbar_search.dart`, `form_page.dart`, `form_row.dart`, `side_sheet.dart` | FlClash scaffold, search and form patterns with application labels, action groups and navigation interfaces. |
| Records and tables | `record.dart`, `record_table.dart` | FlClash record presentation with business providers removed, accepting game or log data. |
| Log levels and counts | `lib/features/logs/logs_page.dart` | Follows the FlClash v0.9.6 `ConditionFilterRow` layout with a Prism `SegmentedControl` or a menu in narrow windows. |
| Group tabs and management | `lib/app/presentation/group_tabs.dart`, `collection_groups.dart` | Adapts FlClash `lib/views/proxies/group_tabs.dart` for filtering content sources and games. The library's batch-management AppBar can create groups and add or remove selected games in one membership write. |
| Group-list boundary | `packages/flapp_ui/lib/scaffold.dart`, `edge_fade.dart` | Lists beneath a group strip use the shared transparent gradient and reserve matching space, keeping the first card fully visible and fading scrolling content smoothly. |
| Live activity capsule and cards | `lib/app/live_activities.dart`, `packages/flapp_ui/lib/live_activity_deck.dart` | Adapted from FlClash `lib/views/dashboard/widgets/live_status*.dart` and `lib/ui/percent_ring.dart`. The application supplies status data and task actions. |
| Task center | `lib/app/task_panel.dart`, `packages/flapp_ui/lib/stacked_card_list.dart` | The floating list fades at the top, scales and stacks cards at the bottom, and hit-tests their painted positions. Finished tasks swipe away horizontally while running tasks return to their position. Theme settings use preview choice rows to switch to a side sheet with the same task records and actions. |
| Modal background blur | `packages/flapp_ui/lib/modal_backdrop.dart` | Uses the sidebar's background blur strength and follows the modal animation. Prism's barrier retains dismissal and accessibility behavior while theme settings control the blur effect. |
| Task card swipe | `packages/flapp_ui/lib/swipe_dismissible_card.dart` | Cards stretch during a drag. Running tasks spring back in position and shape, while finished tasks leave before their space collapses. A window-wide fade allows cards to paint beyond the list column. The scrollbar's mouse region stays in the task column, and the existing barrier handles clicks outside it. |
| Dashboard progress | `packages/flapp_ui/lib/wavy_progress.dart` | Adapts FlClash `lib/views/dashboard/widgets/profiles.dart` for determinate progress. Storage breakdowns use Prism `ProportionBar` directly. |
| Dashboard, theme preview and transition | `dashboard_card.dart`, `theme_preview.dart`, `theme_transition.dart` | FlClash dashboard, MiniScreen and theme transition adapted to desktop windows and application lifecycle. |
| Code editing and documents | `code_editor.dart`, `code_forge_presentation.dart`, `markdown.dart` | FlClash EditorView and official CodeForge; Prism has no Markdown renderer or complete editor-host presentation. |
| Fixed-surface action buttons | `action_button.dart` | Prism buttons and surfaces composed for slots that cannot accommodate elastic painting. |
| Status, images, progress and business selectors | Corresponding Flapp extensions, `lib/app/presentation` and `lib/features` | Shared controls receive business data; application services retain Steam, save and transfer operations. |

CodeForge uses the official `9.10.0` Dart implementation. Original MIT notices and resources remain in `third_party/code_forge`. See its [local patches](../third_party/code_forge/PATCHES.md) for editor-host, context-menu, focus and presentation adaptations. The FlClash fork's Rust runtime is not included.

## Local Prism differences

Paths are relative to `packages/prism_ui`. The v0.9.6 Prism revision supplies `lib/segmented_control.dart`, `lib/segmented_control_boxes.dart`, `lib/lens_content.dart` and their glass dependencies in `lib/liquid_glass.dart`, `lib/liquid_glass_capture.dart` and `shaders/liquid_glass.frag`. The corresponding API changes in `lib/dialog.dart` and `lib/popup.dart` pass shadows and rims to glass shapes. Other components use the v0.9.5 Prism baseline.

The lens presentation in `lib/navigation_dock.dart` uses the updated `LensContent`, `LensGlass` and content-lighting interface, passing the floating surface color for sampling at glass edges. Navigation layout and press behavior retain their existing implementation.

| File or group | Difference and reason |
| --- | --- |
| `lib/app.dart` | Adds `themeTransitionBuilder` for the application's desktop lifecycle-aware transition while retaining Prism's default. |
| `lib/collapsible_section.dart` | Optional title counts and label styles for different business groups. |
| `lib/context_menu.dart`, `lib/popup.dart` | Propagate visible-item limits and update popup positioning dimensions during submenu expansion for long game menus and screen edges. Optional fixed footer actions and secondary-click submenus let the account shortcut menu retain its primary actions while scrolling the account list independently. |
| `lib/scroll.dart` | Reserves a stable desktop scrollbar content lane; explicit wrappers own their controller and avoid duplicate automatic bars. |
| `lib/dialog.dart`, `lib/form_sheet.dart`, `lib/side_sheet.dart` | Shared sheet scrollbar metrics; dialogs preserve content padding and reduced-motion behavior. |
| `lib/theme_data.dart`, `lib/dialog.dart`, `lib/side_sheet.dart`, `lib/snap_sheet.dart` | A theme backdrop builder composes application blur around the existing barrier for dialogs, forms, side sheets and Live Activity decks. |
| `lib/scaffold.dart`, `lib/context.dart` | Compact modal AppBars and body clearance use the same toolbar height, including custom toolbar heights. Flapp forms select appropriate top spacing for grouped sections and plain text. Media pages can use `ScaffoldBar.transparentBackground` to show artwork through the toolbar while preserving window control clearance and loading progress. |
| `lib/navigation_bar.dart`, `lib/sidebar.dart` | Selection surfaces, footer and reduced-motion options for desktop sidebar composition. |
| `lib/motion.dart`, `lib/page_transition.dart` | SpringCurve initial velocity and CardPageTransition for retained navigation stacks. |
| `lib/navigator.dart`, `lib/paged_sheet.dart` | Covered-page snapshots and card, fade or no-motion nested sheet routes. |
| `lib/null_status.dart` | Custom search-empty presentation and embedding empty states in existing scroll regions without another viewport. |
| `lib/text_field.dart` | Platform-specific cursor opacity animation instead of mobile behavior on desktop. |
| `lib/common_button.dart` | Clears the pressed state before a disabled button's child synchronizes, avoiding repeated notifications during build. |
| `lib/liquid_glass.dart` | Shared shader loading after the first raster frame, retaining Prism frost presentation while pending. |
| `shaders/liquid_glass.frag` | Merged GLES frost sampling loops with preserved sampling points and weights; explicit mip-0 captured backgrounds reduce compilation and repeated sampling work. |
| `lib/press_sparkle.dart`, `lib/liquid_glass.dart`, `lib/liquid_glass_capture.dart` | Preserve positional uniforms in shader order and handle SDK deprecation warnings at individual `setFloat` calls. |

Windows semantics-ID mapping belongs to the application desktop boundary, described in [UI architecture](UI_ARCHITECTURE.en.md).

## Maintenance

The local reference checkout lives at `references/FlClash` under Git's common directory, resolved consistently for ordinary checkouts and worktrees:

```powershell
$referenceRoot = Join-Path (git rev-parse --path-format=absolute --git-common-dir).Trim() 'references/FlClash'
$prismReference = Join-Path $referenceRoot 'plugins/prism_ui'
```

When synchronizing upstream, compare the pinned revision and local differences, retain interfaces the application still needs, and preserve original licenses. Update this table and corresponding file notices when the source baseline changes. Business-page behavior remains in its relevant usage guide.
