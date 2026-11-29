#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [ ! -f ".env" ]; then
  echo "ERROR: .env file not found. Copy .env.example to .env and fill in your credentials first."
  exit 1
fi

set -a
# shellcheck disable=SC1091
source .env
set +a

echo "=== [1/4] Applying .env configuration ==="
python3 scripts/apply_env.py

echo "=== [2/4] Running all automated verification suites ==="
bash scripts/run_all_tests.sh

GODOT_BIN="${GODOT_BIN:-$(command -v godot4 || command -v godot || echo '/tmp/godot_dl/Godot_v4.3-stable_linux.arm64')}"
if [ ! -x "$GODOT_BIN" ]; then
  echo "ERROR: Godot 4.x binary not found. Install Godot 4.3+ or set GODOT_BIN=/path/to/godot4."
  exit 1
fi

mkdir -p "$ROOT_DIR/godot_project/export"

if [ -n "${ANDROID_KEYSTORE_PATH:-}" ] && [ -f "${ANDROID_KEYSTORE_PATH}" ]; then
  echo "=== [3/4] Exporting Signed Release APK using ANDROID_KEYSTORE_PATH ==="
  OUT_APK="export/skysprint3d-release.apk"
  "$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" --export-release "Android" "$OUT_APK"
  if command -v apksigner >/dev/null 2>&1; then
    apksigner sign --ks "$ANDROID_KEYSTORE_PATH" \
      --ks-key-alias "${ANDROID_KEYSTORE_ALIAS}" \
      --ks-pass "pass:${ANDROID_KEYSTORE_PASSWORD}" \
      --key-pass "pass:${ANDROID_KEY_PASSWORD:-$ANDROID_KEYSTORE_PASSWORD}" \
      "$ROOT_DIR/godot_project/$OUT_APK"
    apksigner verify --verbose "$ROOT_DIR/godot_project/$OUT_APK"
  fi
else
  echo "=== [3/4] Exporting Debug APK ==="
  OUT_APK="export/skysprint3d-debug.apk"
  "$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" --export-debug "Android" "$OUT_APK"
  if command -v apksigner >/dev/null 2>&1; then
    apksigner verify --verbose "$ROOT_DIR/godot_project/$OUT_APK"
  fi
fi

echo "=== [4/4] Done! Output: $ROOT_DIR/godot_project/$OUT_APK ==="
