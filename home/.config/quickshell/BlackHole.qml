import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

Scope {
    id: hole

    // Settings
    readonly property bool on: Settings.o.holeOn
    readonly property int size: Settings.o.holeSize
    property int restSize: 44

    // Input
    property bool hidden: false

    // State
    property var files: []
    property bool pulling: false
    property bool cameHome: false
    property bool near: false
    property bool peeking: false
    property bool hovered: false
    property bool superHeld: false
    property real superUp: 0
    property int fetching: 0
    property string note: ""

    readonly property bool live: on && (!hidden || pulling)
    readonly property bool alive: live && (files.length > 0 || near || peeking || pulling || fetching > 0 || note !== "" || busy || choosing || keys)
    readonly property bool opened: near || peeking || pulling || hovered || busy || choosing || keys
    readonly property bool linked: live && (near || peeking || pulling)
    readonly property bool twin: pulling && superHeld
    readonly property rect area: menuOn ? Qt.rect(win.screenW - win.width, 0, win.width, win.height) : Qt.rect(win.screenW - box.s, 0, box.s, box.s)
    readonly property bool wantsMouse: alive && files.length > 0

    // Pile
    function path(uri) {
        try { return decodeURIComponent(uri.replace(/^file:\/\/[^\/]*/, "")) } catch (e) { return "" }
    }
    function toUri(p) { return "file://" + p.split("/").map(encodeURIComponent).join("/") }
    function add(list) {
        const now = files.slice()
        for (const u of list) if (now.indexOf(u) < 0) now.push(u)
        const got = now.length > files.length
        if (got) files = now
        return got
    }
    function empty() { if (files.length) files = [] }
    function say(s) { note = s; noteEnd.restart() }
    function refuse(s) { say(s); box.shakeNo() }
    Timer { id: noteEnd; interval: 2600; onTriggered: hole.note = "" }

    function caught(d) {
        const uris = d.getDataAsString("text/uri-list").split(/\r?\n/).filter(l => l && l[0] !== "#")
        if (d.hasHtml) {
            const m = uris.length ? d.html.match(/<img\b[^>]*?\ssrc="([^"]+)"/i) : null
            const src = m ? m[1].replace(/&amp;/g, "&") : ""
            if (!/^https?:\/\//i.test(src)) return refuse("files and pictures only")
            if (!Settings.o.holeWeb) return refuse("web pictures are off")
            fetch(src)
            return box.gulp()
        }
        const f = uris.filter(u => /^file:\/\//i.test(u))
        if (!f.length) return refuse("files and pictures only")
        if (add(f)) box.gulp()
    }

    // Web pictures
    property var queue: []
    function fetch(url) {
        queue = queue.concat([url])
        fetching++
        nextFetch()
    }
    function nextFetch() {
        if (getter.running || !queue.length) return
        getter.command = [Quickshell.shellDir + "/hole-fetch.sh", queue[0]]
        queue = queue.slice(1)
        getter.running = true
    }
    Process {
        id: getter
        stdout: StdioCollector { id: gotPath }
        stderr: StdioCollector { id: gotErr }
        onExited: code => {
            const p = gotPath.text.trim()
            const ok = code === 0 && p !== ""
            if (ok && hole.add([hole.toUri(p)])) box.gulp()
            hole.fetching = Math.max(0, hole.fetching - 1)
            if (!ok) hole.refuse(gotErr.text.trim() || "download failed")
            Qt.callLater(hole.nextFetch)
        }
    }

    // Sending with LocalSend
    property bool busy: sender.running
    property bool choosing: false
    property var devices: []
    property var sending: []
    property bool looking: false
    property string who: ""
    property bool offered: false
    property real sent: 0
    property string why: ""
    property string tail: ""

    function send(args, withFiles) {
        if (sender.running || !files.length) return
        choosing = false; devices = []; who = args[0] === "pick" ? args[1] : ""; offered = false; sent = 0; why = ""; tail = ""
        sending = withFiles ? files.slice() : []
        looking = !withFiles
        sender.command = [Quickshell.shellDir + "/hole-send.sh"].concat(args, sending.map(path).filter(p => p))
        sender.running = true
    }
    function stopSending() { if (sender.running) { why = "stopped"; sender.running = false } }
    function read(data) {
        const lines = (tail + data).replace(/\x1b\[[0-9;]*m/g, "").replace(/\x1b\[[0-9;?]*[A-Za-z]/g, "\r").split(/[\r\n]+/)
        tail = lines.pop().slice(-2000)
        for (const l of lines) line(l)
        line(tail)
    }
    function bytes(n, unit) { return parseFloat(n) * Math.pow(1000, ["B", "KB", "MB", "GB", "TB"].indexOf(unit)) }
    function line(l) {
        let m = l.match(/^D (.+) \(([0-9A-Fa-f.:]+)(%[^)]*)?\)$/)
        if (m) {
            if (!devices.some(d => d.ip === m[2])) devices = devices.concat([{ name: m[1], ip: m[2] }])
            return
        }
        m = l.match(/^S (.+) \[[#-]+\] ([\d.]+) ([KMGT]?B) \/ ([\d.]+) ([KMGT]?B) /)
        if (m) {
            who = m[1]; offered = true
            const all = bytes(m[4], m[5])
            sent = all > 0 ? Math.min(1, bytes(m[2], m[3]) / all) : 0
            return
        }
        m = l.match(/^S (?:.*): (Declined|Blocked by another session|Cancelled by receiver|PIN required|all files were declined)/)
        if (m) why = ({ "Declined": "declined", "all files were declined": "declined", "Blocked by another session": "device is busy",
                        "Cancelled by receiver": "stopped by the device", "PIN required": "turn off its PIN first" })[m[1]]
    }
    function sendEnded(code) {
        const err = sendErr.text
        if (code === 0 && !looking) {
            const gone = sending
            files = files.filter(u => gone.indexOf(u) < 0)
            keys = false
            say("sent to " + who)
        } else if (why !== "") refuse(why)
        else if (/not installed/.test(err)) refuse("no localsend-cli")
        else if (/in use/i.test(err)) refuse("close LocalSend first")
        else if (/not discovered|ambiguous/.test(err)) {
            if (devices.length) { choosing = true; chooseEnd.restart() }
            else refuse("no device found")
        } else refuse("sending failed")
        sending = []; sent = 0
    }
    Process {
        id: sender
        stdout: SplitParser { splitMarker: ""; onRead: data => hole.read(data) }
        stderr: StdioCollector { id: sendErr }
        onExited: code => Qt.callLater(hole.sendEnded, code)
    }
    onFilesChanged: { if (!files.length) choosing = false; if (loaded) store.setText(JSON.stringify(files)) }
    Timer { id: chooseEnd; interval: 12000; onTriggered: if (listMouse.hovered || hole.keys) restart(); else hole.choosing = false }

    // Keyboard
    property bool canSend: false
    Process { id: sendCheck; running: true; command: ["sh", "-c", "command -v localsend-cli"]; onExited: code => hole.canSend = code === 0 }
    property bool keys: false
    property string lastTaken: ""
    readonly property bool menuOn: choosing || (keys && !busy)
    readonly property var wanted: !menuOn ? null
        : choosing ? devices.map(d => ({ text: d.name, key: "", run: () => hole.send(["pick", d.name, d.ip], true) }))
        : files.length ? (canSend ? [{ text: "Send", key: "Enter", run: () => hole.send(["auto"], true) },
                                     { text: "Choose device", key: "D", run: () => hole.send(["look"], false) }] : []).concat([
                          { text: "Add copied files", key: "V", run: () => hole.paste(true) },
                          { text: "Copy all", key: "C", run: hole.copyAll },
                          { text: "Empty", key: "X", run: hole.empty }])
        : [{ text: "Add copied files", key: "V", run: () => hole.paste(true) }]
    property var rows: []
    property int sel: -1
    onWantedChanged: if (wanted) { if (wanted.length !== rows.length) sel = keys ? 0 : -1; rows = wanted }
    onMenuOnChanged: sel = keys ? 0 : -1
    readonly property string title: note !== "" ? note : choosing ? "send to" : !files.length ? "empty"
        : files.length === 1 ? path(files[0]).replace(/\/$/, "").split("/").pop() : files.length + " files"

    function toggleKeys() {
        if (keys) { release(); return }
        if (!live) return
        keys = true
        keysEnd.restart()
        sendCheck.running = true
        if (files.length) check(); else paste(false)
    }
    function release() { keys = false; choosing = false }
    onHiddenChanged: if (hidden) release()
    onOfferedChanged: if (offered) keys = false
    Timer { id: keysEnd; interval: 60000; onTriggered: hole.release() }

    function paste(all) {
        if (paster.running) return
        paster.command = [Quickshell.shellDir + "/hole-paste.sh", all ? "all" : "auto"]
        paster.running = true
    }
    Process {
        id: paster
        stdout: StdioCollector { id: pasted }
        stderr: StdioCollector { id: pasteErr }
        onExited: code => Qt.callLater(() => {
            const auto = paster.command[1] === "auto", got = pasted.text.trim()
            if (code !== 0 || got === "") { if (!auto) hole.refuse(pasteErr.text.trim() || "no files copied"); return }
            if (auto && got === hole.lastTaken) return
            hole.lastTaken = got
            if (hole.add(got.split("\n"))) { box.gulp(); hole.sel = 0; hole.check() }
            else if (!auto) hole.say("already in it")
        })
    }
    function copyAll() {
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\r\\n" "$@" | wl-copy --type text/uri-list', "sh"].concat(files))
        lastTaken = files.join("\n")
        release()
        say("copied")
    }
    function key(ev) {
        const k = ev.key
        keysEnd.restart()
        ev.accepted = true
        if (k === Qt.Key_Escape) { if (choosing && files.length) choosing = false; else release(); return }
        if (busy) { if (k === Qt.Key_X) stopSending(); return }
        if (k === Qt.Key_Down || k === Qt.Key_J || k === Qt.Key_Tab) sel = (sel + 1) % Math.max(1, rows.length)
        else if (k === Qt.Key_Up || k === Qt.Key_K || k === Qt.Key_Backtab) sel = (sel - 1 + rows.length) % Math.max(1, rows.length)
        else if (k === Qt.Key_Return || k === Qt.Key_Enter) { if (rows[sel]) rows[sel].run() }
        else if (choosing) { const n = k - Qt.Key_1; if (n >= 0 && n < rows.length) rows[n].run() }
        else { const r = rows.find(r => r.key.length === 1 && k === r.key.charCodeAt(0)); if (r) r.run() }
    }

    property var asked: []
    function check() {
        if (checker.running || !files.length) return
        asked = files.slice()
        checker.command = ["sh", "-c", 'for f; do if [ -z "$f" ] || [ -e "$f" ]; then echo 1; else echo 0; fi; done', "sh"].concat(asked.map(path))
        checker.running = true
    }
    Process {
        id: checker
        stdout: StdioCollector {
            onStreamFinished: {
                if (hole.pulling) return
                const r = text.trim().split("\n")
                const gone = hole.asked.filter((u, i) => r[i] === "0")
                if (!gone.length) return
                hole.files = hole.files.filter(u => gone.indexOf(u) < 0)
                hole.refuse(gone.length === 1 ? "1 file is gone" : gone.length + " files are gone")
            }
        }
    }

    // Saved files
    property bool loaded: false
    property bool restored: false
    FileView {
        id: store
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/blackhole.json"
        onLoaded: {
            if (hole.restored) return
            hole.restored = true
            if (!hole.files.length) try { hole.files = JSON.parse(text()).filter(u => typeof u === "string" && /^file:\/\//i.test(u)) } catch (e) {}
            hole.loaded = true
        }
        onLoadFailed: hole.loaded = true
        printErrors: false
    }

    // Hyprland
    readonly property bool takesDrag: hovered && wantsMouse
    onTakesDragChanged: tellHypr()
    function tellHypr() { Quickshell.execDetached(["hyprctl", "eval", "riceHole(" + takesDrag + ")"]) }
    Component.onCompleted: tellHypr()
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name !== "custom") return
            const s = String(e.data)
            if (s === "rice-super 1") hole.superHeld = true
            else if (s === "rice-super 0") { hole.superHeld = false; hole.superUp = Date.now() }
        }
    }
    IpcHandler {
        target: "hole"
        function toggle(): void { hole.toggleKeys() }
        function peek(): void { if (hole.live) { hole.peeking = true; peekEnd.restart() } }
        function unpeek(): void { hole.peeking = false }
        function state(): string { return hole.files.length + " files, loaded " + hole.loaded + ", shown " + hole.alive + ", busy " + hole.busy + ", choosing " + hole.choosing + ", keys " + hole.keys + ", note " + hole.note + ", hidden " + hole.hidden + ", super seen " + (hole.superUp > 0) }
    }
    Timer { id: peekEnd; interval: 30000; onTriggered: hole.peeking = false }

    // Mouse position
    property real mx: 0
    property real my: 0
    property bool fresh: false
    onLinkedChanged: if (!linked) fresh = false
    Process {
        id: poll
        command: ["hyprctl", "cursorpos", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { const o = JSON.parse(text); hole.mx = o.x; hole.my = o.y; hole.fresh = hole.linked } catch (e) {}
            }
        }
    }
    Timer { interval: 16; repeat: true; triggeredOnStart: true; running: hole.linked; onTriggered: if (!poll.running) poll.running = true }

    // Strip beside the hole
    PanelWindow {
        visible: hole.live
        anchors { top: true; right: true }
        implicitWidth: 420; implicitHeight: 44
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "blackhole-strip"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        DropArea {
            id: strip
            anchors.fill: parent
            onEntered: d => { d.accept(Qt.CopyAction); nearEnd.stop(); hole.near = true }
            onExited: nearEnd.restart()
            onDropped: d => { d.accept(Qt.CopyAction); if (!d.source) hole.caught(d); nearEnd.restart() }
        }
    }
    Timer { id: nearEnd; interval: 250; onTriggered: hole.near = strip.containsDrag || mouth.containsDrag }

    // Hole
    PanelWindow {
        id: win
        readonly property int screenW: screen ? screen.width : 0
        visible: hole.live
        anchors { top: true; right: true }
        implicitWidth: Math.max(hole.size + 16, 210)
        implicitHeight: hole.size + (list.visible ? 12 + list.height : 40)
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "blackhole"
        WlrLayershell.keyboardFocus: hole.keys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        Item { focus: true; Keys.onPressed: ev => hole.key(ev) }
        mask: Region {
            x: win.width - width
            y: 0
            width: Math.max(4, box.s)
            height: width
            Region { x: list.x; y: list.y; width: hole.menuOn ? list.width : 0; height: hole.menuOn ? list.height : 0 }
        }

        DropArea {
            id: mouth
            anchors.fill: parent
            onEntered: d => {
                d.accept(Qt.CopyAction)
                nearEnd.stop()
                hole.near = true
                if (!d.source) hole.caught(d)
            }
            onExited: nearEnd.restart()
            onDropped: d => { if (d.source) hole.cameHome = true; d.accept(Qt.CopyAction); nearEnd.restart() }
        }

        Item {
            id: pile
            Drag.dragType: Drag.Automatic
            Drag.supportedActions: Qt.CopyAction
            Drag.proposedAction: Qt.CopyAction
            Drag.mimeData: ({ "text/uri-list": hole.files.join("\r\n") + "\r\n" })
            Drag.onDragStarted: { hole.cameHome = false; hole.pulling = true }
            Drag.onDragFinished: {
                hole.pulling = false
                pile.Drag.active = false
                hole.hovered = press.containsMouse
                if (hole.cameHome) return
                if (hole.superHeld || Date.now() - hole.superUp < 700) box.gulp()
                else hole.empty()
            }
        }
        MouseArea {
            id: press
            x: win.width - box.s; y: 0
            width: box.s; height: box.s
            enabled: hole.alive
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            property real px: 0
            property real py: 0
            onContainsMouseChanged: { if (!hole.pulling) hole.hovered = containsMouse; if (containsMouse) hole.check() }
            onPressed: m => {
                px = m.x; py = m.y
                if (m.button === Qt.RightButton) { if (hole.busy) hole.stopSending(); else if (hole.choosing) hole.choosing = false; else hole.empty() }
                else if (m.button === Qt.MiddleButton) { if (!hole.busy) holdMid.restart() }
            }
            onReleased: m => { if (m.button === Qt.MiddleButton && holdMid.running) { holdMid.stop(); hole.send(["auto"], true) } }
            onCanceled: holdMid.stop()
            Timer { id: holdMid; interval: 450; onTriggered: hole.send(["look"], false) }
            onPositionChanged: m => {
                if ((pressedButtons & Qt.LeftButton) && !hole.pulling && !hole.busy && hole.files.length && Math.abs(m.x - px) + Math.abs(m.y - py) > 6)
                    pile.Drag.active = true
            }
        }

        // Drawing
        Item {
            id: box
            property real open: !hole.alive ? 0 : hole.opened ? hole.size : Math.min(hole.restSize, hole.size)
            Behavior on open {
                NumberAnimation {
                    duration: hole.alive ? Motion.openMs : Motion.closeMs
                    easing.type: hole.alive ? Motion.ease : Motion.fade
                    easing.overshoot: Motion.bounce
                }
            }
            property real kick: 0
            property real no: 0
            function gulp() { kickAnim.restart() }
            function shakeNo() { noAnim.restart() }
            NumberAnimation { id: kickAnim; target: box; property: "kick"; from: 1; to: 0; duration: 420; easing.type: Easing.OutCubic }
            NumberAnimation { id: noAnim; target: box; property: "no"; from: 1; to: 0; duration: 450; easing.type: Easing.OutQuad }
            readonly property int s: Math.round(open * (1 + 0.1 * kick))

            visible: s > 0
            x: win.width - s + Math.round(Math.sin(no * 26) * 6 * no)
            width: s; height: s
            Rectangle { width: parent.width + 8; height: parent.height; color: Theme.c("#000000") }
            Rectangle { width: 1; height: parent.height; color: box.line }
            Rectangle { y: parent.height - 1; width: parent.width + 8; height: 1; color: box.line }
            Item {
                id: wire
                visible: hole.busy
                readonly property bool moving: hole.busy && hole.sent <= 0
                property real run: 0
                NumberAnimation on run { running: wire.moving && hole.live; from: 0; to: 1; duration: 1300; loops: Animation.Infinite; easing.type: Easing.InOutSine }
                property real fill: hole.sent
                Behavior on fill { enabled: hole.busy; NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                readonly property real a: moving ? Math.max(0, run * 1.3 - 0.3) * 2 * box.s : 0
                readonly property real b: moving ? Math.min(1, run * 1.3) * 2 * box.s : fill * 2 * box.s
                Rectangle { y: Math.min(box.s, wire.a); width: 2; height: Math.max(0, Math.min(box.s, wire.b) - y); color: hole.hot }
                Rectangle { x: Math.max(0, wire.a - box.s); y: box.s - 2; width: Math.max(0, wire.b - box.s - x); height: 2; color: hole.hot }
            }
            readonly property color line: kick > 0.05 || (hole.keys && !hole.busy) ? hole.hot : Theme.c("#99ffffff")

            readonly property int total: hole.files.length + hole.fetching
            readonly property bool many: total > 9
            readonly property bool away: hole.pulling && !hole.twin
            readonly property int sq: Math.max(2, Math.round(s * 0.145))
            readonly property int gap: Math.max(1, Math.round(s * 0.075))
            property real cols: Math.max(1, Math.min(3, total))
            property real rows: Math.max(1, Math.ceil(Math.min(9, total) / 3))
            Behavior on cols { NumberAnimation { duration: 160; easing.type: Motion.fade } }
            Behavior on rows { NumberAnimation { duration: 160; easing.type: Motion.fade } }
            Item {
                anchors.fill: parent
                clip: true
                opacity: box.away ? 0 : 1
                Behavior on opacity { NumberAnimation { duration: 160; easing.type: Motion.fade } }
                Repeater {
                    model: box.many ? 0 : box.total
                    Rectangle {
                        required property int index
                        readonly property bool here: index < hole.files.length
                        property real pop: 0
                        Component.onCompleted: pop = 1
                        Behavior on pop { NumberAnimation { duration: Motion.openMs; easing.type: Easing.OutBack; easing.overshoot: 2 } }
                        x: Math.round((box.s - box.cols * box.sq - (box.cols - 1) * box.gap) / 2) + (index % 3) * (box.sq + box.gap)
                        y: Math.round((box.s - box.rows * box.sq - (box.rows - 1) * box.gap) / 2) + Math.floor(index / 3) * (box.sq + box.gap)
                        width: box.sq; height: box.sq
                        scale: pop
                        color: here ? Theme.c("#ffffff") : "transparent"
                        Behavior on color { ColorAnimation { duration: 200 } }
                        border.width: here ? 0 : 1
                        border.color: Theme.c("#99ffffff")
                        antialiasing: false
                    }
                }
                Text { textFormat: Text.PlainText
                    anchors.centerIn: parent
                    visible: box.many
                    text: box.total
                    color: Theme.c("white")
                    font.family: "IBM Plex Sans"
                    font.pixelSize: Math.max(1, Math.round(box.s * 0.32))
                    font.weight: Font.Medium
                }
            }
        }

        Rectangle {
            id: tag
            readonly property string say: hole.menuOn ? ""
                : hole.busy ? (!hole.offered ? "looking for " + (hole.who || "devices") : hole.sent > 0 ? Math.round(hole.sent * 100) + "%  " + hole.who : "waiting for " + hole.who)
                : hole.note !== "" ? hole.note
                : hole.twin ? "keeps a copy"
                : hole.hovered && !hole.pulling && hole.files.length ? (hole.files.length === 1 ? "1 file" : hole.files.length + " files") : ""
            visible: say !== ""
            width: Math.min(win.width - 12, tagText.implicitWidth + 12)
            height: 18
            x: win.width - width - 6
            y: box.s + 6
            color: Theme.c("#000000")
            Text { textFormat: Text.PlainText
                id: tagText
                anchors.centerIn: parent
                width: Math.min(implicitWidth, tag.width - 12)
                elide: Text.ElideRight
                text: tag.say
                color: Theme.c("#ccffffff")
                font.family: "IBM Plex Sans"
                font.pixelSize: 11
                font.letterSpacing: 0.5
            }
        }

        Rectangle {
            id: list
            readonly property int rowH: 28
            visible: opacity > 0
            opacity: hole.menuOn ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 160; easing.type: Motion.fade } }
            width: win.width - 6
            height: head.height + hole.rows.length * rowH + 1
            x: win.width - width
            y: hole.size + 6 + (hole.menuOn ? 0 : -6)
            Behavior on y { NumberAnimation { duration: Motion.openMs; easing.type: Motion.fade } }
            color: Theme.c("#000000")
            Rectangle { width: 1; height: parent.height; color: Theme.c("#99ffffff") }
            Rectangle { y: parent.height - 1; width: parent.width; height: 1; color: Theme.c("#99ffffff") }
            HoverHandler { id: listMouse }
            Text { textFormat: Text.PlainText
                id: head
                x: 12; height: 26; width: parent.width - 24
                elide: Text.ElideMiddle
                verticalAlignment: Text.AlignVCenter
                text: hole.title
                color: Theme.c("#80ffffff")
                font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 0.5
            }
            Repeater {
                model: hole.rows
                Rectangle {
                    id: row
                    required property var modelData
                    required property int index
                    x: 1; y: head.height + index * list.rowH
                    width: list.width - 1; height: list.rowH
                    readonly property bool on: hole.sel === index
                    color: on ? Theme.c("#ffffff") : "transparent"
                    Behavior on color { ColorAnimation { duration: 90 } }
                    Text { textFormat: Text.PlainText
                        x: 11; width: parent.width - 22 - hint.implicitWidth; height: parent.height
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: row.modelData.text
                        color: row.on ? Theme.c("#000000") : Theme.c("#ffffff")
                        font.family: "IBM Plex Sans"; font.pixelSize: 12
                    }
                    Text { textFormat: Text.PlainText
                        id: hint
                        anchors { right: parent.right; rightMargin: 11; verticalCenter: parent.verticalCenter }
                        text: row.modelData.key || (hole.choosing && hole.keys && row.index < 9 ? String(row.index + 1) : "")
                        color: row.on ? Theme.c("#99000000") : Theme.c("#80ffffff")
                        font.family: "IBM Plex Mono"; font.pixelSize: 11
                    }
                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: hole.menuOn
                        onEntered: hole.sel = row.index
                        onExited: if (!hole.keys && hole.sel === row.index) hole.sel = -1
                        onClicked: row.modelData.run()
                    }
                }
            }
        }
    }
    readonly property string hot: Theme.c("#fe8019")

    // Square around the mouse
    PanelWindow {
        id: far
        readonly property real hx: win.screenW - hole.size / 2
        readonly property real hy: hole.size / 2
        readonly property real dist: Math.hypot(hole.mx - hx, hole.my - hy)
        visible: hole.linked && hole.fresh
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "blackhole-aim"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None

        Rectangle {
            id: aim
            readonly property int half: Math.round(Math.min(Settings.o.ringSize, 12 + far.dist * 0.06))
            visible: hole.linked && !hole.superHeld && far.dist > hole.size * 0.6
            x: Math.round(hole.mx) - half; y: Math.round(hole.my) - half
            width: half * 2; height: width
            color: "transparent"
            border.width: 1
            border.color: Theme.c("#ccffffff")
            antialiasing: false
        }
    }
}
