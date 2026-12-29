#!/usr/bin/env bash
url=$1
dir=${XDG_CACHE_HOME:-$HOME/.cache}/blackhole
held=${XDG_STATE_HOME:-$HOME/.local/state}/blackhole.json
mkdir -p "$dir" || exit 1
find "$dir" -mindepth 1 -maxdepth 1 -type d -mmin +1440 2>/dev/null | while IFS= read -r d; do
	grep -qsF "${d##*/}" "$held" || rm -rf -- "$d"
done
d=$(mktemp -d "$dir/XXXXXXXX") || exit 1
fail() { rm -rf -- "$d"; echo "$1" >&2; exit 1; }
curl -fsSL --globoff --proto '=http,https' --proto-redir '=http,https' --max-redirs 5 --connect-timeout 10 --max-time 60 \
	--max-filesize 52428800 -A 'Mozilla/5.0' -o "$d/part" -- "$url" 2>/dev/null
case $? in 0) ;; 63) fail "too big" ;; 22) fail "site said no" ;; *) fail "no connection" ;; esac
[ -s "$d/part" ] || fail "empty"
case $(file -b --mime-type "$d/part") in
	image/png) ext=png ;; image/jpeg) ext=jpg ;; image/gif) ext=gif ;; image/webp) ext=webp ;;
	image/avif) ext=avif ;; image/svg+xml) ext=svg ;; image/bmp) ext=bmp ;; image/jxl) ext=jxl ;;
	*) fail "not a picture" ;;
esac
name=${url%%[?#]*}; name=${name##*/}; name=${name%.*}
name=$(printf %s "$name" | LC_ALL=C tr -c 'A-Za-z0-9._-' '_' | cut -c1-60); name=${name#"${name%%[!.-]*}"}
mv -- "$d/part" "$d/${name:-picture}.$ext" && printf '%s\n' "$d/${name:-picture}.$ext"
