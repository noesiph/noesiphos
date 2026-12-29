import QtQuick

Item {
    id: d
    property string text: "0"
    property real cellW: 20
    property real size: 32
    property int dir: 1

    property string cur: text
    property string prev: text
    property real t: 1
    onTextChanged: { prev = cur; cur = text; roll.restart() }
    NumberAnimation { id: roll; target: d; property: "t"; from: 0; to: 1; duration: 280; easing.type: Easing.OutCubic }

    width: cellW
    height: now.implicitHeight
    clip: true

    Text { textFormat: Text.PlainText
        visible: d.t < 1
        width: d.cellW
        horizontalAlignment: Text.AlignHCenter
        text: d.prev
        color: Theme.c("white")
        font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: d.size
        y: -d.t * d.height * 0.6 * d.dir
        opacity: 1 - d.t
    }
    Text { textFormat: Text.PlainText
        id: now
        width: d.cellW
        horizontalAlignment: Text.AlignHCenter
        text: d.cur
        color: Theme.c("white")
        font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: d.size
        y: (1 - d.t) * d.height * 0.6 * d.dir
        opacity: d.t
    }
}
