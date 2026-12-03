@echo off
REM One-click start for the Hermes app + Qwen on OVMS playbook.
REM Double-click this file. It installs anything missing, exports the model
REM the first time, starts OVMS, and opens the chat.
powershell -NoProfile -ExecutionPolicy Bypass -File "%~dp0start.ps1"
echo.
echo (Window stays open so you can read any message above.)
pause
