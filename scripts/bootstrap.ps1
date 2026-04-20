# bootstrap.ps1 — first-time setup for fruit-wholesale-orchestrator (Windows)
# Requires: Docker Desktop with compose v2, PowerShell 5.1+ or pwsh 7+
# Run from repo root: .\scripts\bootstrap.ps1

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

function Info  { param($msg) Write-Host "[bootstrap] $msg" -ForegroundColor Green }
function Warn  { param($msg) Write-Host "[bootstrap] $msg" -ForegroundColor Yellow }
function Error { param($msg) Write-Host "[bootstrap] $msg" -ForegroundColor Red; exit 1 }

# ── Dependency checks ─────────────────────────────────────────────
if (-not (Get-Command docker -ErrorAction SilentlyContinue)) {
    Error "docker not found. Install Docker Desktop for Windows."
}
docker compose version 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
    Error "docker compose v2 not found. Update Docker Desktop."
}

# ── .env ─────────────────────────────────────────────────────────
if (-not (Test-Path ".env")) {
    Warn ".env not found — copying from .env.example"
    Copy-Item ".env.example" ".env"
    Warn "Edit .env before running in production (especially secrets and Telegram tokens)."
} else {
    Info ".env already exists — skipping copy."
}

# Load .env into current session
Get-Content ".env" | ForEach-Object {
    if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
        $name  = $Matches[1].Trim()
        $value = $Matches[2].Trim()
        [System.Environment]::SetEnvironmentVariable($name, $value, 'Process')
    }
}

# ── Build mock services ───────────────────────────────────────────
Info "Building mock service images..."
docker compose build --parallel mock-1c mock-ai-extraction mock-zebra
if ($LASTEXITCODE -ne 0) { Error "Failed to build mock services." }

# ── Start infrastructure ──────────────────────────────────────────
Info "Starting postgres and minio..."
docker compose up -d postgres minio
if ($LASTEXITCODE -ne 0) { Error "Failed to start postgres/minio." }

# ── Wait for postgres ─────────────────────────────────────────────
Info "Waiting for PostgreSQL to be ready..."
$pgUser = [System.Environment]::GetEnvironmentVariable('POSTGRES_USER', 'Process')
$pgDb   = [System.Environment]::GetEnvironmentVariable('POSTGRES_DB',   'Process')
$maxWait = 60
$waited  = 0
do {
    Start-Sleep -Seconds 1
    $waited++
    $result = docker compose exec -T postgres pg_isready -U $pgUser -d $pgDb 2>&1
} while ($LASTEXITCODE -ne 0 -and $waited -lt $maxWait)
if ($LASTEXITCODE -ne 0) { Error "PostgreSQL did not become ready in time." }
Info "PostgreSQL is ready."

# ── Run database migrations ───────────────────────────────────────
Info "Running database migrations..."
Get-ChildItem "database\migrations\*.sql" | Sort-Object Name | ForEach-Object {
    Info "  → $($_.Name)"
    Get-Content $_.FullName | docker compose exec -T postgres psql `
        -U $pgUser `
        -d postgres `
        -v ON_ERROR_STOP=1
    if ($LASTEXITCODE -ne 0) { Error "Migration failed: $($_.Name)" }
}
Info "Migrations complete."

# ── Optionally seed test data ─────────────────────────────────────
$seedData = [System.Environment]::GetEnvironmentVariable('SEED_TEST_DATA', 'Process')
if ($seedData -eq 'true') {
    Info "Seeding test data..."
    Get-Content "database\seeds\test_case_order.sql" | docker compose exec -T postgres psql `
        -U $pgUser `
        -d postgres `
        -v ON_ERROR_STOP=1
    if ($LASTEXITCODE -ne 0) { Error "Seed failed." }
    Info "Test data seeded."
}

# ── Wait for MinIO ────────────────────────────────────────────────
Info "Waiting for MinIO..."
$waited = 0
do {
    Start-Sleep -Seconds 1
    $waited++
    docker compose exec -T minio mc ready local 2>&1 | Out-Null
} while ($LASTEXITCODE -ne 0 -and $waited -lt 60)

Info "Initialising MinIO bucket..."
docker compose run --rm minio-init
if ($LASTEXITCODE -ne 0) { Error "MinIO init failed." }
Info "MinIO ready."

# ── Start all services ────────────────────────────────────────────
Info "Starting all services..."
docker compose up -d
if ($LASTEXITCODE -ne 0) { Error "Failed to start all services." }

# ── Wait for n8n ──────────────────────────────────────────────────
Info "Waiting for n8n to be healthy..."
$n8nUser = [System.Environment]::GetEnvironmentVariable('N8N_BASIC_AUTH_USER',     'Process')
$n8nPass = [System.Environment]::GetEnvironmentVariable('N8N_BASIC_AUTH_PASSWORD', 'Process')
$retries = 30
do {
    Start-Sleep -Seconds 3
    $retries--
    try {
        $resp = Invoke-WebRequest -Uri "http://localhost:5678/healthz" `
            -Credential (New-Object System.Management.Automation.PSCredential($n8nUser, (ConvertTo-SecureString $n8nPass -AsPlainText -Force))) `
            -UseBasicParsing -ErrorAction SilentlyContinue
        $healthy = $resp.StatusCode -eq 200
    } catch { $healthy = $false }
} while (-not $healthy -and $retries -gt 0)
if (-not $healthy) { Error "n8n did not become healthy in time." }
Info "n8n is ready."

# ── Import workflows ──────────────────────────────────────────────
Info "Importing n8n workflows..."
& "$PSScriptRoot\import-workflows.ps1"
if ($LASTEXITCODE -ne 0) { Error "Workflow import failed." }

# ── Done ──────────────────────────────────────────────────────────
Write-Host ""
Write-Host "╔══════════════════════════════════════════════════╗" -ForegroundColor Green
Write-Host "║  Bootstrap complete                              ║" -ForegroundColor Green
Write-Host "╠══════════════════════════════════════════════════╣" -ForegroundColor Green
Write-Host "║  n8n UI:        http://localhost:5678            ║" -ForegroundColor Green
Write-Host "║  MinIO Console: http://localhost:9001            ║" -ForegroundColor Green
Write-Host "║  mock-1c:       http://localhost:3001            ║" -ForegroundColor Green
Write-Host "║  mock-ai:       http://localhost:3002            ║" -ForegroundColor Green
Write-Host "║  mock-zebra:    http://localhost:3003            ║" -ForegroundColor Green
Write-Host "╚══════════════════════════════════════════════════╝" -ForegroundColor Green
