# Create the permanent short address for this toolkit.
# Run once after publishing; custom is.gd aliases cannot be edited later.
$target = 'https://raw.githubusercontent.com/alamarrafi-pixel/rafi-tech-toolkit/main/Launch.ps1'
$slug = (Read-Host 'Preferred short name (5-30 chars; e.g. rafi7; blank = random)').Trim()
if ($slug -and ($slug.Length -lt 5 -or $slug.Length -gt 30 -or $slug -notmatch '^[A-Za-z0-9_]+$')) {
    throw 'Custom name must be 5-30 letters, numbers, or underscores.'
}
$query = 'format=simple&url=' + [Uri]::EscapeDataString($target)
if ($slug) { $query += '&shorturl=' + [Uri]::EscapeDataString($slug) }
$result = (Invoke-RestMethod -Uri ('https://is.gd/create.php?' + $query) -TimeoutSec 30).ToString().Trim()
if ($result -match '^https://is\.gd/[A-Za-z0-9_]+$') {
    Write-Host ''
    Write-Host ('Short URL: ' + $result) -ForegroundColor Green
    Write-Host ('PowerShell: irm ' + $result + ' | iex') -ForegroundColor Cyan
    Write-Host ('CMD: powershell -NoProfile -ExecutionPolicy Bypass -Command "irm ' + $result + ' | iex"') -ForegroundColor Cyan
    Write-Host 'Save this URL; the alias cannot be changed later.' -ForegroundColor Yellow
} else { throw ('is.gd creation failed: ' + $result) }
