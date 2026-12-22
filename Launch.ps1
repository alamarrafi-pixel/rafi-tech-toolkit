# RAFI TECH TOOLKIT - GitHub-hosted PowerShell menu
# Windows 10 / Windows 11 | PowerShell 5.1+
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
$RepoRawBase = 'https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main'
$CacheRoot = Join-Path $env:TEMP 'RafiTechToolkit'
New-Item -ItemType Directory -Path $CacheRoot -Force | Out-Null

$ExpectedHashes = @{
    'Hardware-Test-Bench.ps1' = 'e6a1d1b80d2ae54061b215edaa198e3cd33aad63b3206e4a5425b9a939cd6de2'
    'Laptop-Hardware-Info.ps1' = 'a08a6ae9a680f651c7cdabb470927c13a45fd3add2fc8439b6c1fbf44bbf1853'
    'Battery-Health.ps1' = '4efc0a545956aae4a39a1b7eea32e227ea0b4f59924b1890aa2cb1aa22f6f938'
    'C-Shrink-Calculator.ps1' = 'b7ede4df89f1a315130eece48753acad4f90366cbbe088d50a6f0955b9cafe15'
}

function Show-Header {
    Clear-Host
    Write-Host ''
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host '                    RAFI TECH TOOLKIT' -ForegroundColor White
    Write-Host '               Windows 10 / Windows 11' -ForegroundColor DarkGray
    Write-Host '============================================================' -ForegroundColor Cyan
    Write-Host ''
}
function Get-VerifiedTool([string]$Name) {
    $expected = $ExpectedHashes[$Name]
    if ([string]::IsNullOrWhiteSpace($expected)) { throw "No SHA-256 configured for $Name." }
    $tmp = Join-Path $CacheRoot ($Name + '.download')
    $dest = Join-Path $CacheRoot $Name
    if (Test-Path $tmp) { Remove-Item $tmp -Force }
    try { [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12 } catch {}
    Invoke-WebRequest -Uri "$RepoRawBase/tools/$Name" -OutFile $tmp -UseBasicParsing -TimeoutSec 180
    if (!(Test-Path $tmp) -or (Get-Item $tmp).Length -lt 100) { throw "Download failed: $Name" }
    $actual = (Get-FileHash $tmp -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actual -ne $expected.ToLowerInvariant()) { Remove-Item $tmp -Force; throw "SHA-256 check failed for $Name." }
    Move-Item $tmp $dest -Force
    return $dest
}
function Wait-Home {
    Write-Host ''
    Write-Host '0. Back to home screen' -ForegroundColor Green
    do { $answer = (Read-Host 'Enter 0 to return to the main menu').Trim() } until ($answer -eq '0')
}
function Run-Tool([string]$Name,[string]$Label) {
    Write-Host ''
    Write-Host "Starting: $Label" -ForegroundColor Cyan
    try {
        $file = Get-VerifiedTool $Name
        Write-Host 'Download verified. Running locally...' -ForegroundColor Green
        & $file
    } catch { Write-Host "Unable to start $Label : $($_.Exception.Message)" -ForegroundColor Red }
    Wait-Home
}

if ($PSVersionTable.PSVersion.Major -lt 5) { Write-Host 'Requires Windows PowerShell 5.1 or newer.' -ForegroundColor Red; return }
while ($true) {
    Show-Header
    Write-Host '  [1] Hardware Test Bench' -ForegroundColor White
    Write-Host '      Monitor | Keyboard | Touchscreen | Headphone audio' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [2] Laptop Hardware Information' -ForegroundColor White
    Write-Host '      CPU | RAM | GPU | Display | Storage report' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [3] Battery Health Checker' -ForegroundColor White
    Write-Host '      Design capacity | Full charge capacity | Battery report' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [4] C: Shrink Calculator' -ForegroundColor White
    Write-Host '      Calculate shrink size in MB | Copy result to clipboard' -ForegroundColor DarkGray
    Write-Host ''
    Write-Host '  [0] Exit Toolkit' -ForegroundColor Yellow
    Write-Host ''
    $choice = (Read-Host 'Select an option').Trim()
    switch ($choice) {
        '1' { Run-Tool 'Hardware-Test-Bench.ps1' 'Hardware Test Bench' }
        '2' { Run-Tool 'Laptop-Hardware-Info.ps1' 'Laptop Hardware Information' }
        '3' { Run-Tool 'Battery-Health.ps1' 'Battery Health Checker' }
        '4' { Run-Tool 'C-Shrink-Calculator.ps1' 'C: Shrink Calculator' }
        '0' { Write-Host ''; Write-Host 'Thank you for using Rafi Tech Toolkit.' -ForegroundColor Cyan; return }
        default { Write-Host 'Invalid option. Choose 0, 1, 2, 3, or 4.' -ForegroundColor Red; Start-Sleep -Milliseconds 900 }
    }
}
