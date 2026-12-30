#!/bin/sh
# Whole games between four peoples, in 4 parallel parts. Usage: tests/balance.sh [first seed] [games per part] [size] [length]
cd "$(dirname "$0")/.." || exit 1
d=$(mktemp -d); n=${2:-3}; f=${1:-1}
for k in 0 1 2 3; do timeout 110 "${GODOT:-godot}" --headless -s tests/sim.gd -- $((f + k * n)) $n ${3:-small} ${4:-standard} > "$d/$k" 2>&1 & done
wait; cat "$d"/* | python3 tests/tally.py; rm -r "$d"
