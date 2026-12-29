import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: strip
    property int count: 0
    property int current: 0
    property bool hidden: false
    readonly property real size: 14
    readonly property real step: 20
    readonly property real ink: Theme.light ? 0 : 1

    readonly property bool shown: count > 1 && !hidden
    property int kept: 0
    onCountChanged: if (count > 1) kept = count
    property real out: shown ? 1 : 0
    Behavior on out { NumberAnimation { duration: 340; easing.type: Easing.OutQuart } }

    visible: out > 0.01
    anchors { top: true; bottom: true; right: true }
    implicitWidth: 16
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.namespace: "wsindicator"
    WlrLayershell.layer: WlrLayer.Overlay

    Repeater {
        model: strip.kept
        Rectangle {
            required property int index
            width: strip.size; height: strip.size
            antialiasing: true
            x: strip.width - 5.25 * strip.out
            y: strip.yOf(index)
            color: Qt.rgba(strip.ink, strip.ink, strip.ink, 0.37)
        }
    }

    function yOf(i) { return Math.round(height / 2 - (kept * step - (step - size)) / 2 + i * step) }
    property int at: current
    onCurrentChanged: go()
    onKeptChanged: put()
    onHeightChanged: put()
    function put() { at = current; trip.put(yOf(current)) }
    function go() {
        if (out < 0.05) { put(); return }
        const far = Math.abs(current - at)
        at = current
        trip.go(yOf(current), far)
    }
    Travel { id: trip; size: strip.size }
    Rectangle {
        y: Math.round(trip.a); height: Math.round(trip.b) - y
        width: Math.round(trip.depth * strip.out)
        x: strip.width - width
        color: Qt.rgba(strip.ink, strip.ink, strip.ink, 1)
    }
}
