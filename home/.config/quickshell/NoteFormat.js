.pragma library

const DARK = { dim: "#73ffffff", ink: "#ffffff", acc: "#fe8019", soft: "#b3ffffff", code: "#d9ffffff", codeBg: "#262626" }
const LIGHT = { dim: "#87000000", ink: "#000000", acc: "#af3a03", soft: "#bf000000", code: "#e0000000", codeBg: "#e0e0e0" }
let C = DARK

function esc(s) { return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;") }
function col(c, s, style) { return "<span style=\"color:" + c + ";" + (style || "") + "\">" + esc(s) + "</span>" }

const INLINE = /(`+)(.+?)\1|\*\*(.+?)\*\*|~~(.+?)~~|==(.+?)==|\[\[(.+?)\]\]|\[([^\]]*)\]\(([^)]*)\)|https?:\/\/\S+|\*([^*\s](?:[^*]*[^*\s])?)\*|(^|\s)(#[\w\/\-À-￿]*[A-Za-z_À-￿][\w\/\-À-￿]*)/g

function inline(s) {
    let out = "", last = 0
    INLINE.lastIndex = 0
    for (let m; (m = INLINE.exec(s)) !== null;) {
        out += esc(s.slice(last, m.index))
        last = m.index + m[0].length
        if (m[1]) out += col(C.dim, m[1]) + col(C.code, m[2], "background-color:" + C.codeBg + ";") + col(C.dim, m[1])
        else if (m[3]) out += col(C.dim, "**") + col(C.ink, m[3], "font-weight:700;") + col(C.dim, "**")
        else if (m[4]) out += col(C.dim, "~~") + col(C.dim, m[4], "text-decoration:line-through;") + col(C.dim, "~~")
        else if (m[5]) out += col(C.dim, "==") + col("#000000", m[5], "background-color:#fabd2f;") + col(C.dim, "==")
        else if (m[6]) out += col(C.dim, "[[") + col(C.acc, m[6]) + col(C.dim, "]]")
        else if (m[7] !== undefined) out += col(C.dim, "[") + col(C.acc, m[7]) + col(C.dim, "](" + m[8] + ")")
        else if (m[9]) out += col(C.dim, "*") + col(C.ink, m[9], "font-style:italic;") + col(C.dim, "*")
        else if (m[11]) out += esc(m[10]) + col(C.acc, m[11])
        else out += col(C.acc, m[0])
    }
    return out + esc(s.slice(last))
}

function html(text, light) {
    C = light ? LIGHT : DARK
    let code = false
    const out = text.split("\n").map(l => {
        let h, m
        if (/^\s*```/.test(l)) { code = !code; h = col(C.dim, l) }
        else if (code) h = col(C.soft, l)
        else if ((m = /^(#{1,6}\s+)(.*)$/.exec(l))) h = col(C.dim, m[1]) + col(C.ink, m[2], "font-weight:700;")
        else if ((m = /^(\s*>\s?)(.*)$/.exec(l))) h = col(C.acc, m[1]) + "<span style=\"color:" + C.soft + ";\">" + inline(m[2]) + "</span>"
        else if (/^\s*([-*_])(\s*\1){2,}\s*$/.test(l)) h = col(C.dim, l)
        else if ((m = /^(\s*(?:[-*+]|\d+[.)])\s+)(\[[xX]\]\s+)(.*)$/.exec(l))) h = col(C.acc, m[1] + m[2]) + col(C.dim, m[3], "text-decoration:line-through;")
        else if ((m = /^(\s*(?:[-*+]|\d+[.)])\s+(?:\[.\]\s+)?)(.*)$/.exec(l))) h = col(C.acc, m[1]) + inline(m[2])
        else h = inline(l)
        return l === "" ? "<p style=\"-qt-paragraph-type:empty;margin:0;\"><br/></p>" : "<p style=\"margin:0;white-space:pre-wrap;\">" + h + "</p>"
    })
    return "<html><body style=\"color:" + C.ink + ";\">" + out.join("") + "</body></html>"
}

function onEnter(line, col) {
    const m = /^(\s*)(?:([-*+])(\s+)(\[.\]\s+)?|(\d+)([.)])(\s+)|(>\s?))/.exec(line)
    if (!m || col < m[0].length) return null
    if (line.slice(m[0].length).trim() === "") return { clear: line.length }
    if (m[2]) return { next: m[1] + m[2] + m[3] + (m[4] ? "[ ] " : "") }
    if (m[5]) return { next: m[1] + (parseInt(m[5]) + 1) + m[6] + m[7] }
    return { next: m[1] + m[8] }
}
function isList(line) { return /^\s*([-*+]|\d+[.)])\s/.test(line) }
