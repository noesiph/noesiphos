.pragma library

const FUNCS = { sqrt: Math.sqrt, abs: Math.abs, round: Math.round }

function lex(s) {
    const out = []
    const re = /\s*(?:(\d[\d.,]*|[.,]\d+)|([a-z]+)|(\*\*|[-+*\/^%()!×÷−]))/gy
    let last = 0, m
    s = s.toLowerCase().trim()
    while (last < s.length) {
        re.lastIndex = last
        m = re.exec(s)
        if (!m) return null
        last = re.lastIndex
        if (m[1]) {
            let n = m[1]
            if (/^\d{1,3}(,\d{3})+(\.\d+)?$/.test(n)) n = n.replace(/,/g, "")
            else if (/^\d{1,3}(\.\d{3}){2,}(,\d+)?$/.test(n)) n = n.replace(/\./g, "").replace(",", ".")
            else n = n.replace(",", ".")
            if (!/^(\d+\.?\d*|\.\d+)$/.test(n)) return null
            out.push({ t: "n", v: parseFloat(n), s: m[1] })
        } else if (m[2]) {
            let w = m[2]
            if (w.charAt(0) === "x" && w.length > 1) { out.push({ t: "*" }); w = w.slice(1) }
            if (w === "x" || w === "of") out.push({ t: "*" })
            else if (w === "pi") out.push({ t: "n", v: Math.PI, s: "pi" })
            else if (FUNCS.hasOwnProperty(w)) out.push({ t: "f", v: w })
            else return null
        } else out.push({ t: ({ "×": "*", "÷": "/", "−": "-", "**": "^" })[m[3]] || m[3] })
    }
    return out
}

function run(toks) {
    let i = 0
    const at = t => i < toks.length && toks[i].t === t
    const startsValue = k => k < toks.length && (toks[k].t === "n" || toks[k].t === "(" || toks[k].t === "f")
    const fail = () => { throw new Error("not a sum") }

    function sum() {
        let a = product()
        while (at("+") || at("-")) {
            const sign = toks[i++].t === "+" ? 1 : -1
            const b = product()
            a = { v: a.v + sign * (b.pct ? a.v * b.v : b.v) }
        }
        return a
    }
    function product() {
        let a = unary()
        for (;;) {
            if (at("*")) { i++; a = { v: a.v * unary().v } }
            else if (at("/")) { i++; a = { v: a.v / unary().v } }
            else if (at("%")) { i++; a = { v: a.v % unary().v } }
            else if (startsValue(i) && !(toks[i - 1].t === "n" && toks[i].t === "n" && toks[i].s !== "pi")) a = { v: a.v * power().v }
            else return a
        }
    }
    function unary() {
        if (at("-")) { i++; const a = unary(); return { v: -a.v, pct: a.pct } }
        if (at("+")) { i++; return unary() }
        return power()
    }
    function power() {
        const a = postfix()
        if (!at("^")) return a
        i++
        return { v: Math.pow(a.v, unary().v) }
    }
    function postfix() {
        let a = atom()
        for (;;) {
            if (at("!")) {
                i++
                if (a.v < 0 || a.v > 170 || a.v !== Math.floor(a.v)) fail()
                let r = 1
                for (let k = 2; k <= a.v; k++) r *= k
                a = { v: r }
            } else if (at("%") && !startsValue(i + 1)) { i++; a = { v: a.v / 100, pct: true } }
            else return a
        }
    }
    function atom() {
        if (at("n")) return { v: toks[i++].v }
        if (at("(")) {
            i++
            const a = sum()
            if (at(")")) i++; else if (i < toks.length) fail()
            return { v: a.v }
        }
        if (at("f")) { const f = toks[i++].v; return { v: FUNCS[f](postfix().v) } }
        return fail()
    }
    const r = sum()
    if (i < toks.length) fail()
    return r.v
}

function group(s) {
    if (s.indexOf("e") >= 0) return s
    const p = s.split(".")
    return p[0].replace(/\B(?=(\d{3})+$)/g, ",") + (p.length > 1 ? "." + p[1] : "")
}

function calc(text) {
    const sum = text.trim().replace(/^=\s*|\s*=$/g, "")
    const toks = lex(sum)
    if (!toks) return null
    while (toks.length && ["+", "-", "*", "/", "^", "(", "f"].indexOf(toks[toks.length - 1].t) >= 0) toks.pop()
    if (!toks.some(k => k.t === "n") || !toks.some((k, n) => k.t === "f" || (n > 0 && k.t !== "n" && k.t !== ")" && k.t !== "("))) return null
    let v
    try { v = run(toks) } catch (e) { return null }
    if (!isFinite(v)) return null
    const value = Number.isSafeInteger(v) ? String(v)
                : Math.abs(v) > 9e15 ? Number(v.toPrecision(10)).toExponential() : String(Number(v.toPrecision(12)))
    return { expr: sum, value: value, shown: group(value) }
}
