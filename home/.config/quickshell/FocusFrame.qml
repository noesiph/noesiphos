import QtQuick
import QtQuick.Shapes

Item {
    id: f
    anchors.fill: parent

    // Settings
    property int half: 34
    property int thick: 2
    property int pad: 5
    property real rate: 22
    property color tint: Theme.c("#ffffff")
    property bool canSleep: false
    property bool asleep: false
    property int stillFrames: 0
    function wake() { asleep = false; stillFrames = 0 }
    onCursorXChanged: wake()
    onCursorYChanged: wake()
    onTargetChanged: wake()
    onKeyNavChanged: wake()

    // Inputs
    property bool active: false
    property bool keyNav: false
    property real cursorX: 0
    property real cursorY: 0

    // Target
    property Item hoverTarget: null
    property Item selTarget: null
    readonly property Item target: keyNav ? selTarget : hoverTarget

    property real x0: 0; property real y0: 0
    property real x1: 0; property real y1: 0
    property real x2: 0; property real y2: 0
    property real x3: 0; property real y3: 0

    property Item goalIn: null
    property real goalX: 0
    property real goalY: 0

    visible: active

    function idleCorners(s) {
        const h = f.half * s
        return [f.cursorX - h, f.cursorY - h, f.cursorX + h, f.cursorY - h,
                f.cursorX + h, f.cursorY + h, f.cursorX - h, f.cursorY + h]
    }

    onActiveChanged: {
        if (!active) return
        const c = idleCorners(0.55)
        x0 = c[0]; y0 = c[1]; x1 = c[2]; y1 = c[3]; x2 = c[4]; y2 = c[5]; x3 = c[6]; y3 = c[7]
    }

    FrameAnimation {
        running: f.active && !(f.canSleep && f.asleep)
        onTriggered: {
            let c = f.idleCorners(1)
            const it = f.target
            if (it && it.visible && it.width > 0 && it.height > 0) {
                const p = f.pad
                const a = it.mapToItem(f, -p, -p)
                const b = it.mapToItem(f, it.width + p, -p)
                const d = it.mapToItem(f, it.width + p, it.height + p)
                const e = it.mapToItem(f, -p, it.height + p)
                c = [a.x, a.y, b.x, b.y, d.x, d.y, e.x, e.y]
                if (f.goalIn) { const m = it.mapToItem(f.goalIn, it.width / 2, it.height / 2); f.goalX = m.x; f.goalY = m.y }
            }
            const k = 1 - Math.exp(-frameTime * f.rate)
            f.x0 += (c[0] - f.x0) * k; f.y0 += (c[1] - f.y0) * k
            f.x1 += (c[2] - f.x1) * k; f.y1 += (c[3] - f.y1) * k
            f.x2 += (c[4] - f.x2) * k; f.y2 += (c[5] - f.y2) * k
            f.x3 += (c[6] - f.x3) * k; f.y3 += (c[7] - f.y3) * k
            if (f.canSleep) {
                const d = Math.abs(c[0] - f.x0) + Math.abs(c[1] - f.y0) + Math.abs(c[4] - f.x2) + Math.abs(c[5] - f.y2)
                f.stillFrames = d < 0.5 ? f.stillFrames + 1 : 0
                if (f.stillFrames > 12) f.asleep = true
            }
        }
    }

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: f.tint
            strokeWidth: Math.max(1, f.thick)
            fillColor: "transparent"
            joinStyle: ShapePath.MiterJoin
            capStyle: ShapePath.FlatCap
            startX: f.x0; startY: f.y0
            PathLine { x: f.x1; y: f.y1 }
            PathLine { x: f.x2; y: f.y2 }
            PathLine { x: f.x3; y: f.y3 }
            PathLine { x: f.x0; y: f.y0 }
        }
    }
}
