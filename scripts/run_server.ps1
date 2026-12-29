$ErrorActionPreference = "Stop"
$serverRoot = Join-Path $PSScriptRoot "../apps/server"

Push-Location $serverRoot
try {
    uv sync --extra dev
    uv run python -m starry
}
finally {
    Pop-Location
}
