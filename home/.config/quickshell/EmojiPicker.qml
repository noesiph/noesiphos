import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: pick

    // Settings
    property string script: Quickshell.shellPath("emoji.sh")
    property bool blocked: false
    property string follow: Settings.o.emojiFollow
    property int cols: 9
    property int rowsShown: 6
    property int cell: 48
    property int emojiPx: 26
    property string emojiFont: "Noto Color Emoji"
    property string uiFont: "IBM Plex Sans"
    property int typeDelayMs: 80
    property color tint: Theme.c("#ffffff")
    property string startOn: Settings.o.emojiStart

    // State
    property bool show: false
    property string editing: ""
    readonly property bool busy: show || editing !== ""
    readonly property bool stick: show && editing === "" && tabs[tab] !== undefined && tabs[tab].id === "stickers"
    property real gx: 0
    property real gy: 0
    property bool loading: false
    property bool loaded: false
    property string err: ""

    property var all: []
    property var byEmoji: ({})
    property var groups: []
    property var recents: []
    property var pinned: []
    property var pinnedSet: ({})
    property var tabs: []
    property int tab: 0
    property string query: ""
    property var rows: []
    property int sel: 0
    property int vi: 0
    property real mx: -9999
    property real my: -9999

    readonly property var cur: (rows.length > 0 && sel < rows.length) ? rows[sel] : null
    readonly property var vlist: cur ? [{ e: cur.e, n: cur.n }].concat(cur.v) : []
    readonly property var glyphOf: ({
        "Smileys & Emotion": "😀", "People & Body": "👋", "Animals & Nature": "🐻", "Food & Drink": "🍔",
        "Travel & Places": "✈️", "Activities": "⚽", "Objects": "💡", "Symbols": "❤️", "Flags": "🏁"
    })

    function clamp(v, lo, hi) { return Math.max(lo, Math.min(hi, v)) }

    // Open / close
    function open() {
        if (pick.show || pick.blocked) return
        if (pick.follow === "window") winProc.running = true
        else curProc.running = true
    }

    function close() { pick.show = false }

    function begin() {
        pick.query = ""
        pick.tab = 0
        pick.sel = 0
        pick.vi = 0
        pick.mx = -9999
        pick.my = -9999
        if (!pick.loaded && !pick.loading) {
            pick.loading = true
            pick.err = ""
            listProc.running = true
        }
        recentProc.running = true
        pinnedProc.running = true
        pick.moved = false
        pick.wantTab = pick.gotoStickers ? "stickers" : ""
        pick.gotoStickers = false
        if (pick.loaded) pick.buildTabs()
        pick.refilter()
        pick.show = true
    }

    function choose(e) {
        if (!e) return
        pick.show = false
        if (pick.editing !== "") { if (editor.item) editor.item.insert(e); return }
        typeTimer.pending = e
        typeTimer.restart()
    }

    // Stickers
    function editSticker(f) { pick.show = false; pick.editing = f }
    function sendSticker(f) {
        pick.show = false
        stickTimer.pending = f
        stickTimer.restart()
    }
    function backTo() { pick.gotoStickers = true; pick.open() }
    property bool gotoStickers: false
    property string wantTab: ""
    property bool moved: false
    Process { id: stickProc }
    Timer {
        id: stickTimer
        property string pending: ""
        interval: pick.typeDelayMs
        onTriggered: { stickProc.command = [Quickshell.shellPath("stickers.sh"), "send", pending]; stickProc.running = true }
    }
    LazyLoader {
        id: editor
        active: pick.editing !== ""
        component: StickerEditor { host: pick; file: pick.editing }
    }

    // Data
    function parse(text) {
        var lines = text.split("\n")
        var base = [], vars = [], byName = {}, byE = {}, groups = [], seen = {}
        for (var i = 0; i < lines.length; i++) {
            var f = lines[i].split("\t")
            if (f.length < 5) continue
            var kind = f[0], g = f[1], e = f[2], n = f[3], b = f[4], kw = f.length > 5 ? f[5] : ""
            if (kind === "E") {
                var o = { e: e, n: n, g: g, v: [], hay: (n + " " + g + " " + kw).toLowerCase() }
                base.push(o)
                byName[n] = o
                byE[e] = o
                if (!seen[g]) { seen[g] = true; groups.push({ name: g, glyph: pick.glyphOf[g] || e }) }
            } else {
                vars.push(f)
            }
        }
        for (var j = 0; j < vars.length; j++) {
            var v = vars[j]
            var owner = byName[v[4]]
            if (!owner) continue
            owner.v.push({ e: v[2], n: v[3] })
            byE[v[2]] = { e: v[2], n: v[3], g: v[1], v: [], hay: "" }
        }
        pick.all = base
        pick.byEmoji = byE
        pick.groups = groups
        pick.loaded = base.length > 0
        pick.buildTabs()
        pick.refilter()
    }

    function buildTabs() {
        var curId = pick.tabs[pick.tab] ? pick.tabs[pick.tab].id : ""
        var t = []
        var fav = pick.pinned.length > 0 ? { id: "pinned", glyph: "⭐" } : null
        var rec = pick.recents.length > 0 ? { id: "recent", glyph: "🕘" } : null
        var stk = pick.editing === "" ? { id: "stickers", glyph: "🖼️" } : null
        if (stk && pick.startOn === "stickers") t.push(stk)
        if (pick.startOn === "recent") { if (rec) t.push(rec); if (fav) t.push(fav) }
        else { if (fav) t.push(fav); if (rec) t.push(rec) }
        for (var i = 0; i < pick.groups.length; i++) t.push({ id: pick.groups[i].name, glyph: pick.groups[i].glyph })
        if (stk && pick.startOn !== "stickers") t.push(stk)
        var idx = 0
        if (pick.wantTab !== "") curId = pick.wantTab
        else if (!pick.moved) curId = ""
        for (var j = 0; j < t.length; j++) if (t[j].id === curId) idx = j
        pick.tabs = t
        if (pick.tab !== idx) pick.tab = idx
    }

    function refilter() {
        var q = pick.query.trim().toLowerCase()
        var out = []
        if (pick.tabs[pick.tab] && pick.tabs[pick.tab].id === "stickers") { pick.rows = []; return }
        if (q === "") {
            var t = pick.tabs[pick.tab]
            if (t && (t.id === "recent" || t.id === "pinned")) {
                var src = t.id === "recent" ? pick.recents : pick.pinned
                for (var i = 0; i < src.length; i++) {
                    var o = pick.byEmoji[src[i]]
                    out.push(o ? o : { e: src[i], n: "", g: "", v: [], hay: "" })
                }
            } else if (t) {
                for (var j = 0; j < pick.all.length; j++) if (pick.all[j].g === t.id) out.push(pick.all[j])
            }
        } else {
            var words = q.split(/\s+/)
            var first = [], rest = []
            for (var k = 0; k < pick.all.length; k++) {
                var h = pick.all[k].hay
                var ok = true
                for (var w = 0; w < words.length; w++) if (h.indexOf(words[w]) < 0) { ok = false; break }
                if (!ok) continue
                if (pick.all[k].n.toLowerCase().indexOf(q) === 0) first.push(pick.all[k])
                else rest.push(pick.all[k])
            }
            out = first.concat(rest)
        }
        pick.rows = out
        pick.sel = 0
        pick.vi = 0
    }

    onQueryChanged: refilter()
    onTabChanged: refilter()
    onSelChanged: pick.vi = 0

    // Navigation
    function move(d) {
        if (pick.rows.length === 0) return
        pick.sel = pick.clamp(pick.sel + d, 0, pick.rows.length - 1)
    }

    function moveVar(d) {
        if (pick.vlist.length < 2) return
        pick.vi = pick.clamp(pick.vi + d, 0, pick.vlist.length - 1)
    }

    function cycleTab(d) {
        if ((pick.query.trim() !== "" && !pick.stick) || pick.tabs.length === 0) return
        pick.moved = true; pick.wantTab = ""
        pick.tab = (pick.tab + d + pick.tabs.length) % pick.tabs.length
    }

    function togglePin(e) {
        if (!e) return
        var on = !pick.pinnedSet[e]
        var p = pick.pinned.filter(x => x !== e)
        if (on) p.push(e)
        pick.setPinned(p)
        pinProc.command = ["bash", pick.script, on ? "pin" : "unpin", e]
        pinProc.running = true
    }

    function togglePinCurrent() {
        if (pick.vlist.length === 0) return
        pick.togglePin(pick.vlist[pick.clamp(pick.vi, 0, pick.vlist.length - 1)].e)
    }

    function setPinned(p) {
        var set = {}
        for (var i = 0; i < p.length; i++) set[p[i]] = true
        pick.pinned = p
        pick.pinnedSet = set
        if (!pick.loaded) return
        var keepSel = pick.sel
        pick.buildTabs()
        pick.refilter()
        pick.sel = pick.clamp(keepSel, 0, Math.max(0, pick.rows.length - 1))
    }

    function chooseCurrent() {
        if (pick.vlist.length === 0) return
        pick.choose(pick.vlist[pick.clamp(pick.vi, 0, pick.vlist.length - 1)].e)
    }

    IpcHandler {
        target: "emoji"
        function toggle(): void { if (pick.show) pick.close(); else pick.open() }
        function open(): void { pick.open() }
        function stickers(): void { if (pick.show) pick.close(); else { pick.gotoStickers = true; pick.open() } }
        function close(): void { pick.close() }
    }

    // Helpers
    Process {
        id: curProc
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse(text)
                    pick.gx = o.x
                    pick.gy = o.y
                    pick.begin()
                } catch (e) {}
            }
        }
    }
    Process {
        id: winProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    var o = JSON.parse(text)
                    if (o.size && o.size[0] > 0) {
                        pick.gx = o.at[0] + o.size[0] / 2
                        pick.gy = o.at[1] + o.size[1]
                        pick.begin()
                        return
                    }
                } catch (e) {}
                curProc.running = true
            }
        }
    }
    Process {
        id: listProc
        command: ["bash", pick.script, "list"]
        stdout: StdioCollector { onStreamFinished: pick.parse(text) }
        stderr: StdioCollector { onStreamFinished: { if (text.trim() !== "") pick.err = text.trim() } }
        onExited: (code, status) => {
            pick.loading = false
            if (code !== 0 && pick.err === "") pick.err = "emoji.sh failed (exit " + code + ")"
        }
    }
    Process {
        id: recentProc
        command: ["bash", pick.script, "recent"]
        stdout: StdioCollector {
            onStreamFinished: {
                var r = text.split("\n").filter(s => s.length > 0)
                pick.recents = r
                if (pick.loaded) { pick.buildTabs(); pick.refilter() }
            }
        }
    }
    Process {
        id: pinnedProc
        command: ["bash", pick.script, "pinned"]
        stdout: StdioCollector {
            onStreamFinished: pick.setPinned(text.split("\n").filter(s => s.length > 0))
        }
    }
    Process { id: pinProc }
    Process { id: typeProc }
    Timer {
        id: typeTimer
        property string pending: ""
        interval: pick.typeDelayMs
        onTriggered: {
            typeProc.command = ["bash", pick.script, "type", pending]
            typeProc.running = true
        }
    }

    // Window
    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            readonly property bool here: pick.gx >= modelData.x && pick.gx < modelData.x + modelData.width
                                         && pick.gy >= modelData.y && pick.gy < modelData.y + modelData.height
            readonly property real ax: pick.gx - modelData.x
            readonly property real ay: pick.gy - modelData.y

            visible: here && (pick.show || panel.p > 0.01)
            color: "transparent"
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "emoji"
            WlrLayershell.keyboardFocus: (pick.show && win.here) ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            Region { id: clickThrough }
            Region { id: onlyPanel; x: panel.x; y: panel.y; width: panel.width; height: panel.height }
            mask: !pick.show || stickers.pulling ? clickThrough : pick.stick ? onlyPanel : null

            Connections {
                target: pick
                function onShowChanged() {
                    if (pick.show && win.here) {
                        input.text = ""
                        input.forceActiveFocus()
                    }
                }
                function onSelChanged() { grid.positionViewAtIndex(pick.sel, GridView.Contain) }
                function onRowsChanged() { grid.positionViewAtBeginning() }
            }

            Item {
                id: scene
                anchors.fill: parent
                opacity: stickers.pulling ? 0.25 : 1

                MouseArea { anchors.fill: parent; onClicked: pick.close() }

                WheelHandler {
                    property real acc: 0
                    enabled: pick.show
                    acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                    onWheel: e => {
                        const dy = e.angleDelta.y !== 0 ? e.angleDelta.y : e.pixelDelta.y * 3
                        acc += dy
                        while (Math.abs(acc) >= 120) {
                            if (pick.stick) stickers.move(acc > 0 ? -stickers.cols : stickers.cols)
                            else pick.move(acc > 0 ? -pick.cols : pick.cols)
                            acc += acc > 0 ? -120 : 120
                        }
                    }
                }

                Box {
                    id: panel
                    readonly property int pad: 16
                    readonly property int gridW: pick.cols * pick.cell
                    readonly property int gridH: pick.rowsShown * pick.cell
                    width: gridW + 2 * pad
                    height: 12 + 40 + 8 + 36 + 8 + gridH + 8 + 60 + 4
                    shown: pick.show
                    slideY: 14

                    x: pick.clamp(pick.follow === "window" ? win.ax - width / 2 : win.ax - 24, 12, scene.width - width - 12)
                    y: pick.clamp(pick.follow === "window"
                                  ? win.ay - height - 24
                                  : (win.ay + 26 + height > scene.height - 12 ? win.ay - height - 26 : win.ay + 26),
                                  12, scene.height - height - 12)

                    MouseArea { anchors.fill: parent }

                    // Search
                    Rectangle {
                        id: searchBox
                        x: panel.pad; y: 12
                        width: panel.gridW; height: 40
                        color: Theme.c("#000000")
                        border.width: 1
                        border.color: input.text !== "" ? Theme.c("#ffffff") : Theme.c("#66ffffff")

                        Text { textFormat: Text.PlainText
                            anchors.verticalCenter: parent.verticalCenter
                            x: 12
                            text: pick.stick ? "SEARCH STICKERS" : "SEARCH EMOJI"
                            visible: input.text === ""
                            color: Theme.c("#66ffffff")
                            font.family: pick.uiFont
                            font.pixelSize: 12
                            font.letterSpacing: 1.5
                        }
                        TextInput {
                            id: input
                            anchors.fill: parent
                            anchors.leftMargin: 12
                            anchors.rightMargin: 12
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.c("#ffffff")
                            selectionColor: Theme.c("#ffffff")
                            selectedTextColor: Theme.c("#000000")
                            font.family: pick.uiFont
                            font.pixelSize: 16
                            clip: true
                            focus: true
                            cursorDelegate: Rectangle { width: 2; color: Theme.c("#ffffff") }
                            onTextChanged: pick.query = text

                            Keys.onPressed: e => {
                                const shift = (e.modifiers & Qt.ShiftModifier) !== 0
                                const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
                                if (pick.stick && stickers.key(e)) { e.accepted = true; return }
                                switch (e.key) {
                                case Qt.Key_Escape: pick.close(); e.accepted = true; break
                                case Qt.Key_Return:
                                case Qt.Key_Enter: pick.chooseCurrent(); e.accepted = true; break
                                case Qt.Key_Left: if (shift) pick.moveVar(-1); else pick.move(-1); e.accepted = true; break
                                case Qt.Key_Right: if (shift) pick.moveVar(1); else pick.move(1); e.accepted = true; break
                                case Qt.Key_Up: pick.move(-pick.cols); e.accepted = true; break
                                case Qt.Key_Down: pick.move(pick.cols); e.accepted = true; break
                                case Qt.Key_PageUp: pick.move(-pick.cols * pick.rowsShown); e.accepted = true; break
                                case Qt.Key_PageDown: pick.move(pick.cols * pick.rowsShown); e.accepted = true; break
                                case Qt.Key_Tab: pick.cycleTab(1); e.accepted = true; break
                                case Qt.Key_Backtab: pick.cycleTab(-1); e.accepted = true; break
                                case Qt.Key_P: if (ctrl) { pick.togglePinCurrent(); e.accepted = true } break
                                }
                            }
                        }
                    }

                    // Category tabs
                    Row {
                        id: tabRow
                        x: panel.pad; y: 12 + 40 + 8
                        width: panel.gridW; height: 36
                        spacing: 0
                        opacity: pick.query.trim() === "" || pick.stick ? 1 : 0.35
                        Behavior on opacity { NumberAnimation { duration: 140 } }

                        Repeater {
                            model: pick.tabs
                            delegate: Rectangle {
                                id: tabCell
                                required property var modelData
                                required property int index
                                width: tabRow.width / Math.max(1, pick.tabs.length)
                                height: tabRow.height
                                color: Theme.c("#000000")
                                border.width: ((pick.query.trim() === "" || pick.stick) && pick.tab === index) ? 2 : 1
                                border.color: ((pick.query.trim() === "" || pick.stick) && pick.tab === index) ? Theme.c("#ffffff") : Theme.c("#33ffffff")
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: tabCell.modelData.glyph
                                    font.family: pick.emojiFont
                                    font.pixelSize: 18
                                    color: Theme.c("#ffffff")
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    onClicked: { input.text = ""; pick.moved = true; pick.wantTab = ""; pick.tab = tabCell.index }
                                }
                            }
                        }
                    }

                    // Grid
                    StickerTab {
                        id: stickers
                        x: panel.pad; y: 12 + 40 + 8 + 36 + 8
                        width: panel.gridW; height: panel.gridH + 68
                        host: pick
                        live: pick.stick && win.here
                        visible: live || pulling
                        onKeysBack: input.forceActiveFocus()
                    }
                    GridView {
                        id: grid
                        visible: !stickers.visible
                        x: panel.pad; y: 12 + 40 + 8 + 36 + 8
                        width: panel.gridW; height: panel.gridH
                        cellWidth: pick.cell; cellHeight: pick.cell
                        clip: true
                        interactive: false
                        model: pick.rows

                        delegate: Item {
                            id: cellItem
                            required property var modelData
                            required property int index
                            width: grid.cellWidth; height: grid.cellHeight
                            Text { textFormat: Text.PlainText
                                anchors.centerIn: parent
                                text: cellItem.modelData.e
                                font.family: pick.emojiFont
                                font.pixelSize: pick.emojiPx
                                color: Theme.c("#ffffff")
                            }
                            Text { textFormat: Text.PlainText
                                visible: pick.pinnedSet[cellItem.modelData.e] === true
                                x: parent.width - width - 4; y: 2
                                text: "★"
                                color: Theme.c("#ffffff")
                                font.family: pick.uiFont
                                font.pixelSize: 10
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: m => {
                                    if (m.button === Qt.RightButton) pick.togglePin(cellItem.modelData.e)
                                    else pick.choose(cellItem.modelData.e)
                                }
                                onPositionChanged: m => {
                                    const p = cellItem.mapToItem(null, m.x, m.y)
                                    if (Math.abs(p.x - pick.mx) + Math.abs(p.y - pick.my) > 3) {
                                        pick.mx = p.x
                                        pick.my = p.y
                                        pick.sel = cellItem.index
                                    }
                                }
                            }
                        }

                        Rectangle {
                            id: selFrame
                            parent: grid.contentItem
                            z: 2
                            visible: pick.rows.length > 0
                            width: pick.cell - 4; height: pick.cell - 4
                            x: (pick.sel % pick.cols) * pick.cell + 2
                            y: Math.floor(pick.sel / pick.cols) * pick.cell + 2
                            color: "transparent"
                            border.width: 2
                            border.color: pick.tint
                            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
                        }
                    }

                    Rectangle {
                        visible: grid.visible && grid.contentHeight > grid.height
                        x: panel.width - 9
                        y: grid.y + grid.height * (grid.contentY / grid.contentHeight)
                        width: 2
                        height: Math.max(12, grid.height * grid.height / grid.contentHeight)
                        color: Theme.c("#80ffffff")
                    }

                    Text { textFormat: Text.PlainText
                        x: grid.x; y: grid.y
                        width: grid.width; height: grid.height
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        wrapMode: Text.Wrap
                        padding: 20
                        visible: grid.visible && (pick.err !== "" || pick.rows.length === 0)
                        text: pick.err !== "" ? pick.err
                              : (pick.loading ? "LOADING…"
                              : (pick.query.trim() !== "" ? "NO EMOJI FOUND" : "NOTHING HERE YET"))
                        color: pick.err !== "" ? Theme.c("#ff6b6b") : Theme.c("#80ffffff")
                        font.family: pick.uiFont
                        font.pixelSize: 12
                        font.letterSpacing: 1.5
                    }

                    // Footer
                    Rectangle {
                        visible: grid.visible
                        x: panel.pad; y: grid.y + grid.height + 8
                        width: panel.gridW; height: 1
                        color: Theme.c("#33ffffff")
                    }
                    Item {
                        id: foot
                        visible: grid.visible
                        x: panel.pad; y: grid.y + grid.height + 12
                        width: panel.gridW; height: 52

                        Text { textFormat: Text.PlainText
                            id: bigGlyph
                            x: 0; y: 0
                            width: 44; height: 44
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: pick.vlist.length > 0 ? pick.vlist[pick.clamp(pick.vi, 0, pick.vlist.length - 1)].e : ""
                            font.family: pick.emojiFont
                            font.pixelSize: 32
                            color: Theme.c("#ffffff")
                        }
                        Text { textFormat: Text.PlainText
                            x: 54; y: 4
                            width: (pick.vlist.length > 1 ? 150 : foot.width - 54)
                            text: pick.vlist.length > 0
                                  ? (pick.pinnedSet[pick.vlist[pick.clamp(pick.vi, 0, pick.vlist.length - 1)].e] ? "★ " : "")
                                    + pick.vlist[pick.clamp(pick.vi, 0, pick.vlist.length - 1)].n
                                  : ""
                            color: Theme.c("#ffffff")
                            font.family: pick.uiFont
                            font.pixelSize: 13
                            font.weight: Font.Medium
                            elide: Text.ElideRight
                        }
                        Text { textFormat: Text.PlainText
                            x: 54; y: 26
                            width: (pick.vlist.length > 1 ? 150 : foot.width - 54)
                            text: pick.vlist.length > 1 ? "CTRL+P PIN  SHIFT ← → TONE" : "ENTER INSERT  CTRL+P PIN  TAB CATEGORY"
                            color: Theme.c("#66ffffff")
                            font.family: pick.uiFont
                            font.pixelSize: 10
                            font.letterSpacing: 0.5
                            elide: Text.ElideRight
                        }

                        ListView {
                            id: strip
                            visible: pick.vlist.length > 1
                            x: 214; y: 4
                            width: foot.width - 214; height: 40
                            orientation: ListView.Horizontal
                            interactive: false
                            clip: true
                            model: pick.vlist
                            currentIndex: pick.vi
                            onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
                            delegate: Rectangle {
                                id: vcell
                                required property var modelData
                                required property int index
                                width: 40; height: 40
                                color: Theme.c("#000000")
                                border.width: pick.vi === index ? 2 : 1
                                border.color: pick.vi === index ? Theme.c("#ffffff") : Theme.c("#33ffffff")
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: vcell.modelData.e
                                    font.family: pick.emojiFont
                                    font.pixelSize: 22
                                    color: Theme.c("#ffffff")
                                }
                                MouseArea {
                                    anchors.fill: parent
                                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                                    onClicked: m => {
                                        if (m.button === Qt.RightButton) pick.togglePin(vcell.modelData.e)
                                        else pick.choose(vcell.modelData.e)
                                    }
                                    onEntered: pick.vi = vcell.index
                                    hoverEnabled: true
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
