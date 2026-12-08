#!/bin/bash
# dev: check scripts, print real errors (ignores the autoload "G" which -s scripts can't see)
GD=${GD:-/tmp/claude-0/-home-user-tokyo-neon-ios/d5c2ce40-5e85-5c0a-a708-d4259cf36778/scratchpad/godot/Godot_v4.7-stable_linux.x86_64}
cd "$(dirname "$0")/.."
for f in ${@:-scripts/*.gd}; do
  timeout -s INT 60 $GD --headless --path . --check-only -s "res://$f" 2>&1 | python3 -c '
import sys,re
L=sys.stdin.read().splitlines()
for i,l in enumerate(L):
  if "SCRIPT ERROR" in l and "Identifier not found: G" not in l:
    nxt=L[i+1].strip() if i+1<len(L) else ""
    print("'$f':",re.sub(".*Parse Error: ","",l),"|",nxt.replace("at: GDScript::reload ",""))
'
done
