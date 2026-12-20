#!/bin/sh
# Build releases/io.github.chethan62.Win11Tray.plasmoid
set -e
cd "$(dirname "$0")"
V=$(sed -n 's/.*"Version": "\([^"]*\)".*/\1/p' metadata.json)
mkdir -p releases
rm -f "releases/io.github.chethan62.Win11Tray.plasmoid"
zip -qr "releases/io.github.chethan62.Win11Tray.plasmoid" metadata.json LICENSE README.md contents -x '*/__pycache__/*'
echo "releases/io.github.chethan62.Win11Tray.plasmoid  v$V"
