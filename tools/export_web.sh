#!/bin/sh
# Rebuilds the browser version that the server hands out. Needs Godot 4.8, its web export templates and Node.
# Usage: tools/export_web.sh [path to godot]
set -e
cd "$(dirname "$0")/.."
GODOT="${1:-godot}"
OLD="$(mktemp -d)"
cp server/public/index.wasm.br "$OLD/" 2>/dev/null || true
rm -rf server/public
mkdir -p server/public
"$GODOT" --headless --path . --import
"$GODOT" --headless --path . -s tools/bake_models.gd
"$GODOT" --headless --path . --export-release Web
rm -f server/public/*.import
node tools/brotli.js server/public "$OLD/index.wasm.br"
gzip -9n server/public/index.wasm server/public/index.pck server/public/index.js
rm -rf "$OLD"
ls -l server/public
