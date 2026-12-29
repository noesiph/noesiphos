#!/usr/bin/env python3
"""note.py - saves a quick note from the panel (NotePad.qml) into the Obsidian vault as plain Markdown.

  echo '{"kind": "new" | "today", "title": "...", "body": "..."}' | note.py

new    a new file in the vault's new-note folder (inbox/). Named after the title, else the first line.
today  added to the end of today's daily note under a "## HH:MM" heading; the note is made first if needed
       (from the daily template, when there is one).

Folders and names come from Obsidian's own settings (.obsidian/*.json). It only creates files or adds to the
end of one: nothing is ever overwritten. Prints the path it wrote, relative to the vault.
QS_VAULT picks another vault (for testing).
"""
import datetime, json, os, re, sys
from pathlib import Path

VAULT = Path(os.environ.get("QS_VAULT") or Path.home() / "notes")


def conf(name):
    try:
        d = json.loads((VAULT / ".obsidian" / name).read_text("utf-8"))
        return d if isinstance(d, dict) else {}
    except (OSError, ValueError):
        return {}


def moment(fmt, now):
    parts = {"YYYY": "%Y", "YY": "%y", "MMMM": "%B", "MMM": "%b", "MM": "%m", "DD": "%d", "dddd": "%A", "ddd": "%a",
             "HH": "%H", "mm": "%M", "ss": "%S"}
    return re.sub(r"\[([^\]]*)\]|" + "|".join(parts),
                  lambda m: m[1] if m[1] is not None else now.strftime(parts[m[0]]), fmt)


def file_name(title, body, now):
    name = title.strip()
    if not name:
        line = next((l for l in body.splitlines() if re.search(r"\w", l)), "")
        line = re.sub(r"^\s*(#+\s+|>\s*|[-*+]\s+|\d+\.\s+)*(\[.\]\s+)?", "", line)
        line = re.sub(r"\[\[([^\]|]*)(\|[^\]]*)?\]\]", r"\1", line)
        line = re.sub(r"\[([^\]]*)\]\([^)]*\)", r"\1", line)
        name = re.sub(r"[*`~=]+", "", line).strip()
        if len(name) > 60:
            name = name[:60].rsplit(" ", 1)[0]
    name = re.sub(r'[\\/:*?"<>|#^\[\]\x00-\x1f]+', " ", name)
    name = re.sub(r"\s+", " ", name).strip(" .")
    while len(name.encode()) > 200:
        name = name[:-1]
    return name.strip() or now.strftime("%Y-%m-%d %H%M")


def inside(folder):
    p = (VAULT / (folder or "").strip("/")).resolve()
    if VAULT.resolve() not in (p, *p.parents):
        sys.exit("that folder is outside the vault")
    return p


def new(title, body, now):
    app = conf("app.json")
    folder = inside(app.get("newFileFolderPath", "") if app.get("newFileLocation") == "folder" else "")
    folder.mkdir(parents=True, exist_ok=True)
    name = file_name(title, body, now)
    for n in range(1, 1000):
        path = folder / (f"{name}.md" if n == 1 else f"{name} {n}.md")
        try:
            with open(path, "x", encoding="utf-8") as f:
                f.write(body)
            return path
        except FileExistsError:
            continue
    sys.exit("too many notes with that name")


def today(title, body, now):
    c = conf("daily-notes.json")
    name = moment(c.get("format") or "YYYY-MM-DD", now)
    path = inside(c.get("folder")) / f"{name}.md"
    path.parent.mkdir(parents=True, exist_ok=True)
    try:
        with open(path, "x", encoding="utf-8") as f:
            f.write(template(c.get("template"), path.stem, now))
    except FileExistsError:
        pass
    old = path.read_text("utf-8")
    gap = "" if not old.strip() else "\n" if old.endswith("\n") else "\n\n"
    head = "## " + now.strftime("%H:%M") + (" " + " ".join(title.split()) if title.strip() else "")
    with open(path, "a", encoding="utf-8") as f:
        f.write(gap + head + "\n" + body)
    return path


def template(rel, title, now):
    if not rel:
        return ""
    try:
        t = (VAULT / (rel if rel.endswith(".md") else rel + ".md")).read_text("utf-8")
    except OSError:
        return ""
    t = re.sub(r"\{\{\s*title\s*\}\}", lambda m: title, t)
    return re.sub(r"\{\{\s*(date|time)(?::([^}]*))?\s*\}\}",
                  lambda m: moment((m[2] or ("YYYY-MM-DD" if m[1] == "date" else "HH:mm")).strip(), now), t)


if __name__ == "__main__":
    d = json.load(sys.stdin)
    if not VAULT.is_dir():
        sys.exit(f"no vault at {VAULT}")
    text = re.sub(r"^(\s*\n)+", "", d.get("body", "").replace("\r\n", "\n"))
    text = text.rstrip() + "\n" if text.strip() else ""
    if not text and not d.get("title", "").strip():
        sys.exit("nothing to save")
    try:
        out = (today if d.get("kind") == "today" else new)(d.get("title", ""), text, datetime.datetime.now())
    except OSError as e:
        sys.exit(f"could not save: {e.strerror}")
    print(out.relative_to(VAULT.resolve()))
