@echo off
cd /d "%~dp0"
if exist "PinClipboard.exe" (
    start "" "%~dp0PinClipboard.exe"
) else (
    powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0PinClipboard.ps1"
)
