#!/usr/bin/env bash
[ $# -eq 0 ] && { echo "nothing selected"; read -rsn1; exit; }
printf '\e[1mSize       Item\e[0m\n'
total=0
for p in "$@"; do
  b=$(du -sb -- "$p" 2>/dev/null | cut -f1); total=$((total + ${b:-0}))
  printf '%-10s %s\n' "$(numfmt --to=iec --suffix=B "${b:-0}")" "${p##*/}"
done
[ $# -gt 1 ] && printf '\e[2m%-10s total\e[0m\n' "$(numfmt --to=iec --suffix=B $total)"
echo
printf '\e[1mFree on drive\e[0m\n'
for p in "$@"; do df -h --output=target,avail,size,pcent -- "$p" | tail -1; done | sort -u |
  awk '{printf "%-28s %s free of %s (%s used)\n",$1,$2,$3,$4}'
echo; printf '\e[2mpress any key\e[0m'; read -rsn1
