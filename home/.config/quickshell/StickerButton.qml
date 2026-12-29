import QtQuick

Rectangle {
    id: b
    property string label: ""
    property bool on: false
    property bool hot: false
    signal hit()
    implicitWidth: Math.max(30, t.implicitWidth + 20); implicitHeight: 30
    color: hot ? Theme.c("#fe8019") : on ? Theme.c("#ffffff") : ma.containsMouse ? Theme.c("#22ffffff") : Theme.c("#000000")
    border.width: 1
    border.color: hot ? Theme.c("#fe8019") : on ? Theme.c("#ffffff") : Theme.c("#4dffffff")
    opacity: enabled ? 1 : 0.35
    Text { id: t; textFormat: Text.PlainText
        anchors.centerIn: parent
        text: b.label
        color: b.hot || b.on ? Theme.c("#000000") : Theme.c("#ffffff")
        font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1
    }
    MouseArea { id: ma; anchors.fill: parent; hoverEnabled: true; onClicked: b.hit() }
}
