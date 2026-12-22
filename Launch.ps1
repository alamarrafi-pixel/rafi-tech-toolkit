# ================================================================
# RAFI TECH TOOLKIT - Remote PowerShell Launcher
# Windows 10 / Windows 11 | PowerShell 5.1+
# The launcher downloads only the selected utility from this repo.
# ================================================================

$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Repository owner is preconfigured for the connected GitHub account.
$RepoOwner  = 'alamarrafi-pixel'
$RepoName   = 'rafi-tech-toolkit'
$RepoBranch = 'main'
$RepoRawBase = "https://raw.githubusercontent.com/$RepoOwner/$RepoName/$RepoBranch"

$CacheRoot = Join-Path $env:TEMP 'RafiTechToolkit'
$null = New-Item -ItemType Directory -Path $CacheRoot -Force

# SHA-256 checks protect downloaded utilities against incomplete/corrupted files.
# When replacing a binary, update its hash here as well.
$ExpectedHashes = @{
    'BatteryChecker.exe' = '822427ef6ed928db9fcc153b84377c00850d0f9eb35d8ab5475274e0e3018ac7'
    'Hardware-Test-Bench.ps1'  = '17364e754c7484c60518c540b68121266743f350b46b81143285d5a5960e0cfe'
    'Security-Exclusion-Cleanup.ps1' = 'e17ce1abee8c8ae17ad5f20450c17d25f1f6fe7dd863f9a0ee0c2dadb9491478'
    'BenchDiagLauncher-x64.exe' = 'ba9f2ea36d8b5729c3682e416b406e69042bb064e64995449cb75fa09be0b971'
    'BenchDiagLauncher-x86.exe' = '56711604e6040ef4f0977af3f27f59cc4bbc6f690c429a1bedbc106b83f72190'
    'C-Shrink-Helper.exe'        = '415d33a562960cef080926663681ea27c188173957f918cf3fcdf3fdf9ffdc56'
    'LaptopInfo.cs'              = 'c0048767b79ac6e96a7e730c70450d8cf4ee2b1d38647f20ef19e7404c3f66e4'
}

function Write-Header {
    Clear-Host
    $architecture = if ([Environment]::Is64BitOperatingSystem) { 'x64' } else { 'x86' }
    Write-Host ''
    Write-Host '  +================================================================+' -ForegroundColor Cyan
    Write-Host '  |                       RAFI TECH TOOLKIT                       |' -ForegroundColor White
    Write-Host '  |                 SYSTEM UTILITIES  /  VERSION 1.4.0             |' -ForegroundColor DarkGray
    Write-Host '  +================================================================+' -ForegroundColor Cyan
    Write-Host ("  DEVICE  : {0}" -f $env:COMPUTERNAME) -ForegroundColor Gray
    Write-Host ("  PLATFORM: Windows PowerShell {0}  |  {1}" -f $PSVersionTable.PSVersion, $architecture) -ForegroundColor DarkGray
    Write-Host ''
}

function Write-MenuClass {
    param([string]$Number, [string]$Title)
    Write-Host ("  CLASS {0}  |  {1}" -f $Number, $Title) -ForegroundColor Cyan
}

function Write-MenuTool {
    param([string]$Number, [string]$Title, [string]$Description)
    Write-Host ("    [{0}] {1}" -f $Number, $Title) -ForegroundColor White
    Write-Host ("         {0}" -f $Description) -ForegroundColor DarkGray
}

function Get-ToolkitAsset {
    param(
        [Parameter(Mandatory = $true)][string]$RelativePath,
        [Parameter(Mandatory = $true)][string]$LocalName,
        [Parameter(Mandatory = $true)][string]$ExpectedHash
    )

    $downloadPath = Join-Path $CacheRoot ($LocalName + '.download')
    $localPath = Join-Path $CacheRoot $LocalName
    $assetUrl = "$RepoRawBase/$RelativePath"

    if (Test-Path -LiteralPath $downloadPath) {
        Remove-Item -LiteralPath $downloadPath -Force
    }

    Write-Host "Downloading $LocalName from GitHub..." -ForegroundColor Yellow

    # Explicitly enable TLS 1.2 for Windows PowerShell 5.1 systems.
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
    } catch { }

    try {
        Invoke-WebRequest -Uri $assetUrl -OutFile $downloadPath -UseBasicParsing -TimeoutSec 180
    }
    catch {
        throw ("Download failed for {0} from {1}: {2}" -f $LocalName, $assetUrl, $_.Exception.Message)
    }

    if (!(Test-Path -LiteralPath $downloadPath)) {
        throw 'The download did not produce a file.'
    }

    $downloadInfo = Get-Item -LiteralPath $downloadPath
    if ($downloadInfo.Length -lt 1024) {
        throw 'The downloaded file is unexpectedly small. Check the GitHub repository path and branch.'
    }

    $actualHash = (Get-FileHash -LiteralPath $downloadPath -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne $ExpectedHash.ToLowerInvariant()) {
        throw 'SHA-256 verification failed. The file does not match the version bundled with this launcher.'
    }

    Move-Item -LiteralPath $downloadPath -Destination $localPath -Force
    return $localPath
}

function Wait-ForHome {
    Write-Host ''
    Write-Host '00. Back to home screen' -ForegroundColor Green
    do {
        $answer = (Read-Host 'Enter 00 to return to the main menu').Trim()
    } until ($answer -match '^(0|00)$')
}

function Start-ToolkitTool {
    param(
        [Parameter(Mandatory = $true)][string]$FileName,
        [Parameter(Mandatory = $true)][string]$Label
    )

    Write-Host ''
    Write-Host "Starting: $Label" -ForegroundColor Cyan

    try {
        $hash = $ExpectedHashes[$FileName]
        if ([string]::IsNullOrWhiteSpace($hash)) {
            throw "No SHA-256 value is configured for $FileName."
        }

        $toolPath = Get-ToolkitAsset -RelativePath "tools/$FileName" -LocalName $FileName -ExpectedHash $hash
        Write-Host 'Download verified. Launching utility...' -ForegroundColor Green
        Write-Host ''
        & $toolPath
    }
    catch {
        Write-Host ''
        Write-Host "Unable to start $Label" -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor Red
    }

    Wait-ForHome
}

function Start-LaptopInfo {
    Write-Host ''
    Write-Host 'Starting: Laptop Hardware Information' -ForegroundColor Cyan

    try {
        $sourceHash = $ExpectedHashes['LaptopInfo.cs']
        $sourcePath = Get-ToolkitAsset -RelativePath 'source/LaptopInfo.cs' -LocalName 'LaptopInfo.cs' -ExpectedHash $sourceHash
        $exePath = Join-Path $CacheRoot 'LaptopInfo.exe'
        $stampPath = Join-Path $CacheRoot 'LaptopInfo.source.sha256'
        $needsBuild = $true

        if ((Test-Path -LiteralPath $exePath) -and (Test-Path -LiteralPath $stampPath)) {
            $oldHash = (Get-Content -LiteralPath $stampPath -Raw).Trim()
            if ($oldHash -eq $sourceHash) { $needsBuild = $false }
        }

        if ($needsBuild) {
            Write-Host 'Compiling the hardware reporter with Windows PowerShell/.NET...' -ForegroundColor Yellow
            if (Test-Path -LiteralPath $exePath) { Remove-Item -LiteralPath $exePath -Force }

            # Compile with the built-in Windows PowerShell 5.1 host so this also
            # works when the menu itself was started from PowerShell 7 (pwsh).
            $windowsPowerShell = Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
            if (!(Test-Path -LiteralPath $windowsPowerShell)) {
                throw 'Windows PowerShell 5.1 was not found; the hardware reporter cannot be compiled on this PC.'
            }
            $safeSource = $sourcePath.Replace("'", "''")
            $safeOutput = $exePath.Replace("'", "''")
            $compileScript = @"
`$ErrorActionPreference = 'Stop'
`$sourceText = Get-Content -LiteralPath '$safeSource' -Raw -Encoding UTF8
Add-Type -TypeDefinition `$sourceText -OutputAssembly '$safeOutput' -OutputType ConsoleApplication -ReferencedAssemblies @('System.Management', 'System.Core') -ErrorAction Stop
"@
            $encodedCommand = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($compileScript))
            $compilerProcess = Start-Process -FilePath $windowsPowerShell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encodedCommand) -Wait -PassThru -NoNewWindow
            if ($compilerProcess.ExitCode -ne 0 -or !(Test-Path -LiteralPath $exePath)) {
                throw "The hardware reporter build failed (exit code $($compilerProcess.ExitCode))."
            }
            Set-Content -LiteralPath $stampPath -Value $sourceHash -Encoding ASCII
        }

        if (!(Test-Path -LiteralPath $exePath)) {
            throw 'The hardware reporter could not be compiled. Check that Windows PowerShell 5.1 and .NET Framework components are available.'
        }

        Write-Host 'Launching hardware scan...' -ForegroundColor Green
        Write-Host ''
        & $exePath
    }
    catch {
        Write-Host ''
        Write-Host 'Unable to start Laptop Hardware Information.' -ForegroundColor Red
        Write-Host $_.Exception.Message -ForegroundColor Red
    }

    Wait-ForHome
}

if ($PSVersionTable.PSVersion.Major -lt 5) {
    Write-Host 'This toolkit requires Windows PowerShell 5.1 or newer.' -ForegroundColor Red
    return
}

while ($true) {
    Write-Header

    Write-MenuClass '01' 'DIAGNOSTICS'
    Write-MenuTool '01' 'Hardware Test Bench' 'Monitor, keyboard, touchscreen and left/right audio tests'
    Write-Host ''

    Write-MenuClass '02' 'HARDWARE INVENTORY'
    Write-MenuTool '02' 'Laptop Hardware Information' 'System identity, CPU, RAM, graphics, display and storage'
    Write-MenuTool '03' 'Battery Health Checker' 'Design capacity, full-charge capacity, health and cycle count'
    Write-Host ''

    Write-MenuClass '03' 'STORAGE UTILITIES'
    Write-MenuTool '04' 'C: Shrink Calculator' 'Calculate a shrink amount in MB and copy the number'
    Write-Host ''

    Write-MenuClass '04' 'SECURITY AND WINDOWS'
    Write-MenuTool '05' 'Microsoft Defender Exclusion Cleanup' 'Back up exclusions, review entries and request an optional scan'
    Write-MenuTool '06' 'Microsoft Activation Scripts (MAS)' 'Open the third-party MAS menu in a separate PowerShell window'
    Write-Host ''

    Write-Host '  [00] Exit Toolkit' -ForegroundColor Yellow
    Write-Host ''

    $choice = (Read-Host 'Select a tool [00-06]').Trim()
    if ($choice -match '^\d{1,2}$') { $choice = ([int]$choice).ToString() }

    switch ($choice) {
        '1' {
            Start-ToolkitTool -FileName 'Hardware-Test-Bench.ps1' -Label 'Hardware Test Bench'
        }
        '2' { Start-LaptopInfo }
        '3' {
            if (![Environment]::Is64BitOperatingSystem) {
                Write-Host 'The supplied Battery Health Checker is 64-bit only.' -ForegroundColor Red
                Wait-ForHome
            } else {
                Start-ToolkitTool -FileName 'BatteryChecker.exe' -Label 'Battery Health Checker'
            }
        }
        '4' {
            if (![Environment]::Is64BitOperatingSystem) {
                Write-Host 'The supplied C: Shrink Helper is 64-bit only.' -ForegroundColor Red
                Wait-ForHome
            } else {
                Start-ToolkitTool -FileName 'C-Shrink-Helper.exe' -Label 'C: Shrink Calculator'
            }
        }
        '5' {
            Start-ToolkitTool -FileName 'Security-Exclusion-Cleanup.ps1' -Label 'Microsoft Defender Exclusion Cleanup'
        }
        '6' {
            Write-Host ''
            Write-Host 'Launching Microsoft Activation Scripts (MAS) in a separate PowerShell window...' -ForegroundColor Cyan
            Write-Host 'MAS is a third-party open-source project. Review its source and licensing methods:' -ForegroundColor Gray
            Write-Host 'https://github.com/massgravel/Microsoft-Activation-Scripts' -ForegroundColor DarkGray
            try {
                $masCommand = 'irm https://get.activated.win | iex'
                $masEncoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($masCommand))
                $windowsPowerShell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
                Start-Process -FilePath $windowsPowerShell -ArgumentList @('-NoProfile', '-NoExit', '-EncodedCommand', $masEncoded)
                Write-Host 'MAS was opened in a separate PowerShell window.' -ForegroundColor Green
            }
            catch {
                Write-Host ("Could not open MAS: {0}" -f $_.Exception.Message) -ForegroundColor Red
            }
            Wait-ForHome
        }
        '0' {
            Write-Host ''
            Write-Host 'Thank you for using Rafi Tech Toolkit.' -ForegroundColor Cyan
            return
        }
        default {
            Write-Host 'Invalid option. Enter a tool number from 01 to 06, or 00 to exit.' -ForegroundColor Red
            Start-Sleep -Milliseconds 900
        }
    }
}
