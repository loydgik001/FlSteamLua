#Requires -Version 7.0
[CmdletBinding()]
param()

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
    & $flutterCommand --suppress-analytics --print-dtd run -d windows --debug --target lib/main.dart
    $debugExitCode = $LASTEXITCODE
}
finally {
    if ($previousEnvironment) { Exit-BuildEnvironment -Previous $previousEnvironment }
    Pop-Location
}

exit $debugExitCode
