import QtQuick

Rectangle {
    id: box
    property bool focused: false
    property bool shown: true
    property real slideX: 0
    property real slideY: 0
    property int delay: 0
    property real corners: 1
    property bool react: true

    property real p: shown ? 1 : 0
    Behavior on p {
        SequentialAnimation {
            PauseAnimation { duration: box.shown ? box.delay : 0 }
            NumberAnimation {
                duration: box.shown ? Motion.openMs : Motion.closeMs
                easing.type: box.shown ? Motion.ease : Motion.fade
                easing.overshoot: Motion.bounce
            }
        }
    }

    color: Theme.c("#000000")
    border.width: 1
    border.color: corners < 0.5 ? Theme.edge : focused ? Theme.c("#80ffffff") : Theme.c("#33ffffff")
    antialiasing: true

    property real bracket: Math.min(focused ? 18 : 12, Math.min(width, height) / 3)
    Behavior on bracket { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
    HoverHandler {
        id: boxHover
        enabled: box.react
        margin: 4
    }
    Repeater {
        model: 4
        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index >= 2
            readonly property real cdx: (atRight ? box.width : 0) - boxHover.point.position.x
            readonly property real cdy: (atBottom ? box.height : 0) - boxHover.point.position.y
            readonly property real reach: Math.max(80, Math.sqrt(box.width * box.width + box.height * box.height) * 0.6)
            property real ext: boxHover.hovered ? Math.round(Math.max(0, 1 - Math.sqrt(cdx * cdx + cdy * cdy) / reach) * 14) : 0
            Behavior on ext { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
            readonly property real len: Math.min(box.bracket + ext, Math.min(box.width, box.height) / 2) * box.corners
            z: 10
            visible: box.corners > 0.02
            x: atRight ? box.width + 1 - len : -1
            y: atBottom ? box.height + 1 - len : -1
            width: len; height: len
            Rectangle { x: parent.atRight ? parent.width - 2 : 0; width: 2; height: parent.height; color: Theme.c("#ffffff") }
            Rectangle { y: parent.atBottom ? parent.height - 2 : 0; width: parent.width; height: 2; color: Theme.c("#ffffff") }
        }
    }

    opacity: Math.min(1, p * 1.6)
    visible: p > 0.01
    scale: 0.92 + 0.08 * p
    transform: Translate { x: (1 - box.p) * box.slideX - box.liftP * box.liftPx; y: (1 - box.p) * box.slideY - box.liftP * box.liftPx }

    // Hover lift
    readonly property int liftPx: 3
    property real liftP: react && boxHover.hovered && p > 0.99 ? 1 : 0
    Behavior on liftP { NumberAnimation { duration: 140; easing.type: Easing.OutBack; easing.overshoot: 3 } }
    Rectangle {
        z: -1
        x: box.liftP * box.liftPx; y: box.liftP * box.liftPx
        width: box.width; height: box.height
        color: "transparent"
        border.width: 1
        border.color: Theme.c("#59ffffff")
        opacity: box.liftP
        visible: opacity > 0.01
    }

    // Label
    property string tag: ""
    property string serial: ""
    GlitchText {
        z: 11
        visible: box.tag !== "" && opacity > 0.01
        x: 0; y: -15
        target: box.serial !== "" ? box.serial + "  //  " + box.tag : box.tag
        run: box.liftP > 0.5
        color: Theme.c("#bfffffff")
        font.pixelSize: 9
        font.letterSpacing: 2
        opacity: box.liftP
    }
}
