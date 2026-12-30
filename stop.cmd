@echo off
rem Stop listening and close it completely.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0okay-claude.ps1" -Stop
timeout /t 4 >nul 2>&1
