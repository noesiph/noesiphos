import QtQuick

PanelArm {
    id: head
    property var ff
    who: "media"; dy: -1; fullH: 170; contentY: 8
    title: "Song"
    note: player ? (player.identity || "").toUpperCase() : ""
    focused: host.focusId === "media" || host.focusId === "apps"
    readonly property var player: host.player
    readonly property bool sel: host.focusId === "media"
    readonly property bool ok: !!player && player.positionSupported && player.lengthSupported && player.length > 0
    property bool dragging: false
    property real dragAt: 0
    readonly property real frac: dragging ? dragAt : ok ? Math.max(0, Math.min(1, player.position / player.length)) : 0
    readonly property int cells: 38
    function iconX(i) { return 18 + Math.max(0, i) * 38 }

    Timer { running: head.host.open && head.on && !!head.player && head.player.isPlaying && !head.dragging; interval: 500; repeat: true; triggeredOnStart: true; onTriggered: head.player.positionChanged() }

    Item {
        x: -4; y: 8; width: parent.width + 8; height: 94
        FrameTarget { frame: head.ff; selected: head.sel }
        MouseArea { anchors.fill: parent; onClicked: head.host.goto("media") }
    }
    readonly property string song: player ? Track.line(player.trackTitle) || "Unknown track" : "Nothing playing"
    onSongChanged: if (on) swap.restart()
    ParallelAnimation {
        id: swap
        NumberAnimation { target: names; property: "opacity"; from: 0; to: 1; duration: 260 }
        NumberAnimation { target: names; property: "x"; from: 16; to: 0; duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut }
    }
    Item {
        id: names
        width: parent.width
        Text { y: 14; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: head.song; color: Theme.c("#ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 17; font.weight: Font.Medium }
        Text { y: 38; width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; text: head.player ? Track.line(head.player.trackArtist) : ""; color: Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 12 }
    }
    Row {
        y: 63; spacing: 3
        Repeater {
            model: head.cells
            Rectangle {
                required property int index
                width: 7; height: 7
                color: index < Math.round(head.frac * head.cells) ? (head.sel ? Theme.c("#fe8019") : Theme.c("#ffffff")) : Theme.c("#26ffffff")
                Behavior on color { ColorAnimation { duration: 160 } }
            }
        }
    }
    MouseArea {
        y: 56; width: head.cells * 10 - 3; height: 20
        enabled: head.ok && head.player.canSeek
        function at(mx) { return Math.max(0, Math.min(1, mx / width)) }
        onPressed: m => { head.dragAt = at(m.x); head.dragging = true }
        onPositionChanged: m => { head.dragAt = at(m.x) }
        onReleased: { if (head.dragging) head.player.position = head.dragAt * head.player.length; head.dragging = false }
        onCanceled: head.dragging = false
    }
    component Small: Text { textFormat: Text.PlainText; y: 80; color: Theme.c("#80ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 1.5 }
    Small { visible: head.ok; text: head.ok ? Track.time(head.frac * head.player.length) : "" }
    Small { visible: head.ok; anchors.right: parent.right; anchors.rightMargin: 6; text: head.ok ? Track.time(head.player.length) : "" }
    Row {
        anchors.horizontalCenter: parent.horizontalCenter; spacing: 20
        visible: !!head.player
        Repeater {
            model: [["PREV", "previous"], [head.player && head.player.isPlaying ? "PAUSE" : "PLAY", "toggle"], ["NEXT", "next"]]
            Small {
                required property var modelData
                text: modelData[0]; color: head.sel ? Theme.c("#ffffff") : Theme.c("#80ffffff")
                MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: head.host.mediaCall(modelData[1]) }
            }
        }
    }

    Rectangle { x: -18; y: 111; width: head.width; height: 1; color: Theme.c("#26ffffff") }
    Row {
        y: 120; spacing: 6
        Repeater {
            model: head.host.trayItems
            Rectangle {
                id: ic
                required property var modelData
                required property int index
                width: 32; height: 32
                color: "transparent"; border.width: 1; border.color: head.host.trayOpen === index ? Theme.c("#ffffff") : Theme.c("#26ffffff")
                FrameTarget { frame: head.ff; selected: head.host.focusId === "apps" && head.host.trayOpen < 0 && head.host.aIdx === ic.index }
                Image { anchors.centerIn: parent; width: 20; height: 20; source: ic.modelData.icon; sourceSize: Qt.size(40, 40) }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => { head.host.goto("apps"); head.host.aIdx = ic.index; if (m.button === Qt.RightButton) ic.modelData.secondaryActivate(); else head.host.trayToggle(ic.index) }
                }
            }
        }
    }
    Text { textFormat: Text.PlainText
        readonly property int used: head.host.trayItems.length * 38
        anchors.right: parent.right; y: 128
        width: Math.min(implicitWidth, parent.width - used - 8); elide: Text.ElideRight
        text: head.host.trayItems.length === 0 ? "No background apps" : head.host.focusId === "apps" ? head.host.trayLabel() : ""
        color: Theme.c("#80ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 12
    }
}
