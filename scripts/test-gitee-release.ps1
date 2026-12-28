#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$tempRoot = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
$fixture = Join-Path $tempRoot ('flsl-release-' + [Guid]::NewGuid().ToString('N'))
$checkout = Join-Path $fixture 'checkout'
$meridian = Join-Path $fixture 'meridian'
$bare = Join-Path $fixture 'remote.git'
$originalToken = $env:GITEE_ACCESS_TOKEN
$gitExecutable = (Get-Command git -CommandType Application | Select-Object -First 1).Source

function git {
    if ($args[0] -eq 'remote' -and $args[1] -eq 'get-url') {
        $global:LASTEXITCODE = 0
        return 'git@gitee.com:fixture/FlSteamLua.git'
    }
    & $gitExecutable @args
}

function Invoke-FixtureGit {
    param([Parameter(ValueFromRemainingArguments)][string[]]$Arguments)
    $output = & $gitExecutable @Arguments
    if ($LASTEXITCODE -ne 0) { throw "Fixture Git failed: $($Arguments[0])" }
    $output
}

function Initialize-FixtureRepository {
    Invoke-FixtureGit init -b master | Out-Null
    Invoke-FixtureGit config user.name 'Release fixture'
    Invoke-FixtureGit config user.email 'fixture@example.invalid'
    Invoke-FixtureGit config core.autocrlf false
    Invoke-FixtureGit config core.hooksPath (Join-Path $fixture 'no-hooks')
}

function Invoke-RestMethod {
    param($Uri, $Headers, $TimeoutSec)
    if ($Uri -ne 'https://gitee.com/api/v5/repos/fixture/FlSteamLua' -or
        $Headers.Authorization -ne 'Bearer fixture-token') { throw 'Unexpected API request in fixture.' }
    [pscustomobject]@{ permission = [pscustomobject]@{ push = $true } }
}

function Write-FixturePackages {
    $names = @('windows-x64-setup.exe', 'windows-x64.zip', 'source.zip')
    foreach ($suffix in $names[0..1]) {
        [IO.File]::WriteAllText((Join-Path $checkout "dist/FlSteamLua-1.2.3-$suffix"), 'fixture package')
    }
    $archivePath = Join-Path $checkout 'dist/FlSteamLua-1.2.3-source.zip'
    if (Test-Path -LiteralPath $archivePath) { Remove-Item -LiteralPath $archivePath }
    $archive = [IO.Compression.ZipFile]::Open($archivePath, 'Create')
    try {
        foreach ($file in (Invoke-FixtureGit ls-files --recurse-submodules)) {
            [IO.Compression.ZipFileExtensions]::CreateEntryFromFile($archive, (Join-Path $checkout $file), $file) | Out-Null
        }
    } finally { $archive.Dispose() }
    foreach ($suffix in $names) {
        $file = Get-Item -LiteralPath (Join-Path $checkout "dist/FlSteamLua-1.2.3-$suffix")
        $digest = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
        [IO.File]::WriteAllText("$($file.FullName).sha256", "$digest  $($file.Name)`n")
    }
}

function Assert-Failure {
    param([scriptblock]$Action, [string]$Message)
    try { & $Action; throw 'Expected failure was not raised.' }
    catch { if ($_.Exception.Message -notlike $Message) { throw } }
}

try {
    New-Item -ItemType Directory -Path $checkout,(Join-Path $checkout 'scripts'),(Join-Path $checkout 'lib/core'),(Join-Path $checkout 'extensions/steam-store'),(Join-Path $checkout 'third_party/editor/lib'),(Join-Path $checkout 'packages/flapp_ui/lib'),(Join-Path $checkout 'packages/prism_ui/lib'),(Join-Path $checkout 'dist') | Out-Null
    foreach ($name in @('release-gitee.ps1', 'tag-release.ps1', 'get-release-notes.ps1', 'get-source-files.ps1', 'gitee-auth.ps1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $checkout 'scripts')
    }
    [IO.File]::WriteAllText((Join-Path $checkout 'scripts/publish-gitee-release.ps1'), @'
param($Repository, $Tag, $NotesPath, $Files, [switch]$KeepPreviousAttachments)
if ($Repository -ne 'fixture/FlSteamLua' -or $Tag -ne 'v1.2.3' -or $Files.Count -ne 6) { throw 'Invalid publish arguments.' }
if ((Get-Content -LiteralPath $NotesPath -Raw -Encoding utf8).Trim() -ne '- 测试发布') { throw 'Invalid release notes.' }
Add-Content -LiteralPath 'dist/published.log' -Value $KeepPreviousAttachments.IsPresent
'@)
    [IO.File]::WriteAllText((Join-Path $checkout '.gitignore'), "/dist/`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'pubspec.yaml'), "version: 1.2.3+4`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'lib/core/app_release.dart'), "const appVersion = String.fromEnvironment('APP_VERSION', defaultValue: '1.2.3');`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'CHANGELOG.md'), "## [1.2.3] - 2026-11-10`n`n- 测试发布`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'extensions/steam-store/manifest.json'), "{`"manifest_version`":3}`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'third_party/editor/lib/editor.dart'), "const editorVersion = 'fixture';`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'packages/flapp_ui/lib/flapp_ui.dart'), "const flappVersion = 'fixture';`n")
    [IO.File]::WriteAllText((Join-Path $checkout 'packages/prism_ui/lib/prism_ui.dart'), "const prismVersion = 'fixture';`n")
    New-Item -ItemType Directory -Path (Join-Path $checkout '.vscode') | Out-Null
    [IO.File]::WriteAllText((Join-Path $checkout '.vscode/launch.json'), '{"configurations":[]}')
    New-Item -ItemType Directory -Path (Join-Path $meridian 'crates/engine/src') -Force | Out-Null
    [IO.File]::WriteAllText((Join-Path $meridian 'Cargo.toml'), "[workspace]`n")
    [IO.File]::WriteAllText((Join-Path $meridian 'crates/engine/src/main.rs'), "fn main() {}`n")
    Push-Location -LiteralPath $meridian
    try {
        Initialize-FixtureRepository
        Invoke-FixtureGit add --all
        Invoke-FixtureGit commit -m 'Meridian fixture' | Out-Null
    } finally { Pop-Location }
    Invoke-FixtureGit init --bare $bare | Out-Null
    Push-Location -LiteralPath $checkout
    try {
        Initialize-FixtureRepository
        $meridianUrl = 'file:///' + $meridian.Replace('\', '/')
        Invoke-FixtureGit -Arguments @('-c', 'protocol.file.allow=always', 'submodule', 'add', '--name', 'meridian', $meridianUrl, 'third_party/meridian') | Out-Null
        $localUrl = 'file:///' + $bare.Replace('\', '/')
        Invoke-FixtureGit config "url.$localUrl.insteadOf" 'git@gitee.com:fixture/FlSteamLua.git'
        Invoke-FixtureGit remote add gitee 'git@gitee.com:fixture/FlSteamLua.git'
        Invoke-FixtureGit add --all
        Invoke-FixtureGit commit -m 'Fixture baseline' | Out-Null
        Invoke-FixtureGit push gitee master | Out-Null
        # Change a tracked file, then package exactly that state.
        [IO.File]::AppendAllText((Join-Path $checkout 'lib/core/app_release.dart'), '// release change' + "`n")
        Write-FixturePackages
        $env:GITEE_ACCESS_TOKEN = 'fixture-token'
        $entry = Join-Path $checkout 'scripts/release-gitee.ps1'
        Assert-Failure { & $entry -SkipBuild | Out-Null } 'Commit your changes first*'
        if (Invoke-FixtureGit tag --list) { throw 'Dirty rejection created a tag.' }
        & $entry -SkipBuild -Commit -KeepPreviousAttachments | Out-Null
        $head = Invoke-FixtureGit rev-parse HEAD
        if ((Invoke-FixtureGit rev-parse 'v1.2.3^{commit}') -ne $head) { throw 'Local tag differs from release commit.' }
        if ((Invoke-FixtureGit --git-dir $bare rev-parse master) -ne $head -or
            (Invoke-FixtureGit --git-dir $bare rev-parse 'v1.2.3^{commit}') -ne $head) { throw 'Remote branch/tag did not arrive together.' }
        & $entry -SkipBuild | Out-Null
        if (((Get-Content -LiteralPath 'dist/published.log') -join ',') -ne 'True,False') {
            throw 'Publication and resume must each pass the selected attachment policy.'
        }
        if ((Invoke-FixtureGit rev-parse HEAD) -ne $head) { throw 'Resume created an extra commit.' }
        [IO.File]::AppendAllText((Join-Path $checkout 'dist/FlSteamLua-1.2.3-windows-x64.zip'), 'changed')
        Assert-Failure { & $entry -SkipBuild | Out-Null } 'Checksum mismatch*'
        Write-FixturePackages
        [IO.File]::AppendAllText((Join-Path $checkout 'lib/core/app_release.dart'), '// newer source' + "`n")
        Assert-Failure { & $entry -SkipBuild -Commit | Out-Null } 'Tag v1.2.3 already belongs*'
        # A new version with an old source ZIP must fail before commit/tag/push.
        Invoke-FixtureGit -Arguments @('tag', '-d', 'v1.2.3') | Out-Null
        Invoke-FixtureGit -Arguments @('--git-dir', $bare, 'tag', '-d', 'v1.2.3') | Out-Null
        Assert-Failure { & $entry -SkipBuild -Commit | Out-Null } 'Source archive differs*'
        if ((Invoke-FixtureGit rev-parse HEAD) -ne $head) { throw 'Stale source rejection created a commit.' }
        Write-FixturePackages
        [IO.File]::AppendAllText((Join-Path $checkout 'third_party/editor/lib/editor.dart'), '// newer bundled dependency' + "`n")
        Assert-Failure { & $entry -SkipBuild -Commit | Out-Null } 'Source archive differs at third_party/*'
        if ((Invoke-FixtureGit rev-parse HEAD) -ne $head) { throw 'Stale dependency rejection created a commit.' }
        foreach ($file in @('packages/flapp_ui/lib/flapp_ui.dart', 'packages/prism_ui/lib/prism_ui.dart', 'third_party/meridian/crates/engine/src/main.rs')) {
            Write-FixturePackages
            [IO.File]::AppendAllText((Join-Path $checkout $file), '// newer local package' + "`n")
            Assert-Failure { & $entry -SkipBuild -Commit | Out-Null } "Source archive differs at $file*"
            if ((Invoke-FixtureGit rev-parse HEAD) -ne $head) { throw "Stale source rejection for $file created a commit." }
        }
        Write-Output 'PASS: real Git commit/tag/atomic push/resume, dirty tree, package checksum and stale sources including local packages and the Meridian submodule.'
    } finally { Pop-Location }
} finally {
    $env:GITEE_ACCESS_TOKEN = $originalToken
    $resolved = [IO.Path]::GetFullPath($fixture)
    if (!$resolved.StartsWith($tempRoot, [StringComparison]::OrdinalIgnoreCase)) { throw 'Invalid fixture cleanup path.' }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
