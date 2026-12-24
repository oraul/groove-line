#!/bin/sh
# Runs one headless test (tests/NAME.gd) or, with no argument, all of them.
cd "$(dirname "$0")/.."
status=0
if [ -n "$1" ]; then names="$1"; else names=$(ls tests/*.gd | xargs -n1 basename | sed 's/\.gd$//'); fi
for n in $names; do
  godot --headless --path . -- --test="$n" 2>&1 | grep -vE "Godot Engine|^$" || true
  godot --headless --path . -- --test="$n" >/dev/null 2>&1 || status=1
done
exit $status
