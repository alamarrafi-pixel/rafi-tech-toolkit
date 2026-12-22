# Rafi Tech Toolkit - Laptop Hardware Information
# Read-only hardware inventory. No firmware or device settings are changed.
$ErrorActionPreference = 'SilentlyContinue'
$reportLines = New-Object 'System.Collections.Generic.List[string]'
[void]$reportLines.Add('RAFI TECH TOOLKIT - LAPTOP HARDWARE REPORT')
[void]$reportLines.Add('Created and maintained by Alam Ar Rafi')
[void]$reportLines.Add('')
$script:HardwareSectionNumber = '00'
$script:HardwareRowNumber = 0
function Add-HardwareSection([string]$Number, [string]$Title) {
    $script:HardwareSectionNumber = $Number
    $script:HardwareRowNumber = 0
    [void]$reportLines.Add('')
    [void]$reportLines.Add(('=' * 78))
    [void]$reportLines.Add(('  CLASS {0} | {1}' -f $Number, $Title))
    [void]$reportLines.Add(('=' * 78))
}
function Add-HardwareRow([string]$Label, $Value) {
    $script:HardwareRowNumber++
    if ($null -eq $Value -or [string]::IsNullOrWhiteSpace([string]$Value)) { $Value = 'Not reported by Windows/firmware' }
    $rowId = '{0}.{1:D2}' -f $script:HardwareSectionNumber, $script:HardwareRowNumber
    [void]$reportLines.Add(('{0,-7} {1,-30}: {2}' -f $rowId, $Label, $Value))
}
function Format-GB($Bytes) {
    if ($null -eq $Bytes -or [double]$Bytes -le 0) { return 'Not reported' }
    return ('{0:N2} GB' -f ([double]$Bytes / 1GB))
}

Write-Host ''
Write-Host '  ============================================================' -ForegroundColor DarkCyan
Write-Host '              LAPTOP HARDWARE INFORMATION' -ForegroundColor Cyan
Write-Host '                   Read-only system scan' -ForegroundColor Gray
Write-Host '  ============================================================' -ForegroundColor DarkCyan
Write-Host ''
Write-Host '  Scanning hardware. This can take a few seconds...' -ForegroundColor Yellow

$computer = Get-CimInstance -ClassName Win32_ComputerSystem | Select-Object -First 1
$bios = Get-CimInstance -ClassName Win32_BIOS | Select-Object -First 1
$board = Get-CimInstance -ClassName Win32_BaseBoard | Select-Object -First 1
$os = Get-CimInstance -ClassName Win32_OperatingSystem | Select-Object -First 1
$processors = @(Get-CimInstance -ClassName Win32_Processor | Sort-Object Name)
$memoryModules = @(Get-CimInstance -ClassName Win32_PhysicalMemory | Sort-Object DeviceLocator, BankLabel, PartNumber)
$memoryArray = Get-CimInstance -ClassName Win32_PhysicalMemoryArray | Select-Object -First 1
$videoControllers = @(Get-CimInstance -ClassName Win32_VideoController | Sort-Object Name)
$diskDrives = @(Get-CimInstance -ClassName Win32_DiskDrive | Sort-Object Index, Model)
$batteryDevices = @(Get-CimInstance -ClassName Win32_Battery | Sort-Object Name)
$physicalDisks = @()
if (Get-Command Get-PhysicalDisk -ErrorAction SilentlyContinue) { $physicalDisks = @(Get-PhysicalDisk | Sort-Object FriendlyName) }

Add-HardwareSection '00' 'REPORT METADATA'
Add-HardwareRow 'Toolkit version' '1.4.0'
Add-HardwareRow 'Generated' (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
Add-HardwareRow 'Computer name' $env:COMPUTERNAME

Add-HardwareSection '01' 'SYSTEM IDENTITY'
Add-HardwareRow 'Manufacturer' $computer.Manufacturer
Add-HardwareRow 'System model' $computer.Model
Add-HardwareRow 'System serial number' $bios.SerialNumber
Add-HardwareRow 'System type' $computer.SystemType
Add-HardwareRow 'Motherboard' (('{0} {1}' -f $board.Manufacturer, $board.Product).Trim())
Add-HardwareRow 'Motherboard serial' $board.SerialNumber
Add-HardwareRow 'BIOS version' ($bios.SMBIOSBIOSVersion -join ', ')
Add-HardwareRow 'BIOS release date' $bios.ReleaseDate
Add-HardwareRow 'Windows edition' $os.Caption
Add-HardwareRow 'Windows version/build' (('{0} / {1}' -f $os.Version, $os.BuildNumber).Trim())
Add-HardwareRow 'Windows architecture' $os.OSArchitecture
Add-HardwareRow 'Last boot time' $os.LastBootUpTime
Add-HardwareRow 'System RAM visible to Windows' (Format-GB $computer.TotalPhysicalMemory)

Add-HardwareSection '02' 'PROCESSOR'
if ($processors.Count -eq 0) { Add-HardwareRow 'Processor' 'Not detected' }
foreach ($processor in $processors) {
    Add-HardwareRow 'Processor model' $processor.Name.Trim()
    Add-HardwareRow 'Manufacturer' $processor.Manufacturer
    Add-HardwareRow 'Physical cores' $processor.NumberOfCores
    Add-HardwareRow 'Logical processors' $processor.NumberOfLogicalProcessors
    Add-HardwareRow 'Current clock' (('{0:N0} MHz' -f $processor.CurrentClockSpeed))
    Add-HardwareRow 'Firmware-reported max clock' (('{0:N0} MHz' -f $processor.MaxClockSpeed))
    Add-HardwareRow 'L2 cache' (('{0:N0} KB' -f $processor.L2CacheSize))
    Add-HardwareRow 'L3 cache' (('{0:N0} KB' -f $processor.L3CacheSize))
    Add-HardwareRow 'Socket' $processor.SocketDesignation
}
Add-HardwareRow 'Clock note' 'Windows CIM values are firmware-reported; they are not guaranteed CPU base/turbo specifications.'

Add-HardwareSection '03' 'MEMORY'
$totalModuleBytes = 0.0
foreach ($module in $memoryModules) { if ($module.Capacity) { $totalModuleBytes += [double]$module.Capacity } }
Add-HardwareRow 'Installed module capacity' (Format-GB $totalModuleBytes)
Add-HardwareRow 'Detected memory devices' $memoryModules.Count
if ($memoryArray) {
    Add-HardwareRow 'Firmware memory-device slots' $memoryArray.MemoryDevices
    if ($memoryArray.MaxCapacityEx -gt 0) { Add-HardwareRow 'Firmware maximum memory' (Format-GB ([double]$memoryArray.MaxCapacityEx * 1KB)) }
    elseif ($memoryArray.MaxCapacity -gt 0) { Add-HardwareRow 'Firmware maximum memory' (Format-GB ([double]$memoryArray.MaxCapacity)) }
}
$typeNames = @{
    20='DDR'; 21='DDR2'; 24='DDR3'; 26='DDR4'; 27='LPDDR'; 28='LPDDR2'; 29='LPDDR3';
    30='LPDDR4'; 32='HBM'; 33='HBM2'; 34='DDR5'; 35='LPDDR5'; 36='LPDDR5X'; 37='HBM3'
}
$index = 0
foreach ($module in $memoryModules) {
    $index++
    $memoryType = if ($typeNames.ContainsKey([int]$module.SMBIOSMemoryType)) { $typeNames[[int]$module.SMBIOSMemoryType] } else { "Unknown (SMBIOS $($module.SMBIOSMemoryType))" }
    $formFactor = switch ([int]$module.FormFactor) { 8 { 'DIMM' } 12 { 'SO-DIMM' } default { "Other ($($module.FormFactor))" } }
    Add-HardwareRow "Module $index capacity" (Format-GB $module.Capacity)
    Add-HardwareRow "Module $index memory type" $memoryType
    Add-HardwareRow "Module $index form factor" $formFactor
    Add-HardwareRow "Module $index rated speed" (('{0} MT/s' -f $module.Speed))
    Add-HardwareRow "Module $index configured speed" (('{0} MT/s' -f $module.ConfiguredClockSpeed))
    Add-HardwareRow "Module $index manufacturer" $module.Manufacturer
    Add-HardwareRow "Module $index part number" $module.PartNumber
    Add-HardwareRow "Module $index slot label" $module.DeviceLocator
}
Add-HardwareRow 'Upgradeability note' 'Windows firmware does not reliably identify soldered RAM or guarantee free upgrade slots. Confirm with the service manual.'

Add-HardwareSection '04' 'GRAPHICS AND DISPLAY'
if ($videoControllers.Count -eq 0) { Add-HardwareRow 'Graphics adapter' 'Not detected' }
foreach ($gpu in $videoControllers) {
    Add-HardwareRow 'Graphics adapter' $gpu.Name
    Add-HardwareRow 'Video processor' $gpu.VideoProcessor
    if ($gpu.AdapterRAM) { Add-HardwareRow 'Reported VRAM' (Format-GB $gpu.AdapterRAM) }
    Add-HardwareRow 'Driver version' $gpu.DriverVersion
    Add-HardwareRow 'Current resolution' (('{0} x {1}' -f $gpu.CurrentHorizontalResolution, $gpu.CurrentVerticalResolution))
    Add-HardwareRow 'Refresh rate' (('{0} Hz' -f $gpu.CurrentRefreshRate))
}
Add-HardwareRow 'VRAM note' 'The Win32_VideoController AdapterRAM field can be limited or inaccurate on modern GPUs.'

Add-HardwareSection '05' 'STORAGE'
if ($physicalDisks.Count -gt 0) {
    foreach ($disk in $physicalDisks) {
        Add-HardwareRow 'Physical disk' $disk.FriendlyName
        Add-HardwareRow 'Media type' $disk.MediaType
        Add-HardwareRow 'Bus type' $disk.BusType
        Add-HardwareRow 'Health status' $disk.HealthStatus
        Add-HardwareRow 'Operational status' ($disk.OperationalStatus -join ', ')
        Add-HardwareRow 'Physical disk size' (Format-GB $disk.Size)
    }
}
else {
    if ($diskDrives.Count -eq 0) { Add-HardwareRow 'Disk drive' 'Not detected' }
    foreach ($disk in $diskDrives) {
        Add-HardwareRow 'Disk model' $disk.Model
        Add-HardwareRow 'Interface' $disk.InterfaceType
        Add-HardwareRow 'Media description' $disk.MediaType
        Add-HardwareRow 'Disk size' (Format-GB $disk.Size)
        Add-HardwareRow 'Disk serial' $disk.SerialNumber
    }
}
$volumes = @(Get-CimInstance -ClassName Win32_LogicalDisk -Filter 'DriveType=3' | Sort-Object DeviceID)
foreach ($volume in $volumes) {
    Add-HardwareRow "Volume $($volume.DeviceID)" (('{0:N2} GB total / {1:N2} GB free' -f ($volume.Size / 1GB), ($volume.FreeSpace / 1GB)))
}

Add-HardwareSection '06' 'BATTERY'
if ($batteryDevices.Count -eq 0) { Add-HardwareRow 'Battery' 'No battery reported by Win32_Battery' }
foreach ($battery in $batteryDevices) {
    Add-HardwareRow 'Battery name' $battery.Name
    Add-HardwareRow 'Estimated charge' (('{0}%' -f $battery.EstimatedChargeRemaining))
    Add-HardwareRow 'Battery status code' $battery.BatteryStatus
    Add-HardwareRow 'Design voltage' (('{0} mV' -f $battery.DesignVoltage))
}
Add-HardwareRow 'Detailed battery health' 'Use menu option 3 (native Battery Class Driver checker).'

Add-HardwareSection '07' 'NETWORK'
$enabledAdapters = @(Get-CimInstance -ClassName Win32_NetworkAdapter | Where-Object { $_.NetEnabled -eq $true } | Sort-Object Name)
if ($enabledAdapters.Count -eq 0) { Add-HardwareRow 'Enabled network adapter' 'None detected' }
foreach ($adapter in $enabledAdapters) {
    Add-HardwareRow 'Enabled adapter' $adapter.Name
    Add-HardwareRow 'MAC address' $adapter.MACAddress
    Add-HardwareRow 'Connection ID' $adapter.NetConnectionID
}

$desktop = [Environment]::GetFolderPath('Desktop')
if ([string]::IsNullOrWhiteSpace($desktop) -or !(Test-Path -LiteralPath $desktop)) {
    $desktop = [Environment]::GetFolderPath('MyDocuments')
}
$reportFolder = Join-Path $desktop 'Rafi Tech Toolkit Reports'
try {
    New-Item -ItemType Directory -Path $reportFolder -Force -ErrorAction Stop | Out-Null
    $timestamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $reportPath = Join-Path $reportFolder ("Laptop-Hardware-Report_{0}.txt" -f $timestamp)
    $reportLines | Set-Content -LiteralPath $reportPath -Encoding UTF8 -ErrorAction Stop
}
catch {
    Write-Host ("  ERROR: Could not save the report: {0}" -f $_.Exception.Message) -ForegroundColor Red
    return
}

Write-Host ''
Write-Host '  [OK] Hardware scan complete.' -ForegroundColor Green
Write-Host ("  Report: {0}" -f $reportPath) -ForegroundColor Cyan
Write-Host '  Note: Some values depend on laptop firmware and Windows driver support.' -ForegroundColor Gray
Write-Host ''
$showReport = (Read-Host '  Open the full report in Notepad? (Y/N)').Trim()
if ($showReport -match '^(?i)y(es)?$') {
    Start-Process -FilePath 'notepad.exe' -ArgumentList @('"' + $reportPath + '"')
}
