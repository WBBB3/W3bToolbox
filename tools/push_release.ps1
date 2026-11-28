param(
    [string]$Owner = 'WBBB3',
    [string]$Repo = 'W3bToolbox',
    [string]$Branch = 'main'
)

$gh = 'C:\Program Files\GitHub CLI\gh.exe'
$root = 'E:\Documents\deepseek-harness\default-workspace\publish'
$full = "$Owner/$Repo"

$manifest = Get-Content (Join-Path $root 'dist\W3bToolbox\W3bToolbox.json') -Raw | ConvertFrom-Json
$verFull = $manifest.AssemblyVersion
$verShort = $verFull -replace '\.0$', ''

Write-Host "version: $verFull (tag v$verShort)"

function Api-Post($path, $json) {
    return ($json | & $gh api --method POST $path --input - 2>&1 | Out-String)
}

$parent = (& $gh api "/repos/$full/git/ref/heads/$Branch" --jq .object.sha 2>$null | Out-String).Trim()
Write-Host "parent=$parent"

$files = Get-ChildItem $root -Recurse -File | Where-Object { $_.FullName -notlike '*\.git\*' }
$tree = @()
foreach ($f in $files) {
    $rel = $f.FullName.Substring($root.Length).TrimStart('\').Replace('\', '/')
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
    $json = (@{ content = $b64; encoding = 'base64' } | ConvertTo-Json -Compress)
    $sha = ''
    for ($i = 0; $i -lt 3 -and -not $sha; $i++) {
        $resp = Api-Post "/repos/$full/git/blobs" $json
        if ($resp -match '"sha"\s*:\s*"([0-9a-f]{40,64})"') { $sha = $Matches[1] }
        else { Start-Sleep -Seconds 1 }
    }
    if (-not $sha) { throw "blob failed: $rel" }
    $tree += @{ path = $rel; mode = '100644'; type = 'blob'; sha = $sha }
    Write-Host "  ok $rel"
}

$treeJson = (@{ tree = $tree } | ConvertTo-Json -Depth 10 -Compress)
$treeResp = Api-Post "/repos/$full/git/trees" $treeJson
if ($treeResp -notmatch '"sha"\s*:\s*"([0-9a-f]{40,64})"') { throw "tree failed: $treeResp" }
$treeSha = $Matches[1]

$msg = "release: v$verShort"
$commitJson = '{"message":"' + $msg + '","tree":"' + $treeSha + '","parents":["' + $parent + '"]}'
$commitResp = Api-Post "/repos/$full/git/commits" $commitJson
if ($commitResp -notmatch '"sha"\s*:\s*"([0-9a-f]{40,64})"') { throw "commit failed: $commitResp" }
$commitSha = $Matches[1]
Write-Host "commit=$commitSha"

$refJson = '{"sha":"' + $commitSha + '","force":true}'
$refResp = ($refJson | & $gh api --method PATCH "/repos/$full/git/refs/heads/$Branch" --input - 2>&1 | Out-String)
if ($refResp -notmatch 'refs/heads') { Write-Host "ref warn: $refResp" }

# tag: delete if exists, then create
& $gh api --method DELETE "/repos/$full/git/refs/tags/v$verShort" 2>$null | Out-Null
$tagJson = '{"ref":"refs/tags/v' + $verShort + '","sha":"' + $commitSha + '"}'
$tagResp = ($tagJson | & $gh api --method POST "/repos/$full/git/refs" --input - 2>&1 | Out-String)
if ($tagResp -notmatch 'refs/tags') { Write-Host "tag warn: $tagResp" }

Write-Host ''
Write-Host "https://github.com/$full"
Write-Host "repo: https://raw.githubusercontent.com/$full/$Branch/repo.json"
