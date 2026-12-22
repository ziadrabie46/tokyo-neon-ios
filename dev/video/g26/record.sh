#!/bin/bash
# Records the gameplay footage for the street-update promo (Godot Movie Maker, software rendering). No server needed.
# usage: dev/video/g26/record.sh [out.avi]      env: TR_SEG=1,2 (only those shots)  TR_SNAP=<every N frames> (stills in /tmp/ts_*.png)  RES=1280x720
# needs /tmp/tn_video/g26/durs.json from: WORK=/tmp/tn_video/g26 python3 dev/video/make.py dev/video/g26 vo
cd "$(dirname "$0")/../../../godot"
W=${WORK:-/tmp/tn_video/g26};mkdir -p $W
OUT=${1:-$W/raw.avi}
export TR_DURS=$W/durs.json
GDARGS="--write-movie $OUT --fixed-fps 30" dev/run.sh res://dev/trailer_street.tscn ${TIMEOUT:-4800} ${RES:-1280x720} | tee ${LOG:-$W/record.log}
