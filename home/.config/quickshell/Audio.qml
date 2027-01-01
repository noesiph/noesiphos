import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire

Scope {
    id: au

    // Settings
    property bool bypass: true
    property var bypassApps: ["vesktop", "discord", "equibop", "legcord", "webcord", "armcord", "dorion"]
    property real step: 0.05

    // PipeWire devices
    readonly property var nodes: Pipewire.nodes.values

    function prop(n, k) {
        const p = n ? n.properties : null
        return p && p[k] !== undefined ? String(p[k]) : ""
    }

    function isEE(n) {
        if (!n) return false
        const nm = n.name || ""
        if (nm.indexOf("easyeffects") === 0 || /^ee_s[io]e_/.test(nm)) return true
        return prop(n, "application.id").indexOf("easyeffects") >= 0 || /easy ?effects/i.test(prop(n, "application.name"))
    }

    function isAudio(n) { return (n.type & PwNodeType.Audio) !== 0 }
    readonly property var devNodes: nodes.filter(n => !n.isStream && isAudio(n))
    readonly property var outStreams: nodes.filter(n => n.isStream && n.isSink && isAudio(n))

    PwObjectTracker { objects: au.devNodes.concat(au.outStreams) }

    readonly property var eeSink: devNodes.find(n => n.isSink && n.name === "easyeffects_sink") || null
    readonly property var eeSource: devNodes.find(n => !n.isSink && n.name === "easyeffects_source") || null
    readonly property bool eeActive: eeSink !== null

    function isHw(n) { return !!n && prop(n, "device.api") !== "" && !isEE(n) }
    readonly property var outputs: devNodes.filter(n => n.isSink && isHw(n) && prop(n, "media.class") === "Audio/Sink")
    readonly property var inputs: devNodes.filter(n => !n.isSink && isHw(n) && prop(n, "media.class") === "Audio/Source")

    readonly property var eeOut: {
        if (!eeActive) return null
        const gs = Pipewire.linkGroups.values
        for (let i = 0; i < gs.length; i++) {
            const g = gs[i]
            if (g.target && g.target.isSink && !g.target.isStream && !isEE(g.target) && isEE(g.source)) return g.target
        }
        return null
    }
    readonly property var eeIn: {
        if (!eeSource) return null
        const gs = Pipewire.linkGroups.values
        for (let i = 0; i < gs.length; i++) {
            const g = gs[i]
            if (g.source && !g.source.isSink && !g.source.isStream && !isEE(g.source) && isEE(g.target)) return g.source
        }
        return null
    }

    readonly property var master: {
        const d = Pipewire.defaultAudioSink
        if (d && !isEE(d)) return d
        const p = Pipewire.preferredDefaultAudioSink
        return eeOut || (p && !isEE(p) ? p : null) || outputs[0] || d
    }
    readonly property var mic: {
        const d = Pipewire.defaultAudioSource
        if (d && !isEE(d)) return d
        const p = Pipewire.preferredDefaultAudioSource
        return eeIn || (p && !isEE(p) ? p : null) || inputs[0] || d
    }

    readonly property real volume: master && master.audio ? master.audio.volume : 0
    readonly property bool muted: !!(master && master.audio && master.audio.muted)
    readonly property real micVolume: mic && mic.audio ? mic.audio.volume : 0
    readonly property bool micMuted: !!(mic && mic.audio && mic.audio.muted)

    function devName(n) {
        if (!n) return "No output"
        return n.nickname || n.description || n.name
    }

    // Volume
    function clamp01(v) { return Math.max(0, Math.min(1, v)) }
    function setVolume(v) { if (master && master.audio) master.audio.volume = clamp01(v) }
    function bump(d) { if (master && master.audio) setVolume(Math.min(1, master.audio.volume) + d) }
    function toggleMute() { if (master && master.audio) master.audio.muted = !master.audio.muted }
    function setMicVolume(v) { if (mic && mic.audio) mic.audio.volume = clamp01(v) }
    function toggleMicMute() { if (mic && mic.audio) mic.audio.muted = !mic.audio.muted }

    function cycleOutput(d) {
        const l = outputs
        if (l.length < 2) return
        const i = l.indexOf(master)
        Pipewire.preferredDefaultAudioSink = l[((i < 0 ? 0 : i + d) % l.length + l.length) % l.length]
    }

    // Apps
    function isVenmic(n) {
        return (n.name || "").indexOf("venmic") === 0 || prop(n, "node.description").indexOf("venmic") === 0
    }
    readonly property var appStreams: outStreams.filter(n =>
        prop(n, "media.class") === "Stream/Output/Audio" && !isEE(n) && !isVenmic(n)
        && n.name !== "quickshell")

    function appKey(n) {
        return (prop(n, "application.process.binary") || prop(n, "application.name") || n.name || String(n.id)).toLowerCase()
    }

    function appEntry(n) {
        return DesktopEntries.heuristicLookup(prop(n, "application.process.binary") || prop(n, "application.name") || n.name)
    }

    function appIcon(n, de) {
        let ic = prop(n, "application.icon_name")
        if (ic === "" && de && de.icon) ic = String(de.icon)
        if (ic === "") return ""
        if (ic.charAt(0) === "/") return "file://" + ic
        return Quickshell.iconPath(ic, true)
    }

    readonly property var apps: {
        DesktopEntries.applications.values
        const by = {}
        const out = []
        const l = appStreams
        for (let i = 0; i < l.length; i++) {
            const n = l[i]
            const k = appKey(n)
            let g = by[k]
            if (!g) {
                const de = appEntry(n)
                g = by[k] = { key: k, name: (de && de.name) || prop(n, "application.name") || n.description || n.name, icon: appIcon(n, de), nodes: [] }
                out.push(g)
            }
            g.nodes.push(n)
        }
        return out.sort((a, b) => a.name.localeCompare(b.name))
    }

    function appVolume(g) {
        let v = 0
        for (let i = 0; i < g.nodes.length; i++) if (g.nodes[i].audio) v = Math.max(v, g.nodes[i].audio.volume)
        return v
    }
    function appMuted(g) {
        for (let i = 0; i < g.nodes.length; i++) if (g.nodes[i].audio && !g.nodes[i].audio.muted) return false
        return g.nodes.length > 0
    }
    function setAppVolume(g, v) {
        v = clamp01(v)
        for (let i = 0; i < g.nodes.length; i++) if (g.nodes[i].audio) g.nodes[i].audio.volume = v
    }
    function toggleAppMute(g) {
        const m = !appMuted(g)
        for (let i = 0; i < g.nodes.length; i++) if (g.nodes[i].audio) g.nodes[i].audio.muted = m
    }

    // EasyEffects bypass
    function isBypassed(n) {
        const id = (prop(n, "application.process.binary") + " " + prop(n, "application.name") + " " + (n.name || "")).toLowerCase()
        for (let i = 0; i < bypassApps.length; i++) if (id.indexOf(bypassApps[i]) >= 0) return true
        return false
    }
    readonly property var bypassStreams: appStreams.filter(n => isBypassed(n))

    property var moves: ({})
    property var movedOff: ({})

    function targetOf(n) {
        const gs = Pipewire.linkGroups.values
        for (let i = 0; i < gs.length; i++) {
            const t = gs[i].target
            if (gs[i].source === n && t && t.isSink && !t.isStream) return t
        }
        return null
    }

    function moveStream(serial, sinkName) {
        Quickshell.execDetached(["pactl", "move-sink-input", serial, sinkName])
    }

    function route() {
        if (!bypass) return
        const l = bypassStreams
        if (eeActive) {
            const dest = master
            if (!dest || isEE(dest)) return
            for (let i = 0; i < l.length; i++) {
                const n = l[i]
                const serial = prop(n, "object.serial")
                const into = targetOf(n)
                if (serial === "" || !into || !isEE(into)) continue
                const c = moves[serial] || 0
                if (c >= 3) continue
                moves[serial] = c + 1
                movedOff[serial] = true
                moveStream(serial, dest.name)
            }
        } else if (Object.keys(movedOff).length > 0) {
            const d = Pipewire.defaultAudioSink
            for (let i = 0; i < l.length; i++) {
                const serial = prop(l[i], "object.serial")
                if (movedOff[serial] && d && targetOf(l[i]) !== d) moveStream(serial, "@DEFAULT_SINK@")
            }
            movedOff = ({})
            moves = ({})
        }
    }

    readonly property int linkCount: Pipewire.linkGroups.values.length
    onLinkCountChanged: routeKick.restart()
    onBypassStreamsChanged: routeKick.restart()
    onEeActiveChanged: routeKick.restart()
    onMasterChanged: routeKick.restart()
    Timer { id: routeKick; interval: 350; onTriggered: au.route() }

    IpcHandler {
        target: "audio"
        function up(): void { au.bump(au.step) }
        function down(): void { au.bump(-au.step) }
        function mute(): void { au.toggleMute() }
        function micmute(): void { au.toggleMicMute() }
        function set(percent: string): void { const p = parseFloat(percent); if (!isNaN(p)) au.setVolume(p / 100) }
        function sink(): string { return au.master ? au.master.name : "" }
    }
}
