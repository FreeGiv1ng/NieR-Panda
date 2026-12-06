@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\p2_f\open_review.ps1" -View Review
if errorlevel 1 (
    pause
    exit /b 1
)
