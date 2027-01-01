import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: strip
    property bool atBottom: false
    property var items: []
    property bool hidden: false
    property bool recording: false
    property color recColor: Theme.c("#e2231a")
    property var alerts: ({})
    property var unread: ({})
    property color alertColor: Theme.c("#fe8019")
    property var reels: ({})
    readonly property real ink: Theme.light ? 0 : 1
    readonly property real size: 14
    readonly property real step: 20
    readonly property real x0: width / 2 - (items.length * step - (step - size)) / 2
    function xOf(i) { return Math.round(x0 + i * step) }

    // Bright square
    readonly property int cur: items.findIndex(i => i.active)
    property int at: -1
    property bool ready: false
    onCurChanged: go()
    onX0Changed: if (at >= 0) trip.put(xOf(at))
    Travel { id: trip; size: strip.size }
    Component.onCompleted: { go(); ready = true }
    function go() {
        if (cur < 0) return
        const from = at, to = xOf(cur)
        at = cur
        if (!ready || from < 0 || run.out < 0.05) { trip.put(to); return }
        const dir = trip.go(to, Math.abs(cur - from)), next = sqs.itemAt(cur + dir)
        land.restart()
        if (next && from !== cur) next.knock(dir)
    }

    // Windows coming and going
    property var counts: null
    property int lost: -1
    Timer { id: lostEnd; interval: 150; onTriggered: { strip.hopAt(strip.lost, -3); strip.lost = -1 } }
    function hopAt(i, px) {
        if (i === cur) { kickUp.to = px; kick.restart(); return }
        const q = sqs.itemAt(i); if (q) q.hop(px)
    }
    onItemsChanged: {
        const now = items.map(i => i.n || 0), old = counts
        counts = now
        if (!old || old.length !== now.length) return
        for (let i = 0; i < now.length; i++) if (now[i] < old[i]) { lost = i; lostEnd.restart() }
        for (let i = 0; i < now.length; i++) if (now[i] > old[i]) {
            if (lost >= 0 && lost !== i) { block.send(lost, i); lost = -1; lostEnd.stop() }
            else hopAt(i, 4)
        }
    }

    anchors { top: !atBottom; bottom: atBottom; left: true; right: true }
    implicitHeight: 16
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    mask: Region {}
    WlrLayershell.namespace: "wsindicator"
    WlrLayershell.layer: WlrLayer.Overlay

    Item {
        anchors.fill: parent
        Repeater {
            id: sqs
            model: strip.items.length
            Item {
                id: sq
                required property int index
                readonly property var modelData: strip.items[index] || ({ id: "", occupied: false })

                readonly property bool alerted: strip.alerts[String(modelData.id)] === true
                readonly property bool unread: strip.unread[String(modelData.id)] === true
                property real level: alerted ? 1 : (modelData.occupied ? 0.25 : 0)
                Behavior on level { NumberAnimation { duration: 340; easing.type: Easing.OutQuart } }

                property real out: (!strip.hidden || alerted) ? 1 : 0
                Behavior on out { SequentialAnimation { PauseAnimation { duration: sq.index * 22 } NumberAnimation { duration: 220; easing.type: Easing.OutQuart } } }

                property real lift: 0
                property real push: 0
                readonly property real peek: Math.max(0, (3 + level * 9 + lift) * out)
                function hop(px) { hopUp.to = px; hopAnim.restart() }
                function knock(dir) { knockOut.to = dir * 5; knockAnim.restart() }
                SequentialAnimation {
                    id: hopAnim
                    NumberAnimation { id: hopUp; target: sq; property: "lift"; duration: 90; easing.type: Easing.OutQuad }
                    NumberAnimation { target: sq; property: "lift"; to: 0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                }
                SequentialAnimation {
                    id: knockAnim
                    PauseAnimation { duration: 70 }
                    NumberAnimation { id: knockOut; target: sq; property: "push"; duration: 70; easing.type: Easing.OutQuad }
                    NumberAnimation { target: sq; property: "push"; to: 0; duration: 240; easing.type: Easing.OutQuart }
                }

                property bool blinkOff: false
                onAlertedChanged: { blinkOff = false; if (alerted) blink.restart(); else blink.stop() }
                Timer {
                    id: blink
                    property int n: 0
                    interval: 90; repeat: true
                    onRunningChanged: if (running) n = 0
                    onTriggered: { sq.blinkOff = !sq.blinkOff; if (++n >= 6) { stop(); sq.blinkOff = false } }
                }

                z: alerted || unread ? 2 : 0
                width: strip.size
                height: strip.size
                x: strip.xOf(index) + Math.round(push)
                y: strip.atBottom ? strip.height - peek : peek - height
                readonly property color fill: ((alerted || unread) && !blinkOff) ? strip.alertColor : Qt.rgba(strip.ink, strip.ink, strip.ink, 0.16 + level * 0.84)

                property real tri: strip.reels[String(modelData.id)] === true ? 1 : 0
                Behavior on tri { NumberAnimation { duration: Motion.morphMs; easing.type: Easing.OutQuart } }
                Rectangle { anchors.fill: parent; visible: sq.tri < 0.01; color: sq.fill; antialiasing: true }
                Shape {
                    anchors.fill: parent
                    visible: sq.tri >= 0.01
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: -1
                        fillColor: sq.fill
                        PathPolyline {
                            readonly property real s: strip.size
                            readonly property real out: 3 * sq.tri * (1 - sq.level) * sq.out
                            readonly property real cut: (s - sq.peek) * sq.tri
                            readonly property real base: strip.atBottom ? s - cut : cut
                            readonly property real tip: strip.atBottom ? -out : s + out
                            path: [Qt.point(0, base), Qt.point(s, base), Qt.point(s - s / 2 * sq.tri, tip), Qt.point(s / 2 * sq.tri, tip), Qt.point(0, base)]
                        }
                    }
                }
            }
        }

        Item {
            id: run
            property real out: strip.cur >= 0 && !strip.hidden ? 1 : 0
            Behavior on out { NumberAnimation { duration: 240; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punch } }
            property real red: strip.recording ? 1 : 0
            Behavior on red { NumberAnimation { duration: 340; easing.type: Easing.OutQuart } }
            property real pop: 0
            SequentialAnimation {
                id: land
                NumberAnimation { target: run; property: "pop"; to: 0; duration: 150 }
                NumberAnimation { target: run; property: "pop"; to: 3; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { target: run; property: "pop"; to: 0; duration: 220; easing.type: Easing.OutQuart }
            }
            property real kicked: 0
            SequentialAnimation {
                id: kick
                NumberAnimation { id: kickUp; target: run; property: "kicked"; duration: 90; easing.type: Easing.OutQuad }
                NumberAnimation { target: run; property: "kicked"; to: 0; duration: 260; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
            }
            property real tri: strip.at >= 0 && strip.items[strip.at] && strip.reels[String(strip.items[strip.at].id)] === true ? 1 : 0
            Behavior on tri { NumberAnimation { duration: Motion.morphMs; easing.type: Easing.OutQuart } }

            z: 1
            visible: out > 0.01
            readonly property real peek: Math.max(0, (trip.depth + pop + kicked) * out)
            readonly property color fill: Qt.rgba(strip.ink + (strip.recColor.r - strip.ink) * red, strip.ink + (strip.recColor.g - strip.ink) * red, strip.ink + (strip.recColor.b - strip.ink) * red, 1)
            x: Math.round(trip.a); width: Math.round(trip.b) - x; height: Math.round(peek)
            y: strip.atBottom ? strip.height - height : 0
            Rectangle { anchors.fill: parent; visible: run.tri < 0.01; color: run.fill }
            Shape {
                anchors.fill: parent
                visible: run.tri >= 0.01
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: -1
                    fillColor: run.fill
                    PathPolyline {
                        readonly property real base: strip.atBottom ? run.height : 0
                        readonly property real tip: strip.atBottom ? 0 : run.height
                        readonly property real cut: run.width / 2 * run.tri
                        path: run.tri < 0.01 ? [] : [Qt.point(0, base), Qt.point(run.width, base), Qt.point(run.width - cut, tip), Qt.point(cut, tip), Qt.point(0, base)]
                    }
                }
            }
        }

        Rectangle {
            id: block
            property int to: -1
            function send(a, b) {
                blockAnim.stop(); to = b
                x = strip.xOf(a) + 4; blockX.to = strip.xOf(b) + 4; blockX.duration = 200 + Math.abs(b - a) * 14
                blockAnim.start()
            }
            z: 3
            visible: blockAnim.running && !strip.hidden
            width: 6; height: 6
            y: strip.atBottom ? 1 : strip.height - 7
            color: strip.alertColor
            SequentialAnimation {
                id: blockAnim
                NumberAnimation { id: blockX; target: block; property: "x"; easing.type: Easing.InOutCubic }
                ScriptAction { script: { strip.hopAt(block.to, 4) } }
            }
        }
    }
}
