# Testing and Completion

## Purpose and priority

- Tests protect core logic, important behavior, and material system-boundary contracts. Add or change a test only to protect one of these or prevent a concrete regression. Test quality and defect detection take priority over test count, coverage targets, and mirroring edited files.
- Do not add dedicated tests for text, translation wording with unchanged localization contracts, comments, formatting, or simple style adjustments. Review the diff and use relevant existing tooling. A changed file does not automatically need a new test.
- Reuse an existing meaningful test before adding one. Do not duplicate coverage, assert source text or private implementation details, or build fixtures and test infrastructure for a low-impact edit.
- Time spent writing and maintaining tests must not exceed time spent implementing the requested feature. If the proposed test work would exceed that budget, narrow it to the core behavior and reuse existing checks; do not sacrifice assertion quality to add more cases.
- Do not refactor or repeatedly modify production code merely to satisfy an unnecessary test. First check whether a failure exposes a real defect against the requested behavior. Fix real defects; update or remove obsolete expectations instead of making the product conform to them.
- Unnecessary test writing, reruns, and test-only rework must not delay development. Once meaningful checks pass, continue to completion. Broaden or repeat verification only after a relevant edit, an unresolved failure, an explicit requirement, or a concrete uncovered risk.

## Commands and scope

- Run `dart analyze --fatal-infos` after code changes. Do not weaken it to `--no-fatal-infos`, suppress new diagnostics globally, or exclude first-party application/extension code to make it pass.
- Run `dart format --output=none --set-exit-if-changed` on the changed first-party Dart files. Format only the affected scope; avoid unrelated vendor formatting.
- Flutter tests use `flutter test`. Select the smallest existing scope that checks affected core behavior or a concrete regression risk. Do not automatically run every mirrored file, feature, direct consumer, and shared-component suite for each change.
- Resolve dependencies with `flutter pub get` in the affected package/application when dependency manifests or the lock file changed. Dependency resolution is not a replacement for analysis or tests.
- Analyze changed package code in its own package context; root analysis does not traverse every path dependency implementation. Run package or application-consumer tests only where the change affects important behavior, and avoid duplicating the same verification in both scopes.
- Existing toolchains and repository scripts determine build commands. Read their README/configuration rather than inventing a tool or disabling native hooks.

| Changed area | Select checks by affected behavior and risk |
| --- | --- |
| `lib/`, application `test/` | Fatal-info analysis and changed-file formatting; targeted existing tests for affected core logic or important behavior. Text and simple style edits do not require dedicated tests. |
| `packages/prism_ui` | Package analysis and source/provenance comparison; focused existing package or application tests for affected important behavior. Visual checks follow the conditional rule below. |
| `packages/flapp_ui` | Package analysis; focused existing package or application tests where the extension changes important behavior. |
| `lib/l10n/*.arb`, `l10n.yaml` | `flutter gen-l10n`, generator diagnostics, and analysis. Existing localization tests when keys, placeholders, or localization behavior change; wording-only edits need no dedicated test. |
| `native/lan_transfer_engine` | Rust tests and Clippy checks, plus Dart protocol/client consumers when the interface changes. |
| `native/steam_bridge`, `native/cloud760_tool`, `native/store_native_host` | The affected native build and existing bridge/protocol/worker checks; Dart consumers when their contract changes. |
| `windows/` or desktop integration | The relevant Windows build and targeted lifecycle/interaction checks. |
| `scripts/` or packaging configuration | Existing affected script tests and the corresponding build/package result. |
| CI workflow | Local checks for the invoked scripts; only the actual CI run establishes workflow success. |
| Documentation only | Review links, paths, commands, and consistency; no unrelated application test/build requirement. |

This table routes relevant checks; it is not a requirement to add a test or run every listed check for every edit. Keep checks proportional to the actual change. Do not repeatedly run full suites or screenshot scenarios after unchanged code. Reuse a valid earlier result until a relevant edit invalidates it.

## Test behavior

- When a test is warranted, test observable behavior through the interface callers use. Cover async failure or disposal paths when they are part of the important behavior or concrete regression risk; do not mechanically multiply cases for every method. Avoid tests that merely repeat implementation text or lock a private decomposition.
- Reuse existing typed fakes and fixtures. Host tests do not start a real Steam session, game, worker with user data, or change system settings.
- Dispose owned containers/controllers/streams, cancel timers, restore global overrides, and remove task files in teardown/finally. A resource passed into a widget remains the caller's unless its interface says otherwise.
- Await the actual operation or state transition. Use bounded explicit pumps for animation and timer boundaries, not arbitrary sleeps or `pumpAndSettle` on an endless animation.
- Pass platform decisions through an existing test interface when a host-independent case needs another platform's layout. A debug platform override does not replace real Windows registry, process, FFI, or OS-focus behavior.
- For cross-language protocol changes, verify both producer and consumer and update the corresponding protocol fixtures together.

## Optional runtime and visual verification

- Visual validation is not a default completion gate for UI changes. Run it when the user requests it or the relevant rendering or interaction cannot be reasonably assessed from code. A change to layout, style, or an interaction alone does not require a screenshot scenario or Windows Release build.
- Animation timing and motion may justify inspecting representative intermediate frames when that observation helps establish the changed behavior. Do not add visual checks or scenarios otherwise.
- Reuse an existing debug session for useful feedback under [hot reload](flutter-hot-reload.md). Do not launch an app, require a reload, or build Release just because an executable Dart file changed.
- When visual validation is needed, follow [visual validation](flutter-visual-validation.md) and [the Windows runner](../../docs/VISUAL_VALIDATION.md). Prefer an existing affected scenario or a focused manual observation; add a reusable scenario only when it protects important behavior worth checking again.
- For runner-based checks, run only selected scenarios through `python scripts/validate-windows-ui.py --scenario <name>` and open the generated screenshots. Inspect relevant animation frames, asynchronous positions, or clipping pixels. Callback-driven scenarios do not establish real hover, drag, or OS focus behavior.
- Windows builds remain serial. If the visual runner is used, confirm it restored the production `lib/main.dart` Release before completion. Captures, fixtures, logs, and receipts stay under `.temp/visual-validation/`.
- Use one isolated live Steam/game smoke only when necessary. Another live run needs a new concrete reason.
- Report meaningful command results, failures, and material unverified behavior. An optional check outside the selected scope is not a failure or unfinished work. Do not equate compilation, source inspection, or tests with rendered FlClash parity or unperformed real-machine acceptance.
