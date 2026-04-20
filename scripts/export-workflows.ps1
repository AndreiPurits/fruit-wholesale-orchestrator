# export-workflows.ps1 — export n8n workflows back to repo JSON files (Windows)
# Run from repo root: .\scripts\export-workflows.ps1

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
$Headers  = @{ Authorization = "Basic $Cred" }

# Mapping: workflow name → repo path
$WorkflowPaths = @{
  "wf_master_order"              = "workflows\master\wf_master_order.json"
  "wf_master_docs"               = "workflows\master\wf_master_docs.json"
  "wf_edi_order_intake"          = "workflows\order\wf_edi_order_intake.json"
  "wf_signature_confirmation"    = "workflows\order\wf_signature_confirmation.json"
  "wf_order_details_processing"  = "workflows\order\wf_order_details_processing.json"
  "wf_warehouse_notice"          = "workflows\order\wf_warehouse_notice.json"
  "wf_manual_driver_input"       = "workflows\order\wf_manual_driver_input.json"
  "wf_manual_pallet_input"       = "workflows\order\wf_manual_pallet_input.json"
  "wf_1c_preparation"            = "workflows\order\wf_1c_preparation.json"
  "wf_completeness_check"        = "workflows\order\wf_completeness_check.json"
  "wf_gsheet_registry_update"    = "workflows\order\wf_gsheet_registry_update.json"
  "wf_mandatory_doc_check"       = "workflows\order\wf_mandatory_doc_check.json"
  "wf_product_docs_ingest"       = "workflows\docs\wf_product_docs_ingest.json"
  "wf_entity_extraction"         = "workflows\docs\wf_entity_extraction.json"
  "wf_doc_expiry_monitor"        = "workflows\docs\wf_doc_expiry_monitor.json"
  "wf_label_data_preparation"    = "workflows\docs\wf_label_data_preparation.json"
  "wf_telegram_notify"           = "workflows\telegram\wf_telegram_notify.json"
  "wf_telegram_manual_request"   = "workflows\telegram\wf_telegram_manual_request.json"
  "wf_tg_callback_router"        = "workflows\telegram\wf_tg_callback_router.json"
  "wf_tg_message_router"         = "workflows\telegram\wf_tg_message_router.json"
  "wf_final_shipment_bundle"     = "workflows\shared\wf_final_shipment_bundle.json"
  "wf_error_handler"             = "workflows\shared\wf_error_handler.json"
}

New-Item -ItemType Directory -Path "workflows\unclassified" -Force | Out-Null

$list = Invoke-RestMethod -Uri "$N8N_URL/api/v1/workflows?limit=100" -Headers $Headers
foreach ($wf in $list.data) {
    $detail = Invoke-RestMethod -Uri "$N8N_URL/api/v1/workflows/$($wf.id)" -Headers $Headers
    $path   = $WorkflowPaths[$wf.name]
    if (-not $path) {
        $safeName = $wf.name -replace '[^\w\-]', '_'
        $path = "workflows\unclassified\$safeName.json"
        Write-Host "UNCLASSIFIED: $($wf.name) → $path" -ForegroundColor Yellow
    } else {
        Write-Host "EXPORTED: $($wf.name) → $path" -ForegroundColor Green
    }
    $detail | ConvertTo-Json -Depth 20 | Set-Content $path -Encoding UTF8
}

Write-Host ""
Write-Host "Export complete."
