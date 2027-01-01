import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam
import Quickshell.Services.Mpris

Scope {
    id: lk

    // Settings
    property string wallpaper: ""
    property real dimAmount: Settings.o.lockDim
    property string pamConfig: "login"
    property real tiltMax: Settings.o.lockTilt
    property int idleBack: Math.max(2, Settings.o.lockIdleSec) * 1000
    property bool ringAlways: false
    property int ringHalf: Settings.o.ringSize

    // State
    property bool locked: false
    property bool entering: false
    property string text: ""
    property string pending: ""
    property string status: ""
    property bool busy: false
    property bool leaving: false
    property bool revealing: false
    property int revealMs: 520
    property int fails: 0
    readonly property string user: Quickshell.env("USER") || ""

    // Spotify + cava
    property var spotify: findSpotify()
    readonly property bool hasSong: spotify !== null && (spotify.isPlaying || (spotify.trackTitle || "") !== "")
    readonly property bool songPlaying: spotify !== null && spotify.isPlaying
    property var bars: []
    readonly property int barCount: 32

    function findSpotify() {
        const ps = Mpris.players.values
        for (let i = 0; i < ps.length; i++) {
            const id = ((ps[i].identity || "") + " " + (ps[i].desktopEntry || "") + " " + (ps[i].dbusName || "")).toLowerCase()
            if (id.indexOf("spotify") >= 0) return ps[i]
        }
        return null
    }

    function feed(line) {
        const parts = line.split(";")
        const out = []
        for (let i = 0; i < parts.length; i++) if (parts[i] !== "") out.push(parseInt(parts[i]) || 0)
        bars = out
    }

    Process {
        id: cava
        running: lk.locked && lk.songPlaying
        command: ["sh", "-c",
            "printf '%s\\n' '[general]' 'bars = 32' 'framerate = 30' '[smoothing]' 'noise_reduction = 77' '[output]' 'method = raw' " +
            "'raw_target = /dev/stdout' 'data_format = ascii' 'ascii_max_range = 100' 'bar_delimiter = 59' 'frame_delimiter = 10' > /tmp/qs-lock-cava.conf; " +
            "exec cava -p /tmp/qs-lock-cava.conf"]
        stdout: SplitParser { onRead: data => lk.feed(data) }
        onRunningChanged: if (!running) lk.bars = []
    }

    signal failed()

    SystemClock { id: clock; precision: SystemClock.Minutes }

    function lock() {
        if (session.locked) return
        entering = false; text = ""; pending = ""; status = ""; busy = false; leaving = false; revealing = false; fails = 0
        session.locked = true
        locked = true
    }

    function submit() {
        if (busy || leaving || text.length === 0 || pam.active) return
        pending = text
        busy = true
        status = "Checking…"
        pam.start()
    }

    function succeed() {
        leaving = true
        status = ""
        unlockTimer.start()
    }

    function fail(result) {
        fails += 1
        text = ""
        const m = pam.messageIsError ? pam.message : ""
        if (result === PamResult.MaxTries) status = "Too many attempts"
        else if (m !== "") status = m
        else status = "Wrong password" + (fails > 1 ? "  ·  " + fails + " failed attempts" : "")
        failed()
        idle.restart()
    }

    function handleKey(e) {
        if (leaving) return
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const alt = (e.modifiers & Qt.AltModifier) !== 0
        idle.restart()

        if (k === Qt.Key_Escape) {
            if (busy) return
            if (text.length > 0 || status !== "") { text = ""; status = "" }
            else entering = false
            return
        }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) {
            if (!entering) entering = true
            else submit()
            return
        }
        if (busy) return
        if (k === Qt.Key_Backspace) {
            entering = true
            text = ctrl ? "" : text.slice(0, -1)
            return
        }
        if (ctrl && k === Qt.Key_U) { text = ""; return }
        const ch = e.text.length > 0 ? e.text.charCodeAt(0) : 0
        if (!ctrl && !alt && ch >= 32 && ch !== 127) {
            entering = true
            status = ""
            text += e.text
        }
    }

    Timer {
        id: idle
        interval: lk.idleBack
        onTriggered: if (lk.text.length === 0 && !lk.busy && lk.status === "") lk.entering = false
    }

    Timer {
        id: unlockTimer
        interval: 760
        onTriggered: {
            lk.revealing = true
            session.locked = false
            lk.locked = false
            revealEnd.start()
        }
    }

    Timer {
        id: revealEnd
        interval: lk.revealMs + 120
        onTriggered: { lk.revealing = false; lk.leaving = false }
    }

    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            visible: lk.leaving || lk.revealing
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            exclusionMode: ExclusionMode.Ignore
            mask: Region {}
            WlrLayershell.namespace: "lockfade"
            WlrLayershell.layer: WlrLayer.Overlay

            Item {
                anchors.fill: parent
                opacity: lk.revealing ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: lk.revealMs; easing.type: Easing.InOutQuad } }
                Rectangle { anchors.fill: parent; color: Theme.c("black") }
                Image {
                    anchors.fill: parent
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    source: lk.wallpaper !== "" ? "file://" + lk.wallpaper : ""
                }
            }
        }
    }

    IpcHandler {
        target: "lock"
        function lock(): void { lk.lock() }
    }

    // Password check
    PamContext {
        id: pam
        config: lk.pamConfig
        onPamMessage: {
            if (responseRequired) respond(lk.pending)
        }
        onCompleted: result => {
            lk.busy = false
            lk.pending = ""
            if (result === PamResult.Success) lk.succeed()
            else lk.fail(result)
        }
        onError: {
            lk.busy = false
            lk.pending = ""
            lk.text = ""
            lk.status = "Could not check the password (PAM error)"
            lk.failed()
        }
    }

    // Lock surfaces
    WlSessionLock {
        id: session
        locked: false

        WlSessionLockSurface {
            id: surf
            color: Theme.c("black")

            Item {
                id: scr
                anchors.fill: parent
                focus: true
                property bool superDown: false
                function isSuper(k) { return k === Qt.Key_Super_L || k === Qt.Key_Super_R || k === Qt.Key_Meta }
                Keys.onPressed: e => { if (!e.isAutoRepeat && isSuper(e.key)) superDown = true; e.accepted = true; lk.handleKey(e) }
                Keys.onReleased: e => { if (isSuper(e.key)) superDown = false; e.accepted = true }

                readonly property real cx: width / 2
                readonly property real cy: height / 2 - 60
                property bool appeared: false
                property bool cursorOn: true
                property real clear: lk.leaving ? 1 : 0
                Behavior on clear {
                    SequentialAnimation {
                        PauseAnimation { duration: lk.leaving ? 140 : 0 }
                        NumberAnimation { duration: lk.leaving ? 540 : 0; easing.type: Easing.InOutQuad }
                    }
                }
                Component.onCompleted: appeared = true

                HoverHandler { id: hover }
                property real nx: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.x - width / 2) / (width / 2))) : 0
                property real ny: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.y - height / 2) / (height / 2))) : 0
                property real px: nx
                property real py: ny
                Behavior on px { SmoothedAnimation { velocity: 6 } }
                Behavior on py { SmoothedAnimation { velocity: 6 } }

                Timer { interval: 530; repeat: true; running: lk.entering; onTriggered: scr.cursorOn = !scr.cursorOn }

                // Background
                Image {
                    id: bg
                    anchors.fill: parent
                    visible: false
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    source: lk.wallpaper !== "" ? "file://" + lk.wallpaper : ""
                }
                MultiEffect {
                    anchors.fill: parent
                    source: bg
                    visible: bg.status === Image.Ready
                    blurEnabled: true
                    blurMax: 48
                    blur: 1.0 - scr.clear
                }
                Rectangle { anchors.fill: parent; color: Theme.scrim(lk.dimAmount * (1 - scr.clear)) }

                GuideGrid {
                    anchors.fill: parent
                    shown: scr.appeared && !lk.leaving
                    cx: scr.cx
                    cy: scr.cy
                    px: scr.px
                    py: scr.py
                    gridTint: Theme.c("#26ffffff")
                    axisTint: Theme.c("#4dffffff")
                    boxShown: true
                    boxX: morph.x
                    boxY: morph.y
                    boxW: morph.width
                    boxH: morph.height
                }

                MouseArea { anchors.fill: parent; onClicked: { lk.entering = true; idle.restart() } }

                Item {
                    id: stage
                    anchors.fill: parent
                    layer.enabled: true
                    layer.smooth: true
                    layer.samples: 4
                    opacity: lk.leaving ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 320; easing.type: Easing.InOutQuad } }
                    property real tiltY: scr.px * lk.tiltMax
                    property real tiltX: -scr.py * lk.tiltMax

                    transform: [
                        Rotation { origin.x: scr.cx; origin.y: scr.cy; axis { x: 1; y: 0; z: 0 } angle: stage.tiltX },
                        Rotation { origin.x: scr.cx; origin.y: scr.cy; axis { x: 0; y: 1; z: 0 } angle: stage.tiltY },
                        Translate { x: -scr.px * 6; y: -scr.py * 6 }
                    ]

                    Line {
                        x: -120
                        y: scr.cy - 1
                        width: Math.max(0, morph.x + 120)
                        height: 2
                        fromEnd: true
                        delay: 120
                        shown: scr.appeared && !lk.leaving
                    }
                    Line {
                        x: morph.x + morph.width
                        y: scr.cy - 1
                        width: Math.max(0, scr.width + 120 - (morph.x + morph.width))
                        height: 2
                        delay: 120
                        shown: scr.appeared && !lk.leaving
                    }

                    Line {
                        x: scr.cx - 1
                        y: songBox.y + songBox.height
                        width: 2
                        height: Math.max(0, morph.y - (songBox.y + songBox.height))
                        fromEnd: true
                        delay: 200
                        shown: scr.appeared && !lk.leaving && lk.hasSong
                    }
                    Box {
                        id: songBox
                        x: scr.cx - 210
                        y: scr.cy - 75 - 130
                        width: 420
                        height: 110
                        shown: scr.appeared && !lk.leaving && lk.hasSong
                        slideY: 40
                        delay: 100

                        Column {
                            x: 20
                            y: 12
                            width: parent.width - 40
                            spacing: 2
                            Text { textFormat: Text.PlainText
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: lk.spotify ? (Track.line(lk.spotify.trackTitle) || "Unknown track") : ""
                                color: Theme.c("white")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 17
                            }
                            Text { textFormat: Text.PlainText
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: lk.spotify ? Track.line(lk.spotify.trackArtist) : ""
                                color: Theme.c("#b3ffffff")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 12
                            }
                        }
                        Item {
                            x: 20
                            y: 62
                            width: parent.width - 40
                            height: 36
                            Repeater {
                                model: lk.barCount
                                Rectangle {
                                    required property int index
                                    readonly property real v: Math.max(0, Math.min(100, lk.bars[index] || 0))
                                    width: (parent.width - (lk.barCount - 1) * 4) / lk.barCount
                                    x: index * (width + 4)
                                    height: Math.max(2, v / 100 * 36)
                                    y: 36 - height
                                    color: Theme.c("white")
                                    opacity: 0.55 + 0.45 * v / 100
                                    Behavior on height { NumberAnimation { duration: 70 } }
                                }
                            }
                        }
                    }

                    Item {
                        id: morph
                        property real m: lk.entering ? 1 : 0
                        Behavior on m { NumberAnimation { duration: 360; easing.type: Easing.OutCubic } }
                        property real shakeX: 0

                        width: 420 + 40 * m
                        height: 150 - 66 * m
                        x: scr.cx - width / 2 + shakeX
                        y: scr.cy - height / 2

                        Box {
                            anchors.fill: parent
                            focused: true
                            shown: scr.appeared && !lk.leaving
                            slideY: 40

                            Column {
                                anchors.centerIn: parent
                                anchors.horizontalCenterOffset: -stage.tiltY * 1.2
                                anchors.verticalCenterOffset: stage.tiltX * 1.2
                                spacing: 2
                                opacity: Math.max(0, 1 - morph.m * 2.6)
                                visible: opacity > 0.01
                                Text { textFormat: Text.PlainText
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Qt.formatDateTime(clock.date, "HH:mm")
                                    color: Theme.c("white")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 72
                                    font.weight: Font.Light
                                }
                                Text { textFormat: Text.PlainText
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: Qt.formatDateTime(clock.date, "dddd, d MMMM")
                                    color: Theme.c("#b3ffffff")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 15
                                }
                            }

                            Item {
                                anchors.fill: parent
                                opacity: Math.max(0, Math.min(1, (morph.m - 0.55) * 2.4))
                                visible: opacity > 0.01

                                Text { textFormat: Text.PlainText
                                    x: 24
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: lk.text.length === 0
                                    text: "Password"
                                    color: Theme.c("#66ffffff")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 26
                                    font.weight: Font.Light
                                }
                                Row {
                                    id: dots
                                    x: 24
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 8
                                    Repeater {
                                        model: Math.min(lk.text.length, 16)
                                        Rectangle { width: 10; height: 10; color: Theme.c("white"); antialiasing: true }
                                    }
                                }
                                Rectangle {
                                    visible: scr.cursorOn && lk.entering && !lk.busy
                                    x: 24 + (lk.text.length > 0 ? dots.width + 6 : 0) + 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 2
                                    height: 30
                                    color: Theme.c("white")
                                }
                                Text { textFormat: Text.PlainText
                                    anchors.right: parent.right
                                    anchors.rightMargin: 18
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: lk.user
                                    color: Theme.c("#80ffffff")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 12
                                }
                            }

                            Rectangle { id: flash; anchors.fill: parent; color: Theme.c("white"); opacity: 0; visible: opacity > 0.01 }
                        }
                    }

                    Text { textFormat: Text.PlainText
                        x: 0
                        y: scr.cy + 75 + 14
                        width: scr.width
                        horizontalAlignment: Text.AlignHCenter
                        text: lk.status
                        color: Theme.c("#b3ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 13
                        opacity: lk.status !== "" && lk.entering && !lk.leaving ? 1 : 0
                        visible: opacity > 0.01
                        Behavior on opacity { NumberAnimation { duration: 160 } }
                    }
                }

                Item {
                    id: lring
                    anchors.fill: parent
                    readonly property bool want: (lk.ringAlways || scr.superDown) && hover.hovered && !lk.leaving
                    property real ap: want ? 1 : 0
                    Behavior on ap {
                        NumberAnimation {
                            duration: lring.want ? 320 : 200
                            easing.type: lring.want ? Easing.OutBack : Easing.InCubic
                            easing.overshoot: 1.8
                        }
                    }
                    visible: ap > 0.01
                    opacity: Math.min(1, ap * 1.8)

                    readonly property real mx: hover.point.position.x
                    readonly property real my: hover.point.position.y
                    readonly property real hs: Math.max(4, lk.ringHalf * (0.55 + 0.45 * ap))
                    readonly property int t: 2

                    Line { x: 0; y: Math.round(lring.my); width: lring.width; height: 1; color: Theme.c("#59ffffff"); shown: lring.want }
                    Line { x: Math.round(lring.mx); y: 0; width: 1; height: lring.height; color: Theme.c("#59ffffff"); shown: lring.want; delay: 40 }

                    Item {
                        x: Math.round(lring.mx - lring.hs)
                        y: Math.round(lring.my - lring.hs)
                        width: Math.round(lring.hs * 2)
                        height: width
                        Rectangle { x: 0; y: 0; width: parent.width; height: lring.t; color: Theme.c("white"); antialiasing: false }
                        Rectangle { x: 0; y: parent.height - lring.t; width: parent.width; height: lring.t; color: Theme.c("white"); antialiasing: false }
                        Rectangle { x: 0; y: lring.t; width: lring.t; height: parent.height - 2 * lring.t; color: Theme.c("white"); antialiasing: false }
                        Rectangle { x: parent.width - lring.t; y: lring.t; width: lring.t; height: parent.height - 2 * lring.t; color: Theme.c("white"); antialiasing: false }
                    }

                    Box {
                        width: ctxt.implicitWidth + 18
                        height: 22
                        slideY: -8
                        shown: lring.want
                        x: Math.max(6, Math.min(scr.width - width - 6, lring.mx + lring.hs + 10))
                        y: Math.max(6, Math.min(scr.height - height - 6, lring.my - lring.hs - height - 10))
                        Text { textFormat: Text.PlainText
                            id: ctxt
                            anchors.centerIn: parent
                            text: "X " + Math.round(lring.mx) + "   Y " + Math.round(lring.my)
                            color: Theme.c("white")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 11
                            font.letterSpacing: 1
                        }
                    }
                }

                SequentialAnimation {
                    id: shakeAnim
                    NumberAnimation { target: morph; property: "shakeX"; to: -16; duration: 50 }
                    NumberAnimation { target: morph; property: "shakeX"; to: 13; duration: 80 }
                    NumberAnimation { target: morph; property: "shakeX"; to: -9; duration: 80 }
                    NumberAnimation { target: morph; property: "shakeX"; to: 5; duration: 70 }
                    NumberAnimation { target: morph; property: "shakeX"; to: 0; duration: 60 }
                }
                NumberAnimation { id: flashAnim; target: flash; property: "opacity"; from: 0.3; to: 0; duration: 380; easing.type: Easing.OutCubic }
                Connections {
                    target: lk
                    function onFailed() { shakeAnim.restart(); flashAnim.restart() }
                }

                Text { textFormat: Text.PlainText
                    x: 0
                    y: parent.height - 52
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: lk.entering
                          ? "Type your password    Enter unlock    Ctrl+Backspace clear    Esc back"
                          : "Type your password, or press Enter"
                    color: Theme.c("#b3ffffff")
                    font.family: "IBM Plex Sans"
                    font.pixelSize: 12
                    opacity: lk.leaving ? 0 : 1
                    Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.InOutQuad } }
                }
            }
        }
    }
}
