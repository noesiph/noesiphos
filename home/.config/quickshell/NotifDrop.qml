import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: drop
    property bool atBottom: false
    property int count: 10
    property var card: null
    property color accent: Theme.c("#fe8019")
    signal activated()
    signal dismissed()

    readonly property real size: 14
    readonly property real step: 20
    readonly property real peek: 12
    readonly property real stemLen: 28
    readonly property real cardW: 340

    property var shownCard: null
    onCardChanged: if (card) shownCard = card

    property real t: card ? 1 : 0
    Behavior on t { NumberAnimation { duration: drop.card ? 300 : 200; easing.type: Easing.Linear } }

    function q(x, n) { return Math.ceil(Math.max(0, Math.min(1, x)) * n) / n }
    readonly property real stemP: q(t / 0.35, 4)
    readonly property real wideP: q((t - 0.35) / 0.3, 5)
    readonly property real tallP: q((t - 0.65) / 0.35, 4)

    anchors { top: !atBottom; bottom: atBottom; left: true; right: true }
    implicitHeight: 230
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "notifdrop"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    visible: t > 0.001 && shownCard !== null
    mask: Region { item: hit }

    readonly property int idx: shownCard ? shownCard.index : 0
    readonly property real sqCx: width / 2 - (count * step - (step - size)) / 2 + idx * step + size / 2
    readonly property real cardX: Math.max(16, Math.min(width - cardW - 16, sqCx - cardW / 2))
    readonly property real cardH: body.implicitHeight + 24

    function edgeY(y, h) { return atBottom ? height - y - h : y }

    Rectangle {
        x: drop.sqCx - 1
        width: 2
        height: drop.stemLen * drop.stemP
        y: drop.edgeY(drop.peek, height)
        color: drop.accent
        visible: height > 0
    }

    Item {
        id: hit
        readonly property real fullW: drop.cardW
        x: drop.sqCx + (drop.cardX - drop.sqCx) * drop.wideP
        width: Math.max(2, fullW * drop.wideP)
        height: drop.wideP > 0 ? Math.max(2, drop.cardH * drop.tallP) : 0
        y: drop.edgeY(drop.peek + drop.stemLen, height)
        clip: true

        Rectangle {
            anchors.fill: parent
            color: Theme.c("#000000")
            border.width: 1
            border.color: Qt.rgba(drop.accent.r, drop.accent.g, drop.accent.b, 0.45)
        }
        Brackets {
            anchors.fill: parent; anchors.margins: 1
            color: drop.accent
            len: drop.shownCard && drop.shownCard.critical ? 20 : 12
            opacity: drop.tallP >= 1 ? 1 : 0
        }

        Column {
            id: body
            x: 14
            y: drop.atBottom ? hit.height - implicitHeight - 12 : 12
            width: drop.cardW - 28
            spacing: 3
            opacity: drop.tallP >= 1 ? 1 : 0
            Row {
                width: parent.width
                spacing: 8
                Text { textFormat: Text.PlainText
                    text: drop.shownCard ? drop.shownCard.app.toUpperCase() : ""
                    color: drop.accent
                    font.family: "IBM Plex Mono"; font.pixelSize: 10; font.letterSpacing: 1
                    elide: Text.ElideRight
                    width: Math.min(implicitWidth, parent.width - more.width - 8)
                }
                Text { textFormat: Text.PlainText
                    id: more
                    text: drop.shownCard && drop.shownCard.n > 1 ? "+" + (drop.shownCard.n - 1) : ""
                    color: Theme.c("#80ffffff")
                    font.family: "IBM Plex Mono"; font.pixelSize: 10
                }
            }
            Text { textFormat: Text.PlainText; width: parent.width; text: drop.shownCard ? drop.shownCard.summary : ""; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 14; font.weight: Font.Medium; elide: Text.ElideRight }
            Text { textFormat: Text.PlainText; width: parent.width; text: drop.shownCard ? drop.shownCard.body : ""; color: Theme.c("#b3ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; visible: text.length > 0 }
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: m => { if (m.button === Qt.LeftButton) drop.activated(); else drop.dismissed() }
        }
    }
}
