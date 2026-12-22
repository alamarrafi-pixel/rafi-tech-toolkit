# Battery Health Checker - Windows WMI and powercfg
$ErrorActionPreference='Continue'
Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '                 BATTERY HEALTH CHECKER' -ForegroundColor White
Write-Host '============================================================' -ForegroundColor Cyan
try {
 $static=Get-CimInstance -Namespace root\wmi -ClassName BatteryStaticData -ErrorAction SilentlyContinue|Select-Object -First 1
 $full=Get-CimInstance -Namespace root\wmi -ClassName BatteryFullChargedCapacity -ErrorAction SilentlyContinue|Select-Object -First 1
 $status=Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue|Select-Object -First 1
 $design=0L;$fullCapacity=0L
 if($static -and $static.DesignedCapacity){$design=[int64]$static.DesignedCapacity}
 if($full -and $full.FullChargedCapacity){$fullCapacity=[int64]$full.FullChargedCapacity}
 if($design -gt 0 -and $fullCapacity -gt 0){
  $health=[Math]::Round(($fullCapacity/[double]$design)*100,1)
  Write-Host ("Manufacturer        : {0}" -f $(if($static.ManufactureName){$static.ManufactureName}else{'Not reported'}))
  Write-Host ("Design capacity     : {0:N0} mWh" -f $design)
  Write-Host ("Full charge capacity: {0:N0} mWh" -f $fullCapacity)
  Write-Host ("Battery health      : {0}%" -f $health) -ForegroundColor $(if($health -ge 80){'Green'}elseif($health -ge 60){'Yellow'}else{'Red'})
 }else{Write-Host 'This battery did not expose design/full-charge capacity through WMI.' -ForegroundColor Yellow}
 if($status){Write-Host ("Current charge      : {0}%" -f $status.EstimatedChargeRemaining);Write-Host ("Battery status      : {0}" -f $status.BatteryStatus)}
}catch{Write-Host "WMI battery query failed: $($_.Exception.Message)" -ForegroundColor Yellow}
$report=Join-Path $env:USERPROFILE 'Desktop\battery-report.html'
try {
 & powercfg.exe /batteryreport /output $report|Out-Null
 if(Test-Path -LiteralPath $report){Write-Host '';Write-Host "Windows battery report saved to: $report" -ForegroundColor Green;$open=(Read-Host 'Open the detailed battery report? (Y/N)').Trim();if($open -match '^(?i)y(es)?$'){Start-Process $report}}
 else{Write-Host 'Windows did not create the battery report.' -ForegroundColor Yellow}
}catch{Write-Host "powercfg report failed: $($_.Exception.Message)" -ForegroundColor Yellow}
