#!/bin/sh
# Runs the game on a virtual display and saves a screenshot.
# Usage: tools/shot.sh OUT.png [--scenario=NAME] [--after=SECONDS] [--seed=N]
out="$1"; shift
cd "$(dirname "$0")/.."
xvfb-run -a -s "-screen 0 720x1280x24" godot --path . --rendering-driver opengl3 --resolution 720x1280 -- --shot="$(realpath -m "$out")" "$@" 2>&1 | grep -vE "ALSA|audio|Godot Engine|OpenGL API|^$" 
