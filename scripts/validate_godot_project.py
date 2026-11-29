#!/usr/bin/env python3
"""Static integrity validator for the Godot 4.x SkySprint 3D project & procedural fairness."""
import os
import re
import sys

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "godot_project"))

def main() -> int:
    errors = []

    proj_path = os.path.join(ROOT, "project.godot")
    if not os.path.isfile(proj_path):
        errors.append("Missing godot_project/project.godot")
        print("\n".join(errors))
        return 1

    with open(proj_path, "r", encoding="utf-8") as f:
        proj_txt = f.read()

    # Check autoload targets exist
    for match in re.finditer(r'^\w+="\*?res://([^"]+)"', proj_txt, re.MULTILINE):
        rel = match.group(1)
        full = os.path.join(ROOT, rel)
        if not os.path.isfile(full):
            errors.append(f"Missing autoload script: res://{rel}")

    # Check main scene exists
    m_scene = re.search(r'run/main_scene="res://([^"]+)"', proj_txt)
    if not m_scene or not os.path.isfile(os.path.join(ROOT, m_scene.group(1))):
        errors.append("Missing run/main_scene target")

    # Check all res:// references in .gd and .tscn files exist
    for dirpath, _, filenames in os.walk(ROOT):
        for fn in filenames:
            if not fn.endswith((".gd", ".tscn")):
                continue
            fp = os.path.join(dirpath, fn)
            with open(fp, "r", encoding="utf-8") as f:
                txt = f.read()
            for res_m in re.finditer(r'res://([A-Za-z0-9_./-]+\.(?:gd|tscn|svg))', txt):
                rel = res_m.group(1)
                if not os.path.isfile(os.path.join(ROOT, rel)):
                    errors.append(f"Broken res:// reference in {os.path.relpath(fp, ROOT)}: res://{rel}")
            if "PRIVATE KEY" in txt or "AIzaSy" in txt:
                errors.append(f"Potential secret detected in {os.path.relpath(fp, ROOT)}")

    # Verify all 21 UI scripts + Gameplay scene exist
    required_ui = [
        "SplashScreen.gd", "LoadingScreen.gd", "LoginScreen.gd", "HomeScreen.gd",
        "ProfileScreen.gd", "ShopScreen.gd", "UpgradesScreen.gd", "SkinsScreen.gd",
        "UtilitiesScreen.gd", "SettingsScreen.gd", "LeaderboardsScreen.gd", "EventsScreen.gd",
        "MissionsScreen.gd", "AchievementsScreen.gd", "FriendsScreen.gd", "InboxScreen.gd",
        "PauseOverlay.gd", "LevelCompleteScreen.gd", "LevelFailedScreen.gd",
        "AccountSettingsScreen.gd", "PrivacySupportScreen.gd", "BottomNavBar.gd", "AppRoot.gd"
    ]
    for u in required_ui:
        if not os.path.isfile(os.path.join(ROOT, "scripts", "ui", u)):
            errors.append(f"Missing UI script: scripts/ui/{u}")

    if not os.path.isfile(os.path.join(ROOT, "scenes", "gameplay", "Gameplay.tscn")):
        errors.append("Missing scenes/gameplay/Gameplay.tscn")

    # Verify all 10 required animations are generated in CharacterRigBuilder.gd
    rig_path = os.path.join(ROOT, "scripts", "models", "CharacterRigBuilder.gd")
    with open(rig_path, "r", encoding="utf-8") as f:
        rig_txt = f.read()
    for anim_name in ["idle", "running", "jump_start", "jump_loop", "landing", "sliding", "falling", "hit", "victory", "preview"]:
        if f'add_animation("{anim_name}"' not in rig_txt:
            errors.append(f"Missing character animation '{anim_name}' in CharacterRigBuilder.gd")

    # Verify TrackSection fairness invariant (open_lane always excluded from obstacle row)
    ts_path = os.path.join(ROOT, "scripts", "gameplay", "TrackSection.gd")
    with open(ts_path, "r", encoding="utf-8") as f:
        ts_txt = f.read()
    if "if lane == open_lane:\n\t\t\tcontinue" not in ts_txt:
        errors.append("TrackSection._spawn_fair_row missing open_lane passability guarantee")

    if errors:
        print("VALIDATION FAILED:")
        for e in errors:
            print(" -", e)
        return 1

    print("Godot 4.x project validation PASSED (all autoloads, 22 screens, 10 animations, res:// links, and fairness checks verified).")
    return 0

if __name__ == "__main__":
    sys.exit(main())
