#!/usr/bin/env bash
command -v localsend-cli >/dev/null || { echo "localsend-cli is not installed" >&2; exit 1; }
state=${XDG_STATE_HOME:-$HOME/.local/state}/blackhole-send
net=$(nmcli -t -f UUID,TYPE connection show --active 2>/dev/null | grep -m1 -E ':802-(11-wireless|3-ethernet)$' | cut -d: -f1)
look() { exec localsend-cli send --to "nobody-$RANDOM$RANDOM$RANDOM" -- "$0"; }
cmd=$1; shift
case $cmd in
	auto)
		to=$(awk -F'\t' -v n="$net" 'n != "" && $1 == n { print $2; exit }' "$state" 2>/dev/null)
		[ -n "$to" ] || look
		exec localsend-cli send --to "$to" -- "$@" ;;
	look) look ;;
	pick)
		name=$1 ip=$2; shift 2
		if [ -n "$net" ]; then
			mkdir -p "${state%/*}"
			{ printf '%s\t%s\n' "$net" "$name"; awk -F'\t' -v n="$net" '$1 != n' "$state" 2>/dev/null; } > "$state.new"; mv "$state.new" "$state"
		fi
		exec localsend-cli send --to "$ip" -- "$@" ;;
esac
