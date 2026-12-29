import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: tab
    property var host: null
    property bool live: false
    readonly property string dir: Settings.o.stickerDir
    readonly property string script: Quickshell.shellPath("stickers.sh")
    readonly property int cols: 4
    readonly property int rowsShown: 3
    readonly property real cw: width / cols
    readonly property real ch: grid.height / rowsShown

    property var files: []
    readonly property var rows: {
        const w = tab.host ? tab.host.query.trim().toLowerCase().split(/\s+/) : []
        return tab.files.filter(f => { const n = tab.nameOf(f).toLowerCase(); return w.every(x => n.indexOf(x) >= 0) })
    }
    property int sel: 0
    readonly property string cur: rows.length > 0 ? rows[Math.min(sel, rows.length - 1)] : ""
    property bool pulling: false
    property string dragged: ""
    property string note: ""
    property string naming: ""
    property string goTo: ""
    signal keysBack()
    property string sure: ""

    function nameOf(f) { return f.slice(f.lastIndexOf("/") + 1).replace(/\.[^.]+$/, "") }
    function toUri(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
    function path(u) { try { return decodeURIComponent(u.replace(/^file:\/\/[^\/]*/, "")) } catch (e) { return "" } }
    function say(s) { note = s; noteEnd.restart() }
    Timer { id: noteEnd; interval: 2600; onTriggered: tab.note = "" }

    onLiveChanged: { sure = ""; naming = ""; if (live) { sel = 0; reload() } }
    onRowsChanged: { sure = ""; if (sel >= rows.length) sel = Math.max(0, rows.length - 1) }
    onSelChanged: { sure = ""; grid.positionViewAtIndex(sel, GridView.Contain) }
    function reload() { lister.running = false; lister.running = true }
    function move(d) { if (rows.length) sel = Math.max(0, Math.min(rows.length - 1, sel + d)) }

    // Job queue
    property var jobs: []
    function run(args) { jobs = jobs.concat([args]); next() }
    function next() {
        if (worker.running || !jobs.length) return
        worker.what = jobs[0][0]
        worker.command = [script].concat(jobs[0])
        jobs = jobs.slice(1)
        worker.running = true
    }
    Process {
        id: worker
        property string what: ""
        stdout: StdioCollector { id: wOut }
        stderr: StdioCollector { id: wErr }
        onExited: code => {
            const n = wOut.text.split("\n").filter(s => s).length, bad = wErr.text.trim().split("\n")[0]
            if (what === "trash") tab.say(code === 0 ? "MOVED TO THE BIN" : bad)
            else if (what === "rename") { if (n) tab.goTo = wOut.text.trim(); tab.say(n ? "KEYWORDS SAVED" : bad) }
            else if (bad) tab.say(n ? n + " ADDED, REST: " + bad : bad)
            else tab.say(n === 1 ? "ADDED" : n + " ADDED")
            if (n && what !== "trash" && what !== "rename") tab.sel = 0
            tab.reload()
            Qt.callLater(tab.next)
        }
    }
    Process {
        id: lister
        command: [tab.script, "list", tab.dir]
        stdout: StdioCollector { onStreamFinished: {
            tab.files = text.split("\n").filter(s => s)
            if (tab.goTo) { const i = tab.rows.indexOf(tab.goTo); tab.goTo = ""; if (i >= 0) tab.sel = i }
        } }
        stderr: StdioCollector { onStreamFinished: if (text.trim()) tab.say(text.trim()) }
    }

    function paste() { run(["paste", dir]) }
    function copyCur() { if (cur) { Quickshell.execDetached([script, "copy", cur]); say("COPIED") } }
    function send(f) { if (f) tab.host.sendSticker(f) }
    function edit(f) { if (f) tab.host.editSticker(f) }
    function startNaming() {
        if (!cur) return
        sure = ""; naming = cur
        words.text = nameOf(cur); words.forceActiveFocus(); words.selectAll()
    }
    function endNaming(keep) {
        if (!naming) return
        const f = naming, t = words.text.trim()
        naming = ""
        if (keep && t && t !== nameOf(f)) run(["rename", f.slice(0, f.lastIndexOf("/")), f, t])
        keysBack()
    }
    function trash() {
        if (!cur) return
        if (sure !== cur) { sure = cur; return }
        sure = ""
        run(["trash", cur.slice(0, cur.lastIndexOf("/")), cur])
    }
    property var held: null
    function hold(d) { held = { uris: d.getDataAsString("text/uri-list").split(/\r?\n/).filter(l => l && l[0] !== "#"), web: d.hasHtml, html: d.hasHtml ? d.html : "" } }
    function caught() {
        const h = held
        held = null
        if (!h) return
        if (h.web) {
            const m = h.html.match(/<img\b[^>]*?\ssrc="([^"]+)"/i), src = m ? m[1].replace(/&amp;/g, "&") : ""
            if (!/^https?:\/\//i.test(src)) return say("PICTURES ONLY")
            say("DOWNLOADING…")
            return run(["web", dir, src])
        }
        const f = h.uris.filter(u => /^file:\/\//i.test(u)).map(path).filter(p => p)
        if (!f.length) return say("PICTURES ONLY")
        run(["add", dir].concat(f))
    }

    function key(e) {
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        switch (e.key) {
        case Qt.Key_Escape: if (sure) { sure = ""; return true } return false
        case Qt.Key_Return: case Qt.Key_Enter: send(cur); return true
        case Qt.Key_Left: move(-1); return true
        case Qt.Key_Right: move(1); return true
        case Qt.Key_Up: move(-cols); return true
        case Qt.Key_Down: move(cols); return true
        case Qt.Key_PageUp: move(-cols * rowsShown); return true
        case Qt.Key_PageDown: move(cols * rowsShown); return true
        case Qt.Key_F2: startNaming(); return true
        case Qt.Key_Delete: trash(); return true
        case Qt.Key_C: if (ctrl) { copyCur(); return true } return false
        case Qt.Key_V: if (ctrl) { paste(); return true } return false
        case Qt.Key_E: if (ctrl) { edit(cur); return true } return false
        case Qt.Key_P: return ctrl
        }
        return false
    }

    Item {
        id: ghost
        Drag.dragType: Drag.Automatic
        Drag.supportedActions: Qt.CopyAction
        Drag.proposedAction: Qt.CopyAction
        Drag.mimeData: ({ "text/uri-list": tab.toUri(tab.dragged) + "\r\n" })
        Drag.hotSpot.x: 48; Drag.hotSpot.y: 48
        Drag.onDragStarted: tab.pulling = true
        Drag.onDragFinished: { tab.pulling = false; ghost.Drag.active = false; tab.host.close() }
    }

    GridView {
        id: grid
        width: tab.width; height: tab.height - 68
        cellWidth: tab.cw; cellHeight: tab.ch
        clip: true
        interactive: false
        model: tab.rows
        delegate: Item {
            id: cell
            required property string modelData
            required property int index
            width: grid.cellWidth; height: grid.cellHeight
            Image {
                id: pic
                anchors.fill: parent; anchors.margins: 7
                source: tab.toUri(cell.modelData)
                sourceSize: Qt.size(200, 200)
                fillMode: Image.PreserveAspectFit
                autoTransform: true
                asynchronous: true
                cache: false
                smooth: true; mipmap: true
            }
            Loader {
                anchors.fill: pic
                active: tab.live && tab.sel === cell.index && /\.(gif|webp)$/i.test(cell.modelData)
                sourceComponent: AnimatedImage { source: pic.source; fillMode: Image.PreserveAspectFit; cache: false; smooth: true; onFrameCountChanged: pic.opacity = frameCount > 1 ? 0 : 1; Component.onDestruction: pic.opacity = 1 }
            }
            Text { textFormat: Text.PlainText
                visible: /\.gif$/i.test(cell.modelData)
                x: 8; y: parent.height - height - 7
                text: "GIF"; color: Theme.c("#ffffff")
                style: Text.Outline; styleColor: Theme.c("#000000")
                font.family: "IBM Plex Sans"; font.pixelSize: 9; font.letterSpacing: 1
            }
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                property real px: 0
                property real py: 0
                property bool moved: false
                onPressed: m => {
                    px = m.x; py = m.y; moved = false
                    tab.sel = cell.index
                    if (m.button === Qt.LeftButton) { tab.dragged = cell.modelData; pic.grabToImage(r => { ghost.Drag.imageSource = r.url }, Qt.size(96, 96 * pic.height / pic.width)) }
                }
                onPositionChanged: m => {
                    if ((pressedButtons & Qt.LeftButton) && !moved && Math.abs(m.x - px) + Math.abs(m.y - py) > 8) { moved = true; ghost.Drag.active = true }
                    else if (!pressed) {
                        const p = cell.mapToItem(null, m.x, m.y)
                        if (Math.abs(p.x - tab.host.mx) + Math.abs(p.y - tab.host.my) > 3) { tab.host.mx = p.x; tab.host.my = p.y; tab.sel = cell.index }
                    }
                }
                onClicked: m => { if (moved) return; if (m.button === Qt.RightButton) tab.edit(cell.modelData); else tab.send(cell.modelData) }
            }
        }
        Rectangle {
            parent: grid.contentItem
            z: 2
            visible: tab.rows.length > 0
            width: tab.cw - 4; height: tab.ch - 4
            x: (tab.sel % tab.cols) * tab.cw + 2
            y: Math.floor(tab.sel / tab.cols) * tab.ch + 2
            color: "transparent"
            border.width: 2
            border.color: tab.sure ? Theme.c("#ff6b6b") : tab.host ? tab.host.tint : "transparent"
            Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
        }
    }
    Rectangle {
        visible: grid.contentHeight > grid.height
        x: tab.width + 7; width: 2
        y: grid.height * (grid.contentY / grid.contentHeight)
        height: Math.max(12, grid.height * grid.height / grid.contentHeight)
        color: Theme.c("#80ffffff")
    }
    Text { textFormat: Text.PlainText
        anchors.fill: grid
        horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
        visible: tab.rows.length === 0
        lineHeight: 1.6
        text: tab.files.length ? "NO STICKER WITH THAT NAME" : "DROP PICTURES HERE\nOR COPY ONE AND PRESS CTRL + V"
        color: Theme.c("#80ffffff")
        font.family: "IBM Plex Sans"; font.pixelSize: 12; font.letterSpacing: 1.5
    }

    DropArea {
        id: drop
        anchors.fill: parent
        onEntered: d => { if (d.source) d.accepted = false; else { d.accept(Qt.CopyAction); tab.hold(d) } }
        onDropped: d => { if (d.source) return; d.accept(Qt.CopyAction); tab.caught() }
    }
    Rectangle {
        anchors.fill: grid
        visible: drop.containsDrag
        color: Theme.c("#cc000000")
        border.width: 2; border.color: Theme.c("#fe8019")
        Text { textFormat: Text.PlainText
            anchors.centerIn: parent
            text: "DROP TO ADD"
            color: Theme.c("#fe8019")
            font.family: "IBM Plex Sans"; font.pixelSize: 14; font.letterSpacing: 2
        }
    }

    // Footer
    Rectangle { y: grid.height + 8; width: tab.width; height: 1; color: Theme.c("#33ffffff") }
    Text { textFormat: Text.PlainText
        x: 0; y: grid.height + 18
        width: buttons.x - 12
        visible: tab.naming === ""
        font.underline: nameMa.containsMouse && tab.cur !== ""
        MouseArea { id: nameMa; anchors.fill: parent; hoverEnabled: true; cursorShape: tab.cur ? Qt.IBeamCursor : Qt.ArrowCursor; onClicked: tab.startNaming() }
        text: tab.note || (tab.sure ? "PUT IT IN THE BIN? PRESS AGAIN" : tab.cur ? tab.nameOf(tab.cur) : "")
        color: tab.note || tab.sure ? Theme.c("#fe8019") : Theme.c("#ffffff")
        font.family: "IBM Plex Sans"; font.pixelSize: 13; font.weight: Font.Medium
        elide: Text.ElideRight
    }
    Text { textFormat: Text.PlainText
        x: 0; y: grid.height + 40
        width: buttons.x - 12
        text: tab.naming ? "KEYWORDS TO FIND IT  ENTER SAVE" : "ENTER SEND  F2 KEYWORDS  CTRL+V ADD"
        color: Theme.c("#66ffffff")
        font.family: "IBM Plex Sans"; font.pixelSize: 10; font.letterSpacing: 0.5
        elide: Text.ElideRight
    }
    Rectangle {
        visible: tab.naming !== ""
        x: 0; y: grid.height + 13
        width: buttons.x - 12; height: 25
        color: Theme.c("#000000")
        border.width: 1; border.color: Theme.c("#fe8019")
        TextInput {
            id: words
            anchors.fill: parent; anchors.leftMargin: 7; anchors.rightMargin: 7
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            maximumLength: 80
            color: Theme.c("#ffffff"); selectionColor: Theme.c("#ffffff"); selectedTextColor: Theme.c("#000000")
            font.family: "IBM Plex Sans"; font.pixelSize: 13
            onActiveFocusChanged: if (!activeFocus) tab.endNaming(false)
            Keys.onPressed: e => {
                if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) tab.endNaming(true)
                else if (e.key === Qt.Key_Escape) tab.endNaming(false)
                else if (e.key !== Qt.Key_Tab && e.key !== Qt.Key_Backtab) return
                e.accepted = true
            }
        }
    }
    Row {
        id: buttons
        anchors.right: parent.right
        y: grid.height + 22
        spacing: 6
        StickerButton { label: "EDIT"; enabled: tab.cur !== ""; onHit: tab.edit(tab.cur) }
        StickerButton { label: "COPY"; enabled: tab.cur !== ""; onHit: tab.copyCur() }
        StickerButton { label: "BIN"; enabled: tab.cur !== ""; hot: tab.sure !== ""; onHit: tab.trash() }
    }
}
