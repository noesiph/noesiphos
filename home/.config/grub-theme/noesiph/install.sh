#!/bin/sh
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
[ -f /boot/grub/grub.cfg ] || { echo "no /boot/grub/grub.cfg here: this theme needs a working GRUB"; exit 1; }
src=$(cd "$(dirname "$0")" && pwd)
dst=/boot/grub/themes/noesiph
mkdir -p "$dst"
cp "$src"/theme.txt "$src"/background.png "$src"/menu_*.png "$src"/select_*.png "$src"/term_*.png "$src"/*.pf2 "$dst/"
[ -f /etc/default/grub.bak-noesiph ] || cp /etc/default/grub /etc/default/grub.bak-noesiph
setopt() { if grep -q "^#\?$1=" /etc/default/grub; then sed -i "s|^#\?$1=.*|$1=$2|" /etc/default/grub; else echo "$1=$2" >> /etc/default/grub; fi; }
setopt GRUB_THEME "\"$dst/theme.txt\""
setopt GRUB_GFXMODE '1920x1080,auto'
setopt GRUB_TERMINAL_OUTPUT 'gfxterm'
grub-mkconfig -o /boot/grub/grub.cfg
echo "done"
