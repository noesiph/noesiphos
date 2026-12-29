#!/bin/sh
hyprctl activewindow -j; printf '\036'
hyprctl clients -j; printf '\036'
for p; do
	case $p in c*) p=$(pw-cli info "${p#c}" 2>/dev/null | sed -n 's/.*application\.process\.id = "\([0-9]*\)".*/\1/p' | head -n 1) ;; esac
	while [ "${p:-0}" -gt 1 ]; do
		printf '%s ' "$p"
		{ read -r s < "/proc/$p/stat"; } 2>/dev/null || break
		s=${s##*) }; s=${s#* }; p=${s%% *}
	done
	echo
done
