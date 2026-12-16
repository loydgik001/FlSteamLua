#Requires -Version 7.0
[CmdletBinding()]
param(
    [switch]$FullTests,
    [string]$ManifestPath
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$testTemp = Join-Path $projectRoot '.temp\flutter-tests'
$previousEnvironment = $null
. (Join-Path $PSScriptRoot 'build-environment.ps1')
$testScopes = [ordered]@{
    '.' = [Collections.Generic.List[string]]::new()
    'packages/prism_ui' = [Collections.Generic.List[string]]::new()
    'packages/flapp_ui' = [Collections.Generic.List[string]]::new()
}

function Invoke-Checked {
    param([string]$Program, [string[]]$Arguments)
    & $Program @Arguments
    if ($LASTEXITCODE -ne 0) {
        throw "$Program failed with exit code $LASTEXITCODE"
    }
}

if (!$FullTests) {
    if (!$ManifestPath) { $ManifestPath = Join-Path $projectRoot 'scripts\release-tests.txt' }
    foreach ($line in Get-Content -LiteralPath $ManifestPath -Encoding UTF8) {
        $file = $line.Trim().Replace('\', '/')
        if (!$file -or $file.StartsWith('#')) { continue }
        $scope = if ($file.StartsWith('test/')) {
            '.'
        } elseif ($file.StartsWith('packages/prism_ui/test/')) {
            'packages/prism_ui'
        } elseif ($file.StartsWith('packages/flapp_ui/test/')) {
            'packages/flapp_ui'
        } else {
            throw "Unsupported Flutter test path: $file"
        }
        $scopeRoot = [IO.Path]::GetFullPath((Join-Path $projectRoot $scope))
        $testRoot = (Join-Path $scopeRoot 'test') + [IO.Path]::DirectorySeparatorChar
        $resolved = [IO.Path]::GetFullPath((Join-Path $projectRoot $file))
        if (!$resolved.StartsWith($testRoot, [StringComparison]::OrdinalIgnoreCase) -or
            !(Test-Path -LiteralPath $resolved -PathType Leaf)) {
            throw "Flutter test file does not exist in its package test directory: $file"
        }
        $testScopes[$scope].Add([IO.Path]::GetRelativePath($scopeRoot, $resolved))
    }
}

try {
    $previousEnvironment = Enter-BuildEnvironment -ProjectRoot $projectRoot -TempDirectory $testTemp
    $toolchain = Get-FlutterToolchain -ProjectRoot $projectRoot
    $flutterCommand = $toolchain.Flutter
    $dartCommand = $toolchain.Dart
    foreach ($scope in $testScopes.Keys) {
        if (!$FullTests -and $testScopes[$scope].Count -eq 0) { continue }
        Push-Location -LiteralPath (Join-Path $projectRoot $scope)
        try {
            if ($scope -ne '.') {
                Invoke-Checked -Program $flutterCommand -Arguments @('--suppress-analytics', 'pub', 'get')
                Invoke-Checked -Program $dartCommand -Arguments @('analyze', '--fatal-infos')
            }
            $testArguments = @(
                '--suppress-analytics', 'test', '--no-pub', '--concurrency=1',
                '--reporter=compact', '--timeout=60s'
            )
            if (!$FullTests) { $testArguments += $testScopes[$scope].ToArray() }
            Invoke-Checked -Program $flutterCommand -Arguments $testArguments
        } finally {
            Pop-Location
        }
    }
} finally {
    if ($previousEnvironment) { Exit-BuildEnvironment -Previous $previousEnvironment }
}
