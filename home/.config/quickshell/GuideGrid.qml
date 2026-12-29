import QtQuick

Item {
    id: g
    property bool shown: true
    property real cell: 72
    property real cx: width / 2
    property real cy: height / 2
    property real px: 0
    property real py: 0
    property real drift: 10
    property color gridTint: Theme.c("#10ffffff")
    property color axisTint: Theme.c("#2effffff")
    property color boxTint: Theme.c("#40ffffff")

    property bool boxShown: false
    property real boxX: 0
    property real boxY: 0
    property real boxW: 0
    property real boxH: 0

    readonly property int nx: Math.ceil(width / cell / 2) + 1
    readonly property int ny: Math.ceil(height / cell / 2) + 1

    enabled: false
    transform: Translate { x: -g.px * g.drift; y: -g.py * g.drift }

    Repeater {
        model: g.nx
        Item {
            required property int index
            Line { x: Math.round(g.cx + index * g.cell); y: -g.drift; width: 1; height: g.height + 2 * g.drift; color: g.gridTint; shown: g.shown; delay: 90 + index * 26 }
            Line { x: Math.round(g.cx - index * g.cell); y: -g.drift; width: 1; height: g.height + 2 * g.drift; color: g.gridTint; shown: g.shown && index > 0; delay: 90 + index * 26 }
        }
    }
    Repeater {
        model: g.ny
        Item {
            required property int index
            Line { y: Math.round(g.cy + index * g.cell); x: -g.drift; height: 1; width: g.width + 2 * g.drift; color: g.gridTint; shown: g.shown; delay: 90 + index * 26 }
            Line { y: Math.round(g.cy - index * g.cell); x: -g.drift; height: 1; width: g.width + 2 * g.drift; color: g.gridTint; shown: g.shown && index > 0; delay: 90 + index * 26 }
        }
    }

    Repeater {
        model: g.nx
        Item {
            required property int index
            Line { x: Math.round(g.cx + index * g.cell); y: Math.round(g.cy) - 4; width: 1; height: 9; color: g.axisTint; shown: g.shown; delay: 140 + index * 26 }
            Line { x: Math.round(g.cx - index * g.cell); y: Math.round(g.cy) - 4; width: 1; height: 9; color: g.axisTint; shown: g.shown && index > 0; delay: 140 + index * 26 }
        }
    }
    Repeater {
        model: g.ny
        Item {
            required property int index
            Line { y: Math.round(g.cy + index * g.cell); x: Math.round(g.cx) - 4; height: 1; width: 9; color: g.axisTint; shown: g.shown; delay: 140 + index * 26 }
            Line { y: Math.round(g.cy - index * g.cell); x: Math.round(g.cx) - 4; height: 1; width: 9; color: g.axisTint; shown: g.shown && index > 0; delay: 140 + index * 26 }
        }
    }

    Line { x: -g.drift; y: Math.round(g.cy); width: g.width + 2 * g.drift; height: 1; color: g.axisTint; shown: g.shown }
    Line { x: Math.round(g.cx); y: -g.drift; width: 1; height: g.height + 2 * g.drift; color: g.axisTint; shown: g.shown; delay: 40 }

    Line { x: -g.drift; y: Math.round(g.boxY);                    width: g.width + 2 * g.drift; height: 1; color: g.boxTint; shown: g.shown && g.boxShown }
    Line { x: -g.drift; y: Math.round(g.boxY + g.boxH) - 1;       width: g.width + 2 * g.drift; height: 1; color: g.boxTint; shown: g.shown && g.boxShown; delay: 30 }
    Line { y: -g.drift; x: Math.round(g.boxX);                    height: g.height + 2 * g.drift; width: 1; color: g.boxTint; shown: g.shown && g.boxShown; delay: 60 }
    Line { y: -g.drift; x: Math.round(g.boxX + g.boxW) - 1;       height: g.height + 2 * g.drift; width: 1; color: g.boxTint; shown: g.shown && g.boxShown; delay: 90 }
}
