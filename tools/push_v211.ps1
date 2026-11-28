param(
    [string]$Owner = 'WBBB3',
    [string]$Repo = 'W3bToolbox',
    [string]$Branch = 'main'
)

$gh = 'C:\Program Files\GitHub CLI\gh.exe'
$root = 'E:\Documents\deepseek-harness\default-workspace\publish'
$full = "$Owner/$Repo"

function Api-Post($path, $json) {
    $r = ($json | & $gh api --method POST $path --input - 2>&1 | Out-String)
    return $r
}

# parent
$parent = (& $gh api "/repos/$full/git/ref/heads/$Branch" --jq .object.sha 2>$null | Out-String).Trim()
Write-Host "parent=$parent"

$files = Get-ChildItem $root -Recurse -File | Where-Object { $_.FullName -notlike '*\.git\*' }
$tree = @()
foreach ($f in $files) {
    $rel = $f.FullName.Substring($root.Length).TrimStart('\').Replace('\', '/')
    $b64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($f.FullName))
    $json = (@{ content = $b64; encoding = 'base64' } | ConvertTo-Json -Compress)
    $ok = $false
    for ($i = 0; $i -lt 3 -and -not $ok; $i++) {
        $resp = Api-Post "/repos/$full/git/blobs" $json
        if ($resp -match '"sha"\s*:\s*"([0-9a-f]{40,64})"') {
            $sha = $Matches[1]
            $ok = $true
        }
        else {
            Write-Host "  retry $rel : $($resp.Substring(0, [Math]::Min(160, $resp.Length)))"
            Start-Sleep -Seconds 1
        }
    }
    if (-not $ok) { throw "blob failed: $rel" }
    $tree += @{ path = $rel; mode = '100644'; type = 'blob'; sha = $sha }
    Write-Host ("  ok $rel")
}

$treeJson = (@{ tree = $tree } | ConvertTo-Json -Depth 10 -Compress)
$treeResp = Api-Post "/repos/$full/git/trees" $treeJson
if ($treeResp -notmatch '"sha"\s*:\s*"([0-9a-f]{40,64})"') { throw "tree failed: $treeResp" }
$treeSha = $Matches[1]

$msg = 'release: v2.1.1'
$commitJson = '{"message":"' + $msg + '","tree":"' + $treeSha + '","parents":["' + $parent + '"]}'
$commitResp = Api-Post "/repos/$full/git/commits" $commitJson
if ($commitResp -notmatch '"sha"\s*:\s*"([0-9a-f]{40,64})"') { throw "commit failed: $commitResp" }
$commitSha = $Matches[1]
Write-Host "commit=$commitSha"

$refJson = '{"sha":"' + $commitSha + '","force":true}'
$refResp = ($refJson | & $gh api --method PATCH "/repos/$full/git/refs/heads/$Branch" --input - 2>&1 | Out-String)
Write-Host "ref: $($refResp.Substring(0,[Math]::Min(120,$refResp.Length)))"

$tag = 'refs/tags/v2.1.1'
$tagJson = '{"ref":"' + $tag + '","sha":"' + $commitSha + '"}'
$tagResp = ($tagJson | & $gh api --method POST "/repos/$full/git/refs" --input - 2>&1 | Out-String)
Write-Host "tag: $($tagResp.Substring(0,[Math]::Min(120,$tagResp.Length)))"
