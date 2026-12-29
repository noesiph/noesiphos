#!/usr/bin/env bash
# Updates an installed copy of NoesiphOS
#   ./update.sh           update
#   ./update.sh --check   show what would change
set -euo pipefail
cd "$(dirname "$(readlink -f "$0")")"

STATE="${XDG_STATE_HOME:-$HOME/.local/state}/noesiphos"
BACKUP="$HOME/.local/share/noesiphos-backup/$(date +%Y%m%d-%H%M%S)"
check=0
case "${1:-}" in
    "") ;;
    --check) check=1 ;;
    *) sed -n '2,4p' "$0"; exit 2 ;;
esac
command -v git >/dev/null || { echo "git is not installed"; exit 1; }
[ "$(git rev-parse --show-toplevel 2>/dev/null)" = "$PWD" ] || { echo "Download NoesiphOS with git clone, then run this again."; exit 1; }
[ "$(id -u)" != 0 ] || { echo "Run this without sudo."; exit 1; }

# Download
if [ -z "${NOESIPHOS_PULLED:-}" ]; then
    mkdir -p "$STATE"
    [ -f "$STATE/version" ] || git rev-parse HEAD > "$STATE/version"
    [ "$(git rev-parse --is-shallow-repository)" = false ] && deep="" || deep="--unshallow"
    git fetch -q $deep || { echo "Could not reach GitHub. Nothing was changed."; exit 1; }
    git merge -q --ff-only '@{upstream}' >/dev/null 2>&1 || {
        echo "Files inside this folder were edited, so it can't be updated. Nothing was changed."
        echo "See them with: git status"; exit 1; }
    NOESIPHOS_PULLED=1 exec "$BASH" ./update.sh "$@"
fi

last=$(cat "$STATE/version"); now=$(git rev-parse HEAD)
git cat-file -e "$last^{commit}" 2>/dev/null || { echo "The installed version is unknown. Delete $STATE/version and run this again."; exit 1; }
touch "$STATE/held"
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
cp "$STATE/held" "$tmp/held"

# Every version of every file that was ever published
declare -A known old
while read -r _ _ _ blob _ path; do known["$blob $path"]=1; done < <(git -c core.quotePath=false log --raw --no-abbrev --no-renames --root --format= -- home)
while read -r _ _ blob path; do old["$path"]=$blob; done < <(git -c core.quotePath=false ls-tree -r "$last" -- home)

updated=(); merged=(); clash=(); added=(); removed=()

keep() {     # copy a file to the backup
    [ $check = 1 ] && return
    mkdir -p "$BACKUP/$(dirname "$1")"; cp -a "$HOME/$1" "$BACKUP/$1"
}
place() {    # place <new file> <path in home>
    [ $check = 1 ] && return
    mkdir -p "$(dirname "$HOME/$2")"
    if [ -L "$1" ]; then cp -a "$1" "$HOME/$2"; return; fi
    cp "$1" "$HOME/$2.tmp-update"; mv "$HOME/$2.tmp-update" "$HOME/$2"
}
app() {      # the folder an app's files live in
    case $1 in
        .config/*/*) cut -d/ -f1,2 <<< "$1" ;;
        .local/share/icons/*) cut -d/ -f1-4 <<< "$1" ;;
        *) dirname "$1" ;;
    esac
}
unhold() { awk -v p="$1" 'substr($0, 42) != p' "$tmp/held" > "$tmp/h"; mv "$tmp/h" "$tmp/held"; }

# New and changed files
while read -r _ _ blob path; do
    to=${path#home/}; mine="$HOME/$to"
    if [ ! -e "$mine" ] && [ ! -L "$mine" ]; then
        dir=$(app "$to")
        if [ -d "$HOME/$dir" ] || ! git cat-file -e "$last:home/$dir" 2>/dev/null; then place "$path" "$to"; added+=("$to"); fi
        continue
    fi
    if [ -L "$mine" ] || [ -L "$path" ] || [ ! -f "$mine" ]; then continue; fi
    have=$(git hash-object --no-filters "$mine")
    if [ "$have" = "$blob" ]; then unhold "$path"; continue; fi
    if [ -n "${known["$have $path"]:-}" ]; then
        keep "$to"; place "$path" "$to"; unhold "$path"; updated+=("$to"); continue
    fi
    [ "${old["$path"]:-}" = "$blob" ] && continue
    base=$(awk -v p="$path" 'substr($0, 42) == p { print $1 }' "$tmp/held")
    base=${base:-${old["$path"]:-}}
    if [ -n "$base" ]; then
        git cat-file blob "$base" > "$tmp/base"; cp "$mine" "$tmp/mine"
        if git merge-file -q "$tmp/mine" "$tmp/base" "$path" 2>/dev/null; then
            unhold "$path"
            if ! cmp -s "$tmp/mine" "$mine"; then chmod --reference="$mine" "$tmp/mine"; keep "$to"; place "$tmp/mine" "$to"; merged+=("$to"); fi
            continue
        fi
        unhold "$path"; echo "$base $path" >> "$tmp/held"
    fi
    [ $check = 1 ] || cp "$path" "$mine.new"
    clash+=("$to")
done < <(git -c core.quotePath=false ls-tree -r HEAD -- home)

# Files that are no longer part of NoesiphOS
for path in "${!old[@]}"; do
    to=${path#home/}; mine="$HOME/$to"
    if [ -e "$path" ] || [ -L "$path" ] || [ -L "$mine" ] || [ ! -f "$mine" ]; then continue; fi
    [ "$to" = .config/hypr/settings.lua ] && continue
    [ -n "${known["$(git hash-object --no-filters "$mine") $path"]:-}" ] || continue
    keep "$to"; [ $check = 1 ] || rm "$mine"
    removed+=("$to")
done

# Report
list() { local t=$1; shift; [ $# = 0 ] || { echo; echo "$t"; printf '  %s\n' "$@"; }; }
[ $check = 0 ] || echo "Only checking, nothing is changed."
list "Updated:" "${updated[@]}"
list "Added:" "${added[@]}"
list "Removed:" "${removed[@]}"
list "Updated, with your own changes kept:" "${merged[@]}"
list "Not updated, because you changed the same lines. The new version is next to each file, ending in .new:" "${clash[@]}"
total=$((${#updated[@]} + ${#merged[@]} + ${#clash[@]} + ${#added[@]} + ${#removed[@]}))
[ $total != 0 ] || echo "Everything is up to date."

changed() { ! git diff --quiet "$last" "$now" -- "$@"; }
new=$(git diff "$last" "$now" -- packages.txt aur.txt | sed -n 's/^+\([a-z0-9].*\)/\1/p' | paste -sd' ')
[ -z "$new" ] || list "New packages to install:" "$new"
for t in sddm grub; do
    if changed "home/.config/$t-theme" && [ -d "$HOME/.config/$t-theme" ]; then list "The $t theme changed. To use it:" "sudo sh ~/.config/$t-theme/noesiph/install.sh"; fi
done
if changed browser; then list "The browser theme changed. Copy it to your profile again:" "$PWD/browser/librewolf"; fi

[ $check = 0 ] || exit 0
if printf '%s\n' "${added[@]}" "${updated[@]}" | grep -q '^\.local/share/fonts/'; then fc-cache -f || true; fi
cp "$tmp/held" "$STATE/held"; echo "$now" > "$STATE/version"
[ ! -d "$BACKUP" ] || list "The old files are in:" "$BACKUP"
[ $total = 0 ] || { echo; echo "Log out and back in to finish."; }
