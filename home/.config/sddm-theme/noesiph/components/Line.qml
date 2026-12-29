import QtQuick

Rectangle {
    id: line
    property bool shown: true
    property bool fromEnd: false
    property int delay: 0
    readonly property bool horiz: width > height

    property real p: shown ? 1 : 0
    Behavior on p {
        SequentialAnimation {
            PauseAnimation { duration: line.shown ? line.delay : 0 }
            NumberAnimation {
                duration: line.shown ? 260 : 140
                easing.type: Easing.OutCubic
            }
        }
    }

    HoverHandler { id: lineHover; margin: 10 }
    color: lineHover.hovered ? "#fe8019" : "#99ffffff"
    Behavior on color { ColorAnimation { duration: lineHover.hovered ? 60 : 500 } }
    antialiasing: true
    visible: p > 0.01

    transform: Scale {
        origin.x: line.fromEnd && line.horiz ? line.width : 0
        origin.y: line.fromEnd && !line.horiz ? line.height : 0
        xScale: line.horiz ? line.p : 1
        yScale: line.horiz ? 1 : line.p
    }
}
