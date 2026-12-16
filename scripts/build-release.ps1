#Requires -Version 7.0
[CmdletBinding()]
param(
    [switch]$SkipChecks,
    [switch]$FullTests,
    [string]$InnoCompiler,
    [string]$CMake,
    [string]$Version
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$releaseTemp = Join-Path $projectRoot '.temp\release'
$previousEnvironment = $null
. (Join-Path $PSScriptRoot 'build-environment.ps1')
$outputDirectory = Join-Path $projectRoot 'dist'
$releaseDirectory = Join-Path $projectRoot 'build\windows\x64\runner\Release'

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program failed with exit code $LASTEXITCODE"
    }
}

function Find-InnoCompiler {
    Get-BuildCommand -ProjectRoot $projectRoot -Variable 'INNO_COMPILER' -Names @('ISCC.exe') -Explicit $InnoCompiler -Candidates @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
        'C:\Program Files (x86)\Inno Setup 6\ISCC.exe',
        'C:\Program Files\Inno Setup 6\ISCC.exe'
    )
}

Push-Location -LiteralPath $projectRoot
try {
    $previousEnvironment = Enter-BuildEnvironment -ProjectRoot $projectRoot -TempDirectory $releaseTemp
    $versionMatch = Select-String -LiteralPath 'pubspec.yaml' -Pattern '^version:\s*([^+\s]+)' -Encoding UTF8
    if (!$versionMatch) { throw 'pubspec.yaml has no version.' }
    $manifestVersion = $versionMatch.Matches[0].Groups[1].Value
    $version = if ($Version) { $Version.TrimStart('v') } else { $manifestVersion }
    if ($version -ne $manifestVersion) {
        throw "Release version $version does not match pubspec.yaml $manifestVersion."
    }
    $inno = Find-InnoCompiler
    & (Join-Path $PSScriptRoot 'build-windows.ps1') -Configuration Release -Version $version -CMake $CMake
    if (!$SkipChecks) {
        $dartCommand = (Get-FlutterToolchain -ProjectRoot $projectRoot).Dart
        $vsRoot = Get-VisualStudioRoot -ProjectRoot $projectRoot
        $cmakeCommand = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'CMAKE_COMMAND' -Names @('cmake.exe', 'cmake') -Explicit $CMake -Candidates @(
            (Join-Path $vsRoot 'Common7/IDE/CommonExtensions/Microsoft/CMake/CMake/bin/cmake.exe')
        )
        $pythonCommand = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'PYTHON_COMMAND' -Names @('python.exe', 'python')
        $nodeCommand = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'NODE_COMMAND' -Names @('node.exe', 'node')
        $goCommand = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'GO_COMMAND' -Names @('go.exe', 'go')
        & (Join-Path $PSScriptRoot 'test-flutter-runner.ps1')
        $cmakeArguments = @('--cmake', $cmakeCommand)
        Invoke-Checked -Program $pythonCommand -Arguments (@('scripts/test-installer-processes.py') + $cmakeArguments)
        Invoke-Checked -Program $pythonCommand -Arguments (@('scripts/test-dedicated-launcher.py') + $cmakeArguments)
        Invoke-Checked -Program $pythonCommand -Arguments (@('scripts/test-cloud760-native.py') + $cmakeArguments)
        Invoke-Checked -Program $pythonCommand -Arguments (@('scripts/test-store-native-host.py') + $cmakeArguments)
        Invoke-Checked -Program $nodeCommand -Arguments @('--test', 'test/extensions/steam_store_extension_test.js')
        Invoke-Checked -Program $dartCommand -Arguments @('analyze', '--fatal-infos')
        Push-Location -LiteralPath (Join-Path $projectRoot 'native\lan_transfer_engine')
        $previousCgo = $env:CGO_ENABLED
        try {
            $env:CGO_ENABLED = '0'
            Invoke-Checked -Program $goCommand -Arguments @('test', './...')
            Invoke-Checked -Program $goCommand -Arguments @('vet', './...')
        } finally {
            $env:CGO_ENABLED = $previousCgo
            Pop-Location
        }
        $previousQuickJs = $env:FLUTTER_QJS_NEXT_LIBRARY
        try {
            $env:FLUTTER_QJS_NEXT_LIBRARY = Join-Path $releaseDirectory 'flutter_qjs_next_plugin.dll'
            & (Join-Path $PSScriptRoot 'test-flutter.ps1') -FullTests:$FullTests
        } finally {
            $env:FLUTTER_QJS_NEXT_LIBRARY = $previousQuickJs
        }
    }
    # Local Debug builds and Go's running-executable backup can outlive a Release build.
    $developmentBackup = Join-Path $releaseTemp "packaging-$([Guid]::NewGuid().ToString('N'))"
    foreach ($relativePath in @('data\flutter_assets\kernel_blob.bin', 'lan_transfer_engine.exe~')) {
        $developmentFile = Join-Path $releaseDirectory $relativePath
        if (Test-Path -LiteralPath $developmentFile -PathType Leaf) {
            New-Item -ItemType Directory -Path $developmentBackup -Force | Out-Null
            Move-Item -LiteralPath $developmentFile -Destination (
                Join-Path $developmentBackup ([IO.Path]::GetFileName($developmentFile))
            )
        }
    }
    New-Item -ItemType Directory -Force -Path $outputDirectory | Out-Null
    $zip = Join-Path $outputDirectory "FlSteamLua-$version-windows-x64.zip"
    Compress-Archive -Path (Join-Path $releaseDirectory '*') -DestinationPath $zip -Force
    Invoke-Checked -Program $inno -Arguments @(
        "/DAppVersion=$version", "/DBuildDir=$releaseDirectory", "/DOutputDir=$outputDirectory",
        (Join-Path $projectRoot 'packaging\windows\FlSteamLua.iss')
    )
    $sourceZip = Join-Path $outputDirectory "FlSteamLua-$version-source.zip"
    $sourceFiles = & git ls-files --cached --others --exclude-standard -- .github .gitignore .metadata .vscode AGENTS.md CHANGELOG.md LICENSE README.md README.en.md THIRD-PARTY-NOTICES.md THIRD-PARTY-NOTICES.en.md build.env.example pubspec.yaml pubspec.lock analysis_options.yaml l10n.yaml lib assets bin docs extensions native packaging packages scripts tool test third_party windows
    $sourceFiles = @(
        $sourceFiles | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf }
    )
    if ($LASTEXITCODE -ne 0 -or !$sourceFiles) { throw 'Cannot enumerate corresponding source files.' }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    if (Test-Path -LiteralPath $sourceZip) { Remove-Item -LiteralPath $sourceZip }
    $archive = [System.IO.Compression.ZipFile]::Open($sourceZip, [System.IO.Compression.ZipArchiveMode]::Create)
    try {
        foreach ($file in $sourceFiles) {
            [System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile(
                $archive, (Join-Path $projectRoot $file), $file.Replace('\', '/'),
                [System.IO.Compression.CompressionLevel]::Optimal
            ) | Out-Null
        }
    } finally {
        $archive.Dispose()
    }
    $artifacts = @($zip, (Join-Path $outputDirectory "FlSteamLua-$version-windows-x64-setup.exe"), $sourceZip)
    $artifacts | Get-Item | ForEach-Object {
        $stream = [System.IO.File]::OpenRead($_.FullName)
        $algorithm = [System.Security.Cryptography.SHA256]::Create()
        try {
            $checksum = [BitConverter]::ToString($algorithm.ComputeHash($stream)).Replace('-', '').ToLowerInvariant()
        } finally {
            $algorithm.Dispose()
            $stream.Dispose()
        }
        [System.IO.File]::WriteAllText("$($_.FullName).sha256", "$checksum  $($_.Name)`n", [System.Text.UTF8Encoding]::new($false))
    }
    Write-Host "Unsigned Windows artifacts created in $outputDirectory"
} finally {
    if ($previousEnvironment) { Exit-BuildEnvironment -Previous $previousEnvironment }
    Pop-Location
}
