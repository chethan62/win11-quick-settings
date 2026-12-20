#!/bin/sh
# Install or update Win11 Quick Settings for the current user.
set -e
cd "$(dirname "$0")"
ID=io.github.chethan62.Win11Tray
if kpackagetool6 -t Plasma/Applet -s "$ID" >/dev/null 2>&1; then
    kpackagetool6 -t Plasma/Applet -u .
    echo "Updated. Restart Plasma:  systemctl --user restart plasma-plasmashell"
else
    kpackagetool6 -t Plasma/Applet -i .
    echo "Installed. Right-click your panel > Add Widgets > Win11 Quick Settings."
fi
