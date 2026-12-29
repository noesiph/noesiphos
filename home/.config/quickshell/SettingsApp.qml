import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: app
    property var host: null
    property var keyViz: null
    property bool open: false

    IpcHandler {
        target: "settings"
        function toggle(): void { app.open = !app.open }
        function open(): void { app.open = true }
        function section(i: int): void { app.open = true; app.goSection(i) }
    }

    // Settings list
    readonly property var sections: [
        { name: "Panel & sounds", rows: [
            { k: "light", label: "White mode", hint: "SUPER + SHIFT + T; the apps follow", type: "toggle" },
            { k: "panelDim", label: "Background dim", hint: "how dark the screen gets behind the panel and overview", type: "slider", min: 0, max: 0.8, step: 0.05, unit: "%" },
            { k: "panelDrift", label: "Parallax drift", hint: "how far the panels slide away from the cursor", type: "slider", min: 0, max: 40, step: 2, unit: "px" },
            { k: "panelTilt", label: "3D tilt", hint: "0 keeps the panels pixel-sharp", type: "slider", min: 0, max: 12, step: 1, unit: "°" },
            { k: "listBob", label: "Launcher rows bobbing", hint: "0 = still (a bit lighter on the GPU)", type: "slider", min: 0, max: 8, step: 1, unit: "px" },
            { k: "sfxOn", label: "UI sounds", type: "toggle" },
            { k: "sfxVolume", label: "UI sound volume", type: "slider", min: 0, max: 1, step: 0.05, unit: "%" },
            { k: "sfxNav", label: "Navigation ticks", hint: "keyboard navigation and slider notches", type: "toggle" },
            { k: "sfxUi", label: "Click and toggle sounds", hint: "also screenshot, recording, open / close", type: "toggle" },
            { k: "sfxNotif", label: "Notification ping", type: "toggle" },
            { k: "sideVolume", label: "Volume and brightness line", hint: "left screen edge; scroll there to change the volume", type: "toggle" },
            { k: "volStep", label: "Volume per scroll tick", hint: "left screen edge, and SUPER + SHIFT + scroll on a window", type: "slider", min: 0.01, max: 0.1, step: 0.01, unit: "%" },
            { k: "songStrip", label: "Playing song at the bottom left", hint: "a small line in the window gap; off in fullscreen and gaming mode", type: "toggle" }
        ] },
        { name: "Cursor ring", rows: [
            { k: "ringOn", label: "Cursor ring", hint: "the square around the mouse while SUPER is held; the frame on a dragged window stays", type: "toggle" },
            { k: "ringHideCursor", label: "Hide cursor while SUPER is held", hint: "only with the cursor ring on", type: "toggle" },
            { k: "ringSize", label: "Size", type: "slider", min: 16, max: 60, step: 2, unit: "px", show2x: true },
            { k: "ringThick", label: "Line thickness", type: "slider", min: 1, max: 4, step: 1, unit: "px" },
            { k: "ringPopMs", label: "Pop-in time", hint: "0 = appears instantly", type: "slider", min: 0, max: 400, step: 20, unit: "ms" },
            { k: "scrollReverse", label: "Reverse scroll direction", type: "toggle" },
            { k: "ringGuides", label: "Edge lines when dragging a window", type: "toggle" },
            { k: "ringAxes", label: "Centre lines when dragging a window", type: "toggle" }
        ] },
        { name: "Windows", rows: [
            { k: "hlGapsIn", label: "Gap between windows", type: "slider", min: 0, max: 20, step: 1, unit: "px" },
            { k: "hlGapsOut", label: "Gap to the screen edge", type: "slider", min: 0, max: 40, step: 1, unit: "px" },
            { k: "focusCorners", label: "Corners on the active window", hint: "two thin corners that fly to the window you switch to", type: "toggle" },
            { k: "hlFrameLone", label: "Frame a lone window", hint: "one window alone sits like on a scratchpad", type: "toggle" },
            { k: "hlReelMain", label: "Main window width", hint: "SUPER + P layout", type: "slider", min: 0.4, max: 0.75, step: 0.05, unit: "%" },
            { k: "hlReelSide", label: "Side window height", hint: "SUPER + P layout; the rest shows the next window", type: "slider", min: 0.5, max: 1, step: 0.05, unit: "%" },
            { k: "hlDim", label: "Darken unused windows", hint: "dark mode", type: "slider", min: 0, max: 0.6, step: 0.05, unit: "%" },
            { k: "hlRounding", label: "Corner rounding", type: "slider", min: 0, max: 20, step: 1, unit: "px" },
            { k: "hlAnimations", label: "Animations", type: "toggle" },
            { k: "hlDodgePopout", label: "Call popout dodges the mouse", hint: "the pinned Discord call window (hold ALT to reach it)", type: "toggle" },
            { k: "emptyWsReadout", label: "Clock on empty workspaces", type: "toggle" },
            { k: "overviewLive", label: "Live previews in the overview", hint: "off = one still picture per window (lighter)", type: "toggle" },
            { k: "overviewCols", label: "Overview workspaces per row", type: "slider", min: 3, max: 10, step: 1, unit: "" },
            { k: "overviewTabCycles", label: "SUPER + Tab again picks the next window", hint: "off = it closes the overview", type: "toggle" }
        ] },
        { name: "Input", rows: [
            { k: "hlTrackpoint", label: "TrackPoint speed", type: "slider", min: -1, max: 1, step: 0.05, unit: "" },
            { k: "hlPointer", label: "Mouse and touchpad speed", type: "slider", min: -1, max: 1, step: 0.05, unit: "" },
            { k: "hlNaturalScroll", label: "Natural touchpad scrolling", type: "toggle" },
            { k: "swipeVolume", label: "Volume swipe speed", hint: "3 fingers up / down, 0 = off", type: "slider", min: 0, max: 3, step: 0.25, unit: "x" },
            { k: "hlRepeatDelay", label: "Key repeat delay", hint: "how long a held key waits before repeating", type: "slider", min: 150, max: 1000, step: 25, unit: "ms" },
            { k: "hlRepeatRate", label: "Key repeat rate", type: "slider", min: 10, max: 60, step: 1, unit: "/s" },
            { k: "hlZoomStep", label: "Zoom step", hint: "SUPER + ALT + scroll", type: "slider", min: 0.1, max: 1.5, step: 0.1, unit: "x" }
        ] },
        { name: "Notifications", rows: [
            { k: "notifCards", label: "Cards on the workspace squares", hint: "off = the square only blinks orange", type: "toggle" },
            { k: "notifCardSec", label: "Card stays for", type: "slider", min: 2, max: 20, step: 1, unit: "s" }
        ] },
        { name: "Tools", rows: [
            { k: "holeOn", label: "Black hole", hint: "drag files into the upper right corner, drag them out elsewhere", type: "toggle" },
            { k: "holeSize", label: "Black hole size", type: "slider", min: 60, max: 140, step: 10, unit: "px" },
            { k: "holeWeb", label: "Black hole takes web pictures", hint: "downloads a picture dragged from a page", type: "toggle" },
            { k: "timerMin", label: "Timer starts at", hint: "SUPER + SHIFT + N", type: "slider", min: 5, max: 90, step: 5, unit: "min" },
            { k: "timerSound", label: "Timer chime", hint: "SUPER + SHIFT + N", type: "toggle" },
            { k: "timerVolume", label: "Timer chime volume", type: "slider", min: 0.1, max: 1, step: 0.05, unit: "%" },
            { k: "timerRingSec", label: "Timer rings for", hint: "then stops by itself", type: "slider", min: 10, max: 300, step: 10, unit: "s" },
            { k: "timerRingThick", label: "Ripple line thickness", type: "slider", min: 0.5, max: 4, step: 0.5, unit: "px" },
            { k: "lyricRomaji", label: "Romaji under Japanese lyrics", hint: "SUPER + Y", type: "toggle" },
            { k: "lyricSize", label: "Lyrics text size", hint: "SUPER + Y", type: "slider", min: 14, max: 40, step: 1, unit: "px" },
            { k: "shotFreeze", label: "Freeze the screen while selecting", hint: "area screenshots", type: "toggle" },
            { k: "shotDim", label: "Dim outside the selection", type: "slider", min: 0, max: 0.8, step: 0.05, unit: "%" },
            { k: "emojiFollow", label: "Emoji picker opens", type: "choice", opts: [["pointer", "At the mouse"], ["window", "Above the window"]] },
            { k: "emojiStart", label: "Emoji picker first tab", type: "choice", opts: [["pinned", "Pinned"], ["recent", "Recent"], ["stickers", "Stickers"]] },
            { k: "stickerDir", label: "Sticker folder", hint: "SUPER + . , picture tab; made if it is not there", type: "text" }
        ] },
        { name: "Lock & battery", rows: [
            { k: "lockDim", label: "Lock screen dim", type: "slider", min: 0, max: 0.9, step: 0.05, unit: "%" },
            { k: "lockIdleSec", label: "Password bar returns to the clock after", type: "slider", min: 3, max: 30, step: 1, unit: "s" },
            { k: "lockTilt", label: "Lock screen 3D tilt", type: "slider", min: 0, max: 15, step: 1, unit: "°" },
            { k: "lowBattGrey", label: "Greyscale on low battery", type: "toggle" },
            { k: "lowBattPct", label: "Low battery means below", type: "slider", min: 5, max: 30, step: 1, unit: "% " }
        ] },
        { name: "Quick", rows: [
            { k: "@keys", label: "Key visualizer", hint: "the strip along the bottom", type: "toggle" },
            { k: "@lyrics", label: "Lyrics", hint: "SUPER + Y", type: "toggle" },
            { k: "@mic", label: "Mic input", hint: "Discord and every app use this one", type: "choice", opts: [["internal", "Laptop mic"], ["jack", "Earphone mic"]] },
            { k: "@reset", label: "Reset everything to defaults", hint: "press twice", type: "action", act: "Reset" }
        ] }
    ]

    property int secIdx: 0
    property int rowIdx: 0
    property string typing: ""
    property string confirm: ""
    readonly property var rows: sections[secIdx].rows

    // Read and write values
    function val(r) {
        if (!r) return undefined
        switch (r.k) {
        case "@keys": return !!(keyViz && keyViz.on)
        case "@lyrics": return !!(keyViz && keyViz.lyricsOn)
        case "@mic": return host ? host.micPort : ""
        }
        return Settings.o[r.k]
    }
    function decimals(step) { const s = String(step); return s.indexOf(".") < 0 ? 0 : s.length - s.indexOf(".") - 1 }
    function setVal(r, v) {
        switch (r.k) {
        case "@keys": if (keyViz && !!keyViz.on !== v) keyViz.toggle(); return
        case "@lyrics": if (keyViz) keyViz.lyricsOn = v; return
        case "@mic": if (host && host.micPort !== v) host.setMicPort(v); return
        }
        if (r.type === "slider") {
            v = Math.max(r.min, Math.min(r.max, Math.round(v / r.step) * r.step))
            v = Number(v.toFixed(decimals(r.step)))
        }
        if (Settings.o[r.k] !== v) Settings.o[r.k] = v
    }
    function fmt(r) {
        const v = val(r)
        if (r.type === "text") return v || ""
        if (r.type === "toggle") return v ? "ON" : "OFF"
        if (r.type === "choice") { const o = r.opts.find(x => x[0] === v); return o ? o[1] : "…" }
        if (r.type === "action") return ""
        if (v === undefined) return ""
        switch (r.unit) {
        case "%": return Math.round(v * 100) + "%"
        case "% ": return v + "%"
        case "px": return (r.show2x ? v * 2 : v) + " px"
        case "x": return v.toFixed(1) + "×"
        case "°": return v + "°"
        case "": return Number(v).toFixed(decimals(r.step))
        }
        return v + " " + r.unit
    }
    function frac(r) { const v = val(r); return (v - r.min) / (r.max - r.min) }

    function sfx(n) { if (host) host.sfxPlay(n) }
    function adjust(r, dir) {
        if (!r) return
        if (r.type === "slider") { setVal(r, val(r) + dir * r.step); sfx("detent") }
        else if (r.type === "toggle") act(r)
        else if (r.type === "choice") {
            const i = r.opts.findIndex(x => x[0] === val(r))
            setVal(r, r.opts[((i < 0 ? 0 : i) + dir + r.opts.length) % r.opts.length][0])
            sfx("click")
        }
    }
    function act(r) {
        if (!r) return
        if (r.type === "toggle") { const nv = !val(r); setVal(r, nv); sfx(nv ? "toggle_on" : "toggle_off") }
        else if (r.type === "choice") adjust(r, 1)
        else if (r.type === "text") { typing = r.k; sfx("click") }
        else if (r.type === "action") {
            if (r.k === "@reset") {
                if (confirm !== "@reset") { confirm = "@reset"; sfx("click"); return }
                confirm = ""; Settings.reset(); sfx("confirm")
            }
        }
    }
    function resetRow(r) {
        if (!r || r.k.charAt(0) === "@") return
        Settings.reset([r.k]); sfx("click")
    }
    function goSection(i) {
        const n = (i + sections.length) % sections.length
        if (n === secIdx) return
        secIdx = n; rowIdx = 0; confirm = ""; typing = ""; sfx("nav")
    }
    onOpenChanged: if (open) { confirm = ""; if (host) host.refreshMicPort() }

    // Window
    LazyLoader {
        active: app.open
        component: FloatingWindow {
            id: win
            title: "Rice Settings"
            color: Theme.c("#1c1c1c")
            implicitWidth: 980
            implicitHeight: 680
            minimumSize: Qt.size(760, 480)
            onClosed: app.open = false

            readonly property string mono: "Share Tech Mono"
            readonly property string sans: "IBM Plex Sans"
            readonly property color accent: Theme.c("#fe8019")

            Item {
                id: keys
                anchors.fill: parent
                focus: true
                Keys.onPressed: (e) => {
                    const r = app.rows[app.rowIdx]
                    const shift = e.modifiers & Qt.ShiftModifier
                    if (e.key === Qt.Key_Escape) app.open = false
                    else if (e.key === Qt.Key_Down || e.key === Qt.Key_J) { if (app.rowIdx < app.rows.length - 1) { app.rowIdx++; app.confirm = ""; app.sfx("nav") } }
                    else if (e.key === Qt.Key_Up || e.key === Qt.Key_K) { if (app.rowIdx > 0) { app.rowIdx--; app.confirm = ""; app.sfx("nav") } }
                    else if (e.key === Qt.Key_Right || e.key === Qt.Key_L) app.adjust(r, shift && r && r.type === "slider" ? 5 : 1)
                    else if (e.key === Qt.Key_Left || e.key === Qt.Key_H) app.adjust(r, shift && r && r.type === "slider" ? -5 : -1)
                    else if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) app.act(r)
                    else if (e.key === Qt.Key_Backtab || (e.key === Qt.Key_Tab && shift) || e.key === Qt.Key_PageUp) app.goSection(app.secIdx - 1)
                    else if (e.key === Qt.Key_Tab || e.key === Qt.Key_PageDown) app.goSection(app.secIdx + 1)
                    else if (e.key === Qt.Key_R) app.resetRow(r)
                    else return
                    e.accepted = true
                }
            }

            // Left
            Column {
                id: side
                x: 28; y: 28
                width: 210
                spacing: 4
                Text { textFormat: Text.PlainText
                    text: "SETTINGS"
                    color: Theme.c("#ffffff")
                    font.family: win.mono; font.pixelSize: 18; font.letterSpacing: 4
                }
                Text { textFormat: Text.PlainText
                    text: "EVERYTHING APPLIES LIVE"
                    color: Theme.c("#59ffffff")
                    font.family: win.mono; font.pixelSize: 9; font.letterSpacing: 2
                    bottomPadding: 22
                }
                Repeater {
                    model: app.sections
                    Item {
                        required property var modelData
                        required property int index
                        readonly property bool cur: index === app.secIdx
                        width: side.width; height: 36
                        Rectangle {
                            anchors.fill: parent
                            color: parent.cur ? Theme.c("#ffffff") : (secMa.containsMouse ? Theme.c("#14ffffff") : "transparent")
                        }
                        Rectangle { visible: parent.cur; width: 3; height: parent.height; color: win.accent }
                        Text { textFormat: Text.PlainText
                            x: 16; anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData.name.toUpperCase()
                            color: parent.cur ? Theme.c("#000000") : Theme.c("#b3ffffff")
                            font.family: win.mono; font.pixelSize: 12; font.letterSpacing: 2
                        }
                        MouseArea { id: secMa; anchors.fill: parent; hoverEnabled: true; onClicked: app.goSection(parent.index) }
                    }
                }
            }
            Rectangle { x: 262; y: 28; width: 1; height: parent.height - 56; color: Theme.c("#1fffffff") }

            // Right
            Item {
                id: pane
                x: 290; y: 28
                width: parent.width - x - 32
                height: parent.height - 56
                Text { textFormat: Text.PlainText
                    id: secTitle
                    text: app.sections[app.secIdx].name.toUpperCase()
                    color: win.accent
                    font.family: win.mono; font.pixelSize: 13; font.letterSpacing: 3
                }
                ListView {
                    id: list
                    y: 34
                    width: parent.width
                    height: parent.height - y
                    clip: true
                    spacing: 2
                    model: app.rows
                    currentIndex: app.rowIdx
                    highlightFollowsCurrentItem: false
                    boundsBehavior: Flickable.StopAtBounds
                    onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                    delegate: Item {
                        id: row
                        required property var modelData
                        required property int index
                        readonly property var r: modelData
                        readonly property bool cur: index === app.rowIdx
                        readonly property var v: { Settings.o; app.keyViz && app.keyViz.on; app.keyViz && app.keyViz.lyricsOn; app.host && app.host.micPort; return app.val(r) }
                        readonly property bool changed: r.k.charAt(0) !== "@" && !Settings.isDefault(r.k) && v !== undefined
                        x: 2
                        width: list.width - 4
                        height: r.hint ? 62 : 50

                        Rectangle {
                            anchors.fill: parent
                            color: row.cur ? Theme.c("#12ffffff") : (rowMa.containsMouse ? Theme.c("#08ffffff") : "transparent")
                            border.width: row.cur ? 1 : 0
                            border.color: Theme.c("#33ffffff")
                        }
                        Brackets { anchors.fill: parent; visible: row.cur; color: win.accent; len: 8 }
                        MouseArea {
                            id: rowMa
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { if (app.rowIdx !== row.index) { app.rowIdx = row.index; app.confirm = "" } }
                        }

                        Rectangle {
                            x: 6; anchors.verticalCenter: label.verticalCenter
                            width: 4; height: 4
                            color: win.accent
                            visible: row.changed
                        }
                        Text { textFormat: Text.PlainText
                            id: label
                            x: 18; y: row.r.hint ? 11 : (row.height - height) / 2
                            width: parent.width * 0.5
                            elide: Text.ElideRight
                            text: row.r.label
                            color: Theme.c("#ffffff")
                            font.family: win.sans; font.pixelSize: 14
                        }
                        Text { textFormat: Text.PlainText
                            x: 18; anchors.top: label.bottom; anchors.topMargin: 3
                            width: parent.width * 0.5
                            elide: Text.ElideRight
                            visible: !!row.r.hint
                            text: row.r.hint || ""
                            color: Theme.c("#66ffffff")
                            font.family: win.sans; font.pixelSize: 11
                        }

                        // Control on the right
                        Item {
                            id: ctl
                            anchors.right: parent.right; anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width * 0.42
                            height: 30

                            Item {
                                visible: row.r.type === "slider"
                                anchors.fill: parent
                                Text { textFormat: Text.PlainText
                                    id: num
                                    anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                    width: 70
                                    horizontalAlignment: Text.AlignRight
                                    text: row.v !== undefined ? app.fmt(row.r) : ""
                                    color: row.cur ? win.accent : Theme.c("#ffffff")
                                    font.family: win.mono; font.pixelSize: 12
                                }
                                Item {
                                    id: track
                                    anchors.left: parent.left; anchors.right: num.left; anchors.rightMargin: 14
                                    anchors.verticalCenter: parent.verticalCenter
                                    height: 24
                                    readonly property real f: row.r.type === "slider" && row.v !== undefined ? Math.max(0, Math.min(1, app.frac(row.r))) : 0
                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width; height: 2; color: Theme.c("#2effffff") }
                                    Rectangle { anchors.verticalCenter: parent.verticalCenter; width: parent.width * track.f; height: 2; color: Theme.c("#ffffff") }
                                    Rectangle {
                                        x: parent.width * track.f - 5; anchors.verticalCenter: parent.verticalCenter
                                        width: 10; height: 14
                                        color: drag.pressed || row.cur ? win.accent : Theme.c("#ffffff")
                                    }
                                    MouseArea {
                                        id: drag
                                        anchors.fill: parent
                                        anchors.margins: -6
                                        function setX(x) { app.setVal(row.r, row.r.min + Math.max(0, Math.min(1, (x - 6) / track.width)) * (row.r.max - row.r.min)) }
                                        onPressed: (m) => { app.rowIdx = row.index; setX(m.x) }
                                        onPositionChanged: (m) => { if (pressed) setX(m.x) }
                                        onReleased: app.sfx("detent")
                                        onWheel: (w) => { app.rowIdx = row.index; app.adjust(row.r, w.angleDelta.y > 0 ? 1 : -1) }
                                    }
                                }
                            }

                            Rectangle {
                                visible: row.r.type === "toggle"
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                width: 64; height: 26
                                color: row.v === true ? Theme.c("#ffffff") : "transparent"
                                border.width: 1; border.color: row.v === true ? Theme.c("#ffffff") : Theme.c("#4dffffff")
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: row.v === true ? "ON" : "OFF"
                                    color: row.v === true ? Theme.c("#000000") : Theme.c("#99ffffff")
                                    font.family: win.mono; font.pixelSize: 11; font.letterSpacing: 2
                                }
                                MouseArea { anchors.fill: parent; onClicked: { app.rowIdx = row.index; app.act(row.r) } }
                            }

                            Row {
                                visible: row.r.type === "choice"
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                spacing: 6
                                Repeater {
                                    model: row.r.type === "choice" ? row.r.opts : []
                                    Rectangle {
                                        required property var modelData
                                        readonly property bool on: row.v === modelData[0]
                                        width: ct.implicitWidth + 22; height: 26
                                        color: on ? Theme.c("#ffffff") : "transparent"
                                        border.width: 1; border.color: on ? Theme.c("#ffffff") : Theme.c("#4dffffff")
                                        Text { textFormat: Text.PlainText
                                            id: ct
                                            anchors.centerIn: parent
                                            text: parent.modelData[1].toUpperCase()
                                            color: parent.on ? Theme.c("#000000") : Theme.c("#99ffffff")
                                            font.family: win.mono; font.pixelSize: 11; font.letterSpacing: 1.5
                                        }
                                        MouseArea { anchors.fill: parent; onClicked: { app.rowIdx = row.index; app.setVal(row.r, parent.modelData[0]); app.sfx("click") } }
                                    }
                                }
                            }

                            Rectangle {
                                visible: row.r.type === "text"
                                anchors.fill: parent
                                color: "transparent"
                                border.width: 1; border.color: field.activeFocus ? win.accent : Theme.c("#4dffffff")
                                TextInput {
                                    id: field
                                    anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                                    verticalAlignment: TextInput.AlignVCenter
                                    clip: true
                                    maximumLength: 300
                                    color: Theme.c("#ffffff"); selectionColor: Theme.c("#ffffff"); selectedTextColor: Theme.c("#000000")
                                    font.family: win.mono; font.pixelSize: 12
                                    readonly property string stored: row.r.type === "text" ? String(row.v) : ""
                                    onStoredChanged: text = stored
                                    Component.onCompleted: text = stored
                                    readonly property bool wanted: row.r.type === "text" && app.typing === row.r.k
                                    onWantedChanged: if (wanted) { forceActiveFocus(); selectAll() }
                                    function keep() { const t = text.trim(); if (t) app.setVal(row.r, t); text = stored; app.sfx("confirm") }
                                    onActiveFocusChanged: if (activeFocus) { app.rowIdx = row.index; app.typing = row.r.k } else { text = stored; if (app.typing === row.r.k) app.typing = "" }
                                    Keys.onPressed: e => {
                                        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) keep()
                                        else if (e.key !== Qt.Key_Escape) return
                                        e.accepted = true
                                        keys.forceActiveFocus()
                                    }
                                }
                            }

                            Rectangle {
                                visible: row.r.type === "action"
                                readonly property bool armed: app.confirm === row.r.k
                                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                                width: at.implicitWidth + 26; height: 26
                                color: armed ? win.accent : (actMa.containsMouse ? Theme.c("#22ffffff") : "transparent")
                                border.width: 1; border.color: armed ? win.accent : Theme.c("#4dffffff")
                                Text { textFormat: Text.PlainText
                                    id: at
                                    anchors.centerIn: parent
                                    text: parent.armed ? "PRESS AGAIN" : (row.r.act || "").toUpperCase()
                                    color: parent.armed ? Theme.c("#000000") : Theme.c("#ffffff")
                                    font.family: win.mono; font.pixelSize: 11; font.letterSpacing: 1.5
                                }
                                MouseArea { id: actMa; anchors.fill: parent; hoverEnabled: true; onClicked: { app.rowIdx = row.index; app.act(row.r) } }
                            }
                        }
                    }
                }
            }
        }
    }
}
