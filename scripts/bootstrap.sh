#!/usr/bin/env bash
# bootstrap.sh — first-time setup for fruit-wholesale-orchestrator
# Works on macOS and Linux. Requires: docker, docker compose v2.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# ── Colors ───────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[bootstrap]${NC} $*"; }
warn()  { echo -e "${YELLOW}[bootstrap]${NC} $*"; }
error() { echo -e "${RED}[bootstrap]${NC} $*"; exit 1; }

# ── Dependency checks ─────────────────────────────────────────────
command -v docker >/dev/null 2>&1 || error "docker not found. Install Docker Desktop or Docker Engine."
docker compose version >/dev/null 2>&1 || error "docker compose v2 not found. Update Docker or install compose plugin."

# ── .env ─────────────────────────────────────────────────────────
if [ ! -f .env ]; then
  warn ".env not found — copying from .env.example"
  cp .env.example .env
  warn "Edit .env before running in production (especially secrets and Telegram tokens)."
else
  info ".env already exists — skipping copy."
fi

# Load .env for use in this script
set -a; source .env; set +a

# ── Build mock services ───────────────────────────────────────────
info "Building mock service images..."
docker compose build --parallel mock-1c mock-ai-extraction mock-zebra

# ── Start infrastructure ──────────────────────────────────────────
info "Starting postgres and minio..."
docker compose up -d postgres minio

# ── Wait for postgres ─────────────────────────────────────────────
info "Waiting for PostgreSQL to be ready..."
until docker compose exec -T postgres pg_isready -U "$POSTGRES_USER" -d "$POSTGRES_DB" >/dev/null 2>&1; do
  sleep 1
done
info "PostgreSQL is ready."

# ── Run database migrations ───────────────────────────────────────
info "Running database migrations..."
for migration in database/migrations/*.sql; do
  info "  → $migration"
  docker compose exec -T postgres psql \
    -U "$POSTGRES_USER" \
    -d postgres \
    -v ON_ERROR_STOP=1 \
    < "$migration"
done
info "Migrations complete."

# ── Optionally seed test data ─────────────────────────────────────
if [ "${SEED_TEST_DATA:-false}" = "true" ]; then
  info "Seeding test data..."
  docker compose exec -T postgres psql \
    -U "$POSTGRES_USER" \
    -d postgres \
    -v ON_ERROR_STOP=1 \
    < database/seeds/test_case_order.sql
  info "Test data seeded."
fi

# ── Wait for MinIO bucket ─────────────────────────────────────────
info "Waiting for MinIO..."
until docker compose exec -T minio mc ready local >/dev/null 2>&1; do
  sleep 1
done

info "Initialising MinIO bucket..."
docker compose run --rm minio-init
info "MinIO ready."

# ── Start all services ────────────────────────────────────────────
info "Starting all services..."
docker compose up -d

# ── Wait for n8n ──────────────────────────────────────────────────
info "Waiting for n8n to be healthy..."
RETRIES=30
until curl -sf -u "${N8N_BASIC_AUTH_USER}:${N8N_BASIC_AUTH_PASSWORD}" \
    "http://localhost:5678/healthz" >/dev/null 2>&1; do
  RETRIES=$((RETRIES - 1))
  [ $RETRIES -eq 0 ] && error "n8n did not become healthy in time."
  sleep 3
done
info "n8n is ready."

# ── Import workflows ──────────────────────────────────────────────
info "Importing n8n workflows..."
bash scripts/import-workflows.sh

# ── Done ──────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}╔══════════════════════════════════════════════════╗${NC}"
echo -e "${GREEN}║  Bootstrap complete                              ║${NC}"
echo -e "${GREEN}╠══════════════════════════════════════════════════╣${NC}"
echo -e "${GREEN}║  n8n UI:        http://localhost:5678            ║${NC}"
echo -e "${GREEN}║  MinIO Console: http://localhost:9001            ║${NC}"
echo -e "${GREEN}║  mock-1c:       http://localhost:3001            ║${NC}"
echo -e "${GREEN}║  mock-ai:       http://localhost:3002            ║${NC}"
echo -e "${GREEN}║  mock-zebra:    http://localhost:3003            ║${NC}"
echo -e "${GREEN}╚══════════════════════════════════════════════════╝${NC}"
