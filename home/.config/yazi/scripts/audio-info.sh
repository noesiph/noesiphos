#!/bin/sh
ffprobe -v error -show_entries format=duration,bit_rate:format_tags=title,artist,album,album_artist,date,genre,track \
	-show_entries stream=codec_name,sample_rate,channels -select_streams a:0 -of default=nw=1 "$1" 2>/dev/null |
awk -F= '
	{ k = tolower($1); sub(/^TAG:/, "", k); sub(/^tag:/, "", k); v = substr($0, index($0, "=") + 1) }
	k == "duration" { s = int(v); v = sprintf("%d:%02d", s / 60, s % 60); k = "length" }
	k == "bit_rate" { v = int(v / 1000) " kb/s"; k = "bitrate" }
	k == "sample_rate" { v = v / 1000 " kHz" }
	k == "codec_name" { k = "codec" }
	v != "" && v != "N/A" { printf "%-12s %s\n", k, v }'
