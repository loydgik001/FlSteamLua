#Requires -Version 7.0
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$Tag,
    [Parameter(Mandatory)][string]$NotesPath,
    [Parameter(Mandatory)][string[]]$Files,
    [string]$Repository = 'LoyDgIk/FlSteamLua',
    [string]$Name,
    [switch]$Prerelease,
    [switch]$KeepPreviousAttachments
)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'gitee-auth.ps1')
if ($Repository -notmatch '^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$') { throw 'Repository must be owner/repository.' }
if (!$Name) { $Name = "$($Repository.Split('/')[-1]) $Tag" }
$notes = Get-Content -LiteralPath $NotesPath -Raw -Encoding utf8
if ([string]::IsNullOrWhiteSpace($notes)) { throw 'Release notes are empty.' }
$artifacts = @($Files | ForEach-Object { Get-Item -Path $_ -ErrorAction Stop })
if (!$artifacts -or @($artifacts | Where-Object { $_.PSIsContainer }).Count) {
    throw 'Files must identify release artifacts.'
}
if (@($artifacts.Name | Select-Object -Unique).Count -ne $artifacts.Count) {
    throw 'Release artifact names must be unique.'
}
$base = "https://gitee.com/api/v5/repos/$Repository"
$headers = Get-GiteePublishHeaders -Repository $Repository
$encodedTag = [Uri]::EscapeDataString($Tag)
# The tag must already be present on Gitee; publishing never creates a tag at an unrelated HEAD.
git check-ref-format "refs/tags/$Tag"
if ($LASTEXITCODE -ne 0) { throw 'Invalid release tag.' }
$refs = @(git ls-remote --exit-code "git@gitee.com:$Repository.git" "refs/tags/$Tag" "refs/tags/$Tag^{}")
if ($LASTEXITCODE -ne 0 -or !$refs) { throw 'Push the release tag to Gitee before publishing.' }
$commitish = ($refs[-1] -split '\s+')[0]
$response = Invoke-WebRequest -Uri "$base/releases/tags/$encodedTag" -Headers $headers -SkipHttpErrorCheck -TimeoutSec 30
$release = $null
if ($response.StatusCode -eq 200) {
    $release = $response.Content | ConvertFrom-Json
} elseif ($response.StatusCode -ne 404) {
    throw "Cannot check Gitee release: HTTP $($response.StatusCode)"
}
# Gitee returns HTTP 200 with JSON null for an existing tag without a release.
if (!$release) {
    $body = @{
        tag_name = $Tag
        target_commitish = $commitish
        name = $Name
        body = $notes
        prerelease = [bool]$Prerelease
    } | ConvertTo-Json
    $release = Invoke-RestMethod -Method Post -Uri "$base/releases" -Headers $headers -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes($body)) -TimeoutSec 30
}
if ("$($release.id)" -notmatch '^[1-9][0-9]*$') { throw 'Gitee returned a release without a valid ID.' }

function Get-GiteeReleaseAttachments([long]$ReleaseId) {
    $page = 1
    do {
        $batch = Invoke-RestMethod -Uri "$base/releases/$ReleaseId/attach_files?per_page=100&page=$page" -Headers $headers -TimeoutSec 30
        foreach ($attachment in $batch) { $attachment }
        $page++
    } while ($batch.Count -eq 100)
}

$releases = @()
$page = 1
do {
    $batch = Invoke-RestMethod -Uri "$base/releases?per_page=100&page=$page&direction=desc" -Headers $headers -TimeoutSec 30
    foreach ($item in $batch) {
        if ("$($item.id)" -notmatch '^[1-9][0-9]*$') { throw 'Gitee returned a release without a valid ID.' }
        $releases += $item
    }
    $page++
} while ($batch.Count -eq 100)
$retained = @($releases | Select-Object -First 5)
if ($release.id -notin $retained.id) { throw 'Current release is not among the latest five Gitee releases. Publish a new version.' }
if (!$KeepPreviousAttachments) {
    foreach ($oldRelease in ($releases | Select-Object -Skip 5)) {
        # Collect every page before deleting so attachment pagination does not shift.
        $attachments = @(Get-GiteeReleaseAttachments -ReleaseId $oldRelease.id)
        foreach ($attachment in $attachments) {
            if ("$($attachment.id)" -notmatch '^[1-9][0-9]*$') { throw 'Gitee returned an attachment without a valid ID.' }
            $null = Invoke-RestMethod -Method Delete -Uri "$base/releases/$($oldRelease.id)/attach_files/$($attachment.id)" -Headers $headers -TimeoutSec 30
            Write-Output "Removed old release attachment: $($oldRelease.tag_name)/$($attachment.name)"
        }
    }
}
$existing = @(Get-GiteeReleaseAttachments -ReleaseId $release.id)
foreach ($file in $artifacts) {
    $published = @($existing | Where-Object { $_.name -eq $file.Name })
    if ($published.Count) {
        if ($published.Count -ne 1 -or $published[0].size -ne $file.Length) {
            throw "Published attachment differs from the local file: $($file.Name). Use a new version."
        }
        if ($file.Extension -eq '.sha256') {
            $remoteHash = Invoke-RestMethod -Uri $published[0].browser_download_url -TimeoutSec 30
            if ($remoteHash.Trim() -ne (Get-Content -LiteralPath $file.FullName -Raw -Encoding utf8).Trim()) {
                throw "Published checksum differs from the local file: $($file.Name). Use a new version."
            }
        }
        Write-Output "Already published: $($file.Name)"
        continue
    }
    $uploaded = Invoke-RestMethod -Method Post -Uri "$base/releases/$($release.id)/attach_files" -Headers $headers -Form @{ file = $file } -TimeoutSec 600
    if ($uploaded.name -ne $file.Name -or $uploaded.size -ne $file.Length) {
        throw "Gitee returned unexpected attachment metadata for $($file.Name)."
    }
    Write-Output "Published: $($file.Name)"
}
Write-Output "https://gitee.com/$Repository/releases/tag/$encodedTag"
