#!/bin/sh
[ $# -eq 0 ] && exit 0
if [ $# -eq 1 ] && [ "$(file -bL --mime-type -- "$1")" = image/png ]; then
	wl-copy --type image/png < "$1"; exit
fi
python3 -I -c '
import sys, pathlib
sys.stdout.write("".join(pathlib.Path(p).resolve().as_uri() + "\r\n" for p in sys.argv[1:]))
' "$@" | wl-copy --type text/uri-list
