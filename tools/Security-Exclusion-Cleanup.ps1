# Rafi Tech Toolkit - Microsoft Defender Exclusion Cleanup
# Removes configured Microsoft Defender Antivirus exclusions after explicit confirmation.
# It does not disable Defender, bypass Tamper Protection, or force-delete protected settings.

$ErrorActionPreference = 'Stop'
$RegistryCategories = @('Paths', 'Extensions', 'Processes', 'IpAddresses')
$DefenderProperties = @(
    'ExclusionPath',
    'ExclusionExtension',
    'ExclusionProcess',
    'ExclusionIpAddress'
)
$LocalRegistryRoot = 'HKLM:\SOFTWARE\Microsoft\Windows Defender\Exclusions'
$PolicyRegistryRoot = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender\Exclusions'
$RegistryRoots = @($LocalRegistryRoot, $PolicyRegistryRoot)

function Write-Section {
    param([string]$Number, [string]$Text)
    Write-Host ''
    Write-Host ('  ' + ('=' * 68)) -ForegroundColor DarkCyan
    Write-Host ("  CLASS {0} | {1}" -f $Number, $Text) -ForegroundColor Cyan
    Write-Host ('  ' + ('=' * 68)) -ForegroundColor DarkCyan
}

function Test-Administrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

function Get-DefenderExclusions {
    $preference = Get-MpPreference -ErrorAction Stop
    $result = [ordered]@{}
    foreach ($propertyName in $DefenderProperties) {
        $values = @()
        $property = $preference.PSObject.Properties[$propertyName]
        if ($null -ne $property) {
            $values = @($property.Value | Where-Object {
                $null -ne $_ -and ![string]::IsNullOrWhiteSpace([string]$_)
            } | ForEach-Object { [string]$_ } | Sort-Object)
        }
        $result[$propertyName] = $values
    }
    return [pscustomobject]$result
}

function Get-RegistryExclusions {
    $entries = New-Object 'System.Collections.Generic.List[object]'
    foreach ($root in $RegistryRoots) {
        foreach ($category in $RegistryCategories) {
            $keyPath = Join-Path $root $category
            if (!(Test-Path -LiteralPath $keyPath)) { continue }

            try {
                $item = Get-ItemProperty -LiteralPath $keyPath -ErrorAction Stop
                $categoryNumber = switch ($category) {
                    'Paths' { 1 }
                    'Extensions' { 2 }
                    'Processes' { 3 }
                    'IpAddresses' { 4 }
                    default { 99 }
                }
                $readableProperties = @($item.PSObject.Properties | Where-Object {
                    $_.Name -notin @('PSPath', 'PSParentPath', 'PSChildName', 'PSDrive', 'PSProvider')
                } | Sort-Object Name)
                foreach ($property in $readableProperties) {
                    [void]$entries.Add([pscustomobject]@{
                        Root = $root
                        SourceNumber = $(if ($root -eq $LocalRegistryRoot) { 1 } else { 2 })
                        Path = $keyPath
                        Category = $category
                        CategoryNumber = $categoryNumber
                        Name = $property.Name
                        Data = [string]$property.Value
                    })
                }
            }
            catch {
                Write-Host ("  [WARN] Could not read {0}: {1}" -f $keyPath, $_.Exception.Message) -ForegroundColor Yellow
            }
        }
    }
    return $entries.ToArray()
}

function Show-ExclusionList {
    param($Snapshot)
    $count = 0
    $categoryMap = @(
        @{ Property = 'ExclusionPath';     Number = '01'; Label = 'PATH EXCLUSIONS' },
        @{ Property = 'ExclusionExtension';Number = '02'; Label = 'EXTENSION EXCLUSIONS' },
        @{ Property = 'ExclusionProcess';  Number = '03'; Label = 'PROCESS EXCLUSIONS' },
        @{ Property = 'ExclusionIpAddress';Number = '04'; Label = 'IP ADDRESS EXCLUSIONS' }
    )
    foreach ($category in $categoryMap) {
        $property = $Snapshot.PSObject.Properties[$category.Property]
        $values = @()
        if ($null -ne $property) {
            $values = @($property.Value | Where-Object { ![string]::IsNullOrWhiteSpace([string]$_) } | Sort-Object -Unique)
        }
        if ($values.Count -gt 0) {
            Write-Host ("  {0} | {1}:" -f $category.Number, $category.Label) -ForegroundColor Yellow
            $itemNumber = 0
            foreach ($value in $values) {
                $itemNumber++
                Write-Host ("    {0}.{1:000}  {2}" -f $category.Number, $itemNumber, $value) -ForegroundColor Gray
                $count++
            }
        }
    }
    if ($count -eq 0) {
        Write-Host '  No Defender preference exclusions were reported.' -ForegroundColor Green
    }
    return $count
}

function Save-ExclusionBackup {
    param($Snapshot, [object[]]$RegistryEntries)

    $documents = [Environment]::GetFolderPath('MyDocuments')
    if ([string]::IsNullOrWhiteSpace($documents)) {
        throw 'The Documents folder could not be located; no changes were made.'
    }

    $backupFolder = Join-Path $documents 'Rafi Tech Toolkit\Security Backups'
    New-Item -ItemType Directory -Path $backupFolder -Force | Out-Null
    $stamp = Get-Date -Format 'yyyyMMdd_HHmmss'
    $jsonPath = Join-Path $backupFolder ("Defender-Exclusions_{0}.json" -f $stamp)

    $backup = [pscustomobject]@{
        Created = (Get-Date).ToString('o')
        ComputerName = $env:COMPUTERNAME
        DefenderExclusions = $Snapshot
        RegistryExclusions = @($RegistryEntries)
        Note = 'Backup only. Registry exports, when available, are saved beside this file.'
    }
    $backup | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $jsonPath -Encoding UTF8

    foreach ($root in $RegistryRoots) {
        if (!(Test-Path -LiteralPath $root)) { continue }
        $nativePath = $root -replace '^HKLM:\\', 'HKLM\'
        $safeName = if ($root -eq $LocalRegistryRoot) { 'Local-Defender-Exclusions' } else { 'Policy-Defender-Exclusions' }
        $regPath = Join-Path $backupFolder ("{0}_{1}.reg" -f $safeName, $stamp)
        & "$env:WINDIR\System32\reg.exe" export $nativePath $regPath /y | Out-Null
        if ($LASTEXITCODE -ne 0) {
            Write-Host ("  [WARN] Registry export was unavailable for {0}; JSON backup is still saved." -f $root) -ForegroundColor Yellow
        }
    }

    Write-Host ("  [OK] Backup saved: {0}" -f $jsonPath) -ForegroundColor Green
}

function Remove-RegistryValues {
    param([object[]]$Entries, [string]$Description)

    $removed = 0
    foreach ($entry in @($Entries | Sort-Object SourceNumber, CategoryNumber, Name, Data)) {
        if (!(Test-Path -LiteralPath $entry.Path)) { continue }
        try {
            $current = Get-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -ErrorAction Stop
            if ($null -ne $current) {
                Remove-ItemProperty -LiteralPath $entry.Path -Name $entry.Name -Force -ErrorAction Stop
                Write-Host ("  [OK] Removed {0}: {1}" -f $Description, $entry.Name) -ForegroundColor Green
                $removed++
            }
        }
        catch {
            Write-Host ("  [WARN] Could not remove registry value {0} at {1}: {2}" -f $entry.Name, $entry.Path, $_.Exception.Message) -ForegroundColor Yellow
        }
    }
    return $removed
}

Write-Section '00' 'MICROSOFT DEFENDER EXCLUSION CLEANUP'
Write-Host 'This tool removes Microsoft Defender Antivirus exclusions so they are no longer skipped by Defender scans.' -ForegroundColor White
Write-Host 'It does not delete files, disable Defender, or guarantee that a device is malware-free.' -ForegroundColor Gray
Write-Host ''

if (!(Test-Administrator)) {
    Write-Host 'Administrator permission is required. Windows will ask for UAC approval.' -ForegroundColor Yellow
    try {
        $powerShellExe = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
        if ($env:PROCESSOR_ARCHITEW6432) {
            $powerShellExe = Join-Path $env:WINDIR 'Sysnative\WindowsPowerShell\v1.0\powershell.exe'
        }
        $quotedScript = '"' + $PSCommandPath + '"'
        $child = Start-Process -FilePath $powerShellExe -Verb RunAs -Wait -PassThru -ArgumentList @(
            '-NoProfile',
            '-ExecutionPolicy', 'Bypass',
            '-File', $quotedScript
        )
        if ($child.ExitCode -ne 0) {
            Write-Host ("  The elevated cleanup process returned exit code {0}." -f $child.ExitCode) -ForegroundColor Yellow
        }
    }
    catch {
        Write-Host ("  Elevation was cancelled or failed: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
    return
}

try {
    Import-Module Defender -ErrorAction Stop
    $computerStatus = Get-MpComputerStatus -ErrorAction Stop
    $initialSnapshot = Get-DefenderExclusions
}
catch {
    Write-Host ("  ERROR: Microsoft Defender cmdlets are unavailable or Defender could not be queried: {0}" -f $_.Exception.Message) -ForegroundColor Red
    Write-Host '  This option requires Microsoft Defender Antivirus to be installed and manageable on this PC.' -ForegroundColor Yellow
    return
}

$tamperProperty = $computerStatus.PSObject.Properties['IsTamperProtected']
if ($null -eq $tamperProperty) {
    Write-Host '  ERROR: Windows did not report Tamper Protection status. No changes were made.' -ForegroundColor Red
    return
}
if ([bool]$tamperProperty.Value) {
    Write-Host '  Tamper Protection is ON.' -ForegroundColor Yellow
    Write-Host '  Microsoft blocks changes to protected exclusions and registry settings while it is enabled.' -ForegroundColor White
    Write-Host '  This tool will not bypass or disable Tamper Protection.' -ForegroundColor Yellow
    Write-Host '  Review Virus & threat protection > Manage settings, or change the policy from the device-management source.' -ForegroundColor Gray
    try { Start-Process 'windowsdefender://threatsettings' } catch { }
    return
}

$registryEntries = @(Get-RegistryExclusions | Sort-Object SourceNumber, CategoryNumber, Name, Data)
Write-Host '  Current Defender preference exclusions:' -ForegroundColor White
$preferenceCount = Show-ExclusionList -Snapshot $initialSnapshot

Write-Host ''
Write-Host '  Registry exclusion values found:' -ForegroundColor White
if ($registryEntries.Count -eq 0) {
    Write-Host '  No readable values found under the standard Defender exclusion registry locations.' -ForegroundColor Green
}
else {
    $registryIndex = 0
    foreach ($entry in $registryEntries) {
        $registryIndex++
        $source = if ($entry.Root -eq $PolicyRegistryRoot) { 'Policy' } else { 'Local' }
        Write-Host ("  05.{0:000} [{1}] {2}\{3} = {4}" -f $registryIndex, $source, $entry.Category, $entry.Name, $entry.Data) -ForegroundColor Gray
    }
}

if (($preferenceCount + $registryEntries.Count) -eq 0) {
    Write-Host ''
    Write-Host '  No standard Defender exclusions were found. You can still run a full scan from Windows Security.' -ForegroundColor Green
}
else {
    Write-Host ''
    Write-Host '  WARNING: Removing exclusions may affect developer tools, virtual machines, games, or business software that rely on them.' -ForegroundColor Yellow
    Write-Host '  A backup will be saved before any changes.' -ForegroundColor Gray
    $confirm = (Read-Host '  Type REMOVE ALL to back up and remove the exclusions shown above').Trim()

    if ($confirm -cne 'REMOVE ALL') {
        Write-Host '  Cancelled. No changes were made.' -ForegroundColor Yellow
        return
    }

    try {
        Save-ExclusionBackup -Snapshot $initialSnapshot -RegistryEntries $registryEntries
    }
    catch {
        Write-Host ("  ERROR: Could not save a backup. No changes were made: {0}" -f $_.Exception.Message) -ForegroundColor Red
        return
    }

    $removeParameters = @{}
    foreach ($propertyName in $DefenderProperties) {
        $values = @($initialSnapshot.$propertyName)
        if ($values.Count -gt 0) {
            $removeParameters[$propertyName] = [string[]]$values
        }
    }

    if ($removeParameters.Count -gt 0) {
        try {
            Remove-MpPreference @removeParameters -ErrorAction Stop
            Write-Host '  [OK] Defender preference exclusions were submitted for removal.' -ForegroundColor Green
        }
        catch {
            Write-Host ("  [WARN] Defender refused one or more exclusions: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
            Write-Host '  No attempt will be made to bypass Defender protection.' -ForegroundColor Yellow
        }
    }

    $localEntries = @($registryEntries | Where-Object { $_.Root -eq $LocalRegistryRoot })
    if ($localEntries.Count -gt 0) {
        [void](Remove-RegistryValues -Entries $localEntries -Description 'local registry exclusion')
    }

    $policyEntries = @($registryEntries | Where-Object { $_.Root -eq $PolicyRegistryRoot })
    if ($policyEntries.Count -gt 0) {
        $domainJoined = $false
        try {
            $system = Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop
            $domainJoined = [bool]$system.PartOfDomain
        } catch { }

        if ($domainJoined) {
            Write-Host '  [WARN] This PC is domain-joined. Policy registry exclusions were left unchanged.' -ForegroundColor Yellow
            Write-Host "  Remove them from the organization's Group Policy or device-management source instead." -ForegroundColor Gray
        }
        else {
            Write-Host ''
            Write-Host '  Policy registry entries may be reapplied by Local Group Policy or work/school device management.' -ForegroundColor Yellow
            Write-Host '  Do not remove these on a work- or school-managed PC unless its administrator approves.' -ForegroundColor Yellow
            $policyConfirm = (Read-Host '  Type REMOVE POLICY to remove the policy registry values shown above').Trim()
            if ($policyConfirm -ceq 'REMOVE POLICY') {
                [void](Remove-RegistryValues -Entries $policyEntries -Description 'policy registry exclusion')
            }
            else {
                Write-Host '  Policy registry values were left unchanged.' -ForegroundColor Gray
            }
        }
    }
}

Write-Section '90' 'VERIFICATION'
try {
    $finalSnapshot = Get-DefenderExclusions
    $finalRegistry = @(Get-RegistryExclusions)
    $remaining = Show-ExclusionList -Snapshot $finalSnapshot
    if ($remaining -eq 0) {
        Write-Host '  [OK] No Defender preference exclusions are currently reported.' -ForegroundColor Green
    }
    else {
        Write-Host '  [WARN] Some preference exclusions remain. They may be protected or policy-managed.' -ForegroundColor Yellow
    }

    if ($finalRegistry.Count -gt 0) {
        Write-Host ("  [WARN] {0} standard registry exclusion values remain." -f $finalRegistry.Count) -ForegroundColor Yellow
    }
    else {
        Write-Host '  [OK] No standard registry exclusion values remain in the checked locations.' -ForegroundColor Green
    }
}
catch {
    Write-Host ("  [WARN] Could not verify the final state: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
}

Write-Host ''
Write-Host 'Removing exclusions does not itself find or remove malware.' -ForegroundColor Gray
$startScan = (Read-Host 'Start a Microsoft Defender Full Scan now? (Y/N)').Trim()
if ($startScan -match '^(?i)y(es)?$') {
    try {
        Write-Host '  Updating Microsoft Defender security intelligence...' -ForegroundColor Yellow
        try { Update-MpSignature -ErrorAction Stop } catch {
            Write-Host ("  [WARN] Signature update failed: {0}" -f $_.Exception.Message) -ForegroundColor Yellow
        }
        Write-Host '  Starting Full Scan. Windows Security will show scan progress.' -ForegroundColor Cyan
        Start-MpScan -ScanType FullScan -ErrorAction Stop
        Write-Host '  [OK] Full Scan request submitted.' -ForegroundColor Green
    }
    catch {
        Write-Host ("  ERROR: Could not start the Full Scan: {0}" -f $_.Exception.Message) -ForegroundColor Red
    }
}
else {
    Write-Host '  Full Scan not started. You can start it later from Windows Security.' -ForegroundColor Gray
}

Write-Host ''
Write-Host '  Cleanup process finished. Check Windows Security for the final protection status.' -ForegroundColor Cyan
