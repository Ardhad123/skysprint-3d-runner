#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

if [ ! -f ".env" ]; then
  echo "ERROR: .env file not found. Copy .env.example to .env and fill in your credentials first."
  exit 1
fi

eval "$(python3 - <<'PYEOF'
import shlex
with open(".env", "r", encoding="utf-8") as f:
    for line in f:
        s = line.strip()
        if not s or s.startswith("#") or "=" not in s:
            continue
        k, v = s.split("=", 1)
        v = v.strip()
        if (v.startswith('"') and v.endswith('"')) or (v.startswith("'") and v.endswith("'")):
            v = v[1:-1]
        print(f"export {k.strip()}={shlex.quote(v)}")
PYEOF
)"

echo "=== [1/4] Applying .env configuration ==="
python3 scripts/apply_env.py

echo "=== [2/4] Running all automated verification suites ==="
bash scripts/run_all_tests.sh

GODOT_BIN="${GODOT_BIN:-$(command -v godot4 || command -v godot || echo '/root/.local/bin/godot4')}"
if [ ! -x "$GODOT_BIN" ]; then
  echo "ERROR: Godot 4.x binary not found. Install Godot 4.3+ or set GODOT_BIN=/path/to/godot4."
  exit 1
fi

mkdir -p "$ROOT_DIR/godot_project/export"

if [ -n "${ANDROID_KEYSTORE_PATH:-}" ] && [ -f "${ANDROID_KEYSTORE_PATH}" ]; then
  echo "=== [3/4] Exporting Signed Release APK using ANDROID_KEYSTORE_PATH ==="
  OUT_APK="export/skysprint3d-release.apk"
  PRESETS="$ROOT_DIR/godot_project/export_presets.cfg"
  PRESETS_BAK="$(mktemp)"
  cp "$PRESETS" "$PRESETS_BAK"
  trap 'cp "$PRESETS_BAK" "$PRESETS"; rm -f "$PRESETS_BAK"' EXIT

  python3 - "$PRESETS" "$ANDROID_KEYSTORE_PATH" "${ANDROID_KEYSTORE_ALIAS}" "${ANDROID_KEYSTORE_PASSWORD}" <<'PYEOF'
import re, sys
presets_path, ks_path, ks_alias, ks_pass = sys.argv[1:5]
with open(presets_path, "r", encoding="utf-8") as f:
    txt = f.read()
txt = re.sub(r'keystore/release="[^"]*"', f'keystore/release="{ks_path}"', txt)
txt = re.sub(r'keystore/release_user="[^"]*"', f'keystore/release_user="{ks_alias}"', txt)
txt = re.sub(r'keystore/release_password="[^"]*"', f'keystore/release_password="{ks_pass}"', txt)
with open(presets_path, "w", encoding="utf-8") as f:
    f.write(txt)
PYEOF

  GODOT_SILENCE_ROOT_WARNING=1 "$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" --export-release "Android" "$OUT_APK"

  if command -v apksigner >/dev/null 2>&1; then
    apksigner verify --verbose --print-certs "$ROOT_DIR/godot_project/$OUT_APK"
  fi
else
  echo "=== [3/4] Exporting Debug APK ==="
  OUT_APK="export/skysprint3d-debug.apk"
  GODOT_SILENCE_ROOT_WARNING=1 "$GODOT_BIN" --headless --path "$ROOT_DIR/godot_project" --export-debug "Android" "$OUT_APK"
  if command -v apksigner >/dev/null 2>&1; then
    apksigner verify --verbose --print-certs "$ROOT_DIR/godot_project/$OUT_APK"
  fi
fi

echo "=== [4/4] Done! Output: $ROOT_DIR/godot_project/$OUT_APK ==="
ls -lh "$ROOT_DIR/godot_project/$OUT_APK"
