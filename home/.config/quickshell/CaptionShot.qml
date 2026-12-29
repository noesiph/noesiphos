import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: cs

    property string saveDir: "Pictures/Screenshots"
    readonly property string snapPath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-capshot.png"

    property string phase: ""
    readonly property bool busy: phase !== ""
    property real x0: 0
    property real y0: 0
    property real x1: 0
    property real y1: 0
    property real cx: 0
    property real cy: 0
    property bool snapReady: false
    property string snapUrl: ""
    readonly property real rx: Math.round(Math.min(x0, phase === "drag" ? cx : x1))
    readonly property real ry: Math.round(Math.min(y0, phase === "drag" ? cy : y1))
    readonly property real rw: Math.round(Math.abs((phase === "drag" ? cx : x1) - x0))
    readonly property real rh: Math.round(Math.abs((phase === "drag" ? cy : y1) - y0))

    function start(x, y) {
        x0 = x; y0 = y; cx = x; cy = y; x1 = x; y1 = y
        snapReady = false
        phase = "drag"
        snapDelay.restart()
    }
    function end(x, y) {
        if (phase !== "drag") return
        x1 = x; y1 = y
        if (rw < 8 || rh < 8) { cancel(); return }
        phase = "caption"
        field.text = ""
        focusLater.restart()
    }
    function cancel() { phase = ""; field.text = "" }
    function commit() {
        if (!snapReady) { waitSnap.restart(); return }
        phase = "render"
        renderLater.restart()
    }

    IpcHandler {
        target: "capshot"
        function start(x: int, y: int): void { cs.start(x, y) }
        function end(x: int, y: int): void { cs.end(x, y) }
        function cancel(): void { cs.cancel() }
    }

    Process {
        id: snap
        command: ["grim", "-l", "0", cs.snapPath]
        onExited: (code) => {
            cs.snapReady = code === 0
            cs.snapUrl = "file://" + cs.snapPath + "?" + Date.now()
            if (code !== 0) cs.cancel()
        }
    }
    Timer { id: snapDelay; interval: 260; onTriggered: if (cs.phase === "drag") snap.running = true }
    Timer { id: waitSnap; interval: 100; onTriggered: cs.commit() }
    Timer { id: focusLater; interval: 30; onTriggered: field.forceActiveFocus() }
    Timer { id: renderLater; interval: 60; onTriggered: out.grab() }
    Timer { interval: 120000; running: cs.phase !== ""; onTriggered: cs.cancel() }

    Process {
        id: deliver
        property string file: ""
        command: ["sh", "-c", 'wl-copy -t image/png < "$1" && notify-send -a Screenshot "Caption shot saved" "$1"', "sh", file]
    }

    PanelWindow {
        id: win
        visible: cs.phase !== "" && (cs.phase !== "drag" || cs.snapReady)
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "#1c1c1c"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "capshot"
        WlrLayershell.keyboardFocus: cs.phase === "caption" ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Image {
            anchors.fill: parent
            source: cs.snapReady ? cs.snapUrl : ""
            cache: false
            smooth: false
        }

        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onPositionChanged: (m) => { if (cs.phase === "drag") { cs.cx = m.x; cs.cy = m.y } }
            onClicked: if (cs.phase === "caption") cs.cancel()
        }

        Item {
            anchors.fill: parent
            opacity: cs.phase === "render" ? 0 : 1
            Rectangle { x: 0; y: 0; width: parent.width; height: cs.ry; color: "#66000000" }
            Rectangle { x: 0; y: cs.ry + cs.rh; width: parent.width; height: parent.height - cs.ry - cs.rh; color: "#66000000" }
            Rectangle { x: 0; y: cs.ry; width: cs.rx; height: cs.rh; color: "#66000000" }
            Rectangle { x: cs.rx + cs.rw; y: cs.ry; width: parent.width - cs.rx - cs.rw; height: cs.rh; color: "#66000000" }

            Item {
                id: frame
                x: cs.rx; y: cs.ry; width: Math.max(1, cs.rw); height: Math.max(1, cs.rh)
                readonly property real b: Math.min(14, Math.min(width, height) / 3)
                Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: "#99ffffff" }
                Repeater {
                    model: 4
                    Item {
                        required property int index
                        readonly property bool r: index % 2 === 1
                        readonly property bool d: index >= 2
                        x: r ? frame.width + 1 - frame.b : -1
                        y: d ? frame.height + 1 - frame.b : -1
                        width: frame.b; height: frame.b
                        Rectangle { x: parent.r ? parent.width - 2 : 0; width: 2; height: parent.height; color: "white" }
                        Rectangle { y: parent.d ? parent.height - 2 : 0; width: parent.width; height: 2; color: "white" }
                    }
                }
            }
            Text { textFormat: Text.PlainText
                visible: cs.phase === "drag" && cs.rw > 0
                x: cs.rx; y: cs.ry - 18 >= 4 ? cs.ry - 18 : cs.ry + 4
                text: cs.rw + " × " + cs.rh
                color: "#ccffffff"; font.family: "IBM Plex Mono"; font.pixelSize: 10
            }

            Box {
                id: fieldBox
                readonly property real bw: Math.max(320, Math.min(cs.rw, 720))
                visible: cs.phase === "caption"
                shown: cs.phase === "caption"
                react: false
                focused: true
                slideY: -10
                width: bw
                height: 64
                x: Math.max(8, Math.min(win.width - bw - 8, cs.rx))
                y: cs.ry + cs.rh + 12 + height <= win.height - 8 ? cs.ry + cs.rh + 12 : Math.max(8, cs.ry - height - 12)
                color: Theme.c("#f21c1c1c")
                Text { textFormat: Text.PlainText; x: 14; y: 9; text: "CONTEXT · ENTER = COPY · ESC = CANCEL"; color: Theme.c("#fe8019"); font.family: "IBM Plex Mono"; font.pixelSize: 9; font.letterSpacing: 1 }
                TextInput {
                    id: field
                    x: 14; y: 28
                    width: parent.width - 28
                    color: Theme.c("white")
                    selectionColor: Theme.c("#fe8019")
                    font.family: "IBM Plex Sans"; font.pixelSize: 15
                    clip: true
                    Keys.onReturnPressed: cs.commit()
                    Keys.onEnterPressed: cs.commit()
                    Keys.onEscapePressed: cs.cancel()
                    Text { textFormat: Text.PlainText; visible: field.text.length === 0; text: "type what this is about…"; color: Theme.c("#55ffffff"); font: field.font }
                }
            }
        }

        Item {
            id: out
            x: -width - 100
            y: 0
            readonly property bool hasText: field.text.trim().length > 0
            readonly property real ow: Math.max(cs.rw, hasText ? 320 : 0)
            width: ow
            height: cs.rh + (hasText ? strip.height : 0)
            visible: cs.phase === "render" || cs.phase === "caption"

            Rectangle { anchors.fill: parent; color: "#1c1c1c" }
            Image {
                x: Math.round((out.ow - cs.rw) / 2)
                width: cs.rw; height: cs.rh
                source: cs.snapReady ? cs.snapUrl : ""
                sourceClipRect: Qt.rect(cs.rx, cs.ry, cs.rw, cs.rh)
                cache: false
                smooth: false
            }
            Rectangle {
                id: strip
                visible: out.hasText
                y: cs.rh
                width: out.ow
                height: cap.implicitHeight + 40
                color: "#1c1c1c"
                Rectangle { width: parent.width; height: 1; color: "#33ffffff" }
                Text { textFormat: Text.PlainText; x: 14; y: 10; text: "NOTE"; color: "#fe8019"; font.family: "IBM Plex Mono"; font.pixelSize: 9; font.letterSpacing: 1 }
                Text { textFormat: Text.PlainText
                    id: cap
                    x: 14; y: 24
                    width: parent.width - 28
                    text: field.text
                    color: "white"
                    wrapMode: Text.Wrap
                    font.family: "IBM Plex Sans"; font.pixelSize: 15
                }
            }

            function grab() {
                out.grabToImage(function (res) {
                    const name = Qt.formatDateTime(new Date(), "yyyy-MM-dd_hh-mm-ss") + "_caption.png"
                    const dir = Quickshell.env("HOME") + "/" + cs.saveDir
                    const file = dir + "/" + name
                    Quickshell.execDetached(["mkdir", "-p", dir])
                    if (res.saveToFile(file)) {
                        deliver.file = file
                        deliver.running = true
                    } else {
                        Quickshell.execDetached(["notify-send", "-a", "Screenshot", "Caption shot failed", "Could not write " + file])
                    }
                    cs.cancel()
                })
            }
        }
    }
}
