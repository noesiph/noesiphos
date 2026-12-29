import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris

PanelWindow {
    id: v
    property var ctl: null

    readonly property color ink: Theme.c("#ffffff")
    readonly property color dim: Theme.c("#66ffffff")
    readonly property color faint: Theme.c("#26ffffff")
    readonly property color orange: Theme.c("#fe8019")
    property color accent: orange

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "panel"
    WlrLayershell.keyboardFocus: ctl && ctl.on ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real fit: Math.min(1, width / 1460, height / 960)

    // Animation clock
    property real t: 0
    property int fps: 30
    signal tick(real dt)
    Timer {
        interval: Math.round(1000 / v.fps)
        repeat: true
        running: true
        property real last: Date.now()
        onTriggered: { const n = Date.now(); const dt = Math.min(0.1, (n - last) / 1000); last = n; v.t += dt; v.tick(dt) }
    }
    Connections {
        target: ff.target
        function onXChanged() { ff.wake() }
        function onYChanged() { ff.wake() }
        function onRotationChanged() { ff.wake() }
        function onScaleChanged() { ff.wake() }
    }
    property date now: new Date()
    Timer { interval: 100; repeat: true; running: true; onTriggered: v.now = new Date() }

    // Open / close
    property bool ready: false
    readonly property bool live: ready && ctl !== null && ctl.on
    Component.onCompleted: ready = true
    property real enter: live ? 1 : 0
    Behavior on enter { NumberAnimation { duration: v.live ? 600 : 360; easing.type: Easing.OutCubic } }
    onLiveChanged: if (!live && ready) outTimer.restart()
    Timer { id: outTimer; interval: 430; onTriggered: if (v.ctl && !v.ctl.on) v.ctl.done() }
    readonly property var frame: ff

    // Cursor
    property real mx: cx
    property real my: cy

    // Keys
    Item {
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => {
            const k = e.key
            if (k === Qt.Key_Escape || k === Qt.Key_Return || k === Qt.Key_Enter) v.ctl.close()
            else if (k === Qt.Key_R && (e.modifiers & Qt.ShiftModifier)) v.ctl.resetLayout()
            else if (k === Qt.Key_W && e.isAutoRepeat) {}
            else if (k === Qt.Key_W && (e.modifiers & Qt.ShiftModifier)) v.ctl.waterUndo()
            else if (k === Qt.Key_W) v.ctl.waterAdd()
            e.accepted = true
        }
    }

    // Background
    Rectangle {
        anchors.fill: parent
        color: Theme.scrim((v.ctl ? v.ctl.dimAmount : 0.35) * Math.min(1, v.enter * 2))
        HoverHandler { onPointChanged: { v.mx = point.position.x; v.my = point.position.y } }
    }
    MouseArea { anchors.fill: parent; onClicked: v.ctl.close() }

    Item {
        anchors.fill: parent
        opacity: Math.min(1, v.enter * 1.5)
        Canvas {
            anchors.fill: parent
            readonly property color cross: Theme.c("#26ffffff")
            onCrossChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                ctx.fillStyle = cross
                for (let x = 48; x < width; x += 96)
                    for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) }
            }
        }
        Text { textFormat: Text.PlainText; x: 28; y: 24; text: "NOESIPH//OS   SYS.IDLE   " + Qt.formatTime(v.now, "hh:mm:ss"); color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2 }
        Text { textFormat: Text.PlainText; anchors.right: parent.right; anchors.rightMargin: 28; y: 24; text: "SHOW-OFF MODE // ESC"; color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2 }
        Text { textFormat: Text.PlainText; x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 22; text: "W +" + (v.ctl ? v.ctl.waterGlass : 250) + " ML   SHIFT+W UNDO   SHIFT+R LAYOUT   ESC CLOSE"; color: v.faint; font.family: "Share Tech Mono"; font.pixelSize: 10; font.letterSpacing: 2 }
        Text { textFormat: Text.PlainText
            anchors.right: parent.right; anchors.rightMargin: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 22
            text: "X:" + String(Math.round(v.mx)).padStart(4, "0") + "  Y:" + String(Math.round(v.my)).padStart(4, "0")
            color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2
        }
    }

    // Hub
    Item {
        id: hub
        x: v.cx; y: v.cy
        scale: 0.6 + 0.4 * v.enter
        opacity: Math.min(1, v.enter * 3)
        Rectangle { x: -22; y: -22; width: 44; height: 44; color: "transparent"; border.color: v.dim; border.width: 1; rotation: v.t * 40 }
        Rectangle { x: -14; y: -14; width: 28; height: 28; color: "transparent"; border.color: v.orange; border.width: 1; rotation: -v.t * 70 }
        Rectangle { x: -4; y: -4; width: 8; height: 8; color: v.ink; opacity: 0.6 + 0.4 * Math.sin(v.t * 4) }
        GlitchText { x: -width / 2; y: 34; target: "HUB//NSPH-00"; color: v.dim; font.pixelSize: 10 }
    }

    component Link: Item {
        id: ln
        property var v: null
        property Item card: null
        property real phaseOff: 0
        anchors.fill: parent
        visible: card !== null && card.enter > 0.02
        opacity: card ? Math.min(1, card.enter * 1.4) : 0

        readonly property real hx: v ? Math.round(v.cx) : 0
        readonly property real hy: v ? Math.round(v.cy) : 0
        readonly property real ex: card ? Math.round(card.targetX) : hx
        readonly property real ey: card ? Math.round(card.targetY) : hy
        readonly property bool horiz: Math.abs(ex - hx) * 0.8 > Math.abs(ey - hy)
        readonly property real sgx: ex >= hx ? 1 : -1
        readonly property real sgy: ey >= hy ? 1 : -1
        readonly property real sx: horiz ? hx + sgx * 30 : hx
        readonly property real sy: horiz ? hy : hy + sgy * 30
        readonly property real px: horiz ? ex - sgx * (card ? card.width / 2 * v.fit : 0) : ex
        readonly property real py: horiz ? ey : ey - sgy * (card ? card.height / 2 * v.fit : 0)
        readonly property var pts: {
            const a = horiz ? Math.abs(py - sy) : Math.abs(px - sx)
            const b = horiz ? Math.abs(px - sx) : Math.abs(py - sy)
            const c = Math.min(14, a / 2, b / 4)
            const P = (along, across) => horiz ? Qt.point(along, across) : Qt.point(across, along)
            const a0 = horiz ? sx : sy, a1 = horiz ? px : py, c0 = horiz ? sy : sx, c1 = horiz ? py : px
            const da = c * (horiz ? sgx : sgy), dc = c * (horiz ? sgy : sgx), m = (a0 + a1) / 2
            return [P(a0, c0), P(m - da, c0), P(m, c0 + dc), P(m, c1 - dc), P(m + da, c1), P(a1, c1)]
        }
        readonly property var lens: {
            const out = [0]
            for (let k = 1; k < pts.length; k++) out.push(out[k - 1] + Math.hypot(pts[k].x - pts[k - 1].x, pts[k].y - pts[k - 1].y))
            return out
        }
        function at(d) {
            for (let k = 1; k < pts.length; k++)
                if (d <= lens[k] || k === pts.length - 1) {
                    const seg = Math.max(0.001, lens[k] - lens[k - 1]), f = Math.min(1, Math.max(0, (d - lens[k - 1]) / seg))
                    return Qt.point(pts[k - 1].x + (pts[k].x - pts[k - 1].x) * f, pts[k - 1].y + (pts[k].y - pts[k - 1].y) * f)
                }
            return pts[0]
        }

        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: Theme.c("#73ffffff")
                strokeWidth: 1.5
                fillColor: "transparent"
                strokeStyle: ShapePath.DashLine
                dashPattern: [1, 2.5]
                capStyle: ShapePath.FlatCap
                PathPolyline { path: ln.pts }
            }
        }
        Rectangle { x: ln.sx - 2; y: ln.sy - 2; width: 4; height: 4; color: Theme.c("#8cffffff") }
        Rectangle { x: ln.px - 4; y: ln.py - 4; width: 8; height: 8; color: Theme.c("#000000"); border.color: ln.v ? ln.v.ink : "white"; border.width: 1
            Rectangle { anchors.centerIn: parent; width: 2; height: 2; color: ln.v ? ln.v.orange : "orange" } }
        Rectangle {
            readonly property real u: ((ln.v ? ln.v.t : 0) * 0.35 + ln.phaseOff) % 1
            readonly property point q: ln.at(u * ln.lens[ln.lens.length - 1])
            x: q.x - 2; y: q.y - 2
            width: 4; height: 4
            color: Theme.c("#fe8019")
        }
    }

    // Widget
    component Card: Item {
        id: card
        property var v: null
        property string name: ""
        property string title: ""
        property string serial: ""
        property int order: 0
        property real homeX: 0
        property real homeY: 0
        default property alias content: body.data

        readonly property var saved: v.ctl && v.ctl.layout[name] ? v.ctl.layout[name] : null
        property real offX: saved ? saved.x : homeX
        property real offY: saved ? saved.y : homeY
        onSavedChanged: { offX = saved ? saved.x : homeX; offY = saved ? saved.y : homeY }

        property real enter: v && v.live ? 1 : 0
        Behavior on enter {
            SequentialAnimation {
                PauseAnimation { duration: card.v && card.v.live ? 80 + card.order * 70 : card.order * 20 }
                NumberAnimation {
                    duration: card.v && card.v.live ? 720 : 280
                    easing.type: card.v && card.v.live ? Easing.OutBack : Easing.InBack
                    easing.overshoot: 2.6
                }
            }
        }

        x: v.cx + offX * v.fit * enter - width / 2
        y: v.cy + offY * v.fit * enter - height / 2
        scale: v.fit * (0.25 + 0.75 * Math.max(0, enter))
        opacity: Math.min(1, Math.max(0, enter) * 1.6)
        rotation: tilt

        readonly property real targetX: x + width / 2
        readonly property real targetY: y + height / 2
        property real tilt: 0
        Behavior on tilt { SpringAnimation { spring: 3; damping: 0.2 } }
        Timer { id: still; interval: 80; onTriggered: card.tilt = 0 }

        Rectangle { anchors.fill: parent; color: Theme.c("#d9000000"); border.color: Theme.c("#33ffffff"); border.width: 1 }
        Repeater {
            model: 4
            Item {
                required property int index
                x: index % 2 === 0 ? -1 : card.width - 11
                y: index < 2 ? -1 : card.height - 11
                Rectangle { x: index % 2 === 0 ? 0 : 10; width: 2; height: 12; color: v.ink }
                Rectangle { y: index < 2 ? 0 : 10; width: 12; height: 2; color: v.ink }
            }
        }
        Rectangle { x: 14; y: 15; width: 6; height: 6; color: v.orange; opacity: 0.5 + 0.5 * Math.sin(v.t * 3 + card.order) }
        GlitchText { x: 28; y: 11; target: card.title; run: card.enter > 0.5; color: v.ink; font.pixelSize: 11; font.letterSpacing: 2.5 }
        Text { textFormat: Text.PlainText; anchors.right: parent.right; anchors.rightMargin: 16; y: 12; text: card.serial; color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 10; font.letterSpacing: 1.5 }
        Rectangle { x: 14; y: 32; width: card.width - 28; height: 1; color: Theme.c("#26ffffff") }

        Item { id: body; x: 16; y: 42; width: card.width - 32; height: card.height - 56 }

        property real sx: 0
        property real sy: 0
        property real lastTx: 0
        DragHandler {
            target: null
            onActiveChanged: {
                if (active) { card.sx = card.offX; card.sy = card.offY; card.lastTx = 0 }
                else v.ctl.savePos(card.name, card.offX, card.offY)
            }
            onTranslationChanged: {
                card.offX = card.sx + translation.x / v.fit
                card.offY = card.sy + translation.y / v.fit
                card.tilt = Math.max(-9, Math.min(9, (translation.x - card.lastTx) * 0.8))
                card.lastTx = translation.x
                still.restart()
            }
        }
        FrameTarget { frame: card.v ? card.v.frame : null }
    }

    // Data
    readonly property var player: {
        const ps = Mpris.players.values
        let any = null
        for (let i = 0; i < ps.length; i++) {
            if (ps[i].isPlaying && (ps[i].identity || "").toLowerCase().indexOf("spotify") >= 0) return ps[i]
            if (ps[i].isPlaying && !any) any = ps[i]
        }
        return any || (ps.length > 0 ? ps[0] : null)
    }
    readonly property bool playing: player !== null && player.isPlaying
    Timer { interval: 1000; repeat: true; running: v.playing; onTriggered: v.player.positionChanged() }

    readonly property string artUrl: player ? (player.trackArtUrl || "") : ""
    onArtUrlChanged: { if (artUrl) artCanvas.loadImage(artUrl); else accent = orange }
    Canvas {
        id: artCanvas
        width: 6; height: 6
        visible: false
        onImageLoaded: requestPaint()
        readonly property bool light: Theme.light
        onLightChanged: requestPaint()
        onPaint: {
            if (!v.artUrl || !isImageLoaded(v.artUrl)) return
            const ctx = getContext("2d")
            ctx.drawImage(v.artUrl, 0, 0, 6, 6)
            const d = ctx.getImageData(0, 0, 6, 6).data
            let best = null, score = -1
            for (let i = 0; i < d.length; i += 4) {
                const c = Qt.rgba(d[i] / 255, d[i + 1] / 255, d[i + 2] / 255, 1)
                const sc = c.hsvSaturation * 0.7 + c.hsvValue * 0.3
                if (sc > score) { score = sc; best = c }
            }
            if (!best) return
            v.accent = Qt.hsva(best.hsvHue < 0 ? 0 : best.hsvHue, Math.min(0.85, best.hsvSaturation), Theme.light ? Math.min(0.5, best.hsvValue) : Math.max(0.75, best.hsvValue), 1)
        }
    }

    property var bars: []
    Process {
        running: v.playing
        command: ["cava", "-p", Quickshell.shellPath("cava-showoff.conf")]
        stdout: SplitParser {
            onRead: data => {
                const p = data.split(";")
                const out = []
                for (let i = 0; i < p.length; i++) if (p[i] !== "") out.push(Math.min(100, parseInt(p[i]) || 0) / 100)
                v.bars = out
            }
        }
        onRunningChanged: if (!running) v.bars = []
    }

    // Helpers
    function pad2(n) { return (n < 10 ? "0" : "") + n }
    component Segs: Row {
        property real value: 0
        property int count: 24
        property color on: Theme.c("#ffffff")
        property real segW: 6
        property real segH: 8
        spacing: 2
        Repeater {
            model: parent.count
            Rectangle {
                required property int index
                width: parent.segW; height: parent.segH
                color: parent.on
                opacity: index < Math.round(parent.value * parent.count) ? 1 : 0.1
            }
        }
    }

    // Widgets

    Link { v: v; card: clockCard; phaseOff: 0.0 }
    Link { v: v; card: musicCard; phaseOff: 0.4 }
    Link { v: v; card: rateCard; phaseOff: 0.9 }
    Link { v: v; card: hydroCard; phaseOff: 0.6 }

    // Clock
    Card {
        v: v
        id: clockCard
        name: "clock"; title: "CHRONO"; serial: "N-01"; order: 0
        width: 280; height: 340
        homeX: -560; homeY: -150

        Item {
            id: face
            width: 220; height: 220
            anchors.horizontalCenter: parent.horizontalCenter
            readonly property real r: width / 2
            readonly property real sec: v.now.getSeconds() + v.now.getMilliseconds() / 1000
            readonly property real min: v.now.getMinutes() + sec / 60
            readonly property real hr: (v.now.getHours() % 12) + min / 60
            Rectangle { anchors.fill: parent; radius: width / 2; color: "transparent"; border.color: Theme.c("#40ffffff"); border.width: 1 }
            Repeater {
                model: 60
                Item {
                    required property int index
                    x: face.r; y: face.r
                    rotation: index * 6
                    Rectangle {
                        readonly property bool major: index % 5 === 0
                        x: major ? -1 : -0.5
                        y: -face.r + 6
                        width: major ? 2 : 1
                        height: major ? 9 : 3
                        color: major ? v.ink : Theme.c("#59ffffff")
                    }
                }
            }
            Item { x: face.r; y: face.r; rotation: face.hr * 30
                Rectangle { x: -1; y: -face.r * 0.5; width: 2; height: face.r * 0.5 + 8; color: v.ink } }
            Item { x: face.r; y: face.r; rotation: face.min * 6
                Rectangle { x: -0.5; y: -face.r * 0.78; width: 1; height: face.r * 0.78 + 10; color: v.ink } }
            Item { x: face.r; y: face.r; rotation: face.sec * 6
                Rectangle { x: -0.5; y: -face.r * 0.9; width: 1; height: face.r * 0.9 + 16; color: v.orange } }
            Rectangle { x: face.r - 3; y: face.r - 3; width: 6; height: 6; color: v.orange; visible: v.now.getMilliseconds() < 500 }
        }
        DotText {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 232
            dot: 3.5
            text: v.pad2(v.now.getHours()) + (v.now.getMilliseconds() < 500 ? ":" : " ") + v.pad2(v.now.getMinutes())
        }
        Text { textFormat: Text.PlainText
            anchors.horizontalCenter: parent.horizontalCenter
            y: 272
            text: Qt.formatDate(v.now, "ddd dd.MM.yyyy").toUpperCase() + "  ·  " + v.pad2(v.now.getSeconds())
            color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2
        }
    }

    // Music
    Card {
        v: v
        id: musicCard
        name: "music"; title: v.playing ? "AUDIO // LIVE" : "AUDIO // IDLE"; serial: "N-03"; order: 2
        width: 400; height: 300
        homeX: 500; homeY: -170

        Item {
            width: 104; height: 104
            Image {
                anchors.fill: parent
                source: v.artUrl
                sourceSize: Qt.size(26, 26)
                smooth: false
                fillMode: Image.PreserveAspectCrop
                visible: status === Image.Ready
            }
            Rectangle { anchors.fill: parent; color: "transparent"; border.color: Theme.c("#33ffffff"); border.width: 1 }
            Text { textFormat: Text.PlainText; anchors.centerIn: parent; visible: !v.artUrl; text: "NO\nSIGNAL"; horizontalAlignment: Text.AlignHCenter; color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2 }
        }
        Column {
            x: 120; width: parent.width - 120
            spacing: 4
            GlitchText { width: parent.width; elide: Text.ElideRight; target: v.player ? (v.player.trackTitle || "—") : "NOTHING PLAYING"; font.family: "IBM Plex Sans"; font.pixelSize: 15; font.letterSpacing: 0 }
            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: v.player ? (v.player.trackArtist || "") : ""; color: v.dim; font.family: "IBM Plex Sans"; font.pixelSize: 12 }
            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: v.player ? (v.player.trackAlbum || "").toUpperCase() : ""; color: v.faint; font.family: "Share Tech Mono"; font.pixelSize: 10; font.letterSpacing: 1.5 }
            Item { width: 1; height: 8 }
            Segs {
                count: 24; segW: 9; segH: 4
                on: v.accent
                value: v.player && v.player.length > 0 ? v.player.position / v.player.length : 0
            }
            Text { textFormat: Text.PlainText
                text: v.player && v.player.length > 0
                      ? Math.floor(v.player.position / 60) + ":" + v.pad2(Math.floor(v.player.position % 60)) + "  /  " + Math.floor(v.player.length / 60) + ":" + v.pad2(Math.floor(v.player.length % 60))
                      : "--:--"
                color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 10; font.letterSpacing: 1.5
            }
        }
        Item {
            y: 124
            width: parent.width; height: 110
            Row {
                anchors.bottom: parent.bottom
                spacing: 3
                Repeater {
                    model: 36
                    Rectangle {
                        required property int index
                        readonly property real val: index < v.bars.length ? v.bars[index] : 0
                        width: (musicCard.width - 32 - 35 * 3) / 36
                        height: Math.max(3, Math.ceil(val * 14) / 14 * 108)
                        anchors.bottom: parent.bottom
                        color: v.accent
                        opacity: v.playing ? 0.95 : 0.25
                        Behavior on height { NumberAnimation { duration: 60 } }
                    }
                }
            }
            Repeater {
                model: 14
                Rectangle { required property int index; y: index * (110 / 14); width: parent.width; height: 2; color: Theme.c("#000000") }
            }
        }
    }

    // Exchange rate
    Card {
        v: v
        id: rateCard
        name: "rate"; title: "USD // EUR"; serial: "N-06"; order: 5
        width: 300; height: 132
        homeX: -120; homeY: -330

        readonly property real delta: v.ctl && v.ctl.ratePrev > 0 ? (v.ctl.rate - v.ctl.ratePrev) / v.ctl.ratePrev * 100 : 0
        Row {
            spacing: 10
            Text { textFormat: Text.PlainText; text: "€"; color: v.dim; font.family: "Share Tech Mono"; font.pixelSize: 14; anchors.bottom: parent.bottom }
            DotText { dot: 4; text: v.ctl && v.ctl.rate > 0 ? v.ctl.rate.toFixed(3) : "-----" }
        }
        Text { textFormat: Text.PlainText
            y: 44
            text: !v.ctl ? "" : v.ctl.rateState === "loading" ? "FETCHING…" : v.ctl.rateState === "error" ? "OFFLINE // NO DATA"
                  : (rateCard.delta === 0 ? "■ 0.00%" : (rateCard.delta > 0 ? "▲ +" : "▼ ") + rateCard.delta.toFixed(2) + "%")
            color: rateCard.delta > 0 ? v.orange : v.dim
            font.family: "Share Tech Mono"; font.pixelSize: 12; font.letterSpacing: 1.5
        }
        Text { textFormat: Text.PlainText
            anchors.bottom: parent.bottom
            text: v.ctl && v.ctl.rateAt > 0 ? "UPDATED " + Qt.formatDateTime(new Date(v.ctl.rateAt), "dd.MM hh:mm") + "  //  1 USD" : "1 USD"
            color: v.faint; font.family: "Share Tech Mono"; font.pixelSize: 10; font.letterSpacing: 1.5
        }
    }

    // Water drunk today
    Card {
        v: v
        id: hydroCard
        name: "hydro"; title: "HYDRO"; serial: "N-07"; order: 3
        width: 300; height: 380
        homeX: 500; homeY: 250

        readonly property int glassesLeft: v.ctl ? Math.max(0, Math.ceil((v.ctl.waterGoal - v.ctl.waterMl) / v.ctl.waterGlass)) : 0
        Text { textFormat: Text.PlainText
            y: 2
            text: hydroCard.glassesLeft === 0 ? "GOAL REACHED" : hydroCard.glassesLeft + (hydroCard.glassesLeft === 1 ? " GLASS TO GO" : " GLASSES TO GO")
            color: hydroCard.glassesLeft === 0 ? v.orange : v.dim
            font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2
        }
        Row {
            anchors.right: parent.right
            spacing: 6
            Repeater {
                model: [{ t: "↶", w: 28, main: false, f: () => v.ctl.waterUndo() }, { t: "+ " + (v.ctl ? v.ctl.waterGlass : 250) + " ML", w: 84, main: true, f: () => v.ctl.waterAdd() }]
                Rectangle {
                    required property var modelData
                    width: modelData.w; height: 20
                    color: hov.hovered ? Theme.c("#26ffffff") : "transparent"
                    border.color: modelData.main ? v.orange : Theme.c("#59ffffff"); border.width: 1
                    Text { textFormat: Text.PlainText; anchors.centerIn: parent; text: parent.modelData.t; color: parent.modelData.main ? v.orange : v.ink
                           font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 1.5 }
                    HoverHandler { id: hov; cursorShape: Qt.PointingHandCursor }
                    TapHandler { onTapped: parent.modelData.f() }
                }
            }
        }
        Hydro { v: v; y: 30; width: parent.width; height: parent.height - 30 }
    }

    // Cursor ring
    FocusFrame {
        id: ff
        anchors.fill: parent
        z: 50
        active: true
        canSleep: true
        cursorX: v.mx
        cursorY: v.my
        tint: v.ink
    }
}
