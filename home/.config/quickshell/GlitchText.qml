import QtQuick

Text { textFormat: Text.PlainText
    id: gt
    property string target: ""
    property bool run: true
    property int ms: 420
    readonly property string pool: "!<>-_\\/[]{}=+*^?#01ABCDEFXZ"

    color: Theme.c("#ffffff")
    font.family: "Share Tech Mono"
    font.pixelSize: 11
    font.letterSpacing: 1.5
    text: target

    property int step: 0
    readonly property int steps: Math.max(1, Math.round(ms / 35))
    function start() { if (!run) return; step = 0; tick.restart() }
    onTargetChanged: start()
    onRunChanged: start()
    Component.onCompleted: start()

    Timer {
        id: tick
        interval: 35
        repeat: true
        onTriggered: {
            gt.step++
            const done = Math.floor(gt.target.length * gt.step / gt.steps)
            let s = gt.target.slice(0, done)
            for (let i = done; i < gt.target.length; i++)
                s += gt.target.charAt(i) === " " ? " " : gt.pool.charAt(Math.floor(Math.random() * gt.pool.length))
            gt.text = s
            if (gt.step >= gt.steps) { stop(); gt.text = gt.target }
        }
    }
}
