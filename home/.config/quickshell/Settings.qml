pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: st
    property alias o: adapter
    readonly property bool ready: fv.loaded
    property var defaults: ({})

    FileView {
        id: fv
        path: Quickshell.env("HOME") + "/.config/quickshell/settings.json"
        watchChanges: true
        onFileChanged: reload()
        onAdapterUpdated: writeAdapter()
        onLoadFailed: (err) => { if (err === FileViewError.FileNotFound) writeAdapter() }

        JsonAdapter {
            id: adapter
            Component.onCompleted: {
                const d = {}
                for (const k in adapter) { const v = adapter[k]; if (typeof v !== "function" && k !== "objectName") d[k] = v }
                st.defaults = d
            }

            // White / dark mode
            property bool light: false

            // Panel
            property real panelDim: 0.35
            property real panelDrift: 18
            property real panelTilt: 0
            property real listBob: 3

            // UI sounds
            property bool sfxOn: true
            property real sfxVolume: 0.3
            property bool sfxNav: true
            property bool sfxUi: true
            property bool sfxNotif: true
            property bool sideVolume: true
            property bool songStrip: true

            // Black hole
            property bool holeOn: true
            property int holeSize: 90
            property bool holeWeb: true

            // Cursor ring
            property bool ringOn: true
            property bool ringHideCursor: true
            property int ringSize: 34
            property int ringThick: 2
            property int ringPopMs: 140
            property real volStep: 0.02
            property bool scrollReverse: false
            property real swipeVolume: 1
            property bool ringGuides: true
            property bool ringAxes: true

            // Notifications
            property bool notifCards: true
            property int notifCardSec: 6

            // Workspaces & overview
            property bool emptyWsReadout: true
            property bool overviewLive: true
            property int overviewCols: 5
            property bool overviewTabCycles: true

            // Tools
            property int timerMin: 25
            property int lyricSize: 22
            property bool lyricRomaji: true
            property bool timerSound: true
            property real timerVolume: 0.7
            property int timerRingSec: 60
            property real timerRingThick: 1.5
            property bool shotFreeze: true
            property real shotDim: 0.45
            property string emojiFollow: "pointer"
            property string emojiStart: "pinned"
            property string stickerDir: "~/Pictures/stickers"

            // Lock & battery
            property real lockDim: 0.6
            property int lockIdleSec: 8
            property real lockTilt: 8
            property bool lowBattGrey: true
            property int lowBattPct: 15

            // Hyprland
            property int hlGapsIn: 4
            property int hlGapsOut: 14
            property bool focusCorners: true
            property bool hlFrameLone: true
            property real hlDim: 0.35
            property int hlRounding: 0
            property bool hlAnimations: true
            property bool hlDodgePopout: true
            property real hlReelMain: 0.6
            property real hlReelSide: 0.85
            property real hlZoomStep: 0.5
            property real hlTrackpoint: 0.3
            property real hlPointer: 0
            property bool hlNaturalScroll: true
            property int hlRepeatRate: 25
            property int hlRepeatDelay: 600
        }
    }

    // Hyprland side
    readonly property string hlSig: [o.hlGapsIn, o.hlGapsOut, o.hlFrameLone, o.hlDim, o.hlRounding, o.hlAnimations, o.hlDodgePopout,
        o.hlReelMain, o.hlReelSide, o.hlZoomStep, o.hlTrackpoint, o.hlPointer, o.hlNaturalScroll, o.hlRepeatRate, o.hlRepeatDelay, o.ringOn, o.ringHideCursor, o.light].join("|")
    property string appliedSig: ""
    onHlSigChanged: if (fv.loaded) hlTimer.restart()
    Connections { target: fv; function onLoaded() { if (st.appliedSig === "") { st.appliedSig = st.hlSig; hlTimer.restart() } } }
    Timer {
        id: hlTimer; interval: 250
        onTriggered: {
            st.appliedSig = st.hlSig
            hlApply.command = ["hyprctl", "eval", st.hlLive()]
            hlApply.running = false; hlApply.running = true
            hlSave.command = ["sh", "-c", "printf '%s\\n' \"$2\" > \"$1.tmp\" && mv \"$1.tmp\" \"$1\"", "sh",
                              Quickshell.env("HOME") + "/.config/hypr/settings.lua", st.hlFile()]
            hlSave.running = false; hlSave.running = true
        }
    }
    Process { id: hlApply }
    Process { id: hlSave }

    readonly property bool light: o.light
    onLightChanged: themeRun()
    function themeRun() {
        if (themeProc.running) return
        themeProc.mode = light ? "light" : "dark"
        themeProc.running = true
    }
    Process {
        id: themeProc
        property string mode: ""
        command: [Quickshell.env("HOME") + "/.local/bin/theme-apply", mode]
        onExited: if (mode !== (st.light ? "light" : "dark")) st.themeRun()
    }

    readonly property string backHex: {
        if (o.light) return "aeaba6"
        const h = Math.floor(0x1c * (1 - Math.max(0, Math.min(1, o.hlDim)))).toString(16).padStart(2, "0")
        return h + h + h
    }
    onBackHexChanged: if (fv.loaded) Quickshell.execDetached(["awww", "clear", backHex])

    function num(v, d) { const n = Number(v); return isFinite(n) ? String(Math.round(n * 1000) / 1000) : String(d) }
    function lb(v) { return v ? "true" : "false" }
    function riceTable() {
        return "{ gapsIn = " + num(o.hlGapsIn, 4) + ", gapsOut = " + num(o.hlGapsOut, 14) +
            ", frameLone = " + lb(o.hlFrameLone) + ", dim = " + num(o.hlDim, 0.35) + ", rounding = " + num(o.hlRounding, 0) +
            ", animations = " + lb(o.hlAnimations) + ", dodgePopout = " + lb(o.hlDodgePopout) +
            ", reelMain = " + num(o.hlReelMain, 0.6) + ", reelSide = " + num(o.hlReelSide, 0.85) +
            ", zoomStep = " + num(o.hlZoomStep, 0.5) + ", trackpoint = " + num(o.hlTrackpoint, 0.3) +
            ", pointer = " + num(o.hlPointer, 0) + ", naturalScroll = " + lb(o.hlNaturalScroll) +
            ", repeatRate = " + num(o.hlRepeatRate, 25) + ", repeatDelay = " + num(o.hlRepeatDelay, 600) +
            ", hideCursor = " + lb(o.ringOn && o.ringHideCursor) + ", ring = " + lb(o.ringOn) + ", light = " + lb(o.light) + ", back = \"" + backHex + "\" }"
    }
    function hlFile() {
        return "-- written by the settings app (SUPER + comma, ~/.config/quickshell/SettingsApp.qml); edit there\nreturn " + riceTable()
    }
    function hlLive() {
        return "RICE = RICE or {}; for k, v in pairs(" + riceTable() + ") do RICE[k] = v end; " +
            "hl.config({ general = { gaps_in = RICE.gapsIn, gaps_out = RICE.gapsOut }, " +
            "decoration = { dim_strength = RICE.light and 0.2 or RICE.dim, rounding = math.max(1, RICE.rounding) }, " +
            "animations = { enabled = RICE.animations }, misc = { background_color = tonumber(\"0xff\" .. RICE.back) }, " +
            "input = { sensitivity = RICE.pointer, repeat_rate = RICE.repeatRate, repeat_delay = RICE.repeatDelay, " +
            "touchpad = { natural_scroll = RICE.naturalScroll } } }); " +
            "hl.device({ name = \"tpps/2-alps-trackpoint\", accel_profile = \"flat\", sensitivity = RICE.trackpoint }); " +
            "if riceFrame then riceFrame() end; if riceReel then riceReel(\"again\") end; if riceFocus then riceFocus() end; " +
            "if not RICE.hideCursor then hl.config({ cursor = { invisible = false } }) end"
    }

    function reset(keys) {
        const ks = keys || Object.keys(defaults)
        for (const k of ks) if (defaults[k] !== undefined && adapter[k] !== defaults[k]) adapter[k] = defaults[k]
    }
    function isDefault(k) { return defaults[k] === undefined || adapter[k] === defaults[k] }
}
