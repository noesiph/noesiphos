import QtQuick

Item {
    id: ft
    property var frame: null
    property bool selected: false
    property var fallback: null
    readonly property bool hovered: hh.hovered
    readonly property Item host: parent
    anchors.fill: parent

    HoverHandler { id: hh; blocking: false }

    function drop() {
        if (!frame) return
        if (frame.hoverTarget === host) frame.hoverTarget = null
        if (frame.selTarget === host) frame.selTarget = null
    }

    onVisibleChanged: if (!visible) drop()
    Component.onDestruction: drop()

    Connections {
        target: hh
        function onHoveredChanged() {
            if (!ft.frame) return
            if (hh.hovered) ft.frame.hoverTarget = ft.host
            else if (ft.frame.hoverTarget === ft.host) ft.frame.hoverTarget = (ft.fallback && ft.fallback.hovered) ? ft.fallback.host : null
        }
    }
    onSelectedChanged: {
        if (!frame) return
        if (selected) frame.selTarget = host
        else if (frame.selTarget === host) frame.selTarget = null
    }
    Component.onCompleted: if (frame && selected) frame.selTarget = host
}
