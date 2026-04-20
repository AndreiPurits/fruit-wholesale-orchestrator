# reset-local.ps1 — full local teardown (Windows)
# WARNING: destroys all Docker volumes (postgres data, minio data, n8n state)
# Run from repo root: .\scripts\reset-local.ps1

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

Write-Host "WARNING: This will destroy all local data (postgres, minio, n8n)." -ForegroundColor Red
Write-Host "Type YES to confirm: " -NoNewline -ForegroundColor Yellow
$confirm = Read-Host
if ($confirm -ne 'YES') {
    Write-Host "Aborted." -ForegroundColor Cyan
    exit 0
}

Write-Host "[reset] Stopping and removing all containers + volumes..." -ForegroundColor Green
docker compose down -v --remove-orphans
if ($LASTEXITCODE -ne 0) {
    Write-Host "[reset] docker compose down failed (containers may not have been running)." -ForegroundColor Yellow
}

Write-Host "[reset] Done. Run .\scripts\bootstrap.ps1 to start fresh." -ForegroundColor Green
