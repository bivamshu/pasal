#!/bin/sh
# Builds the browser version into build/web.
cd "$(dirname "$0")/.." && mkdir -p build/web
/d/tools/godot-4.8/Godot_v4.8-stable_win64_console.exe --headless --path . --export-release Web build/web/index.html 2>&1 | grep -E 'ERROR|SCRIPT|Parse' ; ls -la build/web/index.pck
