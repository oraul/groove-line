#!/bin/sh
# Builds the web version into docs/ (served by GitHub Pages).
cd "$(dirname "$0")/.."
godot --headless --path . --export-release Web docs/index.html 2>&1 | grep -iE "error|warning" ; ls -la docs | tail -n +2
