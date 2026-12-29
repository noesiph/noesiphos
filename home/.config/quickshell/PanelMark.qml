import QtQuick

Item {
    id: mark
    property var host
    property string who: ""
    property int turn: 0
    readonly property bool here: host.sec === who
    width: 10; height: 10
    rotation: turn
    Repeater {
        model: 3
        Rectangle {
            required property int index
            x: 2 + index * 2; width: 2; height: 2 + index * 4; y: 4 - index * 2
            color: mark.here ? Theme.c("#fe8019") : mark.host.vis(mark.who) ? Theme.c("#ffffff") : Theme.c("#59ffffff")
            Behavior on color { ColorAnimation { duration: 160 } }
        }
    }
    MouseArea { anchors.fill: parent; anchors.margins: -8; onClicked: mark.here ? mark.host.goto("hub") : mark.host.goto(mark.who) }
}
