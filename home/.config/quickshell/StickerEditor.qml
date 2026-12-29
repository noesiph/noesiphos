import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

PanelWindow {
    id: ed
    property var host: null
    property string file: ""
    readonly property string script: Quickshell.shellPath("stickers.sh")
    readonly property string tmp: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/qs-sticker-"

    property string mode: "text"
    property var strokes: []
    property int brush: 34
    property string brushColor: "#000000"
    property int picked: -1
    property bool changed: false
    property bool asked: false
    property string note: ""
    property int quality: 100
    property bool busy: false
    readonly property bool moving: film.frameCount > 1
    readonly property var palette: ["#000000", "#ffffff", "#ff2a2a", "#ffd400", "#2f7bff"]

    implicitWidth: 860; implicitHeight: 620
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sticker-edit"
    WlrLayershell.keyboardFocus: ed.host && ed.host.show ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive

    ListModel { id: texts }

    function touch() { changed = true; asked = false; stale() }
    function addText(x, y) {
        texts.append({ t: "", tx: x, ty: y, s: Math.round(stage.width / 6), c: "#ffffff", o: true, sx: 1, sy: 1 })
        picked = texts.count - 1
        entry.forceActiveFocus()
    }
    function pickText(i) { dropEmpty(i); picked = Math.min(i, texts.count - 1); entry.forceActiveFocus() }
    function dropEmpty(keep) { for (let i = texts.count - 1; i >= 0; i--) if (i !== keep && texts.get(i).t === "") { texts.remove(i); if (picked > i) picked--; else if (picked === i) picked = -1 } }
    function set(k, v) { if (picked >= 0) { texts.setProperty(picked, k, v); touch() } }
    function resize(d) { if (picked >= 0) set("s", Math.max(12, Math.min(600, Math.round(texts.get(picked).s * (d > 0 ? 1.08 : 0.925))))) }
    function stretch(k, v) { set(k, Math.max(0.2, Math.min(6, v))) }
    function thicker(d) { brush = Math.max(4, Math.min(200, brush + d * Math.max(2, Math.round(brush * 0.12)))) }
    function insert(e) { if (picked < 0) { mode = "text"; addText(stage.width / 2, stage.height * 0.85) } entry.insert(entry.cursorPosition, e); entry.forceActiveFocus() }
    function undo() { if (strokes.length) { strokes = strokes.slice(0, -1); paper.again(); touch() } }
    function setMode(m) { mode = m; if (m === "brush") { dropEmpty(-1); picked = -1; keys.forceActiveFocus() } else if (texts.count) pickText(texts.count - 1) }
    function leave() { if (changed && !asked) { asked = true; return } host.editing = "" }

    // Export
    property bool showResult: false
    property int job: 0
    function stale() { showResult = false; job++; if (quality < 100) soon.restart(); else soon.stop() }
    onQualityChanged: { asked = false; stale() }
    Timer { id: soon; interval: 220; onTriggered: ed.grab(false) }
    property bool finishing: false
    property bool sending: false
    function grab(final) {
        if (stroke.pressed && !final) { soon.restart(); return }
        if (maker.running) { if (!final) soon.restart(); return }
        const id = job
        const gif = moving, w = stage.width, h = stage.height
        stage.plain = true
        ;(gif ? ink : stage).grabToImage(r => {
            stage.plain = false
            if (!r.saveToFile(ed.tmp + "in.png")) { ed.fail("couldn't write the picture"); return }
            maker.id = id
            maker.gif = gif
            maker.command = gif ? [ed.script, "moving", ed.file, ed.tmp + "in.png", ed.tmp + "out.gif", String(w), String(h), String(ed.quality)]
                                : [ed.script, "degrade", ed.tmp + "in.png", ed.tmp + "out.png", String(ed.quality)]
            maker.running = true
        }, Qt.size(stage.width, stage.height))
    }
    function finish(send) {
        if (busy || base.status !== Image.Ready) return
        dropEmpty(-1); soon.stop(); busy = true; finishing = true; sending = send
        waitFree.restart()
    }
    Timer { id: waitFree; interval: 40; onTriggered: maker.running ? restart() : ed.grab(true) }
    function fail(s) { busy = false; finishing = false; note = s }
    Process {
        id: maker
        property int id: 0
        property bool gif: false
        stderr: StdioCollector { id: mErr }
        onExited: code => {
            if (code !== 0) return ed.fail(mErr.text.trim().split("\n")[0] || "the quality step failed")
            if (ed.finishing) {
                saver.command = [ed.script, "save", ed.tmp + (gif ? "out.gif" : "out.png"), Settings.o.stickerDir, words.text.trim()]
                saver.running = true
            } else if (id === ed.job) { result.n++; ed.showResult = true }
        }
    }
    Process {
        id: saver
        stdout: StdioCollector { id: sOut }
        stderr: StdioCollector { id: sErr }
        onExited: code => {
            const f = sOut.text.trim()
            if (code !== 0 || !f) return ed.fail(sErr.text.trim().split("\n")[0] || "couldn't save")
            const p = ed.host, s = ed.sending
            p.editing = ""
            if (s) p.sendSticker(f); else p.backTo()
        }
    }
    Component.onDestruction: Quickshell.execDetached(["rm", "-f", tmp + "in.png", tmp + "out.png", tmp + "out.gif"])

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onPressed: e => { if (ed.key(e)) e.accepted = true }
        Component.onCompleted: forceActiveFocus()
    }
    function key(e) {
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        if (e.key === Qt.Key_Escape) { leave(); return true }
        if (ctrl && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) { finish(true); return true }
        if (ctrl && e.key === Qt.Key_S) { finish(false); return true }
        if (ctrl && e.key === Qt.Key_Z && mode === "brush") { undo(); return true }
        return false
    }

    Box {
        anchors.fill: parent; anchors.margins: 10
        shown: true

        // Picture
        Item {
            id: frame
            x: 16; y: 16; width: 568; height: 568
            Rectangle { anchors.fill: parent; color: "transparent"; border.width: 1; border.color: Theme.c("#33ffffff") }
            Item {
                id: holder
                readonly property real k: Math.min((frame.width - 2) / stage.width, (frame.height - 2) / stage.height)
                x: Math.round((frame.width - stage.width * k) / 2); y: Math.round((frame.height - stage.height * k) / 2)
                transformOrigin: Item.TopLeft
                scale: k
                width: stage.width; height: stage.height

                Item {
                    id: stage
                    property bool plain: false
                    readonly property real nw: Math.max(1, base.implicitWidth)
                    readonly property real nh: Math.max(1, base.implicitHeight)
                    readonly property real f: Math.max(ed.moving ? 320 : 480, Math.min(ed.moving ? 640 : 1024, Math.max(nw, nh))) / Math.max(nw, nh)
                    width: Math.max(2, Math.round(nw * f)); height: Math.max(2, Math.round(nh * f))
                    clip: true

                    Image {
                        id: base
                        anchors.fill: parent
                        visible: !ed.moving
                        source: "file://" + ed.file.split("/").map(encodeURIComponent).join("/")
                        autoTransform: true; cache: false; smooth: true; mipmap: true
                        onStatusChanged: { if (status === Image.Error) ed.note = "can't read this picture"; if (status === Image.Ready) ed.brush = Math.round(stage.width / 16) }
                    }
                    AnimatedImage {
                        id: film
                        anchors.fill: parent
                        visible: ed.moving
                        source: /\.(gif|webp)$/i.test(ed.file) ? base.source : ""
                        cache: false; smooth: true
                        playing: !(ed.showResult && ed.quality < 100)
                    }
                    Item {
                    id: ink
                    anchors.fill: parent
                    Canvas {
                        id: paper
                        anchors.fill: parent
                        property bool all: true
                        property int from: 0
                        function again() { all = true; requestPaint() }
                        onAvailableChanged: again()
                        onCanvasSizeChanged: again()
                        function line(g, s, a) {
                            g.strokeStyle = s.c; g.fillStyle = s.c; g.lineWidth = s.w; g.lineCap = "round"; g.lineJoin = "round"
                            if (s.p.length < 4) { g.beginPath(); g.arc(s.p[0], s.p[1], s.w / 2, 0, 2 * Math.PI); g.fill(); return }
                            g.beginPath(); g.moveTo(s.p[a], s.p[a + 1])
                            for (let i = a + 2; i < s.p.length; i += 2) g.lineTo(s.p[i], s.p[i + 1])
                            g.stroke()
                        }
                        onPaint: {
                            const g = getContext("2d")
                            if (all) { g.reset(); for (const s of ed.strokes) line(g, s, 0); all = false }
                            if (stroke.now) { line(g, stroke.now, from); from = Math.max(0, stroke.now.p.length - 2) }
                        }
                    }
                    MouseArea {
                        id: stroke
                        anchors.fill: parent
                        cursorShape: ed.mode === "brush" ? Qt.CrossCursor : Qt.IBeamCursor
                        hoverEnabled: true
                        property var now: null
                        onPressed: m => {
                            if (ed.mode === "text") { ed.dropEmpty(-1); ed.addText(m.x, m.y); return }
                            ed.touch()
                            paper.from = 0; now = { c: ed.brushColor, w: ed.brush, p: [m.x, m.y] }; paper.requestPaint()
                        }
                        onPositionChanged: m => { if (now) { now.p.push(m.x, m.y); paper.requestPaint() } }
                        onReleased: { if (now) { const s = now; now = null; ed.strokes = ed.strokes.concat([s]); paper.again(); ed.touch() } }
                        onWheel: w => ed.mode === "brush" ? ed.thicker(w.angleDelta.y > 0 ? 1 : -1) : ed.resize(w.angleDelta.y)
                    }

                    Repeater {
                        model: texts
                        Item {
                            id: word
                            required property string t
                            required property real tx
                            required property real ty
                            required property int s
                            required property string c
                            required property bool o
                            required property real sx
                            required property real sy
                            required property int index
                            readonly property bool mine: ed.picked === index
                            readonly property int rim: Math.max(1, Math.round(s * 0.06))
                            width: Math.max(s * 0.5, face.implicitWidth * sx); height: face.implicitHeight * sy
                            x: Math.round(tx - width / 2); y: Math.round(ty - height / 2)

                            Item {
                                visible: word.o && word.t !== ""
                                anchors.fill: parent; anchors.margins: -word.rim * 2
                                layer.enabled: visible
                                layer.effect: MultiEffect { brightness: word.c === "#000000" ? 1 : -1 }
                                Repeater {
                                    model: word.o && word.t !== "" ? 16 : 0
                                    Letters {
                                        required property int index
                                        x: word.rim * 2 + (word.width - implicitWidth * word.sx) / 2 + Math.cos(index * Math.PI / 8) * word.rim
                                        y: word.rim * 2 + Math.sin(index * Math.PI / 8) * word.rim
                                        text: word.t; font.pixelSize: word.s; color: word.c; sx: word.sx; sy: word.sy
                                    }
                                }
                            }
                            Letters { id: face; x: (word.width - implicitWidth * word.sx) / 2; text: word.t; font.pixelSize: word.s; color: word.c; sx: word.sx; sy: word.sy }
                            Rectangle {
                                visible: word.mine && !stage.plain && ed.mode === "text"
                                anchors.fill: parent; anchors.margins: -4 / holder.k
                                color: "transparent"; border.width: 1.5 / holder.k; border.color: "#fe8019"
                            }
                            MouseArea {
                                anchors.fill: parent
                                enabled: ed.mode === "text"
                                cursorShape: Qt.SizeAllCursor
                                property real px: 0
                                property real py: 0
                                onPressed: m => { px = m.x; py = m.y; if (!word.mine) ed.pickText(word.index); else entry.forceActiveFocus() }
                                onPositionChanged: m => { if (pressed && word.mine) {
                                    ed.set("tx", Math.max(0, Math.min(stage.width, word.tx + m.x - px)))
                                    ed.set("ty", Math.max(0, Math.min(stage.height, word.ty + m.y - py)))
                                } }
                                onWheel: w => { if (word.mine) ed.resize(w.angleDelta.y) }
                            }
                            Repeater {
                                model: word.mine && word.t !== "" && ed.mode === "text" ? [[1, 0], [-1, 0], [0, 1], [0, -1]] : []
                                Rectangle {
                                    id: grip
                                    required property var modelData
                                    readonly property int dx: modelData[0]
                                    readonly property int dy: modelData[1]
                                    readonly property real gap: 4 / holder.k
                                    visible: !stage.plain
                                    width: (dx ? 8 : 26) / holder.k; height: (dx ? 26 : 8) / holder.k
                                    x: Math.max(-word.x, Math.min(stage.width - word.x - width, word.width / 2 + dx * (word.width / 2 + gap) - width / 2))
                                    y: Math.max(-word.y, Math.min(stage.height - word.y - height, word.height / 2 + dy * (word.height / 2 + gap) - height / 2))
                                    color: "#fe8019"
                                    MouseArea {
                                        anchors.fill: parent; anchors.margins: -7 / holder.k
                                        cursorShape: grip.dx ? Qt.SizeHorCursor : Qt.SizeVerCursor
                                        preventStealing: true
                                        property var at: null
                                        onPressed: m => { const p = mapToItem(stage, m.x, m.y); at = { x: p.x, y: p.y, w: word.width, h: word.height, tx: word.tx, ty: word.ty, sx: word.sx, sy: word.sy } }
                                        onPositionChanged: m => {
                                            if (!pressed || !at) return
                                            const p = mapToItem(stage, m.x, m.y)
                                            if (grip.dx) {
                                                ed.stretch("sx", at.sx * (at.w + (p.x - at.x) * grip.dx) / at.w)
                                                ed.set("tx", at.tx + grip.dx * (at.w * word.sx / at.sx - at.w) / 2)
                                            } else {
                                                ed.stretch("sy", at.sy * (at.h + (p.y - at.y) * grip.dy) / at.h)
                                                ed.set("ty", at.ty + grip.dy * (at.h * word.sy / at.sy - at.h) / 2)
                                            }
                                        }
                                        onDoubleClicked: { at = null; ed.set(grip.dx ? "sx" : "sy", 1) }
                                    }
                                }
                            }
                        }
                    }
                    }
                }
                Rectangle {
                    visible: ed.mode === "brush" && stroke.containsMouse
                    x: stroke.mouseX - width / 2; y: stroke.mouseY - height / 2
                    width: ed.brush; height: width; radius: width / 2
                    color: "transparent"; border.width: 1.5 / holder.k; border.color: "#fe8019"
                }
                Image {
                    id: result
                    property int n: 0
                    anchors.fill: parent
                    visible: ed.showResult && ed.quality < 100 && !maker.gif
                    source: n && !maker.gif ? "file://" + ed.tmp + "out.png?" + n : ""
                    cache: false; smooth: true; mipmap: true
                }
                AnimatedImage {
                    anchors.fill: parent
                    visible: ed.showResult && ed.quality < 100 && maker.gif
                    source: visible ? "file://" + ed.tmp + "out.gif?" + result.n : ""
                    cache: false; smooth: true
                }
            }
        }

        // Controls
        Column {
            x: 600; y: 16; width: 224
            spacing: 12
            Row {
                spacing: 6
                StickerButton { width: 109; label: "TEXT"; on: ed.mode === "text"; onHit: ed.setMode("text") }
                StickerButton { width: 109; label: "BRUSH"; on: ed.mode === "brush"; onHit: ed.setMode("brush") }
            }
            Item {
                width: parent.width; height: 220
                Column {
                    visible: ed.mode === "text"
                    width: parent.width; spacing: 10
                    Rectangle {
                        width: parent.width; height: 84
                        color: Theme.c("#000000")
                        border.width: 1; border.color: entry.activeFocus && ed.picked >= 0 ? Theme.c("#ffffff") : Theme.c("#4dffffff")
                        clip: true
                        TextEdit {
                            id: entry
                            anchors.fill: parent; anchors.margins: 10
                            textFormat: TextEdit.PlainText
                            enabled: ed.picked >= 0
                            wrapMode: TextEdit.Wrap
                            color: Theme.c("#ffffff"); selectionColor: Theme.c("#ffffff"); selectedTextColor: Theme.c("#000000")
                            font.family: "Anton"; font.pixelSize: 20
                            onTextChanged: if (ed.picked >= 0 && texts.get(ed.picked).t !== text) ed.set("t", text)
                            Keys.onPressed: e => { if (ed.key(e)) e.accepted = true }
                        }
                        Text { textFormat: Text.PlainText
                            anchors.fill: entry; wrapMode: Text.Wrap
                            visible: entry.text === ""
                            text: ed.picked >= 0 ? "TYPE HERE" : "CLICK THE PICTURE TO PUT TEXT THERE"
                            color: Theme.c("#66ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1
                        }
                    }
                    Bar { width: parent.width; label: "SIZE"; enabled: ed.picked >= 0; from: 12; to: 400; value: ed.pickedSize; onMoved: v => ed.set("s", v) }
                    Row {
                        spacing: 14
                        enabled: ed.picked >= 0
                        Bar { width: 105; label: "WIDTH"; unit: "%"; from: 20; to: 400; value: ed.pickedW; onMoved: v => ed.stretch("sx", v / 100) }
                        Bar { width: 105; label: "HEIGHT"; unit: "%"; from: 20; to: 400; value: ed.pickedH; onMoved: v => ed.stretch("sy", v / 100) }
                    }
                    Row {
                        spacing: 6
                        enabled: ed.picked >= 0
                        StickerButton { width: 70; label: "EMOJI"; onHit: ed.host.open() }
                        StickerButton { width: 78; label: "OUTLINE"; on: ed.pickedOutline; onHit: ed.set("o", !ed.pickedOutline) }
                        StickerButton { width: 64; label: "DELETE"; onHit: { const i = ed.picked; ed.picked = -1; texts.remove(i); ed.touch() } }
                    }
                }
                Column {
                    visible: ed.mode === "brush"
                    width: parent.width; spacing: 10
                    Bar { width: parent.width; label: "THICKNESS"; from: 4; to: 200; value: ed.brush; onMoved: v => ed.brush = v }
                    Row {
                        spacing: 6
                        enabled: ed.strokes.length > 0
                        StickerButton { width: 109; label: "UNDO"; onHit: ed.undo() }
                        StickerButton { width: 109; label: "CLEAR"; onHit: { ed.strokes = []; paper.again(); ed.touch() } }
                    }
                }
            }
            Row {
                spacing: 8
                Repeater {
                    model: ed.palette
                    Rectangle {
                        required property string modelData
                        readonly property bool on: modelData === (ed.mode === "brush" ? ed.brushColor : ed.pickedColor)
                        width: 38; height: 30
                        color: modelData
                        border.width: on ? 3 : 1; border.color: on ? Theme.c("#fe8019") : Theme.c("#80ffffff")
                        MouseArea { anchors.fill: parent; onClicked: ed.mode === "brush" ? ed.brushColor = parent.modelData : ed.set("c", parent.modelData) }
                    }
                }
            }
            Item {
                width: parent.width; height: 44
                Text { textFormat: Text.PlainText; text: "KEYWORDS TO FIND IT"; color: Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 }
                Rectangle {
                    y: 18; width: parent.width; height: 26
                    color: Theme.c("#000000")
                    border.width: 1; border.color: words.activeFocus ? Theme.c("#ffffff") : Theme.c("#4dffffff")
                    TextInput {
                        id: words
                        anchors.fill: parent; anchors.leftMargin: 8; anchors.rightMargin: 8
                        verticalAlignment: TextInput.AlignVCenter
                        clip: true
                        maximumLength: 80
                        text: ed.file.slice(ed.file.lastIndexOf("/") + 1).replace(/(-\d+)?\.[^.]+$/, "")
                        color: Theme.c("#ffffff"); selectionColor: Theme.c("#ffffff"); selectedTextColor: Theme.c("#000000")
                        font.family: "IBM Plex Sans"; font.pixelSize: 13
                        onTextEdited: { ed.changed = true; ed.asked = false }
                        Keys.onPressed: e => { if (ed.key(e)) e.accepted = true }
                    }
                }
            }
            Bar { width: parent.width; label: "QUALITY"; unit: "%"; from: 0; to: 100; value: ed.quality; onMoved: v => { if (!ed.busy) ed.quality = v } }
            Text { textFormat: Text.PlainText
                width: parent.width; height: 34; wrapMode: Text.Wrap
                text: ed.note ? ed.note : ed.busy ? "SAVING…" : ed.asked ? "NOT SAVED. ESC AGAIN TO THROW IT AWAY" : ed.moving && maker.running ? "WORKING ON " + film.frameCount + " FRAMES…" : ""
                color: Theme.c("#fe8019"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 0.5
            }
            StickerButton { width: parent.width; height: 36; on: true; enabled: !ed.busy; label: "SAVE + SEND   CTRL + ENTER"; onHit: ed.finish(true) }
            Row {
                spacing: 6
                StickerButton { width: 109; enabled: !ed.busy; label: "SAVE  CTRL+S"; onHit: ed.finish(false) }
                StickerButton { width: 109; hot: ed.asked; label: ed.asked ? "SURE?" : "CLOSE"; onHit: ed.leave() }
            }
        }
    }

    property int rev: 0
    Connections { target: texts; function onDataChanged() { ed.rev++ } function onCountChanged() { ed.rev++ } }
    readonly property var chosen: { rev; return picked >= 0 && picked < texts.count ? texts.get(picked) : null }
    readonly property int pickedSize: { rev; return chosen ? chosen.s : 12 }
    readonly property int pickedW: { rev; return chosen ? Math.round(chosen.sx * 100) : 100 }
    readonly property int pickedH: { rev; return chosen ? Math.round(chosen.sy * 100) : 100 }
    readonly property bool pickedOutline: { rev; return chosen ? chosen.o : false }
    readonly property string pickedColor: { rev; return chosen ? chosen.c : "" }
    onPickedChanged: { const t = picked >= 0 && picked < texts.count ? texts.get(picked).t : ""; if (entry.text !== t) { entry.text = t; entry.cursorPosition = t.length } }

    component Letters: Text {
        textFormat: Text.PlainText
        horizontalAlignment: Text.AlignHCenter
        lineHeight: 0.85
        property real sx: 1
        property real sy: 1
        transform: Scale { xScale: sx; yScale: sy }
        font.family: "Anton"
    }
    component Bar: Item {
        id: bar
        property string label: ""
        property string unit: ""
        property int from: 0
        property int to: 100
        property int value: 0
        signal moved(int v)
        height: 38
        opacity: enabled ? 1 : 0.35
        Text { textFormat: Text.PlainText; text: bar.label; color: Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 1 }
        Text { textFormat: Text.PlainText; anchors.right: parent.right; text: bar.value + bar.unit; color: Theme.c("#ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11 }
        readonly property real f: Math.max(0, Math.min(1, (value - from) / (to - from)))
        Rectangle { y: 27; width: parent.width; height: 2; color: Theme.c("#2effffff") }
        Rectangle { y: 27; width: parent.width * bar.f; height: 2; color: Theme.c("#ffffff") }
        Rectangle { x: (parent.width - 10) * bar.f; y: 21; width: 10; height: 14; color: barMa.pressed ? Theme.c("#fe8019") : Theme.c("#ffffff") }
        MouseArea {
            id: barMa
            x: 0; y: 16; width: parent.width; height: 24
            function at(x) { bar.moved(Math.round(bar.from + Math.max(0, Math.min(1, (x - 5) / (width - 10))) * (bar.to - bar.from))) }
            onPressed: m => at(m.x)
            onPositionChanged: m => { if (pressed) at(m.x) }
            onWheel: w => bar.moved(Math.max(bar.from, Math.min(bar.to, bar.value + (w.angleDelta.y > 0 ? 5 : -5))))
        }
    }

    IpcHandler {
        target: "stickeredit"
        function text(x: real, y: real, t: string): void { ed.dropEmpty(-1); ed.addText(x * stage.width, y * stage.height); entry.text = t }
        function quality(q: int): void { ed.quality = q }
        function state(): string { return [ed.mode, texts.count, ed.strokes.length, ed.quality, ed.showResult, ed.picked, stage.width + "x" + stage.height, ed.pickedW + "x" + ed.pickedH + "%", words.text, entry.text, ed.note].join(" | ") }
    }
}
