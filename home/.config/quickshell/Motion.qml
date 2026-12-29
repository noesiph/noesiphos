pragma Singleton
import QtQuick
import Quickshell

Singleton {
    readonly property int openMs: 260
    readonly property int closeMs: 160
    readonly property int morphMs: 340
    readonly property real bounce: 0.7
    readonly property real fromScale: 0.96

    readonly property int ease: Easing.OutBack
    readonly property int fade: Easing.OutCubic

    readonly property var punch: [0.2, 1.25, 0.25, 1, 1, 1]
    readonly property var punchOut: [0.16, 1, 0.3, 1, 1, 1]
}
