#!/bin/sh
# Win11 Quick Settings helper: read state, perform actions. Usage: qs.sh <cmd> [arg]
has() { command -v "$1" >/dev/null 2>&1; }

SB=org.kde.ScreenBrightness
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
        if [ -n "$m" ]; then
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
        else
            timeout 5 bluetoothctl power off
        fi ;;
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
    shot) spectacle -r ;;
    launch) setsid -f sh -c "$2" >/dev/null 2>&1 </dev/null ;;
    logout) busctl --user call org.kde.LogoutPrompt /LogoutPrompt org.kde.LogoutPrompt promptAll ;;
esac
