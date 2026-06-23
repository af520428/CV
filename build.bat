@echo off
cd /d "%~dp0"
echo [1/3] Generating icon...
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0make-icon.ps1"
echo [2/3] Building PinClipboard.exe ...
powershell -NoProfile -ExecutionPolicy Bypass -Command ^
  ". .\ps2exe.ps1; Invoke-ps2exe -inputFile '.\PinClipboard.ps1' -outputFile '.\PinClipboard.exe' -iconFile '.\PinClipboard.ico' -noConsole -title 'PinClipboard' -description 'Pinned clipboard overlay'"
if exist "PinClipboard.exe" (
    echo [3/3] Done: %~dp0PinClipboard.exe
    echo.
    echo Send PinClipboard.exe to others - works on Win10/11, no install needed.
) else (
    echo Build failed.
    exit /b 1
)
