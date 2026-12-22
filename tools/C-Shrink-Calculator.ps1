# Rafi Tech Toolkit - C: Shrink Calculator
# Calculation only. This script never changes partitions or volumes.
$ErrorActionPreference = 'Stop'

try {
    $drive = [System.IO.DriveInfo]::new('C:\')
    if (!$drive.IsReady) { throw 'The C: drive is not ready.' }
}
catch {
    Write-Host ("  ERROR: {0}" -f $_.Exception.Message) -ForegroundColor Red
    return
}

$totalBytes = [int64]$drive.TotalSize
$freeBytes = [int64]$drive.AvailableFreeSpace
$usedBytes = $totalBytes - $freeBytes
$totalMB = [int64][Math]::Floor($totalBytes / 1MB)
$freeMB = [int64][Math]::Floor($freeBytes / 1MB)
$usedGB = [double]$usedBytes / 1GB

Write-Host ''
Write-Host '  ============================================================' -ForegroundColor DarkCyan
Write-Host '                 C: SHRINK CALCULATOR | 1.4.0' -ForegroundColor Cyan
Write-Host '  ============================================================' -ForegroundColor DarkCyan
Write-Host ''
Write-Host '  CLASS 00 | DRIVE STATUS' -ForegroundColor White
Write-Host ("    00.01 C: total capacity : {0:N0} MB ({1:N2} GB)" -f $totalMB, ($totalMB / 1024))
Write-Host ("    00.02 Currently used    : {0:N2} GB" -f $usedGB)
Write-Host ("    00.03 Free space        : {0:N0} MB ({1:N2} GB)" -f $freeMB, ($freeMB / 1024))
Write-Host ''
Write-Host '  CLASS 01 | INPUT' -ForegroundColor White
Write-Host '  Enter the size you want to KEEP on C: (in GB).' -ForegroundColor White
Write-Host '  Example: 120 or 120.5. Use Q to return to the toolkit.' -ForegroundColor Gray

while ($true) {
    Write-Host ''
    $rawValue = (Read-Host '  GB to keep on C:').Trim()
    if ($rawValue -match '^(?i)(q|quit|exit)$') { break }

    $keepGB = 0.0
    $valid = [double]::TryParse($rawValue, [Globalization.NumberStyles]::Number, [Globalization.CultureInfo]::CurrentCulture, [ref]$keepGB)
    if (!$valid) {
        $valid = [double]::TryParse($rawValue, [Globalization.NumberStyles]::Number, [Globalization.CultureInfo]::InvariantCulture, [ref]$keepGB)
    }
    if (!$valid -or [double]::IsNaN($keepGB) -or [double]::IsInfinity($keepGB) -or $keepGB -le 0) {
        Write-Host '  Enter a positive size in GB, or Q to return.' -ForegroundColor Red
        continue
    }

    $keepMB = [int64][Math]::Round(($keepGB * 1024), [MidpointRounding]::AwayFromZero)
    if ($keepMB -le 0 -or $keepMB -ge $totalMB) {
        Write-Host ("  Keep size must be between 0 and {0:N0} MB." -f $totalMB) -ForegroundColor Red
        continue
    }

    $shrinkMB = $totalMB - $keepMB
    Write-Host ''
    Write-Host '  CLASS 02 | CALCULATION RESULT' -ForegroundColor Cyan
    Write-Host ("    02.01 Current C: size   : {0:N0} MB" -f $totalMB)
    Write-Host ("    02.02 Desired C: size   : {0:N0} MB ({1:N2} GB)" -f $keepMB, ($keepMB / 1024))
    Write-Host ("    02.03 SHRINK AMOUNT     : {0:N0} MB" -f $shrinkMB) -ForegroundColor Green
    Write-Host ("    02.04 Free-space cap    : {0:N0} MB" -f $freeMB) -ForegroundColor Gray

    if ($shrinkMB -gt $freeMB) {
        Write-Host '  WARNING: The requested shrink amount is larger than current free space.' -ForegroundColor Red
    }
    else {
        Write-Host '  The requested amount fits within current free space.' -ForegroundColor Green
    }
    Write-Host '  Windows may still allow less because of unmovable system files.' -ForegroundColor Yellow

    $copied = $false
    try {
        Set-Clipboard -Value ([string]$shrinkMB) -ErrorAction Stop
        $copied = $true
    }
    catch {
        try {
            [string]$shrinkMB | & "$env:WINDIR\System32\clip.exe"
            $copied = $true
        }
        catch { $copied = $false }
    }

    if ($copied) { Write-Host '  [OK] Shrink amount copied to clipboard.' -ForegroundColor Green }
    else { Write-Host '  [WARN] Clipboard unavailable; copy the SHRINK AMOUNT above.' -ForegroundColor Yellow }
    Write-Host '  This calculator does NOT resize your partition.' -ForegroundColor DarkGray
}
