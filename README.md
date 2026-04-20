# Fruit Wholesale Orchestrator

n8n-based orchestration for wholesale fruit trading business processes.

## Architecture v3

- **case_id** is the root identifier for all business processes
- **order_status**, **document_status**, **shipment_status** are separate domain enums
- Order lifecycle: `bidding` → auto-confirm EDI changes → `waiting_for_signature` → signed → 1C registration → warehouse notice → Google Sheets → driver/pallets → UPD → shipment bundle
- Telegram is used for notifications and manual data collection only — EDI portal is the sole source of signature confirmation
- SKU→document mapping is explicit via `case_document_links`
- Mandatory document requirements enforced per trading network + SKU via `mandatory_doc_requirements`
- Completeness gate validates all six conditions before shipment bundle assembly
- Document expiry alerting at ≤ 10 days
- Supports Linux/macOS and **Windows** (PowerShell scripts included)

## Quick start — Linux/macOS

```bash
cp .env.example .env
# Edit .env: set TELEGRAM_BOT_TOKEN, TELEGRAM_ADMIN_CHAT_ID,
#            GSHEET_SPREADSHEET_ID, GSHEET_REGISTRY_SHEET, change passwords
bash scripts/bootstrap.sh
```

## Quick start — Windows

```powershell
Copy-Item .env.example .env
# Edit .env (see docs/runbook.md → Google Sheets section)
.\scripts\bootstrap.ps1
```

## Documentation

- [Runbook](docs/runbook.md) — startup (Linux + Windows), operations, Google Sheets setup, switching mock→real
- [Architecture v3](docs/architecture-v2.md) — design decisions, full process flow
- [Workflow Map](docs/workflow-map.md) — event→workflow→result table, status transitions

## Project structure

```
compose.yml                  Docker Compose (n8n, postgres, minio, 3 mocks)
.env.example                 Environment variable template
scripts/
  bootstrap.sh               First-time setup (Linux/macOS)
  bootstrap.ps1              First-time setup (Windows)
  import-workflows.sh        Import repo workflows → n8n (Linux/macOS)
  import-workflows.ps1       Import repo workflows → n8n (Windows)
  export-workflows.sh        Export n8n workflows → repo (Linux/macOS)
  export-workflows.ps1       Export n8n workflows → repo (Windows)
  reset-local.sh             Full local teardown (Linux/macOS)
  reset-local.ps1            Full local teardown (Windows)
database/
  init/                      Postgres init scripts (run on container first start)
  migrations/                001–012 ordered migration files
  seeds/                     Test data for local dev
workflows/
  master/                    Entry-point webhooks (wf_master_order, wf_master_docs)
  order/                     Order flow sub-workflows (10 workflows)
  docs/                      Document flow sub-workflows (4 workflows)
  telegram/                  Telegram layer (4 split workflows)
  shared/                    Cross-flow workflows (bundle, error handler)
schemas/                     JSON Schema contracts for all entities
mocks/
  mock-1c/                   Mock 1C REST API (port 3001)
  mock-ai-extraction/        Mock AI extraction API (port 3002)
  mock-zebra/                Mock Zebra print service (port 3003)
integrations/
  telegram/                  Message templates, keyboards, validators
  edi/                       EDI adapter (JSON normalisation)
  s3/                        S3 path helpers
  gsheets/                   Google Sheets adapter (registry row builder)
docs/                        Architecture docs and runbook
```

## Service URLs (local)

| Service | URL |
|---------|-----|
| n8n | http://localhost:5678 |
| MinIO Console | http://localhost:9001 |
| mock-1c | http://localhost:3001 |
| mock-ai | http://localhost:3002 |
| mock-zebra | http://localhost:3003 |

## Key integrations

| Integration | Purpose | Mock | Real |
|-------------|---------|------|------|
| EDI | Order intake, signature portal | `EDI_API_BASE_URL` | `EDI_API_BASE_URL` + `EDI_API_KEY` |
| 1C | Order registration + UPD creation | `ONEC_USE_MOCK=true` | `ONEC_USE_MOCK=false` + `ONEC_API_BASE_URL_REAL` |
| AI extraction | Doc field extraction | `AI_EXTRACTION_USE_MOCK=true` | `AI_EXTRACTION_USE_MOCK=false` |
| Zebra | Label printing | `ZEBRA_USE_MOCK=true` | `ZEBRA_USE_MOCK=false` |
| Google Sheets | Реестр УПД и транспорт AXM | — | `GSHEET_SPREADSHEET_ID` + n8n credential |
| Telegram | Notifications + human input | Bot must be configured | `TELEGRAM_BOT_TOKEN` |
