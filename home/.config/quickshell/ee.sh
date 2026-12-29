#!/usr/bin/env bash

if command -v easyeffects >/dev/null 2>&1; then EE=(easyeffects)
elif command -v flatpak >/dev/null 2>&1 && flatpak info com.github.wwmm.easyeffects >/dev/null 2>&1; then
    EE=(flatpak run com.github.wwmm.easyeffects)
else EE=(false); fi
ee() { timeout "$1" "${EE[@]}" "${@:2}"; }

preset_dirs() {
    local c="${XDG_CONFIG_HOME:-$HOME/.config}" d="${XDG_DATA_HOME:-$HOME/.local/share}"
    local f="$HOME/.var/app/com.github.wwmm.easyeffects"
    printf '%s\n' "$c/easyeffects/$1" "$d/easyeffects/$1" "$f/config/easyeffects/$1" "$f/data/easyeffects/$1"
}

list() {
    local dir
    while IFS= read -r dir; do
        [[ -d "$dir" ]] || continue
        for f in "$dir"/*.json; do [[ -e "$f" ]] && basename "$f" .json; done
    done < <(preset_dirs "$1") | sort -fu
}

active() {
    local a
    a="$(ee 2 -a "$1" 2>/dev/null | tail -n1)"
    if [[ -z "$a" ]] && command -v gsettings >/dev/null; then
        a="$(gsettings get com.github.wwmm.easyeffects "last-loaded-${1}-preset" 2>/dev/null | tr -d "'")"
    fi
    if [[ -z "$a" ]]; then
        local key; [[ "$1" == output ]] && key=lastLoadedOutputPreset || key=lastLoadedInputPreset
        a="$(grep -hs "^$key=" "${XDG_CONFIG_HOME:-$HOME/.config}/easyeffects/db/"*rc 2>/dev/null | head -n1 | cut -d= -f2-)"
    fi
    printf '%s' "$a"
}

case "${1:-}" in
    status)
        b="$(ee 2 -b 3 2>/dev/null | tail -n1 | tr -d '[:space:]')"
        case "$b" in 1|true) b=1 ;; 0|2|false) b=0 ;; *) b='?' ;; esac
        echo "bypass=$b"
        echo "out=$(active output)"
        echo "in=$(active input)"
        list output | sed 's/^/o=/'
        list input  | sed 's/^/i=/'
        ;;
    load)   [[ -n "${2:-}" ]] && ee 5 -l "$2" ;;
    bypass) if [[ "${2:-}" == on ]]; then ee 5 -b 1; else ee 5 -b 2; fi ;;
    open)   setsid -f "${EE[@]}" >/dev/null 2>&1 ;;
    quit)   ee 5 -q ;;
    *)      echo "usage: ee.sh status | load <preset> | bypass on|off | open | quit" >&2; exit 2 ;;
esac
