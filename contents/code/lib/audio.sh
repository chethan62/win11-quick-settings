#!/bin/sh
qs_vol() {
        cur=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
        if [ -n "$cur" ]; then
            wpctl set-volume @DEFAULT_AUDIO_SINK@ "$1%"
        else
            pactl set-sink-volume @DEFAULT_SINK@ "$1%" >/dev/null
        fi 
}

qs_mute() {
        cur=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null)
        if [ -n "$cur" ]; then
            wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle
        else
            pactl set-sink-mute @DEFAULT_SINK@ toggle >/dev/null
        fi 
}

qs_micmute() {
 wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle 
}

qs_micvol() {
        cur=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null)
        if [ -n "$cur" ]; then
            wpctl set-volume @DEFAULT_AUDIO_SOURCE@ "$1%"
        else
            pactl set-source-volume @DEFAULT_SOURCE@ "$1%" >/dev/null
        fi 
}

qs_audiolist() {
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
            END { emit() }' 
}

qs_setsink() {
        # Switch default sink; move streams that were on the old default along with it.
        old=$(pactl get-default-sink 2>/dev/null)
        oldidx=$(pactl list sinks short 2>/dev/null | awk -v n="$old" '$2 == n { print $1; exit }')
        pactl set-default-sink "$1" >/dev/null 2>&1
        if [ -n "$oldidx" ]; then
            pactl list sink-inputs short 2>/dev/null | awk -v s="$oldidx" '$2 == s { print $1 }' \
                | while read -r i; do pactl move-sink-input "$i" "$1" >/dev/null 2>&1; done
        fi 
}

qs_movesink() {
 pactl move-sink-input "$1" "$2" >/dev/null 2>&1 
}

qs_moveall() {
 pactl list sink-inputs short 2>/dev/null | awk '{ print $1 }' \
        | while read -r i; do pactl move-sink-input "$i" "$1" >/dev/null 2>&1; done 
}

qs_streamvol() {
 pactl set-sink-input-volume "$1" "${2}%" >/dev/null 2>&1 
}

qs_streammute() {
 pactl set-sink-input-mute "$1" toggle >/dev/null 2>&1 
}

qs_setsource() {
        # Switch default source; move recording streams that were on the old default.
        old=$(pactl get-default-source 2>/dev/null)
        oldidx=$(pactl list sources short 2>/dev/null | awk -v n="$old" '$2 == n { print $1; exit }')
        pactl set-default-source "$1" >/dev/null 2>&1
        if [ -n "$oldidx" ]; then
            pactl list source-outputs short 2>/dev/null | awk -v s="$oldidx" '$2 == s { print $1 }' \
                | while read -r i; do pactl move-source-output "$i" "$1" >/dev/null 2>&1; done
        fi 
}

qs_movesourceoutput() {
 pactl move-source-output "$1" "$2" >/dev/null 2>&1 
}

qs_recvol() {
 pactl set-source-output-volume "$1" "${2}%" >/dev/null 2>&1 
}

qs_recmute() {
 pactl set-source-output-mute "$1" toggle >/dev/null 2>&1 
}

