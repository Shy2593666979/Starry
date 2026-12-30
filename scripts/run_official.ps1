$ErrorActionPreference = 'Stop'
$server = Join-Path $PSScriptRoot '../apps/server'
Push-Location $server
try {
    $python = Join-Path $server '.venv/Scripts/python.exe'
    if (-not (Test-Path -LiteralPath $python)) {
        uv sync --extra dev
        if ($LASTEXITCODE) { throw 'Cannot install Starry dependencies.' }
    }
    Write-Host 'Open http://127.0.0.1:8796/v2.html after startup. Ctrl+C to stop.'
    & $python -m uvicorn starry.official:app --host 127.0.0.1 --port 8796 --no-access-log
    if ($LASTEXITCODE) { throw 'Starry website stopped unexpectedly.' }
} finally {
    Pop-Location
}
