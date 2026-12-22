# Run this locally after publishing the repository and editing Launch.ps1.
$owner = (Read-Host 'GitHub username').Trim()
$repo  = 'rafi-tech-toolkit'
if ([string]::IsNullOrWhiteSpace($owner) -or $owner -eq 'YOUR_GITHUB_USERNAME') {
    throw 'Enter your real GitHub username.'
}

$target = "https://raw.githubusercontent.com/$owner/$repo/main/Launch.ps1"
$slug = (Read-Host 'Preferred is.gd name (5-30 letters/numbers/underscore; blank = random)').Trim()
if ($slug -and ($slug.Length -lt 5 -or $slug.Length -gt 30 -or $slug -notmatch '^[A-Za-z0-9_]+$')) {
    throw 'The custom name must be 5-30 characters and contain only letters, numbers, or underscore.'
}

$query = 'format=simple&url=' + [Uri]::EscapeDataString($target)
if ($slug) { $query += '&shorturl=' + [Uri]::EscapeDataString($slug) }
$api = 'https://is.gd/create.php?' + $query
$result = (Invoke-RestMethod -Uri $api -Method Get -TimeoutSec 30).ToString().Trim()

if ($result -match '^https://is\.gd/[A-Za-z0-9_]+$') {
    Write-Host ''
    Write-Host 'Your short launcher URL:' -ForegroundColor Green
    Write-Host $result -ForegroundColor Cyan
    Write-Host ''
    Write-Host 'PowerShell command:' -ForegroundColor Yellow
    Write-Host "irm $result | iex"
    Write-Host ''
    Write-Host 'Save this URL. is.gd links cannot be edited or redirected later.' -ForegroundColor Yellow
} else {
    throw "is.gd did not create the link: $result"
}
