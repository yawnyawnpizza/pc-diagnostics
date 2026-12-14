@echo off
powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Minimized -File "%~dp0Main.ps1"
exit
