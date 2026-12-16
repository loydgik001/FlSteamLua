#Requires -Version 7.0
[CmdletBinding()]
param(
    [string]$Version,
    [string]$Remote = 'gitee',
    [switch]$Commit,
    [string]$CommitMessage,
    [switch]$SkipBuild,
    [switch]$SkipChecks
)

$ErrorActionPreference = 'Stop'
$projectRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..'))
. (Join-Path $PSScriptRoot 'gitee-auth.ps1')

function Invoke-Git {
    param([Parameter(ValueFromRemainingArguments)][string[]]$Arguments)
    $result = & git @Arguments
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments[0]) failed with exit code $LASTEXITCODE." }
    $result
}

Push-Location -LiteralPath $projectRoot
try {
    $manifest = Select-String -LiteralPath 'pubspec.yaml' -Pattern '^version:\s*([^+\s]+)'
    if (!$manifest) { throw 'pubspec.yaml has no version.' }
    $manifestVersion = $manifest.Matches[0].Groups[1].Value
    $version = if ($Version) { $Version.TrimStart('v') } else { $manifestVersion }
    if ($version -ne $manifestVersion) { throw 'Version must match pubspec.yaml.' }
    $appSource = Get-Content -LiteralPath 'lib/core/app_release.dart' -Raw -Encoding utf8
    if ($appSource -notmatch "defaultValue:\s*'$([regex]::Escape($version))'") {
        throw 'Update the default appVersion in lib/core/app_release.dart before releasing.'
    }
    $notes = & (Join-Path $PSScriptRoot 'get-release-notes.ps1') -Version $version
    $tag = "v$version"
    $branch = Invoke-Git symbolic-ref --quiet --short HEAD
    $pushUrls = @(Invoke-Git remote get-url --push --all $Remote)
    if ($pushUrls.Count -ne 1 -or $pushUrls[0] -notmatch '^(?:https://gitee\.com/|git@gitee\.com:)([A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+?)(?:\.git)?$') {
        throw 'The release remote must have exactly one Gitee push URL.'
    }
    $repository = $Matches[1]
    $headers = Get-GiteePublishHeaders -Repository $repository
    Test-GiteePublishAccess -Repository $repository -Headers $headers
    # Read the push destination directly; never fetch from a different fetch URL.
    Invoke-Git fetch --no-tags $pushUrls[0] "refs/heads/$branch" | Out-Host
    & git merge-base --is-ancestor FETCH_HEAD HEAD
    if ($LASTEXITCODE -ne 0) { throw 'The Gitee branch has changes missing locally. Integrate them before releasing.' }
    $dirty = @(Invoke-Git status --porcelain)
    if ($dirty.Count -and !$Commit) {
        throw 'Commit your changes first, or pass -Commit to include all current changes in the release commit.'
    }
    Invoke-Git diff --check | Out-Host
    Invoke-Git diff --cached --check | Out-Host
    $localTag = @(Invoke-Git tag --list $tag)
    if ($localTag.Count -and ($dirty.Count -or (Invoke-Git rev-parse "$tag^{commit}") -ne (Invoke-Git rev-parse HEAD))) {
        throw "Tag $tag already belongs to another working-tree state. Use a new version."
    }
    $remoteTag = @(Invoke-Git ls-remote $pushUrls[0] "refs/tags/$tag" "refs/tags/$tag^{}")
    if ($remoteTag.Count -and (!$localTag.Count -or ($remoteTag[-1] -split '\s+')[0] -ne (Invoke-Git rev-parse HEAD))) {
        throw "Remote tag $tag does not match the local release. Fetch and inspect it before publishing."
    }
    if (!$SkipBuild) {
        & (Join-Path $PSScriptRoot 'build-release.ps1') -Version $version -SkipChecks:$SkipChecks
    }
    $dist = Join-Path $projectRoot 'dist'
    $artifacts = @(
        "FlSteamLua-$version-windows-x64-setup.exe",
        "FlSteamLua-$version-windows-x64.zip",
        "FlSteamLua-$version-source.zip"
    ) | ForEach-Object { Join-Path $dist $_ }
    $files = foreach ($path in $artifacts) {
        $file = Get-Item -LiteralPath $path
        $checksumPath = "$path.sha256"
        $expected = "$( (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() )  $($file.Name)"
        if ((Get-Content -LiteralPath $checksumPath -Raw -Encoding utf8).Trim() -ne $expected) {
            throw "Checksum mismatch: $($file.Name). Rebuild the release."
        }
        $path
        $checksumPath
    }
    # In resume mode, ensure the source archive still describes this checkout.
    $sourceZip = [IO.Compression.ZipFile]::OpenRead($artifacts[2])
    try {
        $sourceFiles = @(Invoke-Git ls-files --cached --others --exclude-standard -- .github .gitignore .metadata .vscode AGENTS.md CHANGELOG.md LICENSE README.md README.en.md THIRD-PARTY-NOTICES.md THIRD-PARTY-NOTICES.en.md build.env.example pubspec.yaml pubspec.lock analysis_options.yaml l10n.yaml lib assets bin docs extensions native packaging packages scripts tool test third_party windows)
        $sourceFiles = @($sourceFiles | Where-Object { Test-Path -LiteralPath $_ -PathType Leaf })
        if ($sourceZip.Entries.Count -ne $sourceFiles.Count) { throw 'Source archive is stale. Rebuild the release.' }
        foreach ($file in $sourceFiles) {
            $entry = $sourceZip.GetEntry($file.Replace('\', '/'))
            if (!$entry) { throw "Source archive is missing $file. Rebuild the release." }
            $stream = $entry.Open()
            try { $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData($stream)) }
            finally { $stream.Dispose() }
            if ($digest -ne (Get-FileHash -LiteralPath $file -Algorithm SHA256).Hash) {
                throw "Source archive differs at $file. Rebuild the release."
            }
        }
    } finally { $sourceZip.Dispose() }
    if (@(Invoke-Git status --porcelain).Count) {
        if (!$Commit) { throw 'Build changed tracked files. Review and commit them before publishing.' }
        if (!$CommitMessage) { $CommitMessage = "Release v$version" }
        Invoke-Git add --all | Out-Host
        Invoke-Git commit -m $CommitMessage | Out-Host
    }
    if (!$localTag.Count) {
        & (Join-Path $PSScriptRoot 'tag-release.ps1') -Version $version -NoPush
    }
    # Branch and tag are delivered together; no force push or history rewriting.
    Invoke-Git push --atomic $Remote "HEAD:refs/heads/$branch" "refs/tags/$tag" | Out-Host
    $notesPath = Join-Path $dist "release-notes-$version.md"
    [IO.File]::WriteAllText($notesPath, "$notes`n", [Text.UTF8Encoding]::new($false))
    & (Join-Path $PSScriptRoot 'publish-gitee-release.ps1') -Repository $repository -Tag $tag -NotesPath $notesPath -Files $files
} finally {
    Pop-Location
}
