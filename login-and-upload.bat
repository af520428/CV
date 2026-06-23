@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul
cd /d "%~dp0"

set "GH=C:\Program Files\GitHub CLI\gh.exe"
if not exist "%GH%" set "GH=gh"

echo.
echo ===== GitHub 登录 =====
echo.

"%GH%" auth status >nul 2>&1
if not errorlevel 1 (
    echo 已经登录过了:
    "%GH%" auth status
    echo.
    set /p GO=要重新登录吗? (y/N): 
    if /i not "!GO!"=="y" goto :push
)

echo [1] 正在打开 Token 创建页面...
start https://github.com/settings/tokens/new?scopes=repo&description=PinClipboard
echo.
echo [2] 在网页上:
echo     - 勾选 repo
echo     - 点 Generate token
echo     - 复制 ghp_ 开头的 token
echo.
set /p GITHUB_TOKEN= [3] 粘贴 Token 后按回车: 

if "!GITHUB_TOKEN!"=="" (
    echo 未输入 Token，已取消
    pause
    exit /b 1
)

echo !GITHUB_TOKEN!| "%GH%" auth login --with-token
if errorlevel 1 (
    echo.
    echo 登录失败，请检查 Token 或网络/VPN
    pause
    exit /b 1
)

echo.
echo 登录成功!

:push
echo.
echo ===== 上传到 GitHub =====
echo.

git add -A
git -c user.name="Nexus" -c user.email="nexus@users.noreply.github.com" diff --cached --quiet
if errorlevel 1 (
    git -c user.name="Nexus" -c user.email="nexus@users.noreply.github.com" commit -m "Update upload scripts and docs"
)

"%GH%" auth status
echo.

set /p REPO_NAME=仓库名 (直接回车=PinClipboard): 
if "!REPO_NAME!"=="" set "REPO_NAME=PinClipboard"

set /p VIS=公开仓库? (Y/n): 
if /i "!VIS!"=="n" (
    set "VIS_FLAG=--private"
) else (
    set "VIS_FLAG=--public"
)

git remote get-url origin >nul 2>&1
if errorlevel 1 (
    echo 正在创建仓库 !REPO_NAME! ...
    "%GH%" repo create !REPO_NAME! !VIS_FLAG! --source=. --remote=origin --push --description "Windows pinned clipboard overlay"
) else (
    echo 正在推送到已有 remote ...
    git push -u origin main
)

if errorlevel 1 (
    echo.
    echo 上传失败。常见原因: 网络/VPN、仓库名已存在、Token 权限不足
    pause
    exit /b 1
)

echo.
echo 上传成功!
"%GH%" repo view --web
pause
