# Runbook — Fruit Wholesale Orchestrator

## Prerequisites

### Linux / macOS

| Tool           | Minimum version               |
| -------------- | ----------------------------- |
| Docker         | 24.x                          |
| Docker Compose | v2.x (plugin, not standalone) |
| bash           | 3.2+ (macOS default)          |
| curl           | any                           |
| python3        | 3.8+ (used in import scripts) |

### Windows

| Tool              | Minimum version                        |
| ----------------- | -------------------------------------- |
| Docker Desktop    | 4.x (includes compose v2)              |
| PowerShell        | 5.1+ (Windows 10/11 built-in) or pwsh 7 |
| Windows 10/11     | 64-bit, with WSL2 backend recommended  |

---

## First-time startup — Linux / macOS

```bash
git clone https://github.com/AndreiPurits/fruit-wholesale-orchestrator.git
cd fruit-wholesale-orchestrator

# 1. Copy and configure environment
cp .env.example .env
# Edit .env: set Telegram tokens, change default passwords,
#            set GSHEET_SPREADSHEET_ID + GSHEET_REGISTRY_SHEET

# 2. Run bootstrap
bash scripts/bootstrap.sh
```

---

## First-time startup — Windows

```powershell
git clone https://github.com/AndreiPurits/fruit-wholesale-orchestrator.git
cd fruit-wholesale-orchestrator

# 1. Copy and configure environment
Copy-Item .env.example .env
# Edit .env in Notepad or VS Code

# 2. Run bootstrap
.\scripts\bootstrap.ps1
```

> **Execution Policy**: if PowerShell blocks the script, run once:
> ```powershell
> Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
> ```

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

| Service            | URL                        | Credentials                                                    |
| ------------------ | -------------------------- | -------------------------------------------------------------- |
| n8n UI             | http://localhost:5678      | `N8N_BASIC_AUTH_USER` / `N8N_BASIC_AUTH_PASSWORD` from `.env` |
| MinIO Console      | http://localhost:9001      | `MINIO_ROOT_USER` / `MINIO_ROOT_PASSWORD` from `.env`         |
| mock-1c            | http://localhost:3001      | none                                                           |
| mock-ai-extraction | http://localhost:3002      | none                                                           |
| mock-zebra         | http://localhost:3003      | none                                                           |
| PostgreSQL         | localhost:5432             | `POSTGRES_USER` / `POSTGRES_PASSWORD` from `.env`             |

---

## Importing workflows

```bash
# Linux/macOS
bash scripts/import-workflows.sh

# Windows
.\scripts\import-workflows.ps1
```

- Creates new workflows if they do not exist in n8n
- Updates existing workflows matched by name
- Reports created / updated / failed counts

---

## Exporting workflows

```bash
# Linux/macOS
bash scripts/export-workflows.sh

# Windows
.\scripts\export-workflows.ps1
```

- Exports each workflow to its registered path
- Unknown workflows go to `workflows/unclassified/`
- Always commit exported changes before deploying

---

## Running migrations manually

```bash
# Linux/macOS
docker compose exec -T postgres psql \
  -U "$POSTGRES_USER" -d postgres \
  -v ON_ERROR_STOP=1 \
  < database/migrations/001_create_enums.sql
```

```powershell
# Windows
Get-Content database\migrations\001_create_enums.sql | docker compose exec -T postgres psql `
  -U $env:POSTGRES_USER -d postgres -v ON_ERROR_STOP=1
```

---

## Seeding test data

```bash
# Linux/macOS
SEED_TEST_DATA=true bash scripts/bootstrap.sh
```

```powershell
# Windows — set env var before running
$env:SEED_TEST_DATA = 'true'
.\scripts\bootstrap.ps1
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

> Note: real 1C and AI credentials must also be set in n8n credential store.

---

## Setting up Google Sheets (Реестр УПД AXM)

1. Create a Google Cloud project and enable the **Sheets API**
2. Create a **Service Account**, download the JSON key
3. Share the target Google Sheet with the service account email (Editor role)
4. Set in `.env`:
   ```dotenv
   GSHEET_SPREADSHEET_ID=<your spreadsheet ID from the URL>
   GSHEET_REGISTRY_SHEET=Реестр УПД AXM
   ```
5. In n8n UI: **Settings → Credentials → New Credential → Google Sheets OAuth2 API**
   - Name it exactly: **Google Sheets AXM Account**
   - Paste the service account JSON
6. The sheet must have these column headers in row 1 (columns A–K):
   ```
   Дата | Торговая сеть | Заказ | case_id | УПД | Накладные | Водитель | Паллеты | 1С заказ | Статус | Примечания
   ```

---

## Resetting local environment (full wipe)

```bash
# Linux/macOS
bash scripts/reset-local.sh
bash scripts/bootstrap.sh
```

```powershell
# Windows
.\scripts\reset-local.ps1
.\scripts\bootstrap.ps1
```

Destroys all Docker volumes (postgres data, minio data, n8n state).

---

## Windows deployment notes

- Use **Docker Desktop** with WSL2 backend for best performance
- All `docker compose` commands work identically in PowerShell
- File paths in commands use backslash (`\`); Docker Compose bind-mounts use forward slash (handled automatically)
- Line endings: keep `.env` and SQL files with LF endings (Git: `core.autocrlf=input`)
  ```powershell
  git config core.autocrlf input
  ```
- The `bootstrap.ps1` script loads `.env` into the current PowerShell session; it does NOT persist between terminals
- For production on Windows Server: use **Docker Engine** (not Desktop) + a Windows service wrapper for auto-start

---

## Telegram webhook setup (production)

n8n must be reachable from Telegram servers. For local dev use [ngrok](https://ngrok.com/) or [cloudflared tunnel](https://developers.cloudflare.com/cloudflare-one/connections/connect-networks/).

```bash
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

- **case_id** is the root identifier. All tables reference it.
- **Bidding phase**: order starts in `bidding` status; EDI changes are auto-confirmed before moving to `waiting_for_signature`.
- **Telegram does not confirm signatures.** Only the EDI portal sends `/webhook/signature-callback/{case_id}`.
- **Signed version → 1C**: immediately after EDI signature, `wf_signature_confirmation` registers the order in 1C and saves `onec_order_id`.
- **Warehouse notice**: no prices, quantities only. Sent before mandatory doc check and Google Sheets update.
- **Google Sheets row**: appended after warehouse notice. Driver and pallet inputs are requested only after the row is written.
- **Mandatory doc check**: runs per `network_id + SKU` using `mandatory_doc_requirements` table. Alerts via Telegram if any required doc is missing.
- **Doc expiry threshold**: 10 days (changed from 14).
- **document_status**, **order_status**, **shipment_status** are completely independent enums.
