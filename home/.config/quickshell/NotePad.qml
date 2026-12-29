import QtQuick
import Quickshell
import Quickshell.Io
import "NoteFormat.js" as Fmt

Item {
    id: np
    property var host: null
    property bool live: false
    property bool showing: false
    property Item titleInput: null

    readonly property var kinds: [["new", "NEW NOTE"], ["today", "TODAY"]]
    property int kind: 0
    property alias title: draft.title
    readonly property bool blank: edit.text.trim() === "" && draft.title.trim() === ""
    readonly property int words: edit.text.split(/\s+/).filter(w => /[\w\u00c0-\uffff]/.test(w)).length
    property string note: ""
    property bool failed: false

    readonly property int barW: 560
    width: 80 + barW
    height: 160 + box.height
    visible: live || showing

    // Draft
    FileView {
        id: draftFile
        path: Quickshell.statePath("note-draft.json")
        printErrors: false
        blockLoading: true
        onAdapterUpdated: draftSave.restart()
        onLoaded: edit.text = draft.text
        JsonAdapter { id: draft; property string title: ""; property string text: "" }
    }
    Timer { id: draftSave; interval: 400; onTriggered: draftFile.writeAdapter() }

    // Opening
    function enter() {
        kind = 0
        note = ""
        failed = false
        focusBody()
        edit.cursorPosition = edit.length
    }
    function focusBody() { edit.forceActiveFocus() }
    function focusTitle() { if (titleInput) { titleInput.forceActiveFocus(); titleInput.cursorPosition = titleInput.length } }

    // Saving
    function save() {
        if (saver.running || closer.running) return
        if (blank) { failed = true; note = "Nothing to save yet"; return }
        failed = false
        note = "Saving…"
        saver.stdinEnabled = true
        saver.running = true
    }
    Process {
        id: saver
        command: ["python3", Quickshell.shellPath("note.py")]
        onStarted: {
            write(JSON.stringify({ kind: np.kinds[np.kind][0], title: draft.title, body: edit.text }))
            stdinEnabled = false
        }
        stdout: StdioCollector { id: saverOut }
        stderr: StdioCollector { id: saverErr }
        onExited: code => {
            if (code !== 0) {
                np.failed = true
                np.note = (saverErr.text.trim().split("\n").pop() || "could not save") + "  ·  your text is still here"
                np.host.sfxPlay("error")
                return
            }
            np.note = "Saved to " + saverOut.text.trim()
            edit.text = ""
            draft.title = ""
            draftSave.stop()
            draftFile.writeAdapter()
            np.host.sfxPlay("confirm")
            closer.start()
        }
    }
    Timer { id: closer; interval: 800; onTriggered: if (np.live) np.host.open = false }

    // Keys
    function commonKey(e) {
        const ctrl = e.modifiers & Qt.ControlModifier, alt = e.modifiers & Qt.AltModifier
        if (e.key === Qt.Key_Escape) { host.open = false; return true }
        if (ctrl && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_S)) { save(); return true }
        if (alt && e.key >= Qt.Key_1 && e.key < Qt.Key_1 + kinds.length) { kind = e.key - Qt.Key_1; return true }
        if (note !== "" && !saver.running && !closer.running && e.text.length > 0) { note = ""; failed = false }
        return false
    }
    function titleKey(e) {
        if (commonKey(e)) { e.accepted = true; return }
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Down || e.key === Qt.Key_Tab) { focusBody(); e.accepted = true }
    }
    function lineAt(pos) {
        const t = edit.text
        const a = t.lastIndexOf("\n", pos - 1) + 1
        let b = t.indexOf("\n", pos)
        if (b < 0) b = t.length
        return { start: a, end: b, text: t.slice(a, b) }
    }
    function wrap(mark) {
        const a = edit.selectionStart, b = edit.selectionEnd
        edit.insert(b, mark)
        edit.insert(a, mark)
        if (a === b) edit.cursorPosition = a + mark.length
        else edit.select(a + mark.length, b + mark.length)
    }
    function bodyKey(e) {
        if (commonKey(e)) { e.accepted = true; return }
        const ctrl = e.modifiers & Qt.ControlModifier, shift = e.modifiers & Qt.ShiftModifier
        const k = e.key
        if (ctrl && k === Qt.Key_B) { wrap("**"); e.accepted = true; return }
        if (ctrl && k === Qt.Key_I) { wrap("*"); e.accepted = true; return }
        const sel = edit.selectionStart !== edit.selectionEnd
        if ((k === Qt.Key_Return || k === Qt.Key_Enter) && !shift && !sel) {
            const l = lineAt(edit.cursorPosition)
            const r = Fmt.onEnter(l.text, edit.cursorPosition - l.start)
            if (!r) return
            if (r.clear) edit.remove(l.start, l.start + r.clear)
            else edit.insert(edit.cursorPosition, "\n" + r.next)
            e.accepted = true
            return
        }
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            const l = lineAt(edit.cursorPosition)
            e.accepted = true
            if (k === Qt.Key_Tab) edit.insert(Fmt.isList(l.text) ? l.start : edit.cursorPosition, "    ")
            else {
                const n = /^(\t| {1,4})/.exec(l.text)
                if (n) edit.remove(l.start, l.start + n[0].length); else focusTitle()
            }
            return
        }
        if (k === Qt.Key_Up && !shift && !ctrl && edit.cursorRectangle.y < 4) { focusTitle(); e.accepted = true }
    }

    // Lines from the title
    Line { x: 56; y: 61; width: 24; height: 2; fromEnd: true; shown: np.live; delay: 200 }
    Line { x: 55; y: 62; width: 2; height: 160 + 26 - 62; shown: np.live; delay: 200 }
    Line { x: 56; y: 160 + 25; width: 24; height: 2; fromEnd: true; shown: np.live; delay: 230 }

    // Save location
    TabRow {
        x: 80; y: 116
        live: np.live
        labels: np.kinds.map(k => k[1])
        current: np.kind
        onPicked: i => { np.kind = i; np.host.sfxPlay("click") }
    }

    // Writing area
    Box {
        id: box
        x: 80; y: 160
        width: np.barW
        height: 400
        shown: np.live
        slideX: -40
        delay: 220
        react: false
        focused: edit.activeFocus

        MouseArea { anchors.fill: parent; onClicked: np.focusBody() }

        Flickable {
            id: flick
            x: 20; y: 16
            width: parent.width - 40
            height: parent.height - 16 - 40
            contentWidth: width
            contentHeight: edit.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            interactive: contentHeight > height
            function follow(r) {
                if (r.y < contentY) contentY = r.y
                else if (r.y + r.height > contentY + height) contentY = r.y + r.height - height
            }

            TextEdit {
                id: paint
                width: edit.width
                readOnly: true
                enabled: false
                activeFocusOnPress: false
                textFormat: TextEdit.RichText
                wrapMode: edit.wrapMode
                font: edit.font
                tabStopDistance: edit.tabStopDistance
                text: Fmt.html(edit.text, Theme.light)
            }
            TextEdit {
                id: edit
                width: flick.width
                height: Math.max(implicitHeight, flick.height)
                textFormat: TextEdit.PlainText
                wrapMode: TextEdit.Wrap
                color: "transparent"
                selectedTextColor: "transparent"
                selectionColor: Theme.c("#4dffffff")
                selectByMouse: true
                persistentSelection: true
                readOnly: saver.running || closer.running
                font.family: "IBM Plex Mono"; font.pixelSize: 14
                tabStopDistance: 33.6
                onTextChanged: draft.text = text
                onCursorRectangleChanged: flick.follow(cursorRectangle)
                Keys.onPressed: e => np.bodyKey(e)
                cursorDelegate: Rectangle {
                    width: 2; color: Theme.c("white")
                    visible: edit.activeFocus
                    SequentialAnimation on opacity {
                        running: edit.activeFocus && np.live
                        loops: Animation.Infinite
                        PropertyAction { value: 1 }
                        PauseAnimation { duration: 530 }
                        PropertyAction { value: 0 }
                        PauseAnimation { duration: 530 }
                    }
                }
            }
            Text { textFormat: Text.PlainText
                visible: edit.text === "" && !closer.running
                text: "Write here…"
                color: Theme.c("#4dffffff")
                font: edit.font
            }
        }

        Rectangle { x: 20; y: parent.height - 34; width: parent.width - 40; height: 1; color: Theme.c("#33ffffff") }
        Text { textFormat: Text.PlainText
            x: 20; y: parent.height - 25
            width: parent.width - 40 - keysHint.width - 16
            elide: Text.ElideMiddle
            text: np.note !== "" ? np.note
                : (np.kind === 0 ? "New file in inbox" : "Adds to today's daily note") + (np.words > 0 ? "  ·  " + np.words + (np.words === 1 ? " word" : " words") : "")
            color: np.failed ? Theme.c("#fe8019") : np.note !== "" ? Theme.c("white") : Theme.c("#80ffffff")
            font.family: "IBM Plex Sans"; font.pixelSize: 11
        }
        Text { textFormat: Text.PlainText
            id: keysHint
            anchors.right: parent.right; anchors.rightMargin: 20
            y: parent.height - 25
            text: "CTRL + ENTER  save     ESC  keep draft"
            color: Theme.c("#80ffffff")
            font.family: "IBM Plex Sans"; font.pixelSize: 11
        }
    }
}
