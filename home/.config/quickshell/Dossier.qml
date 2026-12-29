import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: ds

    property bool show: false
    property var info: null
    property real lastTicks: -1
    property real lastAt: 0

    IpcHandler {
        target: "dossier"
        function open(): void { ds.lastTicks = -1; ds.show = true; probe.running = true }
        function close(): void { ds.show = false; ds.info = null }
    }

    Timer { running: ds.show; repeat: true; interval: 1000; onTriggered: if (!probe.running) probe.running = true }

    Process {
        id: probe
        command: ["sh", "-c",
            "w=$(hyprctl -j activewindow); echo \"$w\"; echo @@; " +
            "pid=$(printf '%s' \"$w\" | sed -n 's/.*\"pid\": *\\([0-9]*\\).*/\\1/p' | head -1); " +
            "[ -n \"$pid\" ] && [ -r /proc/$pid/stat ] || exit 0; " +
            "sed 's/.*) //' /proc/$pid/stat | awk '{print $12, $13, $20}'; " +
            "awk '/VmRSS/{print $2}' /proc/$pid/status; cut -d' ' -f1 /proc/uptime; getconf CLK_TCK"]
        stdout: StdioCollector { onStreamFinished: ds.parse(text) }
    }

    function parse(t) {
        if (!show) return
        const parts = t.split("@@")
        let w = null
        try { w = JSON.parse(parts[0]) } catch (e) { info = null; return }
        if (!w || !w.address) { info = null; return }
        const f = (parts[1] || "").trim().split(/\s+/).map(Number)
        let cpu = -1, mem = -1, age = -1
        if (f.length >= 6) {
            const tck = f[5] || 100
            const ticks = f[0] + f[1]
            const nowS = f[4]
            if (lastTicks >= 0 && nowS > lastAt) cpu = (ticks - lastTicks) / tck / (nowS - lastAt) * 100
            lastTicks = ticks
            lastAt = nowS
            mem = f[3] / 1024
            age = nowS - f[2] / tck
        }
        info = { cls: w.class || "?", title: w.title || "", pid: w.pid, x: w.at[0], y: w.at[1], w: w.size[0], h: w.size[1],
                 cpu: cpu, mem: mem, age: age, ws: w.workspace ? w.workspace.name : "" }
    }

    function fmtAge(s) {
        if (s < 0) return "--"
        const d = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60)
        return d > 0 ? d + "D " + h + "H" : h > 0 ? h + "H " + m + "M" : m + "M " + Math.floor(s % 60) + "S"
    }

    PanelWindow {
        visible: ds.show && !!ds.info
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "dossier"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        Rectangle {
            x: ds.info ? ds.info.x - 4 : 0
            y: ds.info ? ds.info.y - 4 : 0
            width: ds.info ? ds.info.w + 8 : 0
            height: ds.info ? ds.info.h + 8 : 0
            color: "transparent"
            border.color: Theme.c("#59fe8019")
            border.width: 1
        }

        Box {
            id: card
            readonly property real cw: 300
            x: ds.info ? Math.max(12, Math.min(parent.width - cw - 12, ds.info.x + 16)) : 0
            y: ds.info ? Math.max(12, Math.min(parent.height - height - 12, ds.info.y + 16)) : 0
            width: cw
            height: col.implicitHeight + 24
            shown: ds.show
            focused: true
            react: false
            color: Theme.c("#e61c1c1c")

            Column {
                id: col
                x: 14; y: 12
                width: parent.width - 28
                spacing: 6
                Text { textFormat: Text.PlainText; text: "DOSSIER · " + (ds.info ? ds.info.ws : ""); color: Theme.c("#fe8019"); font.family: "IBM Plex Mono"; font.pixelSize: 10 }
                Text { textFormat: Text.PlainText; width: parent.width; text: ds.info ? ds.info.cls : ""; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 16; font.weight: Font.Medium; elide: Text.ElideRight }
                Text { textFormat: Text.PlainText; width: parent.width; text: ds.info ? ds.info.title : ""; color: Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11; elide: Text.ElideRight }
                Rectangle { width: parent.width; height: 1; color: Theme.c("#26ffffff") }
                Grid {
                    columns: 2
                    columnSpacing: 18
                    rowSpacing: 4
                    Repeater {
                        model: ds.info ? [
                            ["PID", String(ds.info.pid)],
                            ["CPU", ds.info.cpu < 0 ? "…" : ds.info.cpu.toFixed(1) + "%"],
                            ["MEM", ds.info.mem < 0 ? "--" : (ds.info.mem >= 1024 ? (ds.info.mem / 1024).toFixed(2) + " GB" : Math.round(ds.info.mem) + " MB")],
                            ["OPEN", ds.fmtAge(ds.info.age)],
                            ["SIZE", ds.info.w + "×" + ds.info.h]
                        ] : []
                        delegate: Row {
                            required property var modelData
                            spacing: 8
                            Text { textFormat: Text.PlainText; width: 36; text: modelData[0]; color: Theme.c("#66ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10; anchors.baseline: v.baseline }
                            Text { textFormat: Text.PlainText; id: v; text: modelData[1]; color: Theme.c("white"); font.family: "IBM Plex Mono"; font.pixelSize: 13 }
                        }
                    }
                }
            }
        }
    }
}
