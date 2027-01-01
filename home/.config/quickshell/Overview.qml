import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: ov

    // Settings
    property bool blocked: false
    property bool livePreviews: Settings.o.overviewLive
    property bool tabAgainCycles: Settings.o.overviewTabCycles
    property int cols: Math.max(2, Settings.o.overviewCols)
    property var specials: ["a", "s", "d"]
    property real specialScale: 0.62
    property real dimAmount: Settings.o.panelDim
    property bool gaming: false
    property color gamingDim: Qt.rgba(0.86, 0.86, 0.88, 0.80)
    property string uiFont: "IBM Plex Sans"

    // State
    property bool show: false
    property var reels: ({})
    property bool ready: false
    property var mon: null
    property var mons: ({})
    property var wins: []
    property string query: ""
    property string selWs: "1"
    property string selWin: ""
    property bool keyNav: true
    property string dropKey: ""
    property string hoverWin: ""

    readonly property var specialKeys: {
        const out = ov.specials.map(s => "special:" + s)
        for (let i = 0; i < ov.wins.length; i++) {
            const k = ov.wins[i].key
            if (k.indexOf("special:") === 0 && out.indexOf(k) < 0) out.push(k)
        }
        return out
    }
    readonly property var normalKeys: ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10"]
    readonly property string activeWs: ov.mon && ov.mon.activeWorkspace ? String(ov.mon.activeWorkspace.name) : ""
    readonly property string activeSpecial: ov.mon && ov.mon.specialWorkspace ? String(ov.mon.specialWorkspace.name || "") : ""
    readonly property var order: {
        const l = ov.wins.filter(w => ov.matches(w))
        l.sort((a, b) => a.focusHistoryID - b.focusHistoryID)
        return l
    }
    readonly property var selObj: ov.winBy(ov.selWin)
    readonly property var hoverObj: ov.winBy(ov.hoverWin)

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }
    function winBy(addr) {
        if (!addr) return null
        for (let i = 0; i < ov.wins.length; i++) if (ov.wins[i].address === addr) return ov.wins[i]
        return null
    }
    function matches(w) {
        const toks = ov.query.trim().toLowerCase().split(/\s+/).filter(t => t.length > 0)
        if (toks.length === 0) return true
        const hay = (w.title + " " + w.class + " " + w.label).toLowerCase()
        return toks.every(t => hay.indexOf(t) >= 0)
    }
    function wsLabel(key) {
        if (key.indexOf("special:") === 0) return key.slice(8).toUpperCase()
        return key.length < 2 ? "0" + key : key
    }

    // Open / close
    function open() {
        if (ov.show || ov.blocked) return
        ov.prepare()
        ov.opening = true
    }
    property bool opening: false
    function prepare() {
        ov.opening = false
        ov.query = ""
        ov.selWin = ""
        ov.dropKey = ""
        ov.keyNav = true
        ov.ready = false
        ov.pendingSelect = true
        Hyprland.refreshToplevels()
        fetch.running = true
    }
    function close() { ov.show = false }
    function toggle() {
        if (!ov.show) ov.open()
        else if (ov.tabAgainCycles) ov.step(1)
        else ov.close()
    }

    // Swipe
    property real reveal: 0
    property bool dragging: false
    readonly property bool peek: ov.show || ov.dragging
    property real swipeSum: 0
    property real swipeSpeed: 0
    property real swipeAt: 0
    readonly property real swipeLen: 260

    NumberAnimation {
        id: settleAnim
        target: ov; property: "reveal"
        easing.overshoot: Motion.bounce
    }
    onShowChanged: ov.settle()
    onBlockedChanged: if (ov.blocked && ov.dragging) ov.settle()
    function settle() {
        ov.dragging = false
        lost.stop()
        settleAnim.stop()
        settleAnim.to = ov.show ? 1 : 0
        settleAnim.duration = ov.show ? Motion.openMs : Motion.closeMs
        settleAnim.easing.type = ov.show ? Motion.ease : Motion.fade
        settleAnim.start()
    }

    function swipeMove(first, dy) {
        const now = Date.now()
        if (first) { ov.swipeSum = 0; ov.swipeSpeed = 0; ov.swipeAt = now }
        if (ov.blocked) return
        ov.swipeSum -= dy
        ov.swipeSpeed = ov.swipeSpeed * 0.6 + (-dy / Math.max(4, now - ov.swipeAt)) * 0.4
        ov.swipeAt = now
        if (!ov.dragging) {
            if (ov.show ? ov.swipeSum > -8 : ov.swipeSum < 8) return
            settleAnim.stop()
            if (!ov.show) ov.prepare()
            ov.dragging = true
        }
        lost.restart()
        ov.reveal = ov.clamp(ov.reveal - dy / ov.swipeLen, 0, 1)
    }
    function swipeEnd(cancelled) {
        if (!ov.dragging) return
        const speed = Date.now() - ov.swipeAt > 80 ? 0 : ov.swipeSpeed
        let want = ov.show
        if (!cancelled) want = speed > 0.5 ? true : speed < -0.5 ? false : ov.reveal > (ov.show ? 0.65 : 0.35)
        if (want === ov.show) ov.settle()
        else ov.show = want
    }
    Timer { id: lost; interval: 4000; onTriggered: ov.swipeEnd(true) }

    // Data
    property bool pendingSelect: false
    Process {
        id: fetch
        command: ["sh", "-c", "hyprctl -j monitors; echo; echo @@OV@@; hyprctl -j clients"]
        stdout: StdioCollector { onStreamFinished: ov.load(text) }
    }
    Timer { id: refetch; interval: 60; onTriggered: if (ov.show) fetch.running = true }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (!ov.show) return
            const n = ev.name
            if (n === "openwindow" || n === "closewindow" || n === "movewindowv2" || n === "movewindow"
                || n === "changefloatingmode" || n === "fullscreen" || n === "workspacev2" || n === "activespecial"
                || n === "focusedmon" || n === "windowtitlev2") refetch.restart()
        }
    }

    function load(text) {
        const parts = text.split("@@OV@@")
        let ms = [], cs = []
        try { ms = JSON.parse(parts[0]) } catch (e) { ms = [] }
        try { cs = JSON.parse(parts[1]) } catch (e) { cs = [] }
        const byId = {}
        let foc = null
        for (let i = 0; i < ms.length; i++) {
            const m = ms[i]
            const rot = (m.transform % 2) === 1
            const r = m.reserved || [0, 0, 0, 0]
            m.lw = (rot ? m.height : m.width) / (m.scale || 1)
            m.lh = (rot ? m.width : m.height) / (m.scale || 1)
            m.uw = Math.max(1, m.lw - r[0] - r[2])
            m.uh = Math.max(1, m.lh - r[1] - r[3])
            m.ux = m.x + r[0]
            m.uy = m.y + r[1]
            byId[m.id] = m
            if (m.focused) foc = m
        }
        if (!foc && ms.length > 0) foc = ms[0]
        const list = []
        for (let i = 0; i < cs.length; i++) {
            const c = cs[i]
            if (!c.mapped || !c.workspace) continue
            const wn = String(c.workspace.name)
            let key = ""
            if (wn.indexOf("special:") === 0) key = wn
            else if (c.workspace.id >= 1 && c.workspace.id <= 10) key = String(c.workspace.id)
            else continue
            const m = byId[c.monitor] || foc
            if (!m) continue
            const de = c.class ? DesktopEntries.heuristicLookup(c.class) : null
            list.push({
                address: c.address,
                key: key,
                title: c.title || c.class || "",
                class: c.class || c.initialClass || "",
                label: de ? de.name : (c.class || ""),
                icon: (de && de.icon) ? String(de.icon) : String(c.class || "").toLowerCase(),
                floating: !!c.floating,
                fullscreen: (c.fullscreen || 0) > 0,
                pinned: !!c.pinned,
                focusHistoryID: c.focusHistoryID,
                at: c.at, size: c.size,
                fx: ov.clamp((c.at[0] - m.ux) / m.uw, 0, 1),
                fy: ov.clamp((c.at[1] - m.uy) / m.uh, 0, 1),
                fw: ov.clamp(c.size[0] / m.uw, 0.02, 1),
                fh: ov.clamp(c.size[1] / m.uh, 0.02, 1)
            })
        }
        for (const key in ov.reels) {
            const col = list.filter(w => w.key === key && !w.floating && !w.fullscreen)
            const left = Math.min(...col.map(w => w.at[0]))
            const side = col.filter(w => w.at[0] > left)
            const m = foc
            if (side.length < 2 || !m) continue
            const top = Math.min(...side.map(w => w.at[1])), end = Math.max(...side.map(w => w.at[1] + w.size[1]))
            const k = Math.min(1, m.uh * 0.98 / (end - top))
            for (const w of side) {
                w.fx += w.fw * (1 - k) / 2
                w.fw *= k
                w.fy = (w.at[1] - top) * k / m.uh + 0.01
                w.fh = w.size[1] * k / m.uh
            }
        }
        ov.mons = byId
        ov.mon = foc
        ov.wins = list
        if (ov.selWin && !ov.winBy(ov.selWin)) ov.selWin = ""
        if (!ov.ready) {
            ov.ready = true
            if (ov.opening) { ov.opening = false; ov.show = true }
        }
        if (ov.pendingSelect) {
            ov.pendingSelect = false
            const o = ov.order
            const pick = o.length > 1 ? o[1] : (o.length > 0 ? o[0] : null)
            if (pick) { ov.selWin = pick.address; ov.selWs = pick.key }
            else { ov.selWin = ""; ov.selWs = ov.activeSpecial !== "" ? ov.activeSpecial : (ov.activeWs || "1") }
        }
    }

    function toplevelFor(addr, all) {
        const a = String(addr).replace(/^0x/, "")
        for (let i = 0; i < all.length; i++) if (String(all[i].address).replace(/^0x/, "") === a) return all[i].wayland
        return null
    }

    function iconSrc(ic) {
        if (!ic) return ""
        if (ic.charAt(0) === "/") return "file://" + ic
        return Quickshell.iconPath(ic, true)
    }

    // Actions
    function dsp(lua, classic) {
        if (Hyprland.usingLua) Hyprland.dispatch(lua)
        else Hyprland.dispatch(classic)
    }
    Timer {
        id: after
        interval: 150
        property var job: null
        onTriggered: { if (job) job(); job = null }
    }
    function later(f) { after.job = f; after.restart() }

    function goWindow(w) {
        if (!w) return
        const a = w.address
        ov.show = false
        ov.later(() => ov.dsp("hl.dsp.focus({ window = 'address:" + a + "' })", "focuswindow address:" + a))
    }
    function goWs(key) {
        ov.show = false
        if (key.indexOf("special:") === 0) {
            const n = key.slice(8)
            if (ov.activeSpecial === key) return
            ov.later(() => ov.dsp("hl.dsp.workspace.toggle_special('" + n + "')", "togglespecialworkspace " + n))
        } else {
            const close = ov.activeSpecial !== "" ? ov.activeSpecial.slice(8) : ""
            ov.later(() => {
                if (close !== "") ov.dsp("hl.dsp.workspace.toggle_special('" + close + "')", "togglespecialworkspace " + close)
                ov.dsp("hl.dsp.focus({ workspace = " + key + " })", "workspace " + key)
            })
        }
    }
    function closeWin(w) {
        if (!w) return
        ov.dsp("hl.dsp.window.close({ window = 'address:" + w.address + "' })", "closewindow address:" + w.address)
        if (ov.selWin === w.address) ov.step(1)
        refetch.restart()
    }
    function moveWin(w, key) {
        if (!w || !key || key === w.key) return
        const a = w.address
        ov.dsp("hl.dsp.window.move({ workspace = '" + key + "', follow = false, window = 'address:" + a + "' })",
               "movetoworkspacesilent " + key + ", address:" + a)
        if (w.floating && Hyprland.usingLua) {
            refloat.addr = a
            refloat.px = Math.round(w.at[0]); refloat.py = Math.round(w.at[1])
            refloat.n = 0
            refloat.restart()
        }
        ov.selWs = key
        refetch.restart()
    }
    Timer {
        id: refloat
        interval: 250
        repeat: true
        property string addr: ""
        property int px: 0
        property int py: 0
        property int n: 0
        onTriggered: {
            const w = ov.winBy(addr)
            if (n > 0 && w && w.floating) {
                Hyprland.dispatch("hl.dsp.window.move({ x = " + px + ", y = " + py + ", window = 'address:" + addr + "' })")
                stop(); return
            }
            if (n++ > 6) { stop(); return }
            Hyprland.dispatch("hl.dsp.window.float({ action = 'set', window = 'address:" + addr + "' })")
            fetch.running = true
        }
    }

    // Selection
    function step(d) {
        const o = ov.order
        if (o.length === 0) return
        let i = -1
        for (let k = 0; k < o.length; k++) if (o[k].address === ov.selWin) { i = k; break }
        i = i < 0 ? (d > 0 ? 0 : o.length - 1) : ((i + d) % o.length + o.length) % o.length
        ov.selWin = o[i].address
        ov.selWs = o[i].key
        ov.keyNav = true
    }
    function rowsOfKeys() {
        const r = []
        for (let i = 0; i < ov.normalKeys.length; i += ov.cols) r.push(ov.normalKeys.slice(i, i + ov.cols))
        r.push(ov.specialKeys)
        return r
    }
    function moveWs(dx, dy) {
        const rows = ov.rowsOfKeys()
        let ri = 0, ci = 0
        for (let a = 0; a < rows.length; a++) { const c = rows[a].indexOf(ov.selWs); if (c >= 0) { ri = a; ci = c; break } }
        ri = ov.clamp(ri + dy, 0, rows.length - 1)
        ci = ov.clamp(ci + dx, 0, rows[ri].length - 1)
        return rows[ri][ci]
    }
    function arrow(dx, dy, carry) {
        const k = ov.moveWs(dx, dy)
        ov.keyNav = true
        if (carry) { if (ov.selObj) ov.moveWin(ov.selObj, k); return }
        ov.selWs = k
        const there = ov.order.filter(w => w.key === k)
        ov.selWin = there.length > 0 ? there[0].address : ""
    }

    function onKey(e) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const shift = (e.modifiers & Qt.ShiftModifier) !== 0
        const alt = (e.modifiers & Qt.AltModifier) !== 0
        e.accepted = true
        if (k === Qt.Key_Escape) { if (ov.query !== "") ov.query = ""; else ov.close(); return }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (ov.selObj) ov.goWindow(ov.selObj); else ov.goWs(ov.selWs); return }
        if (k === Qt.Key_Tab) { ov.step(1); return }
        if (k === Qt.Key_Backtab) { ov.step(-1); return }
        if (k === Qt.Key_Left) { ov.arrow(-1, 0, shift); return }
        if (k === Qt.Key_Right) { ov.arrow(1, 0, shift); return }
        if (k === Qt.Key_Up) { ov.arrow(0, -1, shift); return }
        if (k === Qt.Key_Down) { ov.arrow(0, 1, shift); return }
        if (k === Qt.Key_Delete) { ov.closeWin(ov.selObj); return }
        if (k === Qt.Key_Backspace) { ov.query = ctrl ? "" : ov.query.slice(0, -1); return }
        if (ctrl && k === Qt.Key_U) { ov.query = ""; return }
        if (ov.query === "" && !ctrl && !alt && k >= Qt.Key_0 && k <= Qt.Key_9) {
            ov.goWs(k === Qt.Key_0 ? "10" : String(k - Qt.Key_0)); return
        }
        if (!ctrl && !alt && e.text.length > 0 && e.text.charCodeAt(0) > 32 && e.text.charCodeAt(0) !== 127) {
            ov.query += e.text
            return
        }
        if (k === Qt.Key_Space && ov.query !== "") { ov.query += " "; return }
        e.accepted = false
    }
    onQueryChanged: {
        const o = ov.order
        const cur = ov.selObj
        if (o.length > 0 && (!cur || !ov.matches(cur))) { ov.selWin = o[0].address; ov.selWs = o[0].key }
    }

    IpcHandler {
        target: "overview"
        function toggle(): void { ov.toggle() }
        function open(): void { ov.open() }
        function close(): void { ov.close() }
    }

    // Window
    PanelWindow {
        id: win
        screen: {
            const n = ov.mon ? ov.mon.name : ""
            const s = Quickshell.screens
            for (let i = 0; i < s.length; i++) if (s[i].name === n) return s[i]
            return s.length > 0 ? s[0] : null
        }
        visible: ov.peek || stage.opacity > 0.01
        color: "transparent"
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "overview"
        WlrLayershell.keyboardFocus: ov.show ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Region { id: clickThrough }
        mask: ov.show ? null : clickThrough

        Item {
            id: stage
            anchors.fill: parent
            opacity: Math.min(1, ov.reveal)
            scale: Motion.fromScale + (1 - Motion.fromScale) * ov.reveal

            focus: true
            Keys.onPressed: e => ov.onKey(e)
            Connections {
                target: ov
                function onShowChanged() { if (ov.show) stage.forceActiveFocus() }
            }

            // Layout
            readonly property real aspect: ov.mon ? ov.mon.uh / ov.mon.uw : 9 / 16
            readonly property int rows: Math.ceil(ov.normalKeys.length / ov.cols)
            readonly property real gap: 26
            readonly property real rowGap: 46
            readonly property real headH: 64
            readonly property real hintH: 46
            readonly property real fixedH: 36 + headH + 34 + rows * rowGap + rowGap + 8 + hintH
            readonly property real tileW: Math.floor(Math.min(
                (width * 0.86 - (ov.cols - 1) * gap) / ov.cols,
                (height - fixedH) / (rows + ov.specialScale) / aspect))
            readonly property real tileH: Math.round(tileW * aspect)
            readonly property real sW: Math.round(tileW * ov.specialScale)
            readonly property real sH: Math.round(tileH * ov.specialScale)
            readonly property real gridW: ov.cols * tileW + (ov.cols - 1) * gap
            readonly property real gridX: Math.round((width - gridW) / 2)
            readonly property real contentH: fixedH - 36 - hintH + rows * tileH + sH
            readonly property real topY: Math.max(24, Math.round((height - contentH - hintH) / 2))
            readonly property real headY: topY
            readonly property real headW: Math.min(520, gridW)
            readonly property real headX: Math.round((width - headW) / 2)
            readonly property real spineX: gridX - 28
            function rowTop(r) { return headY + headH + 34 + rowGap + r * (tileH + rowGap) }
            readonly property real sTop: rowTop(rows) + 8
            readonly property real lastBus: sTop - 18

            function tileRect(key) {
                const ni = ov.normalKeys.indexOf(key)
                if (ni >= 0) {
                    const r = Math.floor(ni / ov.cols), c = ni % ov.cols
                    return { x: gridX + c * (tileW + gap), y: rowTop(r), w: tileW, h: tileH }
                }
                const si = ov.specialKeys.indexOf(key)
                if (si >= 0) return { x: gridX + si * (sW + gap), y: sTop, w: sW, h: sH }
                return null
            }
            function tileAt(px, py) {
                const all = ov.normalKeys.concat(ov.specialKeys)
                for (let i = 0; i < all.length; i++) {
                    const t = tileRect(all[i])
                    if (px >= t.x && px < t.x + t.w && py >= t.y && py < t.y + t.h) return all[i]
                }
                return ""
            }
            readonly property var selRect: tileRect(ov.selWs) || ({ x: 0, y: 0, w: 0, h: 0 })

            property real lastMx: -1
            property real lastMy: -1
            HoverHandler {
                id: hover
                onPointChanged: {
                    const p = point.position
                    if (Math.abs(p.x - stage.lastMx) + Math.abs(p.y - stage.lastMy) > 3 && stage.lastMx >= 0) ov.keyNav = false
                    stage.lastMx = p.x
                    stage.lastMy = p.y
                    stage.hoverKey = stage.tileAt(p.x, p.y)
                }
                onHoveredChanged: if (!hovered) stage.hoverKey = ""
            }
            property string hoverKey: ""
            property var tileItems: ({})
            property var winItems: ({})
            property int regRev: 0
            function reg(map, key, item) { map[key] = item; regRev++ }
            function unreg(map, key, item) { if (map[key] === item) { delete map[key]; regRev++ } }
            onVisibleChanged: { lastMx = -1; lastMy = -1 }
            property real px: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.x - width / 2) / (width / 2))) : 0
            property real py: hover.hovered ? Math.max(-1, Math.min(1, (hover.point.position.y - height / 2) / (height / 2))) : 0
            Behavior on px { SmoothedAnimation { velocity: 6 } }
            Behavior on py { SmoothedAnimation { velocity: 6 } }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                scale: 1 / stage.scale
                color: ov.gaming ? ov.gamingDim : Theme.scrim(ov.dimAmount)
                Behavior on color { ColorAnimation { duration: 250 } }
            }

            MouseArea { anchors.fill: parent; onClicked: ov.close() }
            WheelHandler {
                property real acc: 0
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => {
                    acc += e.angleDelta.y !== 0 ? e.angleDelta.y : e.pixelDelta.y * 3
                    while (Math.abs(acc) >= 120) { ov.step(acc > 0 ? -1 : 1); acc += acc > 0 ? -120 : 120 }
                }
            }

            GuideGrid {
                id: guide
                anchors.fill: parent
                shown: ov.peek && ov.ready
                cx: stage.width / 2
                cy: stage.headY + stage.headH / 2
                px: stage.px
                py: stage.py
                boxShown: true
                boxX: sbx.v
                boxY: sby.v
                boxW: sbw.v
                boxH: sbh.v
            }
            Item { id: sbx; visible: false; property real v: stage.selRect.x; Behavior on v { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
            Item { id: sby; visible: false; property real v: stage.selRect.y; Behavior on v { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
            Item { id: sbw; visible: false; property real v: stage.selRect.w; Behavior on v { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }
            Item { id: sbh; visible: false; property real v: stage.selRect.h; Behavior on v { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } } }

            FocusFrame {
                id: ff
                z: 50
                active: ov.peek
                keyNav: ov.keyNav
                cursorX: hover.point.position.x
                cursorY: hover.point.position.y
                hoverTarget: { stage.regRev; return stage.tileItems[stage.hoverKey] || null }
                selTarget: { stage.regRev; return (ov.selWin !== "" && stage.winItems[ov.selWin]) || stage.tileItems[ov.selWs] || null }
            }

            readonly property bool live: ov.peek && ov.ready

            // Header
            Box {
                id: head
                x: stage.headX
                y: stage.headY
                width: stage.headW
                height: stage.headH
                shown: stage.live
                slideY: -20
                focused: ov.query !== ""
                MouseArea { anchors.fill: parent }

                Text { textFormat: Text.PlainText
                    x: 18; y: 12
                    text: ov.query !== "" ? "FILTER" : "OVERVIEW"
                    color: Theme.c("#80ffffff")
                    font.family: ov.uiFont; font.pixelSize: 10; font.letterSpacing: 2
                }
                Text { textFormat: Text.PlainText
                    id: headLine
                    x: 18; y: 28
                    width: parent.width - 36 - countText.implicitWidth - 12
                    elide: Text.ElideRight
                    readonly property var w: ov.keyNav ? ov.selObj : (ov.hoverObj || ov.selObj)
                    text: ov.query !== "" ? ov.query
                        : (w ? w.label + "  ·  " + w.title : "Workspace " + ov.wsLabel(ov.selWs))
                    color: Theme.c("white")
                    font.family: ov.uiFont; font.pixelSize: 15; font.weight: Font.Medium
                }
                Rectangle {
                    visible: ov.query !== "" && blink.on
                    x: 18 + Math.min(headLine.implicitWidth, headLine.width) + 3
                    y: 30; width: 2; height: 18; color: Theme.c("white")
                    Timer { id: blink; property bool on: true; interval: 530; repeat: true; running: ov.show && ov.query !== ""; onTriggered: on = !on }
                }
                Text { textFormat: Text.PlainText
                    id: countText
                    anchors.right: parent.right; anchors.rightMargin: 18
                    y: 12
                    text: (ov.query !== "" ? ov.order.length + " / " : "") + ov.wins.length + (ov.wins.length === 1 ? " WINDOW" : " WINDOWS")
                    color: Theme.c("#80ffffff")
                    font.family: ov.uiFont; font.pixelSize: 10; font.letterSpacing: 2
                }
                Text { textFormat: Text.PlainText
                    anchors.right: parent.right; anchors.rightMargin: 18
                    y: 30
                    text: "WS " + ov.wsLabel(ov.selWs)
                    color: Theme.c("#b3ffffff")
                    font.family: ov.uiFont; font.pixelSize: 12; font.letterSpacing: 1.5
                }
            }

            // Lines
            Line { x: stage.spineX; y: stage.headY + stage.headH / 2 - 1; width: stage.headX - stage.spineX; height: 2; fromEnd: true; shown: stage.live; delay: 60 }
            Line { x: stage.spineX; y: stage.headY + stage.headH / 2 - 1; width: 2; height: stage.lastBus - y + 2; shown: stage.live; delay: 140 }

            Text { textFormat: Text.PlainText
                x: stage.spineX + 12; y: stage.rowTop(0) - 18 - 18
                text: "WORKSPACES"; color: Theme.c("#66ffffff")
                font.family: ov.uiFont; font.pixelSize: 10; font.letterSpacing: 2
                opacity: stage.live ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
            Text { textFormat: Text.PlainText
                x: stage.spineX + 12; y: stage.lastBus - 18
                text: "SPECIAL"; color: Theme.c("#66ffffff")
                font.family: ov.uiFont; font.pixelSize: 10; font.letterSpacing: 2
                opacity: stage.live ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }

            Repeater {
                model: stage.rows + 1
                Line {
                    required property int index
                    readonly property bool sp: index === stage.rows
                    readonly property int n: sp ? ov.specialKeys.length : Math.min(ov.cols, ov.normalKeys.length - index * ov.cols)
                    readonly property real lastCx: sp ? stage.gridX + (n - 1) * (stage.sW + stage.gap) + stage.sW / 2
                                                      : stage.gridX + (n - 1) * (stage.tileW + stage.gap) + stage.tileW / 2
                    x: stage.spineX
                    y: (sp ? stage.lastBus : stage.rowTop(index) - 18) - 1
                    width: lastCx - stage.spineX + 1
                    height: 2
                    shown: stage.live
                    delay: 220 + index * 90
                }
            }

            // Workspace tiles
            Repeater {
                model: ScriptModel { values: ov.normalKeys.concat(ov.specialKeys) }
                Item {
                    id: tile
                    required property string modelData
                    required property int index
                    readonly property bool sp: modelData.indexOf("special:") === 0
                    readonly property var r: stage.tileRect(modelData) || ({ x: 0, y: 0, w: 0, h: 0 })
                    readonly property int row: sp ? stage.rows : Math.floor(index / ov.cols)
                    readonly property int col: sp ? index - ov.normalKeys.length : index % ov.cols
                    readonly property int stagger: 300 + row * 90 + col * 35
                    readonly property bool isActive: sp ? ov.activeSpecial === modelData : (ov.activeWs === modelData && ov.activeSpecial === "")
                    readonly property bool isSel: ov.selWs === modelData
                    readonly property int count: ov.wins.filter(w => w.key === modelData).length
                    x: r.x; y: r.y; width: r.w; height: r.h

                    Line { x: tile.width / 2 - 1; y: -18; width: 2; height: 18; shown: stage.live; delay: tile.stagger }

                    Box {
                        id: tb
                        anchors.fill: parent
                        shown: stage.live
                        slideY: -14
                        delay: tile.stagger + 40
                        focused: tile.isSel
                        color: ov.dropKey === tile.modelData ? Theme.c("#1affffff") : Theme.c("#000000")
                        border.color: (tile.isSel || stage.hoverKey === tile.modelData) ? Theme.c("#ffffff") : (tile.isActive ? Theme.c("#b3ffffff") : Theme.c("#66ffffff"))
                        Component.onCompleted: stage.reg(stage.tileItems, tile.modelData, tb)
                        Component.onDestruction: stage.unreg(stage.tileItems, tile.modelData, tb)

                        MouseArea {
                            anchors.fill: parent
                            acceptedButtons: Qt.LeftButton
                            onClicked: ov.goWs(tile.modelData)
                        }
                        Text { textFormat: Text.PlainText
                            visible: tile.count === 0
                            anchors.centerIn: parent
                            text: ov.wsLabel(tile.modelData)
                            color: Theme.c("#26ffffff")
                            font.family: ov.uiFont; font.pixelSize: Math.round(tile.height * 0.28); font.weight: Font.Light
                        }
                    }
                    Row {
                        x: 0; y: -16
                        spacing: 6
                        opacity: tb.opacity
                        Rectangle {
                            visible: tile.isActive
                            width: 8; height: 8; y: 2; color: Theme.c("white"); antialiasing: false
                        }
                        Text { textFormat: Text.PlainText
                            text: ov.wsLabel(tile.modelData) + (tile.count > 0 ? "  ·  " + tile.count : "")
                            color: tile.isSel ? Theme.c("#ffffff") : Theme.c("#80ffffff")
                            font.family: ov.uiFont; font.pixelSize: 10; font.letterSpacing: 1.5
                        }
                    }
                }
            }

            // Windows
            Repeater {
                model: ScriptModel { values: ov.wins; objectProp: "address" }
                Item {
                    id: wv
                    required property var modelData
                    readonly property var w: ov.winBy(modelData.address) || modelData
                    readonly property var t: stage.tileRect(w.key) || ({ x: 0, y: 0, w: 0, h: 0 })
                    readonly property bool isSel: ov.selWin === w.address
                    readonly property bool dim: !ov.matches(w)
                    readonly property var tl: ov.toplevelFor(w.address, Hyprland.toplevels.values)
                    readonly property int stagger: 380 + (w.key.indexOf("special:") === 0 ? stage.rows : Math.floor((parseInt(w.key) - 1) / ov.cols)) * 90
                    property bool dragging: false
                    property bool moved: false

                    readonly property real restX: Math.round(t.x + w.fx * t.w)
                    readonly property real restY: Math.round(t.y + w.fy * t.h)
                    x: restX
                    y: restY
                    Behavior on x { enabled: !wv.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on y { enabled: !wv.dragging; NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                    width: Math.max(10, Math.round(Math.min(w.fw, 1 - w.fx) * t.w))
                    height: Math.max(8, Math.round(Math.min(w.fh, 1 - w.fy) * t.h))
                    z: dragging ? 40 : (w.fullscreen ? 30 : (w.pinned ? 25 : (w.floating ? 20 : 10))) + (1 - Math.min(w.focusHistoryID, 99) / 100)

                    property real p: stage.live ? 1 : 0
                    Behavior on p { SequentialAnimation { PauseAnimation { duration: stage.live ? wv.stagger : 0 } NumberAnimation { duration: 240; easing.type: Easing.OutCubic } } }
                    opacity: Math.min(1, p * 1.4) * (dim ? 0.18 : 1)
                    visible: p > 0.01
                    scale: dragging ? 1.04 : 1
                    Behavior on scale { NumberAnimation { duration: 120 } }
                    Behavior on opacity { NumberAnimation { duration: 120 } }

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.c("#0d0d0d")
                        clip: true
                        ScreencopyView {
                            id: shot
                            anchors.fill: parent
                            captureSource: (ov.peek && wv.tl) ? wv.tl : null
                            live: ov.livePreviews
                        }
                    }
                    Rectangle {
                        readonly property bool big: !shot.hasContent
                        readonly property real s: big ? ov.clamp(Math.min(wv.width, wv.height) * 0.38, 12, 52) : ov.clamp(Math.min(wv.width, wv.height) * 0.22, 12, 22)
                        width: s + (big ? 0 : 8); height: width
                        x: big ? (wv.width - width) / 2 : 4
                        y: big ? (wv.height - height) / 2 : wv.height - height - 4
                        color: big ? "transparent" : Theme.c("#000000")
                        border.width: big ? 0 : 1
                        border.color: Theme.c("#66ffffff")
                        visible: wv.width > 22 && wv.height > 18
                        Image {
                            id: ic
                            anchors.centerIn: parent
                            width: parent.s; height: width
                            source: ov.iconSrc(wv.w.icon)
                            sourceSize: Qt.size(64, 64)
                            smooth: true
                            asynchronous: true
                            IconDot { anchors.fill: parent; visible: ic.status === Image.Null || ic.status === Image.Error }
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        color: "transparent"
                        border.width: wv.isSel || ma.containsMouse ? 2 : 1
                        border.color: wv.isSel || ma.containsMouse ? Theme.c("#ffffff") : Theme.c("#80ffffff")
                        antialiasing: false
                    }
                    Component.onCompleted: stage.reg(stage.winItems, modelData.address, wv)
                    Component.onDestruction: stage.unreg(stage.winItems, modelData.address, wv)

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                        drag.target: wv
                        drag.threshold: 6
                        onEntered: ov.hoverWin = wv.w.address
                        onExited: if (ov.hoverWin === wv.w.address) ov.hoverWin = ""
                        onPressed: m => { wv.moved = false; if (m.button === Qt.LeftButton) wv.dragging = true }
                        onPositionChanged: {
                            if (!drag.active) return
                            wv.moved = true
                            ov.dropKey = stage.tileAt(wv.x + wv.width / 2, wv.y + wv.height / 2)
                        }
                        onReleased: m => {
                            if (m.button !== Qt.LeftButton) return
                            wv.dragging = false
                            const k = ov.dropKey
                            ov.dropKey = ""
                            if (wv.moved && k !== "" && k !== wv.w.key) ov.moveWin(wv.w, k)
                            wv.x = Qt.binding(() => wv.restX)
                            wv.y = Qt.binding(() => wv.restY)
                        }
                        onClicked: m => {
                            if (wv.moved) return
                            if (m.button === Qt.MiddleButton) ov.closeWin(wv.w)
                            else ov.goWindow(wv.w)
                        }
                    }
                }
            }

            // Keys hint
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter
                y: stage.sTop + stage.sH + 26
                text: "Type filter    Tab window    Arrows workspace    Shift+Arrows move window    Enter go    Del close    Drag move    Esc back"
                color: Theme.c("#66ffffff")
                font.family: ov.uiFont
                font.pixelSize: 11
                font.letterSpacing: 1
                opacity: stage.live ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }
            }
        }
    }
}
