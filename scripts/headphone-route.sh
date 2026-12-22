#!/bin/sh
# Route the built-in analog sink to headphones when HDA jack-detect reports the
# headphone port available; otherwise fall back to the speaker port so playback
# still has a valid WirePlumber default node (an unavailable active port makes
# WirePlumber drop the default sink and breaks client playback).
SINK=alsa_output.pci-0000_00_1f.3.analog-stereo
CARD=alsa_card.pci-0000_01_00.1
i=0
while [ $i -lt 30 ]; do
    pactl info >/dev/null 2>&1 || { sleep 0.5; i=$((i+1)); continue; }
    pactl set-card-profile "$CARD" off 2>/dev/null || true
    port=$(pactl list sinks 2>/dev/null | awk -v s="$SINK" '
        $1 == "Name:" { cur = $2; inport = "" }
        cur == s && $1 == "analog-output-headphones:" { inport = "hp" }
        cur == s && inport == "hp" && $0 ~ /not available/ { inport = "no" }
        cur == s && inport == "hp" && /^\s*analog-output-headphones:/ { hp = ($0 !~ /not available/) }
        END { print (hp ? "analog-output-headphones" : "analog-output-speaker") }')
    if pactl set-sink-port "$SINK" "$port" 2>/dev/null; then
        pactl set-default-sink "$SINK" >/dev/null 2>&1 || true
        pactl set-sink-mute "$SINK" 0 >/dev/null 2>&1 || true
        exit 0
    fi
    sleep 0.5
    i=$((i+1))
done
exit 1
