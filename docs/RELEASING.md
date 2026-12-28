# 发布指南

[English](RELEASING.en.md)

本指南面向维护者，说明 Windows 产物、版本约定与 Gitee/GitHub 发布入口。开发环境见[Windows 开发与调试](DEBUGGING.md)。

## 版本与更新记录

`pubspec.yaml` 的语义版本、`lib/core/app_release.dart` 默认 appVersion、CHANGELOG 版本段和 `v<version>` annotated tag 保持一致；`+build` 是 Flutter build number。构建传入 `APP_VERSION`。

更新记录描述相对于上一稳定版的最终用户变化。新功能及其开发过程修正合成一项新增，已发布行为的缺陷列修复。中英文内容等价，应用内与发行页使用同一 CHANGELOG 版本段。

## 构建与检查

只构建 Windows 程序及其相邻运行文件时使用：

```powershell
./scripts/build-windows.ps1 -Configuration Debug
./scripts/build-windows.ps1 -Configuration Release
```

默认配置为 `Release`，输出分别位于 `build/windows/x64/runner/Debug` 和 `build/windows/x64/runner/Release`，无需 Inno Setup。启动调试会话和热重载使用 `debug-windows.ps1`，见[调试指南](DEBUGGING.md)。

完整发布包需要 PowerShell 7、固定 Flutter SDK、Rust、Git、Visual Studio C++ 和 Inno Setup，默认检查还使用 Python 和 Node.js。就绪后运行：

```powershell
./scripts/build-release.ps1
```

`dist` 生成 Windows x64 安装 EXE、便携 ZIP、源码 ZIP及三份 SHA-256 sidecar。脚本读取 pubspec 版本，执行发布检查，并调用 `build-windows.ps1 -Configuration Release` 构建程序与运行文件；`-SkipChecks` 只用于相关检查已完成的构建。`build-release.ps1` 仅构建本地产物，提交、推送和上传由下文的 `release-gitee.ps1` 执行。

脚本读取本机 `build.env`，未配置的工具自动查找。配置项和格式见[环境配置](DEBUGGING.md#开发环境)。CMake 和 Inno Setup 的命令行覆盖参数分别为 `-CMake` 和 `-InnoCompiler`。

Windows 构建通过 `--enforce-lockfile` 保持 `pubspec.lock` 的依赖版本与内容摘要。当前锁文件使用 `https://pub.flutter-io.cn`，GitHub CI 使用相同的 `PUB_HOSTED_URL`；本机使用其他依赖源时，先明确更新并验证锁文件，再发布。

发布测试清单 `scripts/release-tests.txt` 按本次相对于上个稳定版的核心行为及契约影响选择，包含版本/changelog 检查，不累积过去发布的历史测试。应用、Prism、Flapp 分别在自身上下文运行。单独执行清单可用 `scripts/test-flutter.ps1`；明确需要完整回归时使用 `-FullTests`。

## Gitee 认证与一键发布

主发布远端为 `gitee`：

```powershell
git remote add gitee git@gitee.com:LoyDgIk/FlSteamLua.git
git config remote.pushDefault gitee
```

已有远端无需重复添加。Git SSH 推送和 API token 是不同凭据。创建 [Gitee repository token](https://gitee.com/profile/personal_access_tokens)，选择项目和 `projects` 范围，再设置：

```powershell
pwsh -File ./scripts/set-gitee-token.ps1
```

脚本验证仓库写入权限，通过 Windows DPAPI 保存凭据于用户本地发布目录；`GITEE_ACCESS_TOKEN` 可覆盖该凭据。

核对版本、更新记录和工作区后发布：

```powershell
pwsh -File ./scripts/release-gitee.ps1 -Commit
```

`-Commit` 将全部非忽略的 tracked/untracked 工作纳入发布提交；已提交时省略，`-CommitMessage` 可指定说明。脚本构建并校验六份附件、按需提交、原子推送分支和 tag，再发布 CHANGELOG 与附件。

上传中断后可用 `-SkipBuild` 继续；它仍核对本地摘要、源码包、checkout 与 tag。已上传附件保留，只补缺失内容，冲突的大小或摘要会停止发布。

仅上传当前版本并保留历史附件时，给发布命令加上 `-KeepPreviousAttachments`。续传时需再次传入该参数。

## 分步发布与 GitHub

`tag-release.ps1` 检查干净工作区、版本、CHANGELOG 与 tag，默认推送 Gitee。`get-release-notes.ps1` 提取指定版本，`publish-gitee-release.ps1` 发布说明和附件。Gitee 默认只保留最新五版的附件（含 SHA-256 校验文件），在上传前删除更早版本的附件，保留发行记录和标签。

GitHub 项目为 `https://github.com/loydgik001/FlSteamLua`。需要同步时明确推送到独立 GitHub remote；Gitee 推送不触发 `.github/workflows/release.yml`，该工作流仅用于 GitHub tag 推送。

## 客户端更新

客户端默认检查 Gitee `LoyDgIk/FlSteamLua`，可切换 GitHub `loydgik001/FlSteamLua`；内核来源独立。Gitee 取降序发行列表并跳过 prerelease，GitHub 使用最新稳定发行。安装优先 x64 setup，其次便携 ZIP，不选自动源码包，且要求 SHA-256。Gitee 请求保持所选平台，不经 GitHub 镜像或失败后静默切换。
