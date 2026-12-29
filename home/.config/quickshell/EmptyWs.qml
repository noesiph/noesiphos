import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

Scope {
    id: ew

    readonly property var ws: Hyprland.focusedWorkspace
    readonly property bool empty: !!ws && ws.id > 0 && ws.toplevels.values.length === 0
    property color tint: Theme.c("#ffffff")

    SystemClock { id: clock; precision: SystemClock.Minutes }

    PanelWindow {
        visible: ew.empty && Settings.o.emptyWsReadout
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "emptyws"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region {}

        Column {
            anchors.centerIn: parent
            spacing: 28

            DotText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: ew.ws ? String(ew.ws.id).padStart(2, "0") : ""
                dot: 26
                gap: 6
                color: ew.tint
                offAlpha: 0.04
            }
            DotText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "hh:mm")
                dot: 6
                gap: 2
                color: Theme.c("#fe8019")
                offAlpha: 0.05
            }
            DotText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: Qt.formatDateTime(clock.date, "ddd dd MMM").toUpperCase()
                dot: 3
                gap: 1.5
                color: Theme.c("#66ffffff")
                offAlpha: 0
            }
        }
    }
}
