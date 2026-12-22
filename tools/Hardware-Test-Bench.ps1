# Rafi Tech Toolkit - Hardware Test Bench
# Opens the diagnostic pages and optionally applies the user's Windows setup preferences.
$ErrorActionPreference = 'Continue'
$testUrls = @(
    'https://www.eizo.be/monitor-test/',
    'https://en.key-test.ru/',
    'https://www.onlinemictest.com/touch-screen-test/',
    'https://www.youtube.com/watch?v=6TWJaFD6R2s'
)

Write-Host ''
Write-Host '  ============================================================' -ForegroundColor DarkCyan
Write-Host '                    HARDWARE TEST BENCH' -ForegroundColor Cyan
Write-Host '  ============================================================' -ForegroundColor DarkCyan
Write-Host ''
Write-Host '  CLASS 01 | DIAGNOSTIC TEST PAGES' -ForegroundColor White
Write-Host '    01. Monitor test'
Write-Host '    02. Keyboard test'
Write-Host '    03. Touchscreen test'
Write-Host '    04. Headphone left/right audio test' 
Write-Host ''
Write-Host '  CLASS 02 | OPTIONAL WINDOWS PREFERENCES' -ForegroundColor Yellow
Write-Host '    02.01 Show This PC on the desktop'
Write-Host '    02.02 Set Windows region and time zone to Bangladesh'
Write-Host '    02.03 Enable Windows Time synchronization'
Write-Host '    02.04 Enable the latest-updates preference' 
Write-Host ''
Write-Host '  The preferences are optional. The test pages work either way.' -ForegroundColor Gray
$apply = (Read-Host '  Apply the optional Windows preferences now? (Y/N)').Trim()

if ($apply -match '^(?i)y(es)?$') {
    try {
        $thisPCGuid = '{20D04FE0-3AEA-1069-A2D8-08002B30309D}'
        $iconPaths = @(
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel',
            'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\ClassicStartMenu'
        )
        foreach ($registryPath in $iconPaths) {
            New-Item -Path $registryPath -Force | Out-Null
            New-ItemProperty -Path $registryPath -Name $thisPCGuid -PropertyType DWord -Value 0 -Force | Out-Null
        }
        Write-Host '  [OK] This PC desktop icon enabled for this user.' -ForegroundColor Green
    }
    catch { Write-Host ("  [WARN] This PC icon: {0}" -f $_.Exception.Message) -ForegroundColor Yellow }

    try {
        if (Get-Command Set-WinHomeLocation -ErrorAction SilentlyContinue) {
            Set-WinHomeLocation -GeoId 23 -ErrorAction Stop
            Write-Host '  [OK] Windows home region set to Bangladesh.' -ForegroundColor Green
        }
        else {
            Write-Host '  [WARN] Region cmdlet is unavailable on this Windows installation.' -ForegroundColor Yellow
        }
    }
    catch { Write-Host ("  [WARN] Region setting: {0}" -f $_.Exception.Message) -ForegroundColor Yellow }

    $adminSetup = @'
$ErrorActionPreference = 'Continue'
Write-Output 'Applying machine-wide preferences...'
try {
    & "$env:WINDIR\System32\tzutil.exe" /s 'Bangladesh Standard Time'
    if ($LASTEXITCODE -eq 0) { Write-Output '[OK] Time zone set to Bangladesh Standard Time.' }
    else { Write-Output '[WARN] Could not set the time zone.' }
} catch { Write-Output ('[WARN] Time zone: ' + $_.Exception.Message) }
try {
    Set-Service -Name W32Time -StartupType Automatic -ErrorAction Stop
    Start-Service -Name W32Time -ErrorAction Stop
    & "$env:WINDIR\System32\w32tm.exe" /resync /force | Out-Null
    Write-Output '[OK] Windows Time service enabled; synchronization requested.'
} catch { Write-Output ('[WARN] Time synchronization: ' + $_.Exception.Message) }
try {
    $wuPath = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
    New-Item -Path $wuPath -Force | Out-Null
    New-ItemProperty -Path $wuPath -Name IsContinuousInnovationOptedIn -PropertyType DWord -Value 1 -Force | Out-Null
    Write-Output '[OK] Latest-updates preference enabled.'
} catch { Write-Output ('[WARN] Windows Update preference: ' + $_.Exception.Message) }
'@
    $encodedSetup = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($adminSetup))
    $windowsPowerShell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    try {
        Write-Host '  Requesting administrator approval for time and update settings...' -ForegroundColor Yellow
        $adminProcess = Start-Process -FilePath $windowsPowerShell -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-EncodedCommand', $encodedSetup) -Verb RunAs -Wait -PassThru
        if ($adminProcess.ExitCode -eq 0) { Write-Host '  [OK] Windows setup task completed.' -ForegroundColor Green }
        else { Write-Host ("  [WARN] Setup process returned code {0}." -f $adminProcess.ExitCode) -ForegroundColor Yellow }
    }
    catch { Write-Host '  [WARN] Administrator approval was cancelled or setup could not start. Tests will continue.' -ForegroundColor Yellow }
}
else {
    Write-Host '  Skipped Windows preferences.' -ForegroundColor DarkGray
}

Write-Host ''
Write-Host '  Opening diagnostic pages in sequence 01-04...' -ForegroundColor Cyan
$programFilesX86 = [Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
$edgeCandidates = @(
    (Join-Path $programFilesX86 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),
    (Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe')
) | Where-Object { $_ -and (Test-Path -LiteralPath $_) }
$edgePath = $edgeCandidates | Select-Object -First 1

try {
    if ($edgePath) {
        $edgeArgs = @('--no-first-run', '--no-default-browser-check', '--new-window') + $testUrls
        Start-Process -FilePath $edgePath -ArgumentList $edgeArgs -ErrorAction Stop
        Write-Host '  [OK] Test pages 01-04 were sent to Microsoft Edge.' -ForegroundColor Green
    }
    else {
        foreach ($url in $testUrls) { Start-Process -FilePath $url -ErrorAction Stop }
        Write-Host '  [OK] Test pages 01-04 were sent to the default browser.' -ForegroundColor Green
    }
}
catch {
    Write-Host ("  [WARN] Browser launch: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
    Write-Host '  You can still open the test pages manually:' -ForegroundColor Gray
    $testUrls | ForEach-Object { Write-Host ("    {0}" -f $_) -ForegroundColor DarkGray }
}
Write-Host ''
Write-Host '  Complete your tests in the browser, then return here.' -ForegroundColor Cyan
