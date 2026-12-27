#Requires -Version 7.0
[CmdletBinding()]
param(
    [ValidateSet('Debug', 'Release')]
    [string]$Configuration = 'Release',
    [string]$CMake,
    [string]$Version
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$buildTemp = Join-Path $projectRoot ".temp\windows-build\$Configuration"
$applicationDirectory = Join-Path $projectRoot "build\windows\x64\runner\$Configuration"
$previousEnvironment = $null
. (Join-Path $PSScriptRoot 'build-environment.ps1')

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program failed with exit code $LASTEXITCODE"
    }
}

Push-Location -LiteralPath $projectRoot
try {
    $previousEnvironment = Enter-BuildEnvironment -ProjectRoot $projectRoot -TempDirectory $buildTemp
    $versionMatch = Select-String -LiteralPath 'pubspec.yaml' -Pattern '^version:\s*([^+\s]+)' -Encoding UTF8
    if (!$versionMatch) { throw 'pubspec.yaml has no version.' }
    $manifestVersion = $versionMatch.Matches[0].Groups[1].Value
    $buildVersion = if ($Version) { $Version.TrimStart('v') } else { $manifestVersion }
    if ($buildVersion -ne $manifestVersion) {
        throw "Build version $buildVersion does not match pubspec.yaml $manifestVersion."
    }

    $toolchain = Get-FlutterToolchain -ProjectRoot $projectRoot
    $flutterCommand = $toolchain.Flutter
    $dartCommand = $toolchain.Dart
    $vsRoot = Get-VisualStudioRoot -ProjectRoot $projectRoot
    $cmakeCommand = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'CMAKE_COMMAND' -Names @('cmake.exe', 'cmake') -Explicit $CMake -Candidates @(
        (Join-Path $vsRoot 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe')
    )
    $cargoCommand = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'CARGO_COMMAND' -Names @('cargo.exe', 'cargo')

    Invoke-Checked -Program $flutterCommand -Arguments @('--suppress-analytics', 'pub', 'get', '--enforce-lockfile')
    & (Join-Path $PSScriptRoot 'build-multiplayer.ps1') -Configuration $Configuration -CargoCommand $cargoCommand
    Invoke-Checked -Program $flutterCommand -Arguments @(
        '--suppress-analytics', 'build', 'windows', "--$($Configuration.ToLowerInvariant())",
        '--no-pub', '--target=lib/main.dart', "--dart-define=APP_VERSION=$buildVersion"
    )

    $engineBuild = Join-Path $projectRoot 'build\lan_transfer_engine'
    $cargoArguments = @('build', '--locked', '--target-dir', $engineBuild)
    if ($Configuration -eq 'Release') { $cargoArguments += '--release' }
    Push-Location -LiteralPath (Join-Path $projectRoot 'native\lan_transfer_engine')
    try {
        Invoke-Checked -Program $cargoCommand -Arguments $cargoArguments
    } finally {
        Pop-Location
    }
    $engineProfile = if ($Configuration -eq 'Release') { 'release' } else { 'debug' }
    Copy-Item -LiteralPath (Join-Path $engineBuild "$engineProfile\lan_transfer_engine.exe") -Destination $applicationDirectory -Force

    $workerBuild = Join-Path $projectRoot 'build\steam_worker'
    Invoke-Checked -Program $dartCommand -Arguments @(
        '--suppress-analytics', 'build', 'cli',
        '--target=bin/steam_worker.dart', "--output=$workerBuild"
    )
    Copy-Item -LiteralPath (Join-Path $workerBuild 'bundle\bin\steam_worker.exe') -Destination $applicationDirectory -Force

    $bridgeBuild = Join-Path $projectRoot 'build\steam_bridge'
    Invoke-Checked -Program $cmakeCommand -Arguments @(
        '-S', (Join-Path $projectRoot 'native\steam_bridge'), '-B', $bridgeBuild, '-A', 'x64'
    )
    Invoke-Checked -Program $cmakeCommand -Arguments @('--build', $bridgeBuild, '--config', $Configuration)
    Copy-Item -LiteralPath (Join-Path $bridgeBuild "$Configuration\steam_bridge.dll") -Destination $applicationDirectory -Force

    $runtimeRoot = Join-Path $vsRoot 'VC\Redist\MSVC'
    $runtimeDirectory = Get-ChildItem -LiteralPath $runtimeRoot -Directory |
        Sort-Object Name -Descending |
        ForEach-Object { Join-Path $_.FullName 'x64\Microsoft.VC143.CRT' } |
        Where-Object { Test-Path -LiteralPath $_ -PathType Container } |
        Select-Object -First 1
    if (!$runtimeDirectory) { throw 'Microsoft VC143 x64 app-local runtime was not found.' }
    foreach ($runtime in Get-ChildItem -LiteralPath $runtimeDirectory -Filter '*.dll' -File) {
        $destination = Join-Path $applicationDirectory $runtime.Name
        # A running helper can hold an unchanged runtime DLL open.
        if ((Test-Path -LiteralPath $destination -PathType Leaf) -and
            (Get-FileHash -LiteralPath $runtime.FullName -Algorithm SHA256).Hash -eq
            (Get-FileHash -LiteralPath $destination -Algorithm SHA256).Hash) {
            continue
        }
        Copy-Item -LiteralPath $runtime.FullName -Destination $destination -Force
    }
    foreach ($document in @('LICENSE', 'THIRD-PARTY-NOTICES.md', 'CHANGELOG.md')) {
        Copy-Item -LiteralPath (Join-Path $projectRoot $document) -Destination $applicationDirectory -Force
    }

    $requiredFiles = @(
        'fl_steam_lua.exe', 'flutter_windows.dll', 'flutter_qjs_next_plugin.dll', 'data\icudtl.dat',
        'cloud_sync_worker.exe', 'cloud760_tool.exe', 'store_native_host.exe',
        'dedicated_steam_launcher.exe', 'lan_transfer_engine.exe', 'multiplayer_engine.exe', 'steam_worker.exe', 'steam_bridge.dll',
        'extensions\steam-store.crx', 'extensions\steam-store.json',
        'data\licenses\cloud760_tool\LICENSE', 'data\licenses\cloud760_tool\miniz\LICENSE'
    )
    foreach ($archiveFile in @('7z.exe', '7z.dll', 'License.txt', 'LGPL-2.1.txt', 'readme.txt', 'UPSTREAM.md')) {
        $requiredFiles += "data\tools\7zip\$archiveFile"
    }
    $requiredFiles += if ($Configuration -eq 'Release') { 'data\app.so' } else { 'data\flutter_assets\kernel_blob.bin' }
    foreach ($relativePath in $requiredFiles) {
        if (!(Test-Path -LiteralPath (Join-Path $applicationDirectory $relativePath) -PathType Leaf)) {
            throw "The Windows build did not deploy a required runtime file: $relativePath"
        }
    }
    Write-Host "Windows $Configuration $buildVersion built in $applicationDirectory"
} finally {
    if ($previousEnvironment) { Exit-BuildEnvironment -Previous $previousEnvironment }
    Pop-Location
}
