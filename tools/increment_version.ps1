$ErrorActionPreference = "Stop"

$pubspecPath = "pubspec.yaml"
if (-not (Test-Path $pubspecPath)) {
    Write-Host "Error: pubspec.yaml not found in current directory"
    exit 1
}

$lines = Get-Content $pubspecPath
$updated = $false
$currentVersion = ""
$newVersion = ""

for ($i = 0; $i -lt $lines.Length; $i++) {
    if ($lines[$i] -notmatch "^version:\s*(.+)$") {
        continue
    }

    $currentVersion = $Matches[1].Trim()
    $parts = $currentVersion.Split("+")
    if ($parts.Length -ne 2) {
        Write-Host "Error: Invalid version format. Expected: MAJOR.MINOR.PATCH+BUILD"
        exit 1
    }

    $versionName = $parts[0]
    $buildNumber = 0
    if (-not [int]::TryParse($parts[1], [ref]$buildNumber)) {
        Write-Host "Error: Invalid build number"
        exit 1
    }

    $segments = $versionName.Split(".")
    if ($segments.Length -ne 3) {
        Write-Host "Error: Version name must be MAJOR.MINOR.PATCH"
        exit 1
    }

    $patch = 0
    if (-not [int]::TryParse($segments[2], [ref]$patch)) {
        Write-Host "Error: Invalid patch version segment"
        exit 1
    }

    $newVersionName = "$($segments[0]).$($segments[1]).$($patch + 1)"
    $newVersion = "$newVersionName+$($buildNumber + 1)"
    $lines[$i] = "version: $newVersion"
    $updated = $true
    break
}

if (-not $updated) {
    Write-Host "Error: version line not found in pubspec.yaml"
    exit 1
}

Set-Content -Path $pubspecPath -Value $lines -Encoding UTF8
Write-Host "Version incremented successfully!"
Write-Host "   Old: $currentVersion"
Write-Host "   New: $newVersion"
Write-Host ""
Write-Host "Ready to build release"
