import QtQuick

Item {
    id: br
    property color color: Theme.c("#ffffff")
    property real len: 12
    property int thick: 2
    readonly property real l: Math.min(len, Math.min(width, height) / 3)
    Repeater {
        model: 4
        Item {
            required property int index
            readonly property bool atRight: index % 2 === 1
            readonly property bool atBottom: index >= 2
            x: atRight ? br.width + 1 - br.l : -1
            y: atBottom ? br.height + 1 - br.l : -1
            width: br.l; height: br.l
            Rectangle { x: parent.atRight ? parent.width - br.thick : 0; width: br.thick; height: parent.height; color: br.color; antialiasing: false }
            Rectangle { y: parent.atBottom ? parent.height - br.thick : 0; width: parent.width; height: br.thick; color: br.color; antialiasing: false }
        }
    }
}
