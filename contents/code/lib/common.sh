#!/bin/sh
# Shared helpers for qs.sh modules.
has() { command -v "$1" >/dev/null 2>&1; }
SB=org.kde.ScreenBrightness
AGENT="$DIR/bt-agent.py"
