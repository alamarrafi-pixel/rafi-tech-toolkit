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
    'BatteryChecker.exe' = 'edb935f669d1083be7b95916dad14083cbe278da64af6d7e97f1666805f79a1e'
    'Hardware-Test-Bench.ps1'  = '45c44dd99ed7bf8639954faa52b22edfe10b57fad4814b335d658183d4dfe599'
    'Security-Exclusion-Cleanup.ps1' = '0000000000000000000000000000000000000000000000000000000000000000'
    'BenchDiagLauncher-x64.exe' = 'ba9f2ea36d8b5729c3682e416b406e69042bb064e64995449cb75fa09be0b971'
    'BenchDiagLauncher-x86.exe' = '56711604e6040ef4f0977af3f27f59cc4bbc6f690c429a1bedbc106b83f72190'
    'C-Shrink-Helper.exe'        = '0ed519b616ddb0353a731af43e6f63ce541556241584467ab6c40d9e74729873'
    'LaptopInfo.cs'              = '588fca5aa45e7581cb9b8eb6989e80371fc421b0a4bde268176ca98f146d67db'
}

function Write-Header {
    Clear-Host
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '                    RAFI TECH TOOLKIT' -ForegroundColor White
    Write-Host '       Version 1.3.0 | Windows 10 / Windows 11' -ForegroundColor DarkGray
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ''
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
    Write-Host '0. Back to home screen' -ForegroundColor Green
    do {
        $answer = (Read-Host 'Enter 0 to return to the main menu').Trim()
    } until ($answer -eq '0')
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

    Write-Host '  [1] Hardware Test Bench' -ForegroundColor White
    Write-Host '      Monitor | Keyboard | Touchscreen | Headphone audio' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [2] Laptop Hardware Information' -ForegroundColor White
    Write-Host '      CPU | RAM | GPU | Display | Storage report' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [3] Battery Health Checker' -ForegroundColor White
    Write-Host '      Battery design capacity | Full charge capacity | Health' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [4] C: Shrink Calculator' -ForegroundColor White
    Write-Host '      Calculate shrink size in MB | Copy result to clipboard' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [5] Remove Microsoft Defender Exclusions' -ForegroundColor White
    Write-Host '      Back up exclusions | Clear local entries | Optional Full Scan' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [6] Microsoft Activation Scripts (MAS)' -ForegroundColor White
    Write-Host '      Launch the official third-party MAS menu in a separate window' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [0] Exit Toolkit' -ForegroundColor Yellow
    Write-Host ''

    $choice = (Read-Host 'Select an option').Trim()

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
            Write-Host 'This opens Microsoft Activation Scripts (MAS), a third-party open-source project.' -ForegroundColor Yellow
            Write-Host 'It downloads and executes the current script from get.activated.win.' -ForegroundColor Gray
            Write-Host 'Review the project and its licensing methods before continuing:' -ForegroundColor Gray
            Write-Host 'https://github.com/massgravel/Microsoft-Activation-Scripts' -ForegroundColor Cyan
            Write-Host ''
            $masConfirm = (Read-Host 'Type RUN MAS to open its menu in a separate PowerShell window').Trim()
            if ($masConfirm -ceq 'RUN MAS') {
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
            }
            else {
                Write-Host 'MAS launch cancelled.' -ForegroundColor Yellow
            }
            Wait-ForHome
        }
        '0' {
            Write-Host ''
            Write-Host 'Thank you for using Rafi Tech Toolkit.' -ForegroundColor Cyan
            return
        }
        default {
            Write-Host 'Invalid option. Please choose 0, 1, 2, 3, or 4.' -ForegroundColor Red
            Start-Sleep -Milliseconds 900
        }
    }
}
