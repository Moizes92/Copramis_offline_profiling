param(
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$FlutterArgs
)

# Flutter plugins and the Android project must be on the same Windows drive.
$env:PUB_CACHE = Join-Path (Split-Path $PSScriptRoot -Parent) '.pub-cache'

# AGP 9.3's release lint requires Java 21. Keep this project-specific so other
# Flutter projects can continue using their configured JDK.
$jdkCandidates = @($env:COPRA_JAVA_HOME, $env:JAVA_HOME)
$jdkRoots = @(
    (Join-Path $env:USERPROFILE 'develop\java'),
    (Join-Path $env:ProgramFiles 'Eclipse Adoptium')
)
foreach ($root in $jdkRoots) {
    if (Test-Path -LiteralPath $root) {
        $jdkCandidates += @(Get-ChildItem -LiteralPath $root -Directory -Filter 'jdk-21*' | Sort-Object Name -Descending | ForEach-Object { $_.FullName })
    }
}
$jdk21 = $jdkCandidates | Where-Object {
    $_ -and (Test-Path -LiteralPath (Join-Path $_ 'bin\javac.exe')) -and
    (Test-Path -LiteralPath (Join-Path $_ 'release')) -and
    (Select-String -LiteralPath (Join-Path $_ 'release') -Pattern '^JAVA_VERSION="21[.\"]' -Quiet)
} | Select-Object -First 1
if (-not $jdk21) {
    Write-Error 'JDK 21 is required for Android release builds. Install it or set COPRA_JAVA_HOME to its directory.'
    exit 1
}
$env:GRADLE_OPTS = "$env:GRADLE_OPTS -Dorg.gradle.java.home=`"$jdk21`""
& flutter @FlutterArgs
exit $LASTEXITCODE
