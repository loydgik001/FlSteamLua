#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$fixtureRoot = Join-Path $projectRoot '.temp\flutter-runner-test'
$fixture = Join-Path $fixtureRoot ([Guid]::NewGuid().ToString('N'))
$previousEnvironment = @{}
foreach ($name in @('TEMP', 'TMP', 'PATH', 'FLSL_TEST_PYTHON', 'FLSL_RUNNER_LOG', 'FLSL_RUNNER_FAIL')) {
    $previousEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
$initialLocation = (Get-Location).Path

function Assert-RestoredEnvironment {
    foreach ($name in @('TEMP', 'TMP', 'PATH')) {
        if ([Environment]::GetEnvironmentVariable($name, 'Process') -ne $previousEnvironment[$name]) {
            throw "$name was not restored."
        }
    }
    if ((Get-Location).Path -ne $initialLocation) { throw 'The working directory was not restored.' }
}

function Read-Calls {
    @(Get-Content -LiteralPath $env:FLSL_RUNNER_LOG -Encoding UTF8 | ForEach-Object { $_ | ConvertFrom-Json })
}

try {
    $sdk = Join-Path $fixture 'sdk\bin'
    foreach ($directory in @($sdk, (Join-Path $fixture 'scripts'))) {
        New-Item -ItemType Directory -Path $directory -Force | Out-Null
    }
    foreach ($name in @('test-flutter.ps1', 'build-environment.ps1')) {
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $fixture 'scripts')
    }
    [IO.File]::WriteAllText((Join-Path $fixture 'build.env'), 'FLUTTER_ROOT=sdk')
    $env:FLSL_TEST_PYTHON = (Get-Command python -CommandType Application | Select-Object -First 1).Source
    $env:FLSL_RUNNER_LOG = Join-Path $fixture 'calls.jsonl'
    [IO.File]::WriteAllText((Join-Path $sdk 'record.py'), @'
import json
import os
from pathlib import Path
import sys

with Path(os.environ['FLSL_RUNNER_LOG']).open('a', encoding='utf-8') as output:
    output.write(json.dumps({'tool': sys.argv[1], 'args': sys.argv[2:],
                            'cwd': str(Path.cwd()), 'temp': os.environ['TEMP'],
                            'tmp': os.environ['TMP']}) + '\n')
if os.environ.get('FLSL_RUNNER_FAIL') == '1' and 'test' in sys.argv:
    sys.exit(7)
'@)
    foreach ($tool in @('flutter', 'dart')) {
        [IO.File]::WriteAllText((Join-Path $sdk "$tool.bat"), @"
@echo off
"%FLSL_TEST_PYTHON%" "%~dp0record.py" $tool %*
exit /b %errorlevel%
"@)
    }
    $testFiles = @(
        'test/app/example_test.dart',
        'packages/prism_ui/test/widgets/example_test.dart',
        'packages/flapp_ui/test/widgets/example_test.dart'
    )
    foreach ($file in $testFiles) {
        $path = Join-Path $fixture $file
        New-Item -ItemType Directory -Path (Split-Path $path) -Force | Out-Null
        [IO.File]::WriteAllText($path, '')
    }
    $manifest = Join-Path $fixture 'scripts\release-tests.txt'
    [IO.File]::WriteAllLines($manifest, $testFiles)
    $runner = Join-Path $fixture 'scripts\test-flutter.ps1'
    & $runner
    Assert-RestoredEnvironment
    $calls = Read-Calls
    $tests = @($calls | Where-Object { $_.args -contains 'test' })
    if ($tests.Count -ne 3) { throw 'Scoped checks did not visit all three packages.' }
    for ($index = 0; $index -lt $testFiles.Count; $index++) {
        $package = if ($index -eq 0) { $fixture } else { Join-Path $fixture ($testFiles[$index].Split('/')[0..1] -join '/') }
        $expected = [IO.Path]::GetRelativePath($package, (Join-Path $fixture $testFiles[$index])).Replace('\', '/')
        if ($tests[$index].cwd -ne $package -or $tests[$index].args[-1].Replace('\', '/') -ne $expected) {
            throw 'A test ran outside its owning package or received the wrong path.'
        }
    }
    foreach ($call in $calls) {
        $expectedTemp = Join-Path $fixture '.temp\flutter-tests'
        if ($call.temp -ne $expectedTemp -or $call.tmp -ne $expectedTemp) { throw 'A tool used temporary files outside the task.' }
    }
    if (@($calls | Where-Object { $_.tool -eq 'dart' -and $_.args -contains '--fatal-infos' }).Count -ne 2) {
        throw 'Package analysis was not run with fatal infos.'
    }

    [IO.File]::WriteAllText($env:FLSL_RUNNER_LOG, '')
    & $runner -FullTests
    Assert-RestoredEnvironment
    $tests = @((Read-Calls) | Where-Object { $_.args -contains 'test' })
    if ($tests.Count -ne 3 -or @($tests | Where-Object { $_.args[-1] -ne '--timeout=60s' }).Count -ne 0) {
        throw 'Full checks did not run the complete scope of all three packages.'
    }

    [IO.File]::WriteAllText($env:FLSL_RUNNER_LOG, '')
    $env:FLSL_RUNNER_FAIL = '1'
    try {
        & $runner
        throw 'A failed test command was accepted.'
    } catch {
        if ($_.Exception.Message -notlike '*failed with exit code 7') { throw }
    }
    Assert-RestoredEnvironment
    if (@(Read-Calls).Count -ne 1) { throw 'The runner continued after a failed test.' }
    $env:FLSL_RUNNER_FAIL = $null

    [IO.File]::WriteAllText($env:FLSL_RUNNER_LOG, '')
    [IO.File]::WriteAllText($manifest, 'test/app/missing_test.dart')
    try {
        & $runner
        throw 'A missing test was accepted.'
    } catch {
        if ($_.Exception.Message -notlike 'Flutter test file does not exist*') { throw }
    }
    Assert-RestoredEnvironment
    if (@(Read-Calls).Count -ne 0) { throw 'Invalid test input reached a tool.' }
    Write-Output 'PASS: scoped and complete package dispatch, fatal-info analysis, failure propagation, manifest validation and environment restoration.'
} finally {
    foreach ($name in $previousEnvironment.Keys) {
        [Environment]::SetEnvironmentVariable($name, $previousEnvironment[$name], 'Process')
    }
    $resolved = [IO.Path]::GetFullPath($fixture)
    $allowed = [IO.Path]::GetFullPath($fixtureRoot) + [IO.Path]::DirectorySeparatorChar
    if (!$resolved.StartsWith($allowed, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Fixture cleanup escaped its task directory: $resolved"
    }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
