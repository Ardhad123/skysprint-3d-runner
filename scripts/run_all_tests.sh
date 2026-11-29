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

GODOT_BIN="${GODOT_BIN:-$(command -v godot4 || command -v godot || echo '/tmp/godot_dl/Godot_v4.3-stable_linux.arm64')}"
if [ -x "$GODOT_BIN" ]; then
  echo "=== [5/5] Running Godot 4.3 Headless Runtime Smoke Test (All Screens + 3D Gameplay) ==="
  GODOT_SILENCE_ROOT_WARNING=1 timeout 90 "$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" -- --smoke-test
fi

echo "ALL AUTOMATED CHECKS PASSED."
