#!/bin/sh
# Win11 Quick Settings helper: read state, perform actions. Usage: qs.sh <cmd> [arg]
has() { command -v "$1" >/dev/null 2>&1; }

SB=org.kde.ScreenBrightness
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
AGENT="$DIR/bt-agent.py"
# Register the pairing agent once per session so bluetoothctl pair/connect can
# answer prompts instead of failing with org.bluez.Error.AuthenticationRejected.
agent_ensure() {
    [ -r "$AGENT" ] && [ -x /usr/bin/python3 ] || return 0
    pgrep -u "$(id -u)" -f "$AGENT" >/dev/null 2>&1 && return 0
    setsid -f /usr/bin/python3 "$AGENT" >/dev/null 2>&1 </dev/null || return 0
    sleep 0.4
}
displays() {
    busctl --user get-property $SB /org/kde/ScreenBrightness $SB DisplaysDBusNames 2>/dev/null \
        | tr ' ' '\n' | sed -n 's/^"\(.*\)"$/\1/p'
}
dprop() {
    busctl --user get-property $SB "/org/kde/ScreenBrightness/$1" $SB.Display "$2" 2>/dev/null \
        | awk '{print $2}'
}

state() {
    if has nmcli; then
        echo nethw=1
        nmcli -t -f TYPE device 2>/dev/null | grep -qx wifi && echo wifihw=1 || echo wifihw=0
        [ "$(nmcli radio wifi 2>/dev/null)" = enabled ] && echo wifi=1 || echo wifi=0
        [ "$(nmcli -t -f WIFI,WWAN radio 2>/dev/null)" = "disabled:disabled" ] && echo airplane=1 || echo airplane=0
        echo airplanehw=1
        echo "net=$(nmcli -t -f TYPE,NAME connection show --active 2>/dev/null \
            | grep -E '^(802-3-ethernet|802-11-wireless|gsm|bluetooth):' | head -n1)"
    else
        echo nethw=0; echo wifihw=0; echo airplanehw=0
    fi

    if has bluetoothctl; then
        out=$(timeout 2 bluetoothctl show 2>/dev/null)
        echo "$out" | grep -q '^Controller' && echo bthw=1 || echo bthw=0
        echo "$out" | grep -q 'Powered: yes' && echo bt=1 || echo bt=0
    else
        echo bthw=0
    fi

    if has kreadconfig6; then
        [ "$(kreadconfig6 --file kwinrc --group NightColor --key Active --default false)" = true ] \
            && echo night=1 || echo night=0
        bg=$(kreadconfig6 --file kdeglobals --group Colors:Window --key BackgroundNormal)
        lum=$(echo "$bg" | awk -F, '{ if (NF==3) print 0.299*$1+0.587*$2+0.114*$3; else print 255 }')
        echo "$lum" | awk '{ if ($1 < 128) print "dark=1"; else print "dark=0" }'
    fi

    if has powerprofilesctl; then
        echo saverhw=1
        [ "$(powerprofilesctl get 2>/dev/null)" = power-saver ] && echo saver=1 || echo saver=0
    else
        echo saverhw=0
    fi

    d=$(displays | head -n1)
    if [ -n "$d" ]; then
        b=$(dprop "$d" Brightness); m=$(dprop "$d" MaxBrightness)
        if [ -n "$b" ] && [ -n "$m" ] && [ "$m" -gt 0 ] 2>/dev/null; then
            echo brighthw=1
            echo "bright=$(( (b * 100 + m / 2) / m ))"
        else
            echo brighthw=0
        fi
    else
        echo brighthw=0
    fi

    for p in /sys/class/power_supply/BAT*; do
        if [ -r "$p/capacity" ]; then
            echo "bat=$(cat "$p/capacity")"
            case "$(cat "$p/status" 2>/dev/null)" in
                Charging|Full) echo charging=1 ;;
                *) echo charging=0 ;;
            esac
            break
        fi
    done

    if has wpctl; then
        v=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
        if [ -z "$v" ] && has pactl; then
            pv=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null | grep -oE '[0-9]+%' | head -n1 | tr -d '%')
            if [ -n "$pv" ]; then
                v="Volume: $(awk "BEGIN { printf \"%.2f\", $pv / 100 }")"
                [ "$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null)" = "Mute: yes" ] && v="$v [MUTED]"
            fi
        fi
        if [ -n "$v" ]; then
            echo "vol=$(echo "$v" | awk '{print $2}')"
            case "$v" in *MUTED*) echo mute=1 ;; *) echo mute=0 ;; esac
        fi
        m=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)
        if [ -z "$m" ] && has pactl; then
            pv=$(pactl get-source-volume @DEFAULT_SOURCE@ 2>/dev/null | grep -oE '[0-9]+%' | head -n1 | tr -d '%')
            if [ -n "$pv" ]; then
                m="Volume: $(awk "BEGIN { printf \"%.2f\", $pv / 100 }")"
                [ "$(pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null)" = "Mute: yes" ] && m="$m [MUTED]"
            fi
        fi
        if [ -n "$m" ]; then
            echo "micvol=$(echo "$m" | awk '{print $2}')"
            case "$m" in *MUTED*) echo micmute=1 ;; *) echo micmute=0 ;; esac
        fi
    fi

}

case "$1" in
    state) state ;;
    wifi) nmcli radio wifi "$2" ;;
    wifilist)
        if has nmcli && [ "$(nmcli radio wifi 2>/dev/null)" = enabled ]; then
            nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan yes 2>/dev/null \
            | while IFS=: read -r use ssid signal sec; do
                [ -n "$ssid" ] || continue
                u=0; [ "$use" = "*" ] && u=1
                printf '%s\t%s\t%s\t%s\n' "$u" "$signal" "$sec" "$ssid"
            done | sort -t "$(printf '\t')" -k2,2nr
        fi ;;
    wifidisconnect) nmcli connection down id "$2" >/dev/null 2>&1 ;;
    wifisaved)
        if has nmcli; then
            nmcli -t -f NAME,TYPE connection show 2>/dev/null \
                | awk -F: '$2 == "802-11-wireless" { print $1 }'
        fi ;;
    wifisavedconnect) nmcli -w 20 connection up id "$2" >/dev/null 2>&1 ;;
    wififorget) nmcli connection delete id "$2" >/dev/null 2>&1 ;;
    wificonnect)
        ssid="$2"; pass="$3"
        if [ -n "$pass" ]; then
            nmcli -w 30 device wifi connect "$ssid" password "$pass" >/dev/null 2>&1
        else
            # Open networks only; secured networks always pass a password from
            # the QS prompt so NetworkManager never has to unlock KDE Wallet.
            nmcli -w 30 device wifi connect "$ssid" >/dev/null 2>&1
        fi ;;
    wifioff) nmcli radio wifi off >/dev/null 2>&1 ;;
    bt)
        if [ "$2" = on ]; then
            rfkill unblock bluetooth 2>/dev/null
            timeout 5 bluetoothctl power on
            agent_ensure
        else
            timeout 5 bluetoothctl power off
        fi ;;
    btlist)
        if has bluetoothctl; then
            paired=$(timeout 3 bluetoothctl devices Paired 2>/dev/null)
            conn=$(timeout 3 bluetoothctl devices Connected 2>/dev/null)
            timeout 3 bluetoothctl devices 2>/dev/null | while read -r tag addr rest; do
                [ "$tag" = "Device" ] || continue
                cf=0; pf=0
                printf '%s\n' "$conn" | grep -q "^Device $addr" && cf=1
                printf '%s\n' "$paired" | grep -q "^Device $addr" && pf=1
                [ -n "$rest" ] || rest="$addr"
                printf '%s\t%s\t%s\t%s\n' "$addr" "$rest" "$cf" "$pf"
            done | sort -t "$(printf '\t')" -k3,3nr -k4,4nr -k2,2
        fi ;;
    btscan) agent_ensure; timeout 10 bluetoothctl --timeout 8 scan on >/dev/null 2>&1 ;;
    btconnect)
        agent_ensure
        timeout 20 bluetoothctl connect "$2" >/dev/null 2>&1 || {
            timeout 20 bluetoothctl pair "$2" >/dev/null 2>&1
            timeout 20 bluetoothctl connect "$2" >/dev/null 2>&1
        } ;;
    btdisconnect) timeout 10 bluetoothctl disconnect "$2" >/dev/null 2>&1 ;;
    airplane)
        if [ "$2" = on ]; then
            nmcli radio all off
            timeout 5 bluetoothctl power off >/dev/null 2>&1
        else
            nmcli radio all on
            rfkill unblock all 2>/dev/null
        fi ;;
    night)
        v=false; [ "$2" = on ] && v=true
        kwriteconfig6 --notify --file kwinrc --group NightColor --key Active "$v"
        busctl --user call org.kde.KWin /KWin org.kde.KWin reconfigure >/dev/null 2>&1 ;;
    scheme) plasma-apply-colorscheme "$2" ;;
    saver)
        if [ "$2" = on ]; then powerprofilesctl set power-saver; else powerprofilesctl set balanced; fi ;;
    profiles)
        if has powerprofilesctl; then
            powerprofilesctl list 2>/dev/null | awk '
                /^[ *]+[a-z-]+:$/ {
                    line = $0
                    act = (line ~ /^\*/) ? 1 : 0
                    sub(/^[ *]+/, "", line)
                    sub(/:$/, "", line)
                    print line "\t" act
                }' 
        fi ;;
    profile) powerprofilesctl set "$2" >/dev/null 2>&1 ;;
    brightness)
        pct=$2
        for d in $(displays); do
            m=$(dprop "$d" MaxBrightness)
            [ -n "$m" ] || continue
            busctl --user call $SB "/org/kde/ScreenBrightness/$d" $SB.Display SetBrightness iu $(( pct * m / 100 )) 1
        done ;;
    vol)
        cur=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
        if [ -n "$cur" ]; then
            wpctl set-volume @DEFAULT_AUDIO_SINK@ "$2%"
        else
            pactl set-sink-volume @DEFAULT_SINK@ "$2%" >/dev/null
        fi ;;
    mute)
        cur=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
        if [ -n "$cur" ]; then
            wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
        else
            pactl set-sink-mute @DEFAULT_SINK@ toggle >/dev/null
        fi ;;
    micmute) wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle ;;
    micvol)
        cur=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)
        if [ -n "$cur" ]; then
            wpctl set-volume @DEFAULT_AUDIO_SOURCE@ "$2%"
        else
            pactl set-source-volume @DEFAULT_SOURCE@ "$2%" >/dev/null
        fi ;;
    audiolist)
        def=$(pactl get-default-sink 2>/dev/null)
        pactl list sinks 2>/dev/null | awk -v def="$def" '
            function emit() {
                if (id != "") {
                    gsub(/\t/, " ", name); gsub(/\t/, " ", desc)
                    if (name ~ /hdmi|digital|displayport/) icon = "video-display"
                    else if (name ~ /bluez/) icon = (desc ~ /head|phone/ ? "audio-headphones" : "audio-speakers")
                    else if (icon == "" || icon == "audio-card-analog") icon = "audio-speakers"
                    print "sink\t" id "\t" name "\t" desc "\t" (name == def ? 1 : 0) "\t" icon
                }
            }
            /^Sink #/ { id = substr($2, 2); icon = "" }
            /^\tName: / { name = substr($0, 8) }
            /^\tDescription: / { desc = substr($0, 15) }
            /^\t\tdevice\.icon_name = / { icon = substr($0, 23); gsub(/^"|"$/, "", icon) }
            /^$/ { emit(); id = "" }
            END { emit() }'
        pactl list sink-inputs 2>/dev/null | awk '
            function emit() {
                if (id != "") {
                    app = (app != "" ? app : (media != "" ? media : "Unknown"))
                    if (icon == "") icon = bin
                    gsub(/\t/, " ", app)
                    print "stream\t" id "\t" sink "\t" app "\t" vol "\t" mute "\t" icon
                }
            }
            /^Sink Input #/ { id = substr($3, 2); sink = ""; app = ""; media = ""; icon = ""
                bin = ""; vol = 100; mute = 0 }
            /^\tSink: / { sink = substr($0, 8) }
            /^\tMute: / { mute = ($2 == "yes") ? 1 : 0 }
            /^\tVolume: / { if (match($0, /[0-9]+%/)) { vol = substr($0, RSTART, RLENGTH-1) } }
            /^\t\tapplication\.name = / { app = substr($0, 22); gsub(/^"|"$/, "", app) }
            /^\t\tapplication\.icon_name = / { icon = substr($0, 28); gsub(/^"|"$/, "", icon) }
            /^\t\tapplication\.process\.binary = / { bin = substr($0, 33); gsub(/^"|"$/, "", bin) }
            /^\t\tmedia\.name = / { media = substr($0, 16); gsub(/^"|"$/, "", media) }
            /^$/ { emit(); id = "" }
            END { emit() }'
        defsrc=$(pactl get-default-source 2>/dev/null)
        pactl list sources 2>/dev/null | awk -v def="$defsrc" '
            function emit() {
                if (id != "" && name !~ /\.monitor$/) {
                    gsub(/\t/, " ", name); gsub(/\t/, " ", desc)
                    if (icon !~ /microphone|headset/) icon = "audio-input-microphone"
                    print "source\t" id "\t" name "\t" desc "\t" (name == def ? 1 : 0) "\t" icon
                }
                id = ""
            }
            /^Source #/ { id = substr($2, 2); icon = "" }
            /^\tName: / { name = substr($0, 8) }
            /^\tDescription: / { desc = substr($0, 15) }
            /^\t\tdevice\.icon_name = / { icon = substr($0, 23); gsub(/^"|"$/, "", icon) }
            /^$/ { emit() }
            END { emit() }'
        pactl list source-outputs 2>/dev/null | awk '
            function emit() {
                if (id != "") {
                    app = (app != "" ? app : (media != "" ? media : "Unknown"))
                    if (icon == "" && bin !~ /^(parec|pacat|pw-record|pw-cat|arecord)$/) icon = bin
                    gsub(/\t/, " ", app)
                    print "recstream\t" id "\t" src "\t" app "\t" vol "\t" mute "\t" icon
                }
            }
            /^Source Output #/ { id = substr($3, 2); src = ""; app = ""; media = ""; icon = ""
                bin = ""; vol = 100; mute = 0 }
            /^\tSource: / { src = substr($0, 10) }
            /^\tMute: / { mute = ($2 == "yes") ? 1 : 0 }
            /^\tVolume: / { if (match($0, /[0-9]+%/)) { vol = substr($0, RSTART, RLENGTH-1) } }
            /^\t\tapplication\.name = / { app = substr($0, 22); gsub(/^"|"$/, "", app) }
            /^\t\tapplication\.icon_name = / { icon = substr($0, 28); gsub(/^"|"$/, "", icon) }
            /^\t\tapplication\.process\.binary = / { bin = substr($0, 33); gsub(/^"|"$/, "", bin) }
            /^\t\tmedia\.name = / { media = substr($0, 16); gsub(/^"|"$/, "", media) }
            /^$/ { emit(); id = "" }
            END { emit() }' ;;
    setsink)
        # Switch default sink; move streams that were on the old default along with it.
        old=$(pactl get-default-sink 2>/dev/null)
        oldidx=$(pactl list sinks short 2>/dev/null | awk -v n="$old" '$2 == n { print $1; exit }')
        pactl set-default-sink "$2" >/dev/null 2>&1
        if [ -n "$oldidx" ]; then
            pactl list sink-inputs short 2>/dev/null | awk -v s="$oldidx" '$2 == s { print $1 }' \
                | while read -r i; do pactl move-sink-input "$i" "$2" >/dev/null 2>&1; done
        fi ;;
    movesink) pactl move-sink-input "$2" "$3" >/dev/null 2>&1 ;;
    moveall) pactl list sink-inputs short 2>/dev/null | awk '{ print $1 }' \
        | while read -r i; do pactl move-sink-input "$i" "$2" >/dev/null 2>&1; done ;;
    streamvol) pactl set-sink-input-volume "$2" "${3}%" >/dev/null 2>&1 ;;
    streammute) pactl set-sink-input-mute "$2" toggle >/dev/null 2>&1 ;;
    setsource)
        # Switch default source; move recording streams that were on the old default.
        old=$(pactl get-default-source 2>/dev/null)
        oldidx=$(pactl list sources short 2>/dev/null | awk -v n="$old" '$2 == n { print $1; exit }')
        pactl set-default-source "$2" >/dev/null 2>&1
        if [ -n "$oldidx" ]; then
            pactl list source-outputs short 2>/dev/null | awk -v s="$oldidx" '$2 == s { print $1 }' \
                | while read -r i; do pactl move-source-output "$i" "$2" >/dev/null 2>&1; done
        fi ;;
    movesourceoutput) pactl move-source-output "$2" "$3" >/dev/null 2>&1 ;;
    recvol) pactl set-source-output-volume "$2" "${3}%" >/dev/null 2>&1 ;;
    recmute) pactl set-source-output-mute "$2" toggle >/dev/null 2>&1 ;;
    shot)
        case "$2" in
            f) spectacle -f ;;
            a) spectacle -a ;;
            m) spectacle -m ;;
            *) spectacle -r ;;
        esac ;;
    launch) setsid -f sh -c "$2" >/dev/null 2>&1 </dev/null ;;
    logout) busctl --user call org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt promptAll ;;
esac
