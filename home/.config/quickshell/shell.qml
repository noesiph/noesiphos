import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.Notifications
import Quickshell.Services.UPower
import Quickshell.Services.Mpris
import Quickshell.Services.SystemTray
import "ClipKinds.js" as ClipKinds
import "Calc.js" as Calc

ShellRoot {
    id: root

    // State
    property bool open: false
    property string focusId: "hub"
    property string view: "hub"
    property string sec: ""
    property bool keyNav: false
    readonly property real focusDy: mode === "launcher" ? launcherDy() : mode === "clipboard" ? clipDy() : mode === "recorder" ? recDy() : 0

    property string mode: "panel"
    property string query: ""
    property int sel: 0
    property int first: 0
    property var usage: ({})
    property real floatAmp: Settings.o.listBob
    property var results: mode === "launcher" ? (cmdMode ? searchCmds(query.slice(1)) : calcRow(query).concat(searchApps(query))) : []
    readonly property bool cmdMode: mode === "launcher" && query.charAt(0) === ">"
    property var visResults: results.slice(first, first + stage.maxRows)

    property string authPrompt: ""
    property string authCmd: ""
    property int authAttempt: 1
    property string authText: ""
    property string authState: "input"
    property bool authPending: false
    property string detail: ""
    property int tIdx: 0
    property int dIdx: 0
    property int nIdx: 0
    property int aIdx: 0
    property int sIdx: 0
    property int eIdx: 0
    property int trayOpen: -1
    property var trayMenu: null
    property var trayStack: []
    property int tmIdx: 0
    property bool dnd: false
    property bool caffeine: false
    property real caffeineUntil: 0
    property real nowMs: Date.now()
    property bool wifiOn: false
    property string activeSsid: ""
    property var wifiNets: []
    property int brightness: 50
    property string confirming: ""
    property real tiltMax: Settings.o.panelTilt
    property real driftPx: Settings.o.panelDrift
    property int driftStep: 1
    function quant(v) { return Math.round(v / driftStep) * driftStep }
    function drift(baseX, n) { return Math.round(baseX + quant(-n * driftPx)) - baseX }
    property real dimAmount: Settings.o.panelDim
    property bool gaming: false
    readonly property color gamingDim: Theme.light ? Theme.scrim(0.54) : Qt.rgba(0.86, 0.86, 0.88, 0.80)

    // Sound effects
    property bool enableLock: true
    readonly property bool sfxOn: Settings.o.sfxOn
    readonly property real sfxVolume: Settings.o.sfxVolume
    readonly property bool sfxNav: Settings.o.sfxNav
    readonly property bool sfxUi: Settings.o.sfxUi
    readonly property bool sfxNotif: Settings.o.sfxNotif
    property var sfx: null
    property var ownSoundApps: ["vesktop", "discord", "equibop", "webcord", "legcord", "telegram", "signal", "slack", "element", "thunderbird"]

    property string clipScript: Quickshell.shellPath("clip.sh")
    property string clipQuery: ""
    readonly property var clipCats: [["all", "ALL"], ["text", "TEXT"], ["link", "LINKS"], ["image", "IMAGES"], ["code", "CODE"], ["file", "FILES"], ["pin", "PINNED"]]
    property int clipCat: 0
    property var clipItems: []
    property var clipShown: clipFilter()
    property int clipPinned: 0
    property int cSel: 0
    property int cFirst: 0
    property var clipVis: clipShown.slice(cFirst, cFirst + stage.maxRows)
    property var clipCur: clipShown.length > 0 ? clipShown[Math.min(cSel, clipShown.length - 1)] : null
    property bool clipConfirm: false
    property string clipFollow: ""

    property int rIdx: 0

    property real cpu: 0
    property real lastIdle: 0
    property real lastTotal: 0
    property real memTotal: 1
    property real memUsed: 0
    property real tempC: 0
    property real disk: 0
    property string uptime: ""

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var sink: audio.master
    property var player: activePlayer()
    property var trayItems: SystemTray.items.values
    readonly property int notifTotal: server.trackedNotifications.values.length
    property string inboxOpen: ""
    readonly property var inboxRows: {
        const by = {}, out = []
        for (const n of server.trackedNotifications.values.slice().reverse()) {
            const app = n.appName || "Other"
            if (!by[app]) out.push(by[app] = { kind: "group", key: "g:" + app, app: app, n: n, count: 0, open: inboxOpen === app, rest: [] })
            else by[app].rest.push({ kind: "item", key: "i:" + n.id, app: app, n: n })
            by[app].count++
        }
        const rows = out.reduce((l, g) => l.concat([g], g.open ? g.rest : []), [])
        return rows.length > 0 ? rows.concat([{ kind: "clear", key: "clear" }]) : rows
    }
    property var detailRows: buildRows()
    readonly property var faderRows: [{ type: "master", key: "master" }, { type: "mic", key: "mic" }]
        .concat(audio.apps.map(g => ({ type: "app", app: g, key: "app:" + g.key }))).concat([{ type: "bright", key: "bright" }])
    readonly property var chipRows: [{ type: "micsrc" }, { type: "uisfx" }, { type: "ee" }, { type: "pavu" }]
    readonly property var soundRows: faderRows.concat(chipRows)
    readonly property var sysOrder: [0, 1, 11, 12, 3, 4, 6, 13, 7, 8, 10, 5]
    property var regularWs: buildRegularWs()
    property var specialWs: buildSpecialWs()

    property var powerRows: [
        { type: "power", label: "Lock",     cmd: ["qs", "ipc", "call", "lock", "lock"], confirm: false },
        { type: "power", label: "Suspend",  cmd: ["systemctl", "suspend"], confirm: false },
        { type: "power", label: "Log out",  cmd: ["sh", "-c", "uwsm stop || hyprctl dispatch 'hl.dsp.exit()'"], confirm: true },
        { type: "power", label: "Reboot",   cmd: ["systemctl", "reboot"], confirm: true },
        { type: "power", label: "Shut down", cmd: ["systemctl", "poweroff"], confirm: true }
    ]

    onDIdxChanged: confirming = ""
    onFocusIdChanged: {
        if (focusId !== "apps") trayClose()
        if (focusId === "info") readSys()
        sec = ({ media: "media", apps: "media", sound: "sound", ee: "sound", notifs: "notifs", toggles: "toggles", detail: "toggles" })[focusId] || ""
        if (detail !== "" && sec !== "toggles") closeDetail()
    }
    onQueryChanged: { sel = 0; first = 0 }
    onClipQueryChanged: { cSel = 0; cFirst = 0 }
    onClipCatChanged: { cSel = 0; cFirst = 0 }

    onOpenChanged: {
        if (open) micPortRead.running = true
        if (open) { sfxPlay("open", panelSfxGain); monoSync.running = true }
        else if (Date.now() - sfxLastAt > 150) sfxPlay("close", panelSfxGain)
        if (open) {
            view = "hub"; focusId = "hub"; tIdx = 0; nIdx = 0; aIdx = 0; sIdx = 0; inboxOpen = ""
            eeRefresh.restart()
            keyNav = false
            popups.clear()
            if (mode === "panel") {
                readWifi.running = true
                wifiScan.running = true
                briRead.running = true
            }
        } else {
            trayClose()
            if (mode === "auth" && authPending) { authPending = false; authWriteLine("CANCEL") }
            authText = ""
            clipConfirm = false
            closeDetail()
            view = "hub"
            focusId = "hub"
        }
    }

    IpcHandler {
        target: "gaming"
        function set(on: bool): void { root.gaming = on; root.sfxToggle(on) }
    }
    Process {
        running: true
        command: ["sh", "-c", "test -e \"${XDG_RUNTIME_DIR:-/tmp}/gaming-mode\""]
        onExited: (code) => root.gaming = code === 0
    }

    readonly property bool hubMode: ["clipboard", "launcher", "recorder", "notes"].indexOf(mode) >= 0
    function openInto(enter) {
        const wasOpen = open
        mode = "panel"
        if (wasOpen) { enter(); return }
        open = true
        morphKick.enter = enter
        morphKick.restart()
    }
    function togglePanel(name, enter) {
        if (open && mode === "auth") return
        if (open && mode === name) open = false
        else openInto(enter)
    }
    Timer { id: morphKick; property var enter: null; interval: 170; onTriggered: if (root.open && root.mode === "panel") enter() }

    IpcHandler {
        target: "panel"
        function toggle(): void {
            if (root.open && root.mode === "auth") return
            if (root.open) root.open = false
            else { root.mode = "panel"; root.open = true }
        }
        function launcher(): void { root.togglePanel("launcher", () => root.enterLauncher("")) }
        function windows(): void {
            if (root.open && root.mode === "auth") return
            root.open = false
            overview.toggle()
        }
        function clipboard(): void { root.togglePanel("clipboard", root.enterClipboard) }
        function notes(): void { root.togglePanel("notes", root.enterNotes) }
        function recorder(): void { root.togglePanel("recorder", root.enterRecorder) }
        function askpass(prompt: string, attempt: string, cmd: string): void {
            root.enterAuth(prompt, parseInt(attempt) || 1, cmd)
        }
        function authclose(): void {
            if (root.mode === "auth" && root.authPending) { root.authPending = false; root.authText = ""; root.open = false }
        }
    }

    property bool ringWanted: true
    LazyLoader {
        id: ringLoader
        active: root.ringWanted
        component: CursorRing { column: root.sideNow !== null && root.sideNow.n > 0; shiftHeld: root.shiftDown; quiet: winVol.up; onWinScroll: n => winVol.scroll(n); carve: blackHole.wantsMouse ? blackHole.area : Qt.rect(0, 0, 0, 0); dropping: blackHole.pulling; suppress: root.open || shot.busy || capShot.busy || emoji.show || overview.show }
    }
    Connections {
        target: root
        function onIsLockedChanged() { root.superKey(false); if (!root.isLocked) ringOff.restart() }
    }
    Timer { id: ringOff; interval: 250; onTriggered: { root.ringWanted = false; ringOn.restart() } }
    Timer { id: ringOn; interval: 150; onTriggered: root.ringWanted = true }

    SpecialDim { color: "#" + Settings.backHex }
    Screenshot { id: shot; blocked: root.open && root.mode === "auth" }

    property bool ocrPending: false
    IpcHandler {
        target: "ocr"
        function area(): void {
            if (root.open) root.open = false
            ocrKick.restart()
        }
    }
    Timer { id: ocrKick; interval: 200; onTriggered: { root.ocrPending = true; shot.begin("pick", "copy") } }
    Connections {
        target: shot
        function onPicked(geom) {
            if (!root.ocrPending) return
            root.ocrPending = false
            Quickshell.execDetached([Quickshell.shellPath("ocr.sh"), geom])
        }
        function onBusyChanged() { if (!shot.busy) Qt.callLater(() => root.ocrPending = false) }
    }

    EmojiPicker { id: emoji; blocked: root.open }
    KeySheet {}
    ShowOff { id: showoff; host: root; dimAmount: root.dimAmount }

    Overview { id: overview; reels: root.reels; blocked: root.isLocked; gaming: root.gaming; gamingDim: root.gamingDim }
    Connections { target: overview; function onShowChanged() { root.sfxPlay(overview.show ? "open" : "close") } }
    Connections { target: rec; function onStoppingChanged() { if (!rec.stopping) root.sfxPlay("rec_stop") } }
    Connections { target: shot; function onCaptured() { root.sfxPlay("shutter") } }

    Recorder { id: rec; shot: shot; host: root; audio: audio }
    KeyViz { id: keyViz; locked: root.isLocked; panelOpen: root.open; tagHidden: countdown.stripOn }
    SongStrip { id: songStrip; hidden: root.gaming || root.fullscreenOn || root.isLocked; }
    readonly property bool bottomGap: keyViz.shown || countdown.stripOn
    onBottomGapChanged: gapMoved.restart()
    Timer { id: gapMoved; interval: 80; onTriggered: Quickshell.execDetached(["hyprctl", "eval", "if riceFocus then riceFocus() end"]) }
    Countdown { id: countdown; hidden: root.fullscreenOn || root.isLocked; stripH: keyViz.stripH; stripTaken: keyViz.shown }
    EmptyWs {}
    CaptionShot { id: capShot }
    Dossier {}
    SettingsApp { host: root; keyViz: keyViz }

    Audio { id: audio }

    // EasyEffects menu
    property string eeScript: Quickshell.shellPath("ee.sh")
    property string eeBypass: "?"
    property string eeOutPreset: ""
    property string eeInPreset: ""
    property var eeOutList: []
    property var eeInList: []
    property var eeRows: audio.eeActive ? [{ k: "fx" }, { k: "out" }, { k: "in" }, { k: "open" }, { k: "quit" }] : [{ k: "start" }]

    function eeTitle(r) {
        return ({ fx: "Effects", out: "Output preset", in: "Input preset", open: "Open EasyEffects",
                  quit: "Quit EasyEffects", start: "Start EasyEffects" })[r.k] || ""
    }
    function eeSub(r) {
        switch (r.k) {
        case "fx":    return eeBypass === "1" ? "Bypassed" : (eeBypass === "0" ? "On" : "")
        case "out":   return (eeOutPreset || (eeOutList.length ? "pick one" : "no presets")) + (eeOutList.length > 0 ? "  ‹ ›" : "")
        case "in":    return (eeInPreset || (eeInList.length ? "pick one" : "no presets")) + (eeInList.length > 0 ? "  ‹ ›" : "")
        case "start": return "not running"
        }
        return ""
    }
    function eeRun(args) { Quickshell.execDetached(["bash", eeScript].concat(args)) }
    function eeCycle(k, d) {
        if (!audio.eeActive) return
        const l = k === "out" ? eeOutList : eeInList
        if (l.length === 0) return
        let i = l.indexOf(k === "out" ? eeOutPreset : eeInPreset)
        i = i < 0 ? (d > 0 ? 0 : l.length - 1) : (i + d + l.length) % l.length
        if (k === "out") eeOutPreset = l[i]; else eeInPreset = l[i]
        eeRun(["load", l[i]])
        eeRefresh.restart()
    }
    function eeToggleBypass() {
        if (!audio.eeActive) return
        const on = eeBypass !== "1"
        eeBypass = on ? "1" : "0"
        eeRun(["bypass", on ? "on" : "off"])
        eeRefresh.restart()
    }
    function eeAct(r) {
        if (!r) return
        if (r.k === "fx") eeToggleBypass()
        else if (r.k === "out" || r.k === "in") eeCycle(r.k, 1)
        else if (r.k === "quit") { eeRun(["quit"]); eIdx = 0 }
        else if (r.k === "open" || r.k === "start") { eeRun(["open"]); open = false }
    }
    function eeParse(text) {
        const o = [], i = []
        text.split("\n").forEach(l => {
            const eq = l.indexOf("=")
            if (eq < 0) return
            const key = l.slice(0, eq), v = l.slice(eq + 1)
            if (key === "bypass") root.eeBypass = v
            else if (key === "out") root.eeOutPreset = v
            else if (key === "in") root.eeInPreset = v
            else if (key === "o" && v) o.push(v)
            else if (key === "i" && v) i.push(v)
        })
        eeOutList = o
        eeInList = i
    }
    Process {
        id: eeStatus
        command: ["bash", root.eeScript, "status"]
        stdout: StdioCollector { onStreamFinished: root.eeParse(text) }
    }
    Timer {
        interval: 4000
        repeat: true
        triggeredOnStart: true
        running: root.open && root.mode === "panel" && audio.eeActive && root.focusId === "ee"
        onTriggered: if (!eeStatus.running) eeStatus.running = true
    }
    Timer { id: eeRefresh; interval: 600; onTriggered: if (audio.eeActive && !eeStatus.running) eeStatus.running = true }
    Connections {
        target: audio
        function onEeActiveChanged() { root.eIdx = 0; if (!audio.eeActive) root.eeBypass = "?" }
    }



    // Helpers
    function activePlayer() {
        const ps = Mpris.players.values
        for (let i = 0; i < ps.length; i++) if (ps[i].isPlaying) return ps[i]
        return ps.length > 0 ? ps[0] : null
    }

    function regularActiveId() {
        const fw = Hyprland.focusedWorkspace
        if (fw && fw.id > 0) return fw.id
        const m = Hyprland.focusedMonitor
        const aw = m && m.lastIpcObject && m.lastIpcObject.activeWorkspace
        return aw ? aw.id : -1
    }

    function buildRegularWs() {
        const act = regularActiveId()
        const ws = Hyprland.workspaces.values
        const out = []
        for (let i = 1; i <= 10; i++) {
            let has = false, n = 0
            for (let j = 0; j < ws.length; j++) if (ws[j].id === i) { has = true; n = ws[j].toplevels.values.length; break }
            out.push({ id: i, active: act === i, occupied: has, n: n })
        }
        return out
    }

    function buildSpecialWs() {
        const names = ["special:a", "special:s", "special:d"]
        const ws = Hyprland.workspaces.values
        const fw = Hyprland.focusedWorkspace
        const m = Hyprland.focusedMonitor
        const sp = m && m.lastIpcObject && m.lastIpcObject.specialWorkspace
        const spName = sp ? sp.name : ""
        const out = []
        for (let i = 0; i < names.length; i++) {
            let has = false, n = 0
            for (let j = 0; j < ws.length; j++) if (ws[j].name === names[i]) { has = true; n = ws[j].toplevels.values.length; break }
            out.push({ id: names[i], active: spName === names[i] || (!!fw && fw.name === names[i]), occupied: has, n: n })
        }
        return out
    }

    function btDevices() {
        const a = adapter
        if (!a) return []
        return a.devices.values.filter(d => d.name && d.name.length > 0).sort((x, y) =>
            (y.connected - x.connected) || (y.paired - x.paired) || x.name.localeCompare(y.name))
    }

    function buildRows() {
        switch (detail) {
        case "wifi":  return wifiNets.map(n => ({ type: "wifi", net: n }))
        case "bt":    return btDevices().map(d => ({ type: "bt", dev: d }))
        case "power": return powerRows
        }
        return []
    }

    function curRow() { return detailRows[Math.min(dIdx, detailRows.length - 1)] }
    function curSoundRow() { return soundRows[Math.min(sIdx, soundRows.length - 1)] }

    function rowTitle(m) {
        switch (m.type) {
        case "wifi":   return (m.net.active ? "● " : "") + m.net.ssid
        case "bt":     return m.dev.name
        case "master": return "Volume"
        case "mic":    return "Microphone"
        case "micsrc": return "Mic input"
        case "bright": return "Brightness"
        case "uisfx":  return "UI sounds"
        case "app":    return m.app.name
        case "pavu":   return "Advanced mixer"
        case "power":  return m.label
        }
        return ""
    }

    function rowSub(m) {
        switch (m.type) {
        case "wifi":   return m.net.signal + "%  " + (m.net.sec && m.net.sec !== "--" ? "secured" : "open")
        case "bt": {
            let s = m.dev.connected ? "Connected" : (m.dev.paired ? "Paired" : "")
            if (m.dev.batteryAvailable) s += "  " + Math.round(m.dev.battery * 100) + "%"
            return s
        }
        case "master": return audio.muted ? "Muted" : Math.round(rowVal(m) * 100) + "%"
        case "mic":    return audio.micMuted ? "Muted" : Math.round(rowVal(m) * 100) + "%"
        case "micsrc": return micPort === "internal" ? "Laptop mic  ·  Enter: earphone mic" : micPort === "jack" ? "Earphone mic  ·  Enter: laptop mic" : "…"
        case "bright": return brightness + "%"
        case "uisfx":  return sfxOn ? Math.round(sfxVolume * 100) + "%" : "Muted"
        case "app":    return audio.appMuted(m.app) ? "Muted" : Math.round(rowVal(m) * 100) + "%"
        case "pavu":   return "pavucontrol"
        case "power":  return confirming === m.label ? "press again to confirm" : ""
        }
        return ""
    }

    function rowVal(m) {
        switch (m.type) {
        case "master": return Math.min(1, audio.volume)
        case "mic":    return Math.min(1, audio.micVolume)
        case "bright": return brightness / 100
        case "uisfx":  return sfxVolume
        case "app":    return Math.min(1, audio.appVolume(m.app))
        }
        return -1
    }

    property var sfxNotch: ({})
    function rowSet(m, v) {
        v = Math.max(0, Math.min(1, v))
        const key = m.type + (m.app ? ":" + m.app : ""), notch = Math.round(v * 20)
        const notchMoved = sfxNotch[key] !== undefined && sfxNotch[key] !== notch
        sfxNotch[key] = notch
        if (notchMoved && m.type !== "uisfx") sfxPlay("detent")
        switch (m.type) {
        case "master": audio.setVolume(v); break
        case "mic":    audio.setMicVolume(v); break
        case "bright": setBrightness(v * 100); break
        case "uisfx":  Settings.o.sfxVolume = v; if (notchMoved) sfxPlay("detent"); break
        case "app":    audio.setAppVolume(m.app, v); break
        }
    }

    function rowAdj(m, d) {
        if (!m) return
        if (m.type === "micsrc") { toggleMicPort(); return }
        const v = rowVal(m)
        if (v >= 0) rowSet(m, v + d / 100)
    }

    function rowAlt(m) {
        if (!m) return
        switch (m.type) {
        case "master": toggleMute(); break
        case "mic":    sfxToggle(audio.micMuted); audio.toggleMicMute(); break
        case "app":    sfxPlay("click"); audio.toggleAppMute(m.app); break
        case "uisfx":  if (sfxOn) { sfxToggle(false); Settings.o.sfxOn = false } else { Settings.o.sfxOn = true; sfxToggle(true) } break
        case "wifi":   toggleWifi(); break
        case "bt":     toggleBt(); break
        }
    }

    function rowAct(m) {
        if (!m) return
        switch (m.type) {
        case "wifi":
            sfxPlay("click")
            wifiConnect.command = ["nmcli", "device", "wifi", "connect", m.net.ssid]
            wifiConnect.running = true
            break
        case "bt":
            sfxPlay("click")
            if (m.dev.connected) m.dev.disconnect()
            else if (m.dev.paired) m.dev.connect()
            else m.dev.pair()
            break
        case "ee":
            sfxPlay("click"); eIdx = 0; goto("ee")
            break
        case "pavu":
            openMixer()
            break
        case "micsrc":
            toggleMicPort()
            break
        case "power":
            if (m.confirm && confirming !== m.label) { confirming = m.label; sfxPlay("click"); break }
            sfxPlay("confirm")
            powerProc.command = m.cmd
            powerProc.running = true
            open = false
            break
        default: rowAlt(m)
        }
    }

    readonly property string micCard: "alsa_input.pci-0000_00_1f.3.analog-stereo"
    property string micPort: ""
    Process {
        id: micPortRead
        running: true
        command: ["sh", "-c", "pactl list sources | sed -n \"/Name: $0\\$/,/Formats/p\" | sed -n 's/.*Active Port: //p'", root.micCard]
        stdout: StdioCollector { onStreamFinished: { const t = text.trim(); root.micPort = t.indexOf("internal") >= 0 ? "internal" : (t ? "jack" : "") } }
    }
    Process { id: micPortSet; onExited: micPortRead.running = true }
    function refreshMicPort() { micPortRead.running = true }
    function setMicPort(which) {
        micPortSet.command = ["pactl", "set-source-port", micCard, which === "internal" ? "analog-input-internal-mic" : "analog-input-mic"]
        micPortSet.running = true
    }
    function toggleMicPort() {
        sfxPlay("click")
        const to = micPort === "internal" ? "analog-input-mic" : "analog-input-internal-mic"
        micPortSet.command = ["pactl", "set-source-port", micCard, to]
        micPortSet.running = true
    }

    function setBrightness(p) {
        p = Math.max(1, Math.min(100, Math.round(p)))
        brightness = p
        if (!briSet.running) {
            briSet.command = ["brightnessctl", "set", p + "%"]
            briSet.running = true
        }
    }

    function toggleWifi() {
        sfxToggle(!wifiOn)
        setWifi.command = ["nmcli", "radio", "wifi", wifiOn ? "off" : "on"]
        setWifi.running = true
    }
    function toggleBt() {
        if (!adapter) { sfxToggle(true); Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]); return }
        sfxToggle(!adapter.enabled)
        adapter.enabled = !adapter.enabled
    }
    function toggleMute() { sfxToggle(audio.muted); audio.toggleMute() }

    function openMixer() {
        open = false
        Quickshell.execDetached(["sh", "-c", "command -v pavucontrol >/dev/null && exec pavucontrol"])
    }

    function openDetail(name) {
        sfxPlay("click")
        closeDetail()
        detail = name
        dIdx = 0
        focusId = "detail"
        if (name === "wifi") wifiScan.running = true
        if (name === "bt" && adapter && adapter.enabled) adapter.discovering = true
    }

    function closeDetail() {
        if (detail === "bt" && adapter) adapter.discovering = false
        detail = ""
        confirming = ""
    }

    function clearNotifs() {
        if (server.trackedNotifications.values.length > 0) sfxPlay("close")
        nIdx = 0
        const l = server.trackedNotifications.values.slice()
        for (let i = 0; i < l.length; i++) l[i].dismiss()
    }

    function inboxDrop(l) { sfxPlay("close"); l.forEach(n => n.dismiss()); nIdx = Math.max(0, Math.min(nIdx, inboxRows.length - 1)) }
    function inboxCur() { return inboxRows[Math.min(nIdx, inboxRows.length - 1)] }
    function inboxAct() {
        const r = inboxCur()
        if (!r) return
        if (r.kind === "clear") clearNotifs()
        else if (r.kind === "group" && r.count > 1) { sfxPlay("click"); inboxOpen = r.open ? "" : r.app; nIdx = Math.max(0, inboxRows.findIndex(x => x.key === r.key)) }
        else inboxDrop([r.n])
    }
    function inboxClear() {
        const r = inboxCur()
        if (!r) return
        if (r.kind === "clear") clearNotifs()
        else inboxDrop(r.kind === "group" ? [r.n].concat(r.rest.map(x => x.n)) : [r.n])
    }

    function mediaCall(what) {
        const p = player
        if (!p) return
        if (what === "previous" && p.canGoPrevious) p.previous()
        else if (what === "next" && p.canGoNext) p.next()
        else if (what === "toggle") p.togglePlaying()
    }

    // Song position
    function seekBy(d) {
        const p = player
        if (p && p.canSeek && p.positionSupported && p.lengthSupported)
            p.position = Math.max(0, Math.min(p.length, p.position + d))
    }

    // Tray dropdown
    function trayClose() { trayOpen = -1; trayMenu = null; trayStack = []; tmIdx = 0 }

    function trayToggle(i) {
        const it = trayItems[i]
        if (!it) return
        aIdx = i
        if (trayOpen === i) { trayClose(); return }
        if (it.hasMenu && it.menu) { trayStack = []; trayMenu = it.menu; trayOpen = i; tmIdx = 0 }
        else { trayClose(); it.activate() }
    }

    function trayRows() {
        const rows = []
        if (!trayItems[trayOpen]) return rows
        rows.push({ kind: trayStack.length > 0 ? "back" : "open" })
        const ch = trayOpener.children ? trayOpener.children.values : []
        for (let i = 0; i < ch.length; i++) rows.push({ kind: "entry", entry: ch[i] })
        return rows
    }

    function trayRowText(r) {
        if (r.kind === "open") return "Open"
        if (r.kind === "back") return "< Back"
        const e = r.entry
        let t = e.text || ""
        if (e.buttonType === QsMenuButtonType.CheckBox) t = (e.checkState === Qt.Checked ? "[x] " : "[ ] ") + t
        else if (e.buttonType === QsMenuButtonType.RadioButton) t = (e.checkState === Qt.Checked ? "(o) " : "( ) ") + t
        return t
    }

    function trayMove(d) {
        const rows = trayRows()
        let i = tmIdx
        for (let n = 0; n < rows.length; n++) {
            i += d
            if (i < 0 || i >= rows.length) return
            const r = rows[i]
            if (r.kind !== "entry" || (!r.entry.isSeparator && r.entry.enabled)) { tmIdx = i; return }
        }
    }

    function trayAct(r) {
        if (!r) return
        if (r.kind === "open") {
            const it = trayItems[trayOpen]
            trayClose()
            if (it) it.activate()
            open = false
            return
        }
        if (r.kind === "back") {
            trayMenu = trayStack[trayStack.length - 1]
            trayStack = trayStack.slice(0, -1)
            tmIdx = 0
            return
        }
        const e = r.entry
        if (!e || e.isSeparator || !e.enabled) return
        if (e.hasChildren) { trayStack = trayStack.concat([trayMenu]); trayMenu = e; tmIdx = 0; return }
        e.triggered()
        if (e.buttonType === QsMenuButtonType.None) trayClose()
    }

    function trayLabel() {
        const it = trayItems[aIdx]
        return it ? (it.tooltipTitle || it.title || it.id || "") : ""
    }

    function togLabel(i) { return ["Wi-Fi", "Bluetooth", "Sound", "DND", "Caffeine", "Power", "Night", "Mono", "Picker", "Keys", "Light", "Energy", "Mic", "Game"][i] }

    function togSub(i) {
        switch (i) {
        case 0: return wifiOn ? (activeSsid || "On") : "Off"
        case 1: {
            const a = adapter
            if (!a || !a.enabled) return "Off"
            const n = a.devices.values.filter(d => d.connected).length
            return n > 0 ? n + " connected" : "On"
        }
        case 2: return sink && sink.audio ? (audio.muted ? "Muted" : Math.round(audio.volume * 100) + "%") + (audio.eeActive ? "  ·  FX" : "") : "--"
        case 3: return dnd ? "On" : "Off"
        case 4: return caffeine ? (caffeineUntil > 0 ? fmtLeft(caffeineUntil - nowMs) : "On") : "Off"
        case 6: return nightOn ? nightTemp + "K" : "Off"
        case 7: return monoOn ? "On" : "Off"
        case 8: return lastColor !== "" ? lastColor : "Copy a colour"
        case 9: return keyViz.on ? "Showing" : "Off"
        case 10: return Theme.light ? "On" : "Off"
        case 11: return energyName()
        case 12: return audio.micMuted ? "Muted" : "Live" + (micPort === "internal" ? "  ·  laptop" : micPort === "jack" ? "  ·  earphone" : "")
        case 13: return gaming ? "On" : "Off"
        }
        return ""
    }

    function togActive(i) {
        switch (i) {
        case 0: return wifiOn
        case 1: return !!adapter && adapter.enabled
        case 3: return dnd
        case 4: return caffeine
        case 6: return nightOn
        case 7: return monoOn
        case 9: return keyViz.on
        case 10: return Theme.light
        case 11: return PowerProfiles.profile !== PowerProfile.Balanced
        case 12: return !audio.micMuted
        case 13: return gaming
        }
        return false
    }

    function themeSet(light) { Settings.o.light = light; sfxToggle(light) }
    IpcHandler {
        target: "theme"
        function toggle(): void { root.themeSet(!Theme.light) }
        function set(light: bool): void { root.themeSet(light) }
        function status(): string { return Theme.light ? "light" : "dark" }
    }

    function caffeineFor(minutes) {
        nowMs = Date.now()
        caffeineUntil = nowMs + minutes * 60000
        caffeine = true
    }

    function fmtLeft(ms) {
        const t = Math.max(0, Math.ceil(ms / 1000))
        const h = Math.floor(t / 3600)
        const m = Math.floor((t % 3600) / 60)
        const sec = t % 60
        if (h > 0) return h + "h " + (m < 10 ? "0" : "") + m + "m"
        return m + ":" + (sec < 10 ? "0" : "") + sec
    }

    function toggleAct(i, alt) {
        switch (i) {
        case 0: if (alt) toggleWifi(); else openDetail("wifi"); break
        case 1: if (alt) toggleBt(); else openDetail("bt"); break
        case 2: if (alt) toggleMute(); else { sfxPlay("click"); closeDetail(); goto("sound") } break
        case 3: dnd = !dnd; sfxToggle(dnd); break
        case 4: caffeineUntil = 0; caffeine = !caffeine; sfxToggle(caffeine); break
        case 5: openDetail("power"); break
        case 6: if (alt) nightCycle(); else nightSet(!nightOn); break
        case 7: monoSet(!monoOn); break
        case 8: pickColor(); break
        case 9: keyViz.toggle(); sfxToggle(keyViz.on); break
        case 10: themeSet(!Theme.light); break
        case 11: energyStep(alt ? -1 : 1); break
        case 12: if (alt) toggleMicPort(); else { sfxToggle(audio.micMuted); audio.toggleMicMute() } break
        case 13: Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/gaming-mode", "toggle"]); break
        }
    }

    // Energy tile
    readonly property var energyOrder: [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]
    function energyName() {
        const p = PowerProfiles.profile
        let s = p === PowerProfile.PowerSaver ? "Saver" : (p === PowerProfile.Performance ? "Performance" : "Balanced")
        const why = PowerProfiles.degradationReason
        if (p === PowerProfile.Performance && why === PerformanceDegradationReason.HighTemperature) s += " (too hot)"
        else if (p === PowerProfile.Performance && why === PerformanceDegradationReason.LapDetected) s += " (on lap)"
        return s
    }
    function energyPick(i) {
        if (i === 2 && !PowerProfiles.hasPerformanceProfile) return
        PowerProfiles.profile = energyOrder[i]
        sfxPlay("click")
    }
        function energyStep(d) {
        const order = PowerProfiles.hasPerformanceProfile ? energyOrder : energyOrder.slice(0, 2)
        const i = Math.max(0, order.indexOf(PowerProfiles.profile))
        PowerProfiles.profile = order[(i + d + order.length) % order.length]
        sfxPlay("click")
    }

    readonly property var nightTemps: [4500, 3500, 2700]
    property bool nightOn: false
    property int nightTemp: 4500
    property real nightCur: 6500
    property bool nightReady: false
    readonly property real nightTarget: nightOn ? nightTemp : 6500
    function nightSet(on) {
        sfxToggle(on)
        nightOn = on
    }
    function nightPick(i) {
        nightTemp = nightTemps[i]
        if (!nightOn) nightSet(true)
        else sfxToggle(true)
    }
    function nightCycle() { nightPick((nightTemps.indexOf(nightTemp) + 1) % nightTemps.length) }
    Process {
        id: nightProc
        command: ["hyprsunset", "-i"]
        running: root.nightOn || root.nightCur < 6490
        onRunningChanged: { root.nightReady = false; if (running) nightBoot.restart() }
    }
    Timer { id: nightBoot; interval: 450; onTriggered: root.nightReady = true }
    Timer {
        interval: 33
        repeat: true
        running: root.nightReady && Math.abs(root.nightCur - root.nightTarget) > 0.5
        onTriggered: {
            const d = root.nightTarget - root.nightCur
            const step = Math.sign(d) * Math.max(15, Math.abs(d) * 0.12)
            root.nightCur = Math.abs(step) >= Math.abs(d) ? root.nightTarget : root.nightCur + step
            if (root.nightCur >= 6490 && !root.nightOn) Quickshell.execDetached(["hyprctl", "hyprsunset", "identity"])
            else Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(Math.round(root.nightCur))])
        }
    }

    property bool monoOn: false
    readonly property string monoShader: Quickshell.env("HOME") + "/.config/hypr/shaders/mono.frag"
    function monoSet(on) {
        sfxToggle(on)
        monoOn = on
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { screen_shader = \"" + (on ? monoShader : "") + "\" } })"])
    }
    Process {
        id: monoSync
        command: ["hyprctl", "getoption", "decoration:screen_shader"]
        stdout: StdioCollector { onStreamFinished: root.monoOn = text.indexOf("mono.frag") >= 0 }
    }

    property string lastColor: ""
    function pickColor() {
        sfxPlay("click")
        open = false
        pickKick.restart()
    }
    Timer { id: pickKick; interval: 280; onTriggered: pickProc.running = true }
    Process {
        id: pickProc
        command: ["hyprpicker", "-f", "hex", "-q"]
        stdout: StdioCollector {
            onStreamFinished: {
                const c = text.trim().split("\n").pop().trim()
                if (!/^#[0-9A-Fa-f]{6}$/.test(c)) return
                root.lastColor = c.toUpperCase()
                Quickshell.execDetached(["wl-copy", root.lastColor])
                Quickshell.execDetached(["notify-send", "-a", "Picker", "Colour copied", root.lastColor])
            }
        }
    }

    function detailTitle() {
        switch (detail) {
        case "wifi":  return "Wi-Fi" + (wifiOn ? "" : "  (off)")
        case "bt":    return "Bluetooth" + (!adapter ? "  (off)" : (!adapter.enabled ? "  (off)" : (adapter.discovering ? "  (scanning)" : "")))
        case "sound": return "Sound"
        case "power": return "Power"
        }
        return ""
    }

    function battFrac() {
        const d = UPower.displayDevice
        if (!d) return -1
        const p = d.percentage
        return p <= 1 ? p : p / 100
    }

    // Low battery warning
    property int battWarned: 101
    readonly property bool battThere: !!UPower.displayDevice && UPower.displayDevice.isPresent
    readonly property int battPct: battFrac() < 0 ? 100 : Math.round(battFrac() * 100)
    readonly property bool battDischarging: !!UPower.displayDevice && UPower.displayDevice.state === UPowerDeviceState.Discharging
    readonly property bool battCharging: !!UPower.displayDevice && UPower.displayDevice.state === UPowerDeviceState.Charging
    property bool battGrey: false
    function battGreySet(on) {
        if (on === battGrey) return
        if (on && monoOn) return
        battGrey = on
        monoOn = on
        Quickshell.execDetached(["hyprctl", "eval", "hl.config({ decoration = { screen_shader = \"" + (on ? monoShader : "") + "\" } })"])
    }
    Connections {
        target: Settings.o
        function onLowBattGreyChanged() { root.checkBattery() }
        function onLowBattPctChanged() { root.checkBattery() }
    }
    function checkBattery() {
        battGreySet(Settings.o.lowBattGrey && battDischarging && battPct <= Settings.o.lowBattPct)
        if (!battDischarging) { battWarned = 101; return }
        if (battPct <= 5 && battWarned > 5) {
            battWarned = 5
            Quickshell.execDetached(["notify-send", "-a", "Battery", "-u", "critical", "Battery critical: " + battPct + "%", "Plug in now. The laptop will shut down soon."])
        } else if (battPct <= 15 && battWarned > 15) {
            battWarned = 15
            Quickshell.execDetached(["notify-send", "-a", "Battery", "Battery low: " + battPct + "%", "Time to find the charger."])
        }
    }
    onBattPctChanged: checkBattery()
    onBattDischargingChanged: checkBattery()
    Timer { running: true; interval: 3000; onTriggered: root.checkBattery() }

    function battText() {
        const d = UPower.displayDevice
        if (!d) return "n/a"
        let s = Math.round(battFrac() * 100) + "%"
        if (d.state === UPowerDeviceState.Charging) s += "  charging"
        else if (d.timeToEmpty > 0) s += "  " + Math.floor(d.timeToEmpty / 3600) + "h " + Math.floor((d.timeToEmpty % 3600) / 60) + "m"
        return s
    }

    function parseWifi(t) {
        const best = {}
        let act = ""
        for (const line of t.split("\n")) {
            if (!line) continue
            const parts = line.split(":")
            const sec = parts.pop()
            const sig = parseInt(parts.pop())
            const inuse = parts.shift() === "*"
            const ssid = parts.join(":").replace(/\\:/g, ":")
            if (!ssid) continue
            if (inuse) act = ssid
            if (!best[ssid] || sig > best[ssid].signal) best[ssid] = { ssid: ssid, signal: sig, sec: sec, active: inuse }
        }
        activeSsid = act
        wifiNets = Object.values(best).sort((a, b) => (b.active - a.active) || (b.signal - a.signal))
    }

    // Launcher
    function fuzzy(t, n) {
        let ti = 0, sc = 0, prev = -2
        for (let i = 0; i < n.length && ti < t.length; i++) {
            if (n[i] === t[ti]) {
                sc += (i === 0 || " -_.".indexOf(n[i - 1]) >= 0) ? 8 : 2
                if (i === prev + 1) sc += 4
                prev = i
                ti++
            }
        }
        return ti === t.length ? 100 + Math.min(sc, 150) : 0
    }

    function tokenScore(t, a) {
        const n = (a.name || "").toLowerCase()
        let best = 0
        if (n === t) best = 1000
        else if (n.startsWith(t)) best = 800 - n.length
        else {
            const idx = n.indexOf(t)
            if (idx >= 0) best = (n.indexOf(" " + t) >= 0 || n.indexOf("-" + t) >= 0) ? 600 : 400 - idx
            else best = fuzzy(t, n)
        }
        if (best < 500) {
            const g = (a.genericName || "").toLowerCase()
            const kw = String(a.keywords || "").toLowerCase()
            const id = (a.id || "").toLowerCase()
            if (g.indexOf(t) >= 0 || kw.indexOf(t) >= 0) best = Math.max(best, 300)
            else if (id.indexOf(t) >= 0) best = Math.max(best, 200)
            else if ((a.comment || "").toLowerCase().indexOf(t) >= 0) best = Math.max(best, 100)
        }
        return best
    }

    readonly property var ownCmds: [["picker", "Copy a colour from the screen", () => pickColor()], ["mono", "Greyscale screen on / off", () => { open = false; monoSet(!monoOn) }],
                                    ["light", "White / dark mode", () => { open = false; themeSet(!Theme.light) }]]
    property var cmdList: []
    Process {
        id: cmdProc
        command: ["sh", Quickshell.shellPath("list-cmds.sh")]
        stdout: StdioCollector {
            onStreamFinished: root.cmdList = text.split("\n").filter(l => l.length > 0).map(l => {
                const t = l.indexOf("\t")
                return { name: t < 0 ? l : l.slice(0, t), desc: t < 0 ? "" : l.slice(t + 1) }
            })
        }
    }
    function searchCmds(q) {
        const typed = q.trim()
        const word = typed.split(/\s+/)[0].toLowerCase()
        const rest = typed.slice(typed.split(/\s+/)[0].length)
        const out = []
        let exact = false
        for (const c of ownCmds.map(c => ({ name: c[0], desc: c[1] })).concat(cmdList)) {
            const n = c.name.toLowerCase()
            if (word !== "" && n.indexOf(word) < 0 && c.desc.toLowerCase().indexOf(word) < 0) continue
            if (n === word) exact = true
            out.push({ isCmd: true, id: "cmd:" + c.name, name: ">" + c.name + (n === word ? rest : ""), genericName: c.desc,
                       icon: "utilities-terminal", cmd: c.name + (n === word ? rest : ""),
                       s: (n === word ? 3 : n.indexOf(word) === 0 ? 2 : 1) * 100 + Math.min(60, (usage["cmd:" + c.name] || 0) * 6) })
        }
        out.sort((x, y) => (y.s - x.s) || x.name.localeCompare(y.name))
        if (typed !== "" && !exact)
            out.push({ isCmd: true, id: "cmd:" + word, name: ">" + typed, genericName: "Run in a terminal", icon: "utilities-terminal", cmd: typed })
        return out
    }
    function runCmd(cmd) {
        const own = ownCmds.find(c => c[0] === cmd.trim())
        if (own) { own[2](); return }
        const keep = "set -l s $status; if test $s -ne 0 -a $s -ne 130; read -n1 -P \"exit $s · press a key to close \"; end"
        Quickshell.execDetached(["kitty", "--single-instance", "fish", "-ic", cmd + "; " + keep])
    }

    function calcRow(q) {
        const r = Calc.calc(q)
        return r ? [{ isCalc: true, id: "calc", name: "= " + r.shown, genericName: r.expr + "  ·  Enter copies the result",
                      icon: "accessories-calculator", value: r.value }] : []
    }

    function searchApps(q) {
        const apps = DesktopEntries.applications.values
        const toks = q.trim().toLowerCase().split(/\s+/).filter(t => t.length > 0)
        const list = []
        for (let i = 0; i < apps.length; i++) {
            const a = apps[i]
            if (a.noDisplay) continue
            let s = 1
            if (toks.length > 0) {
                s = 0
                for (let k = 0; k < toks.length; k++) {
                    const ts = tokenScore(toks[k], a)
                    if (ts === 0) { s = 0; break }
                    s += ts
                }
            }
            if (s > 0) list.push({ e: a, s: s + Math.min(60, (usage[a.id] || 0) * 6) })
        }
        list.sort((x, y) => (y.s - x.s) || x.e.name.localeCompare(y.e.name))
        return list.slice(0, 60).map(r => r.e)
    }

    function iconSrc(e) {
        if (!e || !e.icon) return ""
        const ic = String(e.icon)
        if (ic.charAt(0) === "/") return "file://" + ic
        return Quickshell.iconPath(ic, true)
    }

    function enterLauncher(seed) {
        if (!open) return
        closeDetail()
        view = "hub"
        focusId = "hub"
        mode = "launcher"
        query = seed || ""
        sel = 0
        first = 0
        keyNav = false
        popups.clear()
        if (!cmdProc.running) cmdProc.running = true
    }

    function exitLauncher() {
        query = ""
        sel = 0
        first = 0
        keyNav = false
        mode = "panel"
    }

    function ensureVisible() {
        const mr = stage.maxRows
        if (sel < first) first = sel
        else if (sel >= first + mr) first = sel - mr + 1
    }

    property real endNudge: 0
    function nudgeEnd(d) { if (!nudge.running) { nudge.away = d > 0 ? -7 : 7; nudge.start() } }
    SequentialAnimation {
        id: nudge
        property real away: 0
        NumberAnimation { target: root; property: "endNudge"; to: nudge.away; duration: 70; easing.type: Easing.OutQuad }
        NumberAnimation { target: root; property: "endNudge"; to: 0; duration: Motion.openMs; easing.type: Motion.ease; easing.overshoot: Motion.bounce * 2 }
    }

    function moveSel(d) {
        const n = results.length
        if (n === 0) return
        const to = Math.max(0, Math.min(n - 1, sel + d))
        if (to === sel) nudgeEnd(d)
        sel = to
        ensureVisible()
    }

    function stepSel(d) {
        const n = results.length
        if (n === 0) return
        sel = ((sel + d) % n + n) % n
        ensureVisible()
    }

    function launch(e) {
        if (!e) return
        if (e.isCalc) { sfxPlay("click"); open = false; Quickshell.execDetached(["wl-copy", "--", e.value]); return }
        if (e.isCmd) {
            const uc = Object.assign({}, usage)
            uc[e.id] = (uc[e.id] || 0) + 1
            usage = uc
            sfxPlay("click")
            open = false
            runCmd(e.cmd)
            return
        }
        const u = Object.assign({}, usage)
        u[e.id] = (u[e.id] || 0) + 1
        usage = u
        sfxPlay("click")
        open = false
        if (e.runInTerminal) {
            const cmd = e.command.filter(a => !/^%[a-zA-Z]$/.test(a))
            Quickshell.execDetached(["sh", "-c",
                'if command -v xdg-terminal-exec >/dev/null; then exec xdg-terminal-exec "$@"; else exec kitty -- "$@"; fi',
                "sh"].concat(cmd))
        } else {
            e.execute()
        }
    }

    function launcherDy() {
        const n = Math.min(results.length - first, stage.maxRows)
        if (n < 2) return 0
        return ((sel - first) / (n - 1) - 0.5) * 1.4
    }

    function launcherKey(e) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const alt = (e.modifiers & Qt.AltModifier) !== 0
        if (k === Qt.Key_Escape) { exitLauncher(); return }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { launch(results[sel]); return }
        if (k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && (k === Qt.Key_N || k === Qt.Key_J))) { stepSel(1); return }
        if (k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && (k === Qt.Key_P || k === Qt.Key_K))) { stepSel(-1); return }
        if (k === Qt.Key_PageDown) { moveSel(stage.maxRows); return }
        if (k === Qt.Key_PageUp) { moveSel(-stage.maxRows); return }
        if (k === Qt.Key_Home) { sel = 0; ensureVisible(); return }
        if (k === Qt.Key_End) { sel = Math.max(0, results.length - 1); ensureVisible(); return }
        if (k === Qt.Key_Backspace) { if (query.length === 0) exitLauncher(); else query = ctrl ? "" : query.slice(0, -1); return }
        if (ctrl && k === Qt.Key_U) { query = ""; return }
        if (!ctrl && !alt && e.text.length > 0 && e.text.charCodeAt(0) >= 32) query += e.text
    }

    // Clipboard
    function clipUnescape(s) {
        return s.replace(/\\(.)/g, (m, c) => c === "n" ? "\n" : (c === "t" ? "\t" : c))
    }

    function clipHash(id) { return id.slice(id.indexOf("-") + 1) }

    function clipIn(it, cat) { return cat === "all" || (cat === "pin" ? it.pin : it.cat === cat) }
    function clipStepCat(d) { clipCat = (clipCat + d + clipCats.length) % clipCats.length }

    function clipFilter() {
        const q = clipQuery.trim().toLowerCase()
        const cat = clipCats[clipCat][0]
        const list = clipItems.filter(it => clipIn(it, cat))
        if (q === "") return list
        return list.filter(it => it.kind === "image"
            ? "image".indexOf(q) === 0
            : it.text.toLowerCase().indexOf(q) >= 0)
    }

    function sizeStr(b) {
        if (b < 1024) return b + " B"
        if (b < 1048576) return (b / 1024).toFixed(1) + " KB"
        return (b / 1048576).toFixed(1) + " MB"
    }

    function whenStr(sec) {
        const d = new Date(sec * 1000)
        const n = new Date()
        const same = d.getFullYear() === n.getFullYear() && d.getMonth() === n.getMonth() && d.getDate() === n.getDate()
        return Qt.formatDateTime(d, same ? "HH:mm" : "d MMM HH:mm")
    }

    function clipSub(it) {
        if (!it) return ""
        return (it.cat === "text" ? "" : it.cat.toUpperCase() + "  ·  ") + sizeStr(it.bytes) + "  ·  " + whenStr(it.when)
    }

    function parseClip(t) {
        const out = []
        let pins = 0
        const lines = t.split("\n")
        for (let i = 0; i < lines.length; i++) {
            if (!lines[i]) continue
            const f = lines[i].split("\t")
            if (f.length < 6) continue
            const text = clipUnescape(f.slice(5).join("\t"))
            const first = text.split("\n").find(l => l.trim().length > 0) || ""
            const pin = f[0] === "1"
            if (pin) pins++
            out.push({ pin: pin, id: f[1], kind: f[2], cat: f[2] === "image" ? "image" : ClipKinds.kind(text), bytes: parseInt(f[3]), path: f[4],
                       text: text, title: first.trim().replace(/\s+/g, " "), when: parseInt(f[1].slice(0, 10)) })
        }
        clipItems = out
        clipPinned = pins
        const list = clipFilter()
        if (clipFollow !== "") {
            const k = clipFollow
            clipFollow = ""
            const idx = list.findIndex(x => clipHash(x.id) === k)
            if (idx >= 0) cSel = idx
        }
        cSel = Math.max(0, Math.min(cSel, list.length - 1))
        clipEnsureVisible(list.length)
    }

    function clipEnsureVisible(n) {
        if (n === undefined) n = clipShown.length
        const mr = stage.maxRows
        if (cSel < cFirst) cFirst = cSel
        else if (cSel >= cFirst + mr) cFirst = cSel - mr + 1
        cFirst = Math.max(0, Math.min(cFirst, Math.max(0, n - mr)))
    }

    function clipMove(d) {
        const n = clipShown.length
        if (n === 0) return
        const to = Math.max(0, Math.min(n - 1, cSel + d))
        if (to === cSel) nudgeEnd(d)
        cSel = to
        clipEnsureVisible(n)
    }

    function clipStep(d) {
        const n = clipShown.length
        if (n === 0) return
        cSel = ((cSel + d) % n + n) % n
        clipEnsureVisible(n)
    }

    function clipDy() {
        const n = Math.min(clipShown.length - cFirst, stage.maxRows)
        if (n < 2) return 0
        return ((cSel - cFirst) / (n - 1) - 0.5) * 1.4
    }

    function clipRun(args) {
        clipCmd.command = ["bash", clipScript].concat(args)
        clipCmd.running = true
    }

    function enterClipboard() {
        if (!open) return
        closeDetail()
        view = "hub"
        focusId = "hub"
        clipQuery = ""
        clipCat = 0
        cSel = 0
        cFirst = 0
        clipConfirm = false
        clipList.running = true
        keyNav = false
        mode = "clipboard"
    }

    function exitClipboard() {
        clipConfirm = false
        clipQuery = ""
        keyNav = false
        mode = "panel"
    }

    function clipCopyEntry(it) {
        if (!it) return
        clipCopyProc.command = ["bash", clipScript, "copy", it.id]
        clipCopyProc.running = true
        open = false
    }

    function clipTogglePin(it) {
        if (!it) return
        clipFollow = clipHash(it.id)
        clipRun([it.pin ? "unpin" : "pin", it.id])
    }

    function clipDelete(it) {
        if (!it) return
        clipRun(["del", it.id])
    }

    function clipEmpty() {
        if (!clipConfirm) { clipConfirm = true; clipConfirmTimer.restart(); return }
        clipConfirm = false
        clipConfirmTimer.stop()
        clipRun(["wipe"])
    }

    function clipboardKey(e) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const alt = (e.modifiers & Qt.AltModifier) !== 0
        if (k === Qt.Key_Escape) { if (clipQuery.length > 0) clipQuery = ""; else if (clipCat !== 0) clipCat = 0; else exitClipboard(); return }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { clipCopyEntry(clipCur); return }
        if (k === Qt.Key_Down || k === Qt.Key_Tab || (ctrl && (k === Qt.Key_N || k === Qt.Key_J))) { clipStep(1); return }
        if (k === Qt.Key_Up || k === Qt.Key_Backtab || (ctrl && k === Qt.Key_K)) { clipStep(-1); return }
        if (alt && k >= Qt.Key_1 && k < Qt.Key_1 + clipCats.length) { clipCat = k - Qt.Key_1; return }
        if (k === Qt.Key_Right) { clipStepCat(1); return }
        if (k === Qt.Key_Left) { clipStepCat(-1); return }
        if (k === Qt.Key_PageDown) { clipMove(stage.maxRows); return }
        if (k === Qt.Key_PageUp) { clipMove(-stage.maxRows); return }
        if (k === Qt.Key_Home) { cSel = 0; clipEnsureVisible(); return }
        if (k === Qt.Key_End) { cSel = Math.max(0, clipShown.length - 1); clipEnsureVisible(); return }
        if (k === Qt.Key_Delete) { clipDelete(clipCur); return }
        if (ctrl && k === Qt.Key_P) { clipTogglePin(clipCur); return }
        if (ctrl && k === Qt.Key_E) { clipEmpty(); return }
        if (k === Qt.Key_Backspace) { clipQuery = ctrl ? "" : clipQuery.slice(0, -1); return }
        if (ctrl && k === Qt.Key_U) { clipQuery = ""; return }
        if (!ctrl && !alt && e.text.length > 0 && e.text.charCodeAt(0) >= 32) clipQuery += e.text
    }

    // Notes
    function enterNotes() {
        if (!open) return
        closeDetail()
        view = "hub"
        focusId = "hub"
        keyNav = false
        mode = "notes"
        np.enter()
    }
    onModeChanged: if (mode !== "notes") keys.forceActiveFocus()

    // Recorder
    function recDy() { return (rIdx / 5 - 0.5) * 1.4 }

    function enterRecorder() {
        if (!open) return
        closeDetail()
        view = "hub"
        focusId = "hub"
        rIdx = 0
        keyNav = false
        mode = "recorder"
    }

    function exitRecorder() {
        keyNav = false
        mode = "panel"
    }

    function recStep(d) { rIdx = ((rIdx + d) % 6 + 6) % 6 }
    function recMove(d) { rIdx = Math.max(0, Math.min(5, rIdx + d)) }

    function recToggle() {
        if (rec.recording) { rec.stop(); open = false }
        else rec.startPanel()
    }

    function recorderKey(e) {
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        if (k === Qt.Key_Escape || k === Qt.Key_Backspace) { exitRecorder(); return }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { recToggle(); return }
        if (k === Qt.Key_Down || k === Qt.Key_S || k === Qt.Key_Tab || (ctrl && (k === Qt.Key_N || k === Qt.Key_J))) { recStep(1); return }
        if (k === Qt.Key_Up || k === Qt.Key_W || k === Qt.Key_Backtab || (ctrl && (k === Qt.Key_P || k === Qt.Key_K))) { recStep(-1); return }
        if (rIdx >= 5) { if (k === Qt.Key_Space) recToggle(); return }
        const n = rec.len(rIdx)
        if (k === Qt.Key_Left || k === Qt.Key_A) { rec.setIdx(rIdx, rec.idx(rIdx) - 1); return }
        if (k === Qt.Key_Right || k === Qt.Key_D) { rec.setIdx(rIdx, rec.idx(rIdx) + 1); return }
        if (k === Qt.Key_Space) { rec.setIdx(rIdx, (rec.idx(rIdx) + 1) % n); return }
        if (k >= Qt.Key_1 && k < Qt.Key_1 + n) { rec.setIdx(rIdx, k - Qt.Key_1); return }
    }

    // Sudo prompt
    function enterAuth(prompt, attempt, cmd) {
        if (attempt > 1) sfxPlay("error")
        sendTimer.stop()
        authPrompt = prompt
        authCmd = cmd
        authAttempt = attempt
        authText = ""
        authState = "input"
        authPending = true
        closeDetail()
        view = "hub"
        focusId = "hub"
        mode = "auth"
        keyNav = false
        popups.clear()
        open = true
    }

    function authWriteLine(line) {
        authWrite.environment = ({ QS_LINE: line })
        authWrite.command = ["timeout", "5", "sh", "-c", "printf '%s\\n' \"$QS_LINE\" > \"$XDG_RUNTIME_DIR/qs-askpass.fifo\""]
        authWrite.running = true
    }

    function authSubmit() {
        if (authText.length === 0 || authState !== "input") return
        authState = "sending"
        authPending = false
        authWriteLine("OK:" + authText)
        sendTimer.restart()
    }

    function authCancel() {
        if (authPending) { authPending = false; authWriteLine("CANCEL") }
        authText = ""
        open = false
    }

    function authKey(e) {
        if (authState !== "input") return
        const k = e.key
        const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
        const alt = (e.modifiers & Qt.AltModifier) !== 0
        if (k === Qt.Key_Escape) { authCancel(); return }
        if (k === Qt.Key_Return || k === Qt.Key_Enter) { authSubmit(); return }
        if (k === Qt.Key_Backspace) { authText = ctrl ? "" : authText.slice(0, -1); return }
        if (ctrl && k === Qt.Key_U) { authText = ""; return }
        if (!ctrl && !alt && e.text.length > 0 && e.text.charCodeAt(0) >= 32) authText += e.text
    }

    // Keyboard
    function vis(id) {
        if (id === "info" || id === "speed") return focusId === id
        if (id === "ee" || id === "apps") return focusId === id
        return view === "all" || sec === (id === "detail" ? "toggles" : id)
    }

    function toggleAll() {
        sfxPlay("click")
        focusId = "hub"
        view = (view === "all") ? "hub" : "all"
    }

    function goto(id) {
        focusId = id
        if (view === "hub" && id !== "hub") view = "side"
        else if (view === "side" && id === "hub") view = "hub"
    }

    function toggleUnder(id) {
        sfxPlay("click")
        closeDetail()
        if (focusId === id) { focusId = "hub"; view = "hub" }
        else { focusId = id; view = "side" }
    }

    function back() {
        if (trayOpen >= 0) {
            if (trayStack.length > 0) trayAct({ kind: "back" })
            else trayClose()
            return
        }
        if (focusId === "detail") { closeDetail(); goto("toggles") }
        else if (focusId === "ee") goto("sound")
        else if (focusId !== "hub") goto("hub")
        else if (view === "all") view = "hub"
        else open = false
    }

    // Sound effects
    Component.onCompleted: {
        if (enableLock) {
            const lc = Qt.createComponent(Qt.resolvedUrl("LockScreen.qml"))
            if (lc.status === Component.Ready) lockScreen = lc.createObject(root)
            else console.warn("LockScreen.qml not loaded: " + lc.errorString())
        }

        const c = Qt.createComponent(Qt.resolvedUrl("Sfx.qml"))
        if (c.status === Component.Ready)
            sfx = c.createObject(root, { volume: Qt.binding(() => sfxVolume), navOn: Qt.binding(() => sfxNav),
                                         uiOn: Qt.binding(() => sfxUi), notifOn: Qt.binding(() => sfxNotif) })
        else
            console.warn("Sfx.qml not loaded (is qt6-multimedia installed?), using mpv/ffplay/pw-play instead: " + c.errorString())
    }

    property double sfxLastAt: 0
    property real panelSfxGain: 0.55
    function sfxPlay(which, gain) {
        if (!sfxOn) return
        const name = which === "nav" ? "tick" : which
        const g = gain === undefined ? 1 : gain
        sfxLastAt = Date.now()
        if (sfx) { sfx.play(name, g); return }
        const multi = name === "tick" || name === "click" || name === "detent"
        Quickshell.execDetached(["pw-play", "--volume", String(sfxVolume * g),
            Quickshell.shellPath("sfx/ef_" + name + (multi ? "0" : "") + ".wav")])
    }
    function sfxToggle(nowOn) { sfxPlay(nowOn ? "toggle_on" : "toggle_off") }

    function hasOwnSound(n) {
        const h = n.hints || {}
        if (h["suppress-sound"] === true || h["sound-file"] || h["sound-name"]) return true
        const id = ((n.appName || "") + " " + (n.desktopEntry || "")).toLowerCase()
        for (let i = 0; i < ownSoundApps.length; i++) if (id.indexOf(ownSoundApps[i]) >= 0) return true
        return false
    }

    function navSig() {
        return [focusId, view, tIdx, dIdx, sIdx, nIdx, aIdx, eIdx, tmIdx, trayOpen, sel, cSel, clipCat, rIdx, rec.iQual, rec.iArea, rec.iFps, rec.iRate, rec.iAudio].join("|")
    }

    function handleKey(e) {
        const m = mode
        const before = navSig()
        handleKeyInner(e)
        if (!sfxOn || m === "auth" || mode !== m) return
        const k = e.key
        let nav
        if (m === "panel") {
            nav = !(e.modifiers & Qt.ControlModifier) && (k === Qt.Key_Up || k === Qt.Key_Down || k === Qt.Key_Left || k === Qt.Key_Right
                  || k === Qt.Key_W || k === Qt.Key_A || k === Qt.Key_S || k === Qt.Key_D)
        } else if (m === "recorder") {
            nav = k === Qt.Key_Up || k === Qt.Key_Down || k === Qt.Key_Left || k === Qt.Key_Right || k === Qt.Key_Tab || k === Qt.Key_Backtab
                  || k === Qt.Key_W || k === Qt.Key_A || k === Qt.Key_S || k === Qt.Key_D || k === Qt.Key_Space
                  || k === Qt.Key_1 || k === Qt.Key_2 || k === Qt.Key_3
        } else {
            const ctrl = (e.modifiers & Qt.ControlModifier) !== 0
            nav = k === Qt.Key_Up || k === Qt.Key_Down || k === Qt.Key_Tab || k === Qt.Key_Backtab
                  || k === Qt.Key_PageUp || k === Qt.Key_PageDown || k === Qt.Key_Home || k === Qt.Key_End
                  || (ctrl && (k === Qt.Key_N || k === Qt.Key_J || k === Qt.Key_K || k === Qt.Key_P))
        }
        if (nav && navSig() !== before) sfxPlay("nav")
    }

    function handleKeyInner(e) {
        const k = e.key
        e.accepted = true
        keyNav = true
        if (mode === "auth") { authKey(e); return }
        if (mode === "launcher") { launcherKey(e); return }
        if (mode === "clipboard") { clipboardKey(e); return }
        if (mode === "recorder") { recorderKey(e); return }
        if (mode === "notes") { if (k === Qt.Key_Escape) open = false; return }
        if (k === Qt.Key_Escape) { back(); return }
        if ((e.modifiers & Qt.ControlModifier) && k === Qt.Key_I) { toggleUnder("info"); return }
        if ((e.modifiers & Qt.ControlModifier) && k === Qt.Key_S) { if (!e.isAutoRepeat) toggleUnder("speed"); return }
        if (focusId === "hub") {
            const ctrl0 = (e.modifiers & Qt.ControlModifier) !== 0
            const alt0 = (e.modifiers & Qt.AltModifier) !== 0
            const meta0 = (e.modifiers & Qt.MetaModifier) !== 0
            if (ctrl0 && k === Qt.Key_V) { enterClipboard(); return }
            if (ctrl0 && k === Qt.Key_R) { enterRecorder(); return }
            if (ctrl0 && k === Qt.Key_N) { enterNotes(); return }
            const ch = e.text.length > 0 ? e.text.charCodeAt(0) : 0
            if (!ctrl0 && !alt0 && !meta0 && ch > 32 && ch !== 127) { enterLauncher(e.text); return }
        } else if (k === Qt.Key_Q) { open = false; return }
        const up = k === Qt.Key_W || k === Qt.Key_Up
        const dn = k === Qt.Key_S || k === Qt.Key_Down
        const lf = k === Qt.Key_A || k === Qt.Key_Left
        const rt = k === Qt.Key_D || k === Qt.Key_Right
        const ok = k === Qt.Key_Return || k === Qt.Key_Enter
        const sp = k === Qt.Key_Space

        switch (focusId) {
        case "hub":
            if (k === Qt.Key_Up) goto("media")
            else if (k === Qt.Key_Down) goto("toggles")
            else if (k === Qt.Key_Left) goto("sound")
            else if (k === Qt.Key_Right) goto("notifs")
            else if (ok) { open = false; showoff.open() }
            else if (sp) toggleAll()
            break
        case "media":
            if (dn) goto("hub")
            else if (up) { if (trayItems.length > 0) goto("apps") }
            else if ((lf || rt) && (e.modifiers & Qt.ShiftModifier)) { if (!e.isAutoRepeat) mediaCall(rt ? "next" : "previous") }
            else if (lf || rt) seekBy(rt ? 5 : -5)
            else if (ok || sp) mediaCall("toggle")
            break
        case "apps":
            if (trayOpen >= 0) {
                if (up) trayMove(-1)
                else if (dn) trayMove(1)
                else if (lf) back()
                else if (ok || sp) trayAct(trayRows()[tmIdx])
                break
            }
            if (dn) goto("media")
            else if (lf) aIdx = Math.max(0, aIdx - 1)
            else if (rt) aIdx = Math.max(0, Math.min(trayItems.length - 1, aIdx + 1))
            else if (ok) trayToggle(aIdx)
            else if (sp && trayItems[aIdx]) trayItems[aIdx].secondaryActivate()
            break
        case "sound":
            if (lf) sIdx = Math.min(soundRows.length - 1, sIdx + 1)
            else if (rt) { if (sIdx <= 0) goto("hub"); else sIdx = Math.min(sIdx, soundRows.length - 1) - 1 }
            else if (up) rowAdj(curSoundRow(), 5)
            else if (dn) rowAdj(curSoundRow(), -5)
            else if (ok) rowAct(curSoundRow())
            else if (sp) rowAlt(curSoundRow())
            else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) audio.cycleOutput(k === Qt.Key_Backtab ? -1 : 1)
            else if (k === Qt.Key_P) openMixer()
            break
        case "info":
            break
        case "speed":
            if (ok || sp) speedBox.start()
            break
        case "notifs":
            if (lf) goto("hub")
            else if (up) nIdx = Math.max(0, Math.min(nIdx, inboxRows.length - 1) - 1)
            else if (dn) nIdx = Math.max(0, Math.min(inboxRows.length - 1, nIdx + 1))
            else if (ok) inboxAct()
            else if (k === Qt.Key_Delete) { if (e.modifiers & Qt.ShiftModifier) clearNotifs(); else inboxClear() }
            break
        case "ee": {
            const ei = Math.min(eIdx, eeRows.length - 1)
            const er = eeRows[ei]
            if (up) eIdx = Math.max(0, ei - 1)
            else if (dn) eIdx = Math.min(eeRows.length - 1, ei + 1)
            else if ((lf || rt) && er && (er.k === "out" || er.k === "in")) eeCycle(er.k, rt ? 1 : -1)
            else if (rt) goto("sound")
            else if (ok) eeAct(er)
            else if (sp) eeToggleBypass()
            break
        }
        case "toggles": {
            const tile = sysOrder[tIdx]
            if (lf || rt) {
                const big = tIdx < 4, col = big ? tIdx % 2 : tIdx % 4, last = big ? 1 : 3
                if (lf && col > 0) tIdx--
                else if (rt && col < last) tIdx++
            }
            else if (up) {
                if (tIdx < 2) goto("hub")
                else if (tIdx < 4) tIdx -= 2
                else if (tIdx < 8) tIdx = 2 + Math.floor((tIdx - 4) / 2)
                else tIdx -= 4
            }
            else if (dn) {
                if (tIdx < 2) tIdx += 2
                else if (tIdx < 4) tIdx = 4 + (tIdx - 2) * 2
                else if (tIdx < 8) tIdx += 4
            }
            else if (ok) toggleAct(tile, false)
            else if (sp) toggleAct(tile, true)
            else if (tile === 4 && k === Qt.Key_1) caffeineFor(5)
            else if (tile === 4 && k === Qt.Key_2) caffeineFor(15)
            else if (tile === 4 && k === Qt.Key_3) caffeineFor(360)
            else if (tile === 4 && k === Qt.Key_4) { caffeineUntil = 0; caffeine = true }
            else if (tile === 6 && k >= Qt.Key_1 && k <= Qt.Key_3) nightPick(k - Qt.Key_1)
            else if (tile === 11 && k >= Qt.Key_1 && k <= Qt.Key_3) energyPick(k - Qt.Key_1)
            break
        }
        case "detail":
            if (up) dIdx = Math.max(0, dIdx - 1)
            else if (dn) dIdx = Math.max(0, Math.min(detailRows.length - 1, dIdx + 1))
            else if (lf) back()
            else if (ok) rowAct(curRow())
            else if (sp) { if (detail === "wifi") toggleWifi(); else if (detail === "bt") toggleBt() }
            else if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
                if (detail === "bt" && adapter && adapter.enabled) adapter.discovering = !adapter.discovering
                else if (detail === "wifi") wifiScan.running = true
            }
            else if (k === Qt.Key_Backspace) {
                const r = curRow()
                if (r && r.type === "bt") r.dev.forget()
            }
            break
        }
    }

    // Services
    SystemClock { id: clock; precision: SystemClock.Minutes }

    ListModel { id: popups }

    property var lockScreen: null
    readonly property bool isLocked: lockScreen !== null && lockScreen.locked === true
    Connections {
        target: root.lockScreen
        ignoreUnknownSignals: true
        function onLockedChanged() {
            console.log("[shell] lock.locked=" + root.lockScreen.locked + " isLocked=" + root.isLocked + " open=" + root.open)
            if (root.isLocked) { root.open = false; popups.clear() }
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        onNotification: n => {
            n.tracked = true
            if (n.lastGeneration) return
            root.routeNotif(n)
            if (root.dnd || root.fullscreenOn) return
            if (!root.hasOwnSound(n)) root.sfxPlay("notif")
        }
    }

    // Notifications from the workspace squares
    property var wsAlerts: ({})
    property var dropCard: null
    property var notifQueue: []
    Process {
        id: notifClients
        command: ["sh", "-c", "hyprctl -j monitors; echo @@NQ@@; hyprctl -j clients"]
        stdout: StdioCollector { onStreamFinished: root.placeNotifs(text) }
    }
    function routeNotif(n) {
        notifQueue.push({ app: n.appName || "", entry: n.desktopEntry || "", summary: n.summary || "", body: n.body || "",
                          critical: n.urgency === NotificationUrgency.Critical })
        if (!notifClients.running) notifClients.running = true
    }
    function notifTarget(cs, it, seen) {
        const norm = x => String(x || "").toLowerCase().replace(/\.desktop$/, "")
        const names = [norm(it.app), norm(it.entry)].filter(x => x.length >= 3)
        names.slice().forEach(x => { const l = x.split(".").pop(); if (l.length >= 3 && names.indexOf(l) < 0) names.push(l) })
        if (names.length === 0) return null
        let best = null
        for (const c of cs) {
            if (!c.mapped || !c.workspace) continue
            const cls = [norm(c.class), norm(c.initialClass)].filter(x => x.length > 0)
            const hit = cls.some(k => names.some(a => k === a || k.indexOf(a) >= 0 || a.indexOf(k) >= 0))
            if (!hit) continue
            const w = c.workspace
            let t = null
            if (w.id >= 1 && w.id <= 10) t = { key: String(w.id), special: false, index: w.id - 1 }
            else { const i = ["special:a", "special:s", "special:d"].indexOf(w.name); if (i >= 0) t = { key: w.name, special: true, index: i } }
            const hid = seen[w.name] ? 0 : 1
            if (t && (!best || hid > best.h || (hid === best.h && c.focusHistoryID < best.f))) best = { h: hid, f: c.focusHistoryID, t: t }
        }
        return best ? best.t : null
    }
    function placeNotifs(text) {
        let cs = [], ms = []
        const parts = text.split("@@NQ@@")
        try { ms = JSON.parse(parts[0]) } catch (e) {}
        try { cs = JSON.parse(parts[1]) } catch (e) {}
        const seen = {}
        for (const m of ms) {
            if (m.specialWorkspace && m.specialWorkspace.name) seen[m.specialWorkspace.name] = true
            else if (m.activeWorkspace) seen[m.activeWorkspace.name] = true
        }
        const q = notifQueue
        notifQueue = []
        for (const it of q) {
            const t = notifTarget(cs, it, seen)
            if (t) markUnread(t)
            const quiet = dnd || fullscreenOn || open || isLocked || !Settings.o.notifCards
            console.log("[notifdbg] app=" + it.app + " target=" + (t ? t.key : "none") + " dnd=" + dnd + " fs=" + fullscreenOn + " open=" + open + " locked=" + isLocked + " lockObj=" + (lockScreen ? lockScreen.locked : "null"))
            if (!t) {
                if (!quiet) popups.append({ summary: it.summary, body: it.body, app: it.app, critical: it.critical })
                continue
            }
            if (quiet) { alertWs(t.key, 3000); continue }
            const ms = it.critical ? 15000 : Math.max(2, Settings.o.notifCardSec) * 1000
            const same = dropCard && dropCard.key === t.key
            if (dropCard && !same) clearAlert(dropCard.key)
            dropCard = { key: t.key, special: t.special, index: t.index, app: it.app, summary: it.summary, body: it.body,
                         critical: it.critical, n: same ? dropCard.n + 1 : 1 }
            alertWs(t.key, ms)
            dropTimer.interval = ms
            dropTimer.restart()
        }
    }
    function alertWs(key, ms) {
        const a = Object.assign({}, wsAlerts)
        a[key] = Math.max(a[key] || 0, Date.now() + ms)
        wsAlerts = a
    }
    function clearAlert(key) {
        if (wsAlerts[key] === undefined) return
        const a = Object.assign({}, wsAlerts)
        delete a[key]
        wsAlerts = a
    }
    property var wsUnread: ({})
    function wsActive(key) {
        const l = key.indexOf("special:") === 0 ? specialWs : regularWs
        const w = l.find(x => String(x.id) === key)
        return !!w && w.active
    }
    function markUnread(t) {
        if (wsActive(t.key)) return
        const u = Object.assign({}, wsUnread)
        u[t.key] = true
        wsUnread = u
    }
    function readKey(k) {
        if (!wsUnread[k]) return
        const u = Object.assign({}, wsUnread)
        delete u[k]
        wsUnread = u
    }
    function readVisited() {
        let u = null
        for (const k in wsUnread) if (wsActive(k)) { if (!u) u = Object.assign({}, wsUnread); delete u[k] }
        if (u) wsUnread = u
    }
    onRegularWsChanged: readVisited()
    onSpecialWsChanged: readVisited()
    onNotifTotalChanged: if (notifTotal === 0) wsUnread = ({})
    function closeDrop() { if (dropCard) { clearAlert(dropCard.key); dropCard = null } }
    function openDrop() {
        const c = dropCard
        if (!c) return
        closeDrop()
        if (c.special) {
            if (!specialWs[c.index].active) Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.workspace.toggle_special('" + c.key.slice(8) + "'))"])
        } else Quickshell.execDetached(["hyprctl", "eval", "hl.dispatch(hl.dsp.focus({ workspace = " + (c.index + 1) + " }))"])
    }
    Timer { id: dropTimer; onTriggered: root.closeDrop() }
    readonly property bool dropBlocked: fullscreenOn || open || isLocked || dnd
    onDropBlockedChanged: if (dropBlocked && dropCard) { const k = dropCard.key; dropCard = null; dropTimer.stop(); clearAlert(k); alertWs(k, 3000) }
    Timer {
        interval: 200; repeat: true
        running: Object.keys(root.wsAlerts).length > 0
        onTriggered: {
            const now = Date.now(), a = {}
            let changed = false
            for (const k in root.wsAlerts) {
                if (root.wsAlerts[k] > now) a[k] = root.wsAlerts[k]
                else changed = true
            }
            if (changed) root.wsAlerts = a
        }
    }
    readonly property var wsAlertSet: {
        const o = {}
        for (const k in wsAlerts) o[k] = true
        return o
    }
    NotifDrop {
        atBottom: false; count: 10
        card: root.dropCard && !root.dropCard.special ? root.dropCard : null
        onActivated: root.openDrop()
        onDismissed: root.closeDrop()
    }
    NotifDrop {
        atBottom: true; count: 3
        card: root.dropCard && root.dropCard.special ? root.dropCard : null
        onActivated: root.openDrop()
        onDismissed: root.closeDrop()
    }

    Process {
        id: readWifi
        command: ["nmcli", "radio", "wifi"]
        stdout: StdioCollector { onStreamFinished: root.wifiOn = text.trim() === "enabled" }
    }
    Process {
        id: wifiScan
        command: ["nmcli", "-t", "-f", "IN-USE,SSID,SIGNAL,SECURITY", "device", "wifi", "list"]
        stdout: StdioCollector { onStreamFinished: root.parseWifi(text) }
    }
    Process { id: setWifi; onExited: { readWifi.running = true; wifiScan.running = true } }
    Process { id: wifiConnect; onExited: wifiScan.running = true }

    Process {
        id: briRead
        command: ["brightnessctl", "-m"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split(",")
                if (f.length > 3) root.brightness = parseInt(f[3])
            }
        }
    }
    Process { id: briSet }

    Timer {
        interval: 1000
        repeat: true
        running: root.caffeine && root.caffeineUntil > 0
        onTriggered: {
            root.nowMs = Date.now()
            if (root.nowMs >= root.caffeineUntil) { root.caffeine = false; root.caffeineUntil = 0 }
        }
    }

    Process {
        id: inhibit
        running: root.caffeine
        command: ["systemd-inhibit", "--what=idle", "--who=quickshell", "--why=caffeine", "sleep", "infinity"]
    }

    Process { id: powerProc }

    QsMenuOpener { id: trayOpener; menu: root.trayMenu }

    Process { id: authWrite }
    Timer {
        id: sendTimer
        interval: 700
        onTriggered: { root.authText = ""; authWrite.environment = ({}); root.open = false }
    }

    FileView {
        id: fStat
        path: "/proc/stat"
        onLoaded: {
            const st = text()
            const cores = [], prev = root.lastCores
            st.split("\n").forEach(l => {
                if (!/^cpu\d/.test(l)) return
                const v = l.trim().split(/\s+/).slice(1).map(Number)
                cores.push({ idle: v[3] + v[4], total: v.reduce((x, y) => x + y, 0) })
            })
            root.coreLoads = cores.map((c, i) => (prev[i] && c.total > prev[i].total)
                                       ? 1 - (c.idle - prev[i].idle) / (c.total - prev[i].total) : 0)
            root.lastCores = cores
            const c = st.slice(0, st.indexOf("\n")).trim().split(/\s+/).slice(1).map(Number)
            if (c.length < 5) return
            const idle = c[3] + c[4]
            const total = c.reduce((x, y) => x + y, 0)
            if (root.lastTotal > 0 && total > root.lastTotal) root.cpu = 1 - (idle - root.lastIdle) / (total - root.lastTotal)
            root.lastIdle = idle
            root.lastTotal = total
        }
    }
    FileView {
        id: fMem
        path: "/proc/meminfo"
        onLoaded: {
            const mem = text()
            const mt = /MemTotal:\s+(\d+)/.exec(mem), ma = /MemAvailable:\s+(\d+)/.exec(mem)
            if (mt && ma) { root.memTotal = Number(mt[1]); root.memUsed = root.memTotal - Number(ma[1]) }
            const st = /SwapTotal:\s+(\d+)/.exec(mem), sf = /SwapFree:\s+(\d+)/.exec(mem)
            if (st && sf) { root.swapTotal = Number(st[1]); root.swapUsed = root.swapTotal - Number(sf[1]) }
        }
    }
    FileView { id: fTemp; path: "/sys/class/thermal/thermal_zone0/temp"; printErrors: false; onLoaded: root.tempC = (parseInt(text()) || 0) / 1000 }
    FileView { id: fUp; path: "/proc/uptime"; onLoaded: root.uptime = root.fmtUptime(parseFloat(text()) || 0) }

    function fmtUptime(sec) {
        const d = Math.floor(sec / 86400), h = Math.floor(sec % 86400 / 3600), m = Math.floor(sec % 3600 / 60)
        const out = []
        if (d > 0) out.push(d + (d === 1 ? " day" : " days"))
        if (h > 0) out.push(h + (h === 1 ? " hour" : " hours"))
        if (d === 0) out.push(m + (m === 1 ? " minute" : " minutes"))
        return out.join(", ")
    }

    function readSys() {
        fStat.reload(); fMem.reload(); fTemp.reload(); fUp.reload()
        if (focusId === "info") { fLoad.reload(); fNet.reload(); if (!topProc.running) topProc.running = true }
    }

    // Ctrl+I system info
    property real swapTotal: 0
    property real swapUsed: 0
    property var coreLoads: []
    property var lastCores: []
    property string loadAvg: ""
    property string procCount: ""
    property var disks: []
    property string netIface: ""
    property string netIp: ""
    property real rxRate: 0
    property real txRate: 0
    property real lastRx: -1
    property real lastTx: -1
    property real lastNetAt: 0
    property var topProcs: []
    property string sysHost: ""
    property string sysKernel: ""
    property string sysOs: ""
    property string sysCpu: ""

    FileView { path: "/proc/sys/kernel/hostname"; onLoaded: root.sysHost = text().trim() }
    FileView { path: "/proc/sys/kernel/osrelease"; onLoaded: root.sysKernel = text().trim() }
    FileView { path: "/etc/os-release"; printErrors: false; onLoaded: { const m = /PRETTY_NAME="?([^"\n]*)/.exec(text()); root.sysOs = m ? m[1] : "" } }
    FileView {
        path: "/proc/cpuinfo"
        onLoaded: {
            const m = /model name\s*:\s*(.*)/.exec(text())
            root.sysCpu = m ? m[1].replace(/\(R\)|\(TM\)|CPU|@.*$/g, "").replace(/\s+/g, " ").trim() : ""
        }
    }
    FileView {
        id: fLoad
        path: "/proc/loadavg"
        onLoaded: {
            const f = text().trim().split(/\s+/)
            root.loadAvg = f.slice(0, 3).join("  ")
            root.procCount = (f[3] || "").split("/")[1] || ""
        }
    }
    FileView {
        id: fNet
        path: "/proc/net/dev"
        onLoaded: {
            let rx = 0, tx = 0
            text().split("\n").slice(2).forEach(l => {
                const i = l.indexOf(":")
                if (i < 0) return
                const name = l.slice(0, i).trim()
                if (name === "lo") return
                if (root.netIface && name !== root.netIface) return
                const v = l.slice(i + 1).trim().split(/\s+/).map(Number)
                rx += v[0]; tx += v[8]
            })
            const now = Date.now()
            if (root.lastRx >= 0 && now > root.lastNetAt) {
                const dt = (now - root.lastNetAt) / 1000
                root.rxRate = Math.max(0, (rx - root.lastRx) / dt)
                root.txRate = Math.max(0, (tx - root.lastTx) / dt)
            }
            root.lastRx = rx; root.lastTx = tx; root.lastNetAt = now
        }
    }
    Process {
        id: diskInfo
        command: ["df", "-B1", "--output=target,size,used,avail", "/", "/boot"]
        stdout: StdioCollector {
            onStreamFinished: {
                const names = { "/": "Linux  /", "/boot": "Boot" }
                root.disks = text.trim().split("\n").slice(1).map(l => {
                    const f = l.trim().split(/\s+/)
                    return { name: names[f[0]] || f[0], size: Number(f[1]), used: Number(f[2]), avail: Number(f[3]) }
                }).filter(d => d.size > 0)
            }
        }
    }
    Process {
        id: netInfo
        command: ["ip", "-4", "-o", "route", "get", "1.1.1.1"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = /dev\s+(\S+)/.exec(text), a = /src\s+(\S+)/.exec(text)
                const iface = d ? d[1] : ""
                if (iface !== root.netIface) { root.lastRx = -1; root.rxRate = 0; root.txRate = 0 }
                root.netIface = iface
                root.netIp = a ? a[1] : ""
            }
        }
        onExited: (code) => { if (code !== 0) { root.netIface = ""; root.netIp = "" } }
    }
    Process {
        id: topProc
        command: ["sh", "-c", "top -b -n2 -d0.5 -o %CPU -w 200 | awk '/^ *PID/{n++; next} n==2' | head -n 6"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.topProcs = text.trim().split("\n").map(l => l.trim().split(/\s+/))
                    .filter(f => f.length >= 12 && f[11] !== "top")
                    .slice(0, 5)
                    .map(f => ({ name: f.slice(11).join(" "), cpu: parseFloat(f[8]) || 0, mem: parseFloat(f[9]) || 0 }))
            }
        }
    }
    Timer {
        interval: 10000
        repeat: true
        triggeredOnStart: true
        running: root.open && root.mode === "panel" && root.focusId === "info"
        onTriggered: { diskInfo.running = true; netInfo.running = true }
    }

    function fmtBytes(b) {
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0
        while (b >= 1000 && i < u.length - 1) { b /= 1000; i++ }
        return (i === 0 || b >= 100 ? Math.round(b) : b.toFixed(1)) + " " + u[i]
    }
    function fmtRate(b) { return fmtBytes(b) + "/s" }
    function battExtra() {
        const d = UPower.displayDevice
        if (!d || !d.isPresent) return ""
        const out = []
        if (d.changeRate > 0.05) out.push(d.changeRate.toFixed(1) + " W")
        if (d.state === UPowerDeviceState.Charging && d.timeToFull > 0)
            out.push("full in " + Math.floor(d.timeToFull / 3600) + "h " + Math.floor((d.timeToFull % 3600) / 60) + "m")
        if (d.healthSupported && d.healthPercentage > 0) out.push("health " + Math.round(d.healthPercentage) + "%")
        return out.join("  ·  ")
    }
    function wifiSignal() {
        for (let i = 0; i < wifiNets.length; i++) if (wifiNets[i].active) return wifiNets[i].signal
        return -1
    }

    // Ping
    property real pingMs: -1
    property string pingHost: "1.1.1.1"
    Process {
        id: pingProc
        command: ["ping", "-n", "-c", "1", "-W", "1", root.pingHost]
        stdout: StdioCollector {
            onStreamFinished: {
                const m = /time=([\d.]+)/.exec(text)
                root.pingMs = m ? parseFloat(m[1]) : -1
            }
        }
    }
    Timer {
        interval: 1500
        repeat: true
        triggeredOnStart: true
        running: root.open && root.mode === "panel"
        onTriggered: if (!pingProc.running) pingProc.running = true
    }

    Process {
        id: diskProc
        command: ["df", "--output=pcent", "/"]
        stdout: StdioCollector { onStreamFinished: { const l = text.trim().split("\n"); root.disk = (parseInt(l[l.length - 1]) || 0) / 100 } }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.open && root.mode === "panel"
        triggeredOnStart: true
        onTriggered: root.readSys()
        onRunningChanged: if (running) diskProc.running = true
    }
    Timer { interval: 8000; repeat: true; running: root.open && root.detail === "wifi"; onTriggered: wifiScan.running = true }

    // Clipboard services
    Process { running: true; command: ["wl-paste", "--type", "text", "--watch", "bash", root.clipScript, "store", "text"] }
    Process { running: true; command: ["wl-paste", "--type", "image", "--watch", "bash", root.clipScript, "store", "image"] }

    Process {
        id: clipList
        command: ["bash", root.clipScript, "list"]
        stdout: StdioCollector { onStreamFinished: root.parseClip(text) }
    }
    Process { id: clipCmd; onExited: clipList.running = true }
    Process { id: clipCopyProc }
    Timer { id: clipConfirmTimer; interval: 3000; onTriggered: root.clipConfirm = false }

    // Workspace indicators
    property bool superHeld: false
    Timer { id: superWait; interval: 120; onTriggered: root.superHeld = true }
    function superKey(down) { if (down) { if (!superHeld) superWait.restart() } else { superWait.stop(); superHeld = false } }
    WsStrip { atBottom: false; items: root.regularWs; hidden: root.fullscreenOn && !root.superHeld; recording: rec.recording; alerts: root.wsAlertSet; unread: root.wsUnread; reels: root.reels }
    WsStrip { atBottom: true;  items: root.specialWs; hidden: root.fullscreenOn && !root.superHeld; recording: rec.recording; alerts: root.wsAlertSet; unread: root.wsUnread; reels: root.reels }

    SideLines { mixer: audio; hidden: root.isLocked || root.open || overview.show; fullscreen: root.fullscreenOn }

    WinVol { id: winVol; mixer: audio; hidden: root.isLocked || root.open || overview.show }
    property bool shiftDown: false

    BlackHole { id: blackHole; hidden: root.fullscreenOn || root.isLocked || root.open || overview.show }

    property bool fullscreenOn: false
    onFullscreenOnChanged: if (fullscreenOn) popups.clear()
    Process {
        id: fsProc
        running: true
        command: ["sh", "-c", "printf '[%s,%s]' \"$(hyprctl monitors -j)\" \"$(hyprctl workspaces -j)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text)
                    const mon = d[0].find(m => m.focused) || d[0][0]
                    const sp = mon.specialWorkspace && mon.specialWorkspace.name
                    const want = sp ? sp : mon.activeWorkspace.name
                    const ws = d[1].find(w => w.name === want)
                    root.fullscreenOn = !!ws && ws.hasfullscreen === true
                } catch (e) { root.fullscreenOn = false }
            }
        }
    }
    Timer { id: fsTimer; interval: 40; onTriggered: fsProc.running = true }

    property real swipeVol: 0
    property var reels: ({})
    Timer { interval: 800; running: true; onTriggered: Quickshell.execDetached(["hyprctl", "eval", "if riceReel then riceReel('tell') end; if riceFocus then riceFocus('tell') end"]) }
    property var focusRect: null
    FocusCorners { rect: root.focusRect; hidden: root.fullscreenOn || root.isLocked }
    property var sideCounts: ({})
    readonly property string viewKey: { const w = specialWs.find(x => x.active) || regularWs.find(x => x.active); return w ? String(w.id) : "" }
    readonly property var sideNow: reels[viewKey] && sideCounts[viewKey] || null
    SideStrip { count: root.sideNow ? root.sideNow.n : 0; current: root.sideNow ? root.sideNow.i : 0; hidden: root.fullscreenOn || root.isLocked }
    function swipe(a) {
        if (a[0] === "rice-ring") { if (ringLoader.item) ringLoader.item.place(a); return }
        if (a[0] === "rice-shift") { shiftDown = a[1] === "1"; return }
        if (a[0] === "rice-winvol") { winVol.scroll(parseFloat(a[1]) || 0); return }
        if (a[0] === "rice-super") superKey(a[1] === "1")
        if (a[0] === "rice-super" && a[1] === "0") { shiftDown = false; winVol.superUp(); return }
        if (a[0] === "rice-focus") { const n = a.slice(1).map(Number); focusRect = n.length === 4 ? { x: n[0], y: n[1], w: n[2], h: n[3] } : null; return }
        if (a[0] === "rice-side") { const c = Object.assign({}, sideCounts); c[a[1]] = { n: parseInt(a[2]) || 0, i: (parseInt(a[3]) || 1) - 1 }; sideCounts = c }
        if (a[0] === "rice-reel") {
            const r = {}
            for (const n of (a[1] || "").split(",")) if (n) r[n] = true
            reels = r
        }
        if (a[0] !== "rice-swipe") return
        const dy = parseFloat(a[3]) || 0
        const dVol = -dy * 0.002 * Settings.o.swipeVolume
        if (a[1] === "volume") {
            if (Settings.o.swipeVolume <= 0) return
            if (a[2] === "start") swipeVol = Math.min(1, audio.volume)
            if (a[2] === "end") return
            swipeVol = audio.clamp01(swipeVol + dVol)
            audio.setVolume(swipeVol)
        } else if (a[1] === "winvol") {
            if (Settings.o.swipeVolume <= 0 || a[2] === "end") return
            winVol.scroll(dVol / Settings.o.volStep)
        } else if (a[1] === "overview" && !open && !emoji.busy && !shot.busy && !capShot.busy) {
            if (a[2] === "end") overview.swipeEnd(a[3] === "1")
            else overview.swipeMove(a[2] === "start", dy)
        }
    }

    readonly property var fsEvents: ({ fullscreen: 1, workspace: 1, workspacev2: 1, focusedmon: 1, activewindow: 1, openwindow: 1, closewindow: 1, movewindowv2: 1, activespecial: 1, activespecialv2: 1 })
    Connections {
        target: Hyprland
        function onRawEvent(event) {
            const n = event.name
            if (n === "custom") { root.swipe(String(event.data).split(" ")); return }
            if (n === "activespecial" || n === "activespecialv2") Hyprland.refreshMonitors()
            if (n === "activespecial" || n === "workspace") root.readKey(String(event.data).split(",")[0])
            if (root.fsEvents[n] === 1) fsTimer.restart()
        }
    }

    // Notification toasts
    PanelWindow {
        id: toastWin
        readonly property real toastW: 360
        readonly property real wire: 44
        visible: popups.count > 0 && !root.open && !root.fullscreenOn
        anchors { top: true; right: true }
        margins { top: blackHole.alive ? 34 + blackHole.size : 24 }
        implicitWidth: toastW + wire
        implicitHeight: toastCol.implicitHeight
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.namespace: "toast"
        WlrLayershell.layer: WlrLayer.Overlay

        Column {
            id: toastCol
            width: parent.width
            spacing: 12
            Repeater {
                model: popups
                Item {
                    id: toast
                    required property string summary
                    required property string body
                    required property string app
                    required property bool critical
                    required property int index
                    width: toastWin.width
                    height: tbox.height

                    property bool alive: false
                    Component.onCompleted: alive = true
                    function dismiss() { if (alive) { alive = false; goneTimer.start() } }
                    Timer { id: goneTimer; interval: 260; onTriggered: popups.remove(toast.index) }
                    Timer { interval: toast.critical ? 15000 : 6000; running: true; onTriggered: toast.dismiss() }

                    Line {
                        x: toastWin.toastW
                        y: tbox.height / 2 - 1
                        width: toastWin.wire
                        height: 2
                        fromEnd: true
                        shown: toast.alive
                    }

                    Box {
                        id: tbox
                        x: 0
                        width: toastWin.toastW
                        height: tcol.implicitHeight + 24
                        shown: toast.alive
                        slideX: 60
                        focused: toast.critical

                        Column {
                            id: tcol
                            x: 14
                            y: 12
                            width: parent.width - 28
                            spacing: 3
                            Text { textFormat: Text.PlainText; width: parent.width; text: toast.app.toUpperCase(); color: Theme.c("#80ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 10; elide: Text.ElideRight }
                            Text { textFormat: Text.PlainText; width: parent.width; text: toast.summary; color: Theme.c("white"); font.family: "IBM Plex Sans"; font.pixelSize: 14; font.weight: Font.Medium; elide: Text.ElideRight }
                            Text { textFormat: Text.PlainText; width: parent.width; text: toast.body; color: Theme.c("#b3ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 12; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; visible: toast.body.length > 0 }
                        }
                        MouseArea { anchors.fill: parent; onClicked: toast.dismiss() }
                    }
                }
            }
        }
    }

    // Main panel
    PanelWindow {
        id: win
        visible: root.open || stage.opacity > 0.01
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "panel"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.open && !shot.picking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        Item {
            id: stage
            readonly property real fit: Math.min(1, win.width / 1340, win.height / 960)
            anchors.centerIn: parent
            width: win.width / fit
            height: win.height / fit
            opacity: root.open ? 1 : 0
            scale: fit * (root.open ? 1 : Motion.fromScale)
            Behavior on opacity { NumberAnimation { duration: root.open ? Motion.openMs : Motion.closeMs; easing.type: Motion.fade } }
            Behavior on scale { NumberAnimation { duration: root.open ? Motion.openMs : Motion.closeMs; easing.type: Easing.BezierSpline; easing.bezierCurve: root.open ? Motion.punch : Motion.punchOut } }

            readonly property real cx: width / 2
            readonly property real cy: height / 2 - 60
            readonly property real hubTop: cy - 75
            readonly property int maxRows: Math.max(3, Math.min(8, Math.floor((height - 240) / 66)))

            property real phase: 0
            NumberAnimation on phase {
                from: 0
                to: Math.PI * 2
                duration: 6000
                loops: Animation.Infinite
                running: root.open && (root.mode === "launcher" || root.mode === "clipboard" || root.mode === "recorder") && root.floatAmp > 0
            }

            WheelHandler {
                id: listWheel
                property real acc: 0
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                enabled: root.open && (root.mode === "launcher" || root.mode === "clipboard" || root.mode === "recorder")
                onWheel: e => {
                    const dy = e.angleDelta.y !== 0 ? e.angleDelta.y : e.pixelDelta.y * 3
                    acc += dy
                    const before = root.navSig()
                    while (Math.abs(acc) >= 120) {
                        const d = acc > 0 ? -1 : 1
                        root.keyNav = true
                        if (root.mode === "launcher") root.moveSel(d)
                        else if (root.mode === "recorder") root.recMove(d)
                        else root.clipMove(d)
                        acc += acc > 0 ? -120 : 120
                    }
                    if (root.navSig() !== before) root.sfxPlay("nav")
                }
            }

            property real lastMx: -1
            property real lastMy: -1
            property bool still: true
            property var restAt: null
            Connections {
                target: root
                function onOpenChanged() {
                    if (!root.open) return
                    stage.still = true; stage.restAt = null
                    if (stage.opacity < 0.05) { stage.px = 0; stage.py = 0; stage.vx = 0; stage.vy = 0 }
                }
            }
            HoverHandler {
                id: hover
                onPointChanged: {
                    if (stage.still) {
                        if (!hovered) return
                        const s = point.scenePosition
                        if (!stage.restAt) { stage.restAt = Qt.point(s.x, s.y); return }
                        if (Math.abs(s.x - stage.restAt.x) + Math.abs(s.y - stage.restAt.y) <= 3) return
                        stage.still = false
                    }
                    const p = point.position
                    if (Math.abs(p.x - stage.lastMx) + Math.abs(p.y - stage.lastMy) > 3) root.keyNav = false
                    stage.lastMx = p.x
                    stage.lastMy = p.y
                }
            }
            property real nx: root.keyNav ? keyLean(ff.goalX, stage.cx, width, "sound", "notifs") : (hover.hovered && !stage.still ? Math.max(-1, Math.min(1, (hover.point.position.x - width / 2) / (width / 2))) : 0)
            property real ny: root.keyNav ? root.focusDy + keyLean(ff.goalY, stage.cy, height, "media", "toggles") : (hover.hovered && !stage.still ? Math.max(-1, Math.min(1, (hover.point.position.y - height / 2) / (height / 2))) : 0)
            function keyLean(at, mid, size, before, after) {
                if (root.sec === "") return 0
                if (!ff.selTarget) return root.sec === before ? -0.7 : root.sec === after ? 0.7 : 0
                return Math.max(-1, Math.min(1, (at - mid) / (size / 3 + root.driftPx)))
            }
            property real px: 0
            property real py: 0
            property real vx: 0
            property real vy: 0
            FrameAnimation {
                running: root.open && (Math.abs(stage.nx - stage.px) + Math.abs(stage.ny - stage.py) + Math.abs(stage.vx) + Math.abs(stage.vy) > 0.001)
                onTriggered: {
                    const dt = Math.min(frameTime, 0.05)
                    const k = 55, c = 7
                    stage.vx += (k * (stage.nx - stage.px) - c * stage.vx) * dt
                    stage.vy += (k * (stage.ny - stage.py) - c * stage.vy) * dt
                    stage.px += stage.vx * dt
                    stage.py += stage.vy * dt
                    if (Math.abs(stage.nx - stage.px) + Math.abs(stage.ny - stage.py) + Math.abs(stage.vx) + Math.abs(stage.vy) < 0.002) {
                        stage.px = stage.nx; stage.py = stage.ny; stage.vx = 0; stage.vy = 0
                    }
                }
            }

            Rectangle {
                anchors.fill: parent
                anchors.margins: -2
                scale: stage.fit / stage.scale
                color: root.gaming ? root.gamingDim : Theme.scrim(root.dimAmount)
                Behavior on color { ColorAnimation { duration: 250 } }
            }
            Canvas {
                anchors.fill: parent
                anchors.margins: -48
                visible: !root.gaming
                readonly property color cross: Theme.c("#14ffffff")
                onCrossChanged: requestPaint()
                transform: Translate { x: root.quant(stage.px * root.driftPx * 0.5); y: root.quant(stage.py * root.driftPx * 0.5) }
                onWidthChanged: requestPaint()
                onHeightChanged: requestPaint()

                Item {
                    id: glow
                    visible: hover.hovered && !root.keyNav && !stage.still
                    readonly property real gx: hover.point.position.x + 48 - root.quant(stage.px * root.driftPx * 0.5)
                    readonly property real gy: hover.point.position.y + 48 - root.quant(stage.py * root.driftPx * 0.5)
                    readonly property int ci: Math.round((gx - 48) / 96)
                    readonly property int cj: Math.round((gy - 48) / 96)
                    Repeater {
                        model: 25
                        Item {
                            required property int index
                            readonly property real px: (glow.ci + index % 5 - 2) * 96 + 48
                            readonly property real py: (glow.cj + Math.floor(index / 5) - 2) * 96 + 48
                            readonly property real d: Math.sqrt((px - glow.gx) * (px - glow.gx) + (py - glow.gy) * (py - glow.gy))
                            x: px; y: py
                            opacity: Math.max(0, 1 - d / 200) * 0.45
                            visible: opacity > 0.01
                            Rectangle { x: -3; width: 7; height: 1; color: Theme.c("#ffffff") }
                            Rectangle { y: -3; width: 1; height: 7; color: Theme.c("#ffffff") }
                        }
                    }
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.fillStyle = cross
                    for (let x = 48; x < width; x += 96)
                        for (let y = 48; y < height; y += 96) { ctx.fillRect(x - 3, y, 7, 1); ctx.fillRect(x, y - 3, 1, 7) }
                }
            }

            FocusFrame {
                id: ff
                goalIn: side
                z: 20
                active: root.open && root.mode !== "auth" && (root.keyNav || !stage.still)
                keyNav: root.keyNav
                tint: root.mode === "panel" && target ? Theme.c("#fe8019") : Theme.c("#ffffff")
                Behavior on tint { ColorAnimation { duration: 160 } }
                rate: root.mode === "panel" ? 32 : 22
                canSleep: root.mode === "panel"
                Connections { target: stage; function onPxChanged() { ff.wake() } function onPyChanged() { ff.wake() } }
                Connections { target: root; function onInboxRowsChanged() { ff.wake() } function onFaderRowsChanged() { ff.wake() } function onDetailRowsChanged() { ff.wake() } function onOpenChanged() { ff.wake() } function onViewChanged() { ff.wake() } }
                cursorX: hover.point.position.x
                cursorY: hover.point.position.y
            }

            MouseArea { anchors.fill: parent; onClicked: if (root.mode !== "auth") root.open = false }

            Item {
                id: keys
                anchors.fill: parent
                focus: root.open
                Keys.onPressed: event => root.handleKey(event)
            }


            Item {
                id: side
                anchors.fill: parent
                z: 1
                visible: root.mode !== "auth"
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax

                transform: [
                    Rotation {
                        origin.x: stage.cx
                        origin.y: stage.cy
                        axis { x: 1; y: 0; z: 0 }
                        angle: side.tiltX
                    },
                    Rotation {
                        origin.x: stage.cx
                        origin.y: stage.cy
                        axis { x: 0; y: 1; z: 0 }
                        angle: side.tiltY
                    },

                    Translate { x: root.drift(side.x, stage.px); y: root.drift(side.y, stage.py) }
                ]


                PanelMixer { host: root; hub: hub; ff: ff; audio: audio }
                PanelInbox { host: root; hub: hub; ff: ff }
                PanelSystem { host: root; hub: hub; ff: ff }
                PanelSong { id: songArm; host: root; hub: hub; ff: ff }

                Line { x: stage.cx - 1; y: stage.hubTop + 150; width: 2; height: 26; react: false; color: Theme.c("#fe8019"); shown: root.vis("info") || root.vis("speed") }
                Box {
                    id: infoBox
                    tag: "INFO"; serial: "N-08"; corners: 0
                    readonly property int colW: 300
                    readonly property int gap: 18
                    width: 3 * colW + 4 * gap + 2 + 36
                    height: 442
                    x: stage.cx - width / 2
                    y: stage.hubTop + 176
                    focused: root.focusId === "info"
                    shown: root.vis("info")
                    slideY: -50
                    FrameTarget { frame: ff; selected: root.focusId === "info" }

                    Text { textFormat: Text.PlainText
                        x: 18; y: 14
                        text: (root.sysHost || "system").toUpperCase()
                        color: Theme.c("white")
                        font.family: "IBM Plex Mono"
                        font.pixelSize: 15
                        font.weight: Font.Medium
                        font.letterSpacing: 3
                    }
                    Text { textFormat: Text.PlainText
                        anchors.right: parent.right
                        anchors.rightMargin: 18
                        y: 17
                        text: [root.sysOs, root.sysKernel, "up " + root.uptime].filter(x => x).join("   ·   ")
                        color: Theme.c("#80ffffff")
                        font.family: "IBM Plex Mono"
                        font.pixelSize: 11
                    }
                    Rectangle { x: 18; y: 42; width: parent.width - 36; height: 1; color: Theme.c("#40ffffff") }

                    Row {
                        x: 18
                        y: 54
                        spacing: infoBox.gap

                        // Processor
                        Column {
                            width: infoBox.colW
                            spacing: 6
                            Text { textFormat: Text.PlainText; text: "PROCESSOR"; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10; font.letterSpacing: 2 }
                            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: root.sysCpu; color: Theme.c("#ccffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 12 }
                            Row {
                                spacing: 10
                                Text { textFormat: Text.PlainText; id: cpuBig; text: Math.round(root.cpu * 100); color: Theme.c("white"); font.family: "IBM Plex Mono"; font.pixelSize: 40; font.weight: Font.Light }
                                Text { textFormat: Text.PlainText; anchors.baseline: cpuBig.baseline; text: "%  LOAD"; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 11; font.letterSpacing: 1 }
                            }
                            Item {
                                width: parent.width
                                height: 46
                                Row {
                                    anchors.bottom: parent.bottom
                                    spacing: 3
                                    Repeater {
                                        model: root.coreLoads
                                        Rectangle {
                                            required property real modelData
                                            readonly property int n: Math.max(1, root.coreLoads.length)
                                            width: Math.max(3, Math.floor((infoBox.colW - (n - 1) * 3) / n))
                                            height: 46
                                            color: Theme.c("#1fffffff")
                                            Rectangle {
                                                anchors.bottom: parent.bottom
                                                width: parent.width
                                                height: Math.max(1, parent.height * Math.max(0, Math.min(1, parent.modelData)))
                                                color: Theme.c("white")
                                                Behavior on height { NumberAnimation { duration: 400; easing.type: Easing.OutCubic } }
                                            }
                                        }
                                    }
                                }
                            }
                            Item { width: 1; height: 2 }
                            InfoStat { width: parent.width; label: "TEMP"; value: root.tempC.toFixed(0) + " °C"; frac: root.tempC / 100 }
                            InfoStat { width: parent.width; label: "LOAD AVG  1 · 5 · 15"; value: root.loadAvg; frac: -1 }
                            InfoStat { width: parent.width; label: "PROCESSES"; value: root.procCount + "   ·   " + root.coreLoads.length + " threads"; frac: -1 }
                        }

                        Rectangle { width: 1; height: 276; color: Theme.c("#26ffffff") }

                        // Memory and disks
                        Column {
                            width: infoBox.colW - 1
                            spacing: 6
                            Text { textFormat: Text.PlainText; text: "MEMORY · STORAGE"; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10; font.letterSpacing: 2 }
                            InfoStat { width: parent.width; label: "RAM"; value: (root.memUsed / 1048576).toFixed(1) + " / " + (root.memTotal / 1048576).toFixed(1) + " GB"; frac: root.memUsed / root.memTotal }
                            InfoStat { width: parent.width; label: "SWAP"; value: root.swapTotal > 0 ? (root.swapUsed / 1048576).toFixed(1) + " / " + (root.swapTotal / 1048576).toFixed(1) + " GB" : "none"; frac: root.swapTotal > 0 ? root.swapUsed / root.swapTotal : -1 }
                            Repeater {
                                model: root.disks
                                InfoStat {
                                    required property var modelData
                                    width: infoBox.colW - 1
                                    label: modelData.name.toUpperCase() + "   " + root.fmtBytes(modelData.avail) + " free"
                                    value: root.fmtBytes(modelData.used) + " / " + root.fmtBytes(modelData.size)
                                    frac: modelData.used / modelData.size
                                }
                            }
                        }

                        Rectangle { width: 1; height: 276; color: Theme.c("#26ffffff") }

                        // Network and power
                        Column {
                            width: infoBox.colW - 1
                            spacing: 6
                            Text { textFormat: Text.PlainText; text: "NETWORK · POWER"; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10; font.letterSpacing: 2 }
                            InfoStat {
                                width: parent.width
                                label: root.activeSsid ? "WI-FI  " + root.activeSsid : (root.netIface ? root.netIface.toUpperCase() : "NETWORK")
                                value: root.wifiSignal() >= 0 ? root.wifiSignal() + "%" : (root.netIface ? "wired" : "offline")
                                frac: root.wifiSignal() >= 0 ? root.wifiSignal() / 100 : -1
                            }
                            InfoStat { width: parent.width; label: "ADDRESS"; value: root.netIp ? root.netIp + "  " + root.netIface : "--"; frac: -1 }
                            InfoStat { width: parent.width; label: "DOWN  ↓"; value: root.fmtRate(root.rxRate); frac: -1 }
                            InfoStat { width: parent.width; label: "UP  ↑"; value: root.fmtRate(root.txRate); frac: -1 }
                            InfoStat { width: parent.width; label: "PING  " + root.pingHost; value: root.pingMs >= 0 ? Math.round(root.pingMs) + " ms" : "no reply"; frac: root.pingMs >= 0 ? Math.min(1, root.pingMs / 200) : -1 }
                            InfoStat { width: parent.width; label: "BATTERY"; value: root.battText(); frac: root.battFrac() }
                            Text { textFormat: Text.PlainText; width: parent.width; elide: Text.ElideRight; text: root.battExtra(); visible: text.length > 0; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10 }
                        }
                    }

                    // Busiest processes right now
                    Rectangle { x: 18; y: 342; width: parent.width - 36; height: 1; color: Theme.c("#40ffffff") }
                    Text { textFormat: Text.PlainText; x: 18; y: 352; text: "TOP PROCESSES"; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10; font.letterSpacing: 2 }
                    Text { textFormat: Text.PlainText; anchors.right: parent.right; anchors.rightMargin: 18; y: 352; text: "CPU · MEM"; color: Theme.c("#80ffffff"); font.family: "IBM Plex Mono"; font.pixelSize: 10; font.letterSpacing: 2 }
                    Row {
                        x: 18
                        y: 374
                        spacing: 8
                        Repeater {
                            model: root.topProcs
                            Rectangle {
                                required property var modelData
                                required property int index
                                width: (infoBox.width - 36 - 4 * 8) / 5
                                height: 50
                                color: index === 0 ? Theme.c("white") : "transparent"
                                border.width: 1
                                border.color: Theme.c("#40ffffff")
                                Text { textFormat: Text.PlainText
                                    x: 10; y: 8
                                    width: parent.width - 20
                                    elide: Text.ElideRight
                                    text: parent.modelData.name
                                    color: parent.index === 0 ? Theme.c("black") : Theme.c("white")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 12
                                }
                                Text { textFormat: Text.PlainText
                                    x: 10; y: 28
                                    text: parent.modelData.cpu.toFixed(1) + "%  ·  " + parent.modelData.mem.toFixed(1) + "%"
                                    color: parent.index === 0 ? Theme.c("#99000000") : Theme.c("#99ffffff")
                                    font.family: "IBM Plex Mono"
                                    font.pixelSize: 11
                                }
                            }
                        }
                    }
                }

                SpeedTest {
                    id: speedBox
                    corners: 0
                    active: root.open && root.mode === "panel" && root.vis("speed")
                    x: stage.cx - width / 2
                    y: stage.hubTop + 176
                    focused: root.focusId === "speed"
                    shown: root.vis("speed")
                    slideY: -50
                    FrameTarget { frame: ff; selected: root.focusId === "speed" }
                }

            }

            // Background app's own menu
            Item {
                id: pops
                anchors.fill: parent
                z: 5
                visible: root.mode === "panel"
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax

                transform: [
                    Rotation {
                        origin.x: stage.cx
                        origin.y: stage.cy
                        axis { x: 1; y: 0; z: 0 }
                        angle: pops.tiltX
                    },
                    Rotation {
                        origin.x: stage.cx
                        origin.y: stage.cy
                        axis { x: 0; y: 1; z: 0 }
                        angle: pops.tiltY
                    },

                    Translate { x: root.drift(pops.x, stage.px); y: root.drift(pops.y, stage.py) }
                ]


                Line { x: hub.homeX + 420; y: hub.homeY - 26 - 27; width: 26; height: 2; react: false; color: Theme.c("#fe8019"); shown: trayBox.shown }
                Box {
                    id: trayBox
                    corners: 0
                    readonly property var rows: root.trayRows()
                    x: hub.homeX + 420 + 26
                    y: hub.homeY - 26 - height
                    width: 300
                    height: Math.min(rows.reduce((h, r) => h + (r.kind === "entry" && r.entry.isSeparator ? 9 : 34), 0), 238) + 50
                    shown: root.focusId === "apps" && root.trayOpen >= 0 && root.trayItems[root.trayOpen] !== undefined
                    slideX: -30
                    react: false
                    clip: true
                    focused: true

                    Text { textFormat: Text.PlainText
                        x: 16
                        y: 12
                        width: parent.width - 100
                        elide: Text.ElideRight
                        text: {
                            const it = root.trayItems[root.trayOpen]
                            return it ? (it.tooltipTitle || it.title || it.id || "").toUpperCase() : ""
                        }
                        color: Theme.c("white")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 13
                        font.weight: Font.Medium
                    }
                    Text { textFormat: Text.PlainText
                        anchors.right: parent.right
                        anchors.rightMargin: 16
                        y: 14
                        text: "Esc back"
                        color: Theme.c("#80ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 10
                    }
                    Rectangle { x: 0; y: 38; width: parent.width; height: 1; color: Theme.c("#66ffffff") }

                    ListView {
                        id: tlist
                        x: 8
                        y: 42
                        width: parent.width - 16
                        height: parent.height - 50
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        model: trayBox.rows
                        currentIndex: root.tmIdx
                        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

                        delegate: Item {
                            id: trow
                            required property var modelData
                            required property int index
                            readonly property bool isSep: modelData.kind === "entry" && modelData.entry.isSeparator
                            readonly property bool dis: modelData.kind === "entry" && !isSep && !modelData.entry.enabled
                            readonly property bool sel: root.tmIdx === index && !isSep
                            width: ListView.view.width
                            height: isSep ? 9 : 34
                            FrameTarget { frame: ff; visible: !trow.isSep; selected: trow.sel }

                            Rectangle { anchors.fill: parent; color: trow.sel ? Theme.c("#ffffff") : "transparent"; visible: !trow.isSep }
                            Rectangle {
                                x: 6
                                y: parent.height - 1
                                width: parent.width - 12
                                height: 1
                                color: trow.isSep ? Theme.c("#66ffffff") : Theme.c("#26ffffff")
                                visible: !trow.sel || trow.isSep
                            }
                            Text { textFormat: Text.PlainText
                                visible: !trow.isSep
                                x: 12
                                anchors.verticalCenter: parent.verticalCenter
                                width: parent.width - 40
                                elide: Text.ElideRight
                                text: root.trayRowText(trow.modelData)
                                color: trow.sel ? Theme.c("black") : (trow.dis ? Theme.c("#66ffffff") : Theme.c("white"))
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 14
                            }
                            Text { textFormat: Text.PlainText
                                visible: trow.modelData.kind === "entry" && !trow.isSep && trow.modelData.entry.hasChildren
                                anchors.right: parent.right
                                anchors.rightMargin: 12
                                anchors.verticalCenter: parent.verticalCenter
                                text: ">"
                                color: trow.sel ? Theme.c("black") : Theme.c("#b3ffffff")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 14
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: !trow.isSep
                                onPositionChanged: if (!root.keyNav) root.tmIdx = trow.index
                                onClicked: { root.focusId = "apps"; root.tmIdx = trow.index; root.trayAct(trow.modelData) }
                            }
                        }
                    }
                }

            }

            // Launcher
            Item {
                id: lnch
                z: 3
                visible: root.mode === "launcher" || (hub.launch && hub.m > 0.01)
                width: 600
                height: 128 + stage.maxRows * 66
                x: stage.cx - 300
                y: Math.max(20, (stage.height - height) / 2 - 20)
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax
                property bool live: root.open && root.mode === "launcher"


                layer.enabled: root.tiltMax !== 0 && (lnch.visible)
                layer.smooth: true
                layer.samples: 4
                layer.textureSize: Qt.size(width * 1.5, height * 1.5)

                transform: [
                    Rotation {
                        origin.x: stage.cx - lnch.x
                        origin.y: stage.cy - lnch.y
                        axis { x: 1; y: 0; z: 0 }
                        angle: lnch.tiltX
                    },
                    Rotation {
                        origin.x: stage.cx - lnch.x
                        origin.y: stage.cy - lnch.y
                        axis { x: 0; y: 1; z: 0 }
                        angle: lnch.tiltY
                    },

                    Translate { x: root.drift(lnch.x, stage.px); y: root.drift(lnch.y, stage.py) + Math.round(root.endNudge) }
                ]

                Line { x: 56; y: 61; width: 24; height: 2; fromEnd: true; shown: lnch.live; delay: 200 }

                Repeater {
                    model: stage.maxRows
                    Item {
                        id: cell
                        required property int index
                        readonly property var entry: root.visResults[index]
                        property var last: null
                        onEntryChanged: if (entry) last = entry
                        Component.onCompleted: if (entry) last = entry
                        readonly property bool on: lnch.live && !!entry
                        readonly property bool isSel: !!entry && root.sel === root.first + index
                        readonly property real bob: root.floatAmp * Math.sin(stage.phase + index * 0.9)
                        readonly property real prevBob: root.floatAmp * Math.sin(stage.phase + (index - 1) * 0.9)
                        readonly property int stagger: 200 + index * 30

                        y: 128 + index * 66
                        width: 600
                        height: 52

                        Line {
                            x: 55
                            width: 2
                            y: cell.index === 0 ? -66 : -40 + cell.prevBob
                            height: (26 + cell.bob) - y
                            shown: cell.on
                            delay: cell.stagger
                        }
                        Line {
                            x: 56
                            y: 25 + cell.bob
                            width: bx.x - 56
                            height: 2
                            fromEnd: true
                            shown: cell.on
                            delay: cell.stagger
                        }

                        Box {
                            id: bx
                            x: 80 + (cell.isSel ? 20 : 0)
                            y: cell.bob
                            width: 440
                            height: 52
                            shown: cell.on
                            slideX: -40
                            delay: cell.stagger
                            focused: cell.isSel
                            FrameTarget { frame: ff; selected: cell.isSel }
                            color: cell.isSel ? Theme.c("#ffffff") : Theme.c("#000000")
                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 100 } }

                            Image {
                                x: 14
                                y: 12
                                width: 28
                                height: 28
                                source: root.iconSrc(cell.last)
                                IconDot { anchors.fill: parent; visible: parent.status === Image.Null || parent.status === Image.Error; ink: cell.isSel ? Theme.c("#000000") : Theme.c("#ffffff") }
                                sourceSize: Qt.size(56, 56)
                                smooth: true
                                asynchronous: true
                            }
                            Text { textFormat: Text.PlainText
                                x: 56
                                y: 8
                                width: parent.width - 56 - 70
                                elide: Text.ElideRight
                                text: cell.last ? cell.last.name : ""
                                color: cell.isSel ? Theme.c("black") : Theme.c("white")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 15
                                font.weight: Font.Medium
                            }
                            Text { textFormat: Text.PlainText
                                x: 56
                                y: 29
                                width: parent.width - 56 - 70
                                elide: Text.ElideRight
                                text: cell.last ? (cell.last.genericName || cell.last.comment || "") : ""
                                color: cell.isSel ? Theme.c("#99000000") : Theme.c("#80ffffff")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 11
                            }
                            Text { textFormat: Text.PlainText
                                visible: cell.isSel
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                text: "ENTER"
                                color: Theme.c("#99000000")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 10
                            }
                            MouseArea { anchors.fill: parent; onClicked: root.launch(cell.last) }
                        }
                    }
                }
            }

            // Sudo prompt
            Item {
                id: authView
                z: 5
                visible: root.mode === "auth"
                width: 520
                height: 270
                x: stage.cx - 260
                y: Math.max(20, stage.height / 2 - height / 2 - 40)
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax
                property bool live: root.open && root.mode === "auth"
                property bool cursorOn: true
                readonly property bool sending: root.authState === "sending"

                layer.enabled: root.tiltMax !== 0 && (root.mode === "auth")
                layer.smooth: true
                layer.samples: 4
                layer.textureSize: Qt.size(width * 1.5, height * 1.5)

                transform: [
                    Rotation {
                        origin.x: authView.width / 2
                        origin.y: authView.height / 2
                        axis { x: 1; y: 0; z: 0 }
                        angle: authView.tiltX
                    },
                    Rotation {
                        origin.x: authView.width / 2
                        origin.y: authView.height / 2
                        axis { x: 0; y: 1; z: 0 }
                        angle: authView.tiltY
                    },

                    Translate { x: root.drift(authView.x, stage.px); y: root.drift(authView.y, stage.py) }
                ]

                Timer { interval: 530; repeat: true; running: authView.live; onTriggered: authView.cursorOn = !authView.cursorOn }

                Box {
                    anchors.fill: parent
                    focused: true
                    shown: authView.live
                    slideY: 30

                    MouseArea { anchors.fill: parent }

                    Hazard { x: 1; y: 1; width: parent.width - 2; height: 12; stripeColor: Theme.c("#2effffff") }

                    Text { textFormat: Text.PlainText; x: 28; y: 30; text: "AUTHORIZATION REQUIRED"; color: Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11; font.letterSpacing: 2 }
                    Text { textFormat: Text.PlainText
                        x: 28
                        y: 50
                        width: parent.width - 56
                        elide: Text.ElideRight
                        text: root.authCmd.length > 0 ? "$ " + root.authCmd : "sudo"
                        color: Theme.c("white")
                        font.pixelSize: 17
                        font.family: "monospace"
                    }
                    Rectangle { x: 28; y: 90; width: parent.width - 56; height: 1; color: Theme.c("#33ffffff") }
                    Text { textFormat: Text.PlainText
                        x: 28
                        y: 102
                        width: parent.width - 56
                        elide: Text.ElideRight
                        text: root.authPrompt
                        color: Theme.c("#80ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 12
                    }

                    Rectangle {
                        x: 28
                        y: 128
                        width: parent.width - 56
                        height: 54
                        color: authView.sending ? Theme.c("#ffffff") : Theme.c("#0d0d0d")
                        border.width: 1
                        border.color: Theme.c("#80ffffff")
                        Behavior on color { ColorAnimation { duration: 120 } }

                        Text { textFormat: Text.PlainText
                            visible: root.authText.length === 0 && !authView.sending
                            x: 18
                            anchors.verticalCenter: parent.verticalCenter
                            text: "password"
                            color: Theme.c("#4dffffff")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 15
                        }
                        Row {
                            x: 18
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            Repeater {
                                model: Math.min(root.authText.length, 26)
                                Rectangle { width: 10; height: 10; color: authView.sending ? Theme.c("#000000") : Theme.c("#ffffff") }
                            }
                            Rectangle {
                                visible: authView.cursorOn && !authView.sending
                                anchors.verticalCenter: parent.verticalCenter
                                width: 2
                                height: 22
                                color: Theme.c("white")
                            }
                        }
                    }

                    Text { textFormat: Text.PlainText
                        x: 28
                        y: 198
                        text: authView.sending ? "AUTHORIZING" : (root.authAttempt > 1 ? "WRONG PASSWORD  -  TRY AGAIN" : "Enter confirm    Esc cancel")
                        color: (authView.sending || root.authAttempt > 1) ? Theme.c("white") : Theme.c("#80ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 12
                        font.weight: root.authAttempt > 1 ? Font.Bold : Font.Normal
                        font.letterSpacing: authView.sending ? 3 : 0
                    }
                    Rectangle { x: 28; y: 230; width: parent.width - 56; height: 3; color: Theme.c("#26ffffff") }
                    Rectangle {
                        x: 28
                        y: 230
                        width: authView.sending ? parent.width - 56 : 0
                        height: 3
                        color: Theme.c("white")
                        Behavior on width { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }
                    }
                }
            }

            // Clipboard
            Item {
                id: cb
                z: 3
                visible: root.mode === "clipboard" || (hub.isClip && hub.m > 0.01)
                width: 900
                readonly property int rowsY: 160
                height: rowsY + stage.maxRows * 66
                x: stage.cx - 450
                y: Math.max(20, (stage.height - height) / 2 - 20)
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax
                property bool live: root.open && root.mode === "clipboard"


                layer.enabled: root.tiltMax !== 0 && (cb.visible)
                layer.smooth: true
                layer.samples: 4
                layer.textureSize: Qt.size(width * 1.5, height * 1.5)

                transform: [
                    Rotation {
                        origin.x: stage.cx - cb.x
                        origin.y: stage.cy - cb.y
                        axis { x: 1; y: 0; z: 0 }
                        angle: cb.tiltX
                    },
                    Rotation {
                        origin.x: stage.cx - cb.x
                        origin.y: stage.cy - cb.y
                        axis { x: 0; y: 1; z: 0 }
                        angle: cb.tiltY
                    },

                    Translate { x: root.drift(cb.x, stage.px); y: root.drift(cb.y, stage.py) + Math.round(root.endNudge) }
                ]

                Line { x: 56; y: 61; width: 24; height: 2; fromEnd: true; shown: cb.live; delay: 200 }

                TabRow {
                    x: 80
                    y: 116
                    live: cb.live
                    labels: root.clipCats.map(c => c[1])
                    current: root.clipCat
                    cellW: i => i === labels.length - 1 ? 64 : 67
                    dim: i => !root.clipItems.some(it => root.clipIn(it, root.clipCats[i][0]))
                    onPicked: i => { if (i !== root.clipCat) { root.clipCat = i; root.sfxPlay("click") } }
                }

                Box {
                    x: 80
                    y: cb.rowsY
                    width: 460
                    height: 52
                    shown: cb.live && root.clipShown.length === 0
                    slideX: -40
                    delay: 220
                    Text { textFormat: Text.PlainText
                        anchors.centerIn: parent
                        text: root.clipQuery.length > 0 ? "No matches" : (root.clipCat === 0 ? "Nothing copied yet" : "Nothing in " + root.clipCats[root.clipCat][1].toLowerCase())
                        color: Theme.c("#80ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 13
                    }
                }

                Repeater {
                    model: stage.maxRows
                    Item {
                        id: ccell
                        required property int index
                        readonly property var entry: root.clipVis[index]
                        property var last: null
                        onEntryChanged: if (entry) last = entry
                        Component.onCompleted: if (entry) last = entry
                        readonly property bool on: cb.live && !!entry
                        readonly property bool isSel: !!entry && root.cSel === root.cFirst + index
                        readonly property bool isPin: !!last && last.pin
                        readonly property real bob: root.floatAmp * Math.sin(stage.phase + index * 0.9)
                        readonly property real prevBob: root.floatAmp * Math.sin(stage.phase + (index - 1) * 0.9)
                        readonly property int stagger: 200 + index * 30

                        y: cb.rowsY + index * 66
                        width: 560
                        height: 52

                        Line {
                            x: 55
                            width: 2
                            y: ccell.index === 0 ? 62 - cb.rowsY : -40 + ccell.prevBob
                            height: (26 + ccell.bob) - y
                            shown: ccell.on
                            delay: ccell.stagger
                        }
                        Line {
                            x: 56
                            y: 25 + ccell.bob
                            width: cbx.x - 56
                            height: 2
                            fromEnd: true
                            shown: ccell.on
                            delay: ccell.stagger
                        }
                        Line {
                            x: cbx.x + cbx.width
                            y: 25 + ccell.bob
                            width: 600 - (cbx.x + cbx.width)
                            height: 2
                            shown: ccell.on && ccell.isSel
                        }

                        Box {
                            id: cbx
                            x: 80 + (ccell.isSel ? 20 : 0)
                            y: ccell.bob
                            width: 460
                            height: 52
                            shown: ccell.on
                            slideX: -40
                            delay: ccell.stagger
                            focused: ccell.isSel
                            FrameTarget { frame: ff; selected: ccell.isSel }
                            color: ccell.isSel ? Theme.c("#ffffff") : Theme.c("#000000")
                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 100 } }

                            MouseArea {
                                anchors.fill: parent
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                hoverEnabled: true
                                onPositionChanged: { if (!root.keyNav && ccell.on) root.cSel = root.cFirst + ccell.index }
                                onClicked: m => {
                                    if (m.button === Qt.RightButton) root.clipTogglePin(ccell.last)
                                    else root.clipCopyEntry(ccell.last)
                                }
                            }

                            Rectangle {
                                x: 8
                                y: 5
                                width: 42
                                height: 42
                                color: "transparent"
                                border.width: 1
                                border.color: ccell.isSel ? Theme.c("#66000000") : Theme.c("#66ffffff")
                                Image {
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    source: ccell.last && ccell.last.kind === "image" ? "file://" + ccell.last.path : ""
                                    sourceSize.width: 160
                                    fillMode: Image.PreserveAspectCrop
                                    clip: true
                                    smooth: true
                                    cache: false
                                    asynchronous: true
                                }
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    visible: !!ccell.last && ccell.last.kind === "text"
                                    text: ({ link: "://", code: "</>", file: "~/" })[ccell.last ? ccell.last.cat : ""] || "Aa"
                                    color: ccell.isSel ? Theme.c("black") : Theme.c("#b3ffffff")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 13
                                }
                            }
                            Text { textFormat: Text.PlainText
                                x: 62
                                y: 8
                                width: parent.width - 62 - 100
                                elide: Text.ElideRight
                                text: ccell.last ? (ccell.last.kind === "image" ? "Image" : (ccell.last.title || "(blank)")) : ""
                                color: ccell.isSel ? Theme.c("black") : Theme.c("white")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 15
                                font.weight: Font.Medium
                            }
                            Text { textFormat: Text.PlainText
                                x: 62
                                y: 29
                                width: parent.width - 62 - 100
                                elide: Text.ElideRight
                                text: root.clipSub(ccell.last)
                                color: ccell.isSel ? Theme.c("#99000000") : Theme.c("#80ffffff")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 11
                            }
                            Rectangle {
                                visible: ccell.isPin && !ccell.isSel
                                anchors.right: parent.right
                                anchors.rightMargin: 16
                                anchors.verticalCenter: parent.verticalCenter
                                width: 8
                                height: 8
                                color: Theme.c("white")
                            }
                            Row {
                                visible: ccell.isSel
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 14
                                Text { textFormat: Text.PlainText
                                    text: ccell.isPin ? "UNPIN" : "PIN"
                                    color: Theme.c("#b3000000")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 10
                                    font.letterSpacing: 1
                                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.clipTogglePin(ccell.last) }
                                }
                                Text { textFormat: Text.PlainText
                                    text: "DEL"
                                    color: Theme.c("#b3000000")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 10
                                    font.letterSpacing: 1
                                    MouseArea { anchors.fill: parent; anchors.margins: -6; onClicked: root.clipDelete(ccell.last) }
                                }
                            }
                        }
                    }
                }

                Box {
                    id: pv
                    x: 600
                    y: 20
                    width: 300
                    height: cb.rowsY + (stage.maxRows - 1) * 66 + 52 - 20
                    shown: cb.live && !!root.clipCur
                    slideX: -40
                    delay: 260
                    property var last: null
                    readonly property var cur: root.clipCur
                    onCurChanged: if (cur) last = cur

                    MouseArea { anchors.fill: parent }

                    Text { textFormat: Text.PlainText
                        x: 16
                        y: 16
                        text: pv.last ? (pv.last.pin ? "PINNED  ·  " : "") + pv.last.cat.toUpperCase() : ""
                        color: Theme.c("#99ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 10
                        font.letterSpacing: 2
                    }
                    Rectangle { x: 16; y: 38; width: parent.width - 32; height: 1; color: Theme.c("#33ffffff") }

                    Item {
                        x: 16
                        y: 50
                        width: parent.width - 32
                        height: parent.height - 50 - 44
                        clip: true
                        Text { textFormat: Text.PlainText
                            visible: !!pv.last && pv.last.kind === "text"
                            width: parent.width
                            text: pv.last ? pv.last.text : ""
                            color: Theme.c("white")
                            font.pixelSize: 12
                            font.family: "monospace"
                            wrapMode: Text.WrapAnywhere
                        }
                        Image {
                            anchors.fill: parent
                            source: pv.last && pv.last.kind === "image" ? "file://" + pv.last.path : ""
                            sourceSize.width: 700
                            fillMode: Image.PreserveAspectFit
                            horizontalAlignment: Image.AlignLeft
                            verticalAlignment: Image.AlignTop
                            smooth: true
                            cache: false
                            asynchronous: true
                        }
                    }

                    Rectangle { x: 16; y: parent.height - 38; width: parent.width - 32; height: 1; color: Theme.c("#33ffffff") }
                    Text { textFormat: Text.PlainText
                        x: 16
                        y: parent.height - 28
                        width: parent.width - 32
                        elide: Text.ElideRight
                        text: root.clipSub(pv.last)
                        color: Theme.c("#80ffffff")
                        font.family: "IBM Plex Sans"
                        font.pixelSize: 11
                    }
                }
            }

            // Notes
            NotePad {
                id: np
                z: 3
                host: root
                live: root.open && root.mode === "notes"
                showing: hub.isNote && hub.m > 0.01
                titleInput: noteTitle
                x: stage.cx - 360
                y: Math.max(20, (stage.height - height) / 2 - 20)
                transform: Translate { x: root.drift(np.x, stage.px); y: root.drift(np.y, stage.py) }
            }

            // Recorder
            Item {
                id: rc
                z: 3
                visible: root.mode === "recorder" || (hub.isRec && hub.m > 0.01)
                width: 600
                height: 128 + 6 * 66
                x: stage.cx - 300
                y: Math.max(20, (stage.height - height) / 2 - 20)
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax
                property bool live: root.open && root.mode === "recorder"

                layer.enabled: root.tiltMax !== 0 && (rc.visible)
                layer.smooth: true
                layer.samples: 4
                layer.textureSize: Qt.size(width * 1.5, height * 1.5)

                transform: [
                    Rotation {
                        origin.x: stage.cx - rc.x
                        origin.y: stage.cy - rc.y
                        axis { x: 1; y: 0; z: 0 }
                        angle: rc.tiltX
                    },
                    Rotation {
                        origin.x: stage.cx - rc.x
                        origin.y: stage.cy - rc.y
                        axis { x: 0; y: 1; z: 0 }
                        angle: rc.tiltY
                    },

                    Translate { x: root.drift(rc.x, stage.px); y: root.drift(rc.y, stage.py) }
                ]

                Line { x: 56; y: 61; width: 24; height: 2; fromEnd: true; shown: rc.live; delay: 200 }

                Repeater {
                    model: 6
                    Item {
                        id: rcell
                        required property int index
                        readonly property bool isGo: index === 5
                        readonly property bool isSel: root.rIdx === index
                        readonly property bool on: rc.live
                        readonly property real bob: root.floatAmp * Math.sin(stage.phase + index * 0.9)
                        readonly property real prevBob: root.floatAmp * Math.sin(stage.phase + (index - 1) * 0.9)
                        readonly property int stagger: 200 + index * 30

                        y: 128 + index * 66
                        width: 600
                        height: 52

                        Line {
                            x: 55
                            width: 2
                            y: rcell.index === 0 ? -66 : -40 + rcell.prevBob
                            height: (26 + rcell.bob) - y
                            shown: rcell.on
                            delay: rcell.stagger
                        }
                        Line {
                            x: 56
                            y: 25 + rcell.bob
                            width: rbx.x - 56
                            height: 2
                            fromEnd: true
                            shown: rcell.on
                            delay: rcell.stagger
                        }

                        Box {
                            id: rbx
                            x: 80 + (rcell.isSel ? 20 : 0)
                            y: rcell.bob
                            width: 440
                            height: 52
                            shown: rcell.on
                            slideX: -40
                            delay: rcell.stagger
                            focused: rcell.isSel
                            FrameTarget { frame: ff; selected: rcell.isSel }
                            color: rcell.isSel ? Theme.c("#ffffff") : Theme.c("#000000")
                            Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 100 } }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                onPositionChanged: { if (!root.keyNav && rcell.on) root.rIdx = rcell.index }
                                onClicked: { root.rIdx = rcell.index; if (rcell.isGo) root.recToggle() }
                            }

                            Text { textFormat: Text.PlainText
                                visible: !rcell.isGo
                                x: 16
                                y: 8
                                width: 150
                                elide: Text.ElideRight
                                text: rcell.isGo ? "" : rec.titles[rcell.index]
                                color: rcell.isSel ? Theme.c("black") : Theme.c("white")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 15
                                font.weight: Font.Medium
                            }
                            Text { textFormat: Text.PlainText
                                visible: !rcell.isGo
                                x: 16
                                y: 29
                                width: 150
                                elide: Text.ElideRight
                                text: rcell.isGo ? "" : rec.sub(rcell.index)
                                color: rcell.isSel ? Theme.c("#99000000") : Theme.c("#80ffffff")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 11
                            }
                            Segments {
                                visible: !rcell.isGo
                                anchors.right: parent.right
                                anchors.rightMargin: 14
                                anchors.verticalCenter: parent.verticalCenter
                                options: rcell.isGo ? [] : rec.labels(rcell.index)
                                current: rcell.isGo ? 0 : rec.idx(rcell.index)
                                light: rcell.isSel
                                segW: Math.floor(264 / Math.max(1, options.length))
                                onPicked: i => { root.rIdx = rcell.index; rec.setIdx(rcell.index, i) }
                            }

                            Text { textFormat: Text.PlainText
                                visible: rcell.isGo
                                anchors.centerIn: parent
                                text: rec.recording ? "STOP RECORDING    " + rec.elapsedText : (rec.starting ? "STARTING" : "START RECORDING")
                                color: rcell.isSel ? Theme.c("black") : Theme.c("white")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 13
                                font.weight: Font.Medium
                                font.letterSpacing: 3
                            }
                        }
                    }
                }
            }

            // Hub
            Item {
                id: hub
                z: 4
                visible: root.mode !== "auth" && opacity > 0.01
                opacity: 1
                property real tiltY: stage.px * root.tiltMax
                property real tiltX: -stage.py * root.tiltMax
                property bool cursorOn: true

                property string kind: "clipboard"
                readonly property bool launch: kind === "launcher"
                readonly property bool isRec: kind === "recorder"
                readonly property bool isNote: kind === "notes"
                readonly property bool isClip: kind === "clipboard"
                readonly property Item dest: launch ? lnch : isRec ? rc : isNote ? np : cb
                readonly property string qtext: launch ? root.query : root.clipQuery
                Connections {
                    target: root
                    function onModeChanged() { if (root.hubMode) hub.kind = root.mode }
                }

                property real m: root.hubMode ? 1 : 0
                Behavior on m {
                    enabled: root.open
                    NumberAnimation { duration: Motion.morphMs; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punch }
                }
                readonly property real homeX: stage.cx - 210
                readonly property real homeY: stage.cy - 75
                readonly property real destX: dest.x + 80
                readonly property real destY: dest.y + 20
                readonly property real destW: launch || isRec ? 440 : isNote ? np.barW : 460

                width: 420 + (destW - 420) * m
                height: 150 - 66 * m
                x: homeX + (destX - homeX) * m
                y: homeY + (destY - homeY) * m

                layer.enabled: root.tiltMax !== 0
                layer.smooth: true
                layer.samples: 4
                layer.textureSize: Qt.size(920, 300)

                transform: [
                    Rotation {
                        origin.x: stage.cx - hub.x
                        origin.y: stage.cy - hub.y
                        axis { x: 1; y: 0; z: 0 }
                        angle: hub.tiltX
                    },
                    Rotation {
                        origin.x: stage.cx - hub.x
                        origin.y: stage.cy - hub.y
                        axis { x: 0; y: 1; z: 0 }
                        angle: hub.tiltY
                    },

                    Translate { x: root.drift(hub.x, stage.px); y: root.drift(hub.y, stage.py) }
                ]

                Timer { interval: 530; repeat: true; running: root.open && (root.mode === "clipboard" || root.mode === "launcher" || root.mode === "recorder"); onTriggered: hub.cursorOn = !hub.cursorOn }

                Box {
                    anchors.fill: parent
                    tag: hub.m > 0.5 ? (hub.launch ? "LAUNCH" : (hub.isRec ? "RECORD" : hub.isNote ? "NOTE" : "CLIP")) : "CHRONO"; serial: "N-04"
                    corners: hub.m
                    react: hub.m > 0.99
                    focused: root.focusId === "hub" || root.mode === "clipboard" || root.mode === "launcher" || root.mode === "recorder"
                    FrameTarget {
                        frame: ff
                        selected: root.focusId === "hub" && (root.mode === "panel"
                                  || (root.mode === "launcher" && root.results.length === 0)
                                  || (root.mode === "clipboard" && root.clipShown.length === 0))
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: if (root.mode === "panel") root.toggleAll()
                    }
                    Repeater {
                        model: [["sound", 0, 0.5], ["media", 0.5, 0], ["notifs", 1, 0.5], ["toggles", 0.5, 1]]
                        MouseArea {
                            required property var modelData
                            enabled: root.mode === "panel"
                            width: 26; height: 26
                            x: (parent.width - width) * modelData[1]; y: (parent.height - height) * modelData[2]
                            onClicked: root.goto(root.sec === modelData[0] ? "hub" : modelData[0])
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        anchors.horizontalCenterOffset: -hub.tiltY * 1.2
                        anchors.verticalCenterOffset: hub.tiltX * 1.2
                        spacing: 4
                        opacity: Math.max(0, 1 - hub.m * 2.6)
                        visible: opacity > 0.01
                        DotText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDateTime(clock.date, "HH:mm")
                            dot: 6; gap: 2
                            color: Theme.c("white")
                            offAlpha: 0.05
                        }
                        Item { width: 1; height: 6 }
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: Qt.formatDateTime(clock.date, "dddd  ·  dd.MM.yyyy").toUpperCase()
                            color: Theme.c("#b3ffffff")
                            font.family: "Share Tech Mono"
                            font.pixelSize: 13
                            font.letterSpacing: 3
                        }
                        Text { textFormat: Text.PlainText
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: root.pingMs < 0 ? "PING  ---  LOST" : "PING  " + String(Math.min(999, Math.round(root.pingMs))).padStart(3, "0") + " MS"
                            color: root.pingMs < 0 ? Theme.c("#99ffffff") : Theme.c("#e6ffffff")
                            font.family: "Share Tech Mono"
                            font.pixelSize: 13
                            font.letterSpacing: 2
                        }
                        Item {
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: cdRow.width
                            height: countdown.active ? cdRow.height : 0
                            opacity: countdown.active ? 1 : 0
                            clip: true
                            Behavior on height { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Behavior on opacity { NumberAnimation { duration: 260 } }
                            Text { textFormat: Text.PlainText
                                id: cdRow
                                text: "TIMER  " + (countdown.ringing ? "TIME'S UP" : countdown.text + (countdown.paused ? "  PAUSED" : ""))
                                color: countdown.ringing ? Theme.c("white") : Theme.c("#e6ffffff")
                                font.family: "Share Tech Mono"
                                font.pixelSize: 13
                                font.letterSpacing: 2
                            }
                        }
                    }

                    Battery {
                        anchors.right: parent.right
                        anchors.rightMargin: 22
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: hub.tiltX * 1.2
                        opacity: Math.max(0, 1 - hub.m * 2.6)
                        visible: opacity > 0.01 && !!UPower.displayDevice && UPower.displayDevice.isPresent
                        frac: Math.max(0, root.battFrac())
                        charging: root.battCharging
                        low: root.battDischarging && root.battPct <= Settings.o.lowBattPct
                        live: root.open && root.mode === "panel"
                    }

                    Item {
                        anchors.fill: parent
                        opacity: Math.max(0, Math.min(1, (hub.m - 0.55) * 2.4))
                        visible: opacity > 0.01

                        Text { textFormat: Text.PlainText
                            id: ctxt
                            visible: hub.launch || hub.isClip
                            x: 24
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - 24 - (hub.launch ? 110 : 170)
                            elide: Text.ElideLeft
                            text: hub.qtext.length > 0 ? hub.qtext : (hub.launch ? "Search apps" : "Search clipboard")
                            color: hub.qtext.length > 0 ? Theme.c("white") : Theme.c("#66ffffff")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: hub.launch ? 28 : 26
                            font.weight: Font.Light
                        }
                        Rectangle {
                            visible: hub.cursorOn && (root.mode === "clipboard" || root.mode === "launcher")
                            x: ctxt.x + (hub.qtext.length > 0 ? Math.min(ctxt.contentWidth, ctxt.width) : 0) + 3
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: hub.launch ? 32 : 30
                            color: Theme.c("white")
                        }

                        Text { textFormat: Text.PlainText
                            visible: hub.launch
                            anchors.right: parent.right
                            anchors.rightMargin: 18
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.results.length === 1 && root.results[0].isCalc ? "calculator" : root.results.length + (root.cmdMode ? (root.results.length === 1 ? " command" : " commands") : (root.results.length === 1 ? " app" : " apps"))
                            color: Theme.c("#80ffffff")
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 12
                        }

                        TextInput {
                            id: noteTitle
                            visible: hub.isNote
                            enabled: root.mode === "notes"
                            x: 24
                            width: parent.width - 48
                            anchors.verticalCenter: parent.verticalCenter
                            clip: true
                            color: Theme.c("white")
                            selectionColor: Theme.c("#4dffffff")
                            selectByMouse: true
                            maximumLength: 120
                            font.family: "IBM Plex Sans"
                            font.pixelSize: 26
                            font.weight: Font.Light
                            onTextEdited: np.title = text
                            Keys.onPressed: e => np.titleKey(e)
                            Connections { target: np; function onTitleChanged() { if (noteTitle.text !== np.title) noteTitle.text = np.title } }
                            Component.onCompleted: text = np.title
                            Text { textFormat: Text.PlainText
                                visible: noteTitle.text === ""
                                anchors.verticalCenter: parent.verticalCenter
                                text: np.kind === 0 ? "Title (optional)" : "Heading (optional)"
                                color: Theme.c("#66ffffff")
                                font: noteTitle.font
                            }
                        }

                        Item {
                            visible: hub.isRec
                            anchors.fill: parent
                            Text { textFormat: Text.PlainText
                                x: 24
                                anchors.verticalCenter: parent.verticalCenter
                                text: "Record"
                                color: Theme.c("white")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 28
                                font.weight: Font.Light
                            }
                            Column {
                                anchors.right: parent.right
                                anchors.rightMargin: 18
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: 5
                                Row {
                                    anchors.right: parent.right
                                    spacing: 8
                                    Rectangle {
                                        visible: rec.recording
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 8
                                        height: 8
                                        color: Theme.c("white")
                                        opacity: hub.cursorOn ? 1 : 0.25
                                    }
                                    Text { textFormat: Text.PlainText
                                        text: rec.recording ? "REC  " + rec.elapsedText : "READY"
                                        color: Theme.c("white")
                                        font.family: "IBM Plex Sans"
                                        font.pixelSize: 12
                                        font.letterSpacing: 2
                                    }
                                }
                                Text { textFormat: Text.PlainText
                                    anchors.right: parent.right
                                    text: rec.summaryText
                                    color: Theme.c("#80ffffff")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 11
                                }
                            }
                        }

                        Column {
                            visible: hub.isClip
                            anchors.right: parent.right
                            anchors.rightMargin: 16
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Text { textFormat: Text.PlainText
                                anchors.right: parent.right
                                text: root.clipShown.length + (root.clipShown.length === 1 ? " item" : " items")
                                      + (root.clipPinned > 0 ? "  ·  " + root.clipPinned + " pinned" : "")
                                color: Theme.c("#80ffffff")
                                font.family: "IBM Plex Sans"
                                font.pixelSize: 11
                            }
                            Rectangle {
                                anchors.right: parent.right
                                width: 92
                                height: 26
                                color: root.clipConfirm ? Theme.c("#ffffff") : "transparent"
                                border.width: 1
                                border.color: Theme.c("#80ffffff")
                                Behavior on color { ColorAnimation { duration: 100 } }
                                Text { textFormat: Text.PlainText
                                    anchors.centerIn: parent
                                    text: root.clipConfirm ? "CONFIRM?" : (root.clipCat === 0 ? "EMPTY" : "EMPTY ALL")
                                    color: root.clipConfirm ? Theme.c("black") : Theme.c("white")
                                    font.family: "IBM Plex Sans"
                                    font.pixelSize: 11
                                    font.letterSpacing: 1
                                }
                                MouseArea { anchors.fill: parent; onClicked: root.clipEmpty() }
                            }
                        }
                    }
                }
            }
        }
    }
}
