import QtQuick
import QtQuick.Effects
import "components"

Rectangle {
    id: display
    width: 1920
    height: 1080
    color: "black"

Item {
    id: root
    readonly property real fit: display.height < 900 ? display.height / 900 : display.height > 1300 ? display.height / 1080 : 1
    width: display.width / fit
    height: display.height / fit
    scale: fit
    transformOrigin: Item.TopLeft

    readonly property color accent: "#fe8019"
    readonly property real cx: width / 2
    readonly property real cy: height / 2 - 40

    FontLoader { id: mono; source: "fonts/ShareTechMono-Regular.ttf" }
    readonly property string monoFont: mono.status === FontLoader.Ready ? mono.name : "monospace"

    // State
    property int userIdx: Math.max(0, userModel.lastIndex)
    property int sessionIdx: Math.max(0, sessionModel.lastIndex)
    property string userName: ""
    property string sessionName: ""
    property bool busy: false
    property string status: ""
    property bool appeared: false
    property bool powerOpen: false
    property int powerIdx: 0
    property date now: new Date()
    Timer { interval: 1000; repeat: true; running: true; onTriggered: root.now = new Date() }
    Component.onCompleted: { appeared = true; pw.forceActiveFocus() }

    Repeater { model: userModel; Item { required property int index; required property string name; required property string realName
        Component.onCompleted: if (index === root.userIdx) root.userName = name
        Connections { target: root; function onUserIdxChanged() { if (index === root.userIdx) root.userName = name } } } }
    Repeater { model: sessionModel; Item { required property int index; required property string name
        Component.onCompleted: if (index === root.sessionIdx) root.sessionName = name
        Connections { target: root; function onSessionIdxChanged() { if (index === root.sessionIdx) root.sessionName = name } } } }

    function login() {
        if (busy) return
        busy = true
        status = "AUTHENTICATING"
        sddm.login(userName, pw.text, sessionIdx)
    }
    Connections {
        target: sddm
        function onLoginFailed() {
            root.busy = false
            root.status = "ACCESS DENIED"
            pw.text = ""
            shake.restart()
        }
        function onLoginSucceeded() { root.status = "ACCESS GRANTED" }
    }
    readonly property var powerActs: [
        { name: "SHUTDOWN", ok: sddm.canPowerOff, run: function() { sddm.powerOff() } },
        { name: "REBOOT", ok: sddm.canReboot, run: function() { sddm.reboot() } },
        { name: "SUSPEND", ok: sddm.canSuspend, run: function() { sddm.suspend() } }
    ]

    // Parallax drift
    HoverHandler { id: hover }
    property real nx: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.x - cx) / cx)) : 0
    property real ny: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.y - height / 2) / (height / 2))) : 0
    property real px: 0
    property real py: 0
    property real vx: 0
    property real vy: 0
    FrameAnimation {
        running: Math.abs(root.nx - root.px) + Math.abs(root.ny - root.py) + Math.abs(root.vx) + Math.abs(root.vy) > 0.001
        onTriggered: {
            const dt = Math.min(frameTime, 0.05), k = 55, c = 7
            root.vx += (k * (root.nx - root.px) - c * root.vx) * dt
            root.vy += (k * (root.ny - root.py) - c * root.vy) * dt
            root.px += root.vx * dt
            root.py += root.vy * dt
        }
    }
    readonly property int driftX: Math.round(-px * 18)
    readonly property int driftY: Math.round(-py * 18)

    // Background
    Image {
        id: bg
        anchors.fill: parent
        visible: false
        fillMode: Image.PreserveAspectCrop
        source: config.background || ""
    }
    MultiEffect {
        anchors.fill: parent
        source: bg
        visible: bg.status === Image.Ready
        blurEnabled: true
        blurMax: 48
        blur: 1.0
    }
    Rectangle { anchors.fill: parent; color: Qt.rgba(0, 0, 0, 0.5) }
    Canvas {
        anchors.fill: parent
        anchors.margins: -48
        transform: Translate { x: Math.round(root.px * 9); y: Math.round(root.py * 9) }
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            ctx.fillStyle = "rgba(255,255,255,0.15)"
            for (let x = 48; x < width; x += 96)
                for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) }
        }
    }
    Rectangle {
        width: parent.width; height: 1
        color: root.accent; opacity: 0.18
        NumberAnimation on y { from: 0; to: root.height; duration: 9000; loops: Animation.Infinite }
    }

    component Hud: Text { color: "#80ffffff"; font.family: root.monoFont; font.pixelSize: 11; font.letterSpacing: 2 }
    Hud { x: 28; y: 22; text: "NOESIPH//OS    SYS.LOGIN" }
    Hud { anchors.right: parent.right; anchors.rightMargin: 28; y: 22; text: (sddm.hostName || "HOST").toUpperCase() + "    " + Qt.formatDateTime(root.now, "hh:mm:ss") }
    Hud { x: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 20; text: "ENTER LOGIN    TAB SESSION    SHIFT+TAB USER    F10 POWER" }
    Hud { anchors.right: parent.right; anchors.rightMargin: 28; anchors.bottom: parent.bottom; anchors.bottomMargin: 20
          text: hover.hovered ? "X:" + String(Math.round(hover.point.position.x)).padStart(4, "0") + "  Y:" + String(Math.round(hover.point.position.y)).padStart(4, "0") : "X:----  Y:----" }

    // Boxes
    Item {
        id: stage
        anchors.fill: parent
        transform: Translate { x: root.driftX; y: root.driftY }

        Line { x: -60; y: root.cy + 40 - 1; width: Math.max(0, authBox.x + 60); height: 2; fromEnd: true; delay: 200; shown: root.appeared }
        Line { x: authBox.x + authBox.width; y: root.cy + 40 - 1; width: Math.max(0, root.width + 60 - authBox.x - authBox.width); height: 2; delay: 200; shown: root.appeared }
        Line { x: root.cx - 1; y: clockBox.y + clockBox.height; width: 2; height: authBox.y - clockBox.y - clockBox.height; delay: 120; shown: root.appeared }
        Line { x: root.cx - 1; y: authBox.y + authBox.height; width: 2; height: 24; delay: 260; shown: root.appeared }
        Line { x: userBox.x + userBox.width / 2 - 1; y: authBox.y + authBox.height + 24; width: sessBox.x + sessBox.width / 2 - userBox.x - userBox.width / 2 + 2; height: 2; delay: 300; shown: root.appeared }
        Line { x: userBox.x + userBox.width / 2 - 1; y: authBox.y + authBox.height + 24; width: 2; height: userBox.y - authBox.y - authBox.height - 24; delay: 340; shown: root.appeared }
        Line { x: sessBox.x + sessBox.width / 2 - 1; y: authBox.y + authBox.height + 24; width: 2; height: sessBox.y - authBox.y - authBox.height - 24; delay: 340; shown: root.appeared }

        Box {
            id: clockBox
            tag: "CHRONO"; serial: "L-01"
            x: Math.round(root.cx - 210); y: Math.round(root.cy - 230)
            width: 420; height: 150
            shown: root.appeared; slideY: -40
            Column {
                anchors.centerIn: parent
                spacing: 8
                DotText {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(root.now, "HH") + (root.now.getSeconds() % 2 ? ":" : " ") + Qt.formatDateTime(root.now, "mm")
                    dot: 6; gap: 2; color: "white"; offAlpha: 0.05
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Qt.formatDateTime(root.now, "dddd  ·  dd.MM.yyyy").toUpperCase()
                    color: "#b3ffffff"
                    font.family: root.monoFont; font.pixelSize: 13; font.letterSpacing: 3
                }
            }
        }

        Box {
            id: authBox
            tag: "AUTH"; serial: "L-02"
            focused: true
            property real shakeX: 0
            x: Math.round(root.cx - 230 + shakeX); y: Math.round(root.cy)
            width: 460; height: 84
            shown: root.appeared; delay: 80; slideY: 30
            SequentialAnimation {
                id: shake
                NumberAnimation { target: authBox; property: "shakeX"; to: -16; duration: 50 }
                NumberAnimation { target: authBox; property: "shakeX"; to: 13; duration: 80 }
                NumberAnimation { target: authBox; property: "shakeX"; to: -9; duration: 80 }
                NumberAnimation { target: authBox; property: "shakeX"; to: 5; duration: 70 }
                NumberAnimation { target: authBox; property: "shakeX"; to: 0; duration: 60 }
            }
            TextInput {
                id: pw
                visible: false
                echoMode: TextInput.Password
                focus: true
                onTextChanged: if (text.length > 0 && root.status === "ACCESS DENIED") root.status = ""
                Keys.onPressed: e => {
                    if (root.powerOpen) {
                        if (e.key === Qt.Key_Left) root.powerIdx = (root.powerIdx + 2) % 3
                        else if (e.key === Qt.Key_Right) root.powerIdx = (root.powerIdx + 1) % 3
                        else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) root.powerActs[root.powerIdx].run()
                        else if (e.key === Qt.Key_Escape || e.key === Qt.Key_F10) root.powerOpen = false
                        e.accepted = true
                        return
                    }
                    if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) { root.login(); e.accepted = true }
                    else if (e.key === Qt.Key_Backtab) { root.userIdx = (root.userIdx + 1) % Math.max(1, userModel.count); e.accepted = true }
                    else if (e.key === Qt.Key_Tab) { root.sessionIdx = (root.sessionIdx + 1) % Math.max(1, sessionModel.count); e.accepted = true }
                    else if (e.key === Qt.Key_F10) { root.powerOpen = true; e.accepted = true }
                    else if (e.key === Qt.Key_Escape) { pw.text = ""; e.accepted = true }
                }
            }
            MouseArea { anchors.fill: parent; onClicked: pw.forceActiveFocus() }
            Text {
                x: 24; anchors.verticalCenter: parent.verticalCenter
                visible: pw.text.length === 0
                text: root.status !== "" ? root.status : "PASSWORD"
                color: root.status === "ACCESS DENIED" ? root.accent : "#66ffffff"
                font.family: root.monoFont; font.pixelSize: 22; font.letterSpacing: 4
            }
            Row {
                id: dots
                x: 24; anchors.verticalCenter: parent.verticalCenter
                spacing: 8
                Repeater {
                    model: Math.min(pw.text.length, 20)
                    Rectangle {
                        width: 10; height: 10; color: "white"
                        scale: 0
                        Component.onCompleted: pop.start()
                        NumberAnimation on scale { id: pop; running: false; from: 0; to: 1; duration: 180; easing.type: Easing.OutBack; easing.overshoot: 3 }
                    }
                }
            }
            Rectangle {
                id: caret
                x: 24 + (pw.text.length > 0 ? dots.width + 8 : 0)
                anchors.verticalCenter: parent.verticalCenter
                width: 2; height: 28
                color: root.accent
                visible: !root.busy && pw.text.length > 0
                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { to: 0; duration: 0 }
                    PauseAnimation { duration: 500 }
                    NumberAnimation { to: 1; duration: 0 }
                    PauseAnimation { duration: 500 }
                }
            }
            Row {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 8
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 4
                visible: root.busy
                Repeater {
                    model: 8
                    Rectangle {
                        required property int index
                        width: 6; height: 3; color: root.accent
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            PauseAnimation { duration: index * 70 }
                            NumberAnimation { from: 0.15; to: 1; duration: 120 }
                            NumberAnimation { to: 0.15; duration: 400 }
                            PauseAnimation { duration: (7 - index) * 70 }
                        }
                    }
                }
            }
        }

        Box {
            id: userBox
            tag: "USER"; serial: "L-03"
            x: Math.round(root.cx - 230); y: Math.round(authBox.y + authBox.height + 60)
            width: 220; height: 60
            shown: root.appeared; delay: 160; slideY: 30
            Text { x: 16; y: 10; text: "USER  ·  SHIFT+TAB"; color: "#80ffffff"; font.family: root.monoFont; font.pixelSize: 9; font.letterSpacing: 2 }
            GlitchText { x: 16; y: 28; target: root.userName.toUpperCase(); font.pixelSize: 15; font.letterSpacing: 2 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: { root.userIdx = (root.userIdx + 1) % Math.max(1, userModel.count); pw.forceActiveFocus() } }
        }
        Box {
            id: sessBox
            tag: "SESSION"; serial: "L-04"
            x: Math.round(root.cx + 10); y: userBox.y
            width: 220; height: 60
            shown: root.appeared; delay: 200; slideY: 30
            Text { x: 16; y: 10; text: "SESSION  ·  TAB"; color: "#80ffffff"; font.family: root.monoFont; font.pixelSize: 9; font.letterSpacing: 2 }
            GlitchText { x: 16; y: 28; width: parent.width - 32; elide: Text.ElideRight; target: root.sessionName.toUpperCase(); font.pixelSize: 15; font.letterSpacing: 2 }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor
                onClicked: { root.sessionIdx = (root.sessionIdx + 1) % Math.max(1, sessionModel.count); pw.forceActiveFocus() } }
        }

        Line { x: root.cx - 1; y: userBox.y + userBox.height; width: 2; height: powerBox.y - userBox.y - userBox.height; delay: 380; shown: root.appeared && root.powerOpen }
        Row {
            id: powerBox
            x: Math.round(root.cx - width / 2)
            y: Math.round(userBox.y + userBox.height + 40)
            spacing: 14
            Repeater {
                model: 3
                Box {
                    id: pb
                    required property int index
                    readonly property var act: root.powerActs[index]
                    width: 130; height: 40
                    shown: root.appeared && root.powerOpen
                    delay: index * 50; slideY: -20
                    focused: root.powerIdx === index
                    color: focused ? "#ffffff" : "#000000"
                    Text {
                        anchors.centerIn: parent
                        text: pb.act.name
                        color: pb.focused ? "#000000" : (pb.act.ok ? "#ffffff" : "#40ffffff")
                        font.family: root.monoFont; font.pixelSize: 12; font.letterSpacing: 3
                    }
                    MouseArea { anchors.fill: parent; enabled: pb.act.ok; cursorShape: Qt.PointingHandCursor
                        onEntered: root.powerIdx = pb.index; hoverEnabled: true
                        onClicked: pb.act.run() }
                }
            }
        }
        Text {
            visible: !root.powerOpen
            anchors.horizontalCenter: parent.horizontalCenter
            y: powerBox.y + 10
            text: "[ POWER  ·  F10 ]"
            color: "#59ffffff"
            font.family: root.monoFont; font.pixelSize: 11; font.letterSpacing: 3
            MouseArea { anchors.fill: parent; anchors.margins: -8; cursorShape: Qt.PointingHandCursor; onClicked: root.powerOpen = true }
        }
    }
}
}
