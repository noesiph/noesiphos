#!/usr/bin/env bash

set -u
RUN="${XDG_RUNTIME_DIR:-/tmp}/qs-rec"
STATE="$RUN/state"
LOG="$RUN/log"
OUT="${QS_REC_DIR:-$HOME/Videos/Recordings}"
CODEC="${QS_REC_CODEC:-libx264}"
PRESET="${QS_REC_PRESET:-veryfast}"
MIX="qs_rec_mix"
mkdir -p "$RUN" "$OUT"

notify() { command -v notify-send > /dev/null && notify-send -a Recorder "$@"; return 0; }

state_line() { [ -f "$STATE" ] && sed -n "${1}p" "$STATE"; }

alive() {
    local p
    p="$(state_line 1)"
    [ -n "$p" ] && kill -0 "$p" 2> /dev/null
}

cleanup_mix() {
    command -v pactl > /dev/null || return 0
    pactl list short modules 2> /dev/null | awk -v n="$MIX" '$3 ~ n { print $1 }' | while read -r id; do
        pactl unload-module "$id" > /dev/null 2>&1
    done
    return 0
}

num() { case "$1" in ""|*[!0-9]*) echo "$2" ;; *) echo "$1" ;; esac; }

start() {
    local res=1080 fps=60 kbps=8000 audio=none geom="" output="" usesink=""
    local dev sink src file filter i
    local -a args=()
    while [ $# -ge 2 ]; do
        case "$1" in
            --res)    res="$2" ;;
            --fps)    fps="$2" ;;
            --kbps)   kbps="$2" ;;
            --audio)  audio="$2" ;;
            --geom)   geom="$2" ;;
            --output) output="$2" ;;
            --sink)   usesink="$2" ;;
        esac
        shift 2
    done
    res="$(num "$res" 1080)"; fps="$(num "$fps" 60)"; kbps="$(num "$kbps" 8000)"

    if alive; then echo "already recording" >&2; exit 1; fi
    rm -f "$STATE"
    if ! command -v wf-recorder > /dev/null; then
        notify "Recording failed" "wf-recorder is not installed"
        echo "wf-recorder is not installed" >&2
        exit 1
    fi

    # Audio
    args=()
    if [ "$audio" != none ]; then
        if ! command -v pactl > /dev/null; then
            notify "Recording failed" "pactl is needed for audio (pipewire-pulse)"
            exit 1
        fi
        sink="${usesink:-$(pactl get-default-sink 2> /dev/null)}"
        src="$(pactl get-default-source 2> /dev/null)"
        case "$audio" in
            mic)      dev="$src" ;;
            internal) dev="$sink.monitor" ;;
            both)
                cleanup_mix
                pactl load-module module-null-sink sink_name="$MIX" sink_properties=device.description=qs-rec-mix > /dev/null
                pactl load-module module-loopback source="$sink.monitor" sink="$MIX" latency_msec=30 > /dev/null
                pactl load-module module-loopback source="$src" sink="$MIX" latency_msec=30 > /dev/null
                dev="$MIX.monitor"
                ;;
            *) dev="" ;;
        esac
        [ -n "$dev" ] && [ "$dev" != ".monitor" ] && args+=(--audio="$dev")
    fi

    # Video
    if [ "$res" -eq 0 ]; then filter="scale=trunc(iw/2)*2:trunc(ih/2)*2"
    else filter="scale=-2:trunc(min($res\\,ih)/2)*2"; fi
    args+=(-c "$CODEC" -r "$fps" -F "$filter"
           -p "b=${kbps}k" -p "maxrate=$((kbps * 3 / 2))k" -p "bufsize=$((kbps * 3))k")
    case "$CODEC" in libx264|libx265) args+=(-p "preset=$PRESET") ;; esac
    if [ -n "$geom" ]; then args+=(-g "$geom")
    elif [ -n "$output" ]; then args+=(-o "$output"); fi

    file="$OUT/$(date +%F_%H-%M-%S).mp4"
    args+=(-f "$file")

    : > "$LOG"
    setsid -f bash "$(readlink -f "$0")" _run "$file" "${args[@]}" > /dev/null 2>&1

    for i in $(seq 1 20); do [ -f "$STATE" ] && break; sleep 0.1; done
    sleep 0.5
    if ! alive; then
        echo "wf-recorder did not start: $(tail -n 1 "$LOG" 2> /dev/null)" >&2
        exit 1
    fi
}

_run() {
    local file="$1" pid
    shift
    wf-recorder "$@" 2> "$LOG" &
    pid=$!
    printf '%s\n%s\n%s\n' "$pid" "$(date +%s)" "$file" > "$STATE"
    wait "$pid"
    cleanup_mix
    [ "$(state_line 1)" = "$pid" ] && rm -f "$STATE"
    if [ -s "$file" ]; then
        notify "Recording saved" "$file"
    else
        rm -f "$file"
        notify "Recording failed" "$(tail -n 1 "$LOG" 2> /dev/null)"
    fi
}

stop() {
    local pid
    pid="$(state_line 1)"
    if [ -n "$pid" ] && kill -0 "$pid" 2> /dev/null; then kill -INT "$pid"; else rm -f "$STATE"; fi
}

status() {
    if alive; then printf 'rec\t%s\t%s\n' "$(state_line 2)" "$(state_line 3)"; else echo idle; fi
}

cmd="${1:-}"
shift || true
case "$cmd" in
    start)  start "$@" ;;
    _run)   _run "$@" ;;
    stop)   stop ;;
    status) status ;;
    *)      echo "usage: rec.sh start [--res N --fps N --kbps N --audio none|mic|internal|both --sink NAME --geom \"X,Y WxH\" --output NAME] | stop | status" >&2; exit 2 ;;
esac
