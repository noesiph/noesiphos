import QtQuick

Item {
    id: arm
    property var host
    property Item hub
    property string who: ""
    property int dx: 0
    property int dy: 0
    property int fullH: 420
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

    Rectangle {
        anchors.fill: parent
        color: Theme.c("#000000")
        border.width: 1
        border.color: arm.focused ? Theme.c("#80ffffff") : Theme.c("#33ffffff")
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
            opacity: Math.max(0, Math.min(1, arm.p * 2 - 0.9))
            DotText {
                visible: arm.title !== ""
                x: 18; y: 17; text: arm.title; dot: 2; gap: 1; offAlpha: 0
                color: arm.focused ? Theme.c("#fe8019") : Theme.c("#ffffff")
                Behavior on color { ColorAnimation { duration: 160 } }
            }
            Text { textFormat: Text.PlainText
                visible: arm.title !== ""
                anchors.right: parent.right; anchors.rightMargin: 18; y: 18
                width: Math.min(implicitWidth, arm.width * 0.55); elide: Text.ElideRight
                text: arm.note
                color: Theme.c("#80ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 1.5
            }
            MouseArea { visible: arm.title !== ""; width: parent.width; height: 48; onClicked: arm.titleClicked() }
            Item {
                id: inner
                x: 18; y: arm.title !== "" ? 56 : 0
                width: arm.width - 36; height: arm.fullH - y
            }
        }
    }
    Brackets { anchors.fill: parent; len: arm.focused ? 18 : 12; Behavior on len { NumberAnimation { duration: 160; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut } } }
}
