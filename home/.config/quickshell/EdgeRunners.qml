import QtQuick
import QtQuick.Shapes

Shape {
    id: er
    property real l: 0
    property real t: 0
    property real r: 0
    property real b: 0
    property real startX: r
    property real seg: 280
    property real lw: 1.5
    property real k: 0

    readonly property real half: (r - l) + (b - t)
    readonly property real head: (1 - Math.pow(1 - k, 2)) * half
    readonly property var dash: [seg / lw, 99999]
    readonly property real dashAt: -(head - seg) / lw
    visible: k > 0 && k < 1
    opacity: 1 - Math.pow(k, 3)

    ShapePath {
        strokeColor: Theme.c("white"); strokeWidth: er.lw; fillColor: "transparent"
        capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
        strokeStyle: ShapePath.DashLine; dashPattern: er.dash; dashOffset: er.dashAt
        startX: er.startX; startY: er.b
        PathLine { x: er.l; y: er.b }
        PathLine { x: er.l; y: er.t }
        PathLine { x: er.r; y: er.t }
        PathLine { x: er.r; y: er.b }
        PathLine { x: er.startX; y: er.b }
    }
    ShapePath {
        strokeColor: Theme.c("white"); strokeWidth: er.lw; fillColor: "transparent"
        capStyle: ShapePath.FlatCap; joinStyle: ShapePath.MiterJoin
        strokeStyle: ShapePath.DashLine; dashPattern: er.dash; dashOffset: er.dashAt
        startX: er.startX; startY: er.b
        PathLine { x: er.r; y: er.b }
        PathLine { x: er.r; y: er.t }
        PathLine { x: er.l; y: er.t }
        PathLine { x: er.l; y: er.b }
        PathLine { x: er.startX; y: er.b }
    }
}
