param(
    [Parameter(Mandatory)][ValidateRange(1, 999)] [int]$BuildNumber,
    [switch]$VerifyOnly
)
$ErrorActionPreference = 'Stop'
$origin = 'https://agentchat.cloud'
$prefix = '/starry/api/v1'
Push-Location (Join-Path $PSScriptRoot '../apps/mobile')
try {
    if (!$VerifyOnly) {
        $flutter = (Get-Command flutter -CommandType Application | Select-Object -First 1).Source
        # Flutter writes mirror notices to stderr even on successful builds.
        try {
            $ErrorActionPreference = 'Continue'
            & $flutter build apk --release --split-per-abi --target-platform android-arm64 `
                "--build-number=$BuildNumber" "--dart-define=API_BASE_URL=$origin" "--dart-define=API_PREFIX=$prefix" 2>&1 |
                ForEach-Object { $_.ToString() }
            $buildExit = $LASTEXITCODE
        } finally {
            $ErrorActionPreference = 'Stop'
        }
        if ($buildExit -ne 0) { throw 'Flutter build failed.' }
    }
    $apk = 'build/app/outputs/flutter-apk/app-arm64-v8a-release.apk'
    $meta = Get-Content -Raw 'build/app/outputs/apk/release/output-metadata.json' | ConvertFrom-Json
    $arm64 = $meta.elements | Where-Object { $_.outputFile -eq (Split-Path $apk -Leaf) }
    if ($meta.applicationId -ne 'cloud.agentchat.starry' -or $arm64.versionCode -ne (2000 + $BuildNumber)) {
        throw 'Unexpected application ID or ARM64 version code.'
    }
    @'
from sys import argv
from zipfile import ZipFile
with ZipFile(argv[1]) as package:
    app = package.read('lib/arm64-v8a/libapp.so')
    if any(value.encode() not in app for value in argv[2:]):
        raise SystemExit('Public API origin or prefix missing from APK')
'@ | python - $apk $origin $prefix
    if ($LASTEXITCODE -ne 0) { throw 'APK verification failed.' }
    $health = Invoke-RestMethod -Uri "$origin$prefix/health" -TimeoutSec 12
    if ($health.data.status -ne 'ok') { throw 'Public API health check failed.' }
    Write-Output "Verified $origin$prefix in $apk"
} finally {
    Pop-Location
}
