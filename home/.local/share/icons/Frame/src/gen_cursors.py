#!/usr/bin/env python3
"""Frame - a monochrome, square-cornered cursor theme that matches the Quickshell panel.

Black shapes with a crisp white outline (like the panel boxes), sharp corners, and a faint
dark halo so the pointer still reads on white pages. The busy cursors are a square ring with
a white segment sweeping round it, like the volume meter on the cursor ring.

Run it again after changing anything:  python3 gen_cursors.py
It writes ../cursors/ (XCursor files + the usual alias names) and ../preview.png.
"""

import math
import os
import struct

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "cursors")
SIZES = [24, 32, 48, 64]
SS = 4
OUTLINE = 1.0
HALO = 1.0
HALO_ALPHA = 0.35
FRAMES = 16
DELAY = 55
PREVIEW = 24


# Shapes
def rot(pts, deg, c=(16, 16)):
    a = math.radians(deg)
    ca, sa = math.cos(a), math.sin(a)
    return [(c[0] + (x - c[0]) * ca - (y - c[1]) * sa, c[1] + (x - c[0]) * sa + (y - c[1]) * ca) for x, y in pts]


def R(x0, y0, x1, y1):
    return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]


ARROW = [(4, 3), (4, 24.5), (9.2, 19.6), (13, 28.2), (16.6, 26.6), (12.9, 18.2), (19.6, 18.2)]


def double_arrow(deg):
    shaft = R(15, 8, 17, 24)
    up = [(16, 3), (10.5, 9.5), (21.5, 9.5)]
    dn = [(16, 29), (10.5, 22.5), (21.5, 22.5)]
    return [rot(p, deg) for p in (shaft, up, dn)]


def ring(x0, y0, x1, y1, t):
    return R(x0, y0, x1, y1), R(x0 + t, y0 + t, x1 - t, y1 - t)


def brackets(x0, y0, x1, y1, arm, t):
    out = []
    for cx, cy, sx, sy in ((x0, y0, 1, 1), (x1, y0, -1, 1), (x1, y1, -1, -1), (x0, y1, 1, -1)):
        out.append(R(min(cx, cx + sx * arm), min(cy, cy + sy * t), max(cx, cx + sx * arm), max(cy, cy + sy * t)))
        out.append(R(min(cx, cx + sx * t), min(cy, cy + sy * arm), max(cx, cx + sx * t), max(cy, cy + sy * arm)))
    return out


C = {}
C["default"] = dict(polys=[ARROW], hot=(4, 3))
C["pointer"] = dict(polys=brackets(5.5, 5.5, 26.5, 26.5, 6, 2.4) + [R(14, 14, 18, 18)], hot=(16, 16))
C["text"] = dict(polys=[R(15, 6.5, 17, 25.5), R(11.5, 5, 20.5, 7.4), R(11.5, 24.6, 20.5, 27)], hot=(16, 16))
C["crosshair"] = dict(polys=[R(15, 3.5, 17, 12), R(15, 20, 17, 28.5), R(3.5, 15, 12, 17), R(20, 15, 28.5, 17),
                             R(15, 15, 17, 17)], hot=(16, 16))
o, h = ring(7, 7, 25, 25, 3.2)
C["wait"] = dict(polys=[o], holes=[h], hot=(16, 16), spin=((7, 7, 25, 25), 3.2))
o2, h2 = ring(17.5, 19.5, 29, 31, 2.6)
C["progress"] = dict(polys=[ARROW, o2], holes=[h2], hot=(4, 3), spin=((17.5, 19.5, 29, 31), 2.6))
o, h = ring(7, 7, 25, 25, 3)
slash = rot(R(14.6, 6, 17.4, 26), 45)
C["not-allowed"] = dict(polys=[o, slash], holes=[h], hot=(16, 16))
C["move"] = dict(polys=[R(15, 7, 17, 25), R(7, 15, 25, 17),
                        [(16, 3), (11.5, 8.5), (20.5, 8.5)], [(16, 29), (11.5, 23.5), (20.5, 23.5)],
                        [(3, 16), (8.5, 11.5), (8.5, 20.5)], [(29, 16), (23.5, 11.5), (23.5, 20.5)]], hot=(16, 16))
C["ns-resize"] = dict(polys=double_arrow(0), hot=(16, 16))
C["ew-resize"] = dict(polys=double_arrow(90), hot=(16, 16))
C["nwse-resize"] = dict(polys=double_arrow(-45), hot=(16, 16))
C["nesw-resize"] = dict(polys=double_arrow(45), hot=(16, 16))
C["grab"] = dict(polys=brackets(4, 4, 28, 28, 6.5, 2.6), hot=(16, 16))
C["grabbing"] = dict(polys=brackets(7, 7, 25, 25, 5, 2.6) + [R(14, 14, 18, 18)], hot=(16, 16))
o3, h3 = ring(18, 20, 28, 30, 2.4)
C["help"] = dict(polys=[ARROW, o3], holes=[h3], accent=[R(21.6, 23.6, 24.4, 26.4)], hot=(4, 3))
o, h = ring(4, 4, 21, 21, 2.8)
handle = rot(R(23, 14.5, 30, 17.5), 45, (20, 20))
C["zoom-in"] = dict(polys=[o, handle], holes=[h], accent=[R(9, 11.8, 16, 13.2), R(11.8, 9, 13.2, 16)], hot=(12.5, 12.5))
C["zoom-out"] = dict(polys=[o, handle], holes=[h], accent=[R(9, 11.8, 16, 13.2)], hot=(12.5, 12.5))

ALIASES = {
    "default": ["left_ptr", "arrow", "top_left_arrow", "context-menu", "alias", "copy", "dnd-copy", "dnd-link",
                "link", "right_ptr", "draft", "x-cursor", "X_cursor", "pirate", "center_ptr"],
    "pointer": ["hand", "hand1", "hand2", "pointing_hand", "9d800788f1b08800ae810202380a0822",
                "e29285e634086352946a0e7090d73106"],
    "text": ["xterm", "ibeam", "vertical-text"],
    "crosshair": ["cross", "tcross", "cell", "plus", "color-picker", "cross_reverse", "diamond_cross", "target", "dotbox"],
    "wait": ["watch"],
    "progress": ["left_ptr_watch", "half-busy", "08e8e1c95fe2fc01f976f1e063a24ccd", "3ecb610c1bf2410f44200f48c40d3599"],
    "not-allowed": ["no-drop", "forbidden", "circle", "crossed_circle", "dnd-no-drop", "03b6e0fcb3499374a867c041f52298f0"],
    "move": ["fleur", "all-scroll", "size_all", "dnd-move", "4498f0e0c1937ffe01fd06f973665830",
             "9081237383d90e509aa00f00170e968f", "all-resize"],
    "ns-resize": ["n-resize", "s-resize", "row-resize", "v_double_arrow", "sb_v_double_arrow", "size_ver",
                  "top_side", "bottom_side", "00008160000006810000408080010102", "split_v", "double_arrow",
                  "sb_up_arrow", "sb_down_arrow", "up-arrow", "down-arrow"],
    "ew-resize": ["e-resize", "w-resize", "col-resize", "h_double_arrow", "sb_h_double_arrow", "size_hor",
                  "left_side", "right_side", "028006030e0e7ebffc7f7070c0600140", "split_h",
                  "sb_left_arrow", "sb_right_arrow"],
    "nwse-resize": ["nw-resize", "se-resize", "top_left_corner", "bottom_right_corner", "size_fdiag",
                    "c7088f0f3e6c8088236ef8e1e3e70000", "ul_angle", "lr_angle"],
    "nesw-resize": ["ne-resize", "sw-resize", "top_right_corner", "bottom_left_corner", "size_bdiag",
                    "fcf1c3c7cd4491d801f1e1c78f100000", "ur_angle", "ll_angle"],
    "grab": ["openhand", "fd_hand", "dnd-none"],
    "grabbing": ["closedhand", "dnd-drag"],
    "help": ["question_arrow", "whats_this", "left_ptr_help", "5c6cd98b3f3ebcb1f9c7f1c204630408",
             "d9ce0ab605698f320427677b458ad60b"],
    "zoom-in": ["zoom_in"],
    "zoom-out": ["zoom_out"],
}


# Drawing
def grow(mask, px):
    for _ in range(max(0, int(round(px)))):
        mask = mask.filter(ImageFilter.MaxFilter(3))
    return mask


def render(spec, size, frame=None):
    n = size * SS
    k = n / 32.0
    sc = lambda pts: [(x * k, y * k) for x, y in pts]

    shape = Image.new("L", (n, n), 0)
    d = ImageDraw.Draw(shape)
    for p in spec["polys"]:
        d.polygon(sc(p), fill=255)
    for p in spec.get("holes", []):
        d.polygon(sc(p), fill=0)

    accent = Image.new("L", (n, n), 0)
    da = ImageDraw.Draw(accent)
    for p in spec.get("accent", []):
        da.polygon(sc(p), fill=255)
    if spec.get("spin") and frame is not None:
        (x0, y0, x1, y1), t = spec["spin"]
        cx, cy = (x0 + x1) / 2 * k, (y0 + y1) / 2 * k
        rr = (x1 - x0) * k
        start = -90 + frame * 360.0 / FRAMES
        wedge = Image.new("L", (n, n), 0)
        ImageDraw.Draw(wedge).pieslice([cx - rr, cy - rr, cx + rr, cy + rr], start, start + 100, fill=255)
        inner = Image.new("L", (n, n), 0)
        ImageDraw.Draw(inner).rectangle([x0 * k, y0 * k, x1 * k, y1 * k], fill=255)
        ImageDraw.Draw(inner).rectangle([(x0 + t) * k, (y0 + t) * k, (x1 - t) * k, (y1 - t) * k], fill=0)
        sweep = np.minimum(np.asarray(wedge), np.asarray(inner))
        accent = Image.fromarray(np.maximum(np.asarray(accent), sweep))

    unit = SS * max(1.0, size / 24.0)
    outer = grow(shape, OUTLINE * unit)
    halo = grow(outer, HALO * unit)

    S, O, H, A = (np.asarray(m, dtype=np.float32) / 255 for m in (shape, outer, halo, accent))
    alpha = np.maximum(O, H * HALO_ALPHA)
    white = np.clip(O - S + A * S, 0, 1)
    rgb = np.where(alpha > 0, white / np.maximum(alpha, 1e-6), 0) * O
    img = np.dstack([rgb, rgb, rgb, alpha])
    big = Image.fromarray((np.clip(img, 0, 1) * 255).astype(np.uint8), "RGBA")
    pre = np.asarray(big, dtype=np.float32) / 255
    pre[..., :3] *= pre[..., 3:4]
    small = Image.fromarray((pre * 255).astype(np.uint8), "RGBA").resize((size, size), Image.BOX)
    return small


def to_xcursor_pixels(img):
    a = np.asarray(img, dtype=np.uint8)
    bgra = a[..., [2, 1, 0, 3]]
    return bgra.tobytes()


def write_xcursor(path, images):
    ntoc = len(images)
    pos = 16 + ntoc * 12
    toc, body = b"", b""
    for nom, w, h, xh, yh, delay, px in images:
        chunk = struct.pack("<9I", 36, 0xFFFD0002, nom, 1, w, h, xh, yh, delay) + px
        toc += struct.pack("<3I", 0xFFFD0002, nom, pos)
        pos += len(chunk)
        body += chunk
    with open(path, "wb") as f:
        f.write(struct.pack("<4s3I", b"Xcur", 16, 0x10000, ntoc) + toc + body)


def main():
    os.makedirs(OUT, exist_ok=True)
    for f in os.listdir(OUT):
        os.remove(os.path.join(OUT, f))
    previews = []
    for name, spec in C.items():
        images = []
        frames = range(FRAMES) if spec.get("spin") else [None]
        for size in SIZES:
            hx = min(size - 1, int(round(spec["hot"][0] * size / 32)))
            hy = min(size - 1, int(round(spec["hot"][1] * size / 32)))
            for fr in frames:
                img = render(spec, size, fr)
                images.append((size, size, size, hx, hy, DELAY if fr is not None else 0, to_xcursor_pixels(img)))
                if size == PREVIEW and (fr is None or fr == 2):
                    previews.append(img)
        write_xcursor(os.path.join(OUT, name), images)
        for alias in ALIASES.get(name, []):
            dst = os.path.join(OUT, alias)
            if not os.path.exists(dst):
                os.symlink(name, dst)

    for size in (24, 48):
        im = render(C["default"], size)
        a_ = np.asarray(im, dtype=np.float32) / 255
        un = a_.copy()
        un[..., :3] = np.where(a_[..., 3:4] > 0, a_[..., :3] / np.maximum(a_[..., 3:4], 1e-6), 0)
        Image.fromarray((np.clip(un, 0, 1) * 255).astype(np.uint8), "RGBA").save(os.path.join(HERE, "..", f"arrow-{size}.png"))

    cell = PREVIEW * 2 + 8
    sheet = Image.new("RGB", (cell * len(previews), cell * 2), (20, 20, 20))
    ImageDraw.Draw(sheet).rectangle([0, cell, sheet.width, cell * 2], fill=(235, 235, 235))
    for i, im in enumerate(previews):
        a = np.asarray(im, dtype=np.float32) / 255
        un = a.copy()
        un[..., :3] = np.where(a[..., 3:4] > 0, a[..., :3] / np.maximum(a[..., 3:4], 1e-6), 0)
        straight = Image.fromarray((np.clip(un, 0, 1) * 255).astype(np.uint8), "RGBA")
        for row in range(2):
            big = straight.resize((PREVIEW * 2, PREVIEW * 2), Image.NEAREST)
            sheet.paste(big, (i * cell + 4, row * cell + 4), big)
    sheet.save(os.path.join(HERE, "..", "preview.png"))
    print(f"{len(C)} cursors, {sum(len(v) for v in ALIASES.values())} aliases -> {os.path.abspath(OUT)}")


if __name__ == "__main__":
    main()
