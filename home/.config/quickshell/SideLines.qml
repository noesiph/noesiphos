import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: sl

    // Settings
    property int edge: 6
    property int thick: 2
    property int inset: 44
    property int zone: 80
    property int holdMs: 1500

    // Input
    property var mixer: null
    property bool hidden: false
    property bool fullscreen: false

    readonly property bool volOn: Settings.o.sideVolume

    // Volume
    property bool volShown: false
    property bool lcd: false
    property bool snap: false
    property real bright: 0
    property bool ready: false
    Timer { running: true; interval: 2500; onTriggered: sl.ready = true }
    Timer { id: volHold; interval: sl.holdMs; onTriggered: sl.volShown = false }
    property real sinkAt: 0
    function showVol() {
        if (!sl.ready || !sl.volOn || Date.now() - sl.sinkAt < 400) return
        if (sl.lcd) { sl.snap = true; sl.lcd = false; sl.snap = false }
        sl.volShown = true
        meter.bump()
        volHold.restart()
    }
    IpcHandler {
        target: "side"
        function bright(raw: string, max: string): void {
            const r = parseFloat(raw), m = parseFloat(max)
            if (!sl.volOn || isNaN(r) || isNaN(m) || m <= 0) return
            const b = Math.pow(Math.max(0, Math.min(1, r / m)), 0.25)
            if (!sl.lcd) { sl.snap = true; if (sl.bright <= 0) sl.bright = b; sl.lcd = true; sl.snap = false }
            sl.bright = b
            meter.bump()
            sl.volShown = true
            volHold.restart()
        }
    }
    Connections {
        target: sl.mixer
        function onMasterChanged() { sl.sinkAt = Date.now() }
        function onVolumeChanged() { sl.showVol() }
        function onMutedChanged() { sl.showVol() }
    }

    component SideLine: PanelWindow {
        id: lw
        property bool shown: false
        property real level: 0
        property real fill: level
        Behavior on fill { enabled: !sl.snap; SpringAnimation { spring: 4; damping: 0.18; epsilon: 0.0004 } }
        property real swell: 0
        function bump() { swellAnim.restart() }
        SequentialAnimation {
            id: swellAnim
            NumberAnimation { target: lw; property: "swell"; to: 1; duration: 60; easing.type: Easing.OutQuad }
            NumberAnimation { target: lw; property: "swell"; to: 0; duration: 420; easing.type: Easing.OutBack; easing.overshoot: 2.5 }
        }
        property string label: ""
        property bool alarm: false
        visible: bar.opacity > 0.001
        anchors { top: true; bottom: true; left: true }
        readonly property int head: label !== "" ? 20 : 0
        margins { top: sl.inset - head; bottom: sl.inset; left: sl.edge }
        implicitWidth: label !== "" ? 34 : sl.thick
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: label !== "" ? WlrLayer.Overlay : WlrLayer.Top
        WlrLayershell.namespace: "sideline"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        Rectangle {
            id: bar
            anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: lw.head }
            width: sl.thick
            color: Theme.c("#40ffffff")
            opacity: lw.shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: lw.shown ? Motion.openMs : Motion.closeMs * 2; easing.type: Motion.fade } }
            Rectangle {
                anchors { left: parent.left; bottom: parent.bottom }
                width: sl.thick + Math.max(-1, Math.round(4 * lw.swell))
                height: Math.round(parent.height * Math.max(0, Math.min(1, lw.fill)))
                color: Theme.c(lw.alarm ? "#ff6b6b" : "#ccffffff")
            }
            Rectangle {
                visible: lw.label !== ""
                y: -lw.head
                width: tag.implicitWidth + 8; height: 16
                color: Theme.c("#000000")
                Text { textFormat: Text.PlainText
                    id: tag
                    anchors.centerIn: parent
                    text: lw.label
                    color: Theme.c(lw.alarm ? "#ff6b6b" : "#ccffffff")
                    font.family: "IBM Plex Mono"; font.pixelSize: 9; font.letterSpacing: 1
                }
            }
        }
    }
    SideLine {
        id: meter
        shown: sl.volShown && sl.volOn && !sl.hidden
        label: sl.lcd ? "LCD" : "VOL"
        alarm: !sl.lcd && !!sl.mixer && sl.mixer.muted
        level: sl.lcd ? sl.bright : sl.mixer ? sl.mixer.volume : 0
    }

    component ScrollZone: PanelWindow {
        id: zw
        property real unit: 60
        signal step(int dir)
        anchors { top: true; bottom: true; left: true }
        implicitWidth: sl.zone
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "sidezone"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WheelHandler {
            property real acc: 0
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: e => {
                acc += e.angleDelta.y * (Settings.o.scrollReverse ? -1 : 1)
                const n = Math.trunc(acc / zw.unit)
                if (n === 0) return
                acc -= n * zw.unit
                zw.step(n)
            }
        }
    }
    ScrollZone {
        visible: sl.volOn && !sl.hidden && !sl.fullscreen
        onStep: n => { if (sl.mixer) { sl.mixer.bump(n * Settings.o.volStep); sl.showVol() } }
    }
}
