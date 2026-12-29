import QtQuick
import Quickshell

PanelArm {
    id: box
    property var ff
    who: "notifs"; dx: 1; title: "Inbox"
    note: (host.dnd ? "DND  " : "") + (host.notifTotal > 0 ? host.notifTotal : "")

    Text { textFormat: Text.PlainText
        anchors.horizontalCenter: parent.horizontalCenter; y: 130
        opacity: box.host.notifTotal === 0 ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 200 } }
        text: box.host.dnd ? "DO NOT DISTURB" : "ALL CLEAR"
        color: Theme.c("#80ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 12; font.letterSpacing: 3
    }
    ListView {
        id: list
        width: parent.width; height: 346
        clip: true; spacing: 8; boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel { values: box.host.inboxRows; objectProp: "key" }
        currentIndex: Math.min(box.host.nIdx, box.host.inboxRows.length - 1)
        highlightFollowsCurrentItem: false
        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
        add: Transition { NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 } NumberAnimation { property: "x"; from: 24; duration: 300; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut } }
        remove: Transition { NumberAnimation { property: "opacity"; to: 0; duration: 140 } NumberAnimation { property: "x"; to: 40; duration: 140; easing.type: Easing.InCubic } }
        displaced: Transition { NumberAnimation { properties: "y"; duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: Motion.punchOut } NumberAnimation { properties: "x"; to: 0; duration: 120 } NumberAnimation { property: "opacity"; to: 1; duration: 120 } }

        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property string kind: modelData.kind
            readonly property bool sel: box.focused && list.currentIndex === index
            readonly property var note: modelData.n || null
            readonly property int inset: kind === "item" ? 16 : 0
            width: list.width; height: kind === "clear" ? 34 : cc.height + 20
            Rectangle {
                x: row.inset; width: parent.width - x; height: parent.height
                color: row.kind === "clear" && row.sel ? Theme.c("#ffffff") : Theme.c("#000000")
                border.width: 1; border.color: Theme.c("#33ffffff")
                Behavior on color { ColorAnimation { duration: 100 } }
                FrameTarget { frame: box.ff; selected: row.sel }

                Text { textFormat: Text.PlainText
                    anchors.centerIn: parent; visible: row.kind === "clear"
                    text: "CLEAR ALL"; color: row.sel ? Theme.c("#000000") : Theme.c("#b3ffffff")
                    font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2
                }
                Item {
                    id: cc
                    x: 12; y: 10; width: parent.width - 24
                    height: (row.kind === "group" ? 17 : 0) + sum.implicitHeight + (bod.text !== "" ? bod.implicitHeight + 3 : 0)
                    visible: row.kind !== "clear"
                    Text { textFormat: Text.PlainText
                        visible: row.kind === "group"
                        width: parent.width - 60; elide: Text.ElideRight
                        text: row.kind === "group" ? row.modelData.app.toUpperCase() : ""
                        color: Theme.c("#80ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 11; font.letterSpacing: 2
                    }
                    Text { textFormat: Text.PlainText
                        anchors.right: parent.right
                        text: row.kind === "group" && row.modelData.count > 1 ? (row.modelData.open ? "−  " : "+  ") + row.modelData.count : ""
                        color: Theme.c("#80ffffff"); font.family: "Share Tech Mono"; font.pixelSize: 11
                    }
                    Text {
                        id: sum
                        y: row.kind === "group" ? 17 : 0
                        width: parent.width; elide: Text.ElideRight; textFormat: Text.PlainText; maximumLineCount: 1
                        text: row.note ? row.note.summary : ""
                        color: Theme.c("#ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 14; font.weight: Font.Medium
                    }
                    Text { textFormat: Text.PlainText
                        id: bod
                        visible: text !== ""
                        y: sum.y + sum.implicitHeight + 3
                        width: parent.width; elide: Text.ElideRight; wrapMode: Text.Wrap; maximumLineCount: 2
                        text: row.note ? row.note.body : ""
                        color: Theme.c("#b3ffffff"); font.family: "IBM Plex Sans"; font.pixelSize: 12
                    }
                }
                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: m => { box.host.focusId = "notifs"; box.host.nIdx = row.index; if (m.button === Qt.RightButton) box.host.inboxClear(); else box.host.inboxAct() }
                }
            }
        }
    }
}
