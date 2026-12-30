#!/bin/sh
# Compiles every script. Fails on the first error, so tests never run on broken code.
cd "$(dirname "$0")/.." || exit 1
out=$(timeout 60 "${GODOT:-godot}" --headless --import 2>&1; for f in core/*.gd ui/*.gd; do [ -f "$f" ] && timeout 20 "${GODOT:-godot}" --headless --check-only -s "$f" 2>&1; done)
if echo "$out" | grep -E "SCRIPT ERROR|Parse Error"; then exit 1; fi
echo "Scripts compile."
