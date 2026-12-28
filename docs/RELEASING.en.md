# Release guide

[中文](RELEASING.md)

This maintainer guide covers Windows artifacts, version conventions and Gitee/GitHub publication. See [Windows development and debugging](DEBUGGING.en.md) for the environment.

## Versions and changelog

The semantic version in `pubspec.yaml`, default appVersion in `lib/core/app_release.dart`, CHANGELOG section and annotated `v<version>` tag must match; `+build` is the Flutter build number. Builds pass `APP_VERSION`.

Changelog entries describe final user-visible differences from the preceding stable release. A new feature and its development-stage corrections form one addition; defects in shipped behavior are fixes. Chinese and English are equivalent, with one CHANGELOG section used in the application and release pages.

## Builds and checks

To build only the Windows application and its adjacent runtime files, use:

```powershell
./scripts/build-windows.ps1 -Configuration Debug
./scripts/build-windows.ps1 -Configuration Release
```

The default configuration is `Release`. Output goes to `build/windows/x64/runner/Debug` or `build/windows/x64/runner/Release`, without requiring Inno Setup. Use `debug-windows.ps1` to start a debugging session with hot reload; see the [debugging guide](DEBUGGING.en.md).

Complete release packages require PowerShell 7, the pinned Flutter SDK, Rust, Git, Visual Studio C++ and Inno Setup. Default checks also use Python and Node.js. Once these are available, run:

```powershell
./scripts/build-release.ps1
```

`dist` receives a Windows x64 installer EXE, portable ZIP, source ZIP and three SHA-256 sidecars. The script reads pubspec versions, runs release checks and calls `build-windows.ps1 -Configuration Release` to build the application and runtime files. Use `-SkipChecks` only after relevant checks have already passed. `build-release.ps1` only builds local artifacts; `release-gitee.ps1` below handles commits, pushes and uploads.

Scripts read local `build.env` and discover unconfigured tools automatically. See [environment configuration](DEBUGGING.en.md#environment) for settings and syntax. Command-line overrides for CMake and Inno Setup are `-CMake` and `-InnoCompiler`, respectively.

Windows builds use `--enforce-lockfile` to retain the dependency versions and content hashes in `pubspec.lock`. The current lockfile uses `https://pub.flutter-io.cn`, and GitHub CI sets the same `PUB_HOSTED_URL`. If a local environment uses another package source, explicitly update and verify the lockfile before releasing.

`scripts/release-tests.txt` selects core behavior and contracts affected since the preceding stable release, including version/changelog checks, rather than accumulating earlier release tests. Application, Prism and Flapp run in their own contexts. Run `scripts/test-flutter.ps1` separately for the manifest, or `-FullTests` for an explicitly required full regression.

## Gitee authentication and one-command release

The primary publication remote is `gitee`:

```powershell
git remote add gitee git@gitee.com:LoyDgIk/FlSteamLua.git
git config remote.pushDefault gitee
```

Do not re-add an existing remote. Git SSH and API tokens are separate credentials. Create a [Gitee repository token](https://gitee.com/profile/personal_access_tokens) for the project with `projects` scope, then configure:

```powershell
pwsh -File ./scripts/set-gitee-token.ps1
```

The script verifies repository write access and stores credentials in the user's local publishing directory through Windows DPAPI. `GITEE_ACCESS_TOKEN` can override them.

After reviewing versions, changelog and working tree, publish:

```powershell
pwsh -File ./scripts/release-gitee.ps1 -Commit
```

`-Commit` includes all tracked/untracked, non-ignored work in the release commit; omit it when already committed, or set `-CommitMessage`. The script builds, verifies six attachments, optionally commits, atomically pushes branch/tag, then publishes CHANGELOG and attachments.

Resume interrupted uploads with `-SkipBuild`. Local hashes, source archive, checkout and tag are still checked. Existing uploads remain; missing ones are added, while size/hash conflicts stop publication.

## Individual steps and GitHub

`tag-release.ps1` checks a clean tree, version, CHANGELOG and tag, pushing to Gitee by default. `get-release-notes.ps1` extracts a version and `publish-gitee-release.ps1` publishes notes and attachments. By default, Gitee publication keeps attachments and SHA-256 sidecars for the latest five releases. It deletes older attachments before uploading and retains the release records and tags.

To upload the current release and keep all previous attachments, pass `-KeepPreviousAttachments` to the release command. Pass it again when resuming.

The GitHub project is `https://github.com/loydgik001/FlSteamLua`. Synchronize explicitly through a separate GitHub remote. Gitee pushes do not trigger `.github/workflows/release.yml`; that workflow handles GitHub tag pushes only.

## Client updates

Clients default to Gitee `LoyDgIk/FlSteamLua`, with GitHub `loydgik001/FlSteamLua` selectable; kernel sources are separate. Gitee lists releases descending and skips prereleases, while GitHub uses latest stable. Installation prefers x64 setup, then portable ZIP, excludes automatic source archives and requires SHA-256. Gitee requests stay on the selected platform without GitHub mirrors or silent fallback.
