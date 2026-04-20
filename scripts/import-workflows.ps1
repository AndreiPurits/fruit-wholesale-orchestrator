# import-workflows.ps1 — import all workflow JSON files from repo into n8n (Windows)
# Run from repo root: .\scripts\import-workflows.ps1

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$RepoRoot = Split-Path -Parent $PSScriptRoot
Set-Location $RepoRoot

# Load .env
if (Test-Path ".env") {
    Get-Content ".env" | ForEach-Object {
        if ($_ -match '^\s*([^#][^=]+)=(.*)$') {
            [System.Environment]::SetEnvironmentVariable($Matches[1].Trim(), $Matches[2].Trim(), 'Process')
        }
    }
}

$N8N_URL  = "http://localhost:5678"
$N8N_USER = [System.Environment]::GetEnvironmentVariable('N8N_BASIC_AUTH_USER',     'Process')
$N8N_PASS = [System.Environment]::GetEnvironmentVariable('N8N_BASIC_AUTH_PASSWORD', 'Process')
$Cred     = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("${N8N_USER}:${N8N_PASS}"))
$Headers  = @{ Authorization = "Basic $Cred"; "Content-Type" = "application/json" }

$created = 0; $updated = 0; $failed = 0

Get-ChildItem -Path "workflows" -Recurse -Filter "*.json" | ForEach-Object {
    $file = $_.FullName
    try {
        $wf   = Get-Content $file -Raw | ConvertFrom-Json
        $name = $wf.name
        if (-not $name) { Write-Host "SKIP (no name): $file" -ForegroundColor Yellow; return }

        # Check if workflow already exists
        $list = Invoke-RestMethod -Uri "$N8N_URL/api/v1/workflows?name=$([uri]::EscapeDataString($name))" `
            -Headers $Headers -Method Get -ErrorAction SilentlyContinue
        $existing = $list.data | Where-Object { $_.name -eq $name } | Select-Object -First 1

        $body = $wf | ConvertTo-Json -Depth 20
        if ($existing) {
            Invoke-RestMethod -Uri "$N8N_URL/api/v1/workflows/$($existing.id)" `
                -Headers $Headers -Method Put -Body $body | Out-Null
            Write-Host "UPDATED: $name" -ForegroundColor Cyan
            $updated++
        } else {
            Invoke-RestMethod -Uri "$N8N_URL/api/v1/workflows" `
                -Headers $Headers -Method Post -Body $body | Out-Null
            Write-Host "CREATED: $name" -ForegroundColor Green
            $created++
        }
    } catch {
        Write-Host "FAILED:  $file — $($_.Exception.Message)" -ForegroundColor Red
        $failed++
    }
}

Write-Host ""
Write-Host "Import complete — created: $created  updated: $updated  failed: $failed"
if ($failed -gt 0) { exit 1 }
