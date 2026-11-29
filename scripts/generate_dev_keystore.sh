#!/usr/bin/env bash
set -euo pipefail

OUT_DIR="${1:-./local_dev_keystore}"
mkdir -p "$OUT_DIR"
KEYSTORE_PATH="$OUT_DIR/skysprint-dev-upload.jks"

if [ -f "$KEYSTORE_PATH" ]; then
  echo "Keystore already exists at $KEYSTORE_PATH"
  exit 0
fi

# Development/testing keystore generator ONLY. Store real Play upload keys in CI secrets.
keytool -genkeypair -v \
  -keystore "$KEYSTORE_PATH" \
  -alias skysprint_dev \
  -keyalg RSA \
  -keysize 2048 \
  -validity 10000 \
  -storepass devstorepass123 \
  -keypass devstorepass123 \
  -dname "CN=SkySprint Dev, OU=Dev, O=SkySprint3D, L=Dev, ST=Dev, C=US"

echo "Generated local development keystore at $KEYSTORE_PATH (DO NOT COMMIT)."
