#Requires -Version 7.0

function Enter-BuildEnvironment {
    param([string]$ProjectRoot, [string]$TempDirectory)
    $values = @{}
    $config = Join-Path $ProjectRoot 'build.env'
    if (Test-Path -LiteralPath $config -PathType Leaf) {
        $lineNumber = 0
        foreach ($line in Get-Content -LiteralPath $config -Encoding UTF8) {
            $lineNumber++
            $entry = $line.Trim()
            if (!$entry -or $entry.StartsWith('#')) { continue }
            if ($entry -notmatch '^(?<name>[A-Za-z_][A-Za-z0-9_]*)\s*=\s*(?<value>.*)$') {
                throw "Invalid environment assignment at build.env:$lineNumber."
            }
            $name = $Matches.name
            $value = $Matches.value.Trim()
            if ($value.StartsWith('"') -or $value.StartsWith("'")) {
                if ($value.Length -lt 2 -or $value[-1] -ne $value[0]) {
                    throw "Invalid quoting at build.env:$lineNumber."
                }
                $value = $value.Substring(1, $value.Length - 2)
            }
            if ($value) { $values[$name] = $value }
        }
    }
    foreach ($name in @('CARGO_HOME', 'RUSTUP_HOME')) {
        if ($values.ContainsKey($name)) {
            $values[$name] = Resolve-BuildPath -ProjectRoot $ProjectRoot -Path $values[$name]
        }
    }
    $previous = @{}
    foreach ($name in (@('TEMP', 'TMP', 'PATH', 'FLUTTER_ROOT', 'VISUAL_STUDIO_ROOT') + @($values.Keys) | Sort-Object -Unique)) {
        $previous[$name] = [Environment]::GetEnvironmentVariable($name, 'Process')
    }
    New-Item -ItemType Directory -Path $TempDirectory -Force | Out-Null
    if ($values.ContainsKey('FLUTTER_COMMAND') -and !$values.ContainsKey('FLUTTER_ROOT')) { $env:FLUTTER_ROOT = $null }
    if ($values.ContainsKey('VSWHERE_COMMAND') -and !$values.ContainsKey('VISUAL_STUDIO_ROOT')) { $env:VISUAL_STUDIO_ROOT = $null }
    foreach ($name in $values.Keys) { [Environment]::SetEnvironmentVariable($name, $values[$name], 'Process') }
    $env:TEMP = $TempDirectory
    $env:TMP = $TempDirectory
    return $previous
}

function Exit-BuildEnvironment {
    param([hashtable]$Previous)
    foreach ($name in $Previous.Keys) {
        if ($null -eq $Previous[$name]) {
            Remove-Item -LiteralPath "Env:$name" -ErrorAction SilentlyContinue
        } else {
            [Environment]::SetEnvironmentVariable($name, $Previous[$name], 'Process')
        }
    }
}

function Resolve-BuildPath {
    param([string]$ProjectRoot, [string]$Path)
    if ([IO.Path]::IsPathRooted($Path)) { return [IO.Path]::GetFullPath($Path) }
    return [IO.Path]::GetFullPath((Join-Path $ProjectRoot $Path))
}

function Get-BuildCommand {
    param([string]$ProjectRoot, [string]$Variable, [string[]]$Names, [string]$Explicit, [string[]]$Candidates = @())
    $configured = if ($Explicit) { $Explicit } else { [Environment]::GetEnvironmentVariable($Variable, 'Process') }
    if ($configured) {
        $path = Resolve-BuildPath -ProjectRoot $ProjectRoot -Path $configured
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
        $command = Get-Command $configured -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
        throw "Configured $Variable executable was not found."
    }
    foreach ($name in $Names) {
        $command = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($command) { return $command.Source }
    }
    foreach ($path in $Candidates) {
        if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
    }
    throw "$($Names[0]) was not found; configure $Variable in build.env."
}

function Get-FlutterToolchain {
    param([string]$ProjectRoot)
    if ($env:FLUTTER_ROOT) {
        $root = Resolve-BuildPath -ProjectRoot $ProjectRoot -Path $env:FLUTTER_ROOT
    } else {
        $flutter = Get-BuildCommand -ProjectRoot $ProjectRoot -Variable 'FLUTTER_COMMAND' -Names @('flutter.bat', 'flutter')
        $root = Split-Path -Parent (Split-Path -Parent $flutter)
    }
    $bin = Join-Path $root 'bin'
    $flutter = Join-Path $bin 'flutter.bat'
    $dart = Join-Path $bin 'dart.bat'
    if (!(Test-Path -LiteralPath $flutter -PathType Leaf) -or !(Test-Path -LiteralPath $dart -PathType Leaf)) {
        throw 'The configured Flutter SDK must contain bin/flutter.bat and bin/dart.bat.'
    }
    $env:FLUTTER_ROOT = $root
    $env:PATH = "$bin;$env:PATH"
    [pscustomobject]@{ Root = $root; Flutter = $flutter; Dart = $dart }
}

function Get-VisualStudioRoot {
    param([string]$ProjectRoot)
    if ($env:VISUAL_STUDIO_ROOT) {
        $root = Resolve-BuildPath -ProjectRoot $ProjectRoot -Path $env:VISUAL_STUDIO_ROOT
        if (!(Test-Path -LiteralPath $root -PathType Container)) { throw 'Configured VISUAL_STUDIO_ROOT was not found.' }
        return $root
    }
    $vswhere = Get-BuildCommand -ProjectRoot $ProjectRoot -Variable 'VSWHERE_COMMAND' -Names @('vswhere.exe') -Candidates @(
        (Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio/Installer/vswhere.exe')
    )
    $root = & $vswhere -latest -products '*' -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
    if ($LASTEXITCODE -ne 0 -or !$root) { throw 'Visual Studio with the x64 C++ toolchain was not found.' }
    return ($root | Select-Object -First 1).Trim()
}

if ($args.Count) {
    $ErrorActionPreference = 'Stop'
    $projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
    $tool = $args[0].ToLowerInvariant()
    $toolArguments = @($args | Select-Object -Skip 1)
    $previous = Enter-BuildEnvironment -ProjectRoot $projectRoot -TempDirectory (Join-Path $projectRoot '.temp/tools')
    Push-Location -LiteralPath $projectRoot
    try {
        $program = switch ($tool) {
            'flutter' { (Get-FlutterToolchain -ProjectRoot $projectRoot).Flutter }
            'dart' { (Get-FlutterToolchain -ProjectRoot $projectRoot).Dart }
            'cargo' { Get-BuildCommand -ProjectRoot $projectRoot -Variable 'CARGO_COMMAND' -Names @('cargo.exe', 'cargo') }
            'python' { Get-BuildCommand -ProjectRoot $projectRoot -Variable 'PYTHON_COMMAND' -Names @('python.exe', 'python') }
            'node' { Get-BuildCommand -ProjectRoot $projectRoot -Variable 'NODE_COMMAND' -Names @('node.exe', 'node') }
            default { throw 'Supported tools: flutter, dart, cargo, python, node.' }
        }
        & $program @toolArguments
        if ($LASTEXITCODE -ne 0) { throw "$tool failed with exit code $LASTEXITCODE." }
    } finally {
        Pop-Location
        Exit-BuildEnvironment -Previous $previous
    }
}
