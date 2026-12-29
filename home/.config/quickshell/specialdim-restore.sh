#!/bin/sh
code=$(hyprctl -j clients | python3 -I -c '
import json, sys
out = []
for c in json.load(sys.stdin):
    if c["workspace"]["name"].startswith("special"):
        continue
    for p in ("opacity", "opacity_inactive", "opacity_fullscreen"):
        out.append("hl.dispatch(hl.dsp.window.set_prop({ window = %r, prop = %r, value = %r }))" % ("address:" + c["address"], p, "1.0"))
print("; ".join(out))
')
[ -n "$code" ] && hyprctl eval "$code" > /dev/null
