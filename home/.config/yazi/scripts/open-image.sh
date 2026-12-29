#!/bin/sh
if [ $# -eq 1 ]; then exec imv -n "$1" "$(dirname -- "$1")"; else exec imv -- "$@"; fi
