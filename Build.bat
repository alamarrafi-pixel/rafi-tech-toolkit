@echo off
setlocal
cd /d "%~dp0"
title Rafi Tech Toolkit - Battery Checker Build

echo ============================================================
echo Rafi Tech Toolkit - Battery Checker build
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

if not exist "tools" mkdir "tools"
set GOOS=windows
set GOARCH=amd64
set CGO_ENABLED=0

go vet "source\batterychecker.go"
if errorlevel 1 (
    echo.
    echo GO VET FAILED.
    pause
    exit /b 1
)

go build -trimpath -ldflags="-s -w -buildid=" -o "tools\BatteryChecker.exe" "source\batterychecker.go"
if errorlevel 1 (
    echo.
    echo BUILD FAILED.
    pause
    exit /b 1
)

echo.
echo BUILD SUCCESSFUL: tools\BatteryChecker.exe
echo.
powershell -NoProfile -Command "(Get-FileHash '.\tools\BatteryChecker.exe' -Algorithm SHA256).Hash"
echo.
echo If you publish manually, update the BatteryChecker.exe SHA-256 in Launch.ps1.
echo The GitHub Actions workflow updates this hash automatically after source changes.
echo.
pause
endlocal
