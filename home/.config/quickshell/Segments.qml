import QtQuick

Row {
    id: seg
    property var options: []
    property int current: 0
    property bool light: false
    property int segW: 88
    property int segH: 28
    signal picked(int index)

    spacing: -1

    Repeater {
        model: seg.options
        Rectangle {
            required property string modelData
            required property int index
            readonly property bool on: seg.current === index
            width: seg.segW
            height: seg.segH
            color: on ? (seg.light ? Theme.c("#000000") : Theme.c("#ffffff")) : "transparent"
            border.width: 1
            border.color: seg.light ? Theme.c("#66000000") : Theme.c("#66ffffff")
            Behavior on color { ColorAnimation { duration: 100 } }

            Text { textFormat: Text.PlainText
                anchors.centerIn: parent
                text: parent.modelData
                color: parent.on ? (seg.light ? Theme.c("#ffffff") : Theme.c("#000000")) : (seg.light ? Theme.c("#99000000") : Theme.c("#b3ffffff"))
                font.family: "IBM Plex Sans"
                font.pixelSize: 11
                font.letterSpacing: 1
            }
            MouseArea { anchors.fill: parent; onClicked: seg.picked(parent.index) }
        }
    }
}
