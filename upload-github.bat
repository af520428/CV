@echo off
setlocal EnableDelayedExpansion
chcp 65001 >nul
cd /d "%~dp0"

set "GH=C:\Program Files\GitHub CLI\gh.exe"
if not exist "%GH%" set "GH=gh"

echo === PinClipboard 上传到 GitHub ===
echo.

"%GH%" --version >nul 2>&1
if errorlevel 1 (
    echo [错误] 未找到 GitHub CLI，请运行: winget install GitHub.cli
    pause
    exit /b 1
)

"%GH%" auth status >nul 2>&1
if errorlevel 1 (
    echo 浏览器登录失败通常是网络无法访问 GitHub。
    echo.
    echo 请改用 Token 登录:
    echo   1. 用 VPN 或手机热点打开 https://github.com/settings/tokens
    echo   2. Generate new token ^(classic^) - 勾选 repo 权限
    echo   3. 复制 token ^(ghp_ 开头^)
    echo   4. 粘贴到下面，回车
    echo.
    set /p GITHUB_TOKEN=请输入 Token: 
    if "!GITHUB_TOKEN!"=="" (
        echo Token 为空，已取消
        pause
        exit /b 1
    )
    echo !GITHUB_TOKEN!| "%GH%" auth login --with-token
    if errorlevel 1 (
        echo Token 登录失败，请检查 token 是否有效
        pause
        exit /b 1
    )
    echo 登录成功!
    echo.
)

echo [2/3] 创建仓库并推送...
"%GH%" repo create PinClipboard --public --source=. --remote=origin --push --description "Windows pinned clipboard overlay"
if errorlevel 1 (
    echo.
    echo 自动创建失败。请手动在 GitHub 网页新建空仓库 PinClipboard，然后执行:
    echo   git remote add origin https://github.com/你的用户名/PinClipboard.git
    echo   git push -u origin main
    pause
    exit /b 1
)

echo.
echo [3/3] 上传成功!
"%GH%" repo view --web
pause
