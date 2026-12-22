# Windows development and debugging

[中文](DEBUGGING.md)

This guide covers the Windows development environment, debugging entry point and common checks for FlSteamLua. Run commands from the repository root.

## Environment

The project uses a complete official Flutter SDK pinned to the same revision as the [Windows release workflow](../.github/workflows/release.yml):

| Component | Version or requirement |
| --- | --- |
| Flutter | `3.51.0-1.0.pre-702` |
| Framework commit | `340a150332b6239c4f92e815913ec5248fc5aa49` |
| Dart | `3.15.0-235.0.dev` |
| Operating system | Windows 10/11 x64 |
| PowerShell | 7 or later |
| Native toolchain | Visual Studio 2022 Desktop development with C++, Windows SDK and CMake |
| LAN engine | Rust (MSVC) |

Clone the official SDK, check out the pinned commit and copy the environment example. Replace the example SDK path with your local location:

```powershell
$flutterSdk = '..\flutter-sdk'
git clone -c core.longpaths=true https://github.com/flutter/flutter.git $flutterSdk
git -C $flutterSdk checkout --detach 340a150332b6239c4f92e815913ec5248fc5aa49
Copy-Item -LiteralPath 'build.env.example' -Destination 'build.env'
```

Set `FLUTTER_ROOT` in `build.env` to `..\flutter-sdk` or the actual SDK path, then install dependencies:

```powershell
./scripts/build-environment.ps1 flutter pub get
```

`build.env` is local configuration; Git retains only `build.env.example`. Values are literal strings. Quote paths containing spaces with single or double quotes; relative tool paths resolve from the repository root. Script arguments take precedence over configuration. Unconfigured tools use the inherited environment, PATH and standard installation discovery.

| Setting | Purpose |
| --- | --- |
| `FLUTTER_ROOT` / `FLUTTER_COMMAND` | SDK root or `bin/flutter.bat` entry point; Dart uses the same SDK. |
| `CARGO_COMMAND`, `CMAKE_COMMAND`, `INNO_COMPILER` | Cargo, CMake and Inno Setup compiler entry points. |
| `PYTHON_COMMAND`, `NODE_COMMAND` | Python and Node.js used by release checks. |
| `VISUAL_STUDIO_ROOT` / `VSWHERE_COMMAND` | Visual Studio directory or discovery tool; detected automatically when omitted. |

Other environment variables can configure dependency mirrors or proxies. Settings apply only while project scripts or tools run and are restored afterward, without changing the system environment or other projects. The Windows runner uses the SDK's default rendering backend.

## Starting and reloading

```powershell
./scripts/debug-windows.ps1
```

The script runs `lib/main.dart` as a Windows Debug application and prints its Dart Tooling Daemon (DTD) address. Keep the terminal open; press `r` for hot reload, `R` for hot restart and `q` to exit. The application is single-instance, so close an existing Release instance normally before starting Debug.

With the Dart/Flutter extensions installed in VS Code, use `Flutter: Change SDK` to select the same SDK as `build.env`, then select `FlSteamLua Windows Debug` and press F5. Other Dart debugging clients can use the printed DTD URI; it expires when the debug process exits.

The debugging entry uses existing application configuration and data. Its script sets process-local TEMP, TMP and PATH, restoring them on exit. Debug temporary files are stored under `.temp/windows-debug`.

## Analysis, tests and builds

Analyze the application:

```powershell
./scripts/build-environment.ps1 dart analyze --fatal-infos
```

Analyze local UI packages from their own directories. Select tests for affected core logic and behavior; wording or simple style changes usually need no dedicated test. `scripts/test-flutter.ps1` accepts a UTF-8 manifest with one repository-relative test path per line, covering application, Prism and Flapp test directories:

```powershell
./scripts/test-flutter.ps1 -ManifestPath .temp/selected-tests.txt
```

Create the manifest first and list the existing tests you need. Use `-FullTests` when a complete regression run is required. Package tests run in their owning package; application analysis does not establish analysis of dependency implementations.

Build the Windows Debug or Release application through:

```powershell
./scripts/build-windows.ps1 -Configuration Debug
./scripts/build-windows.ps1 -Configuration Release
```

`build-windows.ps1` defaults to `Release` and produces the application and its adjacent runtime files under `build/windows/x64/runner/Debug` or `build/windows/x64/runner/Release`. This entry point does not require Inno Setup. Use `debug-windows.ps1` above to start a debugging session with hot reload.

Build scripts derive the repository root from their own location and read `build.env`, so they work on other Windows computers and in different checkout directories. Specify a nonstandard CMake path in configuration or with `-CMake`.

Build the complete Windows installer, portable package, source archive and SHA-256 files through:

```powershell
./scripts/build-release.ps1
```

See the [release guide](RELEASING.en.md) for Inno Setup, version conventions and artifacts. Use [optional visual validation](VISUAL_VALIDATION.en.md) when rendering, animation or native interaction needs observation. Debug, Release and visual-scenario builds share Windows output directories and must run serially.
