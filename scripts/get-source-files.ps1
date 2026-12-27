#Requires -Version 7.0
$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
$files = & git -C $projectRoot -c core.quotePath=false ls-files --cached --others --exclude-standard -- .github .gitignore .gitmodules .metadata .vscode AGENTS.md CHANGELOG.md LICENSE README.md README.en.md THIRD-PARTY-NOTICES.md THIRD-PARTY-NOTICES.en.md build.env.example pubspec.yaml pubspec.lock analysis_options.yaml l10n.yaml lib assets bin docs extensions native packaging packages scripts tool test third_party windows ':(exclude)third_party/meridian'
if ($LASTEXITCODE -or !$files) { throw 'Cannot enumerate corresponding source files.' }
$files | Where-Object { Test-Path -LiteralPath (Join-Path $projectRoot $_) -PathType Leaf }

# A source archive must build without the submodule's Git object database.
$meridian = Join-Path $projectRoot 'third_party/meridian'
$sources = & git -C $meridian -c core.quotePath=false ls-files --cached --others --exclude-standard -- .gitignore Cargo.toml Cargo.lock LICENSE THIRD-PARTY.txt README.md README.en.md build.ps1 crates plugins wiki
if ($LASTEXITCODE -or $sources -notcontains 'Cargo.toml') { throw 'Cannot enumerate Meridian sources.' }
foreach ($file in $sources) {
    if (Test-Path -LiteralPath (Join-Path $meridian $file) -PathType Leaf) { "third_party/meridian/$file" }
}
