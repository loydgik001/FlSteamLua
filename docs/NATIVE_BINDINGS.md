# Steam 原生绑定

[English](NATIVE_BINDINGS.en.md)

Steam worker 调用 `native/steam_bridge/steam_bridge.h` 声明的 Windows x64 C ABI。`tool/ffigen.dart` 生成 `lib/src/third_party/steam_bridge.g.dart`，DLL 与生成器共享同一 header。

## 生成绑定

安装 Windows LLVM 并将 bin 加入 PATH。生成器通过 `clang -print-resource-dir` 找匹配的 C 头文件，ffigen 加载 libclang。安装项目依赖后执行：

```powershell
./scripts/build-environment.ps1 dart run tool/ffigen.dart
./scripts/build-environment.ps1 dart analyze --fatal-infos
```

header 改变后重新生成；函数 inclusion list 与 `NativeSteam` 实际调用对齐。改 header 和生成器，不手工改 `.g.dart`。生成 preamble 保留 bridge 原始 zlib 声明。

运行时从每 AppID worker 旁加载 `steam_bridge.dll`。LLVM/ffigen 仅用于开发，不是用户运行依赖。动态 DLL wrapper 使用实例方法，不添加仅适用静态函数的 RecordUse 或 native-assets tree-shaking map。

## 隔离 ABI 检查

fixture DLL 包含生产 header，提供确定的 bridge 响应。接口类型或 ABI 改动时，可在无需 Steam 的情况下运行对应检查：

```powershell
cmake -S test/achievements/fixtures -B build/steam_bridge_fixture -A x64
cmake --build build/steam_bridge_fixture --config Release
$env:FLSTEAMLUA_STEAM_BRIDGE_TEST_LIBRARY = (Resolve-Path build/steam_bridge_fixture/Release/steam_bridge_fixture.dll).Path
./scripts/build-environment.ps1 flutter test --no-pub --concurrency=1 test/achievements/native_steam_test.dart
```

fixture 用于 UTF-16 路径、UTF-8 文本、整数/浮点宽度、票据 buffer、轮询与句柄边界。缺少 fixture 路径时测试显式跳过；它验证 Dart facade 与 C ABI，不建立运行中 Steam 客户端兼容性。
