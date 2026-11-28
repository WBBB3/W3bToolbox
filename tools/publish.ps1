<#
发布脚本：一条命令完成「打包 → 生成 repo.json → 提交 → 打 tag → 推送」

用法（在仓库根目录执行）：
  pwsh tools\发布.ps1                  # 用当前 csproj 里的版本发布
  pwsh tools\发布.ps1 -Bump patch      # 先把版本 +1（patch/minor/major）再发布
  pwsh tools\发布.ps1 -NoPush          # 只本地打包和生成 repo.json，不推送

前置：已安装 Git，并且仓库已配置 origin（git remote add origin ...）
#>

param(
    [ValidateSet('none', 'patch', 'minor', 'major')]
    [string]$Bump = 'none',
    [switch]$NoPush
)

$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
Set-Location $root

function Step($name, $block) {
    Write-Host "== $name" -ForegroundColor Cyan
    & $block
}

$csproj = Join-Path $root 'plugin\WaibibaboToolbox\WaibibaboToolbox.csproj'
if (-not (Test-Path $csproj)) { throw "找不到 csproj：$csproj" }

$text = [System.IO.File]::ReadAllText($csproj)
$m = [regex]::Match($text, '<Version>(\d+)\.(\d+)\.(\d+)\.0</Version>')
if (-not $m.Success) { throw 'csproj 里没有找到 <Version>x.y.z.0</Version>' }

$major = [int]$m.Groups[1].Value
$minor = [int]$m.Groups[2].Value
$patch = [int]$m.Groups[3].Value

if ($Bump -ne 'none') {
    switch ($Bump) {
        'major' { $major++; $minor = 0; $patch = 0 }
        'minor' { $minor++; $patch = 0 }
        'patch' { $patch++ }
    }
}

$version = "$major.$minor.$patch.0"
$short = "$major.$minor.$patch"
Step "版本：$short" {
    $text = $text -replace '<Version>[\d\.]+</Version>', "<Version>$version</Version>"
    [System.IO.File]::WriteAllText($csproj, $text, (New-Object System.Text.UTF8Encoding($false)))
}

Step '构建' {
    $env:APPDATA = "$root\_appdata2"
    $env:LOCALAPPDATA = "$root\_appdata2"
    $env:DOTNET_CLI_HOME = "$root\_dnhome2"
    $env:NUGET_PACKAGES = "$root\_nuget2"
    & dotnet build (Join-Path $root 'plugin\WaibibaboToolbox') -c Release --nologo | Out-Host
    if ($LASTEXITCODE -ne 0) { throw '构建失败' }
}

Step '同步到 dist' {
    $dist = Join-Path $root 'publish\dist\W3bToolbox'
    New-Item -ItemType Directory -Force $dist | Out-Null
    $out = Join-Path $root 'plugin\WaibibaboToolbox\bin\Release'
    Copy-Item (Join-Path $out 'W3bToolbox.dll') $dist -Force
    Copy-Item (Join-Path $out 'W3bToolbox.json') $dist -Force
    Copy-Item (Join-Path $out 'Microsoft.Web.WebView2.Core.dll') $dist -Force
    Copy-Item (Join-Path $out 'Microsoft.Web.WebView2.WinForms.dll') $dist -Force
    Copy-Item (Join-Path $root 'plugin\WaibibaboToolbox\libs\webview2\WebView2Loader.dll') $dist -Force
    New-Item -ItemType Directory -Force (Join-Path $dist 'images') | Out-Null
    Copy-Item (Join-Path $root 'plugin\dist\W3bToolbox\images\icon.png') (Join-Path $dist 'images\icon.png') -Force
    Copy-Item (Join-Path $root 'plugin\dist\W3bToolbox\images\icon.png') (Join-Path $root 'publish\icon.png') -Force

    # 清单里的版本同步
    $manifest = Join-Path $dist 'W3bToolbox.json'
    $obj = Get-Content $manifest -Raw -Encoding UTF8 | ConvertFrom-Json
    $obj.Version = $version
    $obj.AssemblyVersion = $version
    $obj | ConvertTo-Json -Depth 8 | Set-Content $manifest -Encoding UTF8

    Get-ChildItem $dist -Recurse -File | Unblock-File
}

Step '生成 repo.json' {
    $remote = (& git remote get-url origin 2>$null)
    if ($remote -match 'github\.com[:/](?<owner>[^/]+)/(?<repo>[^/.]+)') {
        $owner = $Matches.owner
        $repo = $Matches.repo
    }
    else {
        $owner = 'onlyhy1'
        $repo = 'W3bToolbox-repo'
    }

    $base = "https://github.com/$owner/$repo"
    $tag = "v$short"
    $manifest = Get-Content (Join-Path $root 'publish\dist\W3bToolbox\W3bToolbox.json') -Raw -Encoding UTF8 | ConvertFrom-Json

    $entry = [ordered]@{
        Author                 = $manifest.Author
        Name                   = $manifest.Name
        InternalName           = $manifest.InternalName
        AssemblyVersion        = $version
        TestingAssemblyVersion = $null
        Description            = $manifest.Description
        ApplicableVersion      = 'any'
        RepoUrl                = $base
        Tags                   = @('utility')
        IsHide                 = $false
        IsTestingExclusive     = $false
        DalamudApiLevel        = $manifest.DalamudApiLevel
        TestingDalamudApiLevel = $null
        DownloadLinkInstall    = "$base/releases/download/$tag/W3bToolbox-$short.zip"
        DownloadLinkUpdate     = "$base/releases/download/$tag/W3bToolbox-$short.zip"
        DownloadLinkTesting    = $null
        LoadRequiredState      = 0
        LoadSync               = $false
        CanUnloadAsync         = $false
        LoadPriority           = 0
        IconUrl                = "$base/raw/main/icon.png"
        ImageUrls              = @()
        LastUpdate             = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
        Changelog              = "更新到 v$short"
    }

    @($entry) | ConvertTo-Json -Depth 8 |
        Set-Content (Join-Path $root 'publish\repo.json') -Encoding UTF8

    Write-Host "仓库地址：https://raw.githubusercontent.com/$owner/$repo/main/repo.json"
}

if ($NoPush) {
    Write-Host '已跳过推送（-NoPush）' -ForegroundColor Yellow
    return
}

Step '提交并推送' {
    Push-Location (Join-Path $root 'publish')
    try {
        & git add -A
        & git commit -m "release: v$short"
        & git tag "v$short"
        & git push
        & git push --tags
    }
    finally {
        Pop-Location
    }
}

Write-Host "完成：v$short" -ForegroundColor Green

