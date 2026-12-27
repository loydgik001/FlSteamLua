#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidateSet('Debug', 'Release')][string]$Configuration,
    [Parameter(Mandatory)][string]$CargoCommand
)

$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$applicationDirectory = Join-Path $projectRoot "build/windows/x64/runner/$Configuration"
$source = Join-Path $projectRoot 'third_party/meridian'
if (Test-Path -LiteralPath (Join-Path $projectRoot '.git')) {
    $entry = & git -C $projectRoot ls-files --stage -- third_party/meridian
    if ($LASTEXITCODE) { throw 'Cannot read the Meridian submodule revision.' }
    if ($entry -match '^160000 ') {
        & git -C $projectRoot submodule update --init --checkout -- third_party/meridian
        if ($LASTEXITCODE) { throw 'Cannot check out the pinned Meridian revision.' }
    }
}
$script = Join-Path $source 'build.ps1'
if (!(Test-Path -LiteralPath $script -PathType Leaf)) {
    throw 'The Meridian source is missing. Initialize third_party/meridian or extract the complete source archive.'
}
& $script -Configuration $Configuration -CargoCommand $CargoCommand -TargetDirectory (Join-Path $projectRoot 'build/multiplayer_engine') -OutputDirectory $applicationDirectory -Embedded

# Incremental builds may still contain both standalone Steam plugins.
$bundled = (Resolve-Path -LiteralPath (Join-Path $applicationDirectory 'data/multiplayer')).Path
foreach ($name in 'steam_ports', 'virtual_lan') {
    $path = Join-Path $bundled $name
    if (!(Test-Path -LiteralPath $path -PathType Container)) { continue }
    $old = Get-Item -LiteralPath $path
    if ($old.Parent.FullName -ne $bundled -or $old.LinkType) { throw 'Unexpected plugin output path.' }
    Remove-Item -LiteralPath $old.FullName -Recurse -Force
}
