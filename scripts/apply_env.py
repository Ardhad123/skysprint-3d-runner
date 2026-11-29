#!/usr/bin/env python3
"""Applies .env configuration to Godot client, Firebase config, and Admin Dashboard without committing secrets."""
import json
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
ENV_PATH = os.path.join(ROOT, ".env")

PLACEHOLDER_VALUES = {
    "",
    "your-firebase-project-id",
    "your-firebase-web-api-key",
    "your-firebase-project-id.firebaseapp.com",
    "your-firebase-project-id.appspot.com",
    "000000000000",
    "1:000000000000:web:example",
    "1:000000000000:android:example",
    "000000000000-example.apps.googleusercontent.com",
}


def parse_env(path: str) -> dict[str, str]:
    values: dict[str, str] = {}
    with open(path, "r", encoding="utf-8") as f:
        for raw_line in f:
            line = raw_line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            values[k.strip()] = v.strip().strip('"').strip("'")
    return values


def main() -> int:
    if not os.path.isfile(ENV_PATH):
        print(f"ERROR: {ENV_PATH} not found. Copy .env.example to .env and fill in your credentials first.")
        return 1

    env = parse_env(ENV_PATH)
    app_env = env.get("APP_ENV", "staging")
    project_id = env.get("FIREBASE_PROJECT_ID", "")
    api_key = env.get("FIREBASE_API_KEY", "")
    region = env.get("FIREBASE_FUNCTIONS_REGION", "us-central1")
    pkg_name = env.get("GOOGLE_PLAY_PACKAGE_NAME", "com.fx.skysprint3d")

    missing = [
        k for k in ["FIREBASE_PROJECT_ID", "FIREBASE_API_KEY", "GOOGLE_WEB_CLIENT_ID"]
        if env.get(k, "") in PLACEHOLDER_VALUES
    ]

    functions_url = (
        f"https://{region}-{project_id}.cloudfunctions.net"
        if project_id and project_id not in PLACEHOLDER_VALUES
        else ""
    )

    godot_runtime = {
        "environment": app_env,
        "projectId": "" if project_id in PLACEHOLDER_VALUES else project_id,
        "apiKey": "" if api_key in PLACEHOLDER_VALUES else api_key,
        "authDomain": env.get("FIREBASE_AUTH_DOMAIN", ""),
        "storageBucket": env.get("FIREBASE_STORAGE_BUCKET", ""),
        "messagingSenderId": env.get("FIREBASE_MESSAGING_SENDER_ID", ""),
        "appIdAndroid": env.get("FIREBASE_APP_ID_ANDROID", ""),
        "googleWebClientId": env.get("GOOGLE_WEB_CLIENT_ID", ""),
        "functionsBaseUrl": functions_url,
        "useEmulator": False,
        "emulatorBaseUrl": "http://127.0.0.1:5001",
        "admob": {
            "androidAppId": env.get("ADMOB_ANDROID_APP_ID", ""),
            "appOpenUnitId": env.get("ADMOB_APP_OPEN_UNIT_ID", ""),
            "interstitialUnitId": env.get("ADMOB_INTERSTITIAL_UNIT_ID", ""),
            "rewardedUnitId": env.get("ADMOB_REWARDED_UNIT_ID", ""),
            "testMode": app_env != "production",
        },
    }
    godot_cfg_path = os.path.join(ROOT, "godot_project", "config", "firebase_runtime.json")
    with open(godot_cfg_path, "w", encoding="utf-8") as f:
        json.dump(godot_runtime, f, indent=2)

    dash_cfg_path = os.path.join(ROOT, "admin_dashboard", "runtime_config.json")
    with open(dash_cfg_path, "w", encoding="utf-8") as f:
        json.dump({
            "environment": app_env,
            "projectId": godot_runtime["projectId"],
            "functionsBaseUrl": functions_url,
        }, f, indent=2)

    if godot_runtime["projectId"]:
        with open(os.path.join(ROOT, "firebase", ".firebaserc"), "w", encoding="utf-8") as f:
            json.dump({"projects": {"default": godot_runtime["projectId"]}}, f, indent=2)

    fn_env_path = os.path.join(ROOT, "firebase", "functions", ".env")
    with open(fn_env_path, "w", encoding="utf-8") as f:
        f.write(f"APP_ENV={app_env}\n")
        f.write(f"GOOGLE_PLAY_PACKAGE_NAME={pkg_name}\n")
        f.write(f"GOOGLE_PLAY_SERVICE_ACCOUNT_SECRET_NAME={env.get('GOOGLE_PLAY_SERVICE_ACCOUNT_SECRET_NAME', 'PLAY_DEVELOPER_API_SA')}\n")

    # Sync package/unique_name in export_presets.cfg cleanly (no secrets written)
    presets_path = os.path.join(ROOT, "godot_project", "export_presets.cfg")
    with open(presets_path, "r", encoding="utf-8") as f:
        presets_txt = f.read()
    presets_txt = re.sub(r'package/unique_name="[^"]+"', f'package/unique_name="{pkg_name}"', presets_txt)
    with open(presets_path, "w", encoding="utf-8") as f:
        f.write(presets_txt)

    print("Applied .env configuration:")
    print(f" - Godot runtime config: {godot_cfg_path}")
    print(f" - Admin dashboard config: {dash_cfg_path}")
    print(f" - Firebase functions env: {fn_env_path}")
    print(f" - Android package name: {pkg_name}")
    if missing:
        print("WARNING: The following .env keys still have placeholder/empty values:", ", ".join(missing))
    return 0


if __name__ == "__main__":
    sys.exit(main())
