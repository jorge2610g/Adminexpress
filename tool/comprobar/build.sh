#!/usr/bin/env bash
# Compila el panel con respuestas inventadas para mirarlo en el navegador. No toca el servidor.
set -eu
cd "$(dirname "$0")/../.."
cp tool/comprobar/panel_demo.dart lib/zz_demo.dart
trap 'rm -f lib/zz_demo.dart' EXIT
"${FLUTTER:-flutter}" build web --no-web-resources-cdn --no-tree-shake-icons -O1 -t lib/zz_demo.dart -o tool/comprobar/web
