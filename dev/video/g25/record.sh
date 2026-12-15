#!/bin/bash
# Records the gameplay footage for the online-update promo (Godot Movie Maker, software rendering).
# usage: dev/video/g25/record.sh [out.avi]      env: TR_SEG=1,2 (only those shots)  TR_SNAP=1 (stills in /tmp/tr_*.png)
# needs /tmp/tn_video/g25/durs.json from: WORK=/tmp/tn_video/g25 python3 dev/video/make.py dev/video/g25 vo
cd "$(dirname "$0")/../../../godot"
W=${WORK:-/tmp/tn_video/g25};mkdir -p $W
OUT=${1:-$W/raw.avi}
PORT=8099 node server/relay.js >$W/relay.log 2>&1 &
RP=$!
sleep 1
export TR_DURS=$W/durs.json TN_RELAY=ws://127.0.0.1:8099
GDARGS="--write-movie $OUT --fixed-fps 30" dev/run.sh res://dev/trailer_online.tscn ${TIMEOUT:-3400} 1280x720 | tee ${LOG:-$W/record.log}
kill $RP 2>/dev/null
