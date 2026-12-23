"""Иконки всех предметов — рисуются кодом: у каждой вещи своя картинка 24×24.

    python3 tools/build_icons.py

Берёт tools/art/icons_base.png (набор Ninja Adventure), дописывает снизу ряды с предметами в assets/images/icons.png
и их номера в sprites.json (icons: i_<id предмета>).
"""
import json
import math
import os
import re

from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IMG = os.path.join(ROOT, "assets", "images")
N = 24
PER = 16
DARK = (20, 24, 30)


def rgb(c):
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) if isinstance(c, str) else c


def mix(a, b, t):
    a, b = rgb(a), rgb(b)
    return tuple(round(a[i] * (1 - t) + b[i] * t) for i in range(3))


class Pic:
    def __init__(self):
        self.p = {}

    def _mask(self, fn):
        im = Image.new("1", (N, N))
        fn(ImageDraw.Draw(im))
        px = im.load()
        return {(x, y) for y in range(N) for x in range(N) if px[x, y]}

    def part(self, fn, color, bevel=1.0, hi=0.38, lo=0.34):
        m = self._mask(fn)
        c = rgb(color)
        for x, y in m:
            col = c
            if bevel:
                if (x, y - 1) not in m or (x - 1, y) not in m:
                    col = mix(c, (255, 255, 255), hi * bevel)
                elif (x, y + 1) not in m or (x + 1, y) not in m:
                    col = mix(c, (16, 10, 40), lo * bevel)
            self.p[(x, y)] = col
        return self

    def poly(self, pts, color, **k):
        return self.part(lambda d: d.polygon([(round(x), round(y)) for x, y in pts], fill=1, outline=1), color, **k)

    def oval(self, x0, y0, x1, y1, color, **k):
        return self.part(lambda d: d.ellipse([x0, y0, x1, y1], fill=1, outline=1), color, **k)

    def rect(self, x0, y0, x1, y1, color, **k):
        return self.part(lambda d: d.rectangle([x0, y0, x1, y1], fill=1), color, **k)

    def line(self, pts, color, w=1, **k):
        k.setdefault("bevel", 0 if w < 2 else 1)
        return self.part(lambda d: d.line([(round(x), round(y)) for x, y in pts], fill=1, width=w), color, **k)

    def arc(self, box, a0, a1, color, w=1, **k):
        k.setdefault("bevel", 0 if w < 2 else 1)
        return self.part(lambda d: d.arc(box, a0, a1, fill=1, width=w), color, **k)

    def dot(self, pts, color):
        for x, y in pts:
            self.p[(x, y)] = rgb(color)
        return self

    def cut(self, pts):
        for q in pts:
            self.p.pop(q, None)
        return self

    def image(self):
        im = Image.new("RGBA", (N, N))
        for (x, y) in list(self.p):
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (x + dx, y + dy)
                if q not in self.p and 0 <= q[0] < N and 0 <= q[1] < N:
                    im.putpixel(q, DARK + (255,))
        for (x, y), c in self.p.items():
            if 0 <= x < N and 0 <= y < N:
                im.putpixel((x, y), c + (255,))
        return im


WOOD, STEEL, GOLD, SILVER, LEATHER = "8A5A32", "C8D0DC", "E8B840", "D8DEE8", "9A6238"


def ax(t, s=0.0, x0=4.0, y0=19.5):
    """Точка на диагонали «рукоять → остриё»: t вдоль, s поперёк."""
    k = 0.7071
    return x0 + t * k + s * k, y0 - t * k + s * k


# ------------------------------------------------------------------ оружие

def sword(blade=STEEL, guard=GOLD, grip=LEATHER, style="straight", gem=None):
    p = Pic()
    wide = {"straight": 1.7, "great": 2.8, "rapier": 0.8, "katana": 1.4, "fang": 2.4, "wave": 1.8, "saw": 1.9, "short": 1.9}[style]
    end = 17 if style == "short" else 22.5
    left, right = [], []
    steps = 14
    for i in range(steps + 1):
        t = 7 + (end - 7) * i / steps
        f = i / steps
        bend = 0.0
        if style in ("katana", "fang"):
            bend = -3.6 * (f * f) * (1.0 if style == "katana" else 1.5) + 1.2 * f
        if style == "wave":
            bend = math.sin(f * 11) * 0.9
        ww = wide * (1 if f < 0.78 else max(0.15, (1 - f) / 0.22))
        if style == "fang":
            ww = wide * (1 - f * 0.8)
        if style == "saw":
            ww += 0.9 if i % 3 == 1 and f < 0.85 else 0
        left.append(ax(t, bend - ww))
        right.append(ax(t, bend + ww))
    p.poly(left + right[::-1], blade, hi=0.55)
    if style in ("straight", "great", "short"):
        p.line([ax(8), ax(end - 4)], mix(blade, "101828", 0.28))
    p.line([ax(1), ax(6)], grip, w=2)
    g = {"rapier": 3.4, "great": 4.8, "katana": 2.4}.get(style, 3.8)
    p.line([ax(6.6, -g), ax(6.6, g)], guard, w=2)
    if style == "rapier":
        p.arc([4, 12, 12, 20], 60, 250, guard)
    p.oval(3, 19, 5, 21, guard)
    if gem:
        a, b = ax(6.6)
        p.dot([(round(a), round(b)), (round(a) + 1, round(b))], gem)
    return p


def staff(orb, wood=WOOD, style="orb", metal=GOLD):
    p = Pic()
    p.line([ax(-1.5), ax(15)], wood, w=2)
    x, y = ax(18.5)
    x, y = round(x), round(y)
    if style == "crook":
        p.arc([x - 6, y - 4, x + 4, y + 6], 170, 80, wood, w=2)
        p.oval(x - 3, y - 1, x + 1, y + 3, orb)
    elif style == "crystal":
        p.poly([(x - 4, y + 4), (x - 3, y - 1), (x + 4, y - 4), (x + 1, y + 3)], orb, hi=0.6)
        p.line([ax(14, -2.5), ax(14, 2.5)], metal, w=2)
    elif style == "horns":
        p.arc([x - 8, y - 5, x + 1, y + 4], 90, 300, "E8E0D0", w=2)
        p.arc([x - 2, y - 1, x + 7, y + 8], 200, 60, "E8E0D0", w=2)
        p.oval(x - 2, y - 2, x + 2, y + 2, orb, hi=0.6)
    elif style == "sun":
        for a in range(8):
            p.line([(x, y), (x + 5.2 * math.cos(a * math.pi / 4), y + 5.2 * math.sin(a * math.pi / 4))], metal)
        p.oval(x - 3, y - 3, x + 3, y + 3, orb, hi=0.6)
    elif style == "ring":
        p.arc([x - 5, y - 5, x + 5, y + 5], 0, 360, metal, w=2)
        p.oval(x - 2, y - 2, x + 2, y + 2, orb, hi=0.6)
    else:
        p.line([ax(14.5, -2.6), ax(17, -3.6)], metal, w=2)
        p.line([ax(14.5, 2.6), ax(17, 3.6)], metal, w=2)
        p.oval(x - 3, y - 3, x + 3, y + 3, orb, hi=0.6)
    p.dot([(x - 1, y - 1)], "FFFFFF")
    return p


def axe(head=STEEL, wood=WOOD, double=True):
    p = Pic()
    p.line([ax(-1), ax(20)], wood, w=2)
    p.poly([ax(12, -1), ax(10, -8), ax(15, -9), ax(20, -7), ax(17, -1)], head, hi=0.55)
    if double:
        p.poly([ax(12, 1), ax(10, 7), ax(14, 8.5), ax(19, 7), ax(17, 1)], head, hi=0.55)
    return p


def hammer(head=STEEL, wood=WOOD, trim=None):
    p = Pic()
    p.line([ax(-1), ax(16)], wood, w=2)
    p.poly([ax(12.5, -6.5), ax(19, -6.5), ax(19, 6.5), ax(12.5, 6.5)], head, hi=0.5)
    if trim:
        p.line([ax(13.5, -4), ax(18.5, -4)], trim)
        p.line([ax(13.5, 4), ax(18.5, 4)], trim)
    return p


def pick(head=STEEL):
    p = Pic()
    p.line([ax(-1), ax(17)], WOOD, w=2)
    p.arc([5, 2, 25, 22], 185, 275, head, w=3)
    return p


def bow():
    p = Pic()
    p.line([(6, 3), (18, 20)], "E8E8F0")
    p.arc([1, 1, 21, 22], 255, 60, "A06A38", w=3)
    p.line([(3, 19), (19, 5)], "D8B070")
    p.poly([(18, 3), (21, 3), (21, 6)], STEEL)
    return p


def trident(c="E8ECF4"):
    p = Pic()
    p.line([ax(-1.5), ax(16)], "D0D4E0", w=2)
    p.line([ax(14.5, -4), ax(14.5, 4)], c, w=2)
    for s in (-4, 0, 4):
        p.line([ax(14.5, s), ax(21.5 - abs(s) * 0.3, s)], c)
    p.oval(10, 12, 12, 14, "C03030")
    return p


def rod():
    p = Pic()
    p.line([(4, 21), (17, 3)], "A06A38", w=2)
    p.line([(17, 3), (20, 13)], "E0E8F0")
    p.oval(18, 14, 21, 17, "E04838")
    p.oval(6, 15, 9, 18, "6A7080")
    return p


# ------------------------------------------------------------------ одежда

def shirt(c, trim=None, mail=False, emblem=None, plate=False, fur=None):
    p = Pic()
    trim = trim or mix(c, "000000", 0.35)
    p.poly([(2, 9), (7, 4), (9, 10), (5, 13)], c)
    p.poly([(21, 9), (16, 4), (14, 10), (18, 13)], c)
    p.poly([(6, 4), (17, 4), (17, 20), (6, 20)], c)
    if mail:
        d = mix(c, "101020", 0.35)
        p.dot([(x, y) for y in range(7, 20, 2) for x in range(7 + (y // 2) % 2, 17, 2)], d)
    if plate:
        p.oval(1, 4, 7, 10, mix(c, "FFFFFF", 0.15))
        p.oval(16, 4, 22, 10, mix(c, "FFFFFF", 0.15))
        p.line([(11, 8), (11, 19)], mix(c, "101020", 0.4))
        p.line([(7, 13), (10, 15)], mix(c, "101020", 0.4))
        p.line([(16, 13), (13, 15)], mix(c, "101020", 0.4))
    p.rect(6, 17, 17, 18, trim)
    p.poly([(9, 3), (14, 3), (12, 7), (11, 7)], trim)
    if fur:
        p.oval(4, 2, 9, 7, fur)
        p.oval(14, 2, 19, 7, fur)
        p.oval(8, 2, 15, 6, fur)
    if emblem:
        p.oval(10, 9, 13, 12, emblem)
    return p


def robe(c, trim=GOLD, hood=True, star=None):
    p = Pic()
    p.poly([(3, 14), (8, 6), (9, 13), (5, 17)], c)
    p.poly([(20, 14), (15, 6), (14, 13), (18, 17)], c)
    p.poly([(8, 6), (15, 6), (18, 21), (5, 21)], c)
    if hood:
        p.poly([(7, 7), (9, 2), (14, 2), (16, 7), (12, 9), (11, 9)], mix(c, "000000", 0.18))
        p.poly([(9, 6), (11, 3), (12, 3), (14, 6), (12, 8), (11, 8)], mix(c, "000000", 0.6), bevel=0)
    p.line([(11, 9), (11, 20)], trim)
    p.line([(5, 21), (18, 21)], trim)
    p.rect(8, 13, 15, 14, trim)
    if star:
        p.dot([(8, 17), (15, 17), (7, 19), (16, 19), (9, 11), (14, 11)], star)
    return p


def cloak(c, clasp=GOLD, fur=None, torn=False):
    p = Pic()
    p.poly([(7, 4), (16, 4), (21, 20), (16, 21), (12, 19), (7, 21), (2, 20)], c)
    p.line([(9, 7), (7, 18)], mix(c, "000000", 0.3))
    p.line([(14, 7), (16, 18)], mix(c, "000000", 0.3))
    if torn:
        p.cut([(4, 20), (5, 20), (4, 19), (11, 20), (12, 19), (18, 20), (17, 20), (18, 19), (8, 21), (15, 21)])
    if fur:
        for x in (5, 9, 13):
            p.oval(x, 2, x + 5, 7, fur)
    else:
        p.rect(8, 3, 15, 5, mix(c, "000000", 0.25))
    p.oval(10, 5, 13, 8, clasp)
    return p


# ------------------------------------------------------------------ голова, руки, ноги

def helm(c=STEEL, plume=None):
    p = Pic()
    if plume:
        p.poly([(11, 1), (18, 2), (20, 8), (15, 6)], plume)
    p.poly([(5, 12), (7, 5), (12, 3), (17, 5), (19, 12), (19, 19), (14, 20), (14, 14), (9, 14), (9, 20), (4, 19)], c)
    p.rect(5, 11, 18, 12, mix(c, "000000", 0.35))
    return p


def crown(c=GOLD, gem="D03048"):
    p = Pic()
    p.poly([(3, 18), (3, 7), (7, 12), (11, 4), (12, 4), (16, 12), (20, 7), (20, 18)], c, hi=0.5)
    p.rect(3, 16, 20, 19, mix(c, "803000", 0.25))
    p.dot([(11, 17), (12, 17), (11, 18), (12, 18)], gem)
    p.dot([(6, 17), (17, 17)], mix(gem, "FFFFFF", 0.4))
    return p


def hat(c="3A4A8A", band=GOLD):
    p = Pic()
    p.poly([(7, 15), (9, 7), (15, 2), (18, 3), (15, 7), (17, 15)], c)
    p.oval(1, 13, 22, 19, c)
    p.rect(7, 13, 16, 14, band)
    return p


def cap(c="B04838", trim="F0E0C0"):
    p = Pic()
    p.part(lambda d: d.pieslice([4, 4, 19, 22], 180, 360, fill=1), c)
    p.rect(3, 13, 20, 16, trim)
    p.oval(10, 2, 13, 5, trim)
    return p


def antlers(c="CFE6F6"):
    p = Pic()
    for sx in (1, -1):
        def m(x):
            return x if sx == 1 else 23 - x
        p.line([(m(11), 20), (m(8), 13), (m(3), 8), (m(3), 3)], c, w=2)
        p.line([(m(6), 11), (m(8), 5)], c, w=2)
    p.oval(9, 17, 14, 22, mix(c, "6080A0", 0.4))
    return p


def wreath(c="5AA048", gold=GOLD):
    p = Pic()
    p.arc([3, 3, 20, 20], 300, 240, c, w=3)
    for a in range(-40, 230, 30):
        x, y = 11.5 + 8.5 * math.cos(math.radians(a)), 11.5 + 8.5 * math.sin(math.radians(a))
        p.oval(x - 1.5, y - 1.5, x + 1.5, y + 1.5, mix(c, "E8F080", 0.25))
    p.oval(10, 18, 13, 21, gold)
    return p


def glove(c, cuff=GOLD):
    p = Pic()
    p.poly([(7, 21), (6, 11), (9, 9), (17, 9), (18, 14), (16, 21)], c)
    for x in (7, 10, 13, 16):
        p.rect(x, 4 + (1 if x in (7, 16) else 0), x + 1, 10, c)
    p.poly([(6, 16), (2, 12), (4, 10), (7, 12)], c)
    p.rect(7, 18, 16, 21, cuff)
    return p


def boots(c=LEATHER, trim=GOLD):
    p = Pic()
    for x in (2, 12):
        p.poly([(x + 1, 5), (x + 6, 5), (x + 6, 14), (x + 9, 16), (x + 9, 19), (x + 1, 19)], c)
        p.rect(x + 1, 5, x + 6, 7, trim)
        p.line([(x + 1, 20), (x + 9, 20)], mix(c, "000000", 0.5))
    return p


def belt(c=LEATHER, buckle=GOLD):
    p = Pic()
    p.oval(1, 6, 22, 18, c)
    p.cut([(x, y) for (x, y) in list(p.p) if ((x - 11.5) / 8.6) ** 2 + ((y - 10.2) / 3.0) ** 2 < 1])
    p.rect(7, 13, 16, 20, buckle, hi=0.5)
    p.oval(10, 15, 13, 18, "C03838")
    return p


def glasses():
    p = Pic()
    p.rect(2, 9, 21, 10, "30343C")
    p.oval(2, 8, 10, 16, "2A3A6A", hi=0.7)
    p.oval(13, 8, 21, 16, "2A3A6A", hi=0.7)
    p.dot([(4, 10), (5, 10), (15, 10), (16, 10)], "C8E0FF")
    return p


def scarf(c="E0C8E8", c2="B898C8"):
    p = Pic()
    p.oval(4, 3, 19, 12, c)
    p.cut([(x, y) for (x, y) in list(p.p) if ((x - 11.5) / 5.0) ** 2 + ((y - 6.4) / 2.0) ** 2 < 1])
    p.poly([(12, 10), (17, 10), (19, 21), (14, 21)], c)
    for y in (13, 16, 19):
        p.line([(13 + (y - 10) // 4, y), (17 + (y - 10) // 5, y)], c2)
    return p


def santa_cap():
    p = Pic()
    p.poly([(4, 16), (7, 7), (13, 3), (19, 6), (21, 12), (18, 10), (18, 16)], "D03038")
    p.line([(9, 9), (14, 6)], "F06058")
    p.oval(2, 14, 20, 20, "F4F0EC")
    p.oval(18, 10, 23, 15, "FFFFFF")
    return p


def wood_star():
    p = Pic()
    pts = []
    for i in range(10):
        r = (11.2 if i % 2 == 0 else 4.9) * (1.06 if i == 2 else 0.9 if i == 6 else 1)
        a = -math.pi / 2 + i * math.pi / 5 + 0.12
        pts.append((11.5 + r * math.cos(a), 12.5 + r * math.sin(a)))
    p.poly(pts, "C08A50")
    p.line([(11, 4), (11, 11)], "E8C088")
    p.line([(11, 12), (17, 19)], "8A5A32")
    p.line([(11, 12), (5, 18)], "8A5A32")
    p.line([(14, 11), (19, 9)], "E8C088")
    return p


def ribbon(c="D03040"):
    p = Pic()
    p.poly([(11, 9), (3, 4), (2, 13)], c)
    p.poly([(12, 9), (20, 4), (21, 13)], c)
    p.poly([(11, 11), (6, 21), (9, 20), (12, 12)], c)
    p.poly([(12, 11), (17, 21), (14, 20), (11, 12)], c)
    p.oval(9, 7, 14, 12, mix(c, "FFFFFF", 0.2))
    return p


# ------------------------------------------------------------------ украшения

def ring(metal=GOLD, gem="4080E0", big=False):
    p = Pic()
    p.arc([4, 8, 19, 22], 0, 360, metal, w=3, hi=0.55)
    r = 4 if big else 3
    p.poly([(11.5 - r, 6), (11.5, 6 - r), (11.5 + r, 6), (11.5, 6 + r + 1)], gem, hi=0.65)
    p.dot([(11, 5)], "FFFFFF")
    return p


def bracelet(c=GOLD, gem=None, beads=None):
    p = Pic()
    if beads:
        for i in range(12):
            a = i * math.pi / 6
            x, y = 11.5 + 8 * math.cos(a), 12 + 6.5 * math.sin(a)
            p.oval(x - 2, y - 2, x + 2, y + 2, beads[i % len(beads)])
        return p
    p.arc([2, 5, 21, 20], 0, 360, c, w=4, hi=0.5)
    if gem:
        p.oval(9, 15, 14, 20, gem, hi=0.6)
    return p


def amulet(c, cord="B89060", shape="round", metal=GOLD):
    p = Pic()
    p.arc([5, -5, 18, 14], 15, 165, cord)
    p.line([(5, 4), (6, 9)], cord)
    p.line([(18, 4), (17, 9)], cord)
    if shape == "round":
        p.oval(6, 10, 17, 21, metal)
        p.oval(8, 12, 15, 19, c, hi=0.6)
    elif shape == "fang":
        p.rect(9, 10, 14, 12, metal)
        p.poly([(9, 12), (14, 12), (13, 17), (10, 22), (9, 17)], c, hi=0.5)
    elif shape == "drop":
        p.poly([(11, 9), (12, 9), (16, 16), (14, 20), (9, 20), (7, 16)], c, hi=0.6)
    elif shape == "cross":
        p.rect(10, 10, 13, 21, metal, hi=0.5)
        p.rect(7, 13, 16, 16, metal, hi=0.5)
        p.oval(10, 13, 13, 16, c)
    elif shape == "eye":
        p.poly([(4, 15), (9, 11), (14, 11), (19, 15), (14, 19), (9, 19)], "F0F0F4")
        p.oval(9, 12, 14, 18, c, hi=0.3)
        p.dot([(11, 14), (12, 14), (11, 15), (12, 15), (11, 16), (12, 16)], "101018")
    elif shape == "paper":
        p.rect(7, 10, 16, 21, "F0E4C8")
        p.line([(9, 13), (14, 13)], c)
        p.line([(11, 12), (11, 19)], c)
        p.line([(9, 16), (14, 18)], c)
    p.dot([(10, 13)], "FFFFFF")
    return p


def coin(c="C07838", hole=False):
    p = Pic()
    p.oval(4, 4, 19, 19, c, hi=0.5)
    p.oval(7, 7, 16, 16, mix(c, "000000", 0.15), hi=0.2)
    p.rect(11, 9, 12, 14, mix(c, "FFFFFF", 0.4), bevel=0)
    return p


def brooch(c, metal=GOLD, wings=False):
    p = Pic()
    if wings:
        p.poly([(9, 12), (1, 5), (3, 14), (8, 17)], "F0F4FC")
        p.poly([(14, 12), (22, 5), (20, 14), (15, 17)], "F0F4FC")
    for a in range(8):
        x, y = 11.5 + 7 * math.cos(a * math.pi / 4), 12 + 7 * math.sin(a * math.pi / 4)
        p.oval(x - 2, y - 2, x + 2, y + 2, metal)
    p.oval(5, 6, 18, 18, metal, hi=0.5)
    p.oval(8, 9, 15, 15, c, hi=0.65)
    return p


def badge(c, sign=GOLD, kind="star"):
    p = Pic()
    p.poly([(3, 3), (20, 3), (20, 13), (12, 21), (11, 21), (3, 13)], sign)
    p.poly([(5, 5), (18, 5), (18, 12), (12, 18), (11, 18), (5, 12)], c)
    if kind == "star":
        p.poly([(11, 6), (13, 10), (17, 10), (13, 12), (14, 16), (11, 13), (9, 16), (10, 12), (6, 10), (10, 10)], sign)
    elif kind == "wolf":
        p.poly([(7, 6), (10, 9), (13, 9), (16, 6), (16, 12), (12, 16), (11, 16), (7, 12)], sign)
    elif kind == "bar":
        p.line([(6, 6), (17, 15)], sign, w=3)
    return p


def fan(c="C8443A"):
    p = Pic()
    p.part(lambda d: d.pieslice([1, 3, 22, 24], 200, 340, fill=1), c)
    for a in (205, 230, 255, 280, 305, 332):
        p.line([(11, 13), (11.5 + 10 * math.cos(math.radians(a)), 13.5 + 10 * math.sin(math.radians(a)))], mix(c, "FFF0C0", 0.6))
    p.line([(11, 13), (11, 21)], WOOD, w=2)
    return p


def lantern():
    p = Pic()
    p.arc([7, 1, 16, 10], 180, 360, "8A909C", w=2)
    p.rect(6, 6, 17, 8, "5A6270")
    p.rect(7, 9, 16, 17, "FFD860", hi=0.6)
    p.oval(9, 10, 14, 16, "FFF6C0")
    p.line([(7, 9), (7, 17)], "5A6270")
    p.line([(16, 9), (16, 17)], "5A6270")
    p.rect(5, 18, 18, 20, "5A6270")
    return p


def banner(c="6A2A78", sign="F0D060"):
    p = Pic()
    p.line([(5, 2), (5, 22)], WOOD, w=2)
    p.poly([(7, 3), (21, 3), (18, 8), (21, 14), (7, 14)], c)
    p.oval(10, 6, 14, 11, sign)
    return p


def heart(c, vein=None):
    p = Pic()
    p.oval(3, 4, 12, 13, c)
    p.oval(11, 4, 20, 13, c)
    p.poly([(4, 10), (19, 10), (12, 20), (11, 20)], c, hi=0)
    p.oval(5, 6, 9, 9, mix(c, "FFFFFF", 0.45), bevel=0)
    if vein:
        p.line([(11, 8), (13, 12), (10, 15), (12, 19)], vein)
        p.line([(13, 12), (17, 10)], vein)
    return p


def shard(c, metal=False):
    p = Pic()
    p.poly([(5, 20), (7, 8), (14, 2), (18, 9), (14, 21)], c, hi=0.6)
    p.line([(7, 8), (12, 12), (14, 21)], mix(c, "FFFFFF", 0.5))
    p.line([(12, 12), (18, 9)], mix(c, "FFFFFF", 0.5))
    if metal:
        p.line([(6, 18), (13, 19)], GOLD)
    return p


def doll(body, head="F0C8A0", hair="6A4028", two=False):
    p = Pic()
    for dx in ((-5, 5) if two else (0,)):
        p.poly([(9 + dx, 12), (14 + dx, 12), (16 + dx, 20), (7 + dx, 20)], body if dx <= 0 else mix(body, "4060C0", 0.7))
        p.oval(8 + dx, 4, 15 + dx, 12, head)
        p.part(lambda d: d.pieslice([8 + dx, 3, 15 + dx, 12], 170, 370, fill=1), hair)
        p.dot([(10 + dx, 9), (13 + dx, 9)], "101018")
    p.rect(3 if two else 6, 20, 20 if two else 17, 21, WOOD)
    return p


def eye(c="58B040"):
    p = Pic()
    p.oval(3, 3, 20, 20, "F2F0EC")
    p.oval(8, 7, 17, 16, c, hi=0.3)
    p.oval(11, 9, 14, 14, "101018", bevel=0)
    p.dot([(10, 9), (11, 9)], "FFFFFF")
    p.line([(4, 15), (7, 17)], "D05858")
    return p


# ------------------------------------------------------------------ еда и зелья

def potion(c, style="round", cork="B08050", glow=False):
    p = Pic()
    glass = mix(c, "FFFFFF", 0.72)
    if style == "tall":
        p.rect(8, 8, 15, 21, glass)
        p.rect(9, 12, 14, 20, c)
        p.rect(9, 4, 14, 8, glass)
        p.rect(9, 2, 14, 4, cork)
    elif style == "flask":
        p.poly([(9, 6), (14, 6), (14, 11), (20, 20), (3, 20), (9, 11)], glass)
        p.poly([(9, 13), (14, 13), (18, 19), (5, 19)], c)
        p.rect(9, 2, 14, 5, cork)
    elif style == "vial":
        p.poly([(9, 5), (14, 5), (14, 19), (12, 21), (11, 21), (9, 19)], glass)
        p.rect(10, 10, 13, 18, c)
        p.rect(8, 2, 15, 4, cork)
    else:
        p.rect(9, 4, 14, 9, glass)
        p.oval(4, 8, 19, 21, glass)
        p.part(lambda d: d.chord([5, 9, 18, 20], -10, 190, fill=1), c)
        p.rect(9, 2, 14, 4, cork)
    p.dot([(8, 13), (8, 14), (9, 12)] if style != "vial" else [(10, 8), (10, 9)], "FFFFFF")
    if glow:
        p.dot([(12, 16), (14, 18), (10, 18), (13, 14)], "FFFFFF")
    return p


def bowl(c, bits=(), clay="A8643C", steam=True):
    p = Pic()
    p.part(lambda d: d.chord([2, 3, 21, 21], 0, 180, fill=1), clay)
    p.oval(2, 9, 21, 15, clay)
    p.oval(4, 10, 19, 14, c, hi=0.25)
    for i, b in enumerate(bits):
        x = 6 + i * 3
        p.dot([(x, 11 + i % 2), (x + 1, 11 + i % 2), (x, 12 + i % 2)], b)
    p.rect(8, 21, 15, 22, mix(clay, "000000", 0.3))
    if steam:
        p.dot([(8, 7), (9, 6), (8, 5), (9, 4), (14, 7), (15, 6), (14, 5), (15, 4)], "E8F0F8")
    return p


def mug(c, clay="E8E0D0"):
    p = Pic()
    p.arc([14, 9, 22, 18], 270, 90, clay, w=2)
    p.poly([(4, 8), (17, 8), (16, 20), (5, 20)], clay)
    p.oval(4, 6, 17, 10, c, hi=0.2)
    p.dot([(8, 4), (9, 3), (8, 2), (12, 4), (13, 3), (12, 2)], "E8F0F8")
    p.dot([(9, 14), (11, 13), (12, 15), (10, 16)], "6AA858")
    return p


def loaf(c="D8984C", style="round"):
    p = Pic()
    if style == "round":
        p.oval(2, 6, 21, 19, c)
        for x in (7, 11, 15):
            p.line([(x, 9), (x + 2, 13)], mix(c, "FFF0C8", 0.65), w=1)
    elif style == "biscuit":
        p.rect(4, 5, 19, 18, c)
        p.dot([(x, y) for x in (7, 11, 15) for y in (8, 12, 16)], mix(c, "402000", 0.5))
    elif style == "honey":
        p.oval(2, 8, 21, 20, "C07A38")
        p.part(lambda d: d.chord([3, 6, 20, 17], 170, 370, fill=1), "F0B030", hi=0.6)
        p.rect(7, 11, 8, 16, "F0B030")
        p.rect(14, 11, 15, 14, "F0B030")
    else:
        p.poly([(3, 17), (3, 10), (6, 6), (17, 6), (20, 10), (20, 17)], c)
        p.poly([(5, 15), (5, 11), (7, 8), (16, 8), (18, 11), (18, 15)], "FBF2DC", hi=0.1)
    return p


def pie():
    p = Pic()
    p.poly([(2, 13), (13, 5), (21, 13), (21, 17), (3, 18)], "D89048")
    p.poly([(4, 14), (13, 8), (19, 13)], "E87A28", hi=0.2)
    p.line([(3, 16), (20, 15)], "F0C078", w=2)
    p.oval(9, 4, 14, 8, "FFF8EC")
    return p


def carrot():
    p = Pic()
    p.poly([(13, 7), (17, 11), (5, 21), (3, 20)], "F08028")
    p.line([(9, 14), (11, 15)], "B85818")
    p.line([(7, 17), (8, 18)], "B85818")
    for a, b in ((15, 2), (19, 3), (21, 7)):
        p.line([(15, 9), (a, b)], "4A9A3C", w=2)
    return p


def pumpkin():
    p = Pic()
    p.oval(2, 7, 12, 20, "E07820")
    p.oval(11, 7, 21, 20, "E07820")
    p.oval(6, 6, 17, 21, "F08C30")
    p.line([(11, 3), (12, 7)], "4A8A38", w=2)
    p.line([(13, 4), (17, 5)], "4A8A38")
    return p


def fish(c, fin, big=False):
    p = Pic()
    p.poly([(15, 12), (22, 6), (21, 12), (22, 18)], fin)
    p.oval(2, 5 if big else 7, 17, 19 if big else 17, c)
    p.poly([(8, 5 if big else 7), (13, 2 if big else 4), (13, 7 if big else 8)], fin)
    p.dot([(5, 11)], "101018")
    p.dot([(9, 13), (11, 12), (13, 13), (11, 15)], mix(c, "FFFFFF", 0.5))
    p.arc([3, 8, 9, 17], 300, 60, mix(c, "000000", 0.3))
    return p


def meat(c="B85A34", bone="F4ECD8"):
    p = Pic()
    p.line([(14, 14), (19, 19)], bone, w=3)
    p.oval(17, 19, 20, 22, bone)
    p.oval(19, 17, 22, 20, bone)
    p.oval(2, 3, 16, 16, c)
    p.oval(5, 5, 10, 9, mix(c, "FFD0A0", 0.45), bevel=0)
    return p


def skewer():
    p = Pic()
    p.line([(3, 21), (21, 3)], "D8C090")
    for i, c in enumerate(("B8542E", "E0A040", "B8542E", "6AA040")):
        x, y = 7 + i * 3.4, 17 - i * 3.4
        p.oval(x - 3, y - 3, x + 2, y + 2, c)
    return p


def jar(c="F0A828"):
    p = Pic()
    p.oval(4, 6, 19, 21, mix(c, "FFFFFF", 0.35))
    p.oval(6, 9, 17, 20, c)
    p.rect(6, 3, 17, 7, "C88850")
    p.rect(8, 12, 15, 16, "FBF0D0")
    p.dot([(11, 13), (12, 13), (10, 14), (13, 14), (11, 15), (12, 15)], c)
    return p


def nuts():
    p = Pic()
    for x, y in ((2, 9), (11, 11), (7, 3)):
        p.oval(x, y + 2, x + 9, y + 10, "B87838")
        p.part(lambda d: d.chord([x, y, x + 9, y + 9], 180, 360, fill=1), "7A4A28")
    return p


def herb(c="58A840", c2="8AD060", flower=None):
    p = Pic()
    p.line([(11, 22), (11, 10)], mix(c, "000000", 0.3), w=2)
    for a, b, d, e in ((11, 16, 3, 11), (12, 16, 20, 11), (11, 12, 5, 4), (12, 12, 18, 4), (11, 10, 11, 1)):
        mx, my = (a + d) / 2, (b + e) / 2
        nx, ny = -(e - b) * 0.22, (d - a) * 0.22
        p.poly([(a, b), (mx + nx, my + ny), (d, e), (mx - nx, my - ny)], c if e > 8 else c2)
    if flower:
        for x, y in ((4, 9), (17, 9), (10, 2)):
            p.oval(x, y, x + 3, y + 3, flower)
    return p


def feast():
    p = Pic()
    p.oval(1, 13, 22, 21, "D8DEE8")
    p.oval(5, 5, 18, 18, "C0683A")
    p.oval(7, 7, 12, 10, "E8A870", bevel=0)
    p.line([(17, 9), (21, 6)], "F4ECD8", w=2)
    for x, c in ((2, "6AB04A"), (18, "E04838"), (5, "F0C040"), (15, "6AB04A")):
        p.oval(x, 15, x + 3, 18, c)
    return p


# ------------------------------------------------------------------ материалы

def pelt(c, c2=None):
    p = Pic()
    p.poly([(4, 2), (8, 5), (15, 5), (19, 2), (21, 5), (18, 9), (18, 14), (22, 19), (19, 21), (14, 18), (12, 22), (11, 22), (9, 18), (4, 21), (1, 19), (5, 14), (5, 9), (2, 5)], c)
    p.oval(8, 8, 15, 16, c2 or mix(c, "FFFFFF", 0.3), bevel=0.4)
    p.dot([(7, 12), (6, 15), (17, 12), (16, 16), (11, 18)], mix(c, "000000", 0.35))
    return p


def fang(c="F4ECD4", n=1, tip=None):
    p = Pic()
    if n == 1:
        p.poly([(5, 3), (13, 3), (16, 10), (18, 21), (10, 15), (5, 9)], c, hi=0.4)
        if tip:
            p.poly([(15, 13), (18, 21), (12, 17)], tip)
    else:
        p.poly([(2, 3), (9, 3), (9, 10), (8, 20), (4, 12)], c)
        p.poly([(13, 3), (20, 3), (19, 12), (15, 20), (14, 10)], c)
    return p


def horn(c="E8DCC0", c2="B09870"):
    p = Pic()
    p.poly([(3, 21), (10, 21), (14, 15), (20, 3), (12, 8), (5, 13)], c)
    for a, b in (((5, 16), (11, 19)), ((8, 12), (14, 15)), ((12, 8), (16, 11))):
        p.line([a, b], c2)
    return p


def gel(c):
    p = Pic()
    p.poly([(3, 18), (5, 10), (10, 5), (13, 5), (18, 10), (20, 18), (17, 21), (6, 21)], c)
    p.oval(7, 9, 10, 12, "FFFFFF", bevel=0)
    p.dot([(14, 15), (15, 16), (12, 18)], mix(c, "FFFFFF", 0.6))
    return p


def bark():
    p = Pic()
    p.poly([(5, 3), (17, 2), (19, 20), (13, 22), (6, 20)], "7A5434")
    for x in (8, 11, 15):
        p.line([(x, 5), (x + 1, 11), (x, 19)], "50341E")
    p.oval(10, 10, 13, 14, "50341E", bevel=0)
    p.dot([(6, 6), (7, 7), (6, 8), (16, 16), (17, 17)], "6AA048")
    return p


def ore(c, rock="7A7480"):
    p = Pic()
    p.poly([(2, 15), (5, 7), (12, 3), (19, 7), (21, 16), (16, 21), (6, 21)], rock)
    for x, y, r in ((6, 9, 2), (12, 6, 2), (15, 12, 3), (8, 15, 2), (12, 17, 1)):
        p.oval(x, y, x + r + 1, y + r, c, hi=0.6)
    return p


def crystal(c, base=None, n=3):
    p = Pic()
    if n >= 3:
        p.poly([(2, 20), (3, 11), (6, 8), (9, 20)], mix(c, "000030", 0.15), hi=0.5)
        p.poly([(14, 20), (17, 9), (20, 12), (21, 20)], mix(c, "000030", 0.15), hi=0.5)
    p.poly([(7, 21), (7, 8), (11, 1), (12, 1), (16, 8), (16, 21)], c, hi=0.65)
    p.line([(11, 3), (11, 20)], mix(c, "FFFFFF", 0.55))
    if base:
        p.oval(3, 18, 20, 22, base)
    return p


def wing(c="5A4A68"):
    p = Pic()
    p.poly([(2, 5), (12, 3), (21, 9), (18, 12), (18, 18), (14, 14), (11, 20), (8, 13), (4, 15)], c)
    for q in ((20, 9), (17, 16), (11, 18), (5, 14)):
        p.line([(4, 6), q], mix(c, "FFFFFF", 0.35))
    return p


def silk():
    p = Pic()
    p.rect(5, 2, 18, 4, WOOD)
    p.rect(5, 19, 18, 21, WOOD)
    p.oval(4, 4, 19, 19, "EEF0F6")
    for y in (7, 10, 13, 16):
        p.line([(5, y), (18, y - 1)], "B8C0D4")
    return p


def bone():
    p = Pic()
    p.line([(6, 17), (17, 6)], "EFE6D0", w=4)
    for x, y in ((2, 15), (5, 18), (15, 2), (18, 5)):
        p.oval(x, y, x + 4, y + 4, "EFE6D0")
    return p


def rattle():
    p = Pic()
    p.line([(5, 20), (12, 12)], "8A5A32", w=3)
    p.oval(9, 3, 20, 14, "EFE6D0", hi=0.6)
    p.line([(11, 9), (18, 8)], "4A9A78")
    p.dot([(13, 5), (16, 5), (14, 11), (17, 11)], "B07838")
    p.line([(3, 19), (7, 22)], "4A9A78")
    return p


def scale(c, n=1):
    p = Pic()
    if n > 1:
        for x, y in ((2, 3), (11, 3), (7, 11)):
            p.poly([(x, y), (x + 9, y), (x + 9, y + 5), (x + 5, y + 10), (x + 4, y + 10), (x, y + 5)], c, hi=0.5)
        return p
    p.poly([(4, 3), (19, 3), (20, 12), (12, 22), (11, 22), (3, 12)], c, hi=0.5)
    p.arc([6, 4, 17, 16], 20, 160, mix(c, "FFFFFF", 0.5))
    p.arc([6, 0, 17, 11], 20, 160, mix(c, "000000", 0.35))
    return p


def dust(c, bag="8A7058"):
    p = Pic()
    p.poly([(7, 8), (16, 8), (20, 18), (17, 21), (6, 21), (3, 18)], bag)
    p.rect(8, 6, 15, 8, "D8B048")
    p.poly([(6, 2), (17, 2), (15, 6), (8, 6)], bag)
    p.oval(8, 12, 15, 18, c, hi=0.6)
    p.dot([(4, 4), (19, 5), (20, 10), (3, 11)], c)
    return p


def flame():
    p = Pic()
    p.poly([(11, 1), (17, 9), (20, 8), (20, 16), (15, 22), (8, 22), (3, 16), (4, 9), (8, 12)], "E04820")
    p.poly([(12, 8), (16, 14), (15, 19), (12, 21), (9, 20), (7, 15), (10, 14)], "F89828", hi=0.2)
    p.oval(10, 15, 13, 20, "FFF0A0", bevel=0)
    return p


def ingot(c):
    p = Pic()
    p.poly([(2, 17), (6, 9), (18, 6), (22, 13), (18, 18), (5, 21)], c, hi=0.3)
    p.poly([(6, 9), (18, 6), (19, 10), (7, 13)], mix(c, "FFFFFF", 0.4), hi=0.5)
    p.line([(7, 13), (5, 21)], mix(c, "000000", 0.3))
    return p


def seeds(c):
    p = Pic()
    p.poly([(6, 8), (17, 8), (20, 18), (17, 21), (6, 21), (3, 18)], "C8A878")
    p.rect(7, 6, 16, 8, "8A5A32")
    p.poly([(5, 2), (18, 2), (15, 6), (8, 6)], "C8A878")
    p.oval(8, 11, 15, 18, "F4ECD8")
    p.oval(10, 12, 13, 17, c)
    return p


def ink():
    p = Pic()
    p.poly([(4, 21), (4, 13), (8, 9), (15, 9), (19, 13), (19, 21)], "5A6A90", hi=0.5)
    p.rect(6, 14, 17, 20, "1E1638")
    p.rect(8, 5, 15, 9, "8A5A32")
    p.dot([(7, 12), (8, 11), (7, 16)], "FFFFFF")
    p.oval(10, 15, 13, 18, "6A48A8")
    return p


def tuft(c="F6F0E0", c2="E8C860"):
    p = Pic()
    for x, y in ((3, 9), (8, 5), (13, 8), (6, 12), (11, 12)):
        p.oval(x, y, x + 8, y + 8, c)
    p.dot([(6, 11), (10, 7), (16, 11), (9, 15), (14, 16)], c2)
    p.rect(9, 18, 14, 20, "C04838")
    return p


def core(c, ringc=GOLD, crack=None):
    p = Pic()
    p.oval(3, 3, 20, 20, c, hi=0.6)
    p.oval(7, 7, 16, 16, mix(c, "FFFFFF", 0.45), bevel=0)
    p.oval(10, 10, 13, 13, "FFFFFF", bevel=0)
    p.arc([1, 7, 22, 16], 0, 180, ringc)
    if crack:
        p.line([(6, 5), (9, 9), (7, 13)], crack)
        p.line([(17, 6), (15, 11), (18, 15)], crack)
    return p


# ------------------------------------------------------------------ книги, письма, ключевое

def book(c, sign=GOLD, kind="gem"):
    p = Pic()
    p.poly([(4, 4), (17, 2), (20, 18), (7, 21)], c)
    p.poly([(7, 21), (20, 18), (20, 20), (8, 23)], "F4ECD8", hi=0.1)
    p.line([(4, 4), (7, 21)], mix(c, "000000", 0.4), w=2)
    if kind == "gem":
        p.poly([(12, 7), (15, 11), (13, 15), (10, 12)], sign, hi=0.5)
    elif kind == "eye":
        p.oval(9, 9, 15, 13, "F4F0E4")
        p.oval(11, 10, 13, 12, sign)
    elif kind == "paw":
        p.oval(11, 11, 14, 14, sign)
        p.dot([(10, 9), (12, 8), (14, 8), (15, 10)], sign)
    elif kind == "lines":
        for y in (7, 10, 13):
            p.line([(9 + y // 6, y), (14 + y // 6, y - 1)], sign)
    elif kind == "clock":
        p.oval(9, 7, 15, 14, sign)
        p.line([(12, 8), (12, 11), (14, 12)], "302018")
    return p


def letter(seal="C83838", paper="F4E8CC"):
    p = Pic()
    p.rect(2, 5, 21, 19, paper, hi=0.2)
    p.line([(3, 6), (11, 13), (12, 13), (20, 6)], mix(paper, "806040", 0.45))
    p.line([(3, 18), (8, 13)], mix(paper, "806040", 0.3))
    p.line([(20, 18), (15, 13)], mix(paper, "806040", 0.3))
    p.oval(9, 10, 14, 15, seal)
    return p


def scroll(ribbonc="C83838", paper="F0E0BC", text=True):
    p = Pic()
    p.rect(5, 4, 18, 19, paper, hi=0.15)
    p.rect(3, 2, 20, 5, mix(paper, "A07848", 0.3))
    p.rect(3, 18, 20, 21, mix(paper, "A07848", 0.3))
    if text:
        for y in (8, 10, 12, 14):
            p.line([(7, y), (16 - (y % 4), y)], "8A6A48")
    p.oval(13, 14, 17, 18, ribbonc)
    return p


def map_scrap():
    p = Pic()
    p.poly([(3, 4), (17, 2), (20, 8), (18, 13), (20, 19), (12, 17), (6, 21), (4, 14), (5, 9)], "E8D0A0", hi=0.2)
    p.line([(6, 8), (9, 11), (12, 9), (13, 12)], "8A6A48")
    p.line([(8, 16), (10, 14)], "8A6A48")
    p.line([(13, 11), (17, 15)], "D03030", w=2, bevel=0)
    p.line([(17, 11), (13, 15)], "D03030", w=2, bevel=0)
    return p


def card(c="E8DCC0", stripe="3A6AB0"):
    p = Pic()
    p.rect(2, 5, 21, 18, c)
    p.rect(2, 5, 21, 8, stripe)
    p.oval(4, 10, 9, 15, "F0C8A0")
    for y in (11, 13, 15):
        p.line([(12, y), (19 - y % 3, y)], "8A7860")
    return p


def ticket():
    p = Pic()
    p.poly([(2, 8), (18, 3), (21, 15), (5, 20)], "EAD8A8")
    p.line([(14, 5), (17, 16)], "A08858")
    p.poly([(5, 13), (11, 11), (10, 15), (6, 16)], "3A6AB0")
    p.line([(8, 8), (8, 12)], "8A5A32")
    return p


def whistle():
    p = Pic()
    p.oval(2, 8, 13, 19, "EFE6D0")
    p.rect(10, 8, 21, 12, "EFE6D0")
    p.oval(5, 11, 9, 15, "6A5A48", bevel=0)
    p.arc([9, 0, 20, 9], 180, 360, "B04838")
    return p


def key(c=GOLD, gem="C83848"):
    p = Pic()
    p.oval(2, 2, 11, 11, c, hi=0.5)
    p.oval(5, 5, 8, 8, gem)
    p.line([(9, 9), (20, 20)], c, w=2)
    p.line([(16, 16), (19, 13)], c, w=2)
    p.line([(19, 19), (22, 16)], c, w=2)
    return p


def bag(c="B0703C", tie=GOLD):
    p = Pic()
    p.poly([(6, 9), (17, 9), (21, 18), (18, 21), (5, 21), (2, 18)], c)
    p.poly([(5, 3), (18, 3), (15, 8), (8, 8)], c)
    p.rect(7, 7, 16, 9, tie)
    p.poly([(11, 12), (15, 15), (11, 18), (8, 15)], mix(tie, "FFFFFF", 0.3))
    return p


def pet_bottle():
    p = Pic()
    p.rect(9, 1, 14, 3, "3A6AD0")
    p.poly([(9, 4), (14, 4), (17, 9), (17, 21), (6, 21), (6, 9)], "BFE0F4", hi=0.6)
    p.rect(6, 12, 17, 16, "E04848")
    p.line([(8, 14), (15, 14)], "FFFFFF")
    return p


def fists():
    p = Pic()
    for x in (1, 12):
        p.oval(x, 7, x + 10, 17, "F0C098")
        for i in range(3):
            p.line([(x + 3 + i * 2, 8), (x + 3 + i * 2, 11)], "B07850")
        p.rect(x + 2, 17, x + 8, 21, "7A3A88")
    return p


def magic_armor():
    p = Pic()
    p.oval(0, 5, 8, 14, "5A6A88")
    p.oval(15, 5, 23, 14, "5A6A88")
    p.poly([(6, 5), (17, 5), (19, 14), (15, 22), (8, 22), (4, 14)], "7486A8")
    p.oval(8, 1, 15, 7, "5A6A88")
    p.rect(9, 4, 14, 5, "7AF0E0", bevel=0)
    p.oval(9, 10, 14, 15, "7AF0E0", hi=0.6)
    return p


ITEMS = {
    # еда и зелья
    "herb": herb(), "bread": loaf("D8984C"), "potion": potion("E03848"), "mana_water": potion("3A80E0"),
    "antidote": potion("58B848", "vial"), "honey": jar(), "fish": fish("6AA8D0", "3A78A8"), "fish_big": fish("D0803C", "A85828", True),
    "meat": meat(), "nut": nuts(), "demon_meat": meat("8A6A58", "E0D8C8"), "carrot": carrot(), "pumpkin": pumpkin(),
    "veggie_stew": bowl("C87830", ("F08028", "6AB04A", "F0D060", "F08028")), "pumpkin_pie": pie(),
    "fish_stew": bowl("E0A860", ("8AC0E0", "F4F0E0", "6AB04A", "8AC0E0"), "5A7898"), "meat_skewer": skewer(),
    "honey_bread": loaf(style="honey"), "mana_tea": mug("7AB0A0"), "hero_feast": feast(), "sea_bread": loaf("D8B880", "biscuit"),
    "white_bread": loaf("D8A058", "slice"), "holy_water": potion("F0E8A0", "flask", "E8B840", True),
    "hot_soup": bowl("E05830", ("F4F0E0", "F0D060", "F4F0E0", "6AB04A"), "7A8090"), "hi_potion": potion("F0304A", "flask", "E8B840"),
    "mana_brew": potion("5058E8", "flask"), "panacea": potion("F0C038", "tall", "E8B840", True), "elixir": potion("B858E8", "tall", "E8B840", True),
    # оружие
    "wood_sword": sword("B8824A", "7A5030", "5A3A22", "short"), "short_sword": sword(style="short"), "iron_sword": sword("B8C0CC", "8A5A32"),
    "apprentice_staff": staff("8AD0F0", style="crook"), "mage_staff": staff("4A90F0"), "rapier": sword("E0E6F0", GOLD, "303848", "rapier"),
    "katana": sword("DCE4EE", "303848", "8A2838", "katana"), "cyclops_axe": axe("8A94A4"), "silver_staff": staff("F0F4FF", "C0C8D8", "ring", SILVER),
    "flame_blade": sword("F07028", "8A2818", "402018", "wave", "FFE060"), "demon_staff": staff("B040E0", "4A3444", "horns"),
    "scorpion_blade": sword("A858C8", "4A2A5A", "30203A", "saw"), "manatite_staff": staff("58E0E0", "505A78", "crystal"),
    "sage_staff": staff("78D058", "6A4A2C", "sun"), "giant_hammer": hammer("7A8494", trim="C8A048"), "tide_staff": staff("30B0D8", "3A6078", "crook"),
    "fang_blade": sword("F4ECD4", "8A5A32", "5A3A22", "fang"), "frost_staff": staff("C8F0FF", "8AA8C8", "crystal", SILVER),
    "archmage_staff": staff("F040A0", "3A2A4A", "sun", "E8B840"), "tower_blade": sword("98A8F0", "E8B840", "303870", "great", "F0F0FF"),
    "notos_blade": sword("E0E8F0", "3A8A58", "2A4A38", "katana"), "north_fang": sword("A8D8F0", "5A7898", "303848", "fang"),
    "asura_guard_sword": sword("E8ECF4", "E8B840", "A82838", gem="4080E0"), "gal_sword": sword("F0F4FC", "B83040", "201820", "katana"),
    "pine_blade": sword("B8D0B8", "4A7A48", "5A3A22"), "pine_staff": staff("58C878", "7A5434", "orb", "4A7A48"),
    "worm_tooth": sword("E8D8B0", "A07838", "6A4A2C", "saw"), "dwarf_hammer": hammer("C8A050", trim="F0E0A0"),
    # доспехи
    "cloth": shirt("A8C878", "F0E8D0"), "leather": shirt("9A6238", "5A3820"), "robe": robe("5A78B8", "E8E8F0"), "chain": shirt("A0A8B8", "6A4A2C", mail=True),
    "iron_armor": shirt("98A4B4", "5A6474", plate=True), "silk_robe": robe("D888B0", "F8E8F0", hood=False), "scale_armor": shirt("58885A", "3A4A30", mail=True),
    "guardian_armor": shirt("6A7898", GOLD, plate=True, emblem="58D0F0"), "desert_cloak": cloak("D8B070", "3A8AA8"), "manatite_mail": shirt("5AC0C8", "3A6078", mail=True, emblem="E0FFFF"),
    "scholar_robe": robe("30407A", GOLD), "captain_coat": shirt("2A4A78", GOLD, emblem=GOLD), "bear_coat": shirt("7A4E30", "4A2E1C", fur="A07048"),
    "holy_robe": robe("F4F0E4", GOLD, star="E8B840"), "dragon_mail": shirt("B83838", "5A1A1A", mail=True, plate=True), "fur_cloak": cloak("5A7898", SILVER, "F0F4FA"),
    "archmage_robe": robe("5A2A78", "F0C040", star="F0E0FF"), "asura_guard_mail": shirt("E0E4EC", "A82838", plate=True, emblem=GOLD), "ranger_mail": shirt("4A7A48", "2A4A28", mail=True),
    "immortal_plate": shirt("3A3448", "B83048", plate=True, emblem="E04060"), "abyss_mantle": cloak("2A2048", "9A58E8", torn=True), "tyrant_scale": shirt("7A8A38", "3A4418", plate=True, mail=True),
    "yeti_pelt": cloak("DCE8F4", "58A0E0", "FFFFFF"), "headless_cloak": cloak("3A3A48", "C83848", torn=True),
    # украшения
    "charm": amulet("F4ECD4", shape="fang"), "mana_ring": ring(SILVER, "3A80E0"), "tim_charm": coin(), "superd_cap": cap("4A9A78", "F0E8D0"),
    "mia_bracelet": bracelet(beads=("E07898", "F0E0A0", "78B8E0")), "storm_lantern": lantern(), "ring_power": ring(GOLD, "E03838"),
    "amulet_ward": amulet("58B8E8"), "swift_boots": boots("5A8A58"), "superd_pendant": amulet("E04058", "303848", "drop"), "ariel_ring": ring(GOLD, "F0F4FF", True),
    "cliff_amulet": amulet("F0F0F8", "E8B840", "cross"), "uni_crest": badge("30407A"), "nanahoshi_charm": amulet("C83838", "C83838", "paper"),
    "frog_crown": crown(GOLD, "58B848"), "doldia_charm": amulet("8AB048", "7A5434", "fang", "7A5434"), "tengu_fan": fan(), "superd_fang": amulet("E8ECF4", "4A9A78", "fang", SILVER),
    "champion_belt": belt(), "archmage_eye": amulet("A040E0", GOLD, "eye"), "perugius_brooch": brooch("F0F4FF", SILVER, True), "isolde_charm": amulet("3A90D8", SILVER, "drop"),
    "ariel_seal": coin("E8B840"), "atofe_gauntlet": glove("3A3448", "B83048"), "stone_heart": heart("8A8A94", "5A5A64"), "king_dragon_shard": shard("B0D8F0", True),
    "superd_charm": amulet("4A9A78"), "merc_badge": badge("4A3444", "B8C0CC", "wolf"), "lenora_brooch": brooch("58B878"), "euclid_ring": ring("8A6AD8", "F0E060"),
    "necross_banner": banner(), "badigadi_crown": crown("4A3A58", "E0A030"), "abyss_ring": ring("3A3048", "B040F0", True), "abyss_heart": heart("5A2A88", "E080FF"),
    "gauntlet_ribbon": ribbon("E8A030"), "gauntlet_crown": wreath(), "mirror_shard": shard("D8E8F4"), "frost_antler": antlers(), "stag_crown": antlers("D8A848"),
    "lich_phylactery": potion("68E098", "vial", "3A3048", True), "eris_ribbon": ribbon("D82838"), "miko_gloves": glove("F0E8F4", "D888B0"), "fitz_glasses": glasses(),
    "roxy_hat": hat(), "greyrat_crest": badge("4A5A7A", SILVER, "bar"), "hitogami_charm": amulet("F4F4FC", "D8D0F0", "eye", "FFFFFF"), "orsted_bracelet": bracelet("C0C8D8", "3A80E0"),
    "zenith_scarf": scarf(), "ruijerd_rattle": rattle(), "kalman_belt": belt("5A4A3A", "C0C8D8"), "snow_scarf": scarf("D84848", "F4F0E8"), "wooden_star": wood_star(), "holiday_cap": santa_cap(),
    # материалы
    "wolf_pelt": pelt("7A7F8C"), "rabbit_horn": horn("F0E8D8", "C8B898"), "boar_tusk": fang("F0E0B8", 2), "slime_gel": gel("58B8D8"), "treant_bark": bark(), "leader_fang": fang("F8F4E8", tip="C83838"),
    "golden_fish": fish("F8C830", "E09018"), "ore_iron": ore("C0C8D4"), "ore_copper": ore("E08848"), "ore_silver": ore("F0F6FF", "585A70"), "crystal_shard": crystal("B878E8", n=1),
    "bat_wing": wing(), "spider_silk": silk(), "old_bone": bone(), "eye_lens": eye(), "cyclops_horn": horn("D0A060", "8A6030"), "slime_crown": crown("58B8D8", "F0F0A0"),
    "lizard_scale": scale("6A9A48", 3), "hyena_pelt": pelt("B8945A", "D8BC88"), "hyena_fang": fang("E8DCB8"), "ghost_dust": dust("A8C8F8"), "flame_core": flame(), "guardian_steel": ingot("7AA8C8"),
    "seed_herb": seeds("58A840"), "seed_carrot": seeds("F08028"), "seed_pumpkin": seeds("E8B040"), "manatite_shard": crystal("48D8D8", n=1), "figure_rough": doll("8A7860", "A89070", "6A5840"),
    "figure": doll("4A78B8"), "figure_fine": doll("B83848", hair="E8B840"), "giant_core": core("C89048", "8A8A94", "6A4020"), "kraken_ink": ink(), "bear_pelt": pelt("6A4428", "8A6040"),
    "beast_fang": fang("D0E8B0", tip="58A840"), "holy_fur": tuft(), "dragon_scale": scale("C83030"), "frost_crystal": crystal("A8E8FF", "E8F4FC"), "elite_core": core("9A48E0"),
    # ключевое
    "map_scrap": map_scrap(),
    "future_diary": book("3A3A48", "E8B840", "clock"), "paul_sword": sword("D0D8E4", "8A6A3A", "3A5A8A", gem="F0E060"), "roxy_staff": staff("3A80E0", "8A5A32", "crook"), "talhand_axe": axe("C8A050"),
    "manatite_breaker": hammer("48A8B8", trim="E0FFFF"), "earth_bottle": pet_bottle(), "fitz_wand": sword("F0F0F8", "8A5A32", "8A5A32", "rapier"), "zanoba_fists": fists(),
    "student_badge": badge("7A2838", GOLD), "arrow_bow": bow(), "arrow_sword": sword("C0C8D4", "3A5A8A", "303848"), "ruijerd_spear": trident(), "ship_ticket": ticket(), "bone_whistle": whistle(),
    "search_list": scroll("3A6AB0"), "eris_letter": letter("D82838"), "ranoa_letter": letter("30407A"), "rod": rod(), "pickaxe": pick(), "ribbon": ribbon(), "toy_sword": sword("E04848", "F0C040", "3A6AB0", "short"),
    "poem_book": book("A84878", "F8E0E8", "lines"), "letter_rudeus": letter("58A840"), "manor_pass": key(), "letter_roa": letter("E8A030"), "guild_card": card(), "roxy_gift": bag("5A78B8"),
    "darius_ledger": book("5A2030", "E8B840", "lines"), "paul_letter": letter("8A6A3A", "E8D8B0"), "sokas_grass": herb("3A88B0", "78C8E8", "F0F4FF"), "ancient_doll": doll("A89048", "C8B070", "6A5020"),
    "tower_note": scroll("9A58E8"), "magic_armor": magic_armor(), "apostle_note": scroll("202028", "D8CCB8"), "orsted_letter": scroll("C0C8D8"), "eris_blade": sword("F4F8FF", "D82838", "201820", "katana", "F0C040"),
    "sanctum_garb": shirt("F0F0F4", "D82838"), "zanoba_figure_twins": doll("D84838", two=True),
    "book_magic": book("3A5AA8", "58D0F0"), "book_demon": book("7A2838", "E04040", "eye"), "book_beast": book("7A5434", "F0D8A0", "paw"), "book_races": book("3A7A58", "F0E8D0", "lines"), "timo_notes": book("A88858", "5A3A22", "lines"),
}

if __name__ == "__main__":
    src = open(os.path.join(ROOT, "lib", "core", "items.dart"), encoding="utf-8").read()
    ids = re.findall(r"ItemDef\(\s*id: '(\w+)'", src)
    miss = [i for i in ids if i not in ITEMS]
    extra = [i for i in ITEMS if i not in ids]
    print("нет иконки:", miss, "лишние:", extra)
    base = Image.open(os.path.join(ROOT, "tools", "art", "icons_base.png")).convert("RGBA")
    rows0 = base.height // N
    names = [i for i in ids if i in ITEMS]
    out = Image.new("RGBA", (PER * N, (rows0 + (len(names) + PER - 1) // PER) * N))
    out.paste(base, (0, 0))
    mp = os.path.join(IMG, "sprites.json")
    man = json.load(open(mp, encoding="utf-8"))
    man["icons"] = {k: v for k, v in man["icons"].items() if not k.startswith("i_")}
    for k, name in enumerate(names):
        i = rows0 * PER + k
        out.paste(ITEMS[name].image(), ((i % PER) * N, (i // PER) * N))
        man["icons"]["i_" + name] = i
    out.save(os.path.join(IMG, "icons.png"))
    json.dump(man, open(mp, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("иконок предметов:", len(names), out.size)
