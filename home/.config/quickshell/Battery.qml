import QtQuick

Item {
    id: b
    property real frac: 1
    property bool charging: false
    property bool low: false
    property bool live: false

    readonly property int cells: 5
    readonly property int cell: 14
    readonly property int gap: 3
    readonly property int lit: Math.max(frac > 0.02 ? 1 : 0, Math.ceil(frac * cells - 0.15))
    readonly property color ink: low ? Theme.c("#fe8019") : Theme.c("#e6ffffff")

    implicitWidth: cell + 8
    implicitHeight: cap.height + 2 + body.height + 6 + pct.height

    property int sweep: 0
    Timer {
        interval: 260; repeat: true
        running: b.live && b.charging && b.lit < b.cells
        onTriggered: b.sweep = b.sweep >= b.cells - b.lit ? 0 : b.sweep + 1
        onRunningChanged: b.sweep = 0
    }
    property bool blinkOn: true
    Timer {
        interval: 500; repeat: true
        running: b.live && b.low
        onTriggered: b.blinkOn = !b.blinkOn
        onRunningChanged: b.blinkOn = true
    }

    Rectangle {
        id: cap
        anchors.horizontalCenter: parent.horizontalCenter
        width: 8; height: 3
        color: b.lit >= b.cells || (b.charging && b.sweep >= b.cells - b.lit && b.sweep > 0) ? b.ink : Theme.c("#33ffffff")
    }
    Rectangle {
        id: body
        y: cap.height + 2
        anchors.horizontalCenter: parent.horizontalCenter
        width: b.cell + 8
        height: b.cells * b.cell + (b.cells - 1) * b.gap + 8
        color: "transparent"
        border.width: 1
        border.color: Theme.c("#66ffffff")

        Repeater {
            model: b.cells
            Rectangle {
                required property int index
                readonly property bool on: index < b.lit
                readonly property bool swept: !on && b.charging && index < b.lit + b.sweep
                readonly property bool topLow: b.low && index === b.lit - 1
                x: 4
                y: parent.height - 4 - (index + 1) * b.cell - index * b.gap
                width: b.cell; height: b.cell
                color: on || swept ? b.ink : Theme.c("#14ffffff")
                opacity: swept ? 0.45 : (topLow && !b.blinkOn ? 0.15 : 1)
                Behavior on color { ColorAnimation { duration: 200 } }
            }
        }
    }
    Text { textFormat: Text.PlainText
        id: pct
        anchors.horizontalCenter: parent.horizontalCenter
        y: body.y + body.height + 6
        text: (b.charging ? "+" : "") + Math.round(b.frac * 100)
        color: b.low ? Theme.c("#fe8019") : Theme.c("#b3ffffff")
        font.family: "Share Tech Mono"
        font.pixelSize: 12
        font.letterSpacing: 1
    }
}
