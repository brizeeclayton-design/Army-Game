#!/bin/sh
# Rebuilds the browser version that the server hands out. Needs Godot 4.8 and its web export templates.
# Usage: tools/export_web.sh [path to godot]
set -e
cd "$(dirname "$0")/.."
GODOT="${1:-godot}"
rm -rf server/public
mkdir -p server/public
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . --export-release Web
rm -f server/public/*.import
gzip -9n server/public/index.wasm server/public/index.pck server/public/index.js
ls -l server/public
