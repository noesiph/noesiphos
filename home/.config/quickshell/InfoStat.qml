import QtQuick

Item {
    id: st
    property string label: ""
    property string value: ""
    property real frac: -1
    width: 264
    height: 34
    Text { textFormat: Text.PlainText; x: 0; y: 0; text: st.label; color: Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11 }
    Text { textFormat: Text.PlainText; y: 0; anchors.right: parent.right; text: st.value; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 13 }
    Rectangle {
        visible: st.frac >= 0
        y: 24
        width: parent.width
        height: 2
        color: Theme.c("#33ffffff")
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, st.frac))
            height: parent.height
            color: Theme.c("white")
        }
    }
}
