import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: cd

    property bool hidden: false

    PersistentProperties {
        id: keep
        reloadableId: "countdown"
        property real endAt: 0
        property real pausedLeft: 0
        property real total: 0
        property bool ringing: false
        property real ringAt: 0
        property int setSec: 25 * 60
        property bool shown: false
    }
    property bool grab: false

    readonly property bool running: keep.endAt > 0
    readonly property bool paused: !running && keep.pausedLeft > 0
    readonly property bool ringing: keep.ringing
    readonly property bool active: running || paused || ringing

    property real now: Date.now()
    readonly property real left: running ? Math.max(0, keep.endAt - now)
                               : paused ? keep.pausedLeft
                               : ringing ? 0 : keep.setSec * 1000
    readonly property int leftSec: Math.ceil(left / 1000)
    readonly property real frac: (running || paused) && keep.total > 0 ? Math.min(1, left / keep.total) : (ringing ? 0 : 1)
    readonly property string mm: String(Math.min(99, Math.floor(leftSec / 60))).padStart(2, "0")
    readonly property string ss: String(leftSec % 60).padStart(2, "0")
    readonly property string text: mm + ":" + ss
    readonly property string state: ringing ? "TIME'S UP" : running ? "RUNNING" : paused ? "PAUSED" : "SET"

    // Actions
    function setTo(sec) { keep.setSec = Math.max(10, Math.min(5999, Math.round(sec))) }
    property string typed: ""
    function applyTyped() {
        const parts = typed.split(":")
        const m = parseInt(parts[0] || "0"), sec = parts.length > 1 ? Math.min(59, parseInt(parts[1] || "0")) : 0
        keep.setSec = Math.min(5999, m * 60 + sec)
    }
    function typeKey(ch) {
        if (running || paused) return
        if (ringing) dismiss()
        let t = typed + ch
        if (t === ":") t = "0:"
        const parts = t.split(":")
        if (parts.length > 2 || parts[0].length > 2 || (parts.length > 1 && parts[1].length > 2)) return
        typed = t
        applyTyped()
    }
    function backspace() {
        if (typed === "") { reset(); return }
        typed = typed.slice(0, -1)
        if (typed === "") keep.setSec = 0; else applyTyped()
    }
    function start() {
        typed = ""
        if (!paused && keep.setSec < 1) return
        now = Date.now()
        if (paused) keep.endAt = now + keep.pausedLeft
        else { keep.total = keep.setSec * 1000; keep.endAt = now + keep.total }
        keep.pausedLeft = 0
        keep.ringing = false
    }
    function startFor(sec) { setTo(sec); keep.pausedLeft = 0; keep.endAt = 0; start() }
    function pause() {
        if (!running) return
        now = Date.now()
        keep.pausedLeft = Math.max(1000, keep.endAt - now)
        keep.endAt = 0
    }
    function playPause() {
        if (ringing) { dismiss(); return }
        if (running) pause(); else start()
    }
    function reset() { keep.endAt = 0; keep.pausedLeft = 0; keep.total = 0; keep.ringing = false }
    function dismiss() { keep.ringing = false; keep.total = 0 }
    function addSec(s) {
        if (running) {
            keep.endAt = Math.max(Date.now() + 1000, keep.endAt + s * 1000)
            keep.total = Math.max(keep.total, keep.endAt - Date.now())
        } else if (paused) {
            keep.pausedLeft = Math.max(1000, keep.pausedLeft + s * 1000)
            keep.total = Math.max(keep.total, keep.pausedLeft)
        } else if (!ringing) setTo(keep.setSec + s)
    }
    function ring() {
        keep.endAt = 0; keep.pausedLeft = 0
        keep.ringing = true
        keep.ringAt = Date.now()
    }
    function chime() {
        if (Settings.o.timerSound)
            Quickshell.execDetached(["pw-play", "--volume", String(Settings.o.timerVolume), Quickshell.shellPath("sfx/ef_timer.wav")])
    }
    function show() { if (!active) keep.setSec = Settings.o.timerMin * 60; keep.shown = true; grab = true; typed = "" }
    function hide() { keep.shown = false; grab = false }
    function toggle() {
        if (ringing) { dismiss(); return }
        if (grab) { grab = false; if (!active) keep.shown = false }
        else show()
    }

    IpcHandler {
        target: "timer"
        function toggle(): void { cd.toggle() }
        function open(): void { cd.show() }
        function close(): void { cd.hide() }
        function start(min: int): void { if (min > 0) cd.startFor(min * 60); else cd.start() }
        function startSec(sec: int): void { cd.startFor(sec) }
        function pause(): void { cd.pause() }
        function reset(): void { cd.reset() }
        function dismiss(): void { cd.dismiss() }
        function status(): string { return cd.state + " " + cd.text }
    }

    // Clock
    Timer {
        running: cd.running
        repeat: true
        interval: 250
        triggeredOnStart: true
        onTriggered: {
            cd.now = Date.now()
            if (cd.left <= 0) cd.ring()
        }
    }
    readonly property int pulseMs: 1300
    property int pulseN: 0
    signal pulse()
    Timer {
        running: cd.ringing
        repeat: true
        interval: cd.pulseMs
        triggeredOnStart: true
        onRunningChanged: if (running) cd.pulseN = 0
        onTriggered: {
            if (Date.now() - keep.ringAt > Math.max(5, Settings.o.timerRingSec) * 1000) { cd.dismiss(); return }
            if (cd.pulseN % 2 === 0) cd.chime()
            cd.pulseN++
            cd.pulse()
        }
    }
    required property int stripH
    property bool stripTaken: false
    readonly property bool stripOn: (keep.shown || active) && !hidden
    readonly property real margin: Settings.o.hlGapsOut
    readonly property real tw: clockItem.width + 24
    readonly property real th: clockItem.height + 16
    readonly property real tx: win.width - margin - clockItem.width - 12
    readonly property real ty: win.screen ? win.screen.height - stripH / 2 - th / 2 : 0

    // Strip
    PanelWindow {
        visible: cd.stripOn && !cd.stripTaken
        anchors { bottom: true; left: true; right: true }
        implicitHeight: 1
        exclusiveZone: cd.stripH
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "timer-gap"
    }
    PanelWindow {
        id: win
        visible: cd.stripOn || body.p > 0.01
        anchors { bottom: true; left: true; right: true }
        implicitHeight: cd.stripH
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "timer"
        WlrLayershell.keyboardFocus: cd.grab && cd.stripOn ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        mask: Region { item: hit }

        Item {
            id: keys
            anchors.fill: parent
            focus: true
            Keys.onPressed: ev => {
                const k = ev.key, sh = ev.modifiers & Qt.ShiftModifier
                if (k === Qt.Key_Escape) {
                    if (cd.ringing) cd.dismiss()
                    else if (cd.active) cd.grab = false
                    else cd.hide()
                } else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) {
                    if (cd.ringing && k !== Qt.Key_Space) cd.startFor(keep.setSec)
                    else { cd.playPause(); if (cd.running) cd.grab = false }
                } else if (k === Qt.Key_Up || k === Qt.Key_K) cd.addSec(sh ? 300 : 60)
                else if (k === Qt.Key_Down || k === Qt.Key_J) cd.addSec(sh ? -300 : -60)
                else if (k === Qt.Key_Right || k === Qt.Key_L) cd.addSec(10)
                else if (k === Qt.Key_Left || k === Qt.Key_H) cd.addSec(-10)
                else if (k >= Qt.Key_0 && k <= Qt.Key_9) { cd.typeKey(String(k - Qt.Key_0)); ev.accepted = true; return }
                else if (k === Qt.Key_Colon || k === Qt.Key_Period || k === Qt.Key_Semicolon) { cd.typeKey(":"); ev.accepted = true; return }
                else if (k === Qt.Key_Backspace) { cd.backspace(); ev.accepted = true; return }
                else if (k === Qt.Key_R) cd.reset()
                else if (k === Qt.Key_Q) cd.hide()
                else return
                cd.typed = ""
                ev.accepted = true
            }
        }

        Item {
            id: hit
            x: body.x - 10; y: body.y - 8
            width: body.width + 20; height: body.height + 16
            MouseArea {
                anchors.fill: parent
                onClicked: { if (cd.ringing) cd.dismiss(); else cd.grab = !cd.grab || !cd.active }
                onWheel: w => { cd.addSec((w.angleDelta.y > 0 ? 1 : -1) * ((w.modifiers & Qt.ShiftModifier) ? 300 : 60)) }
            }
        }

        Row {
            id: body
            anchors { right: parent.right; rightMargin: cd.margin; verticalCenter: parent.verticalCenter }
            spacing: 14
            property real p: cd.stripOn ? 1 : 0
            Behavior on p { NumberAnimation { duration: cd.stripOn ? 320 : 200; easing.type: cd.stripOn ? Easing.OutBack : Easing.InCubic } }
            opacity: Math.min(1, p * 1.4)
            transform: Translate { y: (1 - body.p) * 26 }

            Column {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                Text { textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: "TIMER // " + cd.state
                    color: cd.ringing || cd.grab ? Theme.c("#ccffffff") : Theme.c("#80ffffff")
                    font.family: "Share Tech Mono"; font.pixelSize: 9; font.letterSpacing: 2
                }
                Text { textFormat: Text.PlainText
                    anchors.right: parent.right
                    text: {
                        if (cd.ringing) return cd.grab ? "ENTER AGAIN  ·  ESC STOP" : "CLICK TO STOP"
                        if (!cd.grab) return cd.running ? "ENDS " + Qt.formatDateTime(new Date(keep.endAt), "HH:mm") : "CLICK TO EDIT"
                        if (cd.running) return "UP DN ±1M  ·  SPACE PAUSE  ·  R RESET  ·  ESC"
                        if (cd.paused) return "SPACE RESUME  ·  R RESET  ·  ESC"
                        return cd.typed !== "" ? "TYPING " + cd.typed + "  ·  ENTER START  ·  BKSP" : "TYPE 25 OR 1:30  ·  ARROWS ±  ·  ENTER START  ·  ESC"
                    }
                    color: Theme.c("#59ffffff")
                    font.family: "Share Tech Mono"; font.pixelSize: 9; font.letterSpacing: 2
                }
            }

            Item {
                id: clockItem
                anchors.verticalCenter: parent.verticalCenter
                width: digits.width
                height: digits.height + 6
                TextMetrics { id: zero; font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: 30; text: "0" }
                Row {
                    id: digits
                    transformOrigin: Item.Center
                    property real kick: 0
                    scale: 1 + 0.08 * kick
                    opacity: cd.ringing ? 0.35 + 0.65 * flash.v : (cd.paused ? breath.v : 1)
                    Connections {
                        target: cd
                        function onLeftSecChanged() { if (cd.running && cd.leftSec <= 10) kickAnim.restart() }
                    }
                    NumberAnimation { id: kickAnim; target: digits; property: "kick"; from: 1; to: 0; duration: 380; easing.type: Easing.OutCubic }

                    readonly property int dir: cd.running || cd.ringing ? 1 : setDir.v
                    readonly property real cw: Math.ceil(zero.advanceWidth) + 1
                    TimerDigit { text: cd.mm[0]; dir: digits.dir; cellW: digits.cw; size: 30 }
                    TimerDigit { text: cd.mm[1]; dir: digits.dir; cellW: digits.cw; size: 30 }
                    Text { textFormat: Text.PlainText
                        width: digits.cw * 0.55
                        horizontalAlignment: Text.AlignHCenter
                        text: ":"
                        color: Theme.c("white")
                        font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: 30
                        y: -2
                        opacity: cd.running ? (cd.leftSec % 2 === 0 ? 1 : 0.3) : 1
                        Behavior on opacity { NumberAnimation { duration: 180 } }
                    }
                    TimerDigit { text: cd.ss[0]; dir: digits.dir; cellW: digits.cw; size: 30 }
                    TimerDigit { text: cd.ss[1]; dir: digits.dir; cellW: digits.cw; size: 30 }
                }
                Rectangle {
                    anchors { bottom: parent.bottom; right: parent.right }
                    height: 1
                    color: Theme.c("white")
                    opacity: cd.active ? 0.8 : 0.15
                    width: Math.round(digits.width * cd.frac)
                    Behavior on width { enabled: cd.running && cd.stripOn; NumberAnimation { duration: 250 } }
                    Behavior on opacity { NumberAnimation { duration: 200 } }
                }
            }
        }

        QtObject {
            id: setDir
            property int v: 1
            property int last: keep.setSec
            property int cur: keep.setSec
            onCurChanged: { v = cur > last ? -1 : 1; last = cur }
        }
        QtObject {
            id: breath
            property real v: 1
            property real from: 0
            property Timer a: Timer {
                running: cd.paused && win.visible
                repeat: true
                interval: 33
                onRunningChanged: { breath.from = Date.now(); breath.v = 1 }
                onTriggered: breath.v = 0.65 + 0.35 * Math.cos(Math.PI * (Date.now() - breath.from) / 900)
            }
        }
        QtObject {
            id: flash
            property real v: 0
            property SequentialAnimation a: SequentialAnimation {
                id: flashAnim
                NumberAnimation { target: flash; property: "v"; to: 1; duration: 90 }
                NumberAnimation { target: flash; property: "v"; to: 0.2; duration: 700; easing.type: Easing.OutCubic }
            }
        }
        Connections { target: cd; function onPulse() { flashAnim.restart() } }
    }

    // Ring
    PanelWindow {
        id: ringWin
        property real p: cd.ringing ? 1 : 0
        Behavior on p { NumberAnimation { duration: cd.ringing ? 150 : 400 } }
        visible: p > 0.01 && !cd.hidden
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "timer-ring"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        readonly property real lw: Settings.o.timerRingThick
        readonly property real speed: 3.2
        property real t: 9999
        NumberAnimation on t { id: tAnim; running: false; from: 0; to: cd.pulseMs; duration: cd.pulseMs }
        Connections {
            target: cd
            function onPulse() { if (!cd.hidden) { winQuery.running = true; tAnim.restart() } }
        }

        property var wins: []
        property string winsKey: ""
        Process {
            id: winQuery
            command: ["sh", "-c", "hyprctl -j monitors; echo '@@SPLIT@@'; hyprctl -j clients"]
            stdout: StdioCollector {
                onStreamFinished: {
                    try {
                        const parts = text.split("@@SPLIT@@")
                        const mons = JSON.parse(parts[0]), cls = JSON.parse(parts[1])
                        const m = mons.find(x => x.focused) || mons[0]
                        const ws = [m.activeWorkspace.id, m.specialWorkspace ? m.specialWorkspace.id : 0]
                        const out = []
                        for (const c of cls) {
                            if (!c.mapped || c.hidden || c.monitor !== m.id || ws.indexOf(c.workspace.id) < 0) continue
                            out.push({ x: c.at[0] - m.x - 3, y: c.at[1] - m.y - 3, w: c.size[0] + 6, h: c.size[1] + 6 })
                        }
                        const key = JSON.stringify(out)
                        if (key !== ringWin.winsKey) { ringWin.winsKey = key; ringWin.wins = out }
                    } catch (e) { ringWin.winsKey = ""; ringWin.wins = [] }
                }
            }
        }

        Item {
            anchors.fill: parent
            opacity: ringWin.p

            Repeater {
                model: 3
                Rectangle {
                    required property int index
                    readonly property real k: Math.max(0, Math.min(1, (ringWin.t - index * 110) / 650))
                    readonly property real e: 1 - Math.pow(1 - k, 3)
                    readonly property real grow: e * 90
                    visible: k > 0 && k < 1
                    x: cd.tx - grow; y: cd.ty - grow
                    width: cd.tw + 2 * grow; height: cd.th + 2 * grow
                    color: "transparent"
                    border.width: ringWin.lw
                    border.color: Theme.c("white")
                    opacity: (1 - k) * (1 - index * 0.25)
                }
            }

            EdgeRunners {
                anchors.fill: parent
                l: Math.max(ringWin.lw, cd.margin / 2); t: l
                r: width - l; b: height - l
                startX: Math.max(l, Math.min(r, cd.tx + cd.tw / 2))
                lw: ringWin.lw
                k: Math.max(0, Math.min(1, ringWin.t / 820))
            }

            Repeater {
                model: ringWin.wins
                EdgeRunners {
                    required property var modelData
                    anchors.fill: parent
                    l: modelData.x; t: modelData.y
                    r: modelData.x + modelData.w; b: modelData.y + modelData.h
                    readonly property real delay: Math.hypot(cd.tx + cd.tw / 2 - r, cd.ty + cd.th / 2 - b) / ringWin.speed
                    seg: Math.min(180, half * 0.35)
                    lw: ringWin.lw
                    k: Math.max(0, Math.min(1, (ringWin.t - 120 - delay) / 520))
                }
            }
        }
    }
}
