#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

echo "=== [1/4] Running Firebase Cloud Functions Unit & Security Tests ==="
node --test "$ROOT_DIR/firebase/functions/test/backend.test.mjs"

echo "=== [2/4] Running Local Staging HTTP Callable Server Tests ==="
node --test "$ROOT_DIR/firebase/functions/test/http_server.test.mjs"

echo "=== [3/4] Running Admin Dashboard RBAC & Secret Hygiene Tests ==="
node --test "$ROOT_DIR/admin_dashboard/test/dashboard.test.mjs"

echo "=== [4/4] Running Godot 4.x Project Integrity & Fairness Validator ==="
python3 "$ROOT_DIR/scripts/validate_godot_project.py"

echo "ALL AUTOMATED CHECKS PASSED."
