#!/usr/bin/env python3
import os
import sys
from PIL import Image, ImageDraw, ImageFont

W, H = (int(sys.argv[1]), int(sys.argv[2])) if len(sys.argv) > 2 else (1920, 1080)
HERE = sys.argv[3] if len(sys.argv) > 3 else os.path.dirname(os.path.abspath(__file__))
FONT = os.environ.get("NOESIPH_FONT") or os.path.expanduser("~/.local/share/fonts/ShareTechMono-Regular.ttf")
BASE = (14, 14, 14)
ORANGE = (254, 128, 25)
LINE = (68, 68, 68)
WIRE = (150, 150, 150)

MENU_W, MENU_H = 520, 196
MENU_X, MENU_Y = W // 2 - MENU_W // 2, H // 2 - 70
TITLE_W, TITLE_H = 420, 120
TITLE_X, TITLE_Y = W // 2 - TITLE_W // 2, MENU_Y - 70 - TITLE_H

GLYPHS = {
    "N": ["10001", "10001", "11001", "10101", "10011", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
}


def font(size):
    return ImageFont.truetype(FONT, size)


def spaced(d, xy, text, size, fill, spacing=2, anchor_right=False):
    f = font(size)
    widths = [f.getlength(c) + spacing for c in text]
    x, y = xy
    if anchor_right:
        x -= sum(widths)
    for c, w in zip(text, widths):
        d.text((x, y), c, font=f, fill=fill)
        x += w


def brackets(d, x, y, w, h, color, ln=12, t=2):
    for (cx, cy, sx, sy) in [(x, y, 1, 1), (x + w - 1, y, -1, 1), (x, y + h - 1, 1, -1), (x + w - 1, y + h - 1, -1, -1)]:
        d.rectangle([min(cx, cx + sx * (ln - 1)), min(cy, cy + sy * (t - 1)), max(cx, cx + sx * (ln - 1)), max(cy, cy + sy * (t - 1))], fill=color)
        d.rectangle([min(cx, cx + sx * (t - 1)), min(cy, cy + sy * (ln - 1)), max(cx, cx + sx * (t - 1)), max(cy, cy + sy * (ln - 1))], fill=color)


def box(d, x, y, w, h, tag=None):
    d.rectangle([x, y, x + w - 1, y + h - 1], fill=(0, 0, 0), outline=LINE)
    brackets(d, x - 1, y - 1, w + 2, h + 2, (255, 255, 255))
    if tag:
        spaced(d, (x, y - 18), tag, 11, (150, 150, 150), 2)


def dot_text(d, cx, y, text, dot=6, gap=2, off=(26, 26, 26)):
    cell = dot + gap
    cw = 5 * cell - gap
    total = len(text) * (cw + cell) - cell
    x0 = cx - total // 2
    for i, ch in enumerate(text):
        rows = GLYPHS[ch]
        for r in range(7):
            for c in range(5):
                px, py = x0 + i * (cw + cell) + c * cell, y + r * cell
                d.rectangle([px, py, px + dot - 1, py + dot - 1], fill=(255, 255, 255) if rows[r][c] == "1" else off)
    return 7 * cell - gap


def background():
    img = Image.new("RGB", (W, H), BASE)
    d = ImageDraw.Draw(img)
    g = (52, 52, 52)
    for x in range(48, W, 96):
        for y in range(48, H, 96):
            d.rectangle([x - 3, y, x + 3, y], fill=g)
            d.rectangle([x, y - 3, x, y + 3], fill=g)
    d.line([(0, 402), (W, 402)], fill=(70, 42, 20))
    cy = MENU_Y + MENU_H // 2
    d.rectangle([0, cy - 1, MENU_X - 2, cy], fill=WIRE)
    d.rectangle([MENU_X + MENU_W + 1, cy - 1, W, cy], fill=WIRE)
    d.rectangle([W // 2 - 1, TITLE_Y + TITLE_H, W // 2, MENU_Y - 2], fill=WIRE)
    box(d, TITLE_X, TITLE_Y, TITLE_W, TITLE_H, "B-01  //  SYS")
    th = dot_text(d, W // 2, TITLE_Y + 24, "NOESIPH")
    spaced(d, (W // 2 - 118, TITLE_Y + 24 + th + 12), "SELECT  A  SYSTEM  TO  BOOT", 12, (170, 170, 170), 3)
    spaced(d, (MENU_X, MENU_Y - 18), "B-02  //  BOOT", 11, (150, 150, 150), 2)
    hud = (130, 130, 130)
    spaced(d, (28, 20), "NOESIPH//OS    SYS.BOOT", 12, hud, 2)
    spaced(d, (W - 28, 20), "GRUB 2.16    UEFI    X86_64", 12, hud, 2, anchor_right=True)
    spaced(d, (28, H - 34), "UP/DOWN SELECT    ENTER BOOT    E EDIT    C CONSOLE", 12, hud, 2)
    spaced(d, (W - 28, H - 34), "NO SIGNAL LOSS", 12, hud, 2, anchor_right=True)
    img.save(os.path.join(HERE, "background.png"))
    return img


def nine(prefix, fill, line, corner, ln):
    c = ln
    pieces = {}
    for name in ["nw", "ne", "sw", "se"]:
        im = Image.new("RGBA", (c, c), fill)
        d = ImageDraw.Draw(im)
        right, bottom = "e" in name, "s" in name
        d.line([(0, c - 1 if bottom else 0), (c - 1, c - 1 if bottom else 0)], fill=line)
        d.line([(c - 1 if right else 0, 0), (c - 1 if right else 0, c - 1)], fill=line)
        bx = c - 2 if right else 0
        by = c - 2 if bottom else 0
        d.rectangle([0, by, c - 1, by + 1], fill=corner)
        d.rectangle([bx, 0, bx + 1, c - 1], fill=corner)
        pieces[name] = im
    for name, size in [("n", (1, c)), ("s", (1, c)), ("e", (c, 1)), ("w", (c, 1))]:
        im = Image.new("RGBA", size, fill)
        d = ImageDraw.Draw(im)
        if name == "n": d.point((0, 0), fill=line)
        if name == "s": d.point((0, c - 1), fill=line)
        if name == "w": d.point((0, 0), fill=line)
        if name == "e": d.point((c - 1, 0), fill=line)
        pieces[name] = im
    pieces["c"] = Image.new("RGBA", (1, 1), fill)
    for k, im in pieces.items():
        im.save(os.path.join(HERE, f"{prefix}_{k}.png"))


def preview(bg):
    img = bg.copy()
    d = ImageDraw.Draw(img)
    d.rectangle([MENU_X, MENU_Y, MENU_X + MENU_W - 1, MENU_Y + MENU_H - 1], fill=(0, 0, 0), outline=LINE)
    brackets(d, MENU_X, MENU_Y, MENU_W, MENU_H, (255, 255, 255))
    items = ["ARCH LINUX", "WINDOWS", "UEFI FIRMWARE SETTINGS"]
    for i, t in enumerate(items):
        y = MENU_Y + 20 + i * 54
        if i == 0:
            d.rectangle([MENU_X + 20, y, MENU_X + MENU_W - 21, y + 43], fill=(255, 255, 255))
            brackets(d, MENU_X + 20, y, MENU_W - 40, 44, ORANGE, ln=8)
        spaced(d, (MENU_X + 40, y + 12), t, 16, (0, 0, 0) if i == 0 else (176, 176, 176), 3)
    spaced(d, (MENU_X, MENU_Y + MENU_H + 18), "AUTO BOOT IN 5 S", 12, (130, 130, 130), 3)
    d.rectangle([MENU_X, MENU_Y + MENU_H + 40, MENU_X + MENU_W - 1, MENU_Y + MENU_H + 41], fill=(51, 51, 51))
    d.rectangle([MENU_X, MENU_Y + MENU_H + 40, MENU_X + int(MENU_W * 0.6), MENU_Y + MENU_H + 41], fill=ORANGE)
    img.save(os.path.join(HERE, "preview.png"))


if __name__ == "__main__":
    bg = background()
    nine("menu", (0, 0, 0, 255), LINE + (255,), (255, 255, 255, 255), 12)
    nine("select", (255, 255, 255, 255), (255, 255, 255, 255), ORANGE + (255,), 8)
    nine("term", (0, 0, 0, 0), (0, 0, 0, 0), (0, 0, 0, 0), 4)
    preview(bg)
    print("ok")
