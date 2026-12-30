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
                "--build-number=$BuildNumber" "--dart-define=STARRY_PUBLIC_BUILD=$BuildNumber" `
                "--dart-define=API_BASE_URL=$origin" "--dart-define=API_PREFIX=$prefix" 2>&1 |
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
    $sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { $env:ANDROID_SDK_ROOT }
    if (!$sdk) { throw 'Set ANDROID_HOME to the Android SDK directory.' }
    $signer = Get-ChildItem "$sdk/build-tools/*/apksigner.bat" -File |
        Where-Object { $_.Directory.Name -match '^\d+\.\d+\.\d+$' } |
        Sort-Object { [version]$_.Directory.Name } -Descending | Select-Object -First 1
    if (!$signer) { throw 'Install Android SDK Build Tools with apksigner.' }
    $certs = & $signer.FullName verify --print-certs $apk
    if ($LASTEXITCODE -ne 0) { throw 'APK signature verification failed.' }
    $expected = '42FF2B1C50F0C9693C52D9172299D061980266401DD22F10CAC6C7CD6DFF8124'
    $digests = @($certs -match '^Signer #\d+ certificate SHA-256 digest:')
    if ($digests.Count -ne 1 -or $digests[0] -ne "Signer #1 certificate SHA-256 digest: $expected") {
        throw 'Unexpected APK signing certificate.'
    }
    Write-Output "Verified Starry release certificate $expected"
    $health = Invoke-RestMethod -Uri "$origin$prefix/health" -TimeoutSec 12
    if ($health.data.status -ne 'ok') { throw 'Public API health check failed.' }
    Write-Output "Verified $origin$prefix in $apk"
} finally {
    Pop-Location
}
