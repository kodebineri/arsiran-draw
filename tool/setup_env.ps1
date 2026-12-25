$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$envFile = Join-Path $repoRoot '.env'
$exampleFile = Join-Path $repoRoot '.env.example'

if (-not (Test-Path -LiteralPath $exampleFile)) {
    throw "Missing $exampleFile"
}
if (Test-Path -LiteralPath $envFile) {
    Write-Host '.env already exists; leaving it unchanged.'
    exit 0
}
Copy-Item -LiteralPath $exampleFile -Destination $envFile
Write-Host 'Created .env from .env.example. Fill in your RevenueCat and Google Drive client IDs.'
