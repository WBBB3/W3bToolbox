@echo off
chcp 65001 >nul
setlocal

set REPOURL=https://github.com/WBBB3/W3bToolbox.git

echo ==========================================
echo  W3bToolbox 一键初始化仓库
echo  目标仓库：%REPOURL%
echo ==========================================
echo.

where git >nul 2>nul
if errorlevel 1 (
    echo [!] 没检测到 Git。
    echo     请先安装：https://git-scm.com/download/win
    echo     安装时一路默认下一步，装完重开这个脚本。
    pause
    exit /b 1
)

cd /d "%~dp0"

if not exist ".git" (
    echo [1/4] 初始化仓库...
    git init
    git branch -M main
) else (
    echo [1/4] 已是 git 仓库，跳过初始化。
)

echo.
echo [2/4] 添加文件并提交...
git add -A
git commit -m "init: W3bToolbox repo" 2>nul

echo.
echo [3/4] 配置远端...
git remote get-url origin >nul 2>nul
if errorlevel 1 (
    git remote add origin %REPOURL%
) else (
    git remote set-url origin %REPOURL%
)
git remote get-url origin

echo.
echo [4/4] 推送...
git push -u origin main
if errorlevel 1 (
    echo.
    echo [!] 推送失败。
    echo     如果提示 already exists，说明仓库里已有文件，执行：
    echo         git push -u origin main --force
    echo     如果提示登录，会弹浏览器授权窗口，按提示点 Authorize。
    pause
    exit /b 1
)

echo.
echo ==========================================
echo  完成！玩家添加的仓库地址：
echo  https://raw.githubusercontent.com/WBBB3/W3bToolbox/main/repo.json
echo ==========================================
pause
