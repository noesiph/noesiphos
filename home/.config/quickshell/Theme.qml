pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: th
    readonly property color bg: c("#1c1c1c")

    readonly property color edge: c("#96ffffff")

    readonly property var flipped: ({
        "ffffff": "000000", "000000": "ebe8e2",
        "1c1c1c": "d9d6d0", "0d0d0d": "e3e0da", "262626": "d3d0ca",
        "fe8019": "af3a03",
        "81d41a": "2c6a00", "2c6a00": "81d41a",
        "ff6b6b": "b3261e", "ff5a5a": "b3261e", "e2231a": "c4160e", "ffd23f": "7a5900"
    })
    readonly property bool light: Settings.o.light

    function c(s) {
        if (!light) return s
        const h = s === "white" ? "ffffff" : s === "black" ? "000000" : s.slice(-6).toLowerCase()
        const to = (flipped || {})[h]
        if (to === undefined) return s
        if (s.length !== 9) return "#" + to
        let a = parseInt(s.slice(1, 3), 16) / 255
        if (h === "ffffff") a = Math.pow(a, 0.8)
        return "#" + Math.round(a * 255).toString(16).padStart(2, "0") + to
    }
    function scrim(a) { return light ? Qt.rgba(0.682, 0.671, 0.651, Math.min(0.85, a * 1.6)) : Qt.rgba(0, 0, 0, a) }
}
