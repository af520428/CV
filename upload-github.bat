@echo off
cd /d "%~dp0"
echo === PinClipboard 上传到 GitHub ===
echo.
where gh >nul 2>&1
if errorlevel 1 (
    echo [错误] 未找到 GitHub CLI，请先安装: winget install GitHub.cli
    exit /b 1
)
gh auth status >nul 2>&1
if errorlevel 1 (
    echo [1/3] 请先登录 GitHub ...
    gh auth login
)
echo [2/3] 创建 GitHub 仓库并推送 ...
gh repo create PinClipboard --public --source=. --remote=origin --push --description "Windows pinned clipboard overlay with cross-app paste"
if errorlevel 1 (
    echo.
    echo 如果仓库名已存在，手动创建后执行:
    echo   git remote add origin https://github.com/你的用户名/PinClipboard.git
    echo   git push -u origin main
    exit /b 1
)
echo [3/3] 完成!
gh repo view --web
