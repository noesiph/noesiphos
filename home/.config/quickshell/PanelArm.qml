import QtQuick

Item {
    id: arm
    property var host
    property Item hub
    property string who: ""
    property int dx: 0
    property int dy: 0
    property int fullH: 392
    property int contentY: 28
    property int gap: 26
    property string title: ""
    property string note: ""
    property bool focused: host.focusId === who
    default property alias content: inner.data
    readonly property bool on: host.vis(who)
    readonly property int delay: 50
    signal titleClicked()
    onTitleClicked: host.goto(who)

    property real p: on ? 1 : 0
    Behavior on p {
        NumberAnimation {
            duration: arm.on ? 340 : 240
            easing.type: Easing.BezierSpline
            easing.bezierCurve: arm.on ? Motion.punch : Motion.punchOut
        }
    }
    readonly property int hubW: 420
    readonly property int hubH: 150
    width: hubW
    height: Math.round(hubH + (fullH - hubH) * p)
    x: Math.round(hub.homeX + dx * (hubW + gap) * p)
    y: Math.round(dy < 0 ? hub.homeY - (gap + fullH) * p : dy > 0 ? hub.homeY + (hubH + gap) * p : hub.homeY + (hubH - height) / 2)
    visible: p > 0.02
    opacity: Math.min(1, p * 3)

    readonly property real shown: Math.max(0, Math.min(1, p * 2 - 0.9))
    Rectangle {
        anchors.fill: parent
        color: Theme.c("#000000")
        border.width: 1; border.color: arm.focused ? Theme.c("#fe8019") : Theme.edge
        Behavior on border.color { ColorAnimation { duration: 160 } }
    }
    Rectangle { x: 10; y: -9; width: Math.round((name.width + 34) * arm.shown); height: 10; color: Theme.c("#000000") }
    Rectangle { x: parent.width - 10 - width; y: -9; width: arm.note === "" ? 0 : Math.round((info.width + 16) * arm.shown); height: 10; color: Theme.c("#000000") }
    Item {
        width: parent.width; opacity: arm.shown
        z: 1
        Rectangle {
            x: 18; y: -5; width: 10; height: 10
            color: Theme.c("#000000"); border.width: 1; border.color: name.color
        }
        Text { textFormat: Text.PlainText
            id: name
            x: 36; y: -Math.round(height / 2)
            text: arm.title.toUpperCase()
            color: arm.focused ? Theme.c("#fe8019") : Theme.c("#ffffff")
            font.family: "Share Tech Mono"; font.pixelSize: 13; font.letterSpacing: 3
            Behavior on color { ColorAnimation { duration: 160 } }
        }
        Text { textFormat: Text.PlainText
            id: info
            anchors.right: parent.right; anchors.rightMargin: 18
            y: -Math.round(height / 2)
            width: Math.min(implicitWidth, arm.width * 0.5); elide: Text.ElideRight
            text: arm.note
            color: Theme.c("#99ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 1.5
        }
        MouseArea { y: -12; width: parent.width; height: 28; onClicked: arm.titleClicked() }
    }
    Rectangle {
        readonly property int len: arm.dx < 0 ? arm.hub.homeX - arm.x - arm.width
                                 : arm.dx > 0 ? arm.x - arm.hub.homeX - arm.hubW
                                 : arm.dy < 0 ? arm.hub.homeY - arm.y - arm.height : arm.y - arm.hub.homeY - arm.hubH
        visible: len > 0
        width: arm.dx !== 0 ? len : 2; height: arm.dy !== 0 ? len : 2
        x: arm.dx < 0 ? arm.width : arm.dx > 0 ? -len : arm.width / 2 - 1
        y: arm.dy < 0 ? arm.height : arm.dy > 0 ? -len : arm.height / 2 - 1
        color: arm.host.sec === arm.who ? Theme.c("#fe8019") : Theme.c("#99ffffff")
        Behavior on color { ColorAnimation { duration: 160 } }
    }
    MouseArea { anchors.fill: parent }
    Item {
        anchors.fill: parent
        clip: true
        Item {
            width: arm.width; height: arm.fullH
            y: arm.dy < 0 ? arm.height - height : arm.dy > 0 ? 0 : Math.round((arm.height - height) / 2)
            opacity: arm.shown
            Item {
                id: inner
                x: 18; y: arm.contentY
                width: arm.width - 36; height: arm.fullH - y
            }
        }
    }
}
