import QtQuick

Item {
    id: stage
    property var src: null
    anchors.fill: parent

    // Lyric mode
    Item {
        id: lyr
        readonly property int inset: 70
        readonly property real maxW: src.on ? stage.width / 2 - 240 - inset : stage.width * 0.7
        x: inset; width: maxW
        anchors { bottom: parent.bottom; bottomMargin: 19 }
        property bool useA: true
        property string full: src.lyric + "\n" + src.lyricRomaji
        onFullChanged: {
            const t = full.split("\n")
            if ((useA ? lyrA : lyrB).text !== t[0]) useA = !useA
            const l = useA ? lyrA : lyrB
            l.text = t[0]; l.romaji = t[1]
        }
        LyricLine { id: lyrA; anchors.bottom: parent.bottom; maxW: lyr.maxW; twoLines: src.romaji.length > 0; on: lyr.useA && src.lyric !== "" }
        LyricLine { id: lyrB; anchors.bottom: parent.bottom; maxW: lyr.maxW; twoLines: src.romaji.length > 0; on: !lyr.useA && src.lyric !== "" }
    }

    // Typing row
    Row {
        anchors.verticalCenter: parent.verticalCenter
        x: Math.max((parent.width - width) / 2, src.lyricsOn ? lyr.inset + lyr.maxW + 18 : 0)
        spacing: 18
        layoutDirection: Qt.LeftToRight

        Item {
            id: typeBox
            anchors.verticalCenter: parent.verticalCenter
            property real p: src.typing ? 1 : 0
            Behavior on p { NumberAnimation { duration: src.typing ? 160 : 260; easing.type: Easing.OutCubic } }
            width: p > 0.01 ? Math.round(Math.max(110, tickRow.width + 28) * p) : 0
            height: 44
            visible: p > 0.01
            opacity: p
            clip: true
            Rectangle {
                anchors.fill: parent
                color: Theme.c("#d9000000")
                border.width: 1
                border.color: Theme.c("#33ffffff")
            }
            Brackets { anchors.fill: parent; color: Theme.c("#ffffff"); len: 8 }
            Text { textFormat: Text.PlainText
                x: 10; y: 5
                text: "TYPING"
                color: Theme.c("#80ffffff")
                font.family: "Share Tech Mono"; font.pixelSize: 9; font.letterSpacing: 2
            }
            Row {
                id: tickRow
                x: 14; y: 22
                spacing: 3
                Repeater {
                    model: src.ticks
                    Item {
                        id: tk
                        required property bool gap
                        required property int index
                        readonly property bool newest: index === src.ticks.count - 1
                        width: gap ? 8 : 6
                        height: 12
                        Rectangle {
                            visible: !tk.gap
                            width: 6
                            anchors.bottom: parent.bottom
                            height: 12
                            color: tk.newest ? Theme.c("#fe8019") : Theme.c("#ffffff")
                            transform: Scale { id: tkS; origin.y: 12; yScale: 1 }
                            Component.onCompleted: tkPop.start()
                            SequentialAnimation {
                                id: tkPop
                                NumberAnimation { target: tkS; property: "yScale"; from: 0.1; to: 1.5; duration: 70; easing.type: Easing.OutQuad }
                                NumberAnimation { target: tkS; property: "yScale"; to: 1; duration: 160; easing.type: Easing.OutBack; easing.overshoot: 3 }
                            }
                        }
                    }
                }
                Rectangle {
                    width: 2; height: 12
                    color: Theme.c("#fe8019")
                    SequentialAnimation on opacity {
                        running: src.typing
                        loops: Animation.Infinite
                        NumberAnimation { to: 0; duration: 0 }
                        PauseAnimation { duration: 400 }
                        NumberAnimation { to: 1; duration: 0 }
                        PauseAnimation { duration: 400 }
                    }
                }
            }
        }

        Repeater {
            model: src.combos
            Item {
                id: cb
                required property string keys
                required property int times
                required property int index
                required property int sid
                readonly property var list: JSON.parse(keys)
                readonly property bool newest: index === src.combos.count - 1
                anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                width: caps.width
                height: 44
                opacity: newest ? 1 : 0.45 - (src.combos.count - 1 - index) * 0.08
                Behavior on opacity { NumberAnimation { duration: 200 } }

                property real enter: 0
                Component.onCompleted: enterAnim.start()
                NumberAnimation { id: enterAnim; target: cb; property: "enter"; from: 0; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 2.2 }
                onTimesChanged: bump.restart()
                onKeysChanged: bump.restart()
                SequentialAnimation {
                    id: bump
                    NumberAnimation { target: cb; property: "enter"; to: 1.12; duration: 60 }
                    NumberAnimation { target: cb; property: "enter"; to: 1; duration: 160; easing.type: Easing.OutBack }
                }
                transform: Translate { y: Math.round((1 - Math.min(1, cb.enter)) * 30) }
                scale: 0.85 + 0.15 * cb.enter

                Row {
                    id: caps
                    spacing: 6
                    anchors.verticalCenter: parent.verticalCenter
                    Repeater {
                        model: cb.list
                        Row {
                            id: capRow
                            required property string modelData
                            required property int index
                            spacing: 6
                            Text { textFormat: Text.PlainText
                                visible: capRow.index > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+"
                                color: Theme.c("#80ffffff")
                                font.family: "Share Tech Mono"; font.pixelSize: 14
                            }
                            Item {
                                readonly property bool main: capRow.index === cb.list.length - 1
                                width: Math.max(40, capText.implicitWidth + 24)
                                height: 40
                                Rectangle {
                                    anchors.fill: parent
                                    color: parent.main && cb.newest ? Theme.c("#ffffff") : Theme.c("#e6000000")
                                    border.width: 1
                                    border.color: Theme.c("#59ffffff")
                                }
                                Brackets { anchors.fill: parent; color: parent.main && cb.newest ? Theme.c("#fe8019") : Theme.c("#ffffff"); len: 8 }
                                Text { textFormat: Text.PlainText
                                    id: capText
                                    anchors.centerIn: parent
                                    text: capRow.modelData
                                    color: parent.main && cb.newest ? Theme.c("#000000") : Theme.c("#ffffff")
                                    font.family: "Share Tech Mono"; font.pixelSize: 15; font.letterSpacing: 1.5
                                }
                            }
                        }
                    }
                    Text { textFormat: Text.PlainText
                        visible: cb.times > 1
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×" + cb.times
                        color: Theme.c("#fe8019")
                        font.family: "Share Tech Mono"; font.pixelSize: 15
                    }
                }
            }
        }
    }

    Text { textFormat: Text.PlainText
        anchors.right: parent.right; anchors.rightMargin: 18
        anchors.bottom: parent.bottom; anchors.bottomMargin: 8
        visible: src.on && !src.tagHidden
        text: "KEYS // LIVE"
        color: Theme.c("#59ffffff")
        font.family: "Share Tech Mono"; font.pixelSize: 9; font.letterSpacing: 2
    }
}
