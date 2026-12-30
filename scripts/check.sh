#!/bin/sh
set -e
cd "$(dirname "$0")/.."
sh scripts/test-qs.sh
qmllint contents/ui/*.qml
sh build.sh
unzip -t releases/io.github.chethan62.Win11Tray.plasmoid >/dev/null
echo "win11-quick-settings: OK"
