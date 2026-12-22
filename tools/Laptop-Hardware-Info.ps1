# Laptop Hardware Information - read-only Windows inventory
$ErrorActionPreference='SilentlyContinue'
$rows=New-Object System.Collections.Generic.List[string]
function Add-Section([string]$name){$rows.Add('');$rows.Add(('='*68));$rows.Add(" "+$name);$rows.Add(('='*68))}
function Add-Row([string]$label,$value){if($null -eq $value -or [string]::IsNullOrWhiteSpace([string]$value)){$value='Not reported'};$rows.Add(('{0,-27}: {1}' -f $label,$value))}
Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '            LAPTOP HARDWARE INFORMATION' -ForegroundColor White
Write-Host '                 Alam Ar Rafi' -ForegroundColor DarkGray
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host 'Scanning hardware (read-only)...' -ForegroundColor Yellow
$cs=Get-CimInstance Win32_ComputerSystem|Select-Object -First 1
$bios=Get-CimInstance Win32_BIOS|Select-Object -First 1
$board=Get-CimInstance Win32_BaseBoard|Select-Object -First 1
$os=Get-CimInstance Win32_OperatingSystem|Select-Object -First 1
$cpu=@(Get-CimInstance Win32_Processor)
$modules=@(Get-CimInstance Win32_PhysicalMemory)
$memArray=Get-CimInstance Win32_PhysicalMemoryArray|Select-Object -First 1
$gpus=@(Get-CimInstance Win32_VideoController)
$disks=@(Get-CimInstance Win32_DiskDrive)
$batteries=@(Get-CimInstance Win32_Battery)
Add-Section 'SYSTEM IDENTITY'
Add-Row 'Manufacturer' $cs.Manufacturer
Add-Row 'System model' $cs.Model
Add-Row 'System serial' $bios.SerialNumber
Add-Row 'System type' $cs.SystemType
Add-Row 'Motherboard' ("{0} {1}" -f $board.Manufacturer,$board.Product)
Add-Row 'Motherboard serial' $board.SerialNumber
Add-Row 'BIOS version' ($bios.SMBIOSBIOSVersion -join ', ')
Add-Row 'BIOS release date' $bios.ReleaseDate
Add-Row 'Windows' ("{0} (build {1})" -f $os.Caption,$os.BuildNumber)
Add-Row 'Windows architecture' $os.OSArchitecture
Add-Row 'Last boot' $os.LastBootUpTime
Add-Section 'PROCESSOR'
if($cpu.Count -eq 0){Add-Row 'CPU' 'Not detected'}
foreach($p in $cpu){Add-Row 'CPU model' $p.Name.Trim();Add-Row 'Manufacturer' $p.Manufacturer;Add-Row 'Physical cores' $p.NumberOfCores;Add-Row 'Logical processors' $p.NumberOfLogicalProcessors;Add-Row 'Current clock' ("{0:N0} MHz" -f $p.CurrentClockSpeed);Add-Row 'Reported max clock' ("{0:N0} MHz" -f $p.MaxClockSpeed);Add-Row 'L2 cache' ("{0:N0} KB" -f $p.L2CacheSize);Add-Row 'L3 cache' ("{0:N0} KB" -f $p.L3CacheSize);Add-Row 'Socket' $p.SocketDesignation}
$physicalTotal=($modules|Measure-Object -Property Capacity -Sum).Sum
Add-Section 'MEMORY'
Add-Row 'Installed RAM' ("{0:N2} GB" -f ($physicalTotal/1GB))
Add-Row 'Memory device count' $modules.Count
if($memArray){Add-Row 'Memory slots/devices' $memArray.MemoryDevices;if($memArray.MaxCapacityEx -gt 0){Add-Row 'Firmware maximum' ("{0:N2} GB" -f ($memArray.MaxCapacityEx/1MB))}elseif($memArray.MaxCapacity -gt 0){Add-Row 'Firmware maximum' ("{0:N2} GB" -f ($memArray.MaxCapacity/1KB))}}
$typeNames=@{20='DDR';21='DDR2';24='DDR3';26='DDR4';30='LPDDR4';34='DDR5';35='LPDDR5'}
$i=0
foreach($m in $modules){$i++;$type=if($typeNames.ContainsKey([int]$m.SMBIOSMemoryType)){$typeNames[[int]$m.SMBIOSMemoryType]}else{"Unknown (SMBIOS $($m.SMBIOSMemoryType))"};$form=switch([int]$m.FormFactor){8{'DIMM'}12{'SO-DIMM'}default{"Other ($($m.FormFactor))"}};Add-Row "Module $i capacity" ("{0:N2} GB" -f ($m.Capacity/1GB));Add-Row "Module $i type" $type;Add-Row "Module $i form factor" $form;Add-Row "Module $i speed" ("{0} MT/s" -f $m.Speed);Add-Row "Module $i configured speed" ("{0} MT/s" -f $m.ConfiguredClockSpeed);Add-Row "Module $i manufacturer" $m.Manufacturer;Add-Row "Module $i part number" $m.PartNumber}
Add-Section 'GRAPHICS'
if($gpus.Count -eq 0){Add-Row 'GPU' 'Not detected'}
foreach($g in $gpus){Add-Row 'GPU' $g.Name;Add-Row 'Video processor' $g.VideoProcessor;if($g.AdapterRAM){Add-Row 'Reported video memory' ("{0:N2} GB" -f ($g.AdapterRAM/1GB))};Add-Row 'Driver version' $g.DriverVersion;Add-Row 'Current resolution' ("{0} x {1}" -f $g.CurrentHorizontalResolution,$g.CurrentVerticalResolution)}
Add-Section 'STORAGE'
if($disks.Count -eq 0){Add-Row 'Storage' 'Not detected'}
foreach($d in $disks){Add-Row 'Drive model' $d.Model;Add-Row 'Drive interface' $d.InterfaceType;Add-Row 'Drive media type' $d.MediaType;Add-Row 'Drive size' ("{0:N2} GB" -f ($d.Size/1GB));Add-Row 'Drive serial' $d.SerialNumber}
$logical=@(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3')
foreach($d in $logical){Add-Row "Volume $($d.DeviceID)" ("{0:N2} GB total / {1:N2} GB free" -f ($d.Size/1GB),($d.FreeSpace/1GB))}
Add-Section 'BATTERY'
if($batteries.Count -eq 0){Add-Row 'Battery' 'No battery reported'}
foreach($b in $batteries){Add-Row 'Battery name' $b.Name;Add-Row 'Estimated charge' ("{0}%" -f $b.EstimatedChargeRemaining);Add-Row 'Battery status code' $b.BatteryStatus;Add-Row 'Design voltage' ("{0} mV" -f $b.DesignVoltage)}
Add-Section 'NETWORK'
$adapters=@(Get-CimInstance Win32_NetworkAdapter|Where-Object{$_.NetEnabled -eq $true})
if($adapters.Count -eq 0){Add-Row 'Connected adapter' 'None detected'}
foreach($a in $adapters){Add-Row 'Connected adapter' $a.Name;Add-Row 'MAC address' $a.MACAddress}
$wifi=$adapters|Where-Object{$_.Name -match 'Wi-Fi|Wireless|802\.11'}|Select-Object -First 1
Add-Row 'Wi-Fi state' $(if($wifi){'Connected'}else{'Not connected / not detected'})
$report=Join-Path ([Environment]::GetFolderPath('Desktop')) 'Laptop-Hardware-Report.txt'
$rows|Set-Content -LiteralPath $report -Encoding UTF8
Write-Host ''
Write-Host 'Hardware scan complete.' -ForegroundColor Green
Write-Host "Report saved to: $report" -ForegroundColor Cyan
Write-Host ''
$rows|ForEach-Object{Write-Host $_}
$open=(Read-Host 'Open the saved report in Notepad? (Y/N)').Trim()
if($open -match '^(?i)y(es)?$'){Start-Process notepad.exe -ArgumentList @('"' + $report + '"')}
