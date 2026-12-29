import QtQuick

PanelArm {
    id: sys
    property var ff
    readonly property bool listing: host.detail !== ""
    property string shownList: ""
    property var rows: []
    Binding on shownList { when: sys.listing; value: sys.host.detail; restoreMode: Binding.RestoreNone }
    Binding on rows { when: sys.listing; value: sys.host.detailRows; restoreMode: Binding.RestoreNone }
    who: "toggles"; dy: 1; fullH: 418
    title: listing ? host.detailTitle() : "System"
    note: host.detail === "wifi" || host.detail === "bt" ? list.count : ""
    focused: host.focusId === "toggles" || host.focusId === "detail"
    onTitleClicked: if (listing) host.back()

    property real slide: listing ? 1 : 0
    Behavior on slide { NumberAnimation { duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut } }

    Item {
        x: Math.round(-28 * sys.slide); width: parent.width; height: 344
        opacity: 1 - Math.min(1, sys.slide * 1.6)
        visible: opacity > 0.01
        Repeater {
            model: 12
            Rectangle {
                id: t
                required property int index
                readonly property int tid: sys.host.sysOrder[index]
                readonly property bool big: index < 4
                readonly property bool on: sys.host.togActive(tid)
                readonly property string sub: sys.host.togSub(tid)
                readonly property bool tells: big || (sub !== "" && sub !== "On" && sub !== "Off" && sub !== "Showing" && sub !== "Normal")
                readonly property int q: big ? index % 2 : index % 4
                readonly property int r: big ? Math.floor(index / 2) : Math.floor(index / 4) - 1
                readonly property color ink: on ? Theme.c("#000000") : Theme.c("#ffffff")
                width: big ? 187 : 88; height: big ? 84 : 64
                x: big ? q * 197 : [0, 99, 197, 296][q]; y: big ? r * 94 : 196 + r * 74
                color: on ? Theme.c("#ffffff") : Theme.c("#000000")
                border.width: 1; border.color: Theme.c("#4dffffff")
                Behavior on color { ColorAnimation { duration: 140 } }
                scale: ta.pressed ? 0.96 : 1
                Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut } }
                FrameTarget { frame: sys.ff; selected: sys.host.focusId === "toggles" && sys.host.tIdx === t.index }
                Text { textFormat: Text.PlainText
                    x: t.big ? 12 : 2; width: parent.width - 2 * x
                    y: t.big ? 13 : t.tells ? 14 : Math.round((parent.height - height) / 2)
                    horizontalAlignment: t.big ? Text.AlignLeft : Text.AlignHCenter
                    text: sys.host.togLabel(t.tid); color: t.ink
                    font.family: "IBM Plex Sans"; font.pixelSize: t.big ? 16 : 12; font.weight: Font.Medium
                }
                Text { textFormat: Text.PlainText
                    visible: t.tells
                    x: t.big ? 12 : 3; width: parent.width - 2 * x; y: t.big ? 52 : 34
                    horizontalAlignment: t.big ? Text.AlignLeft : Text.AlignHCenter
                    elide: Text.ElideRight
                    text: t.sub; color: t.on ? Theme.c("#99000000") : Theme.c("#99ffffff")
                    font.family: "IBM Plex Sans"; font.pixelSize: t.big ? 12 : 10
                }
                MouseArea {
                    id: ta
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => { sys.host.focusId = "toggles"; sys.host.tIdx = t.index; sys.host.toggleAct(t.tid, m.button === Qt.RightButton) }
                }
            }
        }
    }

    ListView {
        id: list
        x: Math.round(28 * (1 - sys.slide)); width: parent.width; height: 336
        opacity: Math.max(0, sys.slide * 1.6 - 0.6)
        visible: opacity > 0.01
        clip: true; boundsBehavior: Flickable.StopAtBounds
        model: sys.rows
        currentIndex: sys.host.dIdx
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property bool sel: sys.host.focusId === "detail" && sys.host.dIdx === index
            width: ListView.view.width; height: 42
            color: sel ? Theme.c("#ffffff") : "transparent"
            FrameTarget { frame: sys.ff; selected: row.sel }
            Rectangle { y: 41; width: parent.width; height: 1; color: Theme.c("#1affffff") }
            Text { textFormat: Text.PlainText
                x: 12; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 36 - rs.width; elide: Text.ElideRight
                text: sys.host.rowTitle(row.modelData); color: row.sel ? Theme.c("#000000") : Theme.c("#ffffff")
                font.family: "IBM Plex Sans"; font.pixelSize: 14
            }
            Text { textFormat: Text.PlainText
                id: rs
                anchors.right: parent.right; anchors.rightMargin: 12; anchors.verticalCenter: parent.verticalCenter
                text: sys.host.rowSub(row.modelData); color: row.sel ? Theme.c("#99000000") : Theme.c("#99ffffff")
                font.family: "IBM Plex Sans"; font.pixelSize: 11
            }
            MouseArea {
                anchors.fill: parent
                onClicked: { sys.host.focusId = "detail"; sys.host.dIdx = row.index; sys.host.rowAct(row.modelData) }
            }
        }
        Text { textFormat: Text.PlainText
            anchors.centerIn: parent
            visible: list.count === 0
            horizontalAlignment: Text.AlignHCenter
            text: sys.shownList === "wifi" ? (sys.host.wifiOn ? "Looking for networks" : "Wi-Fi is off\nSpace turns it on")
                : (sys.host.adapter && sys.host.adapter.enabled ? "Looking for devices" : "Bluetooth is off\nSpace turns it on")
            color: Theme.c("#80ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 13; lineHeight: 1.3
        }
    }
}
