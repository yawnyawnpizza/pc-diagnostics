
@echo off
setlocal
title PC Diagnostics - Remove Mark of the Web
color 0B

set "UNBLOCK_ROOT=%~dp0"

echo ==========================================
echo       PC DIAGNOSTICS - FILE UNBLOCKER
echo ==========================================
echo.
echo This will remove Mark of the Web from
echo files in this folder and all subfolders.
echo.
echo Folder:
echo %UNBLOCK_ROOT%
echo.

set /p "confirm=Continue? (Y/N): "

if /i not "%confirm%"=="Y" (
    echo.
    echo Operation cancelled.
    pause
    exit /b
)

echo.
echo Scanning and unblocking files...
echo.

powershell.exe -NoLogo -NoProfile -ExecutionPolicy Bypass -Command ^
 "$root = $env:UNBLOCK_ROOT; $files = @(Get-ChildItem -LiteralPath $root -File -Recurse -Force -ErrorAction SilentlyContinue); $processed = 0; $failed = 0; foreach ($file in $files) { try { Unblock-File -LiteralPath $file.FullName -ErrorAction Stop; $processed++ } catch { $failed++; Write-Host ('Could not unblock: ' + $file.FullName) -ForegroundColor Yellow } }; Write-Host ''; Write-Host ('Files processed: ' + $processed) -ForegroundColor Green; Write-Host ('Files with errors: ' + $failed) -ForegroundColor Yellow"

echo.
echo ==========================================
echo                 FINISHED
echo ==========================================
echo.
pause
endlocal
