# Rafi Tech Toolkit | Remote Windows launcher
# Copyright (C) 2026 Alam Ar Rafi
# Requires Windows PowerShell 5.1 or newer.

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$ToolkitVersion = '1.2.0'
$RepoRawBase = 'https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main'

if ([string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    $CacheRoot = Join-Path $env:TEMP 'RafiTechToolkit\Cache'
} else {
    $CacheRoot = Join-Path $env:LOCALAPPDATA 'RafiTechToolkit\Cache'
}
$ReportsRoot = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Rafi Tech Toolkit'
New-Item -ItemType Directory -Path $CacheRoot -Force | Out-Null
New-Item -ItemType Directory -Path $ReportsRoot -Force | Out-Null

# SHA-256 values are refreshed by the repository build workflow when the Go tool is rebuilt.
$ExpectedHashes = @{
    'Hardware-Test-Bench.ps1'   = '45c44dd99ed7bf8639954faa52b22edfe10b57fad4814b335d658183d4dfe599'
    'Laptop-Hardware-Info.ps1'  = 'ebc76f2230809566258662e2c80c5cc728ce9c96eb54e04b4e9951980cc03eb0'
    'BatteryChecker.exe'        = 'edb935f669d1083be7b95916dad14083cbe278da64af6d7e97f1666805f79a1e'
    'C-Shrink-Calculator.ps1'   = 'c027948540724765a298288125c8c4d983bf347255559953ea225cb4e2de26b9'
}

function Show-ToolkitHeader {
    Clear-Host
    Write-Host ''
    Write-Host '  ============================================================' -ForegroundColor DarkCyan
    Write-Host '       R A F I   T E C H   T O O L K I T' -ForegroundColor Cyan
    Write-Host '  ============================================================' -ForegroundColor DarkCyan
    Write-Host '       Windows 10 / 11     |     Version 1.2.0' -ForegroundColor Gray
    Write-Host '       Remote tools, verified before execution' -ForegroundColor DarkGray
    Write-Host ''
}

function Get-VerifiedToolkitFile {
    param(
        [Parameter(Mandatory = $true)][string]$FileName,
        [Parameter(Mandatory = $true)][string]$MinimumRelativePath
    )

    $expected = $ExpectedHashes[$FileName]
    if ([string]::IsNullOrWhiteSpace($expected) -or $expected -notmatch '^[0-9a-fA-F]{64}$') {
        throw "The SHA-256 value for $FileName is missing or invalid."
    }

    $downloadPath = Join-Path $CacheRoot ($FileName + '.download')
    $finalPath = Join-Path $CacheRoot $FileName
    $uri = "$RepoRawBase/$MinimumRelativePath?v=$ToolkitVersion"
    $lastError = $null

    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            if (Test-Path -LiteralPath $downloadPath) {
                Remove-Item -LiteralPath $downloadPath -Force -ErrorAction SilentlyContinue
            }
            try {
                [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
            } catch { }

            Write-Host ("  Downloading {0} (attempt {1}/3)..." -f $FileName, $attempt) -ForegroundColor Gray
            Invoke-WebRequest -Uri $uri -OutFile $downloadPath -UseBasicParsing -TimeoutSec 90

            if (!(Test-Path -LiteralPath $downloadPath)) {
                throw 'The download did not create a file.'
            }
            if ((Get-Item -LiteralPath $downloadPath).Length -lt 100) {
                throw 'The downloaded file is unexpectedly small.'
            }

            $actual = (Get-FileHash -LiteralPath $downloadPath -Algorithm SHA256).Hash
            if ($actual -ine $expected) {
                throw 'SHA-256 verification failed. The file was not executed.'
            }

            Move-Item -LiteralPath $downloadPath -Destination $finalPath -Force
            Write-Host '  SHA-256 verified.' -ForegroundColor Green
            return $finalPath
        }
        catch {
            $lastError = $_.Exception.Message
            Remove-Item -LiteralPath $downloadPath -Force -ErrorAction SilentlyContinue
            if ($attempt -lt 3) { Start-Sleep -Seconds ([Math]::Min(2 * $attempt, 5)) }
        }
    }

    throw "Could not download or verify $FileName. $lastError"
}

function Wait-ForHome {
    Write-Host ''
    Write-Host '  [0] Back to the home screen' -ForegroundColor Green
    do {
        $answer = (Read-Host '  Enter 0 to return').Trim()
    } while ($answer -ne '0')
}

function Invoke-HostedScript {
    param([string]$FileName, [string]$Label)
    Write-Host ''
    Write-Host ("  >>> {0}" -f $Label) -ForegroundColor Cyan
    try {
        $file = Get-VerifiedToolkitFile -FileName $FileName -MinimumRelativePath "tools/$FileName"
        Write-Host ''
        & $file
    }
    catch {
        Write-Host ''
        Write-Host ("  ERROR: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
    finally {
        $ErrorActionPreference = 'Stop'
        Wait-ForHome
    }
}

function Invoke-BatteryChecker {
    Write-Host ''
    Write-Host '  >>> Native Battery Health Checker' -ForegroundColor Cyan
    if (![Environment]::Is64BitOperatingSystem) {
        Write-Host '  This build requires 64-bit Windows.' -ForegroundColor Yellow
        Wait-ForHome
        return
    }
    try {
        $file = Get-VerifiedToolkitFile -FileName 'BatteryChecker.exe' -MinimumRelativePath 'tools/BatteryChecker.exe'
        Write-Host ''
        & $file -no-pause -report-dir $ReportsRoot
        if ($LASTEXITCODE -ne 0) {
            Write-Host ("  Battery checker exit code: {0}" -f $LASTEXITCODE) -ForegroundColor Yellow
        }
        $report = Join-Path $ReportsRoot 'Battery_Report.txt'
        if (Test-Path -LiteralPath $report) {
            Write-Host ''
            $openReport = (Read-Host '  Open the saved battery report? (Y/N)').Trim()
            if ($openReport -match '^(?i)y(es)?$') {
                Start-Process -FilePath 'notepad.exe' -ArgumentList @('"' + $report + '"')
            }
        }
    }
    catch {
        Write-Host ''
        Write-Host ("  ERROR: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
    finally {
        Wait-ForHome
    }
}

if ($PSVersionTable.PSVersion.Major -lt 5) {
    Write-Host 'Rafi Tech Toolkit requires Windows PowerShell 5.1 or newer.' -ForegroundColor Red
    return
}

while ($true) {
    Show-ToolkitHeader
    Write-Host '  [1]  HARDWARE TEST BENCH' -ForegroundColor White
    Write-Host '       Monitor  |  Keyboard  |  Touchscreen  |  L/R Audio' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [2]  LAPTOP HARDWARE REPORT' -ForegroundColor White
    Write-Host '       CPU  |  RAM  |  GPU  |  BIOS  |  Storage  |  Network' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [3]  BATTERY HEALTH CHECKER' -ForegroundColor White
    Write-Host '       Native Windows battery driver  |  Cycle count*' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [4]  C: SHRINK CALCULATOR' -ForegroundColor White
    Write-Host '       Calculate MB  |  Copy result to clipboard' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  ----------------------------------------------------------' -ForegroundColor DarkGray
    Write-Host '  [0]  EXIT' -ForegroundColor Yellow
    Write-Host ''
    Write-Host '  *Cycle count appears only when the battery firmware reports it.' -ForegroundColor DarkGray

    $choice = (Read-Host '  Select an option').Trim()
    switch ($choice) {
        '1' { Invoke-HostedScript -FileName 'Hardware-Test-Bench.ps1' -Label 'Hardware Test Bench' }
        '2' { Invoke-HostedScript -FileName 'Laptop-Hardware-Info.ps1' -Label 'Laptop Hardware Information' }
        '3' { Invoke-BatteryChecker }
        '4' { Invoke-HostedScript -FileName 'C-Shrink-Calculator.ps1' -Label 'C: Shrink Calculator' }
        '0' {
            Clear-Host
            Write-Host ''
            Write-Host '  Thank you for using Rafi Tech Toolkit.' -ForegroundColor Cyan
            Write-Host ''
            return
        }
        default {
            Write-Host ''
            Write-Host '  Invalid selection. Enter 0, 1, 2, 3, or 4.' -ForegroundColor Red
            Start-Sleep -Milliseconds 900
        }
    }
}
