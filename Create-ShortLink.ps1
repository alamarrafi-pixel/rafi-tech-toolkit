# One-time setup helper for the Rafi Tech Toolkit short URL.
# The first available five-character alias is created and returned.
# Custom v.gd aliases are permanent and cannot be edited later.
$target = 'https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1'
$candidates = @('rafi7', 'rftk7', 'rafi8', 'rtk77')
$created = $null
$lastError = $null

foreach ($slug in $candidates) {
    $query = 'format=simple&url=' + [Uri]::EscapeDataString($target) + '&shorturl=' + $slug
    try {
        $response = (Invoke-RestMethod -Uri ('https://v.gd/create.php?' + $query) -TimeoutSec 30).ToString().Trim()
        if ($response -match ('^https://v\.gd/' + [Regex]::Escape($slug) + '$')) {
            $created = $response
            break
        }
        $lastError = $response
        Write-Host ("  Alias '{0}' is unavailable or rejected; trying the next name." -f $slug) -ForegroundColor Yellow
    }
    catch {
        $lastError = $_.Exception.Message
        Write-Host ("  Short-link request failed for '{0}': {1}" -f $slug, $lastError) -ForegroundColor Yellow
    }
}

if (!$created) {
    throw ("No alias could be created. Last response: {0}" -f $lastError)
}

Write-Host ''
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host '          RAFI TECH TOOLKIT - SHORT LINK CREATED' -ForegroundColor White
Write-Host '============================================================' -ForegroundColor Cyan
Write-Host ("  {0}" -f $created) -ForegroundColor Green
Write-Host ''
Write-Host ("  PowerShell: irm {0} | iex" -f $created) -ForegroundColor Cyan
Write-Host ('  CMD: powershell -NoProfile -ExecutionPolicy Bypass -Command "irm ' + $created + ' | iex"') -ForegroundColor Cyan
Write-Host ''
Write-Host 'Save this address. Custom short links are permanent.' -ForegroundColor Yellow
