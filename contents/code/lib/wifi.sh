#!/bin/sh
qs_wifi() {
 nmcli radio wifi "$1" 
}

qs_wifilist() {
        if has nmcli && [ "$(nmcli radio wifi 2>/dev/null)" = enabled ]; then
            nmcli -t -f IN-USE,SSID,SIGNAL,SECURITY device wifi list --rescan yes 2>/dev/null \
            | while IFS=: read -r use ssid signal sec; do
                [ -n "$ssid" ] || continue
                u=0; [ "$use" = "*" ] && u=1
                printf '%s\t%s\t%s\t%s\n' "$u" "$signal" "$sec" "$ssid"
            done | sort -t "$(printf '\t')" -k2,2nr
        fi 
}

qs_wifidisconnect() {
 nmcli connection down id "$1" >/dev/null 2>&1 
}

qs_wifisaved() {
        if has nmcli; then
            nmcli -t -f NAME,TYPE connection show 2>/dev/null \
                | awk -F: '$2 == "802-11-wireless" { print $1 }'
        fi 
}

qs_wifisavedconnect() {
 nmcli -w 20 connection up id "$1" >/dev/null 2>&1 
}

qs_wififorget() {
 nmcli connection delete id "$1" >/dev/null 2>&1 
}

qs_wificonnect() {
        ssid="$1"; pass="$2"
        if [ -n "$pass" ]; then
            nmcli -w 30 device wifi connect "$ssid" password "$pass" >/dev/null 2>&1
        else
            # Open networks only; secured networks always pass a password from
            # the QS prompt so NetworkManager never has to unlock KDE Wallet.
            nmcli -w 30 device wifi connect "$ssid" >/dev/null 2>&1
        fi 
}

qs_wifioff() {
 nmcli radio wifi off >/dev/null 2>&1 
}

