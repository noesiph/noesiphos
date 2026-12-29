import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

PanelArm {
    id: mix
    property var audio
    property var ff
    readonly property bool ee: host.focusId === "ee"
    who: "sound"; dx: -1
    focused: host.focusId === "sound" || ee
    title: ee ? "Effects" : "Mixer"
    note: ee ? (!audio.eeActive ? "OFF" : host.eeBypass === "1" ? "BYPASS" : "ON")
             : audio.devName(host.sink).toUpperCase() + (audio.outputs.length > 1 ? "  ‹ ›" : "")
    onTitleClicked: if (host.sec === "sound" && !ee && audio.outputs.length > 1) audio.cycleOutput(1)
    property real slide: ee ? 1 : 0
    Behavior on slide { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut } }

    readonly property int blocks: 22
    readonly property int n: host.faderRows.length

    Item {
        x: Math.round(-28 * mix.slide); width: parent.width; height: parent.height
        opacity: 1 - Math.min(1, mix.slide * 1.6)
        visible: opacity > 0.01
    ListView {
        id: strips
        width: parent.width; height: 296
        layoutDirection: Qt.RightToLeft
        orientation: ListView.Horizontal; interactive: false; clip: true
        model: ScriptModel { values: mix.host.faderRows; objectProp: "key" }
        currentIndex: Math.max(0, Math.min(mix.host.sIdx, mix.n - 1))
        highlightMoveDuration: 180; highlightMoveVelocity: -1
        delegate: Item {
            id: st
            required property var modelData
            required property int index
            readonly property string kind: modelData.type
            readonly property bool sel: mix.host.focusId === "sound" && mix.host.sIdx === index
            readonly property real v: Math.max(0, Math.min(1, mix.host.rowVal(modelData)))
            readonly property bool off: kind === "master" ? mix.audio.muted : kind === "mic" ? mix.audio.micMuted : kind === "app" ? mix.audio.appMuted(modelData.app) : false
            width: Math.max(64, Math.floor(strips.width / Math.max(1, mix.n))); height: strips.height

            property real grow: mix.on ? 1 : 0
            Behavior on grow {
                SequentialAnimation {
                    PauseAnimation { duration: mix.on ? mix.delay + st.index * 22 : 0 }
                    NumberAnimation { duration: mix.on ? 420 : 110; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut }
                }
            }
            readonly property int at: Math.round(v * mix.blocks * grow)

            PwNodePeakMonitor {
                id: peak
                node: st.kind === "master" ? mix.audio.master : st.kind === "mic" ? mix.audio.mic : st.kind === "app" ? st.modelData.app.nodes[0] : null
                enabled: mix.host.open && mix.on && !st.off && node !== null
            }
            readonly property real now: st.kind === "bright" ? 1 : peak.enabled ? Math.min(1, Math.sqrt(Math.max(0, peak.peak))) : 0
            property real level: now
            Behavior on level { NumberAnimation { duration: st.now > st.level ? 30 : 320; easing.type: Easing.OutQuad } }

            Item {
                id: bar
                readonly property int h: mix.blocks * 11 - 3
                anchors.horizontalCenter: parent.horizontalCenter
                width: 46; height: h
                FrameTarget { frame: mix.ff; selected: st.sel }
                Repeater {
                    model: [Theme.c("#1affffff"), Theme.c(st.off ? "#33ffffff" : "#59ffffff"), Theme.c("#d9ffffff")]
                    Item {
                        id: lay
                        required property color modelData
                        required property int index
                        readonly property int lit: index === 0 ? mix.blocks : index === 1 ? st.at : Math.round(st.at * st.level)
                        x: 8; width: 30; height: Math.max(0, lit * 11 - 3); y: bar.h - height
                        clip: index > 0
                        Column {
                            anchors.bottom: parent.bottom
                            spacing: 3
                            Repeater { model: mix.blocks; Rectangle { width: 30; height: 8; color: lay.modelData } }
                        }
                    }
                }
                Rectangle {
                    width: 46; height: 8
                    y: bar.h - Math.max(1, st.at) * 11 + 3
                    color: st.sel ? Theme.c("#fe8019") : Theme.c("#ffffff")
                    opacity: st.off ? 0.4 : 1
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    function put(y) { mix.host.rowSet(st.modelData, Math.round((1 - y / height) * 50) / 50) }
                    onPressed: m => { mix.host.focusId = "sound"; mix.host.sIdx = st.index; if (m.button === Qt.RightButton) mix.host.rowAlt(st.modelData); else put(m.y) }
                    onPositionChanged: m => { if (pressedButtons & Qt.LeftButton) put(m.y) }
                    onWheel: w => { mix.host.focusId = "sound"; mix.host.sIdx = st.index; mix.host.rowAdj(st.modelData, (w.angleDelta.y || w.pixelDelta.y) > 0 ? 2 : -2) }
                }
            }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter; y: bar.h + 10
                text: st.off ? "MUTE" : Math.round(st.v * 100)
                color: st.sel ? Theme.c("#fe8019") : Theme.c("#ffffff")
                font.family: "Share Tech Mono"; font.pixelSize: 12; font.letterSpacing: 1
            }
            Text { textFormat: Text.PlainText
                anchors.horizontalCenter: parent.horizontalCenter; y: bar.h + 29
                width: st.width - 6; horizontalAlignment: Text.AlignHCenter; elide: Text.ElideRight
                text: ({ master: "Volume", mic: "Mic", bright: "Screen" })[st.kind] || mix.host.rowTitle(st.modelData)
                color: st.sel ? Theme.c("#ffffff") : Theme.c("#80ffffff")
                font.family: "IBM Plex Sans"; font.pixelSize: 11
            }
        }
    }

    Row {
        y: 312; spacing: 6; layoutDirection: Qt.RightToLeft
        anchors.right: parent.right
        Repeater {
            model: mix.host.chipRows
            Rectangle {
                id: chip
                required property var modelData
                required property int index
                readonly property bool sel: mix.host.focusId === "sound" && mix.host.sIdx === mix.n + index
                width: ct.width + 14; height: 28
                color: "transparent"; border.width: 1; border.color: Theme.c("#33ffffff")
                FrameTarget { frame: mix.ff; selected: chip.sel }
                Text { textFormat: Text.PlainText
                    id: ct
                    anchors.centerIn: parent
                    text: chip.modelData.type === "micsrc" ? "IN  " + (mix.host.micPort === "internal" ? "LAPTOP" : mix.host.micPort === "jack" ? "EARPHONE" : "…")
                        : chip.modelData.type === "uisfx" ? "UI  " + mix.host.rowSub(chip.modelData).replace("%", "").toUpperCase() : chip.modelData.type === "ee" ? "FX  " + (!mix.audio.eeActive ? "OFF" : mix.host.eeBypass === "1" ? "BYPASS" : "ON") : "ADVANCED"
                    color: chip.sel ? Theme.c("#ffffff") : Theme.c("#99ffffff")
                    font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 1
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: { mix.host.focusId = "sound"; mix.host.sIdx = mix.n + chip.index; mix.host.rowAct(chip.modelData) }
                    onWheel: w => { if (chip.modelData.type === "uisfx") mix.host.rowAdj(chip.modelData, (w.angleDelta.y || w.pixelDelta.y) > 0 ? 2 : -2) }
                }
            }
        }
    }
    Text { textFormat: Text.PlainText
        y: 320
        readonly property int hidden: Math.max(0, mix.n - Math.floor(strips.width / 64))
        visible: hidden > 0
        text: "+" + hidden
        color: Theme.c("#80ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 11
    }
    }

    Column {
        x: Math.round(28 * (1 - mix.slide)); width: parent.width
        opacity: Math.max(0, mix.slide * 1.6 - 0.6)
        visible: opacity > 0.01
        Repeater {
            model: mix.host.eeRows
            Rectangle {
                id: er
                required property var modelData
                required property int index
                readonly property bool sel: mix.ee && Math.min(mix.host.eIdx, mix.host.eeRows.length - 1) === index
                readonly property bool pick: modelData.k === "out" || modelData.k === "in"
                width: parent.width; height: 42
                color: sel ? Theme.c("#ffffff") : "transparent"
                FrameTarget { frame: mix.ff; selected: er.sel }
                Rectangle { y: 41; width: parent.width; height: 1; color: Theme.c("#1affffff") }
                Text { textFormat: Text.PlainText; x: 12; anchors.verticalCenter: parent.verticalCenter; text: mix.host.eeTitle(er.modelData); color: er.sel ? Theme.c("#000000") : Theme.c("#ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 14 }
                Text { textFormat: Text.PlainText
                    anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.width - 170); elide: Text.ElideMiddle
                    text: mix.host.eeSub(er.modelData); color: er.sel ? Theme.c("#99000000") : Theme.c("#99ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => {
                        mix.host.eIdx = er.index
                        if (er.pick) mix.host.eeCycle(er.modelData.k, m.button === Qt.RightButton ? -1 : 1)
                        else if (m.button === Qt.LeftButton) mix.host.eeAct(er.modelData)
                    }
                }
            }
        }
    }
}
