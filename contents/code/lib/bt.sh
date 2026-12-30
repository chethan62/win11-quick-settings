#!/bin/sh
agent_ensure() {
    [ -r "$AGENT" ] && [ -x /usr/bin/python3 ] || return 0
    pgrep -u "$(id -u)" -f "$AGENT" >/dev/null 2>&1 && return 0
    setsid -f /usr/bin/python3 "$AGENT" >/dev/null 2>&1 </dev/null || return 0
    sleep 0.4
}
qs_bt() {
        if [ "$1" = on ]; then
            rfkill unblock bluetooth 2>/dev/null
            timeout 5 bluetoothctl power on
            agent_ensure
        else
            timeout 5 bluetoothctl power off
        fi 
}

qs_btlist() {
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
        fi 
}

qs_btscan() {
 agent_ensure; timeout 10 bluetoothctl --timeout 8 scan on >/dev/null 2>&1 
}

qs_btconnect() {
        agent_ensure
        timeout 20 bluetoothctl connect "$1" >/dev/null 2>&1 || {
            timeout 20 bluetoothctl pair "$1" >/dev/null 2>&1
            timeout 20 bluetoothctl connect "$1" >/dev/null 2>&1
        } 
}

qs_btdisconnect() {
 timeout 10 bluetoothctl disconnect "$1" >/dev/null 2>&1 
}

