@echo off
rem Start listening for "Okay Claude". An icon appears by the clock.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0okay-claude.ps1" -Start
timeout /t 4 >nul 2>&1
