param(
    [string]$Owner = 'WBBB3',
    [string]$Repo = 'W3bToolbox-repo',
    [string]$Branch = 'main',
    [string]$CommitMessage = 'release: v2.1.0',
    [string]$Root = ''
)

$ErrorActionPreference = 'Continue'
$gh = 'C:\Program Files\GitHub CLI\gh.exe'
if (-not $Root) { $Root = Split-Path -Parent $PSScriptRoot }
$full = "$Owner/$Repo"

function Jq($path) { (& $gh api $path --jq .sha 2>$null | Out-String).Trim() }

Write-Host "[1/6] repo $full"
& $gh repo view $full 2>$null | Out-Null
if ($LASTEXITCODE -ne 0) {
    & $gh repo create $full --public --add-readme --description "W3bToolbox Dalamud plugin repository" 2>&1 | Out-Host
    Start-Sleep -Seconds 3
}
else {
    Write-Host "      exists"
}

Write-Host '[2/6] ensure initial commit'
$parent = (& $gh api "/repos/$full/git/ref/heads/$Branch" --jq .object.sha 2>$null | Out-String).Trim()
if (-not $parent -or $parent.Length -lt 6) {
    Write-Host '      empty repo, creating initial commit via contents API'
    $init = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes("# $Repo`n"))
    $body = @{ message = 'init'; content = $init } | ConvertTo-Json -Compress
    $body | & $gh api --method PUT "/repos/$full/contents/README.md" --input - 2>&1 | Out-Null
    Start-Sleep -Seconds 2
    $parent = (& $gh api "/repos/$full/git/ref/heads/$Branch" --jq .object.sha 2>$null | Out-String).Trim()
}
Write-Host "      parent=$parent"

Write-Host '[3/6] upload blobs'
$files = Get-ChildItem $Root -Recurse -File | Where-Object {
    $rel = $_.FullName.Substring($Root.Length).TrimStart('\').Replace('\', '/')
    -not ($rel -like '.git/*')
}

$tree = @()
foreach ($f in $files) {
    $rel = $f.FullName.Substring($Root.Length).TrimStart('\').Replace('\', '/')
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
    $body = @{ content = $b64; encoding = 'base64' } | ConvertTo-Json -Compress
    $sha = ""
    for ($try = 0; $try -lt 3 -and -not $sha; $try++) {
        $resp = ($body | & $gh api --method POST "/repos/$full/git/blobs" --input - 2>$null | Out-String)
        try { $sha = ($resp | ConvertFrom-Json).sha } catch { Start-Sleep -Seconds 1 }
    }
    if (-not $sha) { throw "blob failed: $rel" }
    $tree += @{ path = $rel; mode = '100644'; type = 'blob'; sha = $sha }
    Write-Host ("      {0} ({1} KB)" -f $rel, [math]::Round($f.Length / 1KB, 1))
}

Write-Host '[4/6] tree + commit'
$treeBody = @{ tree = $tree } | ConvertTo-Json -Depth 10 -Compress
$treeSha = ($treeBody | & $gh api --method POST "/repos/$full/git/trees" --input - --jq .sha 2>$null | Out-String).Trim()
if (-not $treeSha) { throw 'tree failed' }

if ($parent -and $parent.Length -ge 6) {
    $commitBody = '{"message":"' + $CommitMessage + '","tree":"' + $treeSha + '","parents":["' + $parent + '"]}'
}
else {
    $commitBody = '{"message":"' + $CommitMessage + '","tree":"' + $treeSha + '","parents":[]}'
}
$commitSha = ($commitBody | & $gh api --method POST "/repos/$full/git/commits" --input - --jq .sha 2>$null | Out-String).Trim()
if (-not $commitSha) { throw 'commit failed' }
Write-Host "      commit=$commitSha"

Write-Host '[5/6] update branch'
$refBody = @{ sha = $commitSha; force = $true } | ConvertTo-Json -Compress
$refBody | & $gh api --method PATCH "/repos/$full/git/refs/heads/$Branch" --input - 2>&1 | Out-Host

$ver = (Get-Content (Join-Path $Root 'dist\W3bToolbox\W3bToolbox.json') -Raw | ConvertFrom-Json).AssemblyVersion
$tag = 'v' + ($ver -replace '\.0$', '')

Write-Host "[6/6] tag $tag"
$tagBody = @{ ref = "refs/tags/$tag"; sha = $commitSha } | ConvertTo-Json -Compress
$tagBody | & $gh api --method POST "/repos/$full/git/refs" --input - 2>&1 | Out-Host

Write-Host ''
Write-Host "https://github.com/$full"
Write-Host "repo.json: https://raw.githubusercontent.com/$full/$Branch/repo.json"
