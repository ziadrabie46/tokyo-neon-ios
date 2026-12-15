#!/bin/bash
# dev: screenshots of the online UI.  usage: dev/shot_online.sh <tag> <W> <H> [touch]
cd "$(dirname "$0")/.."
PORT=8097 node server/relay.js >/tmp/relay_shot.log 2>&1 &
RP=$!
sleep 1
if [ "$4" = "touch" ]; then export TN_TOUCH=1 TN_CSSH=$3; fi
TN_RELAY=ws://127.0.0.1:8097 TAG=$1 dev/run.sh res://dev/shot_online.tscn 400 ${2}x${3} > /tmp/on_$1.log 2>&1
kill $RP 2>/dev/null
