# Fruit Wholesale Orchestrator

n8n-based orchestration for wholesale fruit trading business processes.

## Architecture v2

- **case_id** is the root identifier for all business processes
- **order_status**, **document_status**, **shipment_status** are separate domain enums
- Telegram is used for notifications and manual data collection only — EDI portal is the sole source of signature confirmation
- SKU→document mapping is explicit via `case_document_links`
- Completeness gate validates all six conditions before shipment bundle assembly

## Quick start

```bash
cp .env.example .env
# Edit .env: set TELEGRAM_BOT_TOKEN, TELEGRAM_ADMIN_CHAT_ID, change passwords
bash scripts/bootstrap.sh
```

## Documentation

- [Runbook](docs/runbook.md) — startup, operations, switching mock→real
- [Architecture v2](docs/architecture-v2.md) — design decisions, data flow
- [Workflow Map](docs/workflow-map.md) — event→workflow→result table, status transitions

## Project structure

```
compose.yml                  Docker Compose (n8n, postgres, minio, 3 mocks)
.env.example                 Environment variable template
scripts/
  bootstrap.sh               First-time setup
  import-workflows.sh        Import repo workflows → n8n
  export-workflows.sh        Export n8n workflows → repo
  reset-local.sh             Full local teardown
database/
  init/                      Postgres init scripts (run on container first start)
  migrations/                001–011 ordered migration files
  seeds/                     Test data for local dev
workflows/
  master/                    Entry-point webhooks (wf_master_order, wf_master_docs)
  order/                     Order flow sub-workflows
  docs/                      Document flow sub-workflows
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
