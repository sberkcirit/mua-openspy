@echo off
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "%~dp0server\install.ps1" %*
