# Native Steam bindings

[中文](NATIVE_BINDINGS.md)

The Steam worker calls the Windows x64 C ABI in `native/steam_bridge/steam_bridge.h`. `tool/ffigen.dart` generates `lib/src/third_party/steam_bridge.g.dart`, with the DLL and generator sharing one header.

## Generating bindings

Install Windows LLVM and add its bin to PATH. The generator uses `clang -print-resource-dir` for matching C headers, and ffigen loads libclang. After installing project dependencies, run:

```powershell
./scripts/build-environment.ps1 dart run tool/ffigen.dart
./scripts/build-environment.ps1 dart analyze --fatal-infos
```

Regenerate after header changes and align the function inclusion list with actual `NativeSteam` calls. Edit the header/generator rather than `.g.dart`. Generated preambles retain original bridge zlib notices.

Runtime loads `steam_bridge.dll` beside the per-AppID worker. LLVM/ffigen are development dependencies only. Dynamic DLL wrappers use instance methods without RecordUse annotations intended for static functions or a native-assets tree-shaking map.

## Isolated ABI checks

The fixture DLL includes the production header and provides deterministic bridge responses. For interface-type or ABI changes, run its focused checks without Steam:

```powershell
cmake -S test/achievements/fixtures -B build/steam_bridge_fixture -A x64
cmake --build build/steam_bridge_fixture --config Release
$env:FLSTEAMLUA_STEAM_BRIDGE_TEST_LIBRARY = (Resolve-Path build/steam_bridge_fixture/Release/steam_bridge_fixture.dll).Path
./scripts/build-environment.ps1 flutter test --no-pub --concurrency=1 test/achievements/native_steam_test.dart
```

Fixtures address UTF-16 paths, UTF-8 text, integer/floating widths, ticket buffers, polling and handles. Tests explicitly skip without the fixture path. They establish the Dart facade and C ABI, not compatibility with a running Steam client.
