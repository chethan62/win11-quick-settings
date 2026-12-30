#!/bin/sh
# Fixture tests for the qs.sh parsers (no audio/network hardware needed).
set -e
cd "$(dirname "$0")/.."

T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT

mkdir -p "$T/bin"
cat > "$T/sinks" <<'EOF'
Sink #57
	Name: alsa_output.pci-0000_00_1f.3.analog-stereo
	Description: Built-in Audio Analog Stereo
		device.icon_name = "audio-card-analog"

Sink #2512
	Name: alsa_output.pci-0000_01_00.1.hdmi-stereo
	Description: TU117 Digital Stereo (HDMI)
		device.icon_name = "audio-card"

EOF
cat > "$T/sink-inputs" <<'EOF'
Sink Input #9749
	Sink: 57
	Mute: no
	Volume: front-left: 65536 / 100%
		application.name = "mpv"
		application.process.binary = "mpv"
		media.name = "tone"

EOF
cat > "$T/sources" <<'EOF'
Source #60
	Name: alsa_input.pci-0000_00_1f.3.analog-stereo
	Description: Built-in Audio Analog Stereo
		device.icon_name = "audio-card-analog"

EOF
cat > "$T/bin/pactl" <<EOF
#!/bin/sh
case "\$1 \$2" in
  "get-default-sink ") echo alsa_output.pci-0000_00_1f.3.analog-stereo ;;
  "get-default-source ") echo alsa_input.pci-0000_00_1f.3.analog-stereo ;;
  "list sinks") cat "$T/sinks" ;;
  "list sink-inputs") cat "$T/sink-inputs" ;;
  "list sources") cat "$T/sources" ;;
  "list source-outputs") : ;;
  "list sinks"*) : ;;
esac
EOF
cat > "$T/bin/nmcli" <<'EOF'
#!/bin/sh
case "$*" in
  "radio wifi") echo enabled ;;
  *"device wifi list"*)
    printf ' :TP-Link_B3B0_5G:82:WPA2\n :OnePiece5G:40:WPA2\n*:OpenCafe:55:\n' ;;
  *"connection show"*) printf 'TP-Link_B3B0_5G:802-11-wireless\nOld_Net:802-11-wireless\neth0:802-3-ethernet\n' ;;
esac
EOF
cat > "$T/bin/powerprofilesctl" <<'EOF'
#!/bin/sh
[ "$1" = list ] && cat <<'EOL'
* performance:
    CpuDriver:	intel_pstate

  balanced:
    CpuDriver:	intel_pstate

  power-saver:
    CpuDriver:	intel_pstate
EOL
[ "$1" = get ] && echo performance
EOF
chmod +x "$T/bin/pactl" "$T/bin/nmcli" "$T/bin/powerprofilesctl"

fail() { echo "FAIL: $1"; exit 1; }

# audiolist: sink + source + stream parsing, default flag and icon mapping
out=$(PATH="$T/bin:$PATH" sh contents/code/qs.sh audiolist)
echo "$out" | grep -q "^sink	57	alsa_output.pci-0000_00_1f.3.analog-stereo	Built-in Audio Analog Stereo	1	audio-speakers$" \
  || fail "analog default sink row"
echo "$out" | grep -q "^sink	2512	alsa_output.pci-0000_01_00.1.hdmi-stereo	TU117 Digital Stereo (HDMI)	0	video-display$" \
  || fail "hdmi sink row"
echo "$out" | grep -q "^source	60	alsa_input.pci-0000_00_1f.3.analog-stereo	Built-in Audio Analog Stereo	1	audio-input-microphone$" \
  || fail "source row"
echo "$out" | grep -q "^stream	9749	57	mpv	100	0	mpv$" || fail "stream row"

# wifilist: tab format, IN-USE flag and signal ordering
out=$(PATH="$T/bin:$PATH" sh contents/code/qs.sh wifilist)
echo "$out" | grep -q "^1	55		OpenCafe$" || fail "wifi connected flag"
echo "$out" | head -1 | grep -q "^0	82	WPA2	TP-Link_B3B0_5G$" || fail "wifi signal order"

# wifisaved: all wifi profiles only
out=$(PATH="$T/bin:$PATH" sh contents/code/qs.sh wifisaved)
echo "$out" | grep -q "^TP-Link_B3B0_5G$" || fail "wifisaved active"
echo "$out" | grep -q "^Old_Net$" || fail "wifisaved old"
echo "$out" | grep -q "eth0" && fail "wifisaved included ethernet" || true

# profiles: active flag on the starred profile
out=$(PATH="$T/bin:$PATH" sh contents/code/qs.sh profiles)
echo "$out" | grep -q "^performance	1$" || fail "profiles active"
echo "$out" | grep -q "^balanced	0$" || fail "profiles balanced"
echo "$out" | grep -q "^power-saver	0$" || fail "profiles saver"

echo "qs.sh parser tests: OK"
