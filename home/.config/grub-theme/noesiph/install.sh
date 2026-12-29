#!/bin/sh
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
[ -f /boot/grub/grub.cfg ] || { echo "no /boot/grub/grub.cfg here: this theme needs a working GRUB"; exit 1; }
src=$(cd "$(dirname "$0")" && pwd)
dst=/boot/grub/themes/noesiph
mkdir -p "$dst"
cp "$src"/theme.txt "$src"/background.png "$src"/menu_*.png "$src"/select_*.png "$src"/term_*.png "$src"/*.pf2 "$dst/"
mode="1920x1080,auto"
size=$(for c in /sys/class/drm/card*-*; do [ "$(cat "$c/status")" = connected ] && head -n1 "$c/modes"; done | head -n1)
w=${size%x*}; h=${size#*x}
case "$w$h" in ""|*[!0-9]*) w=1920; h=1080 ;; esac
if [ "$w$h" != 19201080 ] && [ "$h" -le 1600 ]; then
    if NOESIPH_FONT="$src/../../sddm-theme/noesiph/fonts/ShareTechMono-Regular.ttf" python3 "$src/gen.py" "$w" "$h" "$dst" >/dev/null; then mode="${w}x${h},1920x1080,auto"
    else echo "python-pillow is missing: using the 1920x1080 background"; fi
fi
[ -f /etc/default/grub.bak-noesiph ] || cp /etc/default/grub /etc/default/grub.bak-noesiph
setopt() { if grep -q "^#\?$1=" /etc/default/grub; then sed -i "s|^#\?$1=.*|$1=$2|" /etc/default/grub; else echo "$1=$2" >> /etc/default/grub; fi; }
setopt GRUB_THEME "\"$dst/theme.txt\""
setopt GRUB_GFXMODE "$mode"
setopt GRUB_TERMINAL_OUTPUT 'gfxterm'
grub-mkconfig -o /boot/grub/grub.cfg
echo "done"
