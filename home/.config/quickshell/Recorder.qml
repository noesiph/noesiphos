import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Scope {
    id: rec

    property var shot: null
    property var host: null
    property var audio: null
    property string script: Quickshell.shellPath("rec.sh")
    property bool startToast: false

    // Choices
    readonly property var qualities: [480, 720, 1080]
    readonly property var areas: ["region", "full"]
    readonly property var fpsList: [30, 45, 60]
    readonly property var rates: ["low", "medium", "high"]
    readonly property var audios: ["mic", "internal", "both", "none"]
    readonly property var labelSets: [["480p", "720p", "1080p"], ["REGION", "FULLSCREEN"], ["30", "45", "60"], ["LOW", "MEDIUM", "HIGH"], ["MIC", "INTERNAL", "BOTH", "NONE"]]
    readonly property var titles: ["Quality", "Capture", "Frame rate", "Bitrate", "Audio"]

    property int iQual: 2
    property int iArea: 1
    property int iFps: 2
    property int iRate: 1
    property int iAudio: 1

    function len(row) { return labelSets[row].length }
    function labels(row) { return labelSets[row] }
    function idx(row) { return [iQual, iArea, iFps, iRate, iAudio][row] }
    function setIdx(row, i) {
        i = Math.max(0, Math.min(len(row) - 1, i))
        if (row === 0) iQual = i
        else if (row === 1) iArea = i
        else if (row === 2) iFps = i
        else if (row === 3) iRate = i
        else if (row === 4) iAudio = i
    }

    function kbps(res, fps, rate) {
        const base = { 480: [1000, 2000, 4000], 720: [2500, 5000, 8000], 1080: [5000, 8000, 14000] }[res]
        const mult = fps >= 60 ? 1.6 : (fps >= 45 ? 1.3 : 1)
        return Math.round(base[rates.indexOf(rate)] * mult / 100) * 100
    }

    function sub(row) {
        switch (row) {
        case 0: return "Output height"
        case 1: return iArea === 0 ? "Drag to select an area" : "The screen you are on"
        case 2: return "Frames per second"
        case 3: return (kbps(qualities[iQual], fpsList[iFps], rates[iRate]) / 1000).toFixed(1) + " Mbps video"
        case 4: return ["Microphone only", "Desktop sound only", "Mic + desktop sound", "No audio"][iAudio]
        }
        return ""
    }

    readonly property string summaryText: qualities[iQual] + "p  ·  " + fpsList[iFps] + " FPS  ·  " + rates[iRate].toUpperCase()

    // State
    property bool recording: false
    property bool stopping: false
    property bool starting: false
    property real startedAt: 0
    property string file: ""
    property real nowMs: Date.now()
    property var pending: null
    readonly property string elapsedText: fmt(Math.max(0, (nowMs - startedAt) / 1000))

    function fmt(s) {
        const t = Math.floor(s)
        const p = n => (n < 10 ? "0" : "") + n
        const h = Math.floor(t / 3600)
        return (h > 0 ? h + ":" : "") + p(Math.floor((t % 3600) / 60)) + ":" + p(t % 60)
    }

    // Start / stop
    function panelChoices() {
        return { res: qualities[iQual], area: areas[iArea], fps: fpsList[iFps], rate: rates[iRate], audio: audios[iAudio] }
    }

    function startPanel() { go(panelChoices()) }

    function instant(audio) {
        if (recording) { stop(); return }
        go({ res: 1080, area: "full", fps: 60, rate: "medium", audio: ["mic", "internal", "both", "none"].indexOf(audio) >= 0 ? audio : "internal" })
    }

    function instantWindow() {
        if (recording) { stop(); return }
        go({ res: 0, area: "window", fps: 45, kbps: 10000, audio: "internal" })
    }

    function toggle() {
        if (recording) stop()
        else startPanel()
    }

    function go(o) {
        if (recording || stopping || starting) return
        pending = o
        if (host && host.open) { host.open = false; kick.restart() }
        else run()
    }

    function run() {
        const o = pending
        if (!o) return
        if (o.area === "region") { if (shot) shot.begin("pick", "copy") }
        else if (o.area === "window") winProc.running = true
        else launch(o, "")
    }

    function launch(o, geom) {
        const mon = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
        const a = ["bash", script, "start", "--res", String(o.res), "--fps", String(o.fps),
                   "--kbps", String(o.kbps !== undefined ? o.kbps : kbps(o.res, o.fps, o.rate)), "--audio", o.audio]
        if (audio && audio.master) a.push("--sink", audio.master.name)
        if (geom !== "") a.push("--geom", geom)
        else if (mon !== "") a.push("--output", mon)
        pending = null
        starting = true
        startProc.command = a
        startProc.running = true
    }

    function stop() {
        if (!recording) return
        stopping = true
        recording = false
        stopProc.running = true
        poll.restart()
    }

    Timer { id: kick; interval: 260; onTriggered: rec.run() }

    Connections {
        target: rec.shot
        ignoreUnknownSignals: true
        function onPicked(geom) { if (rec.pending) rec.launch(rec.pending, geom) }
    }

    Process {
        id: startProc
        onExited: {
            rec.starting = false
            statusProc.running = true
            if (rec.startToast) Quickshell.execDetached(["notify-send", "-a", "Recorder", "Recording started"])
        }
    }
    Process {
        id: winProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const w = JSON.parse(text)
                    if (w.size && w.size[0] > 0 && w.size[1] > 0 && rec.pending)
                        rec.launch(rec.pending, w.at[0] + "," + w.at[1] + " " + w.size[0] + "x" + w.size[1])
                    else rec.pending = null
                } catch (e) { rec.pending = null }
            }
        }
    }
    Process { id: stopProc; command: ["bash", rec.script, "stop"] }

    Process {
        id: statusProc
        command: ["bash", rec.script, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                const f = text.trim().split("\t")
                if (f[0] === "rec") {
                    if (!rec.stopping) {
                        rec.nowMs = Date.now()
                        rec.recording = true
                        rec.startedAt = parseInt(f[1]) * 1000
                        rec.file = f.slice(2).join("\t")
                    }
                } else {
                    rec.recording = false
                    rec.stopping = false
                }
            }
        }
    }
    Timer {
        id: poll
        interval: 1000
        repeat: true
        running: rec.recording || rec.stopping
        onTriggered: { rec.nowMs = Date.now(); statusProc.running = true }
    }
    Component.onCompleted: statusProc.running = true

    IpcHandler {
        target: "rec"
        function instant(audio: string): void { rec.instant(audio) }
        function window(): void { rec.instantWindow() }
        function toggle(): void { rec.toggle() }
        function stop(): void { rec.stop() }
    }
}
