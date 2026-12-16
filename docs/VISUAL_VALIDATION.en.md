# Optional visual validation

[中文](VISUAL_VALIDATION.md)

Visual validation addresses layout, clipping, pixels, animation timing or interaction that cannot reasonably be assessed from source, or an explicit rendering acceptance requirement. It is not required for every UI edit; wording and simple styles usually use source review, generation diagnostics and relevant checks.

## Choosing an approach

An existing debug session, focused manual observation or existing isolated scenario can establish the relevant behavior. Animation may use representative intermediate frames. Reuse existing approaches first; extend or add scenarios only for important behavior worth ongoing regression protection.

Isolated scenarios suit page states represented by controlled data and typed callbacks. Hover, drag, screen-reader and OS-focus behavior need direct observation; callbacks or static images do not establish those results. See [Windows development and debugging](DEBUGGING.en.md).

## Running isolated scenarios

Definitions live in `tool/visual_validation`, with matching Dart and JSON files. JSON `captures` identifies screenshots and `timeout_seconds` the runtime limit. Inspect available definitions, then run the single scenario needed:

```powershell
Get-ChildItem tool/visual_validation -Filter *.json
python scripts/validate-windows-ui.py --scenario library
```

The runner uses the project environment entry point to read `build.env` and locate Flutter, builds Windows Release, copies the runtime and executes hidden, then attempts to restore production `lib/main.dart` Release in `finally`. Run serially with other Windows builds to avoid shared-output replacement or locking.

Scenarios use production pages and shared components with isolated configuration, data and network dependencies. Typed callbacks, ScrollPosition and Navigator drive state; `RepaintBoundary.toImage` captures actual rendering without routine desktop input injection or focus changes.

## Artifacts and environment

Every run gets a separate directory:

```text
.temp/visual-validation/<scenario>/<run>/
  build.log
  runtime.log
  restore.log
  receipt.json
  runtime/
  output/
    render-result.json
    *.png
    fixture/
```

Process TEMP, TMP, APPDATA and LOCALAPPDATA point to isolated directories; `FLSTEAMLUA_VISUAL_OUTPUT` points to output. `FLSTEAMLUA_VISUAL_VALIDATION=1` prevents window display and activation. Only the copied runtime EXE gets a separate single-instance mutex name, leaving user instances untouched. Child environment changes do not affect the caller.

## Inspecting results

Open generated screenshots and check final or intermediate frames for the question under investigation, alongside `render-result.json` assertions and errors. Layout checks address obscured content, narrow windows and larger text; motion checks timing, async states compare positions, and edge/transparency problems inspect relevant pixels.

`receipt.json` records build, runtime, captures and production restoration. Any failed stage fails the run. If process termination fails, resolve it before restoring the build. After fixing a concrete issue, rerun affected scenarios only; unchanged work does not need repeated complete runs.

Validation records describe observed pages/states and identify relevant interactions not covered. Source review and isolated tests establish their own scope, not actual rendering or native-interaction observations.
