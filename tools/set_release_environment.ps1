$ErrorActionPreference = 'Stop'

$envPath = Join-Path (Get-Location) '.env'

if (-not (Test-Path -LiteralPath $envPath)) {
    Write-Error '.env file not found. Create it before building a Google Play App Bundle.'
}

$lines = Get-Content -LiteralPath $envPath
$foundEnvironment = $false

$updatedLines = foreach ($line in $lines) {
    if ($line -match '^\s*ENVIRONMENT\s*=') {
        $foundEnvironment = $true
        'ENVIRONMENT=production'
    } else {
        $line
    }
}

if (-not $foundEnvironment) {
    $updatedLines += 'ENVIRONMENT=production'
}

Set-Content -LiteralPath $envPath -Value $updatedLines -Encoding UTF8
Write-Host '.env ENVIRONMENT=production'
