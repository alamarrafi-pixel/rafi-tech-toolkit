@echo off
setlocal
cd /d "%~dp0"
title Rafi Tech Toolkit - Native Utilities Build

echo ============================================================
echo Rafi Tech Toolkit - Native utilities build
echo Version 1.4.0
echo Copyright (C) 2026 Alam Ar Rafi
echo ============================================================
echo.

where go >nul 2>&1
if errorlevel 1 (
    echo ERROR: Go is not installed.
    echo Install Go 1.23 or newer from https://go.dev/dl/
    pause
    exit /b 1
)

if not exist "source\batterychecker.go" (
    echo ERROR: source\batterychecker.go was not found.
    pause
    exit /b 1
)
if not exist "source\c_shrink_helper.go" (
    echo ERROR: source\c_shrink_helper.go was not found.
    pause
    exit /b 1
)

if not exist "tools" mkdir "tools"
set GOOS=windows
set GOARCH=amd64
set CGO_ENABLED=0

echo [1/3] Vetting Battery Checker...
go vet "source\batterychecker.go"
if errorlevel 1 goto :failed

echo [2/3] Building Battery Checker...
go build -trimpath -ldflags="-s -w -buildid=" -o "tools\BatteryChecker.exe" "source\batterychecker.go"
if errorlevel 1 goto :failed

echo [3/3] Building C: Shrink Helper...
go build -trimpath -ldflags="-s -w -buildid=" -o "tools\C-Shrink-Helper.exe" "source\c_shrink_helper.go"
if errorlevel 1 goto :failed

echo.
echo BUILD SUCCESSFUL.
echo.
echo Battery Checker SHA-256:
powershell -NoProfile -Command "(Get-FileHash '.\tools\BatteryChecker.exe' -Algorithm SHA256).Hash"
echo.
echo C: Shrink Helper SHA-256:
powershell -NoProfile -Command "(Get-FileHash '.\tools\C-Shrink-Helper.exe' -Algorithm SHA256).Hash"
echo.
echo The GitHub Actions workflow refreshes both hashes in Launch.ps1 automatically.
echo For manual publishing, update both executable hashes in Launch.ps1.
echo.
pause
endlocal
exit /b 0

:failed
echo.
echo BUILD FAILED. Review the error above.
pause
endlocal
exit /b 1
