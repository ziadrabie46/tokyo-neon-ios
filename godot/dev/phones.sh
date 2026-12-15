#!/bin/bash
# dev: run the phone-size screenshot pass for one size.  usage: dev/phones.sh <tag> <W> <H> [safe_l,safe_r]
cd "$(dirname "$0")/.."
TN_SAFE=${4:-} TAG=$1 TN_TOUCH=1 TN_CSSH=$3 dev/run.sh res://dev/shot_phones.tscn 600 ${2}x${3} > /tmp/ph_$1.log 2>&1
