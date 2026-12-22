# Hardware Test Bench - Windows 10/11
$ErrorActionPreference = 'Continue'
$urls = @(
 'https://www.eizo.be/monitor-test/',
 'https://en.key-test.ru/',
 'https://www.onlinemictest.com/touch-screen-test/',
 'https://www.youtube.com/watch?v=6TWJaFD6R2s&pp=ygUUaGVhZHBob25lIGxlZnQgcmlnaHQ%3D'
)
Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '                 HARDWARE TEST BENCH' -ForegroundColor White
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host 'Preparing Windows diagnostic settings...' -ForegroundColor Yellow
try {
 $guid='{20D04FE0-3AEA-1069-A2D8-08002B30309D}'
 $paths=@('HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel','HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\ClassicStartMenu')
 foreach($path in $paths){New-Item -Path $path -Force|Out-Null;New-ItemProperty -Path $path -Name $guid -PropertyType DWord -Value 0 -Force|Out-Null}
 Write-Host '[OK] Enabled This PC desktop icon.' -ForegroundColor Green
} catch {Write-Host "[WARNING] This PC icon: $($_.Exception.Message)" -ForegroundColor Yellow}
try {
 if(Get-Command Set-WinHomeLocation -ErrorAction SilentlyContinue){Set-WinHomeLocation -GeoId 23 -ErrorAction Stop;Write-Host '[OK] Region set to Bangladesh.' -ForegroundColor Green}
} catch {Write-Host "[WARNING] Region setting: $($_.Exception.Message)" -ForegroundColor Yellow}
Write-Host ''
Write-Host 'Optional system-wide settings (administrator approval required):' -ForegroundColor Yellow
Write-Host ' - Bangladesh time zone and Windows Time service synchronization'
Write-Host ' - Edge first-run policy and optional Windows Update content policy'
$answer=(Read-Host 'Apply these settings now? (Y/N)').Trim()
if($answer -match '^(?i)y(es)?$'){
 $adminScript=@'
$ErrorActionPreference='Continue'
try{Set-TimeZone -Id 'Bangladesh Standard Time' -ErrorAction Stop;Write-Output 'Time zone set.'}catch{Write-Output ('Time zone failed: '+$_.Exception.Message)}
try{Set-Service -Name W32Time -StartupType Automatic -ErrorAction Stop;Start-Service -Name W32Time -ErrorAction Stop;w32tm.exe /resync /force;Write-Output 'Time service enabled and sync requested.'}catch{Write-Output ('Time service failed: '+$_.Exception.Message)}
try{New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Force|Out-Null;New-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name HideFirstRunExperience -PropertyType DWord -Value 1 -Force|Out-Null;New-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' -Name SyncDisabled -PropertyType DWord -Value 1 -Force|Out-Null;Write-Output 'Edge first-run policy applied; sync disabled by policy.'}catch{Write-Output ('Edge policy failed: '+$_.Exception.Message)}
try{New-Item 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Force|Out-Null;New-ItemProperty 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate' -Name AllowOptionalContent -PropertyType DWord -Value 1 -Force|Out-Null;Write-Output 'Windows Update optional-content policy enabled.'}catch{Write-Output ('Windows Update policy failed: '+$_.Exception.Message)}
'@
 $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($adminScript))
 $ps=Join-Path $env:windir 'System32\WindowsPowerShell\v1.0\powershell.exe'
 try{$p=Start-Process -FilePath $ps -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-EncodedCommand',$encoded) -Verb RunAs -Wait -PassThru;if($p.ExitCode -eq 0){Write-Host '[OK] Administrator setup finished.' -ForegroundColor Green}else{Write-Host "[WARNING] Setup process returned $($p.ExitCode)." -ForegroundColor Yellow}}catch{Write-Host "[WARNING] Admin setup cancelled or failed: $($_.Exception.Message)" -ForegroundColor Yellow}
}else{Write-Host 'Skipped machine-wide setup. Test pages will still open.' -ForegroundColor DarkYellow}
$pf86=[Environment]::GetEnvironmentVariable('ProgramFiles(x86)')
$edgeCandidates=@((Join-Path $pf86 'Microsoft\Edge\Application\msedge.exe'),(Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe'),(Join-Path $env:LOCALAPPDATA 'Microsoft\Edge\Application\msedge.exe'))|Where-Object{$_ -and (Test-Path -LiteralPath $_)}
$edge=$edgeCandidates|Select-Object -First 1
if($edge){$profile=Join-Path $env:LOCALAPPDATA 'BenchDiagLauncher\EdgeProfile';New-Item -ItemType Directory -Path $profile -Force|Out-Null;$args=@('--no-first-run','--no-default-browser-check','--new-window',("--user-data-dir="+$profile))+$urls;Start-Process -FilePath $edge -ArgumentList $args;Write-Host '[OK] Opened four test pages in Edge.' -ForegroundColor Green}
else{Write-Host '[WARNING] Edge not found; opening pages in default browser.' -ForegroundColor Yellow;foreach($url in $urls){Start-Process $url}}
Write-Host ''
Write-Host 'Test pages opened. Keep this window open while testing.' -ForegroundColor Cyan
