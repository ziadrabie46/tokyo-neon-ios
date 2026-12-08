#!/bin/bash
# dev: run a scene with rendering.  usage: dev/run.sh res://dev/x.tscn [seconds] [WxH]
GD=${GD:-/tmp/claude-0/-home-user-tokyo-neon-ios/d5c2ce40-5e85-5c0a-a708-d4259cf36778/scratchpad/godot/Godot_v4.7-stable_linux.x86_64}
cd "$(dirname "$0")/.."
VK_ICD_FILENAMES=/usr/share/vulkan/icd.d/lvp_icd.json timeout -s INT ${2:-600} xvfb-run -a -s "-screen 0 1600x900x24" stdbuf -oL -eL $GD --path . $GDARGS --resolution ${3:-960x540} $1 2>&1 | grep --line-buffered -vE "alsa|ALSA|audio_server|Leaked|RID alloc|ObjectDB|resources still|PagedAlloc|^\s*$"
