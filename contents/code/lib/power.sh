#!/bin/sh
qs_saver() {
        if [ "$1" = on ]; then powerprofilesctl set power-saver; else powerprofilesctl set balanced; fi 
}

qs_profiles() {
        if has powerprofilesctl; then
            powerprofilesctl list 2>/dev/null | awk '
                /^[ *]+[a-z-]+:$/ {
                    line = $0
                    act = (line ~ /^\*/) ? 1 : 0
                    sub(/^[ *]+/, "", line)
                    sub(/:$/, "", line)
                    print line "\t" act
                }' 
        fi 
}

qs_profile() {
 powerprofilesctl set "$1" >/dev/null 2>&1 
}

