"""Карта мира 640×360 — рисуется кодом: берега из шума, климат по регионам, горы, леса, дюны.

    python3 tools/build_worldmap.py   →  assets/images/worldmap.png

Координаты мест — те же, что в lib/content/world_map.dart.
"""
import math
import os
import random

import numpy as np
from PIL import Image, ImageDraw

W, H = 640, 360
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "images", "worldmap.png")
rng = np.random.default_rng(11)
rnd = random.Random(11)


def noise(cell, seed):
    r = np.random.default_rng(seed)
    gw, gh = W // cell + 3, H // cell + 3
    g = r.random((gh, gw))
    ys, xs = np.mgrid[0:H, 0:W] / cell
    x0, y0 = xs.astype(int), ys.astype(int)
    fx, fy = xs - x0, ys - y0
    fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
    a = g[y0, x0] * (1 - fx) + g[y0, x0 + 1] * fx
    b = g[y0 + 1, x0] * (1 - fx) + g[y0 + 1, x0 + 1] * fx
    return a * (1 - fy) + b * fy


def fbm(seed, cells=(64, 32, 16, 8, 4)):
    out, amp, tot = np.zeros((H, W)), 1.0, 0
    for i, c in enumerate(cells):
        out += noise(c, seed + i) * amp
        tot += amp
        amp *= 0.55
    return out / tot


def blob(points, soft=26):
    """Поле «суша» из кругов (x, y, r): больше 0 внутри, гладко убывает."""
    ys, xs = np.mgrid[0:H, 0:W]
    f = np.full((H, W), -9.0)
    for x, y, r in points:
        d = (r - np.hypot(xs - x, (ys - y) * 1.12)) / soft
        f = np.maximum(f, d)
    return f


CONTINENTS = {
    "central": [(110, 95, 44), (165, 85, 46), (225, 92, 46), (285, 98, 44), (335, 105, 38), (100, 150, 40), (125, 190, 48), (180, 180, 50),
                (240, 165, 48), (290, 160, 40), (320, 190, 32), (315, 225, 34), (330, 240, 26), (255, 205, 34),
                (100, 122, 38), (150, 128, 44), (205, 130, 46), (255, 130, 44), (300, 130, 34)],
    "demon": [(470, 80, 40), (510, 70, 46), (560, 78, 46), (590, 95, 30), (525, 110, 44), (480, 130, 32), (470, 150, 24), (560, 118, 26)],
    "millis": [(480, 218, 28), (500, 220, 34), (515, 228, 36), (560, 235, 30), (510, 265, 38), (545, 285, 40), (485, 295, 34), (585, 268, 24)],
    "begaritt": [(120, 300, 30), (165, 305, 38), (215, 305, 38), (255, 300, 26), (190, 318, 26)],
    "heaven": [(400, 26, 16), (424, 28, 15), (446, 24, 11)],
}
n1 = fbm(3)
nc = fbm(70, (20, 10, 5))
sea = noise(48, 90) * 0.6 + noise(20, 91) * 0.4
land = np.zeros((H, W), bool)
cont = np.full((H, W), "", dtype=object)
height = np.full((H, W), -9.0)
for name, pts in CONTINENTS.items():
    f = blob(pts, 26 if name != "heaven" else 14) + (n1 - 0.5) * 2.1 + (nc - 0.5) * (1.7 if name != "heaven" else 0.7)
    m = f > 0
    land |= m
    cont[m] = name
    height = np.maximum(height, f)
# мелкие острова
for x, y, r in [(392, 150, 7), (404, 168, 5), (60, 250, 6), (300, 290, 6), (330, 305, 8), (346, 296, 4), (398, 250, 7), (618, 190, 6), (606, 320, 7), (50, 60, 5),
                (356, 62, 5)]:
    f = blob([(x, y, r)], 8) + (n1 - 0.5) * 1.6
    m = (f > 0) & ~land
    land |= m
    cont[m] = "isle"
    height = np.maximum(height, f)


def hexc(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


PAL = {
    "snow": ("DCE8F2", "C6D8E8", "F2F8FC"),
    "tundra": ("9DB59A", "8AA68C", "B4C6AC"),
    "grass": ("7DB254", "6CA048", "92C266"),
    "plain": ("A8B85A", "98A84E", "BCC870"),
    "forest": ("4E8A46", "427A3E", "5E9A50"),
    "desert": ("E0C078", "D0AE66", "ECD092"),
    "red": ("A8785A", "966850", "BA8A68"),
    "redsand": ("C49A6C", "B48A5E", "D4AC80"),
    "heaven": ("D8D0E8", "C4BCDC", "ECE6F6"),
}
img = np.zeros((H, W, 3))
n2, n3 = fbm(20, (24, 12, 6, 3)), noise(3, 55)
dither = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 - 0.47
D = np.tile(dither, (H // 4, W // 4))
for y in range(H):
    for x in range(W):
        if not land[y, x]:
            # море: светлее у берегов
            h = height[y, x]
            t = max(0.0, min(1.0, 1 + h / 1.25)) + D[y, x] * 0.16
            c = hexc("1E3E70") if t < 0.25 else hexc("28508A") if t < 0.55 else hexc("3A6CA6") if t < 0.82 else hexc("5A92C4")
            if sea[y, x] + D[y, x] * 0.1 > 0.66:
                c = c * 1.06
            img[y, x] = c
            continue
        k, v = cont[y, x], n2[y, x] + D[y, x] * 0.10
        if k == "central":
            cold = (118 - y) / 60 + (n1[y, x] - 0.5) * 1.2
            b = "snow" if cold > 0.42 else "tundra" if cold > 0.05 else ("forest" if v > 0.58 else "plain" if v < 0.42 and x > 150 else "grass")
        elif k == "demon":
            b = "redsand" if (y - 92) / 30 + (545 - x) / 90 + (n1[y, x] - 0.5) * 3 > 0.9 and y > 84 else "red"
        elif k == "millis":
            b = "forest" if y < 252 + (n1[y, x] - 0.5) * 60 else ("plain" if v > 0.56 else "grass")
        elif k == "begaritt":
            b = "desert"
        elif k == "heaven":
            b = "heaven"
        else:
            b = "grass" if y < 260 else "desert"
        p = PAL[b]
        w = n3[y, x]
        img[y, x] = hexc(p[2] if w > 0.80 else p[1] if w < 0.22 else p[0])
# берег: тёмная кромка снизу, пена по краю
up = np.roll(land, 1, 0)
for y in range(1, H - 1):
    for x in range(1, W - 1):
        if land[y, x]:
            if not land[y + 1, x]:
                img[y, x] *= 0.62
            elif not (land[y - 1, x] and land[y, x - 1] and land[y, x + 1]):
                img[y, x] = img[y, x] * 0.8 + 24
        elif land[y - 1, x]:
            img[y, x] = hexc("9CC8E4")
        elif land[y + 1, x] or land[y, x - 1] or land[y, x + 1]:
            img[y, x] = hexc("7AB0D6")

pic = Image.fromarray(np.clip(img, 0, 255).astype("uint8"))
d = ImageDraw.Draw(pic)


def ok(x, y, r=4):
    x, y = int(x), int(y)
    return 0 <= x - r and x + r < W and 0 <= y - r and y + r < H and land[y - r:y + r + 1, x - r:x + r + 1].all()


def mountain(x, y, s, pal):
    dark, mid, light, cap = pal
    for i in range(s):
        w = i * 0.95
        yy = y - s + i
        d.line([(x - w, yy), (x, yy)], fill=light)
        d.line([(x, yy), (x + w, yy)], fill=mid if (i + x) % 5 else dark)
    if cap:
        for i in range(max(2, s // 3)):
            w = i * 0.95
            d.line([(x - w, y - s + i), (x + w * 0.7, y - s + i)], fill=cap)
    d.line([(x - s * 0.95, y), (x + s * 0.95, y)], fill=dark)


def tree(x, y, kind):
    if kind == "pine":
        for i in range(5):
            d.line([(x - i * 0.55, y - 5 + i), (x + i * 0.55, y - 5 + i)], fill="#2E5A48" if i % 2 else "#3C6E56")
        d.point((x, y), fill="#4A3428")
    elif kind == "leaf":
        d.ellipse([x - 2, y - 5, x + 2, y - 1], fill="#3A7038")
        d.line([(x - 1, y - 4), (x, y - 4)], fill="#66A856")
        d.point((x, y), fill="#4A3428")
    elif kind == "big":
        d.ellipse([x - 3, y - 7, x + 3, y - 1], fill="#2C6236")
        d.ellipse([x - 2, y - 7, x + 1, y - 4], fill="#4E9450")
        d.line([(x, y - 1), (x, y)], fill="#4A3428")
    elif kind == "dead":
        d.line([(x, y - 4), (x, y)], fill="#4E3630")
        d.point([(x - 1, y - 3), (x + 1, y - 4)], fill="#4E3630")


ROCK = ("#5A5560", "#7C7680", "#A8A2A8", "#F4F8FC")
RED = ("#4E3230", "#744A42", "#9A6A58", None)
SAND = ("#A07C48", "#C09A5C", "#E8CC90", None)
BLUE = ("#44587A", "#5E78A0", "#8CA6C8", "#F4F8FC")
VIO = ("#7A6E9A", "#A096BC", "#D0C8E4", "#FFFFFF")
items = []


def ridge(points, pal, n, smin, smax, spread):
    for i in range(n):
        t = i / (n - 1) * (len(points) - 1)
        a = min(int(t), len(points) - 2)
        f = t - a
        x = points[a][0] * (1 - f) + points[a + 1][0] * f + rnd.uniform(-spread, spread)
        y = points[a][1] * (1 - f) + points[a + 1][1] * f + rnd.uniform(-spread, spread) * 0.7
        if ok(x, y, 3):
            items.append((y, "m", int(x), rnd.randint(smin, smax), pal))


# места: вокруг них — свободно
KEEP = [(150, 78), (225, 92), (212, 68), (262, 120), (284, 143), (120, 185), (168, 182), (246, 170), (264, 184), (238, 150), (344, 106), (352, 124), (326, 92),
        (586, 88), (562, 66), (540, 92), (505, 112), (470, 158), (498, 60), (532, 44), (476, 206), (502, 224), (532, 216), (530, 286), (190, 304), (218, 318), (244, 300),
        (128, 94), (180, 72)]


def far(x, y, r=11):
    return all(math.hypot(x - a, y - b) > r for a, b in KEEP)


# хребет Красных Драконов: дугой отделяет Асуру; проход — Красная Челюсть
ridge([(82, 128), (130, 128), (185, 130), (240, 132), (268, 138)], ROCK, 52, 8, 14, 5)
ridge([(300, 146), (322, 165), (306, 196), (286, 218)], ROCK, 24, 8, 13, 5)
ridge([(300, 80), (322, 70)], ROCK, 5, 6, 9, 5)
ridge([(462, 60), (520, 84), (575, 104)], RED, 20, 6, 11, 8)
ridge([(515, 52), (548, 46)], RED, 7, 6, 10, 5)
ridge([(480, 255), (530, 254), (590, 250)], BLUE, 19, 7, 12, 4)
ridge([(120, 286), (150, 320), (170, 330)], SAND, 9, 5, 9, 5)
ridge([(398, 24), (440, 24)], VIO, 6, 5, 9, 3)
for _ in range(5200):
    x, y = rnd.randint(8, W - 9), rnd.randint(8, H - 9)
    if not ok(x, y, 3):
        continue
    k, v = cont[y, x], n2[y, x]
    if k == "central":
        if y < 112 and v > 0.50 and rnd.random() < 0.32:
            items.append((y, "t", x, "pine", None))
        elif y >= 112 and v > 0.56 and rnd.random() < 0.42:
            items.append((y, "t", x, "leaf", None))
    elif k == "millis" and y < 254 and rnd.random() < 0.55:
        items.append((y, "t", x, "big", None))
    elif k == "millis" and v > 0.6 and rnd.random() < 0.3:
        items.append((y, "t", x, "leaf", None))
    elif k == "demon" and v > 0.62 and rnd.random() < 0.12:
        items.append((y, "t", x, "dead", None))
# у поселений — свободно, у гор — тоже (кроме самих проходов)
seen = []
for it in sorted(items, key=lambda i: i[0]):
    y, kind, x, a, b = it
    if not far(x, y, 12 if kind == "m" else 9):
        continue
    if kind == "t" and any(abs(x - sx) < 3 and abs(y - sy) < 3 for sx, sy in seen[-60:]):
        continue
    seen.append((x, y))
    if kind == "m":
        mountain(x, int(y), a, b)
    else:
        tree(x, y, a)
# дюны
for _ in range(90):
    x, y = rnd.randint(80, 290), rnd.randint(272, 345)
    if ok(x, y, 5) and cont[y, x] == "begaritt" and far(x, y, 9):
        d.arc([x - 4, y - 2, x + 4, y + 3], 190, 340, fill="#B8945A")
# волны
for _ in range(210):
    x, y = rnd.randint(6, W - 10), rnd.randint(6, H - 6)
    if height[y, x] < -0.9 and not land[max(0, y - 6):y + 6, max(0, x - 8):x + 8].any():
        c = rnd.choice(["#3A64A0", "#4672AE"])
        d.arc([x, y, x + 4, y + 3], 200, 340, fill=c)
        d.arc([x + 4, y, x + 8, y + 3], 200, 340, fill=c)
# облака вокруг Небесного континента
for x, y, r in [(386, 38, 6), (398, 42, 7), (414, 43, 8), (432, 41, 7), (448, 36, 6)]:
    d.ellipse([x - r, y - r // 2, x + r, y + r // 2], fill="#E8F0FA")
pic = pic.quantize(96, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
pic.save(OUT)
print("worldmap", pic.size, os.path.getsize(OUT))
