#!/bin/sh
set -e
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
src=$(cd "$(dirname "$0")" && pwd)
dst=/usr/share/sddm/themes/noesiph
wall=$(sudo -u "${SUDO_USER:-$USER}" awww query 2>/dev/null | sed -n 's/.*image: //p' | head -n1)
rm -rf "$dst"
mkdir -p "$dst"
cp -r "$src/Main.qml" "$src/metadata.desktop" "$src/theme.conf" "$src/components" "$src/fonts" "$dst/"
if [ -n "$wall" ] && [ -f "$wall" ]; then cp "$wall" "$dst/background.png"; echo "background: $wall"; fi
[ ! -f /etc/sddm.conf ] || [ -f /etc/sddm.conf.bak-noesiph ] || cp /etc/sddm.conf /etc/sddm.conf.bak-noesiph
if grep -q '^Current=' /etc/sddm.conf 2>/dev/null; then sed -i 's/^Current=.*/Current=noesiph/' /etc/sddm.conf
else printf '[Theme]\nCurrent=noesiph\n' >> /etc/sddm.conf; fi
echo "installed to $dst, /etc/sddm.conf -> Current=noesiph (old config: /etc/sddm.conf.bak-noesiph)"
