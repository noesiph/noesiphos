import QtQuick
import Quickshell
import QtMultimedia

Scope {
    id: sfx

    property string dir: Quickshell.shellPath("sfx")
    property real volume: 1.0
    property bool navOn: true
    property bool uiOn: true
    property bool notifOn: true

    readonly property var sounds: ({
        tick: 3, click: 3, detent: 3,
        toggle_on: 1, toggle_off: 1, open: 1, close: 1, confirm: 1, error: 1,
        shutter: 1, rec_start: 1, rec_stop: 1, notif: 1
    })
    readonly property var category: ({ tick: "nav", detent: "nav", notif: "notif" })

    property var players: ({})
    property var turn: ({})
    property double lastAt: 0

    Component {
        id: effect
        SoundEffect {}
    }

    Component.onCompleted: {
        const v = "?v=" + Date.now()
        const p = {}
        for (const name in sounds) {
            const n = sounds[name]
            p[name] = []
            for (let i = 0; i < n; i++) {
                const file = sfx.dir + "/ef_" + name + (n > 1 ? i : "") + ".wav"
                p[name].push(effect.createObject(sfx, { source: "file://" + file + v }))
            }
        }
        players = p
    }

    function play(name, gain) {
        const list = players[name]
        if (!list || list.length === 0) return
        const cat = category[name] || "ui"
        if ((cat === "nav" && !navOn) || (cat === "ui" && !uiOn) || (cat === "notif" && !notifOn)) return
        const i = (turn[name] || 0) % list.length
        turn[name] = i + 1
        list[i].volume = Math.max(0, Math.min(1, volume * (gain === undefined ? 1 : gain)))
        list[i].play()
        lastAt = Date.now()
    }
}
