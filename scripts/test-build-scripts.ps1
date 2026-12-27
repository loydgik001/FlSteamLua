#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$fixtureRoot = Join-Path $projectRoot '.temp/build-scripts-test'
$fixture = Join-Path $fixtureRoot "$([Guid]::NewGuid().ToString('N'))/checkout 中文 space"
$previousEnvironment = @{}
foreach ($name in @('TEMP', 'TMP', 'PATH', 'FLUTTER_ROOT', 'CARGO_COMMAND', 'CARGO_HOME', 'RUSTUP_HOME', 'CMAKE_COMMAND', 'INNO_COMPILER', 'PYTHON_COMMAND', 'NODE_COMMAND', 'FLSL_BUILD_TEST_VALUE', 'FLSL_BUILD_TEST_PYTHON', 'FLSL_BUILD_TEST_RECORDER', 'FLSL_BUILD_TEST_ROOT', 'FLSL_BUILD_TEST_FAIL')) {
    $previousEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
}
$initialLocation = (Get-Location).Path

function Write-FixtureText([string]$RelativePath, [string]$Content) {
    $path = Join-Path $fixture $RelativePath
    New-Item -ItemType Directory -Path (Split-Path -Parent $path) -Force | Out-Null
    [IO.File]::WriteAllText($path, $Content, [Text.UTF8Encoding]::new($false))
}

function Assert([bool]$Condition, [string]$Message) {
    if (!$Condition) { throw $Message }
}

function Read-Calls {
    @(Get-Content -LiteralPath (Join-Path $fixture '.temp/calls.jsonl') -Encoding UTF8 | ForEach-Object { $_ | ConvertFrom-Json })
}

function Assert-Restored {
    foreach ($name in @('TEMP', 'TMP', 'PATH', 'FLUTTER_ROOT', 'CARGO_COMMAND', 'CARGO_HOME', 'RUSTUP_HOME', 'FLSL_BUILD_TEST_VALUE')) {
        Assert ([Environment]::GetEnvironmentVariable($name, 'Process') -eq $script:expectedEnvironment[$name]) "$name was not restored."
    }
    Assert ((Get-Location).Path -eq $initialLocation) 'The working directory was not restored.'
}

try {
    New-Item -ItemType Directory -Path $fixture -Force | Out-Null
    foreach ($name in @('build-windows.ps1', 'build-multiplayer.ps1', 'build-release.ps1', 'build-environment.ps1', 'get-source-files.ps1')) {
        New-Item -ItemType Directory -Path (Join-Path $fixture 'scripts') -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $PSScriptRoot $name) -Destination (Join-Path $fixture 'scripts')
    }
    Write-FixtureText 'pubspec.yaml' "version: 1.2.3+4`n"
    Write-FixtureText '.gitignore' "/build.env`n/.temp/`n/build/`n/dist/`n"
    Write-FixtureText 'build.env.example' "FLUTTER_ROOT=`n"
    foreach ($name in @('LICENSE', 'README.md', 'README.en.md', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.en.md', 'CHANGELOG.md')) {
        Write-FixtureText $name "Fixture $name`n"
    }
    Write-FixtureText 'native/lan_transfer_engine/Cargo.toml' "[package]`nname = `"lan_transfer_engine`"`nversion = `"0.1.0`"`nedition = `"2024`"`n"
    Write-FixtureText 'native/lan_transfer_engine/Cargo.lock' "version = 4`n"
    $meridian = Join-Path $fixture '.temp/meridian'
    Write-FixtureText '.temp/meridian/Cargo.toml' '[workspace]'
    Copy-Item -LiteralPath (Join-Path $PSScriptRoot '../third_party/meridian/build.ps1') -Destination $meridian
    foreach ($path in @('plugins/steam/plugin.toml', 'plugins/steam/icon.png', 'plugins/steam/lang/en.toml', 'plugins/steam/lang/zh.toml', 'crates/sdk/wintun/wintun.dll', 'crates/sdk/wintun/LICENSE.txt')) {
        Write-FixtureText ".temp/meridian/$path" 'fixture'
    }
    Write-FixtureText '.temp/record.py' @'
import json
import os
from pathlib import Path
import sys

root = Path(os.environ['FLSL_BUILD_TEST_ROOT'])
tool, *args = sys.argv[1:]
with (root / '.temp/calls.jsonl').open('a', encoding='utf-8') as output:
    output.write(json.dumps({'tool': tool, 'args': args, 'cwd': str(Path.cwd()),
                             'temp': os.environ['TEMP'], 'tmp': os.environ['TMP'],
                             'cargoHome': os.environ.get('CARGO_HOME'),
                             'rustupHome': os.environ.get('RUSTUP_HOME'),
                             'localValue': os.environ.get('FLSL_BUILD_TEST_VALUE')}) + '\n')
if os.environ.get('FLSL_BUILD_TEST_FAIL') == tool:
    sys.exit(7)

def put(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(b'build fixture')

if tool == 'flutter' and 'build' in args:
    mode = 'Debug' if '--debug' in args else 'Release'
    directory = root / 'build/windows/x64/runner' / mode
    for name in ('fl_steam_lua.exe', 'flutter_windows.dll', 'data/icudtl.dat',
                 'cloud_sync_worker.exe', 'cloud760_tool.exe', 'store_native_host.exe',
                 'dedicated_steam_launcher.exe', 'flutter_qjs_next_plugin.dll',
                 'extensions/steam-store.crx', 'extensions/steam-store.json',
                 'data/licenses/cloud760_tool/LICENSE', 'data/licenses/cloud760_tool/miniz/LICENSE'):
        put(directory / name)
    for name in ('7z.exe', '7z.dll', 'License.txt', 'LGPL-2.1.txt', 'readme.txt', 'UPSTREAM.md'):
        put(directory / 'data/tools/7zip' / name)
    put(directory / ('data/app.so' if mode == 'Release' else 'data/flutter_assets/kernel_blob.bin'))
elif tool == 'dart' and 'build' in args:
    destination = next(value.split('=', 1)[1] for value in args if value.startswith('--output='))
    put(Path(destination) / 'bundle/bin/steam_worker.exe')
elif tool == 'cargo' and 'build' in args:
    profile = 'release' if '--release' in args else 'debug'
    target = Path(args[args.index('--target-dir') + 1]) / profile
    if '--workspace' in args and '--manifest-path' in args and Path(args[args.index('--manifest-path')+1]).parent.name == 'meridian':
        assert '--all-features' in args and '--exclude' in args and 'meridian-cli' in args
        for name in ('meridian_steam.exe', 'multiplayer_engine.exe', 'lan_adapter.exe', 'build/steamworks-sys/test/out/steam_api64.dll'):
            put(target / name)
    else:
        put(target / (target.parent.name + '.exe'))
elif tool == 'cmake' and '--build' in args:
    put(Path(args[args.index('--build') + 1]) / args[args.index('--config') + 1] / 'steam_bridge.dll')
elif tool == 'inno':
    version = next(value.split('=', 1)[1] for value in args if value.startswith('/DAppVersion='))
    destination = next(value.split('=', 1)[1] for value in args if value.startswith('/DOutputDir='))
    put(Path(destination) / f'FlSteamLua-{version}-windows-x64-setup.exe')
'@
    $env:FLSL_BUILD_TEST_PYTHON = (Get-Command python -CommandType Application | Select-Object -First 1).Source
    $env:FLSL_BUILD_TEST_RECORDER = Join-Path $fixture '.temp/record.py'
    $env:FLSL_BUILD_TEST_ROOT = $fixture
    foreach ($tool in @('flutter', 'dart', 'cargo', 'cmake', 'inno', 'node')) {
        $relative = if ($tool -in @('flutter', 'dart')) { ".temp/sdk/bin/$tool.bat" } else { ".temp/tools/$tool.bat" }
        Write-FixtureText $relative "@echo off`r`n`"%FLSL_BUILD_TEST_PYTHON%`" `"%FLSL_BUILD_TEST_RECORDER%`" $tool %*`r`nexit /b %errorlevel%`r`n"
    }
    Write-FixtureText 'build.env' (@(
        'FLUTTER_ROOT=".temp/sdk"',
        'CARGO_COMMAND=.temp/tools/cargo.bat',
        'CARGO_HOME=".temp/cargo home"',
        'RUSTUP_HOME=".temp/rustup home"',
        'CMAKE_COMMAND=.temp/tools/cmake.bat',
        'INNO_COMPILER=.temp/tools/inno.bat',
        'NODE_COMMAND=.temp/tools/node.bat',
        ('PYTHON_COMMAND="' + $env:FLSL_BUILD_TEST_PYTHON + '"'),
        'FLSL_BUILD_TEST_VALUE=$(literal value; not executed)'
    ) -join "`n")
    Write-FixtureText 'scripts/test-flutter-runner.ps1' '& $env:FLSL_BUILD_TEST_PYTHON $env:FLSL_BUILD_TEST_RECORDER runner-check'
    Write-FixtureText 'scripts/test-flutter.ps1' @'
param([switch]$FullTests)
if (!(Test-Path -LiteralPath $env:FLUTTER_QJS_NEXT_LIBRARY)) { throw 'QuickJS runtime was not provided.' }
& $env:FLSL_BUILD_TEST_PYTHON $env:FLSL_BUILD_TEST_RECORDER flutter-check "$FullTests"
'@
    foreach ($name in @('test-installer-processes.py', 'test-dedicated-launcher.py', 'test-cloud760-native.py', 'test-store-native-host.py')) {
        Write-FixtureText "scripts/$name" "import os, runpy, sys`nsys.argv.insert(1, 'native-check')`nrunpy.run_path(os.environ['FLSL_BUILD_TEST_RECORDER'])`n"
    }
    $env:TEMP = Join-Path $fixture '.temp'
    $env:TMP = $env:TEMP
    $env:PATH = (Join-Path $fixture '.temp/tools') + [IO.Path]::PathSeparator + $env:PATH
    $script:expectedEnvironment = @{}
    foreach ($name in @('TEMP', 'TMP', 'PATH', 'FLUTTER_ROOT', 'CARGO_COMMAND', 'CARGO_HOME', 'RUSTUP_HOME', 'FLSL_BUILD_TEST_VALUE')) { $script:expectedEnvironment[$name] = [Environment]::GetEnvironmentVariable($name, 'Process') }
    & git -C $fixture init -q
    Assert ($LASTEXITCODE -eq 0) 'Cannot initialize the source fixture.'
    & git -C $meridian init -q
    Assert ($LASTEXITCODE -eq 0) 'Cannot initialize Meridian fixture.'
    & git -C $meridian -c core.autocrlf=false add --all
    Assert ($LASTEXITCODE -eq 0) 'Cannot prepare Meridian fixture.'
    & git -C $meridian -c core.hooksPath=empty -c user.name=Fixture -c user.email=fixture@example.invalid commit --no-gpg-sign -qm 'Test runtime'
    Assert ($LASTEXITCODE -eq 0) 'Cannot create the fixture revision.'
    $revision = & git -C $meridian rev-parse HEAD
    $url = ([uri]$meridian).AbsoluteUri
    Write-FixtureText '.gitmodules' "[submodule `"meridian`"]`n    path = third_party/meridian`n    url = $url`n"
    & git -C $fixture update-index --add --cacheinfo "160000,$revision,third_party/meridian"
    Assert ($LASTEXITCODE -eq 0) 'Cannot pin the fixture submodule.'
    $cmake = Join-Path $fixture '.temp/tools/cmake.bat'
    $inno = Join-Path $fixture '.temp/tools/inno.bat'
    $builder = Join-Path $fixture 'scripts/build-windows.ps1'
    $packager = Join-Path $fixture 'scripts/build-release.ps1'

    foreach ($mode in @('Debug', 'Release')) {
        [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
        $previousProtocol = $env:GIT_ALLOW_PROTOCOL
        try {
            $env:GIT_ALLOW_PROTOCOL = 'file'
            & $builder -Configuration $mode
        } finally { $env:GIT_ALLOW_PROTOCOL = $previousProtocol }
        $checkedOut = & git -C (Join-Path $fixture 'third_party/meridian') rev-parse HEAD
        Assert ($checkedOut -eq $revision) 'Build did not retrieve the pinned Meridian revision.'
        Assert-Restored
        $calls = Read-Calls
        $build = @($calls | Where-Object { $_.tool -eq 'flutter' -and $_.args -contains 'build' })
        Assert ($build.Count -eq 1 -and $build[0].args -contains "--$($mode.ToLowerInvariant())") 'The requested Flutter configuration was not forwarded.'
        Assert ($build[0].args -contains '--dart-define=APP_VERSION=1.2.3') 'The pubspec version was not forwarded.'
        Assert ($build[0].localValue -eq '$(literal value; not executed)') 'Project environment values were evaluated or omitted.'
        $engine = @($calls | Where-Object { $_.tool -eq 'cargo' -and $_.args -contains 'build' })
        Assert ($engine.Count -eq 2 -and @($engine | Where-Object { $_.args -notcontains '--locked' }).Count -eq 0) 'The Rust engine did not use the locked dependencies.'
        Assert (($engine[1].args -contains '--release') -eq ($mode -eq 'Release')) 'The Rust engine used the wrong build profile.'
        Assert ($engine[1].args -contains (Join-Path $fixture 'build/lan_transfer_engine')) 'The Rust engine used the wrong target directory.'
        Assert ($engine[1].cwd -eq (Join-Path $fixture 'native/lan_transfer_engine')) 'The Rust engine used the wrong manifest directory.'
        Assert ($engine[1].cargoHome -eq (Join-Path $fixture '.temp/cargo home')) 'The relative Cargo home was not resolved from the checkout.'
        Assert ($engine[1].rustupHome -eq (Join-Path $fixture '.temp/rustup home')) 'The relative Rustup home was not resolved from the checkout.'
        Assert (@($calls | Where-Object { $_.tool -eq 'cmake' -and $_.args -contains $mode }).Count -eq 1) 'The bridge used the wrong build configuration.'
        Assert (@($calls | Where-Object { $_.tool -eq 'inno' }).Count -eq 0) 'Executable-only builds invoked Inno Setup.'
        Assert (!(Test-Path -LiteralPath (Join-Path $fixture 'dist'))) 'Executable-only builds created release packages.'
        foreach ($name in @('fl_steam_lua.exe', 'steam_worker.exe', 'lan_transfer_engine.exe', 'multiplayer_engine.exe', 'data/multiplayer/steam/meridian_steam.exe', 'data/multiplayer/steam/icon.png', 'data/multiplayer/steam/steam_api64.dll', 'data/multiplayer/steam/plugin.toml', 'data/multiplayer/steam/lang/zh.toml', 'data/multiplayer/steam/lan_adapter.exe', 'data/multiplayer/steam/wintun.dll', 'steam_bridge.dll')) {
            Assert (Test-Path -LiteralPath (Join-Path $fixture "build/windows/x64/runner/$mode/$name")) "Runtime file missing: $name"
        }
    }

    [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
    try { & $builder -Version '9.9.9' -CMake $cmake; throw 'Expected version rejection.' }
    catch { if ($_.Exception.Message -notlike 'Build version*does not match*') { throw } }
    Assert ((Read-Calls).Count -eq 0) 'A mismatched version reached the toolchain.'
    $env:FLSL_BUILD_TEST_FAIL = 'flutter'
    try { & $builder -CMake $cmake; throw 'Expected tool failure.' }
    catch { if ($_.Exception.Message -notlike '*failed with exit code 7') { throw } }
    Assert-Restored
    Assert (@(Read-Calls | Where-Object { $_.tool -ne 'flutter' }).Count -eq 0) 'Build continued after a failed command.'
    [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
    $env:FLSL_BUILD_TEST_FAIL = 'cargo'
    try { & $builder -CMake $cmake; throw 'Expected Rust build failure.' }
    catch { if ($_.Exception.Message -notlike '*failed with exit code 7') { throw } }
    Assert-Restored
    Assert (@(Read-Calls | Where-Object { $_.tool -in @('dart', 'cmake') }).Count -eq 0) 'Build continued after a failed Rust command.'
    $env:FLSL_BUILD_TEST_FAIL = $null

    foreach ($skip in @($true, $false)) {
        [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
        & $packager -SkipChecks:$skip -FullTests
        Assert-Restored
        $calls = Read-Calls
        $checks = @($calls | Where-Object { $_.tool -in @('runner-check', 'native-check', 'flutter-check') -or $_.args -contains 'analyze' -or $_.args -contains 'test' -or $_.args -contains 'clippy' })
        Assert (($checks.Count -eq 0) -eq $skip) 'Release check selection was not respected.'
        if (!$skip) {
            Assert (@($calls | Where-Object { $_.tool -eq 'flutter-check' -and $_.args -contains 'True' }).Count -eq 1) 'FullTests was not forwarded.'
            Assert (@($calls | Where-Object { $_.tool -eq 'cargo' -and $_.args -contains 'test' -and $_.args -contains '--locked' }).Count -eq 2) 'Rust tests did not use the locked dependencies.'
            Assert (@($calls | Where-Object { $_.tool -eq 'cargo' -and $_.args -contains 'clippy' -and $_.args -contains '--locked' -and $_.args -contains '-D' -and $_.args -contains 'warnings' }).Count -eq 2) 'Rust warning checks were not run.'
            foreach ($check in @('test', 'clippy')) {
                $sdkCheck = @($calls | Where-Object {
                    $_.tool -eq 'cargo' -and $_.args -contains $check -and
                    $_.args -contains 'third_party/meridian/Cargo.toml' -and $_.args -contains '--all-features'
                })
                Assert ($sdkCheck.Count -eq 1) "Missing SDK $check with optional room and forwarding features."
            }
        }
        $artifacts = @(Get-ChildItem -LiteralPath (Join-Path $fixture 'dist') -File)
        Assert ($artifacts.Count -eq 6) 'The packager did not create six release artifacts.'
        foreach ($artifact in ($artifacts | Where-Object { $_.Extension -ne '.sha256' })) {
            $digest = (Get-FileHash -LiteralPath $artifact.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            Assert ((Get-Content -LiteralPath "$($artifact.FullName).sha256" -Raw -Encoding UTF8).Trim() -eq "$digest  $($artifact.Name)") 'Artifact checksum mismatch.'
        }
        $archive = [IO.Compression.ZipFile]::OpenRead((Join-Path $fixture 'dist/FlSteamLua-1.2.3-source.zip'))
        try {
            foreach ($name in @('scripts/build-windows.ps1', 'scripts/build-environment.ps1', 'build.env.example', 'README.en.md', 'THIRD-PARTY-NOTICES.en.md', 'native/lan_transfer_engine/Cargo.toml', 'native/lan_transfer_engine/Cargo.lock', 'third_party/meridian/Cargo.toml', 'third_party/meridian/plugins/steam/icon.png')) { Assert ($null -ne $archive.GetEntry($name)) "Source archive missing $name" }
            Assert (@($archive.Entries | Where-Object FullName -eq 'third_party/meridian/Cargo.toml').Count -eq 1) 'Expected one copy of the Meridian workspace.'
            Assert ($null -eq $archive.GetEntry('build.env')) 'The local environment file leaked into the source archive.'
        } finally { $archive.Dispose() }
    }
    $config = Get-Content -LiteralPath (Join-Path $fixture 'build.env') -Raw -Encoding UTF8
    Write-FixtureText 'build.env' 'FLUTTER_COMMAND=.temp/sdk/bin/flutter.bat'
    $env:FLUTTER_ROOT = 'missing-inherited-sdk'
    [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
    & (Join-Path $fixture 'scripts/build-environment.ps1') flutter --version
    Assert ((Read-Calls)[0].args -contains '--version') 'The configured Flutter command did not override the inherited SDK.'
    Assert ($env:FLUTTER_ROOT -eq 'missing-inherited-sdk') 'The inherited Flutter SDK was not restored.'
    Remove-Item -LiteralPath (Join-Path $fixture 'build.env')
    $env:FLUTTER_ROOT = $null
    $env:PATH = (Join-Path $fixture '.temp/sdk/bin') + [IO.Path]::PathSeparator + $env:PATH
    [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
    & (Join-Path $fixture 'scripts/build-environment.ps1') flutter --version
    Assert ((Read-Calls)[0].args -contains '--version') 'Flutter was not discovered from PATH without build.env.'
    Write-FixtureText 'build.env' $config
    [IO.File]::WriteAllText((Join-Path $fixture '.temp/calls.jsonl'), '')
    & (Join-Path $fixture 'scripts/build-environment.ps1') cargo --version
    Assert ((Read-Calls)[0].tool -eq 'cargo' -and (Read-Calls)[0].args -contains '--version') 'The configured Cargo command was not used.'
    Write-Output 'PASS: Debug/Release Rust builds, packages and SHA-256, local configuration and PATH discovery, source exclusion, failure boundaries and environment restoration.'
} finally {
    foreach ($name in $previousEnvironment.Keys) { [Environment]::SetEnvironmentVariable($name, $previousEnvironment[$name], 'Process') }
    $resolved = [IO.Path]::GetFullPath($fixture)
    $allowed = [IO.Path]::GetFullPath($fixtureRoot) + [IO.Path]::DirectorySeparatorChar
    if (!$resolved.StartsWith($allowed, [StringComparison]::OrdinalIgnoreCase)) { throw 'Fixture cleanup escaped its task directory.' }
    if (Test-Path -LiteralPath $resolved) { Remove-Item -LiteralPath $resolved -Recurse -Force }
}
