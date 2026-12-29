#!/bin/sh
g="$1"
[ -n "$g" ] || exit 1
img="$(mktemp --suffix=.png "${XDG_RUNTIME_DIR:-/tmp}/qs-ocr-XXXXXX")"
trap 'rm -f "$img"' EXIT
grim -l 0 -g "$g" "$img" || exit 1

if command -v zbarimg >/dev/null; then
    qr="$(zbarimg --raw -q "$img" 2>/dev/null)"
    if [ -z "$qr" ]; then
        big="$img.big.png"
        python3 -c 'import sys; from PIL import Image; i = Image.open(sys.argv[1]); i.resize((i.width * 3, i.height * 3), Image.NEAREST).save(sys.argv[2])' "$img" "$big" 2>/dev/null \
            && qr="$(zbarimg --raw -q "$big" 2>/dev/null)"
        rm -f "$big"
    fi
    if [ -n "$qr" ]; then
        printf %s "$qr" | wl-copy
        n=$(printf '%s\n' "$qr" | wc -l)
        t="QR code copied"; [ "$n" -gt 1 ] && t="$n QR codes copied"
        command -v notify-send >/dev/null && notify-send -a QR "$t" "$(printf %s "$qr" | cut -c1-200)"
        exit 0
    fi
fi

lang=eng
txt="$(tesseract "$img" - -l "$lang" --psm 3 2>/dev/null | python3 -c '
import re, sys
t = sys.stdin.read()
t = re.sub(r"-\n(\w)", r"\1", t)
t = re.sub(r"(?<!\n)\n(?!\n)", " ", t)
t = re.sub(r"\n{2,}", "\n\n", t)
print(t.strip())')"
if [ -n "$txt" ]; then
    printf %s "$txt" | wl-copy
    command -v notify-send >/dev/null && notify-send -a OCR "Text copied" "$(printf %s "$txt" | cut -c1-160)"
else
    command -v notify-send >/dev/null && notify-send -a OCR "No text found" "Try a tighter area"
fi
