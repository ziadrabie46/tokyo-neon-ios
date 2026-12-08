#!/bin/bash
# dev: parse-check every script (prints only errors)
GD=${GD:-/tmp/claude-0/-home-user-tokyo-neon-ios/d5c2ce40-5e85-5c0a-a708-d4259cf36778/scratchpad/godot/Godot_v4.7-stable_linux.x86_64}
cd "$(dirname "$0")/.."
timeout 300 $GD --headless --import >/dev/null 2>&1
for f in scripts/*.gd; do timeout -s INT 60 $GD --headless --path . --check-only -s "res://$f" 2>&1 | grep -E "ERROR|error" -A1 | grep -vE "not found: G|Leaked|RID|ObjectDB|resources still|PagedAlloc|extend SceneTree|MainLoop|SceneTree|^--$" | sed "s|^|$f: |"; done
