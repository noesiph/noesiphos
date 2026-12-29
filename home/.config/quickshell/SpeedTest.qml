import QtQuick
import Quickshell
import Quickshell.Io

Box {
    id: st
    property bool active: false
    onActiveChanged: active ? start() : stop()

    property string phase: "idle"
    property string error: ""
    property real ping: -1
    property string at: ""
    property real mb: 0
    property var last: null
    readonly property bool running: phase === "ping" || phase === "down" || phase === "up"

    function start() {
        if (proc.running) return
        error = ""; ping = -1; at = ""; mb = 0
        down.reset(); up.reset()
        phase = "ping"
        proc.running = true
    }
    function stop() { phase = "idle"; proc.running = false }
    function line(s) {
        if (!running) return
        let d
        try { d = JSON.parse(s) } catch (e) { return }
        if (d.err) { error = d.err; phase = "error"; return }
        if (d.ping !== undefined) { ping = d.ping; at = d.at || ""; phase = "down"; return }
        const m = (d.p || d.done) === "up" ? up : down
        m.value = d.v
        if (d.p) { m.samples = m.samples.concat(d.v); mb = d.mb }
        else if (d.done === "down") phase = "up"
        else {
            phase = "done"
            file.setText(JSON.stringify({ down: down.value, up: up.value, ping: ping, t: Date.now() }))
        }
    }
    function fmt(v) { return v >= 100 ? String(Math.round(v)) : v.toFixed(1) }

    Process {
        id: proc
        command: [Quickshell.shellPath("speedtest.py")]
        stdout: SplitParser { onRead: s => st.line(s) }
        onExited: {
            if (st.running) { st.error = "stopped"; st.phase = "error" }
            else if (st.active && st.phase === "idle") st.start()
        }
        onStarted: file.reload()
    }
    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.local/state/qs-speedtest.json"
        printErrors: false
        onLoaded: { if (st.phase !== "done") try { st.last = JSON.parse(text()) } catch (e) {} }
    }

    tag: "SPEED"; serial: "N-10"
    width: 620
    height: 286

    component Mono: Text { textFormat: Text.PlainText; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 11 }

    component Meter: Item {
        id: me
        property string label: ""
        property bool on: false
        property real value: -1
        property var samples: []
        function reset() { value = -1; samples = [] }
        width: 280
        height: 172
        Mono { text: me.label; color: me.on ? Theme.c("#fe8019") : Theme.c("#80ffffff"); font.pixelSize: 10; font.letterSpacing: 2 }
        DotText { id: num; y: 22; text: me.value < 0 ? "--" : st.fmt(me.value); dot: 5; gap: 1.5; offAlpha: 0
                  color: me.value < 0 ? Theme.c("#4dffffff") : Theme.c("#ffffff") }
        Mono { x: num.width + 12; y: 22 + num.height - height; text: "Mbit/s" }
        Canvas {
            id: graph
            readonly property int cell: 8
            readonly property int cols: width / cell
            readonly property int rows: height / cell
            readonly property color lit: me.on ? Theme.c("#fe8019") : Theme.c("#ffffff")
            readonly property color unlit: Theme.c("#1fffffff")
            y: 84
            width: me.width
            height: 88
            onLitChanged: requestPaint()
            onUnlitChanged: requestPaint()
            Connections { target: me; function onSamplesChanged() { graph.requestPaint() } }
            onPaint: {
                const g = getContext("2d"), s = me.samples
                const top = Math.max(1, ...(s.length > 8 ? s.slice(7) : s)) * 1.25
                g.reset()
                for (let i = 0; i < cols; i++) {
                    const n = i < s.length ? Math.max(1, Math.min(rows, Math.round(s[i] / top * rows))) : 0
                    for (let r = 0; r < rows; r++) {
                        g.fillStyle = r < n ? lit : unlit
                        g.fillRect(i * cell, (rows - 1 - r) * cell, cell - 2, cell - 2)
                    }
                }
            }
        }
    }

    DotText { x: 18; y: 15; text: "Speed test"; dot: 2; gap: 1; offAlpha: 0; color: Theme.c("#ffffff") }
    Mono {
        anchors.right: parent.right; anchors.rightMargin: 18; y: 17
        color: st.phase === "error" ? Theme.c("#fe8019") : Theme.c("#80ffffff")
        text: st.phase === "error" ? (st.error === "offline" ? "no internet connection" : st.error === "busy" ? "the test server says wait a bit" : "the test stopped")
            : st.phase === "ping" ? "connecting"
            : "ping " + (st.ping < 0 ? "--" : Math.round(st.ping) + " ms") + (st.at ? "   ·   server " + st.at : "")
    }
    Rectangle { x: 18; y: 42; width: parent.width - 36; height: 1; color: Theme.c("#40ffffff") }

    Meter { id: down; x: 18; y: 56; label: "DOWNLOAD ↓"; on: st.phase === "down" }
    Meter { id: up; x: 322; y: 56; label: "UPLOAD ↑"; on: st.phase === "up" }

    Rectangle { x: 18; y: 242; width: parent.width - 36; height: 1; color: Theme.c("#40ffffff") }
    Mono {
        x: 18; y: 256
        text: st.last ? "last  ↓ " + st.fmt(st.last.down) + "  ↑ " + st.fmt(st.last.up) + "   " + Qt.formatDateTime(new Date(st.last.t), "d MMM hh:mm") : ""
    }
    Mono {
        anchors.right: parent.right; anchors.rightMargin: 18; y: 256
        text: (st.mb > 0 ? Math.round(st.mb) + " MB used   ·   " : "") + (st.running ? "Esc cancel" : "Enter again")
    }
}
