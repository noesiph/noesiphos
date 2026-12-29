#!/bin/sh
for f in "$HOME"/.config/fish/functions/*.fish; do
	[ -f "$f" ] || continue
	n=$(basename "$f" .fish)
	case "$n" in fish_* | _*) continue ;; esac
	d=$(sed -n "s/^function [^ ]* .*--description[= ]['\"]\([^'\"]*\)['\"].*/\1/p" "$f" | head -1)
	printf '%s\t%s\n' "$n" "${d:-Fish function}"
done
for f in "$HOME"/.local/bin/*; do
	[ -f "$f" ] && [ -x "$f" ] || continue
	n=$(basename "$f")
	d=$(sed -n '2,6{s/^# *//p}' "$f" 2>/dev/null | grep -v '^$' | head -1 | sed "s/^$n *[-:—] *//")
	printf '%s\t%s\n' "$n" "${d:-Script}"
done
