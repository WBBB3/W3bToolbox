# 做成公开仓库 + 自动更新（一次配置，以后一条命令）

下面这套已经放在 `publish/` 目录里，配好之后每次更新只要跑一条命令。

## 目录结构（publish/ 就是要上传成 GitHub 仓库的内容）

```
publish/
├── repo.json                        // 玩家添加的仓库清单
├── icon.png                         // 仓库图标（必须能 https 访问）
├── README.md                        // 仓库首页说明
├── dist/W3bToolbox/                 // 已构建好的插件文件
│   ├── W3bToolbox.dll
│   ├── W3bToolbox.json
│   ├── images/icon.png
│   └── Microsoft.Web.WebView2.*.dll
├── tools/发布.ps1                    // 一键：打包 → 生成 repo.json → 提交 → 打 tag → 推送
└── .github/workflows/release.yml    // push tag 后自动发 Release 并回写 repo.json
```

---

## 一、第一次配置（只做一次）

### 1. 安装 Git

```
winget install --id Git.Git -e
```

装完重开终端，`git --version` 有输出即可。

### 2. 建 GitHub 仓库

网页上新建一个**公开**仓库，例如 `W3bToolbox-repo`，**不要**勾选添加 README。

### 3. 把 publish/ 初始化成仓库并推上去

```powershell
cd <你的路径>\publish
git init
git add -A
git commit -m "init"
git branch -M main
git remote add origin https://github.com/<你的账号>/W3bToolbox-repo.git
git push -u origin main
```

### 4. 刷新一次 repo.json（把 OWNER/REPO 换成真实地址）

```powershell
cd <你的路径>
pwsh publish\tools\发布.ps1 -NoPush
```

它会读 `git remote`，自动把 `repo.json` 里的 `OWNER/REPO` 换成你的仓库，
并把 `LastUpdate`、下载链接一并写好。然后 `git add -A && git commit && git push`。

### 5. 玩家添加的仓库地址

```
https://raw.githubusercontent.com/<你的账号>/W3bToolbox-repo/main/repo.json
```

---

## 二、以后每次更新（一条命令）

```powershell
# 自动把补丁号 +1（2.1.0 → 2.1.1），构建、打包、生成 repo.json、提交、打 tag、推送
pwsh publish\tools\发布.ps1 -Bump patch

# 次版本号 +1（2.1.0 → 2.2.0）
pwsh publish\tools\发布.ps1 -Bump minor

# 不想改版本，只想把当前代码发出去
pwsh publish\tools\发布.ps1
```

脚本做的事：

1. 改 `WaibibaboToolbox.csproj` 的 `<Version>`
2. `dotnet build -c Release`
3. 复制产物到 `publish/dist/W3bToolbox/`
4. 用 `git remote` 生成正确的 `repo.json`（下载链接 + LastUpdate + Changelog）
5. `git add / commit / tag vX.Y.Z / push / push --tags`

## 三、推送 tag 之后自动发生的事

`.github/workflows/release.yml` 触发，自动：

1. 从 `dist/W3bToolbox/W3bToolbox.json` 读出版本
2. 打包 `W3bToolbox-X.Y.Z.zip`
3. 创建 GitHub Release 并上传 zip
4. 重新生成 `repo.json`（指向这次 Release 的下载地址）并提交回 main

所以玩家端的插件列表会出现「更新」按钮，点一下即可升级。

---

## 四、常见问题

| 现象 | 原因 / 处理 |
|---|---|
| `repo.json` 里还是 OWNER/REPO | 没跑 `-NoPush` 那一步，或 `git remote` 没配 |
| 玩家看不到插件 | `repo.json` 不是合法 JSON；用 VSCode 打开检查 |
| 显示「不兼容」 | `DalamudApiLevel` 低于当前游戏 API，改大后重新发布 |
| 图标是问号 | `icon.png` 没在仓库根目录，或仓库不是公开的 |
| 点更新没反应 | `LastUpdate` 没变大；重新跑发布脚本 |
| Release 里没 zip | Actions 失败，去仓库 Actions 页看日志 |
| 本地构建失败 | 该工作流不需要在 CI 编译，本地能构建即可 |

---

## 五、注意

- `publish/dist/` 里是**二进制文件**，仓库体积会随版本增长；旧 zip 在 Release 里，仓库只保留最新一份。
- 仓库必须**公开**，否则 `raw.githubusercontent.com` 和 Release 下载链接都不可访问。
- 如果不想公开源码，只把 `publish/` 推上 GitHub 即可，源码留在本地。
