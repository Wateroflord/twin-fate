"""Крупные противники, нарисованные кодом: гидра, големы, песчаный червь, олень-владыка, дракон, тиран,
безголовый рыцарь, лич, йети, куклы и тварь из разрыва.

    python3 tools/build_bosses.py            — дописывает строки в bosses.png, портреты в faces.png, ключи в sprites.json
    python3 tools/build_bosses.py /tmp/x.png — только показать лист для просмотра

Повторный запуск безопасен: старые нарисованные строки заменяются.
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

IMG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "images")
INK = (20, 24, 32)

RAMPS = {
    "blue": [(24, 34, 82), (38, 62, 134), (58, 104, 190), (104, 164, 232), (190, 232, 255)],
    "bluedk": [(18, 24, 58), (26, 40, 92), (38, 66, 130), (56, 96, 166), (92, 140, 200)],
    "belly": [(70, 92, 140), (112, 144, 190), (160, 194, 224), (208, 232, 244), (240, 250, 255)],
    "stone": [(44, 46, 60), (74, 78, 96), (112, 118, 136), (156, 162, 176), (206, 210, 216)],
    "clay": [(70, 34, 28), (116, 58, 42), (164, 88, 60), (206, 126, 86), (240, 176, 128)],
    "brick": [(58, 44, 40), (96, 74, 60), (140, 110, 84), (184, 150, 112), (226, 196, 150)],
    "moss": [(30, 58, 36), (50, 92, 46), (82, 132, 58), (126, 172, 74), (186, 214, 110)],
    "sand": [(92, 60, 40), (146, 98, 58), (196, 142, 82), (230, 186, 118), (250, 222, 162)],
    "worm": [(84, 38, 46), (134, 62, 60), (184, 98, 80), (220, 144, 108), (246, 196, 150)],
    "maw": [(40, 8, 22), (84, 16, 34), (130, 30, 46), (180, 54, 60), (220, 96, 84)],
    "fur": [(54, 34, 26), (92, 58, 38), (136, 90, 56), (180, 130, 84), (220, 178, 126)],
    "bark": [(48, 34, 26), (80, 58, 40), (118, 90, 60), (160, 128, 88), (204, 174, 126)],
    "red": [(70, 14, 24), (122, 26, 30), (178, 48, 38), (222, 92, 52), (252, 156, 88)],
    "gold": [(96, 52, 20), (160, 98, 30), (214, 152, 48), (246, 204, 92), (255, 240, 170)],
    "bone": [(92, 78, 72), (146, 130, 112), (196, 182, 156), (230, 220, 194), (252, 248, 232)],
    "steel": [(30, 34, 50), (56, 64, 86), (94, 106, 132), (146, 160, 182), (212, 222, 234)],
    "black": [(16, 16, 26), (30, 30, 46), (48, 48, 70), (74, 76, 104), (120, 124, 156)],
    "cape": [(48, 10, 26), (84, 18, 36), (126, 30, 46), (164, 50, 58), (200, 88, 80)],
    "robe": [(24, 16, 44), (44, 28, 76), (70, 46, 112), (102, 74, 150), (146, 118, 192)],
    "white": [(96, 116, 150), (146, 168, 198), (192, 210, 230), (226, 238, 248), (255, 255, 255)],
    "ice": [(40, 70, 120), (70, 116, 172), (118, 172, 218), (178, 220, 244), (232, 250, 255)],
    "wood": [(74, 44, 28), (118, 74, 44), (166, 112, 66), (206, 154, 98), (238, 200, 146)],
    "dress": [(60, 16, 48), (102, 28, 72), (150, 48, 98), (196, 84, 130), (236, 140, 172)],
    "void": [(14, 8, 28), (34, 16, 60), (62, 28, 100), (98, 48, 148), (150, 88, 206)],
    "leaf": [(26, 62, 40), (44, 100, 48), (78, 146, 58), (130, 190, 76), (196, 226, 120)],
    "frostleaf": [(58, 98, 150), (96, 146, 196), (146, 196, 230), (196, 230, 248), (240, 252, 255)],
}
LIGHT = np.array([-0.45, -0.72, 0.53])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


class Art:
    """Маленький «рендер»: формы с объёмом, цвет — ступеньками палитры, вокруг каждой части — тёмный контур."""

    def __init__(self, w, h, ox=0, oy=0):
        self.w, self.h = w, h
        self.ox, self.oy = ox, oy
        self.rgb = np.zeros((h, w, 3), np.uint8)
        self.a = np.zeros((h, w), bool)
        self.yy, self.xx = np.mgrid[0:h, 0:w].astype(float)
        self.yy += 0.5 - oy
        self.xx += 0.5 - ox

    def put(self, mask, col, edge=True, ink=INK):
        if edge:
            m = mask.copy()
            m[1:] |= mask[:-1]
            m[:-1] |= mask[1:]
            m[:, 1:] |= mask[:, :-1]
            m[:, :-1] |= mask[:, 1:]
            ring = m & ~mask
            self.rgb[ring] = ink
            self.a |= ring
        self.rgb[mask] = col[mask] if isinstance(col, np.ndarray) else col
        self.a |= mask

    def shade(self, nx, ny, mat, bias=0.0, tex=None):
        nz = np.sqrt(np.clip(1 - nx * nx - ny * ny, 0, 1))
        b = nx * LIGHT[0] + ny * LIGHT[1] + nz * LIGHT[2]
        v = 0.46 + 0.50 * b + bias
        if tex is not None:
            v = v + tex
        ramp = np.array(RAMPS[mat], np.uint8)
        i = np.clip((v * len(ramp)).astype(int), 0, len(ramp) - 1)
        return ramp[i]

    def ball(self, x, y, rx, ry, mat, edge=True, bias=0.0, rot=0.0, tex=None):
        dx, dy = self.xx - x, self.yy - y
        if rot:
            c, s = math.cos(rot), math.sin(rot)
            ux, uy = (dx * c + dy * s) / rx, (-dx * s + dy * c) / ry
            nx, ny = ux * c - uy * s, ux * s + uy * c
        else:
            ux, uy = dx / rx, dy / ry
            nx, ny = ux, uy
        self.put(ux * ux + uy * uy <= 1, self.shade(np.clip(nx, -1, 1), np.clip(ny, -1, 1), mat, bias, tex), edge)

    @staticmethod
    def curve(pts, n=40):
        p = [pts[0]] + list(pts) + [pts[-1]]
        out = []
        for i in range(1, len(p) - 2):
            p0, p1, p2, p3 = (np.array(q[:2], float) for q in p[i - 1:i + 3])
            for k in range(n):
                t = k / n
                out.append(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
        out.append(np.array(pts[-1][:2], float))
        return np.array(out)

    def tube(self, pts, r0, r1, mat, edge=True, rings=0.0, belly=None, bias=0.0, ringdark=0.22):
        c = self.curve(pts)
        t = np.linspace(0, 1, len(c))
        rr = r0 + (r1 - r0) * t
        d = np.sqrt((self.xx[..., None] - c[:, 0]) ** 2 + (self.yy[..., None] - c[:, 1]) ** 2)
        i = np.argmin(d - rr, axis=2)
        dd = np.take_along_axis(d, i[..., None], 2)[..., 0]
        r = rr[i]
        nx = np.clip((self.xx - c[i, 0]) / r, -1, 1)
        ny = np.clip((self.yy - c[i, 1]) / r, -1, 1)
        tex = None
        seg = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c, axis=0).T))])
        if rings:
            tex = np.where((seg[i] % rings) < 1.0, -ringdark, 0.0)
        col = self.shade(nx, ny, mat, bias, tex)
        if belly:
            tan = np.gradient(c, axis=0)
            tan /= np.maximum(1e-6, np.hypot(tan[:, 0], tan[:, 1]))[:, None]
            side = nx * -tan[i, 1] + ny * tan[i, 0]
            m2 = side > 0.30
            col = np.where(m2[..., None], self.shade(nx, ny, belly, 0.05, np.where((seg[i] % 3) < 1.0, -0.18, 0.0)), col)
        self.put(dd <= r, col, edge)

    def poly(self, pts, mat, tone=2, edge=True, grad=None):
        m = np.zeros((self.h, self.w), bool)
        n = len(pts)
        for k in range(n):
            (x1, y1), (x2, y2) = pts[k], pts[(k + 1) % n]
            if y1 == y2:
                continue
            lo, hi = min(y1, y2), max(y1, y2)
            xs = x1 + (self.yy - y1) * (x2 - x1) / (y2 - y1)
            m ^= (self.yy >= lo) & (self.yy < hi) & (self.xx < xs)
        ramp = np.array(RAMPS[mat], np.uint8)
        if grad:  # (ось, от, до) — тон меняется вдоль оси
            ax, a, b = grad
            v = (self.xx if ax == "x" else self.yy)
            k = np.clip((v - a) / (b - a), 0, 1) * 1.99 - 1
            i = np.clip(np.round(tone + k).astype(int), 0, 4)
            self.put(m, ramp[i], edge)
        else:
            self.put(m, tuple(int(q) for q in ramp[tone]), edge)

    def block(self, x, y, w, h, mat, crack=0, edge=True):
        """Каменный блок со скошенными краями."""
        x, y, w, h = round(x), round(y), round(w), round(h)
        m = (self.xx > x) & (self.xx < x + w) & (self.yy > y) & (self.yy < y + h)
        ramp = np.array(RAMPS[mat], np.uint8)
        t = np.full((self.h, self.w), 2)
        t[(self.yy < y + 2) | (self.xx < x + 1.6)] = 3
        t[(self.yy < y + 1.2)] = 4
        t[(self.yy > y + h - 3) | (self.xx > x + w - 2)] = 1
        rs = np.random.RandomState(x * 31 + round(w) * 7 + crack)
        for _ in range(int(w * h / 40)):
            px, py = rs.randint(x + 2, max(x + 3, x + w - 2)), rs.randint(y + 2, max(y + 3, y + h - 2))
            t[(np.abs(self.xx - px - 0.5) < 1) & (np.abs(self.yy - py - 0.5) < 0.6)] = rs.choice([1, 3])
        if crack:
            cx, cy = x + w * 0.6, y + 1
            for _ in range(crack):
                t[(np.abs(self.xx - cx) < 0.7) & (np.abs(self.yy - cy) < 0.7)] = 0
                cy += 1
                cx += rs.choice([-1, 0, 1])
        self.put(m, ramp[np.clip(t, 0, 4)], edge)

    def dot(self, x, y, w, h, col):
        x, y = round(x) + self.ox, round(y) + self.oy
        x0, y0, x1, y1 = max(0, x), max(0, y), min(self.w, x + w), min(self.h, y + h)
        if x1 > x0 and y1 > y0:
            self.rgb[y0:y1, x0:x1] = col
            self.a[y0:y1, x0:x1] = True

    def line(self, x1, y1, x2, y2, col):
        n = int(max(abs(x2 - x1), abs(y2 - y1))) + 1
        for k in range(n + 1):
            self.dot(x1 + (x2 - x1) * k / n, y1 + (y2 - y1) * k / n, 1, 1, col)

    def image(self):
        out = np.zeros((self.h, self.w, 4), np.uint8)
        out[..., :3] = self.rgb
        out[..., 3] = self.a * 255
        return Image.fromarray(out)


TAU = math.pi * 2

# ------------------------------------------------------------------ гидра


def dragon_head(a, x, y, s, mat, eye, ang=0.0, jaw=0.35, horn="bone", dark=False):
    """Голова ящера в профиль, смотрит вправо."""
    c0, s0 = math.cos(ang), math.sin(ang)

    def p(u, v):
        return x + (u * c0 - v * s0) * s, y + (u * s0 + v * c0) * s

    a.poly([p(-3.5, -2), p(-9, -6.5), p(-2, -4.5)], horn, 3)
    a.poly([p(-4, 0), p(-8.5, -1.5), p(-3, 2)], horn, 2)
    # нижняя челюсть
    j = jaw * 5
    a.poly([p(-2, 2), p(3, 2.6 + j * 0.5), p(8, 2.2 + j), p(7, 4.4 + j), p(1, 5 + j * 0.5), p(-3, 4)], mat, 1)
    if jaw > 0.2:
        a.poly([p(0, 1.6), p(7, 1.6), p(6.5, 2.4 + j), p(1, 2.6 + j * 0.4)], "maw", 2, edge=False)
    a.ball(*p(-0.5, -0.5), 4.6 * s, 4.0 * s, mat, rot=ang)
    a.poly([p(0, -3.6), p(6, -2.4), p(9.4, -0.6), p(9, 1.8), p(3, 2.2), p(-1, 2)], mat, 3 if not dark else 2)
    a.poly([p(1, 0.6), p(9, 0.8), p(9, 1.8), p(3, 2.2)], mat, 2 if not dark else 1, edge=False)
    if jaw > 0.2:
        for u in (4, 6.4, 8.2):
            a.dot(*p(u, 2.0), 1, 2 if s > 0.9 else 1, (246, 244, 232))
    a.dot(*p(8.2, -0.9), 1, 1, INK)
    ex, ey = p(1.4, -1.9)
    a.dot(ex, ey, 2, 2 if s > 0.85 else 1, eye)
    a.dot(ex + 1, ey, 1, 1, (255, 255, 255))


def hydra(f, n):
    a = Art(108, 88)
    t = f / n * TAU
    back = [(-34, -46, .8), (-13, -61, .85), (13, -62, .85), (33, -50, .8)]
    front = [(-37, -22, .95), (-23, -40, 1.0), (1, -50, 1.05), (23, -38, 1.0), (37, -20, .95)]
    cx, by = 50, 74
    # хвост
    a.tube([(cx - 18, by), (cx - 34, by + 4), (cx - 46, by - 3), (cx - 49, by - 11)], 6, 1.6, "blue", rings=4)
    for i, (dx, dy, s) in enumerate(back):
        w = math.sin(t + i * 1.7) * 2.4
        hx, hy = cx + dx + w, by + dy + math.cos(t + i) * 1.4
        a.tube([(cx + dx * 0.25, by - 14), (cx + dx * 0.75 - 5, by - 14 + dy * 0.35), (hx - 7, hy + 8), (hx - 3, hy + 1)], 5, 3, "bluedk", rings=4, ringdark=.15)
        dragon_head(a, hx, hy, s, "bluedk", (190, 230, 255), ang=0.08 * math.sin(t + i), jaw=0.15 + 0.15 * (i % 2), dark=True)
    a.ball(cx - 1, by - 5, 27, 17, "blue", tex=np.where(((a.xx + np.floor(a.yy / 3) % 2 * 3) % 6 < 1) & (a.yy % 3 < 1), .16, 0))
    a.ball(cx + 4, by + 1, 17, 11, "belly", tex=np.where(a.yy % 4 < 1, -.18, 0))
    for sx in (-1, 1):
        a.tube([(cx + sx * 18, by - 2), (cx + sx * 25, by + 5), (cx + sx * 23, by + 10)], 6, 5, "blue")
        for k in range(3):
            a.dot(cx + sx * 23 - 5 + k * 4, by + 12, 2, 2, (240, 240, 230))
    for i in (0, 4, 1, 3, 2):
        dx, dy, s = front[i]
        w = math.sin(t + i * 1.3 + .8) * 3
        hx, hy = cx + dx + w, by + dy + math.cos(t * 1 + i * 1.1) * 1.8
        a.tube([(cx + dx * 0.42, by - 8), (cx + dx * 0.95 - 7, by - 10 + dy * 0.30), (hx - 9, hy + 10), (hx - 3, hy + 1)], 6, 3.6, "blue", rings=4, belly="belly")
        dragon_head(a, hx, hy, s, "blue", (255, 236, 120), ang=0.12 * math.sin(t + i * 1.4), jaw=0.25 + 0.45 * max(0, math.sin(t + i * 2.1)))
    # кристаллы манатита на спине
    for x, y, h in ((-15, -19, 7), (14, -18, 8), (0, -21, 6)):
        a.poly([(cx + x - 3, by + y + 3), (cx + x, by + y - h), (cx + x + 3, by + y + 3)], "ice", 3)
        a.line(cx + x, by + y - h + 2, cx + x, by + y + 1, (240, 252, 255))
    return a


# ------------------------------------------------------------------ големы


def golem(f, n, mat="stone", glow=(120, 220, 255), extra="crystal"):
    a = Art(72, 70)
    t = f / n * TAU
    b = round(math.sin(t) * 1.2)
    arm = round(math.sin(t + .8) * 1.6)
    cx = 36
    for sx in (-1, 1):  # ноги
        a.block(cx + sx * 11 - 7, 52, 14, 14, mat, crack=4)
        a.block(cx + sx * 11 - 8, 62, 16, 6, mat)
    a.block(cx - 12, 44 + b, 24, 11, mat)
    a.block(cx - 19, 22 + b, 38, 25, mat, crack=9)  # грудь
    a.block(cx - 13, 27 + b, 26, 15, mat)
    for sx in (-1, 1):  # руки
        a.block(cx + sx * 25 - 7, 21 + b, 14, 13, mat)
        a.block(cx + sx * 27 - 6, 33 + b + arm, 12, 12, mat, crack=3)
        a.block(cx + sx * 27 - 8, 44 + b + arm, 16, 13, mat, crack=5)
        a.dot(cx + sx * 27 - 4, 52 + b + arm, 1, 5, INK)
        a.dot(cx + sx * 27 + 3, 52 + b + arm, 1, 5, INK)
    a.block(cx - 9, 7 + b, 18, 16, mat, crack=3)  # голова
    a.block(cx - 11, 5 + b, 22, 6, mat)
    lit = tuple(min(255, int(c * (0.86 + 0.14 * math.sin(t)))) for c in glow)
    a.dot(cx - 7, 13 + b, 14, 4, INK)
    a.dot(cx - 5, 14 + b, 3, 2, lit)
    a.dot(cx + 3, 14 + b, 3, 2, lit)
    if extra == "crystal":
        a.poly([(cx, 28 + b), (cx + 5, 34 + b), (cx, 41 + b), (cx - 5, 34 + b)], "ice", 3)
        a.dot(cx - 1, 31 + b, 1, 5, (255, 255, 255))
        for x, h in ((-22, 8), (21, 9), (-27, 5)):
            a.poly([(cx + x - 3, 22 + b), (cx + x, 22 + b - h), (cx + x + 3, 22 + b)], "ice", 2)
    elif extra == "rune":
        for u, v in ((0, 0), (1, 1), (2, 2), (3, 3), (4, 2), (5, 1), (6, 0), (3, 4), (3, 5), (3, 6), (1, 5), (5, 5), (2, 7), (4, 7)):
            a.dot(cx - 6 + u * 2 - 0.4, 28 + b + v * 1.6, 2, 1, lit)
    else:  # глина: отпечатки ладоней и мох
        for x, y in ((-6, 33), (5, 36)):
            a.ball(cx + x, y + b, 3.4, 3, mat, edge=False, bias=-.24)
        for x, y, r in ((-20, 23, 5), (17, 22, 4), (-8, 6, 4)):
            a.ball(cx + x, y + b, r, r * .5, "moss")
    return a


# ------------------------------------------------------------------ червь


def worm(f, n):
    a = Art(92, 86)
    t = f / n * TAU
    w = math.sin(t) * 3
    by = 74
    a.ball(42, by + 1, 34, 10, "sand")
    a.tube([(20, by - 2), (13, by - 22), (26, by - 44 + w * .3), (48 + w, by - 52)], 13, 15, "worm", rings=7)
    a.tube([(70, by - 1), (79, by - 12 - w * .4), (86, by - 5)], 6, 2, "worm", rings=5)
    # пасть кругом
    mx, my = 56 + w, by - 50
    for k in range(5):  # лепестки челюстей
        an = k / 5 * TAU - .6 + .06 * math.sin(t + k)
        px, py = mx + math.cos(an) * 14, my + math.sin(an) * 16
        a.poly([(mx + math.cos(an - .5) * 12, my + math.sin(an - .5) * 14), (px + math.cos(an) * 8, py + math.sin(an) * 8), (mx + math.cos(an + .5) * 12, my + math.sin(an + .5) * 14)], "worm", 3)
    a.ball(mx, my, 14.5, 16, "worm", bias=.05)
    a.ball(mx + 1, my + .5, 11.5, 13, "maw", bias=-.1)
    a.ball(mx + 2, my + 1, 6, 7, "maw", edge=False, bias=-.55)
    for ring, (rx, ry, m) in enumerate(((11, 12.4, 14), (7.4, 8.4, 9))):
        for k in range(m):
            an = k / m * TAU + ring * .3 + .05 * math.sin(t)
            x, y = mx + 1 + math.cos(an) * rx, my + .5 + math.sin(an) * ry
            a.line(x, y, x - math.cos(an) * 3, y - math.sin(an) * 3, (250, 244, 224))
    # песок у основания осыпается
    a.ball(22, by + 5, 20, 7, "sand")
    a.ball(58, by + 5, 25, 7, "sand")
    for k in range(12):
        a.dot(8 + (k * 17 + f * 5) % 74, by - 5 + (k * 7 + f * 2) % 9, 1, 1, (250, 222, 162))
    return a


# ------------------------------------------------------------------ олень-владыка


def antler(a, x, y, sx, t, mat, leaf):
    main = [(x, y), (x + sx * 6, y - 9), (x + sx * 5, y - 18), (x + sx * 12, y - 25)]
    a.tube(main, 2.1, 1, mat)
    for (bx, by_, ex, ey) in ((6, -9, 15, -13), (5.4, -15, -1, -23), (7, -20, 17, -20)):
        a.tube([(x + sx * bx, y + by_), (x + sx * (bx + ex) / 2, y + (by_ + ey) / 2 + 1), (x + sx * ex, y + ey)], 1.5, .8, mat)
    for i, (lx, ly, r) in enumerate(((15, -14, 3.4), (-1, -24, 3.2), (17, -21, 3.2), (12, -26, 3.8), (6, -11, 2.4))):
        a.ball(x + sx * lx, y + ly + .5 * math.sin(t + i), r, r * .85, leaf)


def stag(f, n, fur="fur", leaf="leaf", horn="bark", eye=(180, 255, 140)):
    a = Art(96, 104, oy=17)
    t = f / n * TAU
    b = math.sin(t) * .9
    # дальние ноги
    for x, k in ((27, 0), (57, 1)):
        a.tube([(x + 4, 58), (x + 6, 70), (x + 4, 82)], 3.6, 2.2, fur, bias=-.2)
        a.dot(x + 2, 82, 5, 3, (40, 30, 30))
    a.tube([(17, 50 + b), (11, 47 + b), (9, 52 + b)], 3, 2, fur)
    a.ball(28, 53 + b, 14, 12, fur)
    a.ball(56, 51 + b, 14, 13, fur)
    a.ball(42, 52 + b, 23, 11.5, fur, edge=False)
    a.ball(42, 58 + b, 20, 5, "bone", edge=False, bias=-.1)
    for x in (20, 52):
        a.tube([(x, 58), (x - 2, 70), (x, 83)], 4.2, 2.5, fur)
        a.dot(x - 3, 83, 6, 3, (52, 38, 34))
    # мох и цветы на спине
    for i, (x, r) in enumerate(((22, 7), (33, 8), (45, 7), (54, 5))):
        a.ball(x, 42 + b + (i % 2), r, 3.6, leaf)
    for x, y in ((24, 39), (35, 38), (44, 40), (50, 40)):
        a.dot(x, y + b, 2, 2, (255, 236, 150) if leaf == "leaf" else (255, 255, 255))
    # шея с гривой
    hx, hy = 72, 29 + b * 1.4
    a.tube([(57, 48 + b), (64, 40 + b), (69, 31 + b * 1.3)], 9, 5.6, fur)
    a.tube([(62, 55 + b), (66, 46 + b), (70, 37 + b)], 4.6, 3, "bone", bias=-.05)
    antler(a, hx - 3, hy - 5, -1, t, horn, leaf)
    antler(a, hx + 2, hy - 5, .72, t + 1, horn, leaf)
    a.poly([(hx - 5, hy - 2), (hx - 13, hy - 5), (hx - 6, hy + 3)], fur, 2)
    a.ball(hx, hy, 6.6, 6, fur)
    a.poly([(hx + 1, hy - 4), (hx + 12, hy + 2), (hx + 12, hy + 6), (hx + 6, hy + 7), (hx - 1, hy + 5)], fur, 3)
    a.poly([(hx + 7, hy + 3), (hx + 12, hy + 3), (hx + 12, hy + 6), (hx + 6, hy + 7)], "bone", 2, edge=False)
    a.dot(hx + 11, hy + 1, 2, 2, INK)
    a.dot(hx + 2, hy - 2, 3, 2, eye)
    a.dot(hx + 3, hy - 2, 1, 1, (255, 255, 255))
    return a


# ------------------------------------------------------------------ дракон


def dragon(f, n, mat="red", belly="gold", wings=True):
    a = Art(110, 92)
    t = f / n * TAU
    b = math.sin(t) * 1.2
    flap = math.sin(t) * 7

    def wing(sx, x, y, tone):
        tip = (x + sx * 34, y - 30 - flap)
        el = (x + sx * 12, y - 24 - flap * .7)
        pts = [(x, y), el, tip, (x + sx * 33, y - 12 - flap * .4), (x + sx * 25, y - 13 - flap * .3), (x + sx * 23, y - 1), (x + sx * 14, y - 4), (x + sx * 9, y + 7)]
        a.poly(pts, mat, tone, grad=("y", y - 32, y + 8))
        for q in (pts[2], pts[3], pts[5], pts[7]):
            a.line(el[0], el[1], q[0], q[1], RAMPS[mat][0])
        a.tube([(x, y), el, tip], 2.4, 1.2, mat)
        a.dot(el[0] - 1, el[1] - 4, 2, 4, (240, 230, 210))

    a.tube([(38, 70), (22, 78), (10, 72), (5, 60 + b * 2)], 8, 1.6, mat, rings=5)
    a.poly([(5, 62 + b * 2), (0, 54 + b * 2), (9, 53 + b * 2)], mat, 3)
    if wings:
        wing(1, 50, 46 + b, 1)
    for x in (30, 60):
        a.tube([(x + 6, 66), (x + 9, 76), (x + 7, 85)], 5, 3.4, mat, bias=-.2)
    a.ball(46, 60 + b, 21, 15, mat, tex=np.where(((a.xx + np.floor(a.yy / 3) % 2 * 3) % 6 < 1) & (a.yy % 3 < 1), .14, 0))
    a.ball(54, 65 + b, 14, 10, belly, tex=np.where(a.yy % 4 < 1, -.2, 0))
    a.tube([(58, 54 + b), (70, 46 + b), (72, 33 + b), (78, 25 + b)], 10, 5, mat, rings=5, belly=belly)
    for k, (x, y) in enumerate(((30, 45), (39, 43), (48, 43), (58, 41), (64, 35), (66, 27))):
        a.poly([(x - 3, y + 2 + b), (x - 1, y - 5 + b), (x + 3, y + 2 + b)], belly, 3)
    for x in (28, 58):
        a.tube([(x, 66 + b), (x - 3, 76), (x, 86)], 6.4, 4.2, mat)
        for k in range(3):
            a.dot(x - 4 + k * 4, 88, 2, 3, (244, 238, 220))
    if wings:
        wing(-1, 40, 47 + b, 2)
    dragon_head(a, 80, 23 + b, 1.75, mat, (255, 240, 120), ang=.06 + .05 * math.sin(t), jaw=.25 + .35 * max(0, math.sin(t + 1)))
    if wings and math.sin(t + 1) > .5:
        for k, (x, y, r) in enumerate(((99, 31, 2.6), (103, 32, 1.8))):
            a.ball(x, y + b, r, r, "gold", edge=False, bias=.2)
    return a


# ------------------------------------------------------------------ каменный тиран


def tyrant(f, n):
    a = Art(104, 88)
    t = f / n * TAU
    b = math.sin(t) * 1.3
    a.tube([(40, 52 + b), (24, 54 + b), (12, 48), (3, 44 - b * 2)], 11, 2, "stone", rings=5)
    a.tube([(52, 58 + b), (60, 68), (54, 76), (58, 84)], 8, 4, "stone", bias=-.22)
    a.ball(48, 50 + b, 22, 17, "stone", rot=-.25, tex=np.where((np.floor(a.xx / 5) + np.floor(a.yy / 5)) % 3 < 1, .08, 0))
    a.ball(56, 57 + b, 13, 11, "sand", rot=-.5, bias=-.05, tex=np.where(a.yy % 4 < 1, -.18, 0))
    a.tube([(42, 57 + b), (48, 70), (38, 76), (42, 84)], 10, 5, "stone")
    a.poly([(33, 87), (36, 81), (50, 81), (54, 87)], "stone", 2)
    for k in range(3):
        a.dot(46 + k * 3, 85, 2, 3, (246, 240, 224))
    a.tube([(58, 44 + b), (68, 36 + b), (74, 28 + b)], 12, 9, "stone")
    for x, y, h in ((22, 45, 7), (32, 38, 9), (43, 33, 10), (55, 29, 9), (63, 21, 8)):
        a.poly([(x - 5, y + 4 + b), (x - 1, y - h + b), (x + 5, y + 3 + b)], "moss", 2)
    a.tube([(64, 52 + b), (71, 55 + b), (74, 51 + b + math.sin(t + 1))], 3, 2, "stone")
    j = 3 + 3 * max(0, math.sin(t + .7))
    hx, hy = 78, 24 + b
    a.poly([(hx - 6, hy + 7), (hx + 8, hy + 8 + j), (hx + 21, hy + 6 + j), (hx + 20, hy + 11 + j), (hx + 6, hy + 14 + j), (hx - 6, hy + 13)], "stone", 1)
    a.poly([(hx - 1, hy + 5), (hx + 20, hy + 5), (hx + 19, hy + 7 + j), (hx + 6, hy + 9 + j)], "maw", 2, edge=False)
    a.ball(hx, hy, 11, 10, "stone")
    a.poly([(hx, hy - 9), (hx + 13, hy - 6), (hx + 23, hy - 1), (hx + 23, hy + 5), (hx + 8, hy + 6), (hx - 3, hy + 5)], "stone", 3)
    a.poly([(hx + 4, hy + 2), (hx + 23, hy + 2), (hx + 23, hy + 5), (hx + 8, hy + 6)], "stone", 2, edge=False)
    for k in range(6):
        a.dot(hx + 6 + k * 3, hy + 6, 2, 3 if k % 2 else 2, (250, 246, 230))
        a.dot(hx + 7 + k * 2.4, hy + 6 + j, 1, 2, (250, 246, 230))
    a.dot(hx + 4, hy - 5, 4, 3, INK)
    a.dot(hx + 5, hy - 5, 2, 2, (255, 170, 60))
    a.dot(hx + 20, hy - 1, 2, 1, INK)
    a.poly([(hx + 1, hy - 8), (hx + 3, hy - 14), (hx + 8, hy - 7)], "bone", 3)
    return a


# ------------------------------------------------------------------ безголовый рыцарь


def knight(f, n):
    a = Art(72, 78)
    t = f / n * TAU
    b = round(math.sin(t) * 1.1)
    cx = 34
    sway = math.sin(t) * 2
    a.poly([(cx - 14, 26 + b), (cx + 13, 26 + b), (cx + 18 + sway, 70), (cx + 8 + sway, 66), (cx, 72), (cx - 10 + sway, 66), (cx - 19 + sway, 71)], "cape", 2, grad=("x", cx + 20, cx - 20))
    for sx in (-1, 1):
        a.tube([(cx + sx * 6, 50), (cx + sx * 8, 60), (cx + sx * 8, 70)], 5.4, 4.6, "steel", rings=8)
        a.poly([(cx + sx * 8 - 6, 75), (cx + sx * 8 - 5, 69), (cx + sx * 8 + 5, 69), (cx + sx * 8 + 7, 75)], "black", 2)
    a.poly([(cx - 12, 46 + b), (cx + 12, 46 + b), (cx + 15, 58 + b), (cx + 5, 55 + b), (cx, 61 + b), (cx - 5, 55 + b), (cx - 15, 58 + b)], "black", 2)
    a.ball(cx, 38 + b, 14, 13, "steel")
    a.line(cx, 28 + b, cx, 50 + b, RAMPS["steel"][0])
    a.poly([(cx, 32 + b), (cx + 4, 37 + b), (cx, 44 + b), (cx - 4, 37 + b)], "gold", 3)
    a.dot(cx - 12, 47 + b, 24, 3, RAMPS["gold"][1])
    a.dot(cx - 2, 46 + b, 4, 5, RAMPS["gold"][3])
    # воротник и синее пламя вместо головы
    a.ball(cx, 25 + b, 9, 4, "black")
    for i, (dx, h, r) in enumerate(((-4, 9, 3.4), (4, 10, 3.4), (0, 16, 5))):
        fl = 1.5 * math.sin(t * 2 + i * 2)
        a.poly([(cx + dx - r, 24 + b), (cx + dx - r * .8 + fl * .3, 18 + b), (cx + dx + fl, 23 + b - h - 3), (cx + dx + r * .8, 17 + b), (cx + dx + r, 24 + b)], "ice", 2 if i < 2 else 3, edge=i == 2)
    a.poly([(cx - 2, 24 + b), (cx + math.sin(t * 2), 14 + b), (cx + 2, 24 + b)], "ice", 4, edge=False)
    # левая рука со шлемом
    a.tube([(cx - 14, 32 + b), (cx - 21, 41 + b), (cx - 18, 50 + b)], 4.6, 3.8, "steel", rings=6)
    a.ball(cx - 14, 30 + b, 7, 6, "steel")
    a.ball(cx - 22, 53 + b, 7, 7.4, "black")
    a.poly([(cx - 27, 52 + b), (cx - 17, 52 + b), (cx - 18, 55 + b), (cx - 26, 55 + b)], "steel", 0, edge=False)
    a.dot(cx - 25, 53 + b, 2, 1, (150, 230, 255))
    a.dot(cx - 20, 53 + b, 2, 1, (150, 230, 255))
    a.poly([(cx - 23, 46 + b), (cx - 26, 38 + b), (cx - 19, 45 + b)], "cape", 3)
    # правая рука с мечом
    sw = b * 1.5
    a.poly([(cx + 22, 48 + sw), (cx + 26, 48 + sw), (cx + 33, 9 + sw), (cx + 31, 3 + sw), (cx + 27, 9 + sw)], "steel", 4)
    a.line(cx + 25, 46 + sw, cx + 30, 9 + sw, RAMPS["steel"][2])
    a.poly([(cx + 16, 47 + sw), (cx + 32, 50 + sw), (cx + 31, 53 + sw), (cx + 16, 50 + sw)], "gold", 2)
    a.tube([(cx + 14, 32 + b), (cx + 22, 42 + b), (cx + 23, 54 + sw)], 4.6, 3.6, "steel", rings=6)
    a.ball(cx + 14, 30 + b, 7, 6, "steel")
    a.dot(cx + 21, 57 + sw, 3, 4, RAMPS["bark"][1])
    return a


# ------------------------------------------------------------------ лич


def lich(f, n):
    a = Art(72, 82)
    t = f / n * TAU
    b = math.sin(t) * 2
    cx = 36
    pts = [(cx - 12, 30 + b), (cx + 12, 30 + b), (cx + 20, 66 + b)]
    for k in range(7):
        pts.append((cx + 19 - k * 6.2, (74 if k % 2 else 67) + b + math.sin(t + k)))
    a.poly(pts, "robe", 2, grad=("x", cx + 18, cx - 18))
    a.poly([(cx - 4, 34 + b), (cx + 4, 34 + b), (cx + 6, 68 + b), (cx - 6, 68 + b)], "black", 1, edge=False)
    for y in range(38, 66, 5):  # рёбра
        a.dot(cx - 4, y + b, 8, 1, RAMPS["bone"][2])
    for sx in (-1, 1):
        a.poly([(cx + sx * 9, 32 + b), (cx + sx * 26, 40 + b), (cx + sx * 27, 54 + b), (cx + sx * 20, 51 + b), (cx + sx * 11, 46 + b)], "robe", 3 if sx < 0 else 1)
        a.ball(cx + sx * 12, 32 + b, 8, 5.4, "robe")
        a.poly([(cx + sx * 9, 28 + b), (cx + sx * 21, 22 + b), (cx + sx * 16, 33 + b)], "gold", 2)
    # посох
    a.tube([(cx + 25, 20 + b), (cx + 26, 50 + b), (cx + 25, 76 + b)], 1.6, 1.3, "bark")
    a.tube([(cx + 25, 22 + b), (cx + 19, 14 + b), (cx + 24, 6 + b), (cx + 31, 10 + b)], 1.8, 1.2, "gold")
    g = 4 + .6 * math.sin(t * 2)
    a.ball(cx + 25, 14 + b, g, g, "leaf", bias=.2)
    a.dot(cx + 23, 12 + b, 2, 1, (240, 255, 220))
    for k in range(3):
        a.dot(cx + 23, 50 + b + k * 2, 5, 1, RAMPS["bone"][3])
    for k in range(4):  # костлявая левая рука
        a.line(cx - 25, 52 + b, cx - 32 + k * 3, 60 + b + (k % 2), RAMPS["bone"][3])
    # череп в короне
    hy = 21 + b * 1.1
    a.ball(cx, hy + 1, 13, 12, "robe", bias=-.2)
    a.ball(cx, hy, 9.4, 9, "bone")
    a.poly([(cx - 5, hy + 6), (cx + 5, hy + 6), (cx + 4, hy + 12), (cx - 4, hy + 12)], "bone", 2)
    for k in range(4):
        a.dot(cx - 4 + k * 2.4, hy + 8, 1, 4, INK)
    for sx in (-1, 1):
        a.ball(cx + sx * 4, hy + 1, 2.8, 3, "black", edge=False, bias=-.5)
        a.dot(cx + sx * 4 - 1, hy, 2, 2, (150, 255, 130))
    a.dot(cx - 1, hy + 4, 2, 2, INK)
    a.poly([(cx - 10, hy - 4), (cx - 11, hy - 14), (cx - 6, hy - 9), (cx - 3, hy - 16), (cx, hy - 10), (cx + 3, hy - 16), (cx + 6, hy - 9), (cx + 11, hy - 14), (cx + 10, hy - 4)], "gold", 3)
    a.dot(cx - 10, hy - 6, 20, 1, RAMPS["gold"][1])
    a.dot(cx - 1, hy - 9, 2, 3, (220, 60, 80))
    return a


# ------------------------------------------------------------------ йети


def yeti(f, n):
    a = Art(84, 82)
    t = f / n * TAU
    b = math.sin(t) * 1.3
    cx = 42
    rs = np.random.RandomState(5)

    def tufts(x, y, rx, ry, m, a0=0.0, a1=TAU):
        for k in range(m):
            an = a0 + (a1 - a0) * k / max(1, m - 1)
            px, py = x + math.cos(an) * rx * .92, y + math.sin(an) * ry * .92
            a.poly([(px - math.sin(an) * 3, py + math.cos(an) * 3), (px + math.cos(an) * 5, py + math.sin(an) * 5 + 2), (px + math.sin(an) * 3, py - math.cos(an) * 3)], "white", 2)

    for sx in (-1, 1):
        a.ball(cx + sx * 13, 70, 9.5, 9, "white", bias=-.08)
        a.poly([(cx + sx * 13 - 9, 79), (cx + sx * 13 - 7, 73), (cx + sx * 13 + 7, 73), (cx + sx * 13 + 9, 79)], "ice", 1)
    tufts(cx, 48 + b, 25, 23, 22)
    a.ball(cx, 48 + b, 25, 23, "white")
    a.ball(cx, 54 + b, 15, 14, "ice", edge=False, bias=.12)
    for _ in range(26):
        x, y = cx + rs.uniform(-20, 20), 48 + b + rs.uniform(-16, 18)
        a.line(x, y, x - 1, y + 3, RAMPS["white"][rs.choice([1, 2])])
    for sx in (-1, 1):
        w = math.sin(t + sx) * 2
        a.tube([(cx + sx * 21, 36 + b), (cx + sx * 33, 47 + b), (cx + sx * 31, 62 + b + w)], 9, 8, "white")
        a.ball(cx + sx * 30, 66 + b + w, 8, 6.4, "ice", bias=-.1)
        for k in range(3):
            a.dot(cx + sx * 30 - 5 + k * 4, 70 + b + w, 2, 4, (250, 250, 240))
    hy = 24 + b * 1.3
    for sx in (-1, 1):
        a.tube([(cx + sx * 10, hy - 6), (cx + sx * 20, hy - 11), (cx + sx * 20, hy - 20)], 3.6, 1, "bone", rings=4)
    tufts(cx, hy, 16, 14, 13, math.pi, TAU)
    a.ball(cx, hy, 16, 14, "white")
    a.ball(cx, hy + 3, 11, 9, "ice", bias=-.05)
    a.dot(cx - 9, hy - 2, 18, 2, RAMPS["white"][3])
    for sx in (-1, 1):
        a.dot(cx + sx * 5 - 1.5, hy + 1, 3, 2, (255, 90, 70))
        a.dot(cx + sx * 5 - .5, hy + 1, 1, 1, (255, 240, 220))
    m = 3 + round(1.4 * max(0, math.sin(t)))
    a.dot(cx - 6, hy + 6, 12, m, RAMPS["maw"][0])
    for x in (-6, 4):
        a.dot(cx + x, hy + 4 + m - 1, 2, 4, (252, 250, 238))
    a.dot(cx - 1, hy + 6, 2, 1, (252, 250, 238))
    return a


# ------------------------------------------------------------------ куклы


def doll(f, n, queen=False):
    a = Art(64, 80) if queen else Art(48, 64)
    t = f / n * TAU
    cx = a.w // 2
    b = round(math.sin(t) * 1.2)
    top = 25 if queen else 15
    sw = math.sin(t) * 2.4
    # нити кукловода
    for x in (-15, -5, 5, 15):
        a.line(cx + x * (1.25 if queen else 1), 0, cx + x * (1.1 if queen else .9), top + 14 + b, (150, 170, 200))
    if queen:
        a.poly([(cx - 9, 48 + b), (cx + 9, 48 + b), (cx + 24 + sw * .4, 76), (cx - 24 + sw * .4, 76)], "dress", 2, grad=("x", cx + 22, cx - 22))
        for k in range(8):
            a.ball(cx - 21 + k * 6 + sw * .4, 76, 3.4, 2.6, "dress", bias=.12)
        for k in range(3):
            a.line(cx - 5 + k * 5, 52 + b, cx - 13 + k * 13, 73, RAMPS["dress"][1])
    else:
        for sx in (-1, 1):
            a.tube([(cx + sx * 4, 42 + b), (cx + sx * 5, 49), (cx + sx * 5, 58)], 3, 2.4, "wood")
            a.ball(cx + sx * 5, 50, 2.6, 2.6, "bone")
            a.poly([(cx + sx * 5 - 4, 62), (cx + sx * 5 - 3, 57), (cx + sx * 5 + 3, 57), (cx + sx * 5 + 5, 62)], "bark", 2)
        a.ball(cx, 42 + b, 7, 4, "bone", bias=-.15)
    a.poly([(cx - 9, top + 12 + b), (cx + 9, top + 12 + b), (cx + 6, top + 26 + b), (cx - 6, top + 26 + b)], "dress" if queen else "wood", 3)
    a.line(cx, top + 14 + b, cx, top + 25 + b, RAMPS["dress" if queen else "wood"][1])
    for sx in (-1, 1):
        w = math.sin(t + sx * .9) * 3
        x0, y0 = cx + sx * 10, top + 14 + b
        a.tube([(x0, y0), (cx + sx * 15, top + 21 + b + w * .4), (cx + sx * (19 if queen else 16), top + 27 + b + w)], 2.8, 2.2, "wood")
        a.ball(x0, y0, 3.2, 3.2, "bone")
        a.ball(cx + sx * 15, top + 21 + b + w * .4, 2.3, 2.3, "bone")
        a.ball(cx + sx * (19 if queen else 16), top + 28 + b + w, 2.8, 2.8, "wood")
    hy = top + 2 + b
    if queen:
        a.ball(cx, hy + 1, 14, 13, "black")
        a.ball(cx - 12, hy + 11, 4, 9, "black")
        a.ball(cx + 12, hy + 11, 4, 9, "black")
    a.ball(cx, hy, 10, 10, "bone" if queen else "wood")
    if queen:
        a.poly([(cx - 10, hy - 3), (cx - 7, hy - 10), (cx + 7, hy - 10), (cx + 10, hy - 3), (cx + 3, hy - 6), (cx - 3, hy - 5)], "black", 2, edge=False)
        a.poly([(cx - 8, hy - 9), (cx - 10, hy - 19), (cx - 4, hy - 13), (cx, hy - 21), (cx + 4, hy - 13), (cx + 10, hy - 19), (cx + 8, hy - 9)], "gold", 3)
        a.dot(cx - 1, hy - 15, 2, 3, (120, 220, 255))
    for sx in (-1, 1):
        a.ball(cx + sx * 4.4, hy + 1, 2.6, 2.8, "black", edge=False, bias=-.4)
        a.dot(cx + sx * 4.4 - 1, hy, 2, 2, (255, 120, 150) if queen else (255, 210, 90))
        if queen:
            a.dot(cx + sx * 6.6 - 1, hy + 4, 2, 1, (226, 120, 130))
    a.dot(cx - 3, hy + 6, 6, 1, INK)
    a.dot(cx - 4, hy + 5, 1, 4, INK)
    a.dot(cx + 3, hy + 5, 1, 4, INK)
    return a


# ------------------------------------------------------------------ тварь из разрыва


def rift(f, n):
    a = Art(100, 84, ox=4, oy=4)
    t = f / n * TAU
    cx, cy = 46, 42
    for k in range(9):
        an = -.15 + k / 8 * (math.pi + .3)
        x, y = cx + math.cos(an) * 20, cy + 6 + math.sin(an) * 13
        w = math.sin(t + k * 1.7) * 5
        ex, ey = cx + math.cos(an) * 40 + w, min(76, cy + 12 + math.sin(an) * 26 + abs(w) * .4)
        a.tube([(x, y), ((x + ex) / 2 - w * .7, (y + ey) / 2 + 5), (ex, ey), (ex + (4 if ex > cx else -4), ey - 6)], 5, 1.3, "void", rings=5)
    for k in range(5):
        an = -math.pi * (.16 + .17 * k)
        a.tube([(cx + math.cos(an) * 18, cy + math.sin(an) * 14), (cx + math.cos(an) * 28 + math.sin(t + k) * 2, cy + math.sin(an) * 26), (cx + math.cos(an + .25) * 34, cy + math.sin(an) * 36 + math.sin(t + k))], 3.6, .8, "void", bias=.08)
    a.ball(cx, cy, 26, 21, "void", tex=np.where((np.sin(a.xx * .9 + a.yy * .5) + np.sin(a.yy * 1.1 - a.xx * .3)) > 1.3, .14, 0))
    m = 4 + 2 * max(0, math.sin(t))
    a.ball(cx + 2, cy + 11, 16, m + 2, "maw", bias=-.3)
    for k in range(9):
        a.poly([(cx - 12 + k * 3.4, cy + 11 - m), (cx - 10.6 + k * 3.4, cy + 11 - m + 4), (cx - 9.2 + k * 3.4, cy + 11 - m)], "bone", 4, edge=False)
        a.poly([(cx - 11 + k * 3.2, cy + 12 + m), (cx - 9.6 + k * 3.2, cy + 12 + m - 3), (cx - 8.2 + k * 3.2, cy + 12 + m)], "bone", 3, edge=False)
    for i, (x, y, r) in enumerate(((0, -7, 7), (-14, -4, 4), (14, -5, 4.4), (-8, -15, 3), (9, -16, 2.8), (-20, 4, 2.6), (20, 4, 2.8))):
        if (f + i * 2) % 11 == 0:
            a.dot(cx + x - r, cy + y, round(r * 2), 1, INK)
            continue
        a.ball(cx + x, cy + y, r, r, "gold", bias=.12)
        lx = 1.2 * math.cos(t + i * .3)
        a.dot(cx + x - r * .22 + lx * r * .15, cy + y - r * .75, max(1, round(r * .36)), max(2, round(r * 1.5)), INK)
        a.dot(cx + x - r * .5, cy + y - r * .6, 1, 1, (255, 255, 255))
    return a


# ключ: (функция, кадров, где лицо: x, y, размер вырезки)
# ------------------------------------------------------------------ ёлка близнецов (не противник — украшение сцен и карт)


def yolka(f, n, star=True, dead=False):
    a = Art(48, 66)
    cx = 24
    a.block(17, 55, 14, 9, "clay" if not dead else "stone")
    a.dot(17, 57, 14, 1, (246, 204, 92) if not dead else (112, 118, 136))
    a.poly([(cx - 2, 46), (cx + 2, 46), (cx + 2, 56), (cx - 2, 56)], "bark", 1)
    rs = np.random.RandomState(5)
    if dead:
        # сухое дерево пустоши: ветки-рогульки
        a.tube([(cx, 56), (cx - 1, 40), (cx + 1, 24), (cx, 9)], 2.6, 1.0, "bark")
        for (y, dx, dy) in [(44, -15, -9), (41, 15, -10), (33, -14, -10), (29, 13, -9), (22, -9, -8), (18, 8, -7)]:
            a.tube([(cx, y), (cx + dx * 0.5, y + dy * 0.35), (cx + dx, y + dy)], 1.7, 0.8, "bark")
        balls = [(9, 36), (38, 32), (11, 24), (36, 21), (16, 15), (31, 12), (17, 39), (31, 36), (18, 28), (30, 25)]
    else:
        tiers = [(30, 57, 20), (21, 46, 16.5), (13, 35, 12.5), (6, 23, 8.5)]
        for top, bot, w in tiers:
            pts = [(cx, top)]
            k = 7
            for i in range(k + 1):
                x = cx + w - 2 * w * i / k
                pts.append((x, bot - (0 if i % 2 == 0 else 3) - abs(x - cx) * 0.10))
            a.poly(pts, "leaf", 1, grad=("x", cx + w, cx - w))
            for _ in range(int(w * 2.4)):
                yy = rs.uniform(top + 4, bot - 4)
                hw = w * (yy - top) / (bot - top) - 2
                xx = cx + rs.uniform(-hw, hw)
                a.dot(xx, yy, 1, 2, RAMPS["leaf"][0 if xx > cx else 3])
        balls = [(10, 52), (19, 53), (29, 51), (38, 52), (13, 42), (24, 43), (34, 41), (17, 31), (29, 32), (21, 21), (27, 20)]
        # бусы дугами
        for (x1, x2, y, sag) in [(9, 39, 46, 5), (13, 35, 36, 4), (17, 31, 26, 3)]:
            for i in range(0, 15):
                t = i / 14
                a.dot(x1 + (x2 - x1) * t, y + sag * 4 * t * (1 - t), 1, 1, (255, 232, 160) if i % 2 else (206, 154, 98))
    cols = [(226, 66, 62), (246, 204, 92), (84, 156, 236), (240, 140, 180), (236, 244, 252)]
    if dead:
        cols = [(196, 142, 82), (112, 118, 136), (206, 210, 216), (178, 48, 38), (246, 204, 92)]
    for i, (x, y) in enumerate(balls):
        on = (i + f) % 3 == 0
        c = cols[i % len(cols)]
        dk = tuple(int(v * 0.62) for v in c)
        a.dot(x - 1, y, 4, 2, dk)
        a.dot(x, y - 1, 2, 4, dk)
        a.dot(x, y, 2, 2, c)
        a.dot(x - 1, y, 2, 1, c)
        a.dot(x, y - 1, 1, 1, c)
        if on:
            a.dot(x, y, 1, 1, (255, 255, 255))
            a.dot(x + 1, y - 1, 1, 1, (255, 255, 230))
    if star:
        # деревянная звезда. Кривая
        sx, sy = cx + 0.5, 7
        pts = []
        for i in range(10):
            r = (6.6 if i % 2 == 0 else 2.9) * (1.12 if i == 2 else 0.9 if i == 6 else 1)
            an = -math.pi / 2 + i * math.pi / 5 + 0.13
            pts.append((sx + r * math.cos(an), sy + r * math.sin(an)))
        a.poly(pts, "wood", 3, grad=("y", 0, 14))
        a.dot(sx - 1, sy - 2, 1, 2, (255, 236, 190))
        a.dot(sx + 1, sy + 1, 1, 1, (118, 74, 44))
    return a


def magic_armor(f, n, parts=6, stand=False):
    """Магический доспех: великан из стали и манатита. parts — сколько деталей уже собрано (ноги, корпус, руки, шлем, ядро)."""
    a = Art(76, 86)
    t = f / n * TAU
    b = 0 if stand else round(math.sin(t) * 1.1)
    arm = 0 if stand else round(math.sin(t + .9) * 1.3)
    cx = 38
    if stand:  # козлы, на которых его собирают
        for x in (cx - 26, cx + 24):
            a.block(x, 12, 4, 70, "wood")
        a.block(cx - 28, 10, 58, 4, "wood")
        a.block(cx - 30, 80, 62, 5, "wood")
        a.line(cx, 14, cx, 26, RAMPS["black"][2])
        a.poly([(cx - 3, 25), (cx + 3, 25), (cx + 2, 30), (cx - 2, 30)], "steel", 2)
        if parts < 2:
            a.block(cx - 2, 30, 4, 50, "wood")
    if parts >= 1:  # ноги
        for sx in (-1, 1):
            x = cx + sx * 9
            a.tube([(x, 52), (x + sx * 1.5, 62), (x + sx * 2, 74)], 6.6, 6.0, "steel", rings=7)
            a.ball(x + sx * 1.6, 63, 5.4, 4.6, "gold")
            a.poly([(x + sx * 2 - 8, 82), (x + sx * 2 - 7, 74), (x + sx * 2 + 7, 74), (x + sx * 2 + 9, 82)], "black", 3, grad=("y", 72, 84))
            a.dot(x + sx * 2 - 6, 76, 12, 1, RAMPS["gold"][2])
    if parts >= 2:  # корпус
        a.poly([(cx - 13, 47 + b), (cx + 13, 47 + b), (cx + 16, 59 + b), (cx + 6, 56 + b), (cx, 62 + b), (cx - 6, 56 + b), (cx - 16, 59 + b)], "black", 3)
        for q in (-10, 0, 10):
            a.dot(cx + q - 1, 50 + b, 2, 5, RAMPS["gold"][2])
        a.ball(cx, 37 + b, 18, 15, "steel")
        a.poly([(cx - 15, 30 + b), (cx - 3, 26 + b), (cx - 3, 44 + b), (cx - 12, 47 + b)], "steel", 3, edge=False, grad=("y", 26, 48))
        a.poly([(cx + 15, 30 + b), (cx + 3, 26 + b), (cx + 3, 44 + b), (cx + 12, 47 + b)], "steel", 2, edge=False, grad=("y", 26, 48))
        a.line(cx, 24 + b, cx, 51 + b, RAMPS["steel"][0])
        a.dot(cx - 14, 47 + b, 28, 2, RAMPS["gold"][1])
        a.dot(cx - 14, 47 + b, 28, 1, RAMPS["gold"][3])
        a.ball(cx, 36 + b, 6.4, 6.4, "black")
        a.ball(cx, 36 + b, 4.2, 4.2, "steel", bias=-.35, edge=False)
    for side, need in ((-1, 3), (1, 4)):  # руки
        if parts < need:
            continue
        sh = cx + side * 20
        yb = b + arm
        a.tube([(sh, 32 + b), (cx + side * 27, 41 + yb), (cx + side * 26, 52 + yb)], 6.2, 6.8, "steel", rings=6)
        a.ball(cx + side * 26, 56 + yb, 7.2, 6.4, "black")
        for q in range(3):
            a.dot(cx + side * 26 - 4 + q * 3, 57 + yb, 1, 5, INK)
        a.poly([(cx + side * 26 - 7, 50 + yb), (cx + side * 26 + 7, 50 + yb), (cx + side * 26 + 6, 53 + yb), (cx + side * 26 - 6, 53 + yb)], "gold", 2)
        a.ball(sh, 28 + b, 10, 8, "steel")
        a.poly([(sh - 8, 31 + b), (sh + 8, 31 + b), (sh + 7, 34 + b), (sh - 7, 34 + b)], "gold", 2, edge=False)
        a.dot(sh - 1, 23 + b, 2, 5, RAMPS["gold"][3])
    lit = (140, 226, 255)
    if parts >= 5:  # шлем
        a.ball(cx, 17 + b, 9.4, 9.6, "steel")
        a.poly([(cx - 9, 18 + b), (cx + 9, 18 + b), (cx + 7, 27 + b), (cx, 29 + b), (cx - 7, 27 + b)], "steel", 2, grad=("x", cx + 12, cx - 12))
        a.poly([(cx - 1.5, 3 + b), (cx + 1.5, 3 + b), (cx + 2, 16 + b), (cx - 2, 16 + b)], "gold", 3)
        a.dot(cx - 8, 17 + b, 16, 3, INK)
        for q in (-3, 0, 3):
            a.dot(cx + q, 22 + b, 1, 4, RAMPS["steel"][0])
        if parts >= 6:
            a.dot(cx - 5, 18 + b, 3, 1, lit)
            a.dot(cx + 3, 18 + b, 3, 1, lit)
    if parts >= 6:  # ядро
        g = 0.8 + 0.2 * math.sin(t)
        a.ball(cx, 36 + b, 4.6, 4.6, "ice", edge=False, bias=0.12 * g)
        a.dot(cx - 2, 33 + b, 2, 2, (255, 255, 255))
        for dx, dy in ((-9, 0), (8, 0), (-7, -6), (6, -6), (-7, 6), (6, 6)):
            a.dot(cx + dx, 36 + b + dy, 2, 1, tuple(int(c * g) for c in lit))
    return a


BOSSES = {
    "boss_hydra": (hydra, 8, (58, 24, 38)),
    "golem_stone": (lambda f, n: golem(f, n, "stone", (120, 220, 255), "crystal"), 6, (36, 20, 38)),
    "golem_rune": (lambda f, n: golem(f, n, "brick", (255, 210, 90), "rune"), 6, (36, 20, 38)),
    "golem_clay": (lambda f, n: golem(f, n, "clay", (255, 240, 150), "clay"), 6, (36, 20, 38)),
    "sand_worm_king": (worm, 8, (57, 25, 38)),
    "forest_lord": (stag, 6, (73, 40, 38)),
    "frost_lord": (lambda f, n: stag(f, n, "white", "frostleaf", "ice", (120, 220, 255)), 6, (73, 40, 38)),
    "fire_dragon": (dragon, 8, (84, 24, 38)),
    "stone_tyrant": (tyrant, 8, (85, 26, 38)),
    "headless_knight": (knight, 8, (34, 24, 38)),
    "lich_king": (lich, 8, (36, 20, 38)),
    "white_terror": (yeti, 6, (42, 24, 38)),
    "wood_doll": (doll, 6, (24, 18, 32)),
    "doll_queen": (lambda f, n: doll(f, n, True), 6, (32, 24, 38)),
    "rift_beast": (rift, 8, (50, 42, 38)),
    "yolka": (yolka, 6, (24, 20, 38)),
    "yolka_bare": (lambda f, n: yolka(f, n, star=False), 6, (24, 30, 38)),
    "yolka_dead": (lambda f, n: yolka(f, n, star=False, dead=True), 6, (24, 30, 38)),
    "magic_armor": (lambda f, n: magic_armor(f, n), 6, (38, 18, 34)),
    "armor_build": (lambda f, n: magic_armor(0, 6, parts=f, stand=True), 7, (38, 18, 34)),
}


def frames(key):
    fn, n, _ = BOSSES[key]
    return [fn(f, n).image() for f in range(n)]


def preview(path):
    cell = 230
    keys = list(BOSSES)
    cols = 5
    out = Image.new("RGB", (cols * cell, math.ceil(len(keys) / cols) * cell), (96, 128, 84))
    for i, k in enumerate(keys):
        im = frames(k)[1]
        z = 2
        im = im.resize((im.width * z, im.height * z), Image.NEAREST)
        out.paste(im, (i % cols * cell + (cell - im.width) // 2, i // cols * cell + cell - 8 - im.height), im)
    out.save(path)


def build():
    man = json.load(open(os.path.join(IMG, "sprites.json"), encoding="utf-8"))
    sheet = Image.open(os.path.join(IMG, "bosses.png")).convert("RGBA")
    base = min([v["y"] for k, v in man["bosses"].items() if v.get("made")] or [sheet.height])
    sheet = sheet.crop((0, 0, sheet.width, base))
    rows, y = [], base
    for k in BOSSES:
        fr = frames(k)
        w, h = fr[0].size
        man["bosses"][k] = {"y": y, "w": w, "h": h, "n": len(fr), "made": True}
        rows.append((y, fr))
        y += h
    out = Image.new("RGBA", (max(sheet.width, max(fr[0].width * len(fr) for _, fr in rows)), y))
    out.paste(sheet, (0, 0))
    for yy, fr in rows:
        for i, im in enumerate(fr):
            out.paste(im, (i * im.width, yy))
    out.save(os.path.join(IMG, "bosses.png"))
    # портреты
    faces = Image.open(os.path.join(IMG, "faces.png")).convert("RGBA")
    top = max(list(man["faces"].values()) + [v for k, v in man["mobFaces"].items()]) + 1
    for k, (_, _, (fx, fy, s)) in BOSSES.items():
        i = man["mobFaces"].get(k)
        if i is None:
            i = man["faces"].get(k)
        if i is None:
            i = top
            top += 1
        man["mobFaces"][k] = i
        need = (i // 16 + 1) * 38
        if need > faces.height:
            nf = Image.new("RGBA", (faces.width, need))
            nf.paste(faces, (0, 0))
            faces = nf
        im = frames(k)[0]
        cut = Image.new("RGBA", (38, 38), (20, 27, 27, 255))
        part = im.crop((fx - s // 2, fy - s // 2, fx - s // 2 + s, fy - s // 2 + s))
        cut.paste(part, ((38 - s) // 2, 38 - s), part)
        faces.paste(cut, ((i % 16) * 38, (i // 16) * 38))
    faces.save(os.path.join(IMG, "faces.png"))
    json.dump(man, open(os.path.join(IMG, "sprites.json"), "w", encoding="utf-8"), ensure_ascii=False, separators=(",", ":"))
    print("боссов нарисовано:", len(BOSSES), "лист", out.size)


if __name__ == "__main__":
    preview(sys.argv[1]) if len(sys.argv) > 1 else build()
