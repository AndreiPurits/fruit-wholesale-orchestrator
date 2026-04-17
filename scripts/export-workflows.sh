#!/usr/bin/env bash
# export-workflows.sh — export all workflows from n8n to ./workflows/**/*.json
# Maps workflow names to directory paths using a name→path registry.
# Unknown workflows are exported to workflows/unclassified/.

set -euo pipefail

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

[ -f .env ] && { set -a; source .env; set +a; }

N8N_URL="${N8N_WEBHOOK_URL:-http://localhost:5678}"
N8N_USER="${N8N_BASIC_AUTH_USER:-admin}"
N8N_PASS="${N8N_BASIC_AUTH_PASSWORD:-}"

GREEN='\033[0;32m'; YELLOW='\033[1;33m'; NC='\033[0m'
info() { echo -e "${GREEN}[export]${NC} $*"; }
warn() { echo -e "${YELLOW}[export]${NC} $*"; }

# Name → repo path registry
declare -A WORKFLOW_PATHS=(
  ["wf_master_order"]="workflows/master/wf_master_order.json"
  ["wf_master_docs"]="workflows/master/wf_master_docs.json"
  ["wf_edi_order_intake"]="workflows/order/wf_edi_order_intake.json"
  ["wf_signature_confirmation"]="workflows/order/wf_signature_confirmation.json"
  ["wf_order_details_processing"]="workflows/order/wf_order_details_processing.json"
  ["wf_warehouse_notice"]="workflows/order/wf_warehouse_notice.json"
  ["wf_1c_preparation"]="workflows/order/wf_1c_preparation.json"
  ["wf_manual_driver_input"]="workflows/order/wf_manual_driver_input.json"
  ["wf_manual_pallet_input"]="workflows/order/wf_manual_pallet_input.json"
  ["wf_completeness_check"]="workflows/order/wf_completeness_check.json"
  ["wf_product_docs_ingest"]="workflows/docs/wf_product_docs_ingest.json"
  ["wf_entity_extraction"]="workflows/docs/wf_entity_extraction.json"
  ["wf_doc_expiry_monitor"]="workflows/docs/wf_doc_expiry_monitor.json"
  ["wf_label_data_preparation"]="workflows/docs/wf_label_data_preparation.json"
  ["wf_final_shipment_bundle"]="workflows/shared/wf_final_shipment_bundle.json"
  ["wf_tg_callback_router"]="workflows/telegram/wf_tg_callback_router.json"
  ["wf_tg_message_router"]="workflows/telegram/wf_tg_message_router.json"
  ["wf_telegram_notify"]="workflows/telegram/wf_telegram_notify.json"
  ["wf_telegram_manual_request"]="workflows/telegram/wf_telegram_manual_request.json"
  ["wf_error_handler"]="workflows/shared/wf_error_handler.json"
)

info "Fetching workflow list from n8n..."
WORKFLOWS_JSON=$(curl -sf -u "$N8N_USER:$N8N_PASS" "$N8N_URL/api/v1/workflows?limit=250")

EXPORTED=0; UNCLASSIFIED=0

while IFS= read -r id_name; do
  wf_id=$(echo "$id_name" | cut -d'|' -f1)
  wf_name=$(echo "$id_name" | cut -d'|' -f2)

  # Fetch full workflow JSON
  wf_json=$(curl -sf -u "$N8N_USER:$N8N_PASS" "$N8N_URL/api/v1/workflows/$wf_id")

  target="${WORKFLOW_PATHS[$wf_name]:-}"
  if [ -z "$target" ]; then
    target="workflows/unclassified/${wf_name}.json"
    warn "Unclassified: $wf_name → $target"
    UNCLASSIFIED=$((UNCLASSIFIED + 1))
  fi

  mkdir -p "$(dirname "$target")"
  echo "$wf_json" | python3 -m json.tool --indent 2 > "$target" 2>/dev/null \
    || echo "$wf_json" > "$target"

  info "  → $wf_name to $target"
  EXPORTED=$((EXPORTED + 1))
done < <(echo "$WORKFLOWS_JSON" | python3 -c "
import json,sys
data=json.load(sys.stdin)
for w in data.get('data',[]):
    print(f\"{w['id']}|{w['name']}\")
")

echo ""
info "Export complete — $EXPORTED workflows exported ($UNCLASSIFIED unclassified)."
[ $UNCLASSIFIED -gt 0 ] && warn "Add unclassified entries to WORKFLOW_PATHS in this script."
