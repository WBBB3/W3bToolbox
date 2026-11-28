# W3bToolbox（歪比巴卜工具箱）

FFXIV Dalamud 插件。手机 / 平板双布局界面、内置浏览器、传送、悬浮快捷方式、自定义宏。

## 安装（作为仓库添加）

1. 游戏内打开 `/xlsettings`
2. 切到 **实验性** → **第三方插件仓库**
3. 粘贴下面的地址并保存：

```
https://raw.githubusercontent.com/WBBB3/W3bToolbox/main/repo.json
```

4. 回到插件列表 → 上方选「全部插件」→ 搜索「歪比巴卜」→ 安装

## 手动安装

在 [Releases](https://github.com/WBBB3/W3bToolbox/releases) 里下载 `W3bToolbox.zip`，解压到：

```
%APPDATA%\XIVLauncher\devPlugins\W3bToolbox\
```

游戏内 `/xldev` → 启用。

> 从网上传输过来的 zip 记得先右键 → 属性 → 勾选「解除锁定」再解压，否则 Windows 会拦住 DLL。

## 常用命令

| 命令 | 作用 |
|---|---|
| `/wbb` | 打开 / 关闭主窗口 |
| `/wbb mtp` | 传送到鼠标位置 |
| `/wbb ttp` | 传送到当前目标 |
| `/wbb tpx x y z` | 传送到指定坐标 |
| `/wbb icon` | 显示 / 隐藏悬浮图标 |
| `/wbb reload` | 完全重载插件 |

## 版本更新

仓库里的 `repo.json` 每次打 tag（`v*`）时由 GitHub Actions 重新生成，
玩家端在插件列表点「更新」即可。
