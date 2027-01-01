import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Mpris
import Quickshell.Hyprland

Scope {
    id: kv
    PersistentProperties { id: keep; reloadableId: "keyviz"; property bool on: false; property bool lyrics: false }
    property alias on: keep.on
    property bool locked: false
    property int stripH: 78
    property bool tagHidden: false

    function toggle() { on = !on }
    IpcHandler {
        target: "keyviz"
        function toggle(): void { kv.toggle() }
        function lyrics(): void { kv.lyricsOn = !kv.lyricsOn }
    }

    // Lyric mode
    property alias lyricsOn: keep.lyrics
    readonly property bool shown: on || lyricsOn
    readonly property var player: {
        const ps = Mpris.players.values
        let any = null
        for (const p of ps) {
            const id = String(p.identity + " " + p.dbusName).toLowerCase()
            if (id.indexOf("spotify") >= 0) return p
            if (!any && p.isPlaying) any = p
        }
        return any
    }
    readonly property string songKey: player ? player.trackArtist + "\n" + player.trackTitle : ""
    property var lines: []
    property var romaji: []
    property string lyricState: ""
    property real pos: 0
    onSongKeyChanged: fetchLyrics()
    onLyricsOnChanged: if (lyricsOn && lines.length === 0) fetchLyrics()
    function fetchLyrics() {
        lines = []; romaji = []
        romajiProc.running = false
        if (!lyricsOn || !player || !player.trackTitle) { lyricState = ""; return }
        lyricState = "loading"
        lyricProc.running = false
        lyricProc.command = ["sh", Quickshell.shellPath("lyrics.sh"), Track.line(player.trackArtist), Track.line(player.trackTitle),
                             Track.line(player.trackAlbum), String(Math.round(player.length || 0))]
        lyricProc.running = true
    }
    Process {
        id: lyricProc
        stdout: StdioCollector {
            onStreamFinished: {
                let d = null
                try { d = JSON.parse(text) } catch (e) {}
                if (Array.isArray(d)) d = d.find(x => x.syncedLyrics) || d[0] || null
                const out = []
                const src = d && d.syncedLyrics ? d.syncedLyrics : ""
                for (const l of src.split("\n")) {
                    const m = l.match(/^\[(\d+):(\d+(?:\.\d+)?)\](.*)$/)
                    if (m) out.push({ t: parseInt(m[1]) * 60 + parseFloat(m[2]), text: m[3].trim() })
                }
                kv.lines = out
                kv.readRomaji()
                kv.lyricState = out.length ? "ok" : (d && d.instrumental ? "instrumental" : (d && d.plainLyrics ? "plain" : "none"))
            }
        }
    }
    function readRomaji() {
        if (!Settings.o.lyricRomaji || romaji.length || !lines.some(l => /[\u3041-\u30fa]/.test(l.text))) return
        romajiProc.command = [Quickshell.shellPath("romaji.py"), JSON.stringify(lines.map(l => l.text))]
        romajiProc.running = true
    }
    Connections { target: Settings.o; function onLyricRomajiChanged() { kv.readRomaji() } }
    Process {
        id: romajiProc
        stdout: StdioCollector {
            onStreamFinished: {
                let r = []
                try { r = JSON.parse(text) } catch (e) {}
                if (r.length === kv.lines.length) kv.romaji = r
            }
        }
    }
    readonly property string lyricRomaji: Settings.o.lyricRomaji && lyric !== "" && lyricState === "ok" && lineIdx >= 0 ? romaji[lineIdx] || "" : ""
    Timer {
        interval: 250; repeat: true; triggeredOnStart: true
        running: kv.lyricsOn && !!kv.player && kv.player.isPlaying && kv.lines.length > 0
        onTriggered: { kv.player.positionChanged(); kv.pos = kv.player.position }
    }
    readonly property int lineIdx: {
        let i = -1
        for (let j = 0; j < lines.length; j++) { if (lines[j].t <= pos + 0.15) i = j; else break }
        return i
    }
    readonly property string lyric: {
        if (!lyricsOn) return ""
        if (!player || !player.trackTitle) return ""
        if (lyricState === "loading") return ""
        if (lyricState === "instrumental") return "♪ instrumental"
        if (lyricState === "plain") return "no synced lyrics"
        if (lyricState === "none") return "no lyrics found"
        if (lineIdx < 0) return "♪"
        return lines[lineIdx].text || "♪"
    }
    // Reading the keyboard
    property var held: ({})
    property bool soloMod: false
    readonly property var modName: ({
        LEFTMETA: "SUPER", RIGHTMETA: "SUPER", LEFTCTRL: "CTRL", RIGHTCTRL: "CTRL",
        LEFTALT: "ALT", RIGHTALT: "ALTGR", LEFTSHIFT: "SHIFT", RIGHTSHIFT: "SHIFT"
    })
    readonly property var modOrder: ["SUPER", "CTRL", "ALT", "ALTGR", "SHIFT"]
    readonly property var typeKeys: ({
        MINUS: "-", EQUAL: "=", LEFTBRACE: "[", RIGHTBRACE: "]", SEMICOLON: ";", APOSTROPHE: "'", GRAVE: "`",
        BACKSLASH: "\\", COMMA: ",", DOT: ".", SLASH: "/", SPACE: "SPACE", BACKSPACE: "BKSP", KPASTERISK: "*",
        KPMINUS: "-", KPPLUS: "+", KPDOT: ".", KPSLASH: "/", "102ND": "<"
    })
    readonly property var nice: ({
        ENTER: "ENTER", KPENTER: "ENTER", ESC: "ESC", TAB: "TAB", UP: "↑", DOWN: "↓", LEFT: "←", RIGHT: "→",
        PAGEUP: "PGUP", PAGEDOWN: "PGDN", HOME: "HOME", END: "END", INSERT: "INS", DELETE: "DEL",
        SYSRQ: "PRTSC", PRINT: "PRTSC", CAPSLOCK: "CAPS", BACKSPACE: "BKSP", SPACE: "SPACE",
        VOLUMEUP: "VOL +", VOLUMEDOWN: "VOL -", MUTE: "MUTE", MICMUTE: "MIC MUTE",
        BRIGHTNESSUP: "BRIGHT +", BRIGHTNESSDOWN: "BRIGHT -", PLAYPAUSE: "PLAY/PAUSE",
        NEXTSONG: "NEXT", PREVIOUSSONG: "PREV", COMPOSE: "MENU", MENU: "MENU"
    })
    function label(k) {
        if (nice[k] !== undefined) return nice[k]
        if (typeKeys[k] !== undefined) return typeKeys[k]
        if (k.indexOf("KP") === 0 && k.length === 3) return k.charAt(2)
        return k
    }
    function isTyping(k) {
        return /^[A-Z0-9]$/.test(k) || typeKeys[k] !== undefined || /^KP[0-9]$/.test(k)
    }

    readonly property bool listen: on && !locked
    onListenChanged: { keyProc.stdinEnabled = listen; if (listen) keyProc.running = true }
    Component.onCompleted: if (listen) keyProc.running = true
    Process {
        id: keyProc
        stdinEnabled: true
        command: ["sudo", "-n", "-u", "nobody", "-g", "input", "/usr/local/bin/rice-keys"]
        stdout: SplitParser {
            onRead: line => {
                const m = line.match(/^([A-Z0-9_]+) (pressed|released)$/)
                if (m && kv.listen) kv.key(m[1], m[2] === "pressed")
            }
        }
        onExited: code => { kv.held = ({}); kv.soloMod = false; if (code === 0 && kv.listen) { stdinEnabled = true; running = true } }
    }

    function key(k, down) {
        const mod = modName[k]
        if (mod) {
            const h = Object.assign({}, held)
            if (down) { h[mod] = true; soloMod = Object.keys(held).length === 0 }
            else {
                delete h[mod]
                if (soloMod && mod !== "SHIFT") show([mod])
                soloMod = false
            }
            held = h
            if (Object.keys(h).length === 0) chainMods = ""
            return
        }
        if (!down) return
        soloMod = false
        if (k === "TYPE") { typed(k); return }
        const mods = modOrder.filter(x => held[x])
        const chord = mods.some(x => x !== "SHIFT")
        if (!chord && isTyping(k)) { typed(k); return }
        const mk = mods.join("+")
        if (chord && mk === chainMods && combos.count > 0) {
            const i = combos.count - 1
            const keys = mods.concat([label(k)])
            const text = keys.join("+")
            if (combos.get(i).text === text) combos.setProperty(i, "times", combos.get(i).times + 1)
            else { combos.setProperty(i, "text", text); combos.setProperty(i, "keys", JSON.stringify(keys)); combos.setProperty(i, "times", 1) }
            combos.setProperty(i, "born", Date.now())
            lastShow = Date.now()
            return
        }
        chainMods = chord ? mk : ""
        show(mods.concat([label(k)]))
    }
    property string chainMods: ""

    // What is on screen
    ListModel { id: combos }
    property alias combos: combos
    property int serial: 0
    property real lastShow: 0
    function show(keys) {
        const text = keys.join("+")
        const now = Date.now()
        if (combos.count > 0) {
            const last = combos.get(combos.count - 1)
            if (last.text === text && now - lastShow < 2500) {
                combos.setProperty(combos.count - 1, "times", last.times + 1)
                combos.setProperty(combos.count - 1, "born", now)
                lastShow = now
                return
            }
        }
        combos.append({ text: text, keys: JSON.stringify(keys), times: 1, born: now, sid: ++serial })
        while (combos.count > 4) combos.remove(0)
        lastShow = now
        typingIdle.restart()
    }
    Timer {
        interval: 250; repeat: true
        running: combos.count > 0
        onTriggered: {
            const now = Date.now()
            while (combos.count > 0 && now - combos.get(0).born > 3200) combos.remove(0)
        }
    }

    ListModel { id: ticks }
    property alias ticks: ticks
    property int tickSerial: 0
    property bool typing: false
    function typed(k) {
        if (k === "BACKSPACE") { if (ticks.count > 0) ticks.remove(ticks.count - 1) }
        else {
            ticks.append({ gap: k === "SPACE", sid: ++tickSerial })
            while (ticks.count > 24) ticks.remove(0)
        }
        typing = true
        typingIdle.restart()
    }
    Timer { id: typingIdle; interval: 1400; onTriggered: { kv.typing = false; ticksClear.restart() } }
    Timer { id: ticksClear; interval: 300; onTriggered: if (!kv.typing) ticks.clear() }

    PanelWindow {
        id: win
        visible: kv.shown
        anchors { bottom: true; left: true; right: true }
        implicitHeight: kv.stripH + 30
        exclusiveZone: kv.stripH
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "keyviz"
        mask: Region {}

        KeyVizStrip { anchors.fill: parent; anchors.topMargin: 30; src: kv; visible: !kv.overPanel }
    }

    property bool panelOpen: false
    property bool overPanel: false
    onPanelOpenChanged: { if (panelOpen) overTimer.restart(); else { overTimer.stop(); overPanel = false } }
    Timer { id: overTimer; interval: 60; onTriggered: kv.overPanel = kv.shown && kv.panelOpen }
    PanelWindow {
        visible: kv.shown && kv.overPanel
        anchors { bottom: true; left: true; right: true }
        implicitHeight: kv.stripH + 30
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "keyviz-over"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}
        KeyVizStrip { anchors.fill: parent; anchors.topMargin: 30; src: kv }
    }
}
