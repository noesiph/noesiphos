import QtQuick

Item {
    id: d
    property color ink: Theme.c("#ffffff")
    property real dot: Math.max(4, Math.round(Math.min(width, height) * 0.3))

    Rectangle {
        anchors.fill: parent
        color: "transparent"
        border.width: 1
        border.color: Qt.rgba(d.ink.r, d.ink.g, d.ink.b, 0.45)
        antialiasing: false
    }
    Rectangle {
        width: d.dot
        height: d.dot
        x: Math.round((d.width - width) / 2)
        y: Math.round((d.height - height) / 2)
        color: d.ink
        antialiasing: false
    }
}
