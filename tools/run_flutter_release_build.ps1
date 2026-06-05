param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

$skipKgpWarningBlock = $false

& flutter @FlutterArgs 2>&1 | ForEach-Object {
    $line = $_.ToString()

    if ($line -like 'WARNING: Your app uses the following plugins that apply Kotlin Gradle Plugin (KGP):*') {
        $skipKgpWarningBlock = $true
        return
    }

    if ($skipKgpWarningBlock) {
        if ($line -like 'Running Gradle task *' -or $line -like 'Font asset "*') {
            $skipKgpWarningBlock = $false
        } else {
            return
        }
    }

    if ($line -like 'Font asset "* was tree-shaken,*') {
        return
    }

    Write-Host $line
}

exit $LASTEXITCODE
