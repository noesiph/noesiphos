import QtQuick

Item {
    id: tr
    property real size: 14
    property real a: 0
    property real b: size
    readonly property real depth: 12 - 5 * Math.min(1, Math.max(0, b - a - size) / 40)

    function put(to) { lead.stop(); trail.stop(); a = to; b = to + size }
    function go(to, far) {
        const fwd = to >= a
        lead.stop(); trail.stop()
        lead.property = fwd ? "b" : "a"; lead.to = fwd ? to + size : to; lead.duration = 170 + far * 10
        trail.property = fwd ? "a" : "b"; trail.to = fwd ? to : to + size; trail.duration = 300 + far * 16
        lead.start(); trail.start()
        return fwd ? 1 : -1
    }
    NumberAnimation { id: lead; target: tr; easing.type: Easing.OutQuart }
    NumberAnimation { id: trail; target: tr; easing.type: Easing.BezierSpline; easing.bezierCurve: [0.45, 0, 0.15, 1, 1, 1] }
}
