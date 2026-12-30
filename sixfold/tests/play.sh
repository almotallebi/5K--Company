#!/bin/sh
# Plays the real app in landscape and portrait at once. Usage: tests/play.sh outdir [turns]
cd "$(dirname "$0")/.." || exit 1
mkdir -p "$1/landscape" "$1/portrait"
for v in landscape:1688x780 portrait:780x1688; do
  timeout 90 xvfb-run -a -s "-screen 0 1700x1700x24" "${GODOT:-godot}" --path . --audio-driver Dummy --fixed-fps 60 --resolution "${v#*:}" -s tests/play.gd -- "$1/${v%:*}" "${2:-30}" > "$1/${v%:*}.txt" 2>&1 &
done; wait
grep -hE "MISSING|cities after|scout moved|loaded|pinch|fight|SCRIPT ERROR|NO GAME|res://(core|ui)" "$1/landscape.txt" "$1/portrait.txt"
