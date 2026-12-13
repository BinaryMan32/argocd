"""Merge managed settings into Libation's Settings.json, keeping everything else.

Usage: python3 -I merge-settings.py <managed settings.json> <Settings.json>

Only rewrites the file when a managed setting differs, and logs each change.
"""
import json
import os
import sys

managed_path, settings_path = sys.argv[1], sys.argv[2]

with open(managed_path) as f:
    managed = json.load(f)
with open(settings_path) as f:
    settings = json.load(f)

changed = {key: value for key, value in managed.items() if settings.get(key) != value}
for key, value in changed.items():
    print(f"**** setting {key}: {json.dumps(settings.get(key))} -> {json.dumps(value)} ****")

if changed:
    settings.update(changed)
    # replace in one step, so libation never reads a partly written file
    tmp = f"{settings_path}.tmp"
    with open(tmp, "w") as f:
        json.dump(settings, f, indent=2, ensure_ascii=False)
    os.replace(tmp, settings_path)
