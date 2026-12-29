import QtQuick

Column {
    id: ll
    property string text: ""
    property string romaji: ""
    property real maxW: 1000
    property bool twoLines: false
    property bool on: false
    spacing: -2
    opacity: on ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }
    TextMetrics { id: full; text: ll.text; font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: Settings.o.lyricSize }
    readonly property real fit: Math.max(0.65, Math.min(1, maxW / Math.max(1, full.advanceWidth + 4)))
    Text { textFormat: Text.PlainText
        width: Math.min(implicitWidth, ll.maxW)
        elide: Text.ElideRight
        text: ll.text
        color: Theme.c("#ffffff")
        font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: Math.floor(Settings.o.lyricSize * ll.fit)
    }
    Text { textFormat: Text.PlainText
        width: Math.min(implicitWidth, ll.maxW)
        elide: Text.ElideRight
        visible: ll.twoLines || ll.romaji !== ""
        text: ll.romaji
        color: Theme.c("#a6ffffff")
        font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: Math.round(Settings.o.lyricSize * 0.68 * ll.fit)
    }
}
