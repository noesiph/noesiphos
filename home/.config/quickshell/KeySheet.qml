import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: ks

    property bool show: false
    property var groups: []

    readonly property var order: ["Apps", "Panel", "System", "Windows", "Workspaces", "Capture"]
    readonly property var panelKeys: [
        { keys: ">  12*3", what: "Type: command / sum" },
        { keys: "Ctrl + I", what: "System info" },
        { keys: "Ctrl + N", what: "Quick note" },
        { keys: "Ctrl + R", what: "Recorder" },
        { keys: "Ctrl + S", what: "Internet speed test" },
        { keys: "Ctrl + V", what: "Clipboard (←→ or Alt + 1-7: category)" },
        { keys: "← → ↑ ↓", what: "Mixer, inbox, song, system" },
        { keys: "Space", what: "Show / hide all four" },
        { keys: "Esc", what: "Back / close" }
    ]
    readonly property var gestures: [
        { keys: "3 fingers ← →", what: "Switch workspace" },
        { keys: "3 fingers ↑ ↓", what: "Volume" },
        { keys: "SUPER + 3 fingers ↑ ↓", what: "Volume of this window" },
        { keys: "4 fingers ↑ ↓", what: "Window overview" }
    ]

    readonly property var holeKeys: [
        { keys: "Drag to corner ↗", what: "Catch files" },
        { keys: "Drag out of it", what: "Drop them all" },
        { keys: "SUPER at the drop", what: "Keep them too" },
        { keys: "SUPER + H", what: "Open it with the keys" },
        { keys: "Middle click", what: "Send with LocalSend" },
        { keys: "Hold middle", what: "Choose the device" },
        { keys: "Right click", what: "Empty it, stop sending" }
    ]

    IpcHandler {
        target: "keys"
        function open(): void { fetch.running = true; ks.show = true }
        function close(): void { ks.show = false }
    }

    Process {
        id: fetch
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { onStreamFinished: ks.load(text) }
    }

    function mods(m) {
        const p = []
        if (m & 64) p.push("SUPER")
        if (m & 4) p.push("CTRL")
        if (m & 8) p.push("ALT")
        if (m & 1) p.push("SHIFT")
        return p
    }

    function keyName(k) {
        const names = { Return: "Enter", space: "Space", period: ".", slash: "/", Print: "PrtSc",
                        "mouse:272": "Left drag", "mouse:273": "Right drag", mouse_up: "Scroll", mouse_down: "Scroll",
                        left: "←", right: "→", up: "↑", down: "↓" }
        if (names[k] !== undefined) return names[k]
        return k.length === 1 ? k.toUpperCase() : k
    }

    function joinKeys(list) {
        const u = list.filter((k, i) => list.indexOf(k) === i)
        if (u.length === 10 && u.every(k => /^[0-9]$/.test(k))) return "1–0"
        if (u.length === 4 && ["←", "→", "↑", "↓"].every(a => u.indexOf(a) >= 0)) return "← → ↑ ↓"
        return u.join(" / ")
    }

    function load(text) {
        let binds = []
        try { binds = JSON.parse(text) } catch (e) { return }
        const byDesc = {}
        const seen = []
        for (const b of binds) {
            if (!b.has_description || !b.description) continue
            const d = b.description
            if (!byDesc[d]) { byDesc[d] = {}; seen.push(d) }
            const mt = mods(b.modmask).join(" + ")
            if (!byDesc[d][mt]) byDesc[d][mt] = []
            byDesc[d][mt].push(keyName(b.key))
        }
        const cats = {}
        for (const d of seen) {
            const cut = d.indexOf(" · ")
            const cat = cut > 0 ? d.slice(0, cut) : "Other"
            const what = cut > 0 ? d.slice(cut + 3) : d
            const parts = []
            for (const mt in byDesc[d]) {
                const k = joinKeys(byDesc[d][mt])
                parts.push(mt ? mt + " + " + k : k)
            }
            if (!cats[cat]) cats[cat] = []
            cats[cat].push({ keys: parts.join("   "), what: what })
        }
        const names = order.filter(c => cats[c]).concat(Object.keys(cats).filter(c => order.indexOf(c) < 0))
        const g = names.map(c => ({ name: c, rows: cats[c] }))
        g.push({ name: "Inside the panel", rows: panelKeys })
        g.push({ name: "Touchpad", rows: gestures })
        if (Settings.o.holeOn) g.push({ name: "Black hole", rows: holeKeys })
        groups = g
    }

    function column(i) {
        const n = groups.map(g => g.name)
        const pick = [["Apps", "Panel", "System"], ["Windows", "Workspaces", "Touchpad", "Black hole"]]
        if (i < 2) return groups.filter(g => pick[i].indexOf(g.name) >= 0)
        return groups.filter(g => pick[0].indexOf(g.name) < 0 && pick[1].indexOf(g.name) < 0)
    }

    PanelWindow {
        visible: ks.show || box.opacity > 0.01
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "qs-keysheet"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        Rectangle {
            id: box
            anchors.centerIn: parent
            width: cols.width + 56
            height: cols.height + head.height + 64
            color: Theme.c("#000000")
            border.width: 1
            border.color: Theme.c("#ccffffff")
            opacity: ks.show ? 1 : 0
            scale: ks.show ? 1 : Motion.fromScale
            Behavior on opacity { NumberAnimation { duration: ks.show ? Motion.openMs : Motion.closeMs; easing.type: Motion.fade } }
            Behavior on scale { NumberAnimation { duration: ks.show ? Motion.openMs : Motion.closeMs; easing.type: ks.show ? Motion.ease : Motion.fade; easing.overshoot: Motion.bounce } }

            Text { textFormat: Text.PlainText
                id: head
                x: 28; y: 22
                text: "SHORTCUTS"
                color: Theme.c("white")
                font.family: "Share Tech Mono"
                font.pixelSize: 18
                font.letterSpacing: 4
            }
            Text { textFormat: Text.PlainText
                anchors.right: parent.right; anchors.rightMargin: 28
                anchors.baseline: head.baseline
                text: "LET GO OF SUPER TO CLOSE"
                color: Theme.c("#66ffffff")
                font.family: "IBM Plex Mono"
                font.pixelSize: 10
                font.letterSpacing: 2
            }

            Row {
                id: cols
                x: 28
                y: head.y + head.height + 18
                spacing: 36
                Repeater {
                    model: 3
                    Column {
                        required property int index
                        spacing: 18
                        Repeater {
                            model: ks.column(parent.index)
                            Column {
                                required property var modelData
                                spacing: 5
                                Text { textFormat: Text.PlainText
                                    text: modelData.name.toUpperCase()
                                    color: Theme.c("#80ffffff")
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: 10
                                    font.letterSpacing: 2
                                    bottomPadding: 2
                                }
                                Repeater {
                                    model: modelData.rows
                                    Row {
                                        required property var modelData
                                        spacing: 14
                                        Text { textFormat: Text.PlainText
                                            width: 190
                                            elide: Text.ElideRight
                                            text: modelData.keys
                                            color: Theme.c("white")
                                            font.family: "IBM Plex Mono"
                                            font.pixelSize: 12
                                        }
                                        Text { textFormat: Text.PlainText
                                            width: 170
                                            elide: Text.ElideRight
                                            text: modelData.what
                                            color: Theme.c("#b3ffffff")
                                            font.family: "IBM Plex Sans"
                                            font.pixelSize: 12
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
