import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Mpris

Scope {
    id: ss

    // Settings
    property int maxWidth: 560
    property int minWidth: 120
    property int inset: 70
    property int lingerMs: 3000
    property var notMusic: /firefox|librewolf|zen|mozilla|chrom|brave|vivaldi|opera|edge|mpv|vlc|celluloid|plasma-browser/i

    // Input
    property bool hidden: false

    readonly property var playing: Mpris.players.values.find(p => p.isPlaying && p.trackTitle && !notMusic.test(p.identity + " " + p.dbusName)) || null
    property var player: null
    onPlayingChanged: { if (playing) { player = playing; linger.stop() } else if (player) linger.restart() }
    Component.onCompleted: if (playing) player = playing
    Timer { id: linger; interval: ss.lingerMs; onTriggered: ss.player = null }

    readonly property bool stripOn: Settings.o.songStrip && player !== null && !hidden
    readonly property bool timed: !!player && player.positionSupported && player.lengthSupported && player.length > 0
    property string title: ""
    property string artist: ""
    readonly property string nowTitle: player ? Track.line(player.trackTitle) : ""
    readonly property string nowArtist: player ? Track.line(player.trackArtist) : ""
    onNowTitleChanged: if (nowTitle) title = nowTitle
    onNowArtistChanged: if (player) artist = nowArtist
    onPlayerChanged: if (player) { title = nowTitle; artist = nowArtist }

    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: ss.stripOn && ss.timed && ss.playing !== null
        onTriggered: ss.player.positionChanged()
    }

    PanelWindow {
        id: win
        visible: ss.stripOn || body.p > 0.01
        anchors { bottom: true; left: true; right: true }
        implicitHeight: Math.max(14, Settings.o.hlGapsOut)
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "song"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        mask: Region { item: body }

        Item {
            id: body
            x: ss.inset
            width: Math.max(ss.minWidth, line.width)
            height: parent.height
            property real p: ss.stripOn ? 1 : 0
            Behavior on p { NumberAnimation { duration: ss.stripOn ? Motion.openMs : Motion.closeMs; easing.type: Motion.fade } }
            opacity: p
            transform: Translate { y: (1 - body.p) * body.height }

            Item {
                id: line
                width: t2.x + t2.width
                height: parent.height
                Text {
                    id: t1
                    anchors { baseline: parent.bottom; baselineOffset: -4 }
                    width: Math.min(implicitWidth, ss.maxWidth * 0.65)
                    text: ss.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.c("#e6ffffff")
                    font.family: "Nunito"; font.weight: Font.Bold; font.pixelSize: 10
                }
                Text {
                    id: t2
                    x: t1.width + 7
                    anchors { baseline: parent.bottom; baselineOffset: -4 }
                    width: Math.min(implicitWidth, ss.maxWidth * 0.35)
                    text: ss.artist
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.c("#80ffffff")
                    font.family: "Nunito"; font.weight: Font.DemiBold; font.pixelSize: 10
                }
            }
            Rectangle {
                id: bar
                anchors.bottom: parent.bottom
                width: parent.width; height: 1
                color: Theme.c("#33ffffff")
                Rectangle {
                    height: 1
                    width: ss.timed ? Math.round(parent.width * Math.max(0, Math.min(1, ss.player.position / ss.player.length))) : 0
                    color: Theme.c("#e6ffffff")
                }
            }
            WheelHandler {
                property real acc: 0
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: e => {
                    acc += e.angleDelta.y * (Settings.o.scrollReverse ? -1 : 1)
                    const n = Math.trunc(acc / 120)
                    if (n === 0 || !ss.timed || !ss.player.canSeek) return
                    acc -= n * 120
                    ss.player.position = Math.max(0, Math.min(ss.player.length - 1, ss.player.position + n * 5))
                }
            }
        }
    }
}
