# One-time setup helper for the Rafi Tech Toolkit short URL.
# v.gd custom aliases are permanent; this attempts the chosen five-character alias.
$target = 'https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1'
$slug = 'rafi7'
$query = 'format=simple&url=' + [Uri]::EscapeDataString($target) + '&shorturl=' + $slug
try {
    $result = (Invoke-RestMethod -Uri ('https://v.gd/create.php?' + $query) -TimeoutSec 30).ToString().Trim()
}
catch {
    throw ("Could not contact v.gd: {0}" -f $_.Exception.Message)
}
if ($result -match '^https://v\.gd/rafi7$') {
    Write-Host ''
    Write-Host ('Short URL created: ' + $result) -ForegroundColor Green
    Write-Host 'PowerShell: irm v.gd/rafi7 | iex' -ForegroundColor Cyan
    Write-Host 'CMD: powershell -NoProfile -ExecutionPolicy Bypass -Command "irm v.gd/rafi7 | iex"' -ForegroundColor Cyan
    Write-Host 'Keep this URL: custom aliases are permanent.' -ForegroundColor Yellow
}
else {
    throw ("v.gd did not create the requested alias. Response: {0}" -f $result)
}
