import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: wv

    // Settings
    property real dim: 0.5
    property int side: 12
    property int dot: 6
    property int pitch: 12
    property int holdMs: 900

    // Input
    property var mixer: null
    property bool hidden: false

    // State
    property bool up: false
    property bool known: false
    property var group: ({ nodes: [] })
    property string addr: ""
    property rect box: Qt.rect(0, 0, 0, 0)
    property real vol: 0
    property bool muted: false
    property real pending: 0
    readonly property bool silent: known && group.nodes.length === 0

    function scroll(steps) {
        if (hidden || !mixer || !steps) return
        hold.interval = holdMs
        hold.restart()
        if (!up) { up = true; known = false; pending = 0; find() }
        if (known) apply(steps); else pending += steps
    }
    function apply(steps) {
        if (silent) return
        if (muted && steps > 0) { mixer.toggleAppMute(group); muted = false }
        vol = mixer.clamp01(vol + steps * Settings.o.volStep)
        mixer.setAppVolume(group, vol)
    }
    function superUp() { if (up) { hold.interval = 250; hold.restart() } }
    onHiddenChanged: if (hidden) up = false
    Timer { id: hold; onTriggered: wv.up = false }

    // Which window
    function pidOf(n) { return mixer.prop(n, "application.process.id") || "c" + mixer.prop(n, "client.id") }
    property var asked: []
    function find() {
        if (finder.running) return
        asked = mixer.appStreams.slice()
        finder.command = [Quickshell.shellDir + "/win-sounds.sh"].concat(asked.map(pidOf))
        finder.running = true
    }
    Process {
        id: finder
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const part = text.split("\x1e"), w = JSON.parse(part[0])
                    if (!w.address || !w.size) { wv.up = false; return }
                    const owners = JSON.parse(part[1]).map(c => String(c.pid))
                    const lines = part[2].split("\n"), cls = String(w.class || "").toLowerCase()
                    const nodes = wv.asked.filter((n, i) => {
                        const owner = (lines[i] || "").trim().split(" ").find(p => owners.indexOf(p) >= 0)
                        if (owner) return owner === String(w.pid)
                        const k = wv.mixer.appKey(n)
                        return cls !== "" && (k === cls || cls.split(".").pop() === k)
                    })
                    wv.addr = String(w.address).replace(/^0x/, "")
                    wv.box = Qt.rect(w.at[0], w.at[1], w.size[0], w.size[1])
                    wv.group = { nodes: nodes }
                    wv.vol = Math.min(1, wv.mixer.appVolume(wv.group))
                    wv.muted = wv.mixer.appMuted(wv.group)
                    wv.known = true
                    if (wv.pending) wv.apply(wv.pending)
                    wv.pending = 0
                } catch (e) { wv.up = false }
            }
        }
    }
    Connections {
        target: Hyprland
        enabled: wv.up && wv.known
        function onRawEvent(e) { if (e.name === "activewindowv2" && String(e.data).replace(/^0x/, "") !== wv.addr) wv.up = false }
    }

    // On screen
    PanelWindow {
        id: win
        property real p: wv.up && wv.known ? 1 : 0
        Behavior on p { NumberAnimation { duration: wv.up ? Motion.openMs : Motion.closeMs; easing.type: Motion.fade } }
        visible: p > 0.001
        readonly property real sw: screen ? screen.width : 1920
        readonly property real sh: screen ? screen.height : 1080
        readonly property real x0: Math.max(0, wv.box.x - (screen ? screen.x : 0))
        readonly property real y0: Math.max(0, wv.box.y - (screen ? screen.y : 0))
        anchors { top: true; left: true }
        margins { left: x0; top: y0 }
        implicitWidth: Math.max(1, Math.min(sw, wv.box.x - (screen ? screen.x : 0) + wv.box.width) - x0)
        implicitHeight: Math.max(1, Math.min(sh, wv.box.y - (screen ? screen.y : 0) + wv.box.height) - y0)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "winvol"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle { anchors.fill: parent; color: "#000000"; opacity: wv.dim * win.p }

        // Dotted square
        Item {
            id: sq
            readonly property int total: wv.side * 4
            readonly property int span: wv.side * wv.pitch
            readonly property color ink: wv.muted ? "#fb4934" : "#ffffff"
            readonly property int fill: wv.silent || wv.muted ? 0 : Math.round(wv.vol * total)
            width: span + wv.dot; height: width
            x: Math.round((win.width - width) / 2)
            y: Math.round((win.height - height) / 2)
            visible: wv.up && wv.known
            scale: Math.min(1, win.width * 0.8 / width, win.height * 0.8 / height)

            Rectangle { anchors.fill: parent; anchors.margins: -10; color: "#000000"; opacity: 0.72 }
            Repeater {
                model: sq.total
                Rectangle {
                    required property int index
                    readonly property int edge: Math.floor(index / wv.side)
                    readonly property int along: (index % wv.side) * wv.pitch
                    x: edge === 0 ? along : edge === 1 ? sq.span : edge === 2 ? sq.span - along : 0
                    y: edge === 0 ? 0 : edge === 1 ? along : edge === 2 ? sq.span : sq.span - along
                    width: wv.dot; height: wv.dot
                    color: sq.ink
                    opacity: index < sq.fill ? 1 : 0.22
                    antialiasing: false
                }
            }
            Text { textFormat: Text.PlainText
                id: num
                anchors.centerIn: parent
                text: wv.silent ? "–" : Math.round(wv.vol * 100)
                color: sq.ink
                font.family: "IBM Plex Sans"
                font.pixelSize: 44
                font.weight: Font.Medium
            }
            Text { textFormat: Text.PlainText
                anchors { horizontalCenter: parent.horizontalCenter; top: num.bottom; topMargin: -4 }
                text: wv.silent ? "NO SOUND" : wv.muted ? "MUTED" : ""
                color: "#b3ffffff"
                font.family: "IBM Plex Sans"
                font.pixelSize: 10
                font.letterSpacing: 2
            }
        }
    }
}
