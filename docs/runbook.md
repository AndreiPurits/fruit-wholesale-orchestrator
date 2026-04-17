# Runbook — Fruit Wholesale Orchestrator

## Prerequisites

| Tool | Minimum version |
|------|----------------|
| Docker | 24.x |
| Docker Compose | v2.x (plugin, not standalone) |
| bash | 3.2+ (macOS default) |
| curl | any |
| python3 | 3.8+ (used in scripts) |

---

## First-time startup (new machine)

```bash
git clone https://github.com/AndreiPurits/fruit-wholesale-orchestrator.git
cd fruit-wholesale-orchestrator

# 1. Copy and configure environment
cp .env.example .env
# Edit .env: set Telegram tokens, change default passwords

# 2. Run bootstrap (builds mocks, runs migrations, imports workflows)
bash scripts/bootstrap.sh
```

Bootstrap performs in order:
1. Checks docker and docker compose
2. Copies `.env.example` → `.env` if missing
3. Builds mock service Docker images
4. Starts postgres and minio
5. Runs all migrations in `database/migrations/` in numeric order
6. Initialises MinIO bucket (`fruit-wholesale`)
7. Starts all services
8. Waits for n8n to be healthy
9. Imports all workflows from `workflows/**/*.json`

---

## Daily start / stop

```bash
# Start all services
docker compose up -d

# Stop all services (preserves volumes)
docker compose down

# View logs
docker compose logs -f n8n
docker compose logs -f mock-1c
```

---

## Service URLs (local)

| Service | URL | Credentials |
|---------|-----|-------------|
| n8n UI | http://localhost:5678 | `N8N_BASIC_AUTH_USER` / `N8N_BASIC_AUTH_PASSWORD` from `.env` |
| MinIO Console | http://localhost:9001 | `MINIO_ROOT_USER` / `MINIO_ROOT_PASSWORD` from `.env` |
| mock-1c | http://localhost:3001 | none |
| mock-ai-extraction | http://localhost:3002 | none |
| mock-zebra | http://localhost:3003 | none |
| PostgreSQL | localhost:5432 | `POSTGRES_USER` / `POSTGRES_PASSWORD` from `.env` |

---

## Importing workflows

```bash
# Import all workflows from repo into n8n
bash scripts/import-workflows.sh
```

- Creates new workflows if they do not exist in n8n
- Updates existing workflows matched by name
- Reports created / updated / failed counts

---

## Exporting workflows

```bash
# Export all workflows from n8n back to repo files
bash scripts/export-workflows.sh
```

- Exports each workflow to its registered path in `WORKFLOW_PATHS`
- Unknown workflows go to `workflows/unclassified/`
- Always commit exported changes before deploying

---

## Running migrations manually

```bash
# Run a specific migration
docker compose exec -T postgres psql \
  -U "$POSTGRES_USER" \
  -v ON_ERROR_STOP=1 \
  < database/migrations/001_create_enums.sql
```

---

## Seeding test data

```bash
SEED_TEST_DATA=true bash scripts/bootstrap.sh
# or manually:
docker compose exec -T postgres psql \
  -U "$POSTGRES_USER" \
  < database/seeds/test_case_order.sql
```

---

## Switching from mock integrations to real

Edit `.env`:

```dotenv
# Disable mocks
ONEC_USE_MOCK=false
AI_EXTRACTION_USE_MOCK=false
ZEBRA_USE_MOCK=false

# Set real URLs
ONEC_API_BASE_URL_REAL=https://your-1c-instance.example.com/api
AI_EXTRACTION_API_URL_REAL=https://your-ai-api.example.com/extract
ZEBRA_PRINT_API_URL_REAL=https://your-print-service.example.com/api
```

In each n8n workflow, the relevant HTTP Request nodes read `USE_MOCK` env vars via n8n credentials or directly from `$env`. When `USE_MOCK=false`, they switch to the `*_REAL` URL.

> Note: real 1C and AI credentials must also be set in n8n credential store.

---

## Resetting local environment (full wipe)

```bash
bash scripts/reset-local.sh
# then:
bash scripts/bootstrap.sh
```

Destroys all Docker volumes (postgres data, minio data, n8n state). Useful when schema changes require a clean slate.

---

## macOS-specific notes

- `base64` on macOS does not support `-w0`. The export script uses `printf | base64` which is portable.
- Docker Desktop on macOS uses a Linux VM; service-to-service calls inside Compose still use container names (not localhost).
- File permissions on bind-mounted `./workflows` are read-only (`:ro`) — edit workflow files in the repo, not in the container.

---

## Telegram webhook setup (production)

n8n must be reachable from Telegram servers. For local dev use [ngrok](https://ngrok.com/) or [cloudflared tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/).

```bash
# Example with ngrok
ngrok http 5678
# Copy the https URL → set N8N_WEBHOOK_URL=https://xxxx.ngrok.io in .env
# Restart n8n: docker compose restart n8n
```

Telegram webhook paths registered in workflows:
- `/webhook/tg-callback` — inline keyboard callbacks
- `/webhook/tg-message` — incoming text messages
- `/webhook/order-event` — EDI order events
- `/webhook/signature-callback/{case_id}` — EDI portal signature confirmation (NOT Telegram)
- `/webhook/doc-upload` — product document uploads

---

## Architecture notes

- **case_id** is the root identifier. All tables (orders, shipments, manual_requests, product_docs, audit_log) reference it.
- **Telegram does not confirm signatures.** The EDI/signature portal sends a callback to `/webhook/signature-callback/{case_id}`. Telegram only sends a notification link and acknowledgement buttons.
- **document_status** is entirely separate from **order_status** and **shipment_status**. No cross-domain enum values.
- **SKU→doc mapping** lives in `case_document_links`. Auto-populated when order_lines are saved; also updated when new product docs are ingested.
