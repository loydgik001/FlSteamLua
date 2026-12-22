# Windows 开发与调试

[English](DEBUGGING.en.md)

本文说明 FlSteamLua 的 Windows 开发环境、调试入口和常用检查命令。所有命令在仓库根目录执行。

## 开发环境

项目使用完整官方 Flutter SDK，固定版本与 [Windows 发布工作流](../.github/workflows/release.yml)一致：

| 项目 | 版本或要求 |
| --- | --- |
| Flutter | `3.51.0-1.0.pre-702` |
| Framework commit | `340a150332b6239c4f92e815913ec5248fc5aa49` |
| Dart | `3.15.0-235.0.dev` |
| 操作系统 | Windows 10/11 x64 |
| PowerShell | 7 或更新版本 |
| 原生工具链 | Visual Studio 2022 Desktop development with C++、Windows SDK、CMake |
| 局域网引擎 | Rust (MSVC) |

从官方仓库克隆 SDK，检出固定 commit，并复制环境配置样例。示例 SDK 路径可替换为本机位置：

```powershell
$flutterSdk = '..\flutter-sdk'
git clone -c core.longpaths=true https://github.com/flutter/flutter.git $flutterSdk
git -C $flutterSdk checkout --detach 340a150332b6239c4f92e815913ec5248fc5aa49
Copy-Item -LiteralPath 'build.env.example' -Destination 'build.env'
```

在 `build.env` 中将 `FLUTTER_ROOT` 设为 `..\flutter-sdk` 或实际 SDK 路径，然后安装依赖：

```powershell
./scripts/build-environment.ps1 flutter pub get
```

`build.env` 是本机配置，Git 只保留 `build.env.example`。值为字面字符串，可用单引号或双引号包围含空格的路径；相对工具路径从仓库根目录解析。脚本参数优先于配置，未配置的工具使用现有环境、PATH 和标准安装位置查找。

| 配置项 | 用途 |
| --- | --- |
| `FLUTTER_ROOT` / `FLUTTER_COMMAND` | SDK 根目录，或 `bin/flutter.bat` 入口；Dart 使用同一 SDK。 |
| `CARGO_COMMAND`、`CMAKE_COMMAND`、`INNO_COMPILER` | Cargo、CMake 和 Inno Setup 编译器入口。 |
| `PYTHON_COMMAND`、`NODE_COMMAND` | 发布检查使用的 Python 和 Node.js 入口。 |
| `VISUAL_STUDIO_ROOT` / `VSWHERE_COMMAND` | Visual Studio 目录或发现工具；不指定时自动查找。 |

还可配置依赖镜像、代理等普通环境变量。配置只在项目脚本或工具运行期间生效，结束后恢复调用环境，不改动系统环境或其他项目。Windows runner 使用 SDK 的默认渲染后端。

## 启动与热重载

```powershell
./scripts/debug-windows.ps1
```

脚本启动 `lib/main.dart` 的 Windows Debug 应用，输出 Dart Tooling Daemon（DTD）地址。保留终端后，按 `r` 热重载、`R` 热重启、`q` 退出。应用采用单实例运行；启动 Debug 前应正常退出已打开的 Release 实例。

在 VS Code 中安装 Dart/Flutter 扩展后，先通过 `Flutter: Change SDK` 选择与 `build.env` 相同的 SDK，再选择 `FlSteamLua Windows Debug` 并按 F5。其他 Dart 调试客户端可使用终端打印的 DTD URI；调试进程退出后原 URI 失效。

调试入口使用现有应用配置和数据。脚本临时设置进程的 TEMP、TMP 和 PATH，退出后恢复原值；调试临时文件位于 `.temp/windows-debug`。

## 分析、测试与构建

应用静态分析：

```powershell
./scripts/build-environment.ps1 dart analyze --fatal-infos
```

本地 UI 包在各自目录分析。测试按受影响的核心逻辑和行为选择，文案或简单样式调整通常不需要专门测试。`scripts/test-flutter.ps1` 可读取 UTF-8 测试清单，每行是仓库相对路径，支持应用、Prism 和 Flapp 三个测试目录：

```powershell
./scripts/test-flutter.ps1 -ManifestPath .temp/selected-tests.txt
```

先创建清单并列入需要运行的已有测试。`-FullTests` 用于明确需要完整回归的情况。UI 包测试在对应包内运行，避免把应用分析结果当作依赖包的分析结果。

Windows Debug 和 Release 程序使用以下入口构建：

```powershell
./scripts/build-windows.ps1 -Configuration Debug
./scripts/build-windows.ps1 -Configuration Release
```

`build-windows.ps1` 默认使用 `Release`，生成程序及其相邻运行文件，分别输出到 `build/windows/x64/runner/Debug` 和 `build/windows/x64/runner/Release`；此入口无需 Inno Setup。启动调试会话及热重载使用上文的 `debug-windows.ps1`。

构建脚本从自身位置确定仓库根目录，读取 `build.env`，可在其他 Windows 电脑和不同目录中使用。非标准 CMake 路径可通过配置或 `-CMake` 指定。

完整的 Windows 安装包、便携包、源码包及 SHA-256 文件使用以下入口构建：

```powershell
./scripts/build-release.ps1
```

发布所需的 Inno Setup、版本约定和产物说明见[发布指南](RELEASING.md)。实际渲染、动画或原生交互需要确认时，可使用[按需视觉验证](VISUAL_VALIDATION.md)。调试、Release 和视觉场景构建共用 Windows 输出目录，应串行运行。
