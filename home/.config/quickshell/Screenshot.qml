import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: shot

    // Settings
    property bool blocked: false
    property int half: 34
    property int thick: 2
    property color tint: "#ffffff"
    property real dim: Settings.o.shotDim
    property int popMs: 150
    property int popOutMs: 90
    property int morphMs: 140
    property int holdMs: 260
    property int settleMs: 320
    property int grabMs: 70
    property bool freeze: Settings.o.shotFreeze
    property real frameInk: 0.22
    property color guideTint: "#59ffffff"
    property color axisTint: "#2effffff"
    property string saveDir: "Pictures/Screenshots"

    // State
    property bool show: false
    property bool busy: false
    property bool animating: false
    property bool capturing: false
    property bool solid: false
    property string frozen: ""
    property var pend: null
    property real lx0: 0
    property real ly0: 0
    property real lw: 0
    property real lh: 0
    readonly property string freezePath: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-freeze.png"
    property string kind: "area"
    property string mode: "copy"
    property bool dragging: false
    property bool locked: false
    property real gx: 0
    property real gy: 0
    property real ax: 0
    property real ay: 0
    property real rx: 0
    property real ry: 0
    property real rw: 0
    property real rh: 0
    property string geom: ""
    readonly property bool hasRect: dragging || locked
    readonly property bool idleHide: (kind === "area" || kind === "pick") && !hasRect
    readonly property bool picking: show && (kind === "area" || kind === "pick") && !locked
    signal picked(string geom)

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    function updateRect() {
        shot.rx = Math.min(shot.ax, shot.gx)
        shot.ry = Math.min(shot.ay, shot.gy)
        shot.rw = Math.abs(shot.gx - shot.ax)
        shot.rh = Math.abs(shot.gy - shot.ay)
    }

    function layoutBox() {
        var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9
        var sc = Quickshell.screens
        for (var i = 0; i < sc.length; i++) {
            x0 = Math.min(x0, sc[i].x); y0 = Math.min(y0, sc[i].y)
            x1 = Math.max(x1, sc[i].x + sc[i].width); y1 = Math.max(y1, sc[i].y + sc[i].height)
        }
        shot.lx0 = x0; shot.ly0 = y0; shot.lw = x1 - x0; shot.lh = y1 - y0
    }

    function begin(k, m) {
        if (shot.blocked) return
        if (shot.busy && !shot.animating) return
        holdTimer.stop()
        dropTimer.stop()
        grabTimer.stop()
        shot.animating = false
        shot.show = false
        shot.busy = true
        shot.kind = k
        shot.mode = m === "save" ? "save" : "copy"
        shot.dragging = false
        shot.locked = false
        shot.capturing = false
        shot.frozen = ""
        shot.solid = k === "area" && shot.freeze
        shot.pend = null
        shot.layoutBox()
        if (k === "area") { if (shot.freeze) freezeProc.running = true; else curProc.running = true }
        else if (k === "pick") curProc.running = true
        else if (k === "active") winProc.running = true
        else {
            shot.pend = { x: shot.lx0, y: shot.ly0, w: shot.lw, h: shot.lh }
            shot.geom = ""
            shot.capture()
        }
    }

    function lockOn(x, y, w, h, g) {
        shot.rx = x; shot.ry = y; shot.rw = w; shot.rh = h
        shot.gx = x + w / 2; shot.gy = y + h / 2
        shot.geom = g
        shot.locked = true
        shot.show = true
        holdTimer.restart()
    }

    function animate() {
        if (!shot.pend) { shot.busy = false; return }
        shot.animating = true
        shot.lockOn(shot.pend.x, shot.pend.y, shot.pend.w, shot.pend.h, shot.geom)
    }

    function finish() {
        shot.geom = Math.round(shot.rx) + "," + Math.round(shot.ry) + " " + Math.round(shot.rw) + "x" + Math.round(shot.rh)
        if (shot.kind === "area") {
            shot.capturing = true
            grabTimer.restart()
        } else {
            shot.show = false
            capTimer.restart()
        }
    }

    function cancel() {
        shot.show = false
        shot.dragging = false
        shot.locked = false
        shot.capturing = false
        shot.busy = false
        shot.animating = false
        holdTimer.stop()
        grabTimer.stop()
    }

    signal captured()
    function capture() {
        captured()
        capProc.command = ["sh", "-c",
            'g="$1"; m="$2"; d="$HOME/$3"\n' +
            'if [ "$m" = save ]; then\n' +
            '  mkdir -p "$d"; f="$d/$(date +%F_%H-%M-%S).png"\n' +
            '  if [ -n "$g" ]; then grim -l 3 -g "$g" "$f"; else grim -l 3 "$f"; fi && wl-copy -t image/png < "$f" &&\n' +
            '  { command -v notify-send >/dev/null && notify-send -a Screenshot "Screenshot saved" "$f"; true; }\n' +
            'else\n' +
            '  if [ -n "$g" ]; then grim -l 1 -g "$g" - | wl-copy -t image/png; else grim -l 1 - | wl-copy -t image/png; fi\n' +
            'fi',
            "sh", shot.geom, shot.mode, shot.saveDir]
        capProc.running = true
    }

    IpcHandler {
        target: "shot"
        function area(m: string): void { shot.begin("area", m) }
        function active(m: string): void { shot.begin("active", m) }
        function full(m: string): void { shot.begin("full", m) }
    }

    // Helpers
    Process {
        id: freezeProc
        command: ["sh", "-c", "grim -l 0 \"$1\"", "sh", shot.freezePath]
        onExited: code => {
            if (code === 0) shot.frozen = "file://" + shot.freezePath
            else shot.solid = false
            curProc.running = true
        }
    }
    Process {
        id: curProc
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse(text)
                    shot.gx = o.x
                    shot.gy = o.y
                    shot.show = true
                } catch (e) { shot.busy = false }
            }
        }
    }
    Process {
        id: winProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse(text)
                    if (o.size && o.size[0] > 0 && o.size[1] > 0) {
                        shot.pend = { x: o.at[0], y: o.at[1], w: o.size[0], h: o.size[1] }
                        shot.geom = o.at[0] + "," + o.at[1] + " " + o.size[0] + "x" + o.size[1]
                        shot.capture()
                    } else shot.busy = false
                } catch (e) { shot.busy = false }
            }
        }
    }
    Timer { id: holdTimer; interval: shot.holdMs; onTriggered: { shot.show = false; shot.animating = false; shot.busy = false } }
    Timer { id: dropTimer; interval: 80; onTriggered: shot.finish() }
    Timer { id: grabTimer; interval: shot.grabMs; onTriggered: shot.capture() }
    Timer { id: capTimer; interval: shot.settleMs; onTriggered: { shot.busy = false; shot.picked(shot.geom) } }
    Process {
        id: capProc
        onExited: {
            if (shot.kind === "area") {
                shot.show = false
                shot.busy = false
                Quickshell.execDetached(["rm", "-f", shot.freezePath])
            } else shot.animate()
        }
    }

    // Overlay
    Variants {
        model: Quickshell.screens.map(s => ({ scr: s, solid: shot.solid }))

        PanelWindow {
            id: win
            required property var modelData
            readonly property var scr: modelData.scr
            screen: scr

            readonly property real lx: shot.gx - scr.x
            readonly property real ly: shot.gy - scr.y

            visible: shot.show || scene.ap > 0.01
            color: modelData.solid ? "#000000" : "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "screenshot"
            WlrLayershell.keyboardFocus: shot.picking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            Region { id: clickThrough }
            mask: shot.picking ? null : clickThrough

            Image {
                visible: shot.frozen !== "" && (win.modelData.solid || (shot.kind === "area" && shot.show))
                x: shot.lx0 - win.scr.x
                y: shot.ly0 - win.scr.y
                width: shot.lw
                height: shot.lh
                source: shot.frozen
                cache: false
                asynchronous: false
                smooth: false
                fillMode: Image.Stretch
            }

            Item {
                id: scene
                anchors.fill: parent
                focus: true
                Keys.onPressed: e => { if (e.key === Qt.Key_Escape) { e.accepted = true; shot.cancel() } }

                property real ap: shot.show ? 1 : 0
                Behavior on ap {
                    NumberAnimation {
                        duration: shot.show ? shot.popMs : shot.popOutMs
                        easing.type: shot.show ? Easing.OutBack : Easing.InCubic
                        easing.overshoot: 1.6
                    }
                }
                opacity: Math.min(1, ap * 1.8)

                Item {
                id: ui
                anchors.fill: parent
                visible: !shot.capturing

                // Dimmed screen
                Rectangle { x: 0; y: 0; width: scene.width; height: Math.max(0, fr.y); color: Qt.rgba(0, 0, 0, shot.dim); clip: true; Canvas { x: -parent.x; y: -parent.y; width: scene.width; height: scene.height; onPaint: { const ctx = getContext("2d"); ctx.reset(); ctx.fillStyle = "rgba(255,255,255,0.15)"; for (let x = 48; x < width; x += 96) for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) } } } }
                Rectangle { x: 0; y: fr.y + fr.height; width: scene.width; height: Math.max(0, scene.height - fr.y - fr.height); color: Qt.rgba(0, 0, 0, shot.dim); clip: true; Canvas { x: -parent.x; y: -parent.y; width: scene.width; height: scene.height; onPaint: { const ctx = getContext("2d"); ctx.reset(); ctx.fillStyle = "rgba(255,255,255,0.15)"; for (let x = 48; x < width; x += 96) for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) } } } }
                Rectangle { x: 0; y: fr.y; width: Math.max(0, fr.x); height: fr.height; color: Qt.rgba(0, 0, 0, shot.dim); clip: true; Canvas { x: -parent.x; y: -parent.y; width: scene.width; height: scene.height; onPaint: { const ctx = getContext("2d"); ctx.reset(); ctx.fillStyle = "rgba(255,255,255,0.15)"; for (let x = 48; x < width; x += 96) for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) } } } }
                Rectangle { x: fr.x + fr.width; y: fr.y; width: Math.max(0, scene.width - fr.x - fr.width); height: fr.height; color: Qt.rgba(0, 0, 0, shot.dim); clip: true; Canvas { x: -parent.x; y: -parent.y; width: scene.width; height: scene.height; onPaint: { const ctx = getContext("2d"); ctx.reset(); ctx.fillStyle = "rgba(255,255,255,0.15)"; for (let x = 48; x < width; x += 96) for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) } } } }

                MouseArea {
                    anchors.fill: parent
                    enabled: shot.picking
                    hoverEnabled: true
                    cursorShape: Qt.CrossCursor
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onPositionChanged: m => {
                        shot.gx = m.x + win.scr.x
                        shot.gy = m.y + win.scr.y
                        if (shot.dragging) shot.updateRect()
                    }
                    onPressed: m => {
                        shot.gx = m.x + win.scr.x
                        shot.gy = m.y + win.scr.y
                        if (m.button === Qt.RightButton) { shot.cancel(); return }
                        shot.ax = shot.gx
                        shot.ay = shot.gy
                        shot.updateRect()
                        shot.dragging = true
                    }
                    onReleased: m => {
                        if (!shot.dragging) return
                        shot.dragging = false
                        if (shot.rw >= 6 && shot.rh >= 6) { shot.locked = true; dropTimer.restart() }
                    }
                }

                // Guide lines
                Line { x: 0; y: fr.y;                    width: scene.width; height: 1; color: shot.guideTint; shown: shot.show && !shot.idleHide; drawMs: 130; react: false }
                Line { x: 0; y: fr.y + fr.height - 1;    width: scene.width; height: 1; color: shot.guideTint; shown: shot.show && !shot.idleHide; delay: 10; drawMs: 130; react: false }
                Line { x: fr.x; y: 0;                    width: 1; height: scene.height; color: shot.guideTint; shown: shot.show && !shot.idleHide; delay: 20; drawMs: 130; react: false }
                Line { x: fr.x + fr.width - 1; y: 0;     width: 1; height: scene.height; color: shot.guideTint; shown: shot.show && !shot.idleHide; delay: 30; drawMs: 130; react: false }
                Line { x: 0; y: Math.round(fr.y + fr.height / 2); width: scene.width; height: 1; color: shot.axisTint; shown: shot.show; delay: 40; drawMs: 130; react: false }
                Line { x: Math.round(fr.x + fr.width / 2); y: 0;  width: 1; height: scene.height; color: shot.axisTint; shown: shot.show; delay: 50; drawMs: 130; react: false }

                Rectangle { x: fr.x; y: fr.y; width: fr.width; height: fr.height; color: Qt.rgba(0, 0, 0, shot.dim); visible: shot.idleHide }

                // Frame
                Item {
                    id: fr
                    readonly property int t: gp > 0.5 ? 1 : Math.max(1, shot.thick)
                    property real gp: shot.hasRect ? 1 : 0
                    readonly property color ink: Qt.alpha(shot.tint, 1 - (1 - shot.frameInk) * gp)
                    Behavior on gp { NumberAnimation { duration: shot.morphMs; easing.type: Easing.OutCubic } }
                    opacity: shot.idleHide ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }

                    readonly property real hs: Math.max(4, shot.half * (0.55 + 0.45 * scene.ap))
                    readonly property real sx: win.lx - hs
                    readonly property real sy: win.ly - hs
                    readonly property real tx: shot.rx - win.scr.x
                    readonly property real ty: shot.ry - win.scr.y

                    x: Math.round(sx + (tx - sx) * gp)
                    y: Math.round(sy + (ty - sy) * gp)
                    width: Math.max(2 * t + 2, Math.round(hs * 2 + (shot.rw - hs * 2) * gp))
                    height: Math.max(2 * t + 2, Math.round(hs * 2 + (shot.rh - hs * 2) * gp))

                    Rectangle { x: 0;               y: 0;                width: fr.width; height: fr.t;                  color: fr.ink; antialiasing: false }
                    Rectangle { x: 0;               y: fr.height - fr.t; width: fr.width; height: fr.t;                  color: fr.ink; antialiasing: false }
                    Rectangle { x: 0;               y: fr.t;             width: fr.t;     height: fr.height - 2 * fr.t;  color: fr.ink; antialiasing: false }
                    Rectangle { x: fr.width - fr.t; y: fr.t;             width: fr.t;     height: fr.height - 2 * fr.t;  color: fr.ink; antialiasing: false }
                }

                Brackets {
                    x: fr.x; y: fr.y; width: fr.width; height: fr.height
                    color: shot.tint
                    len: 18
                    opacity: fr.gp * fr.opacity * Math.min(1, shot.frameInk + 0.13)
                    visible: opacity > 0.02
                }

                // Coordinates
                Box { react: false; id: tg1; property string label; width: tt1.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt1; anchors.centerIn: parent; text: tg1.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: "X " + Math.round(shot.gx); shown: shot.show && fr.gp < 0.5 && !shot.idleHide; y: 6; x: shot.clamp(Math.round(win.lx) - width / 2, 6, scene.width - width - 6) }
                Box { react: false; id: tg2; property string label; width: tt2.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt2; anchors.centerIn: parent; text: tg2.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: "Y " + Math.round(shot.gy); shown: shot.show && fr.gp < 0.5 && !shot.idleHide; delay: 40; x: 6; y: shot.clamp(Math.round(win.ly) - height / 2, 6, scene.height - height - 6) }
                Box { react: false; id: tg3; property string label; width: tt3.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt3; anchors.centerIn: parent; text: tg3.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: "X " + Math.round(shot.rx) + "   Y " + Math.round(shot.ry); shown: shot.show && fr.gp > 0.5; x: shot.clamp(fr.x, 6, scene.width - width - 6); y: fr.y - height - 10 >= 6 ? fr.y - height - 10 : fr.y + 10 }
                Box { react: false; id: tg4; property string label; width: tt4.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt4; anchors.centerIn: parent; text: tg4.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: String(Math.round(shot.rx)); shown: shot.show && fr.gp > 0.5; delay: 40; y: 6; x: shot.clamp(fr.x - width / 2, 6, scene.width - width - 6) }
                Box { react: false; id: tg5; property string label; width: tt5.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt5; anchors.centerIn: parent; text: tg5.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: String(Math.round(shot.rx + shot.rw)); shown: shot.show && fr.gp > 0.5; delay: 70; y: 6; x: shot.clamp(fr.x + fr.width - width / 2, 6, scene.width - width - 6) }
                Box { react: false; id: tg6; property string label; width: tt6.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt6; anchors.centerIn: parent; text: tg6.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: String(Math.round(shot.ry)); shown: shot.show && fr.gp > 0.5; delay: 100; x: 6; y: shot.clamp(fr.y - height / 2, 6, scene.height - height - 6) }
                Box { react: false; id: tg7; property string label; width: tt7.implicitWidth + 18; height: 22; slideY: -8; Text { textFormat: Text.PlainText; id: tt7; anchors.centerIn: parent; text: tg7.label; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 } label: String(Math.round(shot.ry + shot.rh)); shown: shot.show && fr.gp > 0.5; delay: 130; x: 6; y: shot.clamp(fr.y + fr.height - height / 2, 6, scene.height - height - 6) }

                Box { react: false;
                    id: info
                    shown: shot.show && fr.gp > 0.5
                    delay: 80
                    slideY: 10
                    width: 170
                    height: 46
                    readonly property bool roomy: fr.width > 230 && fr.height > 120
                    x: shot.clamp(fr.x + (fr.width - width) / 2, 6, scene.width - width - 6)
                    y: roomy ? Math.round(fr.y + (fr.height - height) / 2) : shot.clamp(fr.y + fr.height + 12, 6, scene.height - height - 6)
                    Column {
                        anchors.centerIn: parent
                        spacing: 2
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: shot.kind === "pick" ? "RECORD  ·  AREA" : ((shot.kind === "active" ? "WINDOW" : (shot.kind === "full" ? "SCREEN" : "AREA")) + "  ·  " + (shot.mode === "save" ? "SAVE" : "COPY"))
                            color: Theme.c("#99ffffff")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 10
                            font.letterSpacing: 2
                        }
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Math.round(shot.rw) + " × " + Math.round(shot.rh)
                            color: Theme.c("white")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 15
                            font.weight: Font.Medium
                        }
                    }
                }

                Text { textFormat: Text.PlainText
                    x: 0
                    y: parent.height - 52
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: "Drag to select    Right click / Esc cancel"
                    color: "#b3ffffff"
                    font.family: "IBM Plex Sans"
                    font.pixelSize: 12
                    opacity: shot.picking && !shot.dragging ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }
                }
            }
        }
    }
}
