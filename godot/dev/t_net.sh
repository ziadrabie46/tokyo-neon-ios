#!/bin/bash
# dev: two headless game processes (host + joiner) talking through a local relay.  usage: dev/t_net.sh
GD=${GD:-/tmp/claude-0/-home-user-tokyo-neon-ios/d5c2ce40-5e85-5c0a-a708-d4259cf36778/scratchpad/godot/Godot_v4.7-stable_linux.x86_64}
cd "$(dirname "$0")/.."
OUT=${OUT:-/tmp/tn_net};mkdir -p $OUT
PORT=8099 node server/relay.js >$OUT/relay.log 2>&1 &
RP=$!
sleep 1
TN_ROLE=host TN_RELAY=ws://127.0.0.1:8099 timeout 400 stdbuf -oL $GD --headless --path . res://dev/t_net.tscn >$OUT/host.log 2>&1 &
H=$!
TN_ROLE=join TN_RELAY=ws://127.0.0.1:8099 timeout 400 stdbuf -oL $GD --headless --path . res://dev/t_net.tscn >$OUT/join.log 2>&1 &
J=$!
wait $H;wait $J
kill $RP 2>/dev/null
grep -hE "PASS|FAIL|SUMMARY|SCRIPT ERROR|ERROR:" $OUT/host.log $OUT/join.log | grep -v "alsa\|ALSA"
