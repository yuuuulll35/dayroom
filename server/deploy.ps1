$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Push-Location $root
try {
  flutter build web --release --no-wasm-dry-run
  if ($LASTEXITCODE -ne 0) { throw 'web build failed' }
  Remove-Item build\web\flutter_service_worker.js -ErrorAction SilentlyContinue
  Set-Location server
  npx wrangler deploy
  if ($LASTEXITCODE -ne 0) { throw 'deploy failed' }
} finally {
  Pop-Location
}
