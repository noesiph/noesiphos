import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: so

    property var host: null
    property real dimAmount: 0.35
    property bool on: false
    property bool shown: false

    function open() {
        if (on) return
        waterFresh()
        on = true
        if (host) host.sfxPlay("open", 0.55)
        if (shown) return
        view.loading = true
        loadGuard.restart()
    }
    function close() { if (on) { on = false; if (host) host.sfxPlay("close", 0.55) } }
    function toggle() { if (on) close(); else open() }
    function done() { if (!on) shown = false }

    IpcHandler {
        target: "showoff"
        function open(): void { so.open() }
        function close(): void { so.close() }
        function toggle(): void { so.toggle() }
    }

    // Widget positions
    property var layout: ({})
    FileView {
        id: layoutFile
        path: Quickshell.env("HOME") + "/.local/state/qs-showoff.json"
        printErrors: false
        onLoaded: { try { so.layout = JSON.parse(text()) } catch (e) { so.layout = ({}) } }
    }
    function savePos(name, x, y) {
        const l = Object.assign({}, layout)
        l[name] = { x: Math.round(x), y: Math.round(y) }
        layout = l
        layoutFile.setText(JSON.stringify(l))
    }
    function resetLayout() { layout = ({}); layoutFile.setText("{}") }

    // Water drunk today
    readonly property int waterGoal: 2000
    readonly property int waterGlass: 250
    property int waterMl: 0
    property string waterDay: ""
    function waterToday() { return Qt.formatDate(new Date(), "yyyy-MM-dd") }
    function waterFresh() { if (waterDay !== waterToday()) { waterDay = waterToday(); waterMl = 0 } }
    function waterSave() { waterFile.setText(JSON.stringify({ day: waterDay, ml: waterMl })) }
    function waterAdd() { waterFresh(); waterMl = Math.min(9750, waterMl + waterGlass); waterSave() }
    function waterUndo() { waterFresh(); if (waterMl <= 0) return; waterMl = Math.max(0, waterMl - waterGlass); waterSave() }
    FileView {
        id: waterFile
        path: Quickshell.env("HOME") + "/.local/state/qs-water.json"
        printErrors: false
        onLoaded: { try { const d = JSON.parse(text()); so.waterDay = d.day || ""; so.waterMl = d.ml || 0 } catch (e) {} so.waterFresh() }
    }

    // Exchange rate
    property real rate: 0
    property real ratePrev: 0
    property real rateAt: 0
    property string rateState: "idle"
    FileView {
        id: rateFile
        path: Quickshell.env("HOME") + "/.cache/qs-showoff-rate.json"
        printErrors: false
        onLoaded: {
            try { const d = JSON.parse(text()); so.rate = d.rate || 0; so.ratePrev = d.prev || 0; so.rateAt = d.at || 0; if (so.rate > 0) so.rateState = "ok" } catch (e) {}
        }
    }
    Process {
        id: rateProc
        command: ["curl", "-fsS", "--max-time", "8", "https://open.er-api.com/v6/latest/USD"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const v = JSON.parse(text).rates.EUR
                    if (!(v > 0)) throw 0
                    if (so.rate > 0 && Math.abs(v - so.rate) > 0.00001) so.ratePrev = so.rate
                    so.rate = v
                    so.rateAt = Date.now()
                    so.rateState = "ok"
                    rateFile.setText(JSON.stringify({ rate: so.rate, prev: so.ratePrev, at: so.rateAt }))
                } catch (e) { so.rateState = so.rate > 0 ? "ok" : "error" }
            }
        }
        onExited: code => { if (code !== 0) so.rateState = so.rate > 0 ? "ok" : "error" }
    }
    function refreshRate() {
        if (rateProc.running || Date.now() - rateAt < 3600 * 1000) return
        if (rate <= 0) rateState = "loading"
        rateProc.running = true
    }
    onShownChanged: if (shown) refreshRate()

    // View
    LazyLoader {
        id: view
        active: so.shown
        onLoadingChanged: if (!loading && so.on) so.shown = true
        ShowOffView { ctl: so }
    }
    Timer { id: loadGuard; interval: 1500; onTriggered: if (so.on) so.shown = true }

    PanelWindow {
        visible: so.on && !so.shown
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "showoff-loading"
        mask: Region {}
        Row {
            anchors.centerIn: parent
            spacing: 5
            Repeater {
                model: 8
                Rectangle {
                    required property int index
                    width: 8; height: 8
                    color: Theme.c("#fe8019")
                    SequentialAnimation on opacity {
                        running: so.on && !so.shown
                        loops: Animation.Infinite
                        PauseAnimation { duration: index * 60 }
                        NumberAnimation { from: 0.15; to: 1; duration: 160 }
                        NumberAnimation { from: 1; to: 0.15; duration: 320 }
                        PauseAnimation { duration: (7 - index) * 60 }
                    }
                }
            }
        }
    }
}
