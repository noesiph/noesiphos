#!/usr/bin/env bash
set -u
cmd=${1:-}; shift
die() { echo "$1" >&2; exit 1; }
folder() {
	local d=$1; case $d in "~") d=$HOME ;; "~/"*) d=$HOME/${d#"~/"} ;; esac
	[[ $d == /* ]] || die "the sticker folder must start with / or ~"
	mkdir -p -- "$d" 2>/dev/null && [ -w "$d" ] || die "can't use the folder $1"
	printf %s "${d%/}"
}
ext_of() { case $(file -b --mime-type -- "$1") in image/png) echo png ;; image/jpeg) echo jpg ;; image/gif) echo gif ;; image/webp) echo webp ;; image/avif|image/bmp|image/x-ms-bmp|image/jxl|image/heic|image/tiff) echo convert ;; *) return 1 ;; esac; }
free_name() {
	local n=$2 i=2; n=$(printf %s "$n" | tr -d '\n\r\t/'); n=${n:0:80}; n=${n#"${n%%[!.-]*}"}; n=${n:-sticker}
	local p="$1/$n.$3"; while [ -e "$p" ]; do p="$1/$n-$i.$3"; i=$((i + 1)); done; printf %s "$p"
}
add_one() {
	local e n p o; [ -f "$2" ] || { echo "no such file" >&2; return 1; }
	[ "$(stat -c %s -- "$2")" -le 52428800 ] || { echo "too big" >&2; return 1; }
	e=$(ext_of "$2") || { echo "pictures only" >&2; return 1; }
	while IFS= read -r -d '' o; do cmp -s -- "$2" "$o" && { touch -- "$o"; printf '%s\n' "$o"; return 0; }; done < <(find "$1" -maxdepth 1 -type f -size "$(stat -c %s -- "$2")c" -print0)
	n=${2##*/}; n=${n%.*}
	if [ "$e" = convert ]; then p=$(free_name "$1" "$n" png); magick "$2[0]" -auto-orient "$p" 2>/dev/null || { echo "can't read this picture" >&2; return 1; }
	else p=$(free_name "$1" "$n" "$e"); cp -- "$2" "$p" || return 1; touch -- "$p"; fi
	printf '%s\n' "$p"
}
frames() { magick identify -- "$1" 2>/dev/null | wc -l; }
to_clip() {
	local e; [ -f "$1" ] || die "the file is gone"; e=$(ext_of "$1") || die "not a picture"; touch -- "$1"
	if { [ "$e" = gif ] || [ "$e" = webp ]; } && [ "$(frames "$1")" -gt 1 ]; then
		python3 -c 'import sys,urllib.parse as u; sys.stdout.write("file://"+u.quote(sys.argv[1])+"\r\n")' "$1" | wl-copy --type text/uri-list
	elif [ "$e" = png ]; then wl-copy --type image/png < "$1"
	else magick "$1[0]" -auto-orient png:- | wl-copy --type image/png; fi
}
case $cmd in
list) d=$(folder "$1") || exit 1
	find "$d" -maxdepth 1 -type f \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.gif' -o -iname '*.webp' \) ! -name '.*' ! -name $'*\n*' -printf '%T@\t%p\n' | sort -rn | cut -f2- ;;
add) d=$(folder "$1") || exit 1; shift; ok=1; for f; do add_one "$d" "$f" && ok=0; done; exit $ok ;;
web) d=$(folder "$1") || exit 1; f=$("${BASH_SOURCE[0]%/*}/hole-fetch.sh" "$2") || exit 1; add_one "$d" "$f" ;;
paste) d=$(folder "$1") || exit 1; t=$(wl-paste --list-types 2>/dev/null)
	if grep -qx text/uri-list <<<"$t" && ! grep -qx text/html <<<"$t"; then
		ok=1; while IFS= read -r u; do u=${u%$'\r'}; [[ $u == file://* ]] || continue
			f=$(python3 -c 'import sys,urllib.parse as u; print(u.unquote(u.urlparse(sys.argv[1]).path))' "$u"); add_one "$d" "$f" && ok=0; done < <(wl-paste --type text/uri-list 2>/dev/null; echo); exit $ok; fi
	m=$(grep -m1 -xE 'image/(png|jpeg|webp|gif)' <<<"$t") || die "no picture on the clipboard"
	x=$(mktemp -d) || exit 1; trap 'rm -rf -- "$x"' EXIT; wl-paste --type "$m" > "$x/pasted-$(date +%Y%m%d-%H%M%S)"; add_one "$d" "$x"/pasted-* ;;
copy) to_clip "$1" ;;
send) to_clip "$1"; sleep .12; wtype -M ctrl -k v -m ctrl ;;
degrade) q=$3; read -r w h op < <(magick identify -format '%w %h %[opaque]\n' "$1[0]") || exit 1
	if [ "$q" -ge 100 ]; then cp -- "$1" "$2"; exit; fi
	read -r s j < <(awk -v q="$q" 'BEGIN { q /= 100; printf "%.2f %d\n", 15 + 85 * q ^ 1.4, 4 + 86 * q ^ 1.7 }')
	x=$(mktemp -d) || exit 1; trap 'rm -rf -- "$x"' EXIT
	magick "$1[0]" -background white -alpha remove -alpha off -resize "$s%" -quality "$j" "$x/a.jpg" || exit 1
	[ "$q" -lt 34 ] && magick "$x/a.jpg" -modulate 100,115 -quality $((j + 4)) "$x/b.jpg" && mv "$x/b.jpg" "$x/a.jpg"
	if [ "${op,,}" = true ]; then magick "$x/a.jpg" -filter Triangle -resize "${w}x${h}!" "$2"
	else magick \( "$x/a.jpg" -filter Triangle -resize "${w}x${h}!" \) \( "$1[0]" -alpha extract -resize "$s%" -filter Triangle -resize "${w}x${h}!" \) -alpha off -compose CopyOpacity -composite "$2"; fi ;;
moving) in=$1 ink=$2 out=$3 w=$4 h=$5 q=$6
	x=$(mktemp -d) || exit 1; trap 'rm -rf -- "$x"' EXIT
	[ "$(ext_of "$in")" = gif ] || { timeout 60 magick "$in" -coalesce "$x/in.gif" || die "can't read this picture"; in=$x/in.gif; }
	ff() { timeout 90 ffmpeg -nostdin -hide_banner -loglevel error -y "$@" >&2 || die "couldn't make the gif"; }
	base="[0:v]scale=$w:$h:flags=bicubic,format=rgba[a];[1:v]format=rgba[b];[a][b]overlay=format=auto:alpha=straight,format=rgba"
	pal="split[p][r];[p]palettegen=stats_mode=diff[t];[r][t]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle"
	if [ "$q" -ge 100 ]; then ff -i "file:$in" -i "file:$ink" -filter_complex "$base,$pal" -fps_mode passthrough -loop 0 "$x/out.gif"
	else
		read -r sw sh j < <(awk -v q="$q" -v w="$w" -v h="$h" 'function e(n) { n = int(n / 2 + .5) * 2; return n < 8 ? 8 : n } BEGIN { q /= 100; s = .15 + .85 * q ^ 1.4; printf "%d %d %d\n", e(w * s), e(h * s), 2 + 67 * (1 - q) ^ 2.2 }')
		ff -i "file:$in" -i "file:$ink" -filter_complex "$base,split[c][d];[c]scale=$sw:$sh,format=yuvj420p[c1];[d]alphaextract,scale=$sw:$sh,format=gray[d1]" \
			-map "[c1]" -c:v mjpeg -qmin 1 -qmax 69 -q:v "$j" -fps_mode passthrough "$x/c.mkv" -map "[d1]" -c:v ffv1 -fps_mode passthrough "$x/d.mkv"
		ff -i "$x/c.mkv" -i "$x/d.mkv" -filter_complex "[1:v]format=gray[b];[0:v]format=rgba[a];[a][b]alphamerge,split[p][r];[p]palettegen=max_colors=$((64 + q * 19 / 10))[t];[r]scale=$w:$h:flags=bilinear,format=rgba[u];[u][t]paletteuse=dither=none:diff_mode=rectangle" -fps_mode passthrough -loop 0 "$x/out.gif"
	fi
	[ -s "$x/out.gif" ] && mv -- "$x/out.gif" "$out" ;;
save) d=$(folder "$2") || exit 1
	if [ "$(ext_of "$1")" = gif ]; then p=$(free_name "$d" "$3" gif); cp -- "$1" "$p"
	elif [ "$(magick identify -format '%[opaque]' "$1" | tr A-Z a-z)" = true ]; then p=$(free_name "$d" "$3" jpg); magick "$1" -quality 93 "$p"; else p=$(free_name "$d" "$3" png); cp -- "$1" "$p"; fi || die "couldn't save"
	printf '%s\n' "$p" ;;
rename) d=$(folder "$1") || exit 1; [ "$(dirname -- "$2")" = "$d" ] && [ -f "$2" ] || die "not a sticker"
	o=${2##*/}; [ "${o%.*}" = "$3" ] && { printf '%s\n' "$2"; exit; }
	p=$(free_name "$d" "$3" "${o##*.}"); mv -n -- "$2" "$p" && [ ! -e "$2" ] || die "couldn't rename"; printf '%s\n' "$p" ;;
trash) d=$(folder "$1") || exit 1; [ "$(dirname -- "$2")" = "$d" ] || die "not a sticker"; gio trash -- "$2" ;;
*) die "unknown command" ;;
esac
