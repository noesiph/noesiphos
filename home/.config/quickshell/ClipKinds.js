.pragma library

const CMD = /^(\$ |#!)|^(sudo|git|pacman|paru|yay|systemctl|journalctl|hyprctl|qs|npm|npx|pnpm|pip|pipx|python3?|node|cargo|docker|ssh|scp|rsync|curl|wget|chmod|chown|mkdir|grep|sed|awk|ffmpeg|adb|scrcpy|pactl|wpctl|flatpak|makepkg)\s+\S/

function kind(text) {
    const t = text.trim()
    if (t === "") return "text"
    const lines = t.split("\n").map(l => l.trim()).filter(l => l !== "")

    if (lines.every(isLink)) return "link"
    if (lines.every(isPath)) return "file"
    return isCode(t, lines) ? "code" : "text"
}

function isLink(l) {
    if (/\s/.test(l)) return false
    return /^(https?|ftp):\/\/\S+$/i.test(l) || /^(mailto|magnet):\S+$/i.test(l) || /^www\.\S+\.\S+$/i.test(l)
        || /^([a-z0-9-]+\.)+(com|org|net|io|dev|gg|be|id|me|tv|app|edu|gov)(\/\S*)?$/i.test(l)
}

function isPath(l) {
    return /^file:\/\//.test(l) || (/^(~\/|\/[^\/\s]+\/)/.test(l) && !/\s-{1,2}\w|[|;<>]/.test(l))
}

function isCode(t, lines) {
    if (CMD.test(t) && !/[.!?]$/.test(lines[0])) return true
    if (/^[{\[]/.test(t) && /"[^"]*"\s*:/.test(t)) return true
    if (/<\/[a-z][\w-]*>|^<(!doctype|\?xml)/i.test(t)) return true
    if (/^\s*(async )?(def|function|fn|func)\s+[\w.:]+\s*\(/m.test(t)) return true
    let n = 0
    for (const l of lines) {
        if (/[{}]$/.test(l) || /[=()\]].*;$/.test(l) || /^[})\]]+[,;)]*$/.test(l)) n++
        if (/^(const|let|var|property|local|function|def|class|import|from|return|export|#include|if|for|while|elif|else)\b.*[=(){}:;"'<]/.test(l)) n++
        if (/^[\w.\[\]]+\s*[-+]?=\s*\S/.test(l)) n++
        if (/=>|==|!=|&&|\|\||::|\$\{|\w\(\)|\w\.\w+\(/.test(l)) n++
    }
    return n >= 2 && n >= lines.length * 0.4
}
