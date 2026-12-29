#!/usr/bin/env bash

set -u
ROOT="${XDG_DATA_HOME:-$HOME/.local/share}/qs-clip"
H="$ROOT/h"
P="$ROOT/p"
T="$ROOT/tmp"
MAX="${QS_CLIP_MAX:-100}"
mkdir -p "$H" "$P" "$T"

safe_id() { case "$1" in ""|*/*) exit 1 ;; esac; }

ext_of() {
    case "$(head -c 8 "$1" | od -An -tx1 | tr -d ' \n')" in
        89504e47*) echo png ;;
        ffd8ff*)   echo jpg ;;
        47494638*) echo gif ;;
        424d*)     echo bmp ;;
        52494646*) echo webp ;;
        *)         echo img ;;
    esac
}

mime_of() {
    case "${1##*.}" in
        txt)  echo "text/plain" ;;
        jpg)  echo "image/jpeg" ;;
        gif)  echo "image/gif" ;;
        bmp)  echo "image/bmp" ;;
        webp) echo "image/webp" ;;
        *)    echo "image/png" ;;
    esac
}

store() {
    local kind="${1:-text}" tmp ext sum
    case "${CLIPBOARD_STATE:-data}" in
        clear|nil|sensitive) cat > /dev/null; exit 0 ;;
    esac

    tmp="$(mktemp "$T/in.XXXXXX")"
    cat > "$tmp"
    if [ ! -s "$tmp" ]; then rm -f "$tmp"; exit 0; fi

    if [ "$kind" = image ]; then
        ext="$(ext_of "$tmp")"
    else
        if ! grep -q '[^[:space:]]' "$tmp"; then rm -f "$tmp"; exit 0; fi
        ext=txt
    fi

    sum="$(md5sum < "$tmp" | cut -c1-12)"

    exec 9> "$ROOT/lock"
    command -v flock > /dev/null && flock 9

    if compgen -G "$P/*-$sum.*" > /dev/null; then rm -f "$tmp"; exit 0; fi
    rm -f "$H"/*-"$sum".* 2> /dev/null

    mv "$tmp" "$H/$(date +%s%N)-$sum.$ext"

    ls -1 "$H" | sort | head -n -"$MAX" | while read -r f; do rm -f "$H/$f"; done
}

list() {
    local pin d f ext kind prev sum i bytes name
    local -a files
    local -A seen=() size=()
    for pin in 1 0; do
        d="$H"
        [ "$pin" = 1 ] && d="$P"
        files=()
        for f in "$d"/*; do [ -e "$f" ] && files+=("${f##*/}"); done
        [ "${#files[@]}" -gt 0 ] || continue
        size=()
        while read -r bytes name; do size["${name##*/}"]="$bytes"; done < <(stat -c '%s %n' "$d"/* 2> /dev/null)
        for (( i = ${#files[@]} - 1; i >= 0; i-- )); do
            f="${files[$i]}"
            sum="${f#*-}"; sum="${sum%.*}"
            [ -n "${seen[$sum]:-}" ] && continue
            seen[$sum]=1
            ext="${f##*.}"
            if [ "$ext" = txt ]; then
                kind=text
                prev=""
                IFS= read -r -d '' -n 800 prev < "$d/$f" 2> /dev/null || true
                while [[ "$prev" == *$'\n' ]]; do prev="${prev%$'\n'}"; done
                prev="${prev//\\/\\\\}"
                prev="${prev//$'\t'/\\t}"
                prev="${prev//$'\r'/}"
                prev="${prev//$'\n'/\\n}"
            else
                kind=image
                prev=""
            fi
            printf '%s\t%s\t%s\t%s\t%s\t%s\n' "$pin" "$f" "$kind" "${size[$f]:-0}" "$d/$f" "$prev"
        done
    done
}

copy() {
    local f
    safe_id "$1"
    if [ -f "$P/$1" ]; then f="$P/$1"
    elif [ -f "$H/$1" ]; then f="$H/$1"
    else exit 1; fi
    wl-copy --type "$(mime_of "$f")" < "$f" > /dev/null 2>&1
}

pin() {
    safe_id "$1"
    [ -f "$H/$1" ] || exit 0
    mv "$H/$1" "$P/$(date +%s%N)-${1#*-}"
}

unpin() {
    safe_id "$1"
    [ -f "$P/$1" ] || exit 0
    mv "$P/$1" "$H/$(date +%s%N)-${1#*-}"
}

del() {
    safe_id "$1"
    rm -f "$H/$1" "$P/$1"
}

wipe() {
    rm -f "$H"/* 2> /dev/null
    wl-copy --clear > /dev/null 2>&1
    exit 0
}

cmd="${1:-}"
shift || true
case "$cmd" in
    store) store "${1:-text}" ;;
    list)  list ;;
    copy)  copy "${1:-}" ;;
    pin)   pin "${1:-}" ;;
    unpin) unpin "${1:-}" ;;
    del)   del "${1:-}" ;;
    wipe)  wipe ;;
    *)     echo "usage: clip.sh store|list|copy|pin|unpin|del|wipe" >&2; exit 2 ;;
esac
