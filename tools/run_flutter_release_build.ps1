param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

# Flutter plugins and the Android project must be on the same Windows drive.
$env:PUB_CACHE = Join-Path (Split-Path $PSScriptRoot -Parent) '.pub-cache'
& flutter @FlutterArgs
exit $LASTEXITCODE
