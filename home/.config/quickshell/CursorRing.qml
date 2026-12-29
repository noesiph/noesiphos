import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: ring

    // Settings
    property bool suppress: false
    property bool square: Settings.o.ringOn
    property int half: Settings.o.ringSize
    property int thick: Settings.o.ringThick
    property color tint: Theme.c("#ffffff")
    property real scrollDir: Settings.o.scrollReverse ? -1 : 1
    property int wheelGap: 110
    property bool column: true
    property int popMs: Settings.o.ringPopMs
    property int popOutMs: 120
    property int morphMs: 260
    property bool guides: Settings.o.ringGuides
    property bool centerAxes: Settings.o.ringAxes
    property real frameInk: 0.22
    property color guideTint: Theme.c("#59ffffff")
    property color axisTint: Theme.c("#2effffff")

    // State
    property bool held: false
    property rect carve: Qt.rect(0, 0, 0, 0)
    property bool dropping: false
    property bool shiftHeld: false
    property bool quiet: false
    signal winScroll(real steps)
    property bool altHeld: false
    property bool active: false
    property real cx: 0
    property real cy: 0

    property bool grabbing: false
    property string grabMode: "move"
    property bool haveWin: false
    property real wx: 0
    property real wy: 0
    property real ww: 0
    property real wh: 0

    property real lastHold: 0
    property real lastRelease: 0

    readonly property bool shown: active && !suppress

    // Cursor fade
    property bool fresh: false
    readonly property bool ringUp: shown && fresh
    property bool cursorHidden: false
    onShownChanged: if (!shown) fresh = false
    onRingUpChanged: if (ringUp && square && Settings.o.ringHideCursor) setCursorHidden(true)
    function setCursorHidden(h) {
        if (h === cursorHidden) return
        cursorHidden = h
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ cursor = { invisible = " + (h ? "true" : "false") + " } })"])
    }
    Component.onCompleted: Quickshell.execDetached(["hyprctl", "eval", "hl.config({ cursor = { invisible = false } })"])
    property int cursorFadeMs: 0

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    // Scrolling
    property real lastWheel: 0
    property real lastMove: 0
    property real pushed: 0

    function wheel(delta) {
        if (!ring.column) return
        var n = Date.now()
        if (n - ring.lastMove > 250 || delta * ring.pushed < 0) ring.pushed = 0
        ring.lastMove = n
        ring.pushed = ring.clamp(ring.pushed + delta, -240, 240)
        if (Math.abs(ring.pushed) < 120 || n - ring.lastWheel < ring.wheelGap) return
        ring.lastWheel = n
        var dir = ring.pushed > 0 ? 1 : -1
        ring.pushed -= dir * 120
        Quickshell.execDetached(["hyprctl", "eval", "riceReel('" + (dir * ring.scrollDir > 0 ? "prev" : "next") + "')"])
    }

    function stamp(t) {
        var n = parseFloat(t)
        return isNaN(n) ? Date.now() : n
    }

    function endGrab() {
        ring.grabbing = false
        ring.haveWin = false
        ring.active = ring.held
    }

    // Control from Hyprland
    IpcHandler {
        target: "cursor"
        function hold(t: string): void {
            var ts = ring.stamp(t)
            if (ts <= ring.lastRelease) return
            ring.lastHold = ts
            ring.held = true
            ring.active = true
        }
        function release(t: string): void {
            var ts = ring.stamp(t)
            if (ts < ring.lastHold) return
            ring.lastRelease = ts
            ring.held = false
            ring.altHeld = false
            ring.active = ring.grabbing
        }
        function alt(on: string): void { ring.altHeld = on === "1" }
        function grab(mode: string): void {
            ring.grabMode = mode === "resize" ? "resize" : "move"
            ring.haveWin = false
            ring.grabbing = true
            ring.active = true
            ring.still = 0
        }
        function grabend(): void { ring.endGrab() }
    }

    property real lastGX: -1
    property real lastGY: -1
    property int still: 0
    Timer {
        interval: 300
        repeat: true
        running: ring.grabbing && !ring.held
        onTriggered: {
            if (ring.cx === ring.lastGX && ring.cy === ring.lastGY) ring.still++
            else ring.still = 0
            ring.lastGX = ring.cx
            ring.lastGY = ring.cy
            if (ring.still >= 4) ring.endGrab()
        }
    }

    // Cursor position + dragged window
    function place(a) {
        const n = a.slice(1).map(Number)
        if (n.length < 2 || isNaN(n[0]) || isNaN(n[1])) return
        ring.cx = n[0]
        ring.cy = n[1]
        if (n.length >= 6 && n[4] > 0 && n[5] > 0) {
            ring.wx = n[2]; ring.wy = n[3]; ring.ww = n[4]; ring.wh = n[5]
            if (ring.grabbing) ring.haveWin = true
        }
        if (ring.shown && !ring.fresh) ring.fresh = true
    }

    // Overlay
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property real lx: ring.cx - modelData.x
            readonly property real ly: ring.cy - modelData.y
            readonly property bool cursorHere: lx >= 0 && lx < modelData.width && ly >= 0 && ly < modelData.height
            readonly property bool hud: ring.grabbing && ring.haveWin

            visible: (ring.shown || ring.cursorHidden || scene.ap > 0.01) && cursorHere
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "cursorring"
            Region { id: clickThrough }
            Region {
                id: allButHole
                width: win.width; height: win.height
                Region {
                    intersection: Intersection.Subtract
                    x: ring.carve.x; y: ring.carve.y; width: ring.carve.width; height: ring.carve.height
                }
            }
            mask: !ring.held || ring.grabbing || ring.dropping ? clickThrough : ring.carve.width > 0 ? allButHole : null

            WheelHandler {
                property real zacc: 0
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (event) => {
                    if (ring.altHeld) {
                        zacc += event.angleDelta.y
                        let st = 0
                        while (zacc >= 120)  { zacc -= 120; st += 0.5 }
                        while (zacc <= -120) { zacc += 120; st -= 0.5 }
                        if (st !== 0) Quickshell.execDetached(["hyprctl", "eval", "local z = tonumber(hl.get_config('cursor.zoom_factor')) or 1; " +
                            "hl.config({ cursor = { zoom_factor = math.max(1, math.min(5, z + (" + st + "))) } })"])
                        return
                    }
                    if (ring.shiftHeld) { ring.winScroll(event.angleDelta.y / 120 * ring.scrollDir); return }
                    ring.wheel(event.angleDelta.y)
                }
            }

            Image {
                id: ghost
                source: "file://" + Quickshell.env("HOME") + "/.local/share/icons/Frame/arrow-24.png"
                x: Math.round(win.lx) - 3
                y: Math.round(win.ly) - 2
                width: 24
                height: 24
                smooth: false
                property real f: ring.ringUp ? 0 : 1
                Behavior on f { enabled: ring.cursorFadeMs > 0; NumberAnimation { duration: ring.cursorFadeMs; easing.type: Easing.OutCubic } }
                opacity: f
                visible: ring.cursorHidden && f > 0.01
                onFChanged: if (!ring.ringUp && f >= 0.999) ring.setCursorHidden(false)
            }

            Item {
                id: scene
                anchors.fill: parent

                readonly property bool up: ring.shown && (ring.square || win.hud)
                property real ap: up ? 1 : 0
                Behavior on ap {
                    NumberAnimation {
                        duration: scene.up ? ring.popMs : ring.popOutMs
                        easing.type: scene.up ? Easing.OutBack : Easing.InCubic
                        easing.overshoot: 1.8
                    }
                }
                opacity: ring.quiet ? 0 : Math.min(1, ap * 1.8)
                Behavior on opacity { enabled: ring.quiet; NumberAnimation { duration: 120 } }

                Line { x: 0; y: fr.y;                    width: scene.width; height: 1; color: ring.guideTint; shown: win.hud && ring.guides }
                Line { x: 0; y: fr.y + fr.height - 1;    width: scene.width; height: 1; color: ring.guideTint; shown: win.hud && ring.guides; delay: 30 }
                Line { x: fr.x; y: 0;                    width: 1; height: scene.height; color: ring.guideTint; shown: win.hud && ring.guides; delay: 60 }
                Line { x: fr.x + fr.width - 1; y: 0;     width: 1; height: scene.height; color: ring.guideTint; shown: win.hud && ring.guides; delay: 90 }
                Line { x: 0; y: Math.round(fr.y + fr.height / 2); width: scene.width; height: 1; color: ring.axisTint; shown: win.hud && ring.centerAxes; delay: 120 }
                Line { x: Math.round(fr.x + fr.width / 2); y: 0;  width: 1; height: scene.height; color: ring.axisTint; shown: win.hud && ring.centerAxes; delay: 150 }

                // Frame
                Item {
                    id: fr

                    readonly property int t: Math.max(1, ring.thick)

                    readonly property real hs: Math.max(4, ring.half * (0.55 + 0.45 * scene.ap))
                    readonly property real sz: hs * 2

                    property real gp: win.hud ? 1 : 0
                    readonly property color ink: Qt.alpha(ring.tint, 1 - (1 - ring.frameInk) * (ring.square ? gp : 1))
                    Behavior on gp { NumberAnimation { duration: ring.morphMs; easing.type: Easing.OutCubic } }

                    readonly property real sx: win.lx - hs
                    readonly property real sy: win.ly - hs
                    readonly property real tx: ring.wx - win.modelData.x
                    readonly property real ty: ring.wy - win.modelData.y

                    x: Math.round(sx + (tx - sx) * gp)
                    y: Math.round(sy + (ty - sy) * gp)
                    width: Math.max(2 * t + 2, Math.round(sz + (ring.ww - sz) * gp))
                    height: Math.max(2 * t + 2, Math.round(sz + (ring.wh - sz) * gp))

                    readonly property int nearest: {
                        var best = 0, bd = 1e12
                        for (var i = 0; i < 4; i++) {
                            var px = x + ((i === 1 || i === 2) ? width : 0)
                            var py = y + (i >= 2 ? height : 0)
                            var dd = (win.lx - px) * (win.lx - px) + (win.ly - py) * (win.ly - py)
                            if (dd < bd) { bd = dd; best = i }
                        }
                        return best
                    }

                    Rectangle {
                        visible: Theme.light
                        anchors.fill: parent; anchors.margins: -1
                        color: "transparent"
                        border.width: 1; border.color: "#b3ffffff"
                    }
                    Item {
                        Rectangle { x: 0;               y: 0;                width: fr.width; height: fr.t;                  color: fr.ink; antialiasing: false }
                        Rectangle { x: 0;               y: fr.height - fr.t; width: fr.width; height: fr.t;                  color: fr.ink; antialiasing: false }
                        Rectangle { x: 0;               y: fr.t;             width: fr.t;     height: fr.height - 2 * fr.t;  color: fr.ink; antialiasing: false }
                        Rectangle { x: fr.width - fr.t; y: fr.t;             width: fr.t;     height: fr.height - 2 * fr.t;  color: fr.ink; antialiasing: false }
                    }

                }

                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        readonly property bool pulled: ring.grabMode === "resize" && fr.nearest === index
                        width: pulled ? 12 : 6
                        height: width
                        Behavior on width { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                        x: Math.round(fr.x + ((index === 1 || index === 2) ? fr.width : 0) - width / 2)
                        y: Math.round(fr.y + (index >= 2 ? fr.height : 0) - height / 2)
                        color: ring.tint
                        antialiasing: false
                        opacity: fr.gp * Math.min(1, ring.frameInk + 0.13)
                        visible: opacity > 0.02
                    }
                }

                // Coordinates
                Box { react: false; id: tg1; property string label; width: tt1.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt1; anchors.centerIn: parent; text: tg1.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } 
                    label: "X " + Math.round(ring.wx) + "   Y " + Math.round(ring.wy)
                    shown: win.hud
                    x: ring.clamp(fr.x, 6, scene.width - width - 6)
                    y: fr.y - height - 10 >= 6 ? fr.y - height - 10 : fr.y + 10
                }
                Box { react: false; id: tg2; property string label; width: tt2.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt2; anchors.centerIn: parent; text: tg2.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 }  label: String(Math.round(ring.wx));            shown: win.hud; delay: 40;  y: 6; x: ring.clamp(fr.x - width / 2, 6, scene.width - width - 6) }
                Box { react: false; id: tg3; property string label; width: tt3.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt3; anchors.centerIn: parent; text: tg3.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 }  label: String(Math.round(ring.wx + ring.ww));  shown: win.hud; delay: 70;  y: 6; x: ring.clamp(fr.x + fr.width - width / 2, 6, scene.width - width - 6) }
                Box { react: false; id: tg4; property string label; width: tt4.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt4; anchors.centerIn: parent; text: tg4.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 }  label: String(Math.round(ring.wy));            shown: win.hud; delay: 100; x: 6; y: ring.clamp(fr.y - height / 2, 6, scene.height - height - 6) }
                Box { react: false; id: tg5; property string label; width: tt5.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt5; anchors.centerIn: parent; text: tg5.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 }  label: String(Math.round(ring.wy + ring.wh));  shown: win.hud; delay: 130; x: 6; y: ring.clamp(fr.y + fr.height - height / 2, 6, scene.height - height - 6) }

                Box { react: false;
                    id: info
                    shown: win.hud
                    delay: 80
                    slideY: 10
                    width: 140
                    height: 46
                    readonly property bool roomy: fr.width > 200 && fr.height > 120
                    x: ring.clamp(fr.x + (fr.width - width) / 2, 6, scene.width - width - 6)
                    y: roomy ? Math.round(fr.y + (fr.height - height) / 2) : ring.clamp(fr.y + fr.height + 12, 6, scene.height - height - 6)

                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: ring.grabMode === "resize" ? "RESIZE" : "MOVE"
                            color: Theme.c("#99ffffff")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 10
                            font.letterSpacing: 2
                        }
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(ring.ww) + " × " + Math.round(ring.wh)
                            color: Theme.c("white")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 15
                            font.weight: Font.Medium
                        }
                    }
                }
            }
        }
    }
}
