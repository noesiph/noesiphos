#!/bin/sh
case "$(file -bL --mime-type -- "$1" 2>/dev/null)" in
	image/*|video/*) start=$1 ;;
	*) start=$PWD ;;
esac
swayimg --gallery -- "$start" 2>&1 | grep -q 'list is empty' && notify-send "Gallery" "No pictures in this folder"
exit 0
