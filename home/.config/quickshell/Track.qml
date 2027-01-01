pragma Singleton
import Quickshell

Singleton {
    function line(s) { return (s || "").replace(/\s+/g, " ").trim() }
    function time(s) {
        const t = Math.max(0, Math.floor(s || 0)), two = n => String(n).padStart(2, "0")
        return (t >= 3600 ? Math.floor(t / 3600) + ":" + two(Math.floor(t / 60) % 60) : Math.floor(t / 60)) + ":" + two(t % 60)
    }
}
