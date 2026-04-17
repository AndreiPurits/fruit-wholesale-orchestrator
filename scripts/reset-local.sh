#!/usr/bin/env bash
# reset-local.sh — tear down and wipe all local state for a clean restart
# WARNING: destroys all postgres data, minio data, and n8n state.

set -euo pipefail
REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

RED='\033[0;31m'; NC='\033[0m'
echo -e "${RED}[reset]${NC} This will DELETE all local docker volumes. Ctrl+C to cancel."
read -r -p "Type YES to confirm: " confirm
[ "$confirm" != "YES" ] && echo "Aborted." && exit 0

docker compose down -v --remove-orphans
echo -e "${RED}[reset]${NC} All volumes removed. Run scripts/bootstrap.sh to start fresh."
