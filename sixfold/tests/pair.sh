#!/bin/sh
# Skill against skill, in 4 parallel parts. Usage: tests/pair.sh 0,2 [quick|standard] [games per part] [first seed]
cd "$(dirname "$0")/.." || exit 1
d=$(mktemp -d); n=${3:-6}; f=${4:-100}
for k in 0 1 2 3; do timeout 110 "${GODOT:-godot}" --headless -s tests/sim.gd -- $((f + k * n)) $n small ${2:-quick} "$1" > "$d/$k" 2>&1 & done
wait; cat "$d"/* | python3 tests/tally.py; rm -r "$d"
