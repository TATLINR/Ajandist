#!/usr/bin/env python3
"""Draws Ajandist's built-in sticker packs as SVG files.

Every sticker is drawn three times from the same shapes: a soft shadow, a
thick white die-cut border, then the art in colour. Only features Qt's SVG
renderer (SVG Tiny 1.2) handles are used: paths, circles, ellipses, rects,
gradients, group opacity and transforms.

    python3 tools/draw_stickers.py      # writes src/stickers/*.svg
"""
import math
import os
import random

OUT = os.path.join(os.path.dirname(__file__), "..", "src", "stickers")
INK = "#4a3a33"
BORDER = 13


def n(v):
    return f"{v:.1f}".rstrip("0").rstrip(".")


class Art:
    def __init__(self):
        self.items = []
        self.defs = []
        self.gid = 0

    # Gradients -----------------------------------------------------------
    def lin(self, c1, c2, x1=0, y1=0, x2=0, y2=1):
        self.gid += 1
        gid = f"g{self.gid}"
        self.defs.append(
            f'<linearGradient id="{gid}" x1="{x1}" y1="{y1}" x2="{x2}" y2="{y2}">'
            f'<stop offset="0" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></linearGradient>')
        return f"url(#{gid})"

    def rad(self, c1, c2, cx=0.4, cy=0.35, r=0.75):
        self.gid += 1
        gid = f"g{self.gid}"
        self.defs.append(
            f'<radialGradient id="{gid}" cx="{cx}" cy="{cy}" r="{r}" fx="{cx}" fy="{cy}">'
            f'<stop offset="0" stop-color="{c1}"/><stop offset="1" stop-color="{c2}"/></radialGradient>')
        return f"url(#{gid})"

    # Shapes --------------------------------------------------------------
    def add(self, tag, geo, fill="none", stroke=INK, sw=6, cut=True, op=None, tr=None):
        self.items.append(dict(tag=tag, geo=geo, fill=fill, stroke=stroke, sw=sw, cut=cut, op=op, tr=tr))

    def path(self, d, fill="none", **kw):
        self.add("path", f'd="{d}"', fill, **kw)

    def circle(self, cx, cy, r, fill, **kw):
        self.add("circle", f'cx="{n(cx)}" cy="{n(cy)}" r="{n(r)}"', fill, **kw)

    def ellipse(self, cx, cy, rx, ry, fill, rot=0, **kw):
        tr = kw.pop("tr", None)
        if rot:
            tr = (tr + " " if tr else "") + f"rotate({n(rot)} {n(cx)} {n(cy)})"
        self.add("ellipse", f'cx="{n(cx)}" cy="{n(cy)}" rx="{n(rx)}" ry="{n(ry)}"', fill, tr=tr, **kw)

    def rect(self, x, y, w, h, fill, r=0, **kw):
        self.add("rect", f'x="{n(x)}" y="{n(y)}" width="{n(w)}" height="{n(h)}" rx="{n(r)}" ry="{n(r)}"', fill, **kw)

    def line(self, x1, y1, x2, y2, stroke, sw=6, **kw):
        self.path(f"M{n(x1)} {n(y1)} L{n(x2)} {n(y2)}", "none", stroke=stroke, sw=sw, **kw)

    # Output --------------------------------------------------------------
    def render(self, mode):
        out = []
        for it in self.items:
            if mode != "color" and not it["cut"]:
                continue
            attrs = [it["geo"]]
            if mode == "color":
                attrs.append(f'fill="{it["fill"]}"')
                if it["stroke"] and it["sw"]:
                    attrs.append(f'stroke="{it["stroke"]}" stroke-width="{n(it["sw"])}"')
                if it["op"] is not None:
                    attrs.append(f'opacity="{it["op"]}"')
            else:
                colour = "#ffffff" if mode == "outline" else "#2b1d16"
                fill = "none" if it["fill"] == "none" else colour
                width = (it["sw"] if it["stroke"] else 0) + 2 * BORDER
                attrs.append(f'fill="{fill}" stroke="{colour}" stroke-width="{n(width)}"')
            attrs.append('stroke-linejoin="round" stroke-linecap="round"')
            if it["tr"]:
                attrs.append(f'transform="{it["tr"]}"')
            out.append(f'<{it["tag"]} {" ".join(attrs)}/>')
        return "\n".join(out)

    def svg(self):
        return (
            '<?xml version="1.0" encoding="UTF-8"?>\n'
            '<svg xmlns="http://www.w3.org/2000/svg" version="1.2" baseProfile="tiny" '
            'width="512" height="512" viewBox="0 0 512 512">\n'
            f'<defs>{"".join(self.defs)}</defs>\n'
            f'<g opacity="0.14" transform="translate(4 8)">{self.render("shadow")}</g>\n'
            f'<g>{self.render("outline")}</g>\n'
            f'<g>{self.render("color")}</g>\n</svg>\n')


# ---------------------------------------------------------------------------
# Flowers
# ---------------------------------------------------------------------------

def leaf(a, x, y, ang, L, c1="#97cf73", c2="#4f9a4a", dark="#3b6b33", width=0.34):
    tr = f"translate({n(x)} {n(y)}) rotate({n(ang)})"
    a.path(f"M0 0 Q{n(L*0.45)} {n(-L*width)} {n(L)} 0 Q{n(L*0.45)} {n(L*width)} 0 0 Z",
           a.lin(c1, c2, 0, 0, 1, 1), stroke=dark, sw=3, tr=tr)
    a.path(f"M{n(L*0.06)} 0 Q{n(L*0.5)} {n(-L*0.04)} {n(L*0.86)} 0", stroke=dark, sw=2, cut=False, tr=tr, op=0.7)


def rose(a, cx, cy, r, c1="#ff6b7d", c2="#c8253f", dark="#8e1b2e"):
    a.circle(cx, cy, r, a.rad(c1, c2), stroke=dark, sw=3)
    for d in (
        f"M{n(cx-0.55*r)} {n(cy-0.05*r)} Q{n(cx-0.45*r)} {n(cy-0.65*r)} {n(cx+0.12*r)} {n(cy-0.6*r)}",
        f"M{n(cx+0.55*r)} {n(cy-0.25*r)} Q{n(cx+0.6*r)} {n(cy+0.45*r)} {n(cx-0.02*r)} {n(cy+0.55*r)}",
        f"M{n(cx-0.62*r)} {n(cy+0.25*r)} Q{n(cx-0.45*r)} {n(cy+0.62*r)} {n(cx+0.05*r)} {n(cy+0.66*r)}",
        f"M{n(cx-0.18*r)} {n(cy+0.02*r)} Q{n(cx-0.14*r)} {n(cy-0.3*r)} {n(cx+0.14*r)} {n(cy-0.24*r)} "
        f"Q{n(cx+0.32*r)} {n(cy+0.06*r)} {n(cx+0.06*r)} {n(cy+0.22*r)} Q{n(cx-0.16*r)} {n(cy+0.26*r)} {n(cx-0.3*r)} {n(cy+0.06*r)}",
    ):
        a.path(d, stroke=dark, sw=2.6, cut=False)
    a.circle(cx - 0.3 * r, cy - 0.38 * r, 0.12 * r, "#ffffff", stroke=None, sw=0, cut=False, op=0.35)


def sunflower(a, cx, cy, r):
    for layer, (fill, off) in enumerate((("#f5b324", 11.25), ("#ffd23f", 0))):
        for i in range(16):
            ang = i * 22.5 + off
            rad = math.radians(ang)
            px, py = cx + math.cos(rad) * r * 0.66, cy + math.sin(rad) * r * 0.66
            a.ellipse(px, py, r * 0.36, r * 0.13, fill, rot=ang, stroke="#c9840f", sw=2.4)
    a.circle(cx, cy, r * 0.42, a.rad("#8a5a2b", "#4b2a12", 0.45, 0.4, 0.7), stroke="#33190a", sw=3)
    for i in range(18):
        ang = i * 137.5
        d = r * 0.33 * math.sqrt((i + 0.5) / 18)
        a.circle(cx + math.cos(math.radians(ang)) * d, cy + math.sin(math.radians(ang)) * d,
                 r * 0.035, "#c48a4a", stroke=None, sw=0, cut=False)


def daisy(a, cx, cy, r, petal="#ffffff", edge="#bdb3a8", centre="#ffc93c"):
    for i in range(14):
        ang = i * (360 / 14)
        rad = math.radians(ang)
        a.ellipse(cx + math.cos(rad) * r * 0.6, cy + math.sin(rad) * r * 0.6, r * 0.42, r * 0.16,
                  petal, rot=ang, stroke=edge, sw=2.2)
    a.circle(cx, cy, r * 0.3, a.rad("#ffe27a", centre), stroke="#d48f12", sw=2.6)


def tulip(a, cx, cy, s, c1, c2, dark):
    tr = f"translate({n(cx)} {n(cy)}) scale({n(s)})"
    a.path("M-30 -12 Q-36 38 0 46 Q36 38 30 -12 L17 4 L0 -26 L-17 4 Z", a.lin(c1, c2, 0, 0, 0, 1),
           stroke=dark, sw=3 / s, tr=tr)
    a.path("M-17 4 Q-6 22 0 40 M17 4 Q6 22 0 40", stroke=dark, sw=2.2 / s, cut=False, tr=tr, op=0.6)
    a.path("M-22 -2 Q-24 18 -14 30", stroke="#ffffff", sw=4 / s, cut=False, tr=tr, op=0.45)


def bow(a, cx, cy, s, c1, c2, dark):
    tr = f"translate({n(cx)} {n(cy)}) scale({n(s)})"
    fill = a.lin(c1, c2, 0, 0, 0, 1)
    a.path("M-6 4 L-30 58 L-16 52 L-8 66 L4 8 Z", fill, stroke=dark, sw=3 / s, tr=tr)
    a.path("M6 4 L28 56 L14 50 L8 64 L-4 8 Z", fill, stroke=dark, sw=3 / s, tr=tr)
    a.path("M-4 0 C-30 -34 -66 -20 -58 4 C-52 22 -24 18 -4 6 Z", fill, stroke=dark, sw=3 / s, tr=tr)
    a.path("M4 0 C30 -34 66 -20 58 4 C52 22 24 18 4 6 Z", fill, stroke=dark, sw=3 / s, tr=tr)
    a.path("M-12 -2 C-30 -16 -46 -10 -46 2 M12 -2 C30 -16 46 -10 46 2", stroke=dark, sw=2 / s, cut=False, tr=tr, op=0.45)
    a.ellipse(0, 3, 11, 12, fill, stroke=dark, sw=3 / s, tr=tr)


def wrapper(a, back, front, dark, top=200, waist=400):
    a.path(f"M100 {top} Q256 {top-70} 412 {top} L300 {waist+50} L212 {waist+50} Z",
           a.lin(back[0], back[1], 0, 0, 0, 1), stroke=dark, sw=3)
    return lambda: (
        a.path(f"M140 {top+70} Q256 {top+96} 372 {top+70} L286 474 L226 474 Z",
               a.lin(front[0], front[1], 0, 0, 1, 1), stroke=dark, sw=3),
        a.path(f"M200 {top+96} L246 470 M312 {top+96} L268 470", stroke=dark, sw=2, cut=False, op=0.35),
    )


def rose_bouquet():
    a = Art()
    front = wrapper(a, ("#efdcbc", "#d9bb8c"), ("#d9b47f", "#b58750"), "#8f6a3c")
    for x, y, ang in ((150, 200, 200), (362, 196, -20), (176, 136, 235), (336, 130, -55), (256, 110, -90)):
        leaf(a, x, y, ang, 80)
    for x, y, r in ((256, 150, 44), (200, 182, 42), (312, 178, 44), (226, 238, 46), (296, 236, 44), (164, 248, 34), (348, 246, 34)):
        rose(a, x, y, r)
    front()
    bow(a, 256, 404, 1.0, "#f37b8b", "#d04a5e", "#9a2c3d")
    return a


def sunflower_bouquet():
    a = Art()
    front = wrapper(a, ("#f4ead8", "#ddc9a6"), ("#c9a170", "#9c7444"), "#7a5630")
    for x, y, ang in ((140, 230, 200), (372, 226, -20), (210, 290, 150), (300, 290, 30)):
        leaf(a, x, y, ang, 86)
    for x, y, r in ((176, 190, 70), (336, 186, 70), (256, 128, 72), (256, 248, 62)):
        sunflower(a, x, y, r)
    front()
    a.path("M210 392 Q256 404 302 392 M212 404 Q256 416 300 404", stroke="#e9dcc0", sw=7)
    a.path("M210 392 Q256 404 302 392 M212 404 Q256 416 300 404", stroke="#8c7350", sw=2, cut=False)
    return a


def tulip_bundle():
    a = Art()
    heads = [(170, 150, "#ffa9c0", "#ec6d94", "#a83960"), (256, 112, "#ffd27a", "#f4a62a", "#b26f10"),
             (342, 150, "#ff9f86", "#e8604a", "#a63a28"), (210, 200, "#d9b8ff", "#a07ce0", "#6a4aa8"),
             (302, 200, "#ffa9c0", "#ec6d94", "#a83960")]
    for x, y, *_ in heads:
        a.path(f"M{x} {y+40} Q{(x+256)/2} {y+200} 256 380 L{256+(x-256)*0.25} 470", stroke="#5c9a46", sw=8)
    leaf(a, 250, 380, -110, 170, width=0.18)
    leaf(a, 262, 380, -70, 160, width=0.18)
    leaf(a, 256, 390, -100, 120, width=0.2)
    for x, y, c1, c2, d in heads:
        tulip(a, x, y, 1.15, c1, c2, d)
    bow(a, 256, 372, 0.85, "#ffffff", "#f2e6ea", "#b89aa4")
    return a


def daisy_jar():
    a = Art()
    stems = [(170, 150), (256, 108), (340, 146), (208, 222), (306, 216)]
    for x, y in stems:
        a.path(f"M{x} {y} Q{(x+256)/2} {y+120} {256+(x-256)*0.3} 360", stroke="#5c9a46", sw=6)
    leaf(a, 220, 280, 200, 70)
    leaf(a, 292, 270, -20, 70)
    for (x, y), r in zip(stems, (50, 56, 50, 46, 46)):
        daisy(a, x, y, r)
    a.rect(168, 300, 176, 172, a.lin("#e8f6fb", "#c6e5ef", 0, 0, 1, 1), r=34, stroke="#7fa9b8", sw=3)
    a.path("M176 356 Q256 344 336 356 L336 438 Q336 464 310 464 L202 464 Q176 464 176 438 Z",
           "#b4dcea", stroke=None, sw=0, cut=False, op=0.8)
    for x in (232, 258, 284):
        a.line(x, 300, 256 + (x - 256) * 0.6, 440, "#5c9a46", 5, cut=False, op=0.55)
    a.rect(176, 282, 160, 30, "#d5ecf3", r=11, stroke="#7fa9b8", sw=3)
    a.path("M196 330 Q190 390 200 440", stroke="#ffffff", sw=9, cut=False, op=0.7)
    return a


def lavender():
    a = Art()
    tie = (256, 352)
    for i in range(9):
        ang = math.radians(-90 + (i - 4) * 7.5)
        L = 250 - abs(i - 4) * 12
        tx, ty = tie[0] + math.cos(ang) * L, tie[1] + math.sin(ang) * L
        a.line(tie[0], tie[1], tx, ty, "#6e9a58", 5)
        bx, by = tie[0] - math.cos(ang) * 110, tie[1] - math.sin(ang) * 110
        a.line(tie[0], tie[1], tie[0] + (tie[0] - tx) * 0.12 + (i - 4) * 4, 468, "#6e9a58", 5)
        deg = math.degrees(ang)
        for k in range(9):
            t = 0.55 + k * 0.055
            px, py = tie[0] + math.cos(ang) * L * t, tie[1] + math.sin(ang) * L * t
            size = 1 - k * 0.05
            for side in (-1, 1):
                a.ellipse(px + side * 7 * size, py, 11 * size, 7 * size,
                          "#a88be0" if (k + i) % 2 else "#8d6ccf", rot=deg + side * 35,
                          stroke="#5e45a0", sw=2)
    a.rect(230, 336, 52, 32, "#e6d2ad", r=6, stroke="#9a7c50", sw=3)
    for y in (344, 352, 360):
        a.line(232, y, 280, y + 2, "#b5966a", 2, cut=False)
    a.path("M262 352 C300 330 320 360 296 372 M262 356 C292 380 286 410 268 404",
           stroke="#c2a273", sw=5)
    return a


def peony():
    a = Art()
    leaf(a, 250, 330, 140, 130, width=0.3)
    leaf(a, 262, 330, 40, 130, width=0.3)
    a.path("M256 330 Q250 400 262 470", stroke="#5c9a46", sw=9)
    cx, cy = 256, 220
    for ring, (count, dist, rx, ry, c1, c2, off) in enumerate((
            (9, 92, 70, 54, "#ffd0de", "#f28cad", 0),
            (7, 58, 56, 44, "#ffdbe6", "#f5a0bd", 20),
            (5, 26, 40, 32, "#ffe6ee", "#f7b3c9", 40))):
        for i in range(count):
            ang = i * 360 / count + off
            rad = math.radians(ang)
            a.ellipse(cx + math.cos(rad) * dist, cy + math.sin(rad) * dist * 0.92, rx, ry,
                      a.rad(c1, c2, 0.5, 0.3, 0.8), rot=ang + 90, stroke="#c85f86", sw=2.6)
    for i in range(6):
        ang = math.radians(i * 60 + 15)
        a.ellipse(cx + math.cos(ang) * 10, cy + math.sin(ang) * 10, 14, 10, "#ffeaa0",
                  rot=i * 60, stroke="#d7a52b", sw=2, cut=False)
    return a


def single_rose():
    a = Art()
    a.path("M150 470 C190 380 240 320 300 196", stroke="#4f8a3c", sw=10)
    for x, y, ang in ((186, 400, -150), (232, 330, -20)):
        a.path(f"M{x} {y} l{n(10*math.cos(math.radians(ang)))} {n(10*math.sin(math.radians(ang)))}",
               stroke="#3f6e30", sw=6)
    leaf(a, 214, 372, 200, 96)
    leaf(a, 252, 300, -15, 92)
    for ang in (-150, -100, -40, 10):
        leaf(a, 300, 200, ang, 46, "#86c066", "#4a8a3c", width=0.28)
    rose(a, 306, 150, 80)
    return a


def babys_breath():
    a = Art()
    rnd = random.Random(7)
    front = wrapper(a, ("#fde4ea", "#f5bfcd"), ("#f7c6d3", "#e99bb1"), "#b86a83", top=230)
    points = []
    while len(points) < 70:
        x, y = rnd.uniform(110, 402), rnd.uniform(90, 300)
        if ((x - 256) / 146) ** 2 + ((y - 200) / 110) ** 2 <= 1:
            points.append((x, y))
    for x, y in points[::3]:
        a.path(f"M{n(x)} {n(y)} Q{n((x+256)/2)} {n(y+60)} 256 380", stroke="#7da66a", sw=2.4, cut=False)
    for x, y in points:
        r = rnd.uniform(7, 11)
        a.circle(x, y, r, "#ffffff", stroke="#c4bbb2", sw=2.2)
        a.circle(x, y, r * 0.35, "#efe7da", stroke=None, sw=0, cut=False)
    front()
    bow(a, 256, 404, 0.9, "#fffaf0", "#efe3cf", "#b8a07a")
    return a


def forget_me_not():
    a = Art()
    rnd = random.Random(3)
    tie = (256, 360)
    heads = [(rnd.uniform(130, 382), rnd.uniform(110, 290)) for _ in range(22)]
    for x, y in heads[::2]:
        a.path(f"M{n(x)} {n(y)} Q{n((x+256)/2)} {n(y+70)} {tie[0]} {tie[1]}", stroke="#6a9a52", sw=3.5)
    for dx in (-18, -6, 6, 18):
        a.line(tie[0], tie[1], tie[0] + dx * 1.6, 466, "#6a9a52", 5)
    leaf(a, 250, 330, 205, 90, width=0.26)
    leaf(a, 262, 330, -25, 90, width=0.26)
    for x, y in heads:
        r = rnd.uniform(15, 20)
        for k in range(5):
            ang = math.radians(k * 72 + x)
            a.circle(x + math.cos(ang) * r * 0.55, y + math.sin(ang) * r * 0.55, r * 0.48,
                     a.rad("#bcd9ff", "#6f9fe6", 0.5, 0.5, 0.8), stroke="#4a73b8", sw=2)
        a.circle(x, y, r * 0.25, "#ffe066", stroke="#d9a520", sw=1.6, cut=False)
    for y in (354, 362):
        a.line(236, y, 276, y + 2, "#c2a273", 6)
    return a


def mixed_bouquet():
    a = Art()
    front = wrapper(a, ("#ffffff", "#efe8de"), ("#fffdf9", "#eae1d4"), "#b4a693")
    for x, y, ang in ((140, 214, 200), (372, 210, -20), (256, 96, -90)):
        leaf(a, x, y, ang, 84)
    tulip(a, 256, 120, 1.1, "#ffd27a", "#f4a62a", "#b26f10")
    daisy(a, 168, 196, 44)
    daisy(a, 344, 192, 44)
    rose(a, 220, 214, 44, "#ffb3c7", "#ef7c9d", "#b04a6c")
    rose(a, 298, 218, 46, "#ffb3c7", "#ef7c9d", "#b04a6c")
    rose(a, 258, 258, 38, "#ff8f8f", "#e45c5c", "#a03535")
    front()
    bow(a, 256, 404, 1.0, "#a9c8f0", "#7aa3dc", "#4a6fa6")
    return a


def cherry_branch():
    a = Art()
    a.path("M70 440 C170 380 250 300 330 200 C370 150 410 120 446 104", stroke="#6b4632", sw=16)
    a.path("M250 300 C290 300 340 320 380 330", stroke="#6b4632", sw=11)
    a.path("M330 200 C320 160 300 130 280 110", stroke="#6b4632", sw=9)
    for x, y, r in ((120, 400, 32), (200, 340, 36), (270, 270, 34), (380, 330, 34), (300, 214, 30),
                    (276, 108, 30), (424, 116, 30), (350, 162, 28)):
        for k in range(5):
            ang = k * 72 - 90 + x
            rad = math.radians(ang)
            a.ellipse(x + math.cos(rad) * r * 0.55, y + math.sin(rad) * r * 0.55, r * 0.5, r * 0.4,
                      a.rad("#fff0f4", "#f7a9c0", 0.5, 0.5, 0.9), rot=ang, stroke="#d97a98", sw=2.2)
        a.circle(x, y, r * 0.2, "#e85d86", stroke=None, sw=0, cut=False)
        for k in range(5):
            ang = math.radians(k * 72 + x)
            a.line(x, y, x + math.cos(ang) * r * 0.35, y + math.sin(ang) * r * 0.35, "#c6406a", 1.6, cut=False)
    for x, y in ((160, 350), (330, 290), (440, 150)):
        a.ellipse(x, y, 10, 14, "#f7a9c0", rot=30, stroke="#d97a98", sw=2)
    for x, y, rot in ((420, 260, 40), (150, 260, -20), (220, 440, 70)):
        a.ellipse(x, y, 12, 7, "#ffd1df", rot=rot, stroke="#e3a0b6", sw=2)
    return a


def geranium():
    a = Art()
    for x, y, r in ((190, 300, 44), (322, 300, 44), (256, 270, 48), (226, 230, 36), (296, 226, 36)):
        a.circle(x, y, r, a.rad("#8ccf6c", "#4b8f3f"), stroke="#376b2d", sw=3)
        a.path(f"M{x-r*0.5} {y} Q{x} {y-r*0.5} {x+r*0.5} {y}", stroke="#376b2d", sw=2, cut=False, op=0.5)
    for cx, cy, R in ((200, 170, 54), (312, 166, 54), (256, 118, 54)):
        a.line(cx, cy + 20, 256, 290, "#4b8f3f", 5)
        for k in range(9):
            ang = math.radians(k * 40)
            d = R * 0.5 if k else 0
            fx, fy = cx + math.cos(ang) * d, cy + math.sin(ang) * d
            for p in range(5):
                pa = math.radians(p * 72 + k * 13)
                a.circle(fx + math.cos(pa) * 9, fy + math.sin(pa) * 9, 9,
                         "#ff6f7f" if (k + p) % 3 else "#f2485e", stroke="#b52a3d", sw=1.8)
            a.circle(fx, fy, 3, "#fff2a8", stroke=None, sw=0, cut=False)
    a.path("M186 352 L326 352 L306 466 L206 466 Z", a.lin("#e5875c", "#b85a35", 0, 0, 1, 1), stroke="#8a3f22", sw=3)
    a.rect(176, 334, 160, 34, a.lin("#ef9a70", "#c96a43", 0, 0, 0, 1), r=8, stroke="#8a3f22", sw=3)
    a.path("M200 392 Q256 404 312 392", stroke="#ffffff", sw=5, cut=False, op=0.3)
    return a


# ---------------------------------------------------------------------------
# Characters: Pofuduk, a round rice-cake friend, and the gang
# ---------------------------------------------------------------------------

BODY = {
    "mochi": ("#ffffff", "#efe6dc"),
    "cat": ("#ffe0b8", "#f3b574"),
    "bunny": ("#ffffff", "#f1e8ef"),
    "duck": ("#fff08a", "#f6c83a"),
    "bear": ("#d9b08a", "#a97b52"),
}
BLUSH = "#f6a1a1"


class Pal:
    """Places a round character; props are drawn around it by each pose."""

    def __init__(self, a, cx, cy, kind="mochi", s=1.0):
        self.a, self.cx, self.cy, self.kind, self.s = a, cx, cy, kind, s
        self.rx, self.ry = 108 * s, 116 * s
        self.fill = a.rad(*BODY[kind], 0.42, 0.32, 0.8)
        self.fy = cy - 0.12 * self.ry

    def ears(self):
        a, cx, cy, s, ry = self.a, self.cx, self.cy, self.s, self.ry
        if self.kind == "cat":
            for side in (-1, 1):
                a.path(f"M{n(cx+side*104*s)} {n(cy-0.62*ry)} L{n(cx+side*92*s)} {n(cy-1.32*ry)} "
                       f"L{n(cx+side*30*s)} {n(cy-0.98*ry)} Z", self.fill, sw=6 * s)
                a.path(f"M{n(cx+side*88*s)} {n(cy-0.8*ry)} L{n(cx+side*84*s)} {n(cy-1.15*ry)} "
                       f"L{n(cx+side*50*s)} {n(cy-0.98*ry)} Z", "#f7a6a6", stroke=None, sw=0, cut=False)
        if self.kind == "bunny":
            for side in (-1, 1):
                ex, ey = cx + side * 46 * s, cy - 1.55 * ry
                a.ellipse(ex, ey, 26 * s, 74 * s, self.fill, rot=side * 12, sw=6 * s)
                a.ellipse(ex, ey + 8 * s, 12 * s, 52 * s, "#f8b4c0", rot=side * 12, stroke=None, sw=0, cut=False)
        if self.kind == "bear":
            for side in (-1, 1):
                a.circle(cx + side * 78 * s, cy - 0.98 * ry, 30 * s, self.fill, sw=6 * s)
                a.circle(cx + side * 78 * s, cy - 0.98 * ry, 15 * s, "#f0c6a0", stroke=None, sw=0, cut=False)

    def feet(self):
        a, s = self.a, self.s
        colour = "#ffa34d" if self.kind == "duck" else self.fill
        for side in (-1, 1):
            a.ellipse(self.cx + side * 46 * s, self.cy + 0.56 * self.ry, 28 * s, 15 * s, colour, sw=6 * s)

    def body(self):
        a, cx, cy, rx, ry, s = self.a, self.cx, self.cy, self.rx, self.ry, self.s
        self.ears()
        self.feet()
        a.path(f"M{n(cx-rx)} {n(cy+0.05*ry)} C{n(cx-rx)} {n(cy-1.36*ry)} {n(cx+rx)} {n(cy-1.36*ry)} "
               f"{n(cx+rx)} {n(cy+0.05*ry)} C{n(cx+rx)} {n(cy+0.78*ry)} {n(cx-rx)} {n(cy+0.78*ry)} "
               f"{n(cx-rx)} {n(cy+0.05*ry)} Z", self.fill, sw=6.5 * s)
        if self.kind == "cat":
            for dx in (-22, 0, 22):
                a.path(f"M{n(cx+dx*s)} {n(cy-0.98*ry)} l0 {n(24*s)}", stroke="#d98b47", sw=6 * s, cut=False)
        if self.kind == "duck":
            a.path(f"M{n(cx-6*s)} {n(cy-1.0*ry)} q{n(-8*s)} {n(-26*s)} {n(10*s)} {n(-30*s)} "
                   f"M{n(cx+6*s)} {n(cy-1.0*ry)} q{n(4*s)} {n(-20*s)} {n(22*s)} {n(-16*s)}",
                   stroke=INK, sw=5 * s)
        if self.kind == "bear":
            a.ellipse(cx, self.fy + 30 * s, 34 * s, 24 * s, "#f0d2b4", stroke=None, sw=0, cut=False)

    def face(self, expr="smile", blush=True):
        a, cx, fy, s = self.a, self.cx, self.fy, self.s
        ex = 40 * s
        dark = INK
        if blush:
            for side in (-1, 1):
                a.ellipse(cx + side * 66 * s, fy + 18 * s, 17 * s, 10 * s, BLUSH, stroke=None, sw=0, cut=False, op=0.8)

        def dot_eye(x, big=1.0):
            a.ellipse(x, fy, 9 * s * big, 11 * s * big, dark, stroke=None, sw=0, cut=False)
            a.circle(x + 3 * s, fy - 4 * s, 3.2 * s * big, "#ffffff", stroke=None, sw=0, cut=False)

        def arc(x, up=True, w=11):
            k = -12 if up else 10
            a.path(f"M{n(x-w*s)} {n(fy+4*s)} Q{n(x)} {n(fy+k*s)} {n(x+w*s)} {n(fy+4*s)}",
                   stroke=dark, sw=5 * s, cut=False)

        if expr in ("smile", "wow", "shy", "chew", "angry", "focus"):
            dot_eye(cx - ex, 1.15 if expr == "wow" else 1)
            dot_eye(cx + ex, 1.15 if expr == "wow" else 1)
        elif expr in ("happy", "love"):
            if expr == "love":
                for side in (-1, 1):
                    x = cx + side * ex
                    a.path(f"M{n(x)} {n(fy+10*s)} C{n(x-20*s)} {n(fy-4*s)} {n(x-10*s)} {n(fy-18*s)} {n(x)} {n(fy-8*s)} "
                           f"C{n(x+10*s)} {n(fy-18*s)} {n(x+20*s)} {n(fy-4*s)} {n(x)} {n(fy+10*s)} Z",
                           "#ff5b78", stroke="#b8273f", sw=2.5 * s, cut=False)
            else:
                arc(cx - ex)
                arc(cx + ex)
        elif expr in ("cry", "sleep"):
            arc(cx - ex, up=False)
            arc(cx + ex, up=False)
        if expr == "angry":
            for side in (-1, 1):
                a.line(cx + side * (ex + 16 * s), fy - 22 * s, cx + side * (ex - 8 * s), fy - 12 * s, dark, 5 * s, cut=False)
        if expr == "cry":
            for side in (-1, 1):
                x = cx + side * ex
                a.path(f"M{n(x)} {n(fy+8*s)} C{n(x-5*s)} {n(fy+34*s)} {n(x+5*s)} {n(fy+52*s)} {n(x)} {n(fy+70*s)}",
                       stroke="#72bdf0", sw=10 * s, cut=False, op=0.9)
        # Mouth (or beak).
        my = fy + 24 * s
        if self.kind == "duck":
            a.ellipse(cx, my - 4 * s, 26 * s, 13 * s, "#ffa34d", stroke=INK, sw=4.5 * s, cut=False)
            a.path(f"M{n(cx-22*s)} {n(my-3*s)} Q{n(cx)} {n(my+3*s)} {n(cx+22*s)} {n(my-3*s)}", stroke=INK, sw=3 * s, cut=False)
            return
        if self.kind in ("cat", "bear"):
            a.ellipse(cx, my - 8 * s, 6 * s, 4.5 * s, "#e0807a" if self.kind == "cat" else INK, stroke=None, sw=0, cut=False)
        if expr in ("smile", "focus"):
            a.path(f"M{n(cx-11*s)} {n(my)} Q{n(cx-5*s)} {n(my+8*s)} {n(cx)} {n(my)} Q{n(cx+5*s)} {n(my+8*s)} {n(cx+11*s)} {n(my)}",
                   stroke=INK, sw=4 * s, cut=False)
        elif expr in ("happy", "love"):
            a.path(f"M{n(cx-14*s)} {n(my-3*s)} Q{n(cx)} {n(my+22*s)} {n(cx+14*s)} {n(my-3*s)} Z",
                   "#d9544f", stroke=INK, sw=4 * s, cut=False)
        elif expr in ("wow", "sleep", "chew"):
            a.ellipse(cx, my + 4 * s, 7 * s if expr != "wow" else 9 * s, 8 * s if expr != "wow" else 11 * s,
                      "#d9544f", stroke=INK, sw=3.5 * s, cut=False)
        elif expr == "cry":
            a.path(f"M{n(cx-16*s)} {n(my+8*s)} Q{n(cx-8*s)} {n(my-2*s)} {n(cx)} {n(my+8*s)} Q{n(cx+8*s)} {n(my-2*s)} {n(cx+16*s)} {n(my+8*s)}",
                   stroke=INK, sw=4 * s, cut=False)
        elif expr == "angry":
            a.path(f"M{n(cx-13*s)} {n(my+8*s)} Q{n(cx)} {n(my-4*s)} {n(cx+13*s)} {n(my+8*s)}", stroke=INK, sw=4.5 * s, cut=False)
        elif expr == "shy":
            a.path(f"M{n(cx-7*s)} {n(my+2*s)} L{n(cx+7*s)} {n(my+2*s)}", stroke=INK, sw=4 * s, cut=False)

    def arm(self, dx, dy, rot=0, rx=21, ry=16):
        s = self.s
        self.a.ellipse(self.cx + dx * s, self.cy + dy * s, rx * s, ry * s, self.fill, rot=rot, sw=6 * s)


def sparkle(a, x, y, r, colour="#ffd24a"):
    a.path(f"M{n(x)} {n(y-r)} Q{n(x+r*0.18)} {n(y-r*0.18)} {n(x+r)} {n(y)} Q{n(x+r*0.18)} {n(y+r*0.18)} {n(x)} {n(y+r)} "
           f"Q{n(x-r*0.18)} {n(y+r*0.18)} {n(x-r)} {n(y)} Q{n(x-r*0.18)} {n(y-r*0.18)} {n(x)} {n(y-r)} Z",
           colour, stroke="#d49a14", sw=2.5)


def heart(a, x, y, r, c1="#ff7a8c", c2="#e2394d", dark="#9e1f33", cut=True):
    a.path(f"M{n(x)} {n(y+r*0.9)} C{n(x-r*1.4)} {n(y+r*0.1)} {n(x-r*0.9)} {n(y-r*1.05)} {n(x)} {n(y-r*0.4)} "
           f"C{n(x+r*0.9)} {n(y-r*1.05)} {n(x+r*1.4)} {n(y+r*0.1)} {n(x)} {n(y+r*0.9)} Z",
           a.lin(c1, c2, 0, 0, 1, 1), stroke=dark, sw=3.5, cut=cut)


def steam(a, x, y, h=60, colour="#cfc6bd"):
    a.path(f"M{n(x)} {n(y)} C{n(x-14)} {n(y-h*0.3)} {n(x+14)} {n(y-h*0.6)} {n(x)} {n(y-h)}", stroke=colour, sw=7)


def pal_hello():
    a = Art()
    p = Pal(a, 256, 300)
    p.body()
    p.face("happy")
    p.arm(-110, 18, 20)
    p.arm(118, -62, -35)
    a.path("M398 196 Q414 212 410 236 M418 176 Q446 200 440 240", stroke="#8fb7e8", sw=5)
    sparkle(a, 122, 150, 22)
    sparkle(a, 160, 104, 12)
    return a


def pal_coffee():
    a = Art()
    p = Pal(a, 236, 290)
    p.body()
    p.face("smile")
    steam(a, 360, 296, 60)
    steam(a, 390, 290, 72)
    a.path("M326 338 C292 334 290 384 326 386", stroke=INK, sw=6)
    a.rect(320, 316, 96, 90, a.lin("#ffc3cd", "#f2899c", 0, 0, 1, 1), r=16, sw=6)
    heart(a, 368, 360, 16, "#ffffff", "#ffe6ea", "#d9667c", cut=False)
    p.arm(-100, 40, 20)
    p.arm(86, 70, -20)
    return a


def pal_work():
    a = Art()
    p = Pal(a, 256, 260)
    p.body()
    p.face("cry")
    a.rect(150, 300, 212, 128, a.lin("#e6e9ef", "#b9bfcb", 0, 0, 1, 1), r=14, sw=6)
    heart(a, 256, 362, 14, "#ffffff", "#f1f3f7", "#9aa2b2", cut=False)
    a.path("M120 428 L392 428 L404 452 Q406 460 396 460 L116 460 Q106 460 108 452 Z", "#9aa2b2", sw=6)
    p.arm(-112, 112, 10)
    p.arm(112, 112, -10)
    return a


def pal_sleep():
    a = Art()
    a.ellipse(176, 250, 80, 46, a.lin("#ffffff", "#e9eef7"), sw=6, rot=-8)
    p = Pal(a, 270, 290)
    p.body()
    p.face("sleep")
    a.path("M100 300 Q190 262 280 296 Q370 330 430 296 L440 420 Q440 450 410 450 L120 450 Q92 450 94 420 Z",
           a.lin("#a9d2f2", "#7fb2e3", 0, 0, 0, 1), sw=6)
    for x, y in ((150, 350), (220, 400), (300, 360), (380, 410), (360, 340), (130, 420)):
        a.circle(x, y, 10, "#ffffff", stroke=None, sw=0, cut=False, op=0.85)
    a.path("M130 300 Q200 280 270 306", stroke="#ffffff", sw=5, cut=False, op=0.6)
    for x, y, z in ((360, 150, 34), (408, 104, 26), (440, 70, 18)):
        a.path(f"M{x} {y} L{x+z} {y} L{x} {y+z} L{x+z} {y+z}", stroke="#7b9cd1", sw=7)
    return a


def pal_love():
    a = Art()
    p = Pal(a, 256, 280)
    p.body()
    p.face("love")
    heart(a, 256, 352, 62)
    a.path("M222 330 Q230 314 246 316", stroke="#ffffff", sw=6, cut=False, op=0.6)
    p.arm(-70, 66, 35)
    p.arm(70, 66, -35)
    heart(a, 120, 150, 20)
    heart(a, 392, 130, 14)
    heart(a, 412, 190, 9)
    return a


def pal_umbrella():
    a = Art()
    p = Pal(a, 246, 340, s=0.92)
    a.path("M262 208 L262 330 Q262 360 290 356", stroke="#8a6a4a", sw=8)
    a.path("M86 214 Q90 70 256 64 Q422 70 426 214 Q392 190 360 214 Q324 186 290 214 Q256 188 222 214 "
           "Q188 186 152 214 Q120 190 86 214 Z", a.lin("#c4b4f6", "#8f78de", 0, 0, 0, 1), sw=6)
    a.path("M256 66 Q210 120 222 212 M256 66 Q300 120 290 212 M256 66 Q140 110 152 212 M256 66 Q372 110 360 212",
           stroke="#6e58bd", sw=3, cut=False, op=0.6)
    a.circle(256, 58, 8, "#8f78de", sw=4)
    p.body()
    p.face("smile")
    p.arm(-104, 20, 20)
    p.arm(40, 8, -40)
    for x, y in ((70, 280), (110, 340), (440, 270), (420, 350), (60, 400)):
        a.path(f"M{x} {y} q-9 16 0 20 q9 -4 0 -20 Z", "#8ec5f2", stroke="#5c97cf", sw=2.5)
    return a


def pal_cake():
    a = Art()
    p = Pal(a, 256, 240)
    p.body()
    p.face("happy")
    a.rect(156, 330, 200, 104, a.lin("#ffe2b8", "#f2c085", 0, 0, 0, 1), r=16, sw=6)
    a.path("M156 352 Q176 376 196 352 Q216 380 236 352 Q256 376 276 352 Q296 380 316 352 Q336 376 356 352 L356 346 "
           "Q356 330 340 330 L172 330 Q156 330 156 346 Z", "#ff9fb6", stroke="#c95a77", sw=3, cut=False)
    for x in (184, 228, 284, 328):
        a.circle(x, 398, 7, "#ff5f7e", stroke=None, sw=0, cut=False)
    for x in (214, 298):
        a.rect(x - 7, 280, 14, 52, a.lin("#8fd0ff", "#5aa7e6"), r=4, sw=4)
        a.path(f"M{x} 252 Q{x+12} 268 {x} 278 Q{x-12} 268 {x} 252 Z", "#ffc93c", stroke="#e08a16", sw=3)
    p.arm(-104, 92, 10)
    p.arm(104, 92, -10)
    sparkle(a, 110, 120, 18, "#ff9fb6")
    sparkle(a, 404, 110, 16)
    return a


def pal_book():
    a = Art()
    p = Pal(a, 256, 270)
    p.body()
    p.face("focus")
    a.path("M128 316 Q190 302 256 324 Q322 302 384 316 L384 430 Q322 418 256 440 Q190 418 128 430 Z",
           a.lin("#7fbf9c", "#4f9478", 0, 0, 1, 1), sw=6)
    a.path("M140 310 Q196 296 252 318 L252 424 Q196 404 140 418 Z", "#fffaf0", stroke=INK, sw=4)
    a.path("M372 310 Q316 296 260 318 L260 424 Q316 404 372 418 Z", "#fffaf0", stroke=INK, sw=4)
    for k in range(4):
        y = 336 + k * 18
        a.path(f"M156 {y} Q196 {y-8} 238 {y+4} M274 {y+4} Q316 {y-8} 356 {y}", stroke="#c9bfae", sw=3, cut=False)
    p.arm(-126, 92, 20)
    p.arm(126, 92, -20)
    return a


def pal_angry():
    a = Art()
    p = Pal(a, 256, 300)
    for cx, cy in ((112, 150), (400, 150)):
        for dx, dy, r in ((0, 0, 30), (-26, 14, 22), (26, 12, 24), (6, -24, 20)):
            a.circle(cx + dx, cy + dy, r, "#f1eeea", stroke="#b9b1a8", sw=4)
    p.body()
    p.face("angry")
    p.arm(-106, 40, -30)
    p.arm(106, 40, 30)
    a.path("M352 210 Q366 222 382 214 M372 196 Q362 210 372 226 M394 200 Q384 212 396 226 M354 232 Q368 222 384 236",
           stroke="#e04848", sw=6)
    return a


def pal_gym():
    a = Art()
    p = Pal(a, 256, 320)
    a.rect(110, 142, 292, 16, a.lin("#c9ced8", "#8d95a5"), r=8, sw=5)
    for x in (92, 392):
        a.rect(x - 4, 110, 32, 80, a.lin("#5b6375", "#30364a"), r=8, sw=5)
    p.body()
    p.face("focus")
    p.arm(-100, -104, 12, rx=19, ry=60)
    p.arm(100, -104, -12, rx=19, ry=60)
    a.path("M366 232 q-10 18 0 24 q10 -6 0 -24 Z", "#8ec5f2", stroke="#5c97cf", sw=3)
    a.path("M146 236 q-8 14 0 18 q8 -4 0 -18 Z", "#8ec5f2", stroke="#5c97cf", sw=3)
    return a


def pal_noodles():
    a = Art()
    p = Pal(a, 256, 260)
    p.body()
    p.face("chew")
    a.path("M262 272 C252 300 274 318 262 344 M276 274 C268 302 290 320 278 344", stroke="#f6d36b", sw=6)
    a.path("M262 272 C252 300 274 318 262 344 M276 274 C268 302 290 320 278 344", stroke="#d9a520", sw=1.5, cut=False)
    a.line(300, 252, 396, 372, "#a8774f", 8)
    a.line(312, 246, 404, 360, "#c08d62", 8)
    a.path("M132 340 L380 340 Q376 430 256 438 Q136 430 132 340 Z", a.lin("#ff8f7d", "#e0584a", 0, 0, 0, 1), sw=6)
    a.path("M150 366 Q180 352 210 366 Q240 380 270 366 Q300 352 330 366 Q350 374 366 368", stroke="#ffffff", sw=5, cut=False, op=0.85)
    a.rect(124, 330, 264, 18, "#fff2d6", r=9, sw=5)
    p.arm(-112, 76, 15)
    p.arm(88, 56, -30)
    steam(a, 190, 320, 50)
    return a


def pal_flower():
    a = Art()
    p = Pal(a, 246, 310)
    p.body()
    p.face("shy")
    a.path("M318 330 C330 270 336 220 356 150", stroke="#5c9a46", sw=7)
    leaf(a, 336, 250, -20, 50, width=0.3)
    tulip(a, 358, 130, 0.95, "#ffa9c0", "#ec6d94", "#a83960")
    p.arm(-104, 30, 20)
    p.arm(76, 30, -40)
    return a


def cat_cookie():
    a = Art()
    p = Pal(a, 256, 290, "cat")
    p.body()
    p.face("happy")
    for side in (-1, 1):
        for k, dy in enumerate((-4, 8)):
            a.line(256 + side * 92, p.fy + 22 + dy, 256 + side * 120, p.fy + 16 + dy * 1.6, INK, 3, cut=False)
    a.circle(256, 366, 56, a.rad("#f0bf7d", "#c98a45"), stroke="#8a5523", sw=5)
    for x, y in ((236, 348), (272, 342), (284, 376), (244, 386), (258, 362)):
        a.ellipse(x, y, 7, 6, "#5a3418", stroke=None, sw=0, cut=False)
    p.arm(-62, 72, 30)
    p.arm(62, 72, -30)
    return a


def bunny_carrot():
    a = Art()
    p = Pal(a, 256, 330, "bunny", s=0.95)
    p.body()
    p.face("shy")
    a.path("M300 300 L380 210 Q396 202 402 216 Q398 232 316 316 Z", a.lin("#ffb35c", "#f07d2a", 0, 0, 1, 1), stroke="#b8561a", sw=4)
    a.path("M330 270 l12 6 M352 246 l10 6", stroke="#b8561a", sw=3, cut=False)
    for ang in (-60, -30, 0):
        leaf(a, 396, 214, ang - 20, 44, width=0.3)
    p.arm(52, 20, -30)
    p.arm(-104, 20, 20)
    return a


def duck_balloon():
    a = Art()
    p = Pal(a, 236, 330, "duck", s=0.95)
    a.path("M336 300 C350 240 360 200 382 170", stroke="#8a7a70", sw=3)
    a.ellipse(392, 120, 50, 58, a.rad("#ff8a8a", "#e23d4d", 0.35, 0.3, 0.8), stroke="#9e1f33", sw=4)
    a.path("M384 176 l8 -10 l8 10 Z", "#e23d4d", stroke="#9e1f33", sw=3)
    a.path("M370 92 Q376 80 390 78", stroke="#ffffff", sw=7, cut=False, op=0.6)
    p.body()
    p.face("happy")
    p.arm(-104, 20, 20)
    p.arm(100, 0, -40)
    return a


def bear_hug():
    a = Art()
    p = Pal(a, 256, 300, "bear")
    p.body()
    p.face("smile")
    a.rect(196, 300, 120, 100, a.lin("#fff7e8", "#efdcc0", 0, 0, 1, 1), r=26, sw=6)
    a.path("M196 330 L316 330 M196 370 L316 370", stroke="#e0a7b4", sw=8, cut=False)
    a.path("M256 300 L256 400", stroke="#e0a7b4", sw=8, cut=False)
    bow(a, 256, 300, 0.5, "#ff9fb6", "#ef6f93", "#a83960")
    p.arm(-66, 64, 40)
    p.arm(66, 64, -40)
    return a


STICKERS = {
    "flowers": [rose_bouquet, sunflower_bouquet, tulip_bundle, daisy_jar, lavender, peony,
                single_rose, babys_breath, forget_me_not, mixed_bouquet, cherry_branch, geranium],
    "friends": [pal_hello, pal_coffee, pal_work, pal_sleep, pal_love, pal_umbrella, pal_cake,
                pal_book, pal_angry, pal_gym, pal_noodles, pal_flower, cat_cookie, bunny_carrot,
                duck_balloon, bear_hug],
}


def crop_to_art(text):
    """Shrinks the 512 canvas to the drawn sticker plus a small margin, so the
    sticker's frame on the page hugs the art. Needs rsvg-convert and Pillow."""
    import io
    import subprocess
    from PIL import Image
    png = subprocess.run(["rsvg-convert", "-w", "512", "-h", "512"], input=text.encode(),
                         capture_output=True, check=True).stdout
    alpha = Image.open(io.BytesIO(png)).getchannel("A").point(lambda v: 255 if v > 8 else 0)
    left, top, right, bottom = alpha.getbbox()
    pad = 4
    left, top = max(0, left - pad), max(0, top - pad)
    right, bottom = min(512, right + pad), min(512, bottom + pad)
    w, h = right - left, bottom - top
    return text.replace('width="512" height="512" viewBox="0 0 512 512"',
                        f'width="{w}" height="{h}" viewBox="{left} {top} {w} {h}"', 1)


def main():
    os.makedirs(OUT, exist_ok=True)
    for pack, makers in STICKERS.items():
        for i, make in enumerate(makers, 1):
            name = f"{pack}-{i:02d}.svg"
            with open(os.path.join(OUT, name), "w") as f:
                f.write(crop_to_art(make().svg()))
    print(sum(len(v) for v in STICKERS.values()), "stickers")


if __name__ == "__main__":
    main()
