#!/bin/sh
# Force the built-in analog sink onto the headphone port and make it default.
# Needed on laptops whose HDA jack-detect reports the headphone pin as
# "unavailable" even when the analog output should be used.
SINK=alsa_output.pci-0000_00_1f.3.analog-stereo
CARD=alsa_card.pci-0000_01_00.1
i=0
while [ $i -lt 30 ]; do
    pactl info >/dev/null 2>&1 || { sleep 0.5; i=$((i+1)); continue; }
    pactl set-card-profile "$CARD" off 2>/dev/null || true
    if pactl set-sink-port "$SINK" analog-output-headphones 2>/dev/null; then
        pactl set-default-sink "$SINK" >/dev/null 2>&1 || true
        pactl set-sink-mute "$SINK" 0 >/dev/null 2>&1 || true
        exit 0
    fi
    sleep 0.5
    i=$((i+1))
done
exit 1
