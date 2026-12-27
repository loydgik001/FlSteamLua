#Requires -Version 7.0
[CmdletBinding()]
param([switch]$PrepareOnly)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$projectRoot = [System.IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$debugTemp = Join-Path $projectRoot '.temp\windows-debug'
$previousEnvironment = $null
. (Join-Path $PSScriptRoot 'build-environment.ps1')
$debugExitCode = 0

Push-Location -LiteralPath $projectRoot
try {
    $previousEnvironment = Enter-BuildEnvironment -ProjectRoot $projectRoot -TempDirectory $debugTemp
    $flutterCommand = (Get-FlutterToolchain -ProjectRoot $projectRoot).Flutter
    $cargo = Get-BuildCommand -ProjectRoot $projectRoot -Variable 'CARGO_COMMAND' -Names @('cargo.exe', 'cargo')
    & (Join-Path $PSScriptRoot 'build-multiplayer.ps1') -Configuration Debug -CargoCommand $cargo
    if ($PrepareOnly) { return }
    & $flutterCommand --suppress-analytics --print-dtd run -d windows --debug --target lib/main.dart
    $debugExitCode = $LASTEXITCODE
}
finally {
    if ($previousEnvironment) { Exit-BuildEnvironment -Previous $previousEnvironment }
    Pop-Location
}

exit $debugExitCode
