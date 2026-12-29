import QtQuick
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: fc

    // Settings
    property int arm: 48
    property int thick: 1
    property int off: 4
    property int ms: 190
    property int lag: 45

    // Input
    property var rect: null
    property bool hidden: false

    readonly property bool shown: rect !== null && !hidden && Settings.o.focusCorners
    property bool glide: false
    property real rx: 0
    property real ry: 0
    property real lx: 0
    property real ly: 0
    Behavior on rx { enabled: fc.glide; NumberAnimation { duration: fc.ms; easing.type: Easing.OutBack; easing.overshoot: Motion.bounce } }
    Behavior on ry { enabled: fc.glide; NumberAnimation { duration: fc.ms; easing.type: Easing.OutBack; easing.overshoot: Motion.bounce } }
    Behavior on lx { enabled: fc.glide; NumberAnimation { duration: fc.ms + fc.lag; easing.type: Easing.OutBack; easing.overshoot: Motion.bounce } }
    Behavior on ly { enabled: fc.glide; NumberAnimation { duration: fc.ms + fc.lag; easing.type: Easing.OutBack; easing.overshoot: Motion.bounce } }

    function place() {
        if (!rect) return
        glide = art.opacity > 0.3
        const sw = screen ? screen.width : 1920, sh = screen ? screen.height : 1080
        rx = Math.min(sw - 3, rect.x + rect.w + off - 1)
        ry = Math.max(2, rect.y - off)
        lx = Math.max(2, rect.x - off)
        ly = Math.min(sh - 3, rect.y + rect.h + off - 1)
    }
    onRectChanged: place()

    visible: art.opacity > 0.001
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.layer: WlrLayer.Top
    WlrLayershell.namespace: "focuscorners"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

    component Bar: Rectangle { color: Theme.c("#e6ffffff"); antialiasing: false }
    Item {
        id: art
        anchors.fill: parent
        opacity: fc.shown ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: fc.shown ? 140 : 90; easing.type: Motion.fade } }
        Bar { x: Math.round(fc.rx) - width + 1; y: Math.round(fc.ry); width: fc.arm; height: fc.thick }
        Bar { x: Math.round(fc.rx) - width + 1; y: Math.round(fc.ry); width: fc.thick; height: fc.arm }
        Bar { x: Math.round(fc.lx); y: Math.round(fc.ly) - height + 1; width: fc.arm; height: fc.thick }
        Bar { x: Math.round(fc.lx); y: Math.round(fc.ly) - height + 1; width: fc.thick; height: fc.arm }
    }
}
