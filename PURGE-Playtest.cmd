@echo off
setlocal
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -File "%~dp0tools\p5_wave1\Playtest.ps1" %*
if errorlevel 1 pause
