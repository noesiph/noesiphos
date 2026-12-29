import QtQuick

Row {
    id: row
    property var labels: []
    property int current: 0
    property bool live: false
    property var cellW: i => 100
    property var dim: i => false
    signal picked(int index)

    spacing: -1
    property real p: live ? 1 : 0
    Behavior on p { NumberAnimation { duration: row.live ? 260 : 120; easing.type: Easing.OutCubic } }
    opacity: p
    visible: p > 0.01
    transform: Translate { x: (1 - row.p) * -24 }
    Repeater {
        model: row.labels.length
        Rectangle {
            id: tab
            required property int index
            readonly property bool on: row.current === index
            width: row.cellW(index)
            height: 28
            z: on ? 1 : 0
            color: on ? Theme.c("#ffffff") : Theme.c("#000000")
            border.width: 1
            border.color: on ? Theme.c("#ffffff") : (tabMa.containsMouse ? Theme.c("#b3ffffff") : Theme.c("#33ffffff"))
            Behavior on color { ColorAnimation { duration: 100 } }
            Text { textFormat: Text.PlainText
                anchors.centerIn: parent
                text: row.labels[tab.index]
                color: tab.on ? Theme.c("black") : (row.dim(tab.index) ? Theme.c("#4dffffff") : Theme.c("#ccffffff"))
                font.family: "IBM Plex Sans"
                font.pixelSize: 10
                font.letterSpacing: 1
            }
            MouseArea {
                id: tabMa
                anchors.fill: parent
                hoverEnabled: true
                onClicked: row.picked(tab.index)
            }
        }
    }
}
