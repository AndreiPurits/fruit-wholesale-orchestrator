#!/usr/bin/env bash
# import-workflows.sh — import all workflow JSON files into n8n via API
# Run after bootstrap or whenever workflows change in the repo.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

# Load .env
[ -f .env ] && { set -a; source .env; set +a; }

N8N_URL="${N8N_WEBHOOK_URL:-http://localhost:5678}"
N8N_USER="${N8N_BASIC_AUTH_USER:-admin}"
N8N_PASS="${N8N_BASIC_AUTH_PASSWORD:-}"
AUTH_HEADER="$(printf '%s:%s' "$N8N_USER" "$N8N_PASS" | base64)"

GREEN='\033[0;32m'; RED='\033[0;31m'; YELLOW='\033[1;33m'; NC='\033[0m'
info()  { echo -e "${GREEN}[import]${NC} $*"; }
warn()  { echo -e "${YELLOW}[import]${NC} $*"; }
fail()  { echo -e "${RED}[import]${NC} $*"; }

# ── Wait for n8n ──────────────────────────────────────────────────
info "Checking n8n availability at $N8N_URL ..."
RETRIES=20
until curl -sf -u "$N8N_USER:$N8N_PASS" "$N8N_URL/healthz" >/dev/null 2>&1; do
  RETRIES=$((RETRIES - 1))
  [ $RETRIES -eq 0 ] && { fail "n8n not reachable. Start services first."; exit 1; }
  sleep 2
done

IMPORTED=0; UPDATED=0; FAILED=0

import_workflow() {
  local file="$1"
  local name
  name=$(python3 -c "import json,sys; d=json.load(open('$file')); print(d.get('name','unknown'))" 2>/dev/null \
         || grep -o '"name": *"[^"]*"' "$file" | head -1 | cut -d'"' -f4)

  # Check if workflow with this name already exists
  local existing_id
  existing_id=$(curl -sf -u "$N8N_USER:$N8N_PASS" \
    "$N8N_URL/api/v1/workflows?limit=250" \
    | python3 -c "
import json,sys
data=json.load(sys.stdin)
wfs=data.get('data',[])
match=[w['id'] for w in wfs if w.get('name')=='$name']
print(match[0] if match else '')
" 2>/dev/null || true)

  local http_code
  if [ -n "$existing_id" ]; then
    # Update existing
    http_code=$(curl -sf -o /dev/null -w "%{http_code}" \
      -X PUT "$N8N_URL/api/v1/workflows/$existing_id" \
      -u "$N8N_USER:$N8N_PASS" \
      -H "Content-Type: application/json" \
      -d @"$file" 2>/dev/null || echo "000")
    if [[ "$http_code" =~ ^2 ]]; then
      info "  UPDATED [$existing_id] $name"
      UPDATED=$((UPDATED + 1))
    else
      fail "  FAILED (HTTP $http_code) $name"
      FAILED=$((FAILED + 1))
    fi
  else
    # Create new
    http_code=$(curl -sf -o /dev/null -w "%{http_code}" \
      -X POST "$N8N_URL/api/v1/workflows" \
      -u "$N8N_USER:$N8N_PASS" \
      -H "Content-Type: application/json" \
      -d @"$file" 2>/dev/null || echo "000")
    if [[ "$http_code" =~ ^2 ]]; then
      info "  CREATED $name"
      IMPORTED=$((IMPORTED + 1))
    else
      fail "  FAILED (HTTP $http_code) $name"
      FAILED=$((FAILED + 1))
    fi
  fi
}

info "Importing workflows from ./workflows/**/*.json ..."
while IFS= read -r -d '' file; do
  import_workflow "$file"
done < <(find workflows -name "*.json" -print0 | sort -z)

echo ""
info "Import complete — created: $IMPORTED, updated: $UPDATED, failed: $FAILED"
[ $FAILED -gt 0 ] && exit 1 || exit 0
