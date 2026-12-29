import QtQuick

Item {
    id: h
    property var v: null
    property var ctl: v ? v.ctl : null

    readonly property int cell: 6
    readonly property int cols: Math.floor(width / cell)
    readonly property int rows: Math.floor(height / cell)
    readonly property real goalMl: ctl ? ctl.waterGoal : 2000
    readonly property real maxMl: goalMl * 1.25
    readonly property color ink: v ? v.ink : "white"
    readonly property color orange: v ? v.orange : "#fe8019"

    property real shownMl: 0
    readonly property real numberL: Math.floor(shownMl / 50 + 0.0001) * 0.05
    function levelY(ml) { return height - Math.min(maxMl, ml) / maxMl * (height - 10) }

    // Simulation state
    property var hs: []
    property var vs: []
    property real s1: 0; property real s1v: 0
    property real s2: 0; property real s2v: 0
    property var parts: []
    property bool busy: true
    property real tt: 0

    property real pourT: -1
    property real pourFrom: 0
    property real pourTo: 0
    readonly property real pourLen: 1.1
    readonly property real streamX: width * 0.78
    property real headY: 0
    property real tailY: 0
    property real drainT: -1
    property real drainFrom: 0
    property real drainTo: 0
    readonly property real drainLen: 1.3
    readonly property real drainX: width * 0.72
    property real fishT: -1
    property real fishX: -20
    property real fishY: 0
    property real fishA: 0

    function reset() {
        const a = [], b = []
        const y = levelY(shownMl)
        for (let i = 0; i < cols; i++) { a.push(y); b.push(0) }
        hs = a; vs = b; busy = true
    }
    onColsChanged: reset()
    onHeightChanged: reset()
    Component.onCompleted: { if (ctl) shownMl = ctl.waterMl; reset() }

    function surf(i) {
        const n = cols, x = (i + 0.5) / n
        let y = hs[Math.max(0, Math.min(n - 1, i))] + h.s1 * Math.cos(Math.PI * x) + h.s2 * Math.cos(2 * Math.PI * x)
        if (h.whirl > 0) {
            const u = Math.abs((i + 0.5) * cell - drainX) / (cell * 4.5)
            if (u < 1) y += h.whirl * Math.pow(1 - u, 2.2)
        }
        return y
    }
    property real whirl: 0
    function surfAt(px) { return surf(Math.floor(px / cell)) }
    function poke(px, dv, spread) {
        const c = Math.floor(px / cell)
        for (let i = c - spread; i <= c + spread; i++) if (i >= 0 && i < cols) vs[i] += dv * (1 - Math.abs(i - c) / (spread + 1))
    }
    function spray(px, py, n, up) {
        for (let k = 0; k < n; k++)
            parts.push({ x: px + (Math.random() - 0.5) * 10, y: py, vx: (Math.random() - 0.5) * 160,
                         vy: -(up * (0.5 + Math.random())), c: Math.random() < 0.6 ? 1 : 0 })
    }

    Connections {
        target: h.ctl
        function onWaterMlChanged() {
            const to = h.ctl.waterMl
            h.pourT = -1; h.drainT = -1; h.whirl = 0
            if (to > h.shownMl) { h.pourFrom = h.shownMl; h.pourTo = to; h.pourT = 0; h.headY = 0; h.tailY = 0 }
            else { h.drainFrom = h.shownMl; h.drainTo = to; h.drainT = 0 }
            h.busy = true
        }
    }

    // Simulation step
    function step(dt) {
        tt += dt
        const n = cols
        if (n < 3 || hs.length !== n) return
        let target = levelY(shownMl)

        if (pourT >= 0) {
            pourT += dt
            const fall = 900 * dt
            const sy = surfAt(streamX)
            headY = Math.min(sy, headY + fall)
            if (pourT > pourLen) tailY = Math.min(headY, tailY + fall)
            const hitting = headY >= sy - 1 && tailY < sy - 2
            if (hitting) {
                shownMl = Math.min(pourTo, shownMl + (pourTo - pourFrom) / pourLen * dt)
                poke(streamX, 1600 * dt, 2); s1v += 60 * dt
                if (Math.random() < 0.8) spray(streamX, sy, 2, 260)
            }
            if (pourT > pourLen && tailY >= sy - 2) {
                shownMl = pourTo; pourT = -1
                s1v += 190; s2v -= 120; poke(streamX, 260, 3); spray(streamX, sy, 6, 320)
                if (pourFrom < goalMl && pourTo >= goalMl) fishT = 0
            }
            target = levelY(shownMl)
        }
        whirl = 0
        if (drainT >= 0) {
            drainT += dt
            const p = drainT / drainLen
            shownMl = drainFrom + (drainTo - drainFrom) * Math.min(1, Math.max(0, (p - 0.15) / 0.75))
            target = levelY(shownMl)
            whirl = (p < 0.2 ? p / 0.2 : p > 0.85 ? Math.max(0, (1 - p) / 0.15) : 1) * (height - target) * 0.95
            if (whirl > 20 && Math.random() < 0.5)
                parts.push({ x: drainX + (Math.random() - 0.5) * 4, y: target + whirl, vx: 0, vy: 120, c: 0 })
            if (whirl > 0) poke(drainX, 30 * dt * whirl / 50, 7)
            if (p >= 1) { drainT = -1; whirl = 0; shownMl = drainTo; poke(drainX, -380, 3); s2v += 110; s1v -= 80 }
        }

        const sub = 2, d = dt / sub
        for (let k = 0; k < sub; k++) {
            for (let i = 0; i < n; i++) {
                const l = i > 0 ? hs[i - 1] : hs[i], r = i < n - 1 ? hs[i + 1] : hs[i]
                vs[i] += (22 * (target - hs[i]) + 700 * (l + r - 2 * hs[i]) - 2.6 * vs[i]) * d
            }
            for (let i = 0; i < n; i++) hs[i] += vs[i] * d
        }
        s1v += (-Math.pow(2 * Math.PI * 0.9, 2) * s1 - 1.1 * s1v) * dt; s1 += s1v * dt
        s2v += (-Math.pow(2 * Math.PI * 1.4, 2) * s2 - 1.6 * s2v) * dt; s2 += s2v * dt

        const keep = []
        for (const q of parts) {
            q.vy += 900 * dt; q.x += q.vx * dt; q.y += q.vy * dt
            if (q.y < height && !(q.vy > 0 && q.y > surfAt(q.x) + 2 && q.c === 1)) keep.push(q)
        }
        parts = keep

        if (fishT >= 0) {
            fishT += dt
            const lv = levelY(shownMl)
            if (fishT < 0.9) {
                const p = fishT / 0.9
                fishX = -20 + p * width * 0.38; fishY = lv + 34 - Math.sin(p * Math.PI) * 10; fishA = -8
            } else if (fishT < 1.9) {
                const p = fishT - 0.9
                const x0 = width * 0.34, x1 = width * 0.9
                fishX = x0 + (x1 - x0) * p
                fishY = lv - Math.sin(p * Math.PI) * (lv - 8) + 4
                fishA = -60 + 120 * p
            } else if (fishT < 2.6) {
                fishX += 60 * dt; fishY += 90 * dt; fishA = 70
            } else fishT = -1
            if (fishT >= 1.87 && fishT - dt < 1.87) { poke(fishX, 300, 2); spray(fishX, lv, 8, 300) }
        }

        let e = Math.abs(s1) + Math.abs(s2) + Math.abs(s1v) + Math.abs(s2v)
        for (let i = 0; i < n; i++) e += Math.abs(vs[i]) + Math.abs(hs[i] - target)
        busy = pourT >= 0 || drainT >= 0 || fishT >= 0 || parts.length > 0 || e > 0.5 * n * 0.1
        if (!busy) { for (let i = 0; i < n; i++) { hs[i] = target; vs[i] = 0 } s1 = 0; s1v = 0; s2 = 0; s2v = 0 }

        const a = surfAt(num.x + 6), b = surfAt(num.x + num.width - 6)
        num.rideY = (a + b) / 2
        num.rideA = Math.atan2(b - a, num.width - 12) * 180 / Math.PI
    }

    Connections {
        target: h.v
        function onTick(dt) { if (h.busy && h.visible) { h.step(dt); tank.requestPaint() } }
    }

    // Drawing
    readonly property var bayer: [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    readonly property var fishMap: [
        "..oo.......",
        ".ooooo...oo",
        "owoooooo.o.",
        "oooooooooo.",
        ".owwwoo..oo",
        "..oo......."
    ]
    Canvas {
        id: tank
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const g = getContext("2d")
            g.reset()
            const n = h.cols, c = h.cell, R = h.rows
            if (h.hs.length !== n) return
            const alpha = [0.05, 0.16, 0.36, 0.75]
            const paths = [[], [], [], []]
            for (let i = 0; i < n; i++) {
                const sy = h.surf(i)
                for (let r = 0; r < R; r++) {
                    const y = r * c
                    if (y + c * 0.5 < sy) continue
                    const depth = y - sy
                    let val = 0.82 - depth / (h.height * 0.6)
                    val += 0.13 * Math.sin(i * 0.33 + r * 0.17 - h.tt * 0.5)
                    if (depth < c) val = 1.6
                    const q = Math.max(0, Math.min(3, Math.floor(val * 3 + h.bayer[(r % 4) * 4 + (i % 4)] / 16 - 0.2)))
                    paths[q].push(i * c, y)
                }
            }
            g.fillStyle = h.ink
            for (let k = 0; k < 4; k++) {
                const p = paths[k]
                if (!p.length) continue
                g.globalAlpha = alpha[k]
                g.beginPath()
                for (let j = 0; j < p.length; j += 2) g.rect(p[j] + 1, p[j + 1] + 1, c - 2, c - 2)
                g.fill()
            }
            g.globalAlpha = 1
            if (h.pourT >= 0 && h.headY > h.tailY) {
                g.fillStyle = h.orange
                const sx = Math.floor(h.streamX / c) * c
                for (let y = Math.floor(h.tailY / c) * c; y < h.headY; y += c) {
                    g.fillRect(sx, y, c - 1, c - 1)
                    g.fillRect(sx - c, y, c - 1, c - 1)
                }
            }
            for (const q of h.parts) {
                g.fillStyle = q.c === 1 ? h.orange : h.ink
                g.fillRect(Math.floor(q.x / c) * c, Math.floor(q.y / c) * c, c - 1, c - 1)
            }
            if (h.fishT >= 0) {
                g.save()
                g.translate(h.fishX, h.fishY)
                g.rotate(h.fishA * Math.PI / 180)
                const m = h.fishMap, s = 3
                for (let r = 0; r < m.length; r++)
                    for (let k = 0; k < m[r].length; k++) {
                        const ch = m[r][k]
                        if (ch === ".") continue
                        g.fillStyle = ch === "o" ? h.orange : h.ink
                        g.fillRect((k - 5.5) * s, (r - 3) * s, s, s)
                    }
                g.restore()
            }
            for (let ml = 250; ml < h.maxMl; ml += 250) {
                const y = h.levelY(ml)
                const under = y > h.surfAt(h.width - 8)
                const major = ml % 500 === 0
                g.fillStyle = under ? Theme.c("#000000") : h.ink
                g.globalAlpha = under ? 0.85 : (major ? 0.8 : 0.4)
                g.fillRect(h.width - (major ? 16 : 9), y, major ? 16 : 9, 2)
                if (major) {
                    g.font = "10px 'Share Tech Mono'"
                    g.textAlign = "right"
                    g.fillText(ml / 1000 + (ml === h.goalMl ? " L" : ""), h.width - 20, y + 4)
                }
            }
            g.globalAlpha = 1
        }
    }

    // Floating number
    Item {
        id: num
        property real rideY: h.levelY(h.shownMl)
        property real rideA: 0
        x: 6
        width: digits.width + unit.width + 4
        height: 52
        y: rideY - height * 0.72
        rotation: rideA
        transformOrigin: Item.Bottom
        Row {
            id: digits
            Repeater {
                model: 4
                Roller { required property int index; ch: h.numberL.toFixed(2).charAt(index) }
            }
        }
        Text { textFormat: Text.PlainText
            id: unit
            anchors.left: digits.right; anchors.leftMargin: 3
            anchors.bottom: digits.bottom; anchors.bottomMargin: 6
            text: "L"; color: h.ink; font.family: "Share Tech Mono"; font.pixelSize: 16
            style: Text.Outline; styleColor: Theme.c("#000000")
        }
    }

    component Roller: Item {
        id: ro
        property string ch: ""
        property string cur: ""
        property string prev: ""
        property real p: 1
        width: ch === "." ? 14 : 28
        height: 52
        clip: true
        onChChanged: { prev = cur; cur = ch; rollAnim.restart() }
        NumberAnimation { id: rollAnim; target: ro; property: "p"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
        Repeater {
            model: 2
            Text { textFormat: Text.PlainText
                required property int index
                x: ro.ch === "." ? -7 : 0
                y: (index - ro.p) * ro.height
                text: index ? ro.cur : ro.prev
                color: h.ink; font.family: "Share Tech Mono"; font.pixelSize: 50
                style: Text.Outline; styleColor: Theme.c("#000000")
            }
        }
    }
}
