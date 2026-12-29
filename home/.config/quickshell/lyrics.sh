#!/bin/sh
d="${XDG_CACHE_HOME:-$HOME/.cache}/qs-lyrics"
mkdir -p "$d"
f="$d/$(printf '%s\n%s' "$1" "$2" | md5sum | cut -c1-16).json"
if [ ! -s "$f" ]; then
    api=https://lrclib.net/api
    ua="qs-lyrics (quickshell)"
    curl -sfG --max-time 8 -A "$ua" --data-urlencode "artist_name=$1" --data-urlencode "track_name=$2" \
        --data-urlencode "album_name=$3" --data-urlencode "duration=$4" "$api/get" > "$f.tmp" \
    || curl -sfG --max-time 8 -A "$ua" --data-urlencode "artist_name=$1" --data-urlencode "track_name=$2" \
        "$api/search" > "$f.tmp"
    if [ -s "$f.tmp" ] && [ "$(head -c 2 "$f.tmp")" != "[]" ]; then mv "$f.tmp" "$f"; else rm -f "$f.tmp"; fi
fi
[ -s "$f" ] && cat "$f"
