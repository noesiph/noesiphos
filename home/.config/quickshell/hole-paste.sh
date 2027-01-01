#!/usr/bin/env bash
types=$(wl-paste --list-types 2>/dev/null) || { echo "nothing copied" >&2; exit 1; }
has() { grep -qiE "$1" <<<"$types"; }
if has '^text/uri-list$' && ! has '^text/html|moz|chromium'; then
	out=$(wl-paste --no-newline --type text/uri-list | tr -d '\r' | grep -iE '^file:///')
	if [ -n "$out" ] && { [ "$1" != auto ] || [ "$out" = "$(tr -d '\r' < "$XDG_RUNTIME_DIR/yazi-copied" 2>/dev/null)" ]; }; then echo "$out"; exit; fi
fi
has '^image/png$' || { echo "no files copied" >&2; exit 1; }
dir=${XDG_CACHE_HOME:-$HOME/.cache}/blackhole
mkdir -p "$dir" && d=$(mktemp -d "$dir/XXXXXXXX") || exit 1
f=$d/picture-$(date +%H%M%S).png
timeout 5 wl-paste --type image/png > "$f"
from=$(cat "$XDG_RUNTIME_DIR/yazi-copied" 2>/dev/null)
if [ -n "$from" ] && cmp -s -- "$from" "$f"; then rm -r -- "$d"; f=$from
elif [ "$1" = auto ] || [ ! -s "$f" ]; then rm -r -- "$d"; echo "no files copied" >&2; exit 1; fi
python3 -I -c 'import sys, pathlib; print(pathlib.Path(sys.argv[1]).as_uri())' "$f"
