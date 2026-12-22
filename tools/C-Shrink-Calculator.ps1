# C: Shrink Calculator - arithmetic only; does not change partitions
$ErrorActionPreference='Stop'
$drive=[System.IO.DriveInfo]::new('C:\')
$totalBytes=[int64]$drive.TotalSize
$usedBytes=$totalBytes-[int64]$drive.AvailableFreeSpace
$totalMB=[int64][Math]::Floor($totalBytes/1MB)
Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '                  C: SHRINK CALCULATOR' -ForegroundColor White
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ("Drive total size : {0:N0} MB ({1:N2} GB)" -f $totalMB,($totalMB/1024))
Write-Host ("Currently used   : {0:N2} GB" -f ($usedBytes/1GB))
Write-Host 'Enter the size you want to KEEP on C: (in GB). Example: 120 or 120.5'
while($true){
 Write-Host ''
 $inputGB=(Read-Host 'GB to KEEP on C: (Q to quit)').Trim()
 if($inputGB -match '^(?i)(q|quit|exit)$'){break}
 $value=0.0;$styles=[Globalization.NumberStyles]::AllowDecimalPoint;$culture=[Globalization.CultureInfo]::InvariantCulture
 if(![double]::TryParse($inputGB,$styles,$culture,[ref]$value)-or[double]::IsNaN($value)-or[double]::IsInfinity($value)-or$value -le 0){Write-Host 'Enter a positive number of GB, using a dot for decimals.' -ForegroundColor Red;continue}
 $targetMB=[int64][Math]::Round(($value*1024),[MidpointRounding]::AwayFromZero)
 if($targetMB -le 0 -or $targetMB -ge $totalMB){Write-Host ("Keep size must be greater than 0 and smaller than {0:N0} MB." -f $totalMB) -ForegroundColor Red;continue}
 $shrinkMB=$totalMB-$targetMB
 Write-Host ''
 Write-Host '---------------------- CALCULATION -------------------------' -ForegroundColor Cyan
 Write-Host ("C: total size : {0:N0} MB" -f $totalMB)
 Write-Host ("Keep on C:    : {0:N0} MB ({1:N2} GB)" -f $targetMB,($targetMB/1024))
 Write-Host ("SHRINK BY     : {0:N0} MB" -f $shrinkMB) -ForegroundColor Green
 if(($targetMB*1MB)-lt$usedBytes){Write-Host ("WARNING: Current used space is {0:N2} GB, more than the requested keep size." -f ($usedBytes/1GB)) -ForegroundColor Red}
 try{Set-Clipboard -Value ([string]$shrinkMB) -ErrorAction Stop;Write-Host 'Copied shrink amount to clipboard.' -ForegroundColor Green}
 catch{try{[string]$shrinkMB|clip.exe;Write-Host 'Copied shrink amount to clipboard.' -ForegroundColor Green}catch{Write-Host 'Clipboard copy failed; select the SHRINK BY number above.' -ForegroundColor Yellow}}
 Write-Host 'Windows may allow less shrinkage because of unmovable files. Check Disk Management.' -ForegroundColor DarkGray
}
