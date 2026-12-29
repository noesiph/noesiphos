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
    readonly property bool alive: live && (files.length > 0 || near || peeking || pulling || fetching > 0 || note !== "")
    readonly property bool opened: near || peeking || pulling || hovered
    readonly property bool linked: live && (near || peeking || pulling)
    readonly property bool twin: pulling && superHeld
    readonly property rect area: Qt.rect(win.screenW - box.s, 0, box.s, box.s)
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
    onFilesChanged: if (loaded) store.setText(JSON.stringify(files))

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
        function peek(): void { if (hole.live) { hole.peeking = true; peekEnd.restart() } }
        function unpeek(): void { hole.peeking = false }
        function state(): string { return hole.files.length + " files, loaded " + hole.loaded + ", shown " + hole.alive + ", hidden " + hole.hidden + ", super seen " + (hole.superUp > 0) }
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
        implicitWidth: Math.max(hole.size + 16, 190)
        implicitHeight: hole.size + 40
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "blackhole"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {
            x: win.width - width
            y: 0
            width: Math.max(4, box.s)
            height: width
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
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            property real px: 0
            property real py: 0
            onContainsMouseChanged: { if (!hole.pulling) hole.hovered = containsMouse; if (containsMouse) hole.check() }
            onPressed: m => {
                px = m.x; py = m.y
                if (m.button === Qt.RightButton) hole.empty()
            }
            onPositionChanged: m => {
                if ((pressedButtons & Qt.LeftButton) && !hole.pulling && hole.files.length && Math.abs(m.x - px) + Math.abs(m.y - py) > 6)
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
            readonly property color line: kick > 0.05 ? hole.hot : Theme.c("#99ffffff")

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
            readonly property string say: hole.note !== "" ? hole.note
                : hole.twin ? "keeps a copy"
                : hole.hovered && !hole.pulling && hole.files.length ? (hole.files.length === 1 ? "1 file" : hole.files.length + " files") : ""
            visible: say !== ""
            width: tagText.implicitWidth + 12
            height: 18
            x: win.width - width - 6
            y: box.s + 6
            color: Theme.c("#000000")
            Text { textFormat: Text.PlainText
                id: tagText
                anchors.centerIn: parent
                text: tag.say
                color: Theme.c("#ccffffff")
                font.family: "IBM Plex Sans"
                font.pixelSize: 11
                font.letterSpacing: 0.5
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
