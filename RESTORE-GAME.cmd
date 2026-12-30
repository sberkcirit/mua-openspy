@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0player\install.ps1" -Undo %*
