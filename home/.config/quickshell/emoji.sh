#!/usr/bin/env bash

set -u
CACHE_DIR="${XDG_CACHE_HOME:-$HOME/.cache}/qs-emoji"
DATA_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/qs-emoji"
CACHE="$CACHE_DIR/list.tsv"
RECENT="$DATA_DIR/recent"
PINNED="$DATA_DIR/pinned"
MAX_RECENT="${QS_EMOJI_RECENT:-24}"
mkdir -p "$CACHE_DIR" "$DATA_DIR"

first_existing() {
    local f
    for f in "$@"; do [ -n "$f" ] && [ -r "$f" ] && { echo "$f"; return 0; }; done
    return 1
}

find_test() {
    first_existing "${QS_EMOJI_TEST:-}" \
        /usr/share/unicode/emoji/emoji-test.txt \
        /usr/share/unicode-emoji/emoji-test.txt \
        /usr/share/unicode/emoji-test.txt \
        /usr/share/unicode-data/emoji/emoji-test.txt
}

find_ann() {
    first_existing "${QS_EMOJI_ANN:-}" \
        /usr/share/unicode/cldr/common/annotations/en.xml \
        /usr/share/unicode/cldr/annotations/en.xml \
        /usr/share/cldr/common/annotations/en.xml \
        /usr/share/unicode-cldr/common/annotations/en.xml
}

build() {
    local src ann tmp
    src="$(find_test)" || {
        echo "emoji-test.txt not found. Install the Unicode emoji data (Arch: unicode-emoji) or set QS_EMOJI_TEST." >&2
        exit 3
    }
    ann="$(find_ann || true)"
    tmp="$(mktemp "$CACHE_DIR/build.XXXXXX")"

    LC_ALL=C awk -v annfile="${ann:-}" '
        function strip(s) { gsub("\357\270\217", "", s); return s }
        BEGIN {
            if (annfile != "") {
                while ((getline line < annfile) > 0) {
                    if (line !~ /<annotation cp="/ || line ~ /type="tts"/) continue
                    s = line
                    sub(/^.*<annotation cp="/, "", s)
                    cp = s; sub(/".*$/, "", cp)
                    kw = s; sub(/^[^>]*>/, "", kw); sub(/<\/annotation>.*$/, "", kw)
                    gsub(/ \| /, " ", kw); gsub(/&amp;/, "\\&", kw); gsub(/&quot;/, "\"", kw); gsub(/&apos;/, "\x27", kw)
                    gsub(/\t/, " ", kw)
                    kwd[strip(cp)] = kw
                }
                close(annfile)
            }
        }
        /^# group: / { group = substr($0, 10); next }
        /^[0-9A-F]/ {
            if ($0 !~ /; fully-qualified/) next
            if (group == "Component") next
            rest = $0
            sub(/^.*# /, "", rest)
            sp = index(rest, " ")
            emoji = substr(rest, 1, sp - 1)
            rest = substr(rest, sp + 1)
            sp = index(rest, " ")
            name = substr(rest, sp + 1)
            kind = "E"; base = name
            if (name ~ /skin tone/ && index(name, ":") > 0) {
                kind = "V"
                colon = index(name, ":")
                prefix = substr(name, 1, colon - 1)
                n = split(substr(name, colon + 2), seg, ", ")
                rem = ""
                for (i = 1; i <= n; i++) if (seg[i] !~ /skin tone$/) rem = rem (rem == "" ? "" : ", ") seg[i]
                base = (rem == "") ? prefix : prefix ": " rem
            }
            printf "%s\t%s\t%s\t%s\t%s\t%s\n", kind, group, emoji, name, base, kwd[strip(emoji)]
        }
    ' "$src" > "$tmp"

    if [ ! -s "$tmp" ]; then rm -f "$tmp"; echo "could not read any emoji from $src" >&2; exit 4; fi
    mv "$tmp" "$CACHE"
}

list() {
    local src
    src="$(find_test || true)"
    if [ ! -s "$CACHE" ] || { [ -n "$src" ] && [ "$src" -nt "$CACHE" ]; }; then build; fi
    cat "$CACHE"
}

remember() {
    local e="$1" tmp
    [ -n "$e" ] || return 0
    tmp="$(mktemp "$DATA_DIR/r.XXXXXX")"
    { printf '%s\n' "$e"; [ -f "$RECENT" ] && grep -vxF -- "$e" "$RECENT"; } | head -n "$MAX_RECENT" > "$tmp"
    mv "$tmp" "$RECENT"
}

recent() { [ -f "$RECENT" ] && cat "$RECENT"; exit 0; }

pinned() { [ -f "$PINNED" ] && cat "$PINNED"; exit 0; }

pin() {
    local e="${1:-}"
    [ -n "$e" ] || exit 1
    if [ -f "$PINNED" ] && grep -qxF -- "$e" "$PINNED"; then exit 0; fi
    printf '%s\n' "$e" >> "$PINNED"
}

unpin() {
    local e="${1:-}" tmp
    [ -n "$e" ] && [ -f "$PINNED" ] || exit 0
    tmp="$(mktemp "$DATA_DIR/p.XXXXXX")"
    { grep -vxF -- "$e" "$PINNED" || true; } > "$tmp"
    mv "$tmp" "$PINNED"
}

copy_text() { printf '%s' "$1" | wl-copy > /dev/null 2>&1; }

cmd="${1:-}"
shift || true
case "$cmd" in
    list)   list ;;
    recent) recent ;;
    pinned) pinned ;;
    pin)    pin "${1:-}" ;;
    unpin)  unpin "${1:-}" ;;
    copy)   remember "${1:-}"; copy_text "${1:-}" ;;
    type)
        e="${1:-}"
        [ -n "$e" ] || exit 1
        remember "$e"
        copy_text "$e"
        sleep "${QS_EMOJI_DELAY:-0.12}"
        command -v wtype > /dev/null 2>&1 && wtype -- "$e"
        exit 0
        ;;
    *)      echo "usage: emoji.sh list|recent|pinned|pin EMOJI|unpin EMOJI|type EMOJI|copy EMOJI" >&2; exit 2 ;;
esac
