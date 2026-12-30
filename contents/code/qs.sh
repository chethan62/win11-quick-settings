#!/bin/sh
# Win11 Quick Settings helper: read state, perform actions.
# Usage: qs.sh <cmd> [arg]  (commands live in lib/*.sh as qs_<cmd>)
DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)
for _f in "$DIR"/lib/*.sh; do
    [ -r "$_f" ] && . "$_f"
done
cmd=$1
[ $# -gt 0 ] && shift
fn="qs_$cmd"
if command -v "$fn" >/dev/null 2>&1; then
    "$fn" "$@"
else
    echo "qs.sh: unknown command: $cmd" >&2
    exit 2
fi
