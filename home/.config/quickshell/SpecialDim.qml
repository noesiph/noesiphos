import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: sd

    property color color: Theme.c("#1c1c1c")
    property int fadeMs: 180

    property var active: ({})
    property var hidden: ({})

    Process {
        id: fetch
        command: ["sh", "-c", "hyprctl -j monitors; echo @@SD@@; hyprctl -j clients"]
        stdout: StdioCollector { onStreamFinished: sd.load(text) }
    }
    function refresh() { if (!fetch.running) fetch.running = true }

    function setOpacity(addrs, value) {
        if (addrs.length === 0) return
        const code = addrs.map(a => ["opacity", "opacity_inactive", "opacity_fullscreen"].map(p =>
            "hl.dispatch(hl.dsp.window.set_prop({ window = 'address:" + a + "', prop = '" + p + "', value = '" + value + "' }))"
        ).join("; ")).join("; ")
        Quickshell.execDetached(["hyprctl", "eval", code])
    }

    function load(text) {
        const parts = text.split("@@SD@@")
        let ms = [], cs = []
        try { ms = JSON.parse(parts[0]) } catch (e) { return }
        try { cs = JSON.parse(parts[1]) } catch (e) { cs = [] }
        const act = {}, behind = {}
        for (const m of ms) {
            const open = !!(m.specialWorkspace && m.specialWorkspace.name)
            act[m.name] = open
            if (open && m.activeWorkspace) behind[m.id] = m.activeWorkspace.id
        }
        const want = {}
        for (const c of cs) {
            if (!c.mapped || c.pinned || !c.workspace) continue
            if (behind[c.monitor] !== undefined && c.workspace.id === behind[c.monitor]) want[c.address] = true
        }
        setOpacity(Object.keys(want).filter(a => !hidden[a]), "0.0")
        setOpacity(Object.keys(hidden).filter(a => !want[a] && cs.some(c => c.address === a)), "1.0")
        hidden = want
        active = act
    }

    Timer { id: soon; interval: 15; onTriggered: sd.refresh() }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            const n = ev.name
            if (n === "activespecial" || n === "activespecialv2" || n === "openwindow" || n === "closewindow"
                || n === "movewindow" || n === "movewindowv2" || n === "workspacev2" || n === "focusedmon"
                || n === "pin" || n === "monitoradded" || n === "monitorremoved") soon.restart()
        }
    }

    Component.onCompleted: Quickshell.execDetached(["sh", Quickshell.shellPath("specialdim-restore.sh")])
    Timer { running: true; interval: 800; onTriggered: sd.refresh() }

    IpcHandler {
        target: "specialdim"
        function refresh(): void { sd.refresh() }
    }

    // Colour layers
    Variants {
        model: Quickshell.screens
        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            WlrLayershell.layer: WlrLayer.Bottom
            WlrLayershell.namespace: "specialdim"
            WlrLayershell.exclusionMode: ExclusionMode.Ignore
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            anchors { top: true; bottom: true; left: true; right: true }
            color: "transparent"
            mask: Region {}
            visible: fill.opacity > 0.001

            Rectangle {
                id: fill
                anchors.fill: parent
                color: sd.color
                opacity: sd.active[win.modelData.name] ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: sd.fadeMs; easing.type: Easing.OutQuad } }
            }
        }
    }
}
