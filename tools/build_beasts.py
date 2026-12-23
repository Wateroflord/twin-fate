"""Обычные звери, нарисованные кодом поверх набора: волки, рогатый кролик, кабан, гиена, медведи, скорпион, Святой Зверь.
Ледяной огонёк и полярная сова перекрашены в свои цвета.

    python3 tools/build_beasts.py            — правит mobs.png, faces.png и sprites.json (повторный запуск безопасен)
    python3 tools/build_beasts.py /tmp/x.png — только лист для просмотра
"""
import json
import math
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_bosses as bb  # noqa: E402

IMG = bb.IMG
bb.RAMPS.update({
    "wolf": [(34, 38, 48), (58, 64, 78), (88, 96, 112), (126, 134, 148), (178, 184, 192)],
    "wolfb": [(92, 96, 108), (140, 144, 152), (184, 188, 192), (220, 222, 222), (246, 246, 242)],
    "snow": [(112, 132, 168), (160, 180, 210), (204, 218, 236), (234, 242, 250), (255, 255, 255)],
    "alpha": [(22, 24, 36), (42, 46, 64), (70, 76, 98), (108, 116, 138), (168, 176, 192)],
    "hare": [(82, 56, 44), (128, 92, 68), (172, 132, 98), (210, 174, 134), (240, 214, 180)],
    "hareb": [(150, 130, 116), (190, 172, 154), (222, 208, 190), (244, 234, 220), (255, 252, 244)],
    "boar": [(48, 28, 26), (80, 46, 36), (118, 72, 50), (156, 102, 68), (196, 142, 98)],
    "mane": [(26, 18, 22), (44, 32, 34), (66, 50, 48), (92, 74, 66), (126, 106, 92)],
    "hyena": [(84, 58, 40), (130, 94, 58), (178, 138, 84), (214, 178, 118), (242, 216, 164)],
    "bearb": [(52, 26, 22), (86, 44, 32), (126, 70, 46), (166, 102, 66), (204, 146, 102)],
    "polar": [(110, 126, 154), (158, 174, 196), (202, 212, 224), (232, 238, 242), (254, 254, 252)],
    "scorp": [(70, 30, 22), (118, 54, 30), (168, 88, 40), (212, 132, 58), (246, 184, 96)],
    "holy": [(140, 130, 168), (188, 180, 208), (226, 220, 236), (246, 242, 250), (255, 255, 255)],
})


class Scaled:
    """Те же формы, но в «единицах»: s пикселей в единице — для портретов крупнее."""

    def __init__(self, w, h, s=1.0, ox=0.0, oy=0.0):
        self.a = bb.Art(w, h)
        self.s, self.ox, self.oy = s, ox, oy

    def p(self, x, y):
        return self.ox + x * self.s, self.oy + y * self.s

    def ball(self, x, y, rx, ry, mat, **k):
        self.a.ball(*self.p(x, y), rx * self.s, ry * self.s, mat, **k)

    def tube(self, pts, r0, r1, mat, **k):
        self.a.tube([self.p(*q) for q in pts], r0 * self.s, r1 * self.s, mat, **k)

    def poly(self, pts, mat, tone=2, **k):
        self.a.poly([self.p(*q) for q in pts], mat, tone, **k)

    def dot(self, x, y, w, h, col):
        X, Y = self.p(x, y)
        self.a.dot(X, Y, max(1, round(w * self.s)), max(1, round(h * self.s)), col)


def legs(a, t, hips, y, ln, r, mat, far=False, paw=None):
    """Пара ног: t — фаза шага."""
    for k, x in enumerate(hips):
        sw = math.sin(t + (k + (1 if far else 0)) * math.pi) * 2.1
        up = max(0, math.cos(t + (k + (1 if far else 0)) * math.pi)) * 1.1
        a.tube([(x, y), (x + sw * .4 - .3, y + ln * .55), (x + sw, y + ln - up)], r, r * .72, mat, bias=-.22 if far else 0)
        if paw:
            a.dot(x + sw - .8, y + ln - up - .4, 2.2, 1.2, paw)


def wolf(a, t, fur="wolf", under="wolfb", eye=(255, 214, 90), scar=False, tail=1.0, spots=False, slope=0.0, ears=1.0):
    b = math.sin(2 * t) * .5
    legs(a, t, (9.5, 19.5), 19, 7.5, 1.7, fur, far=True)
    a.tube([(7, 16.5 + b), (3.4, 15 + b), (1.6, 18.5 + b + math.sin(t))], 1.6 * tail, 1.9 * tail, fur)
    a.ball(9.6, 17.4 + b + slope, 4.4, 4.0, fur)
    a.ball(14.5, 16.8 + b + slope * .4, 7.4, 4.0, fur, edge=False)
    a.ball(19, 16.4 + b, 4.6, 4.8, fur)
    a.ball(14.6, 19.4 + b, 6.4, 1.8, under, edge=False)
    if spots:
        for x, y in ((8, 16), (11, 18), (13, 15.4), (16.4, 17.4), (18.6, 14.8), (10.4, 14.8)):
            a.dot(x, y + b, 1.2, 1.2, bb.RAMPS["mane"][1])
    legs(a, t, (8, 18), 19.4, 7.4, 1.9, fur)
    # шея и голова
    a.tube([(19, 14.6 + b), (22, 11.8 + b)], 3.9, 3.2, fur)
    a.ball(20.6, 16.8 + b, 2.6, 3.2, under, edge=False)
    hx, hy = 23.6, 10 + b * 1.2
    a.poly([(hx - 3.4, hy - 1.6), (hx - 3.2, hy - 6.2 * ears), (hx - .6, hy - 2.8)], fur, 1)
    a.ball(hx, hy, 3.7, 3.3, fur)
    a.poly([(hx + .6, hy - 1.6), (hx + 6.4, hy + .4), (hx + 6.2, hy + 2.2), (hx + 1, hy + 3)], under, 2)
    a.poly([(hx - 1.2, hy - 2.2), (hx - .4, hy - 6.6 * ears), (hx + 1.6, hy - 2.4)], fur, 3)
    a.dot(hx + 5.6, hy + .2, 1.3, 1.2, bb.INK)
    a.dot(hx + 3, hy + 2.2, 1, 1, (250, 250, 240))
    a.dot(hx + .8, hy - 1.2, 1.5, 1.2, eye)
    a.dot(hx + 1.5, hy - 1.2, .8, 1.2, bb.INK)
    if scar:
        for i in range(4):
            a.dot(hx - .4 + i * .7, hy - 2.6 + i, .8, 1, (214, 96, 92))


def rabbit(a, t, *_):
    hop = max(0, math.sin(t)) * 3.4
    st = math.cos(t)
    y = -hop
    a.ball(8, 21 + y, 2.4, 2.4, "hareb")
    a.tube([(12, 22 + y), (10 - st * 1.4, 26 + y * .7), (15 - st * 2, 27 + y * .6)], 2.6, 1.5, "hare")
    a.ball(13.4, 20.4 + y, 6, 5.2, "hare")
    a.ball(14.6, 22.8 + y, 4.4, 2.6, "hareb", edge=False)
    a.tube([(18, 21 + y), (19 + st, 26.6 + y * .7)], 1.6, 1.2, "hare")
    hx, hy = 20, 14.6 + y
    a.tube([(hx - 2, hy - 2), (hx - 5, hy - 8), (hx - 7.4, hy - 10.6)], 1.7, 1.2, "hare", bias=-.12)
    a.tube([(hx - .6, hy - 2.4), (hx - 2.2, hy - 9), (hx - 3.6, hy - 12)], 1.8, 1.2, "hare")
    a.ball(hx, hy, 4.4, 4.0, "hare")
    a.ball(hx + 2.4, hy + 1.6, 2.4, 1.9, "hareb", edge=False)
    a.poly([(hx + .2, hy - 3.2), (hx + 5.6, hy - 9.8), (hx + 2.8, hy - 2.2)], "bone", 3)
    a.dot(hx + 1.2, hy - 1.2, 1.6, 1.8, (190, 40, 52))
    a.dot(hx + 1.8, hy - 1.2, .8, .9, (255, 220, 220))
    a.dot(hx + 4, hy + .8, 1.1, .9, (232, 130, 140))


def boar(a, t, *_):
    b = math.sin(2 * t) * .5
    legs(a, t, (9, 18.5), 21, 5.6, 1.8, "boar", far=True)
    a.tube([(5, 17 + b), (2.8, 15.4 + b), (3.4, 13.4 + b)], .8, .6, "boar")
    a.ball(10, 18 + b, 5.6, 5.2, "boar")
    a.ball(17, 16.6 + b, 7, 6.4, "boar")
    for i in range(7):  # щетина
        x = 8 + i * 2.1
        a.poly([(x - 1.2, 13.6 + b - i * .32), (x - 1.6, 9.8 + b - i * .32), (x + 1.4, 13 + b - i * .32)], "mane", 2)
    legs(a, t, (8, 17.5), 21, 5.8, 2.1, "boar", paw=bb.INK)
    hx, hy = 23, 18 + b
    a.poly([(hx - 3, hy - 3), (hx - 3.2, hy - 7), (hx + .4, hy - 3.6)], "boar", 1)
    a.ball(hx, hy, 4.2, 4.2, "boar")
    a.tube([(hx + 2, hy + 1), (hx + 5.6, hy + 1.8)], 2.7, 2.2, "boar")
    a.ball(hx + 6.4, hy + 1.8, 1.4, 2, "hareb", bias=-.15)
    a.dot(hx + 6.2, hy + 1, .8, .8, bb.INK)
    a.poly([(hx + 2.6, hy + 2.8), (hx + 6.4, hy - .6), (hx + 4.6, hy + 3.4)], "bone", 4)
    a.dot(hx + .8, hy - 1.8, 1.4, 1.2, (255, 96, 60))


def bear(a, t, fur="bearb", under="hyena", eye=(255, 220, 120)):
    b = math.sin(2 * t) * .5
    legs(a, t, (8.5, 20), 19.5, 7, 2.6, fur, far=True)
    a.ball(4.6, 14.4 + b, 1.7, 1.7, fur)
    a.ball(10, 15.8 + b, 7, 6.6, fur)
    a.ball(18, 14.6 + b, 7.2, 7, fur)
    a.ball(13.8, 15.4 + b, 9, 6.4, fur, edge=False)
    legs(a, t, (7.4, 19), 20, 6.8, 3, fur, paw=(236, 230, 214))
    hx, hy = 24, 11.4 + b
    a.ball(hx - 3, hy - 4, 1.9, 1.9, fur)
    a.ball(hx, hy, 4.8, 4.5, fur)
    a.ball(hx + .6, hy - 4.2, 1.8, 1.8, fur)
    a.ball(hx + 4, hy + 1.6, 2.7, 2.1, under)
    a.dot(hx + 5.6, hy + .2, 1.4, 1.2, bb.INK)
    a.dot(hx + 1.4, hy - 1.4, 1.3, 1.3, eye)
    a.dot(hx + 2, hy - 1.4, .8, 1.3, bb.INK)


def scorpion(a, t, *_):
    b = math.sin(2 * t) * .4
    for k in range(4):
        x = 9 + k * 3.2
        s = math.sin(t + k * 1.6) * 1.5
        a.tube([(x, 20 + b), (x - 1.6 + s, 24.4), (x - 2.4 + s, 27.4)], 1.1, .7, "scorp", bias=-.1)
    w = math.sin(t) * 1.4
    a.tube([(7, 19 + b), (2.6, 14), (4, 6.6 + w * .4), (11 + w, 4), (14.6 + w, 7.4)], 2.7, 1.8, "scorp", rings=3.4)
    a.ball(14.8 + w, 8, 2.5, 2.2, "scorp")
    a.poly([(15.4 + w, 8), (19.6 + w, 10.8), (15.8 + w, 10.4)], "black", 2)
    a.ball(12.6, 20 + b, 7.4, 3.8, "scorp")
    a.a.tube([a.p(6, 20 + b), a.p(19, 20 + b)], 3.1 * a.s, 3.0 * a.s, "scorp", rings=3 * a.s)
    a.ball(19.6, 19.6 + b, 3.8, 3.3, "scorp")
    for dy, m in ((-3.4, -.12), (3.2, 0)):
        c = math.sin(t + dy) * .7
        a.tube([(20.6, 19.6 + b + dy * .4), (24, 19.4 + b + dy), (25.6, 18 + b + dy)], 1.4, 1.4, "scorp", bias=m)
        a.poly([(24.4, 19.4 + b + dy), (28, 14.6 + b + dy - c), (30.6, 16.8 + b + dy - c), (27.8, 17.6 + b + dy), (30.8, 19.2 + b + dy + c), (27.4, 21 + b + dy)], "scorp", 3)
    a.dot(20.8, 17.4 + b, 1.1, 1.1, (120, 255, 160))
    a.dot(22.2, 18.4 + b, 1, 1, (120, 255, 160))


def bat(a, t, *_):
    f = math.sin(t)
    y = -math.cos(t) * 1.6
    for sx, m, tone in ((-1, -.1, 1), (1, .05, 2)):
        cx = 15.5 + sx * 2.4
        tip = (cx + sx * 12.4, 13 - f * 6 + y)
        el = (cx + sx * 6.4, 8.4 - f * 3 + y)
        a.poly([(cx, 13 + y), el, tip, (cx + sx * 9.6, 16.4 - f * 3 + y), (cx + sx * 7, 14.8 - f * 1.6 + y), (cx + sx * 4.6, 18.6 - f + y), (cx, 18 + y)], "bat", tone)
        a.tube([(cx, 13 + y), el, tip], .8, .5, "bat")
    a.ball(15.5, 15.4 + y, 4.2, 4.6, "bat")
    a.ball(15.8, 17 + y, 2.6, 2.6, "batb", edge=False)
    for sx in (-1, 1):
        a.poly([(15.5 + sx * 1.4, 11.6 + y), (15.5 + sx * 4.2, 6.6 + y), (15.5 + sx * 4.4, 12.6 + y)], "bat", 3 if sx > 0 else 2)
        a.dot(15.4 + sx * 1.9 - .6, 13.4 + y, 1.5, 1.4, (255, 80, 80))
    a.dot(14, 16.6 + y, .9, 1.7, (250, 248, 236))
    a.dot(16.6, 16.6 + y, .9, 1.7, (250, 248, 236))


def spider(a, t, mat="spider", mark=(224, 52, 60), eye=(255, 90, 80)):
    b = math.sin(2 * t) * .5
    for k in range(4):
        s = math.sin(t + k * 1.7) * 1.4
        for far in (True, False):
            x0 = 12.6 + k * 1.9
            dx = (-6.4 + k * 4.3)
            y0 = 18.4 + b
            top = (x0 + dx * .75, 10.4 + b + abs(dx) * .24 + (0 if far else 2.4))
            end = (x0 + dx * 1.5 + s * (1 if far else -1), 27 - (2.2 if far else 0))
            a.tube([(x0, y0), top, end], .95, .55, mat, bias=-.2 if far else .02)
    a.ball(9.6, 16.6 + b, 6.4, 5.6, mat)
    a.poly([(6.6, 14.6 + b), (9.6, 16.8 + b), (12.4, 14.4 + b), (10.4, 17.4 + b), (12.4, 20 + b), (9.6, 18.4 + b), (6.8, 20 + b), (8.6, 17.4 + b)], "red", 2, edge=False) if mark else None
    a.ball(18.6, 18.4 + b, 4.3, 3.8, mat)
    for x, y, r in ((20.4, 16.8, 1.5), (22, 18.4, 1.3), (18.4, 16, 1.1), (21, 19.8, .9)):
        a.dot(x, y + b, r, r, eye)
    a.tube([(21.6, 20.6 + b), (23.4, 22 + b), (22.6, 23.8 + b)], .8, .5, "bone")


def treant(a, t, *_):
    b = math.sin(2 * t) * .5
    s = math.sin(t)
    for x, k in ((12, 0), (18.6, 1)):
        up = max(0, math.sin(t + k * math.pi)) * 1.4
        a.tube([(x, 21), (x + (-1 if k == 0 else 1), 25 - up), (x + (-2.6 if k == 0 else 2.8), 27 - up)], 2.4, 1.5, "bark")
    a.tube([(20, 15 + b), (25, 14 + b - s), (28.4, 18 + b - s * 2)], 1.6, .8, "bark")
    a.tube([(10.6, 15 + b), (6, 13.6 + b + s), (3, 17.4 + b + s * 2)], 1.6, .8, "bark")
    for x, y in ((28.8, 18.4 + b - s * 2), (2.6, 18 + b + s * 2)):
        a.ball(x, y, 1.9, 1.7, "leaf")
    a.tube([(15.4, 23 + b), (15, 16 + b), (15.6, 9.6 + b)], 5, 4.4, "bark")
    a.ball(9.8, 7.4 + b, 4.6, 4, "leaf", bias=-.08)
    a.ball(21.2, 7 + b, 4.8, 4.2, "leaf", bias=-.08)
    a.ball(15.4, 4.8 + b, 6.4, 4.6, "leaf")
    a.ball(12.8, 8 + b, 3.4, 2.6, "leaf")
    a.ball(18.8, 8.2 + b, 3.2, 2.4, "leaf")
    for x in (14.2, 18.6):
        a.dot(x - 1, 12.8 + b, 2.6, 2.4, bb.INK)
        a.dot(x - .2, 13.4 + b, 1.2, 1.2, (255, 210, 80))
    a.poly([(13.4, 18 + b), (15, 17.2 + b), (16.8, 18.4 + b), (18.8, 17.2 + b), (19.6, 18.8 + b), (16.6, 20.2 + b)], "black", 0, edge=False)


def lizard(a, t, mat="stone", under="sand", eye=(255, 190, 60), crest="moss"):
    b = math.sin(2 * t) * .4
    w = math.sin(t) * 1.4
    legs(a, t, (11, 20), 21, 5.6, 1.5, mat, far=True)
    a.tube([(11, 20 + b), (6, 21.4 + b), (2.4, 18 + w), (4.4, 13.4 + w)], 3.4, .8, mat, rings=2.6)
    a.ball(14.6, 19.4 + b, 7.6, 4.2, mat, tex=np.where((np.floor(a.a.xx / (2 * a.s)) + np.floor(a.a.yy / (2 * a.s))) % 3 < 1, .1, 0))
    a.ball(15, 21.8 + b, 6, 1.9, under, edge=False)
    for i in range(5):
        x = 9.4 + i * 2.6
        a.poly([(x - 1.3, 16.6 + b), (x - .6, 13 + b), (x + 1.4, 16.4 + b)], crest, 2)
    legs(a, t, (10, 19.4), 21.4, 5.6, 1.8, mat, paw=(236, 230, 214))
    hx, hy = 23.4, 16.4 + b
    a.ball(hx, hy, 3.9, 3.4, mat)
    a.poly([(hx, hy - 2.4), (hx + 6, hy - .4), (hx + 6.2, hy + 1.4), (hx + .6, hy + 1.6)], mat, 3)
    a.poly([(hx, hy + 1.6), (hx + 5.8, hy + 1.8), (hx + 4.6, hy + 3.4), (hx, hy + 3.4)], under, 2)
    a.dot(hx + 4.4, hy + 1.2, .9, 1.1, (250, 250, 240))
    a.dot(hx + 2.4, hy + 1.2, .9, 1.1, (250, 250, 240))
    a.dot(hx + .6, hy - 1.6, 1.8, 1.4, eye)
    a.dot(hx + 1.2, hy - 1.6, .7, 1.4, bb.INK)


def raptor(a, t, mat="hyena", stripe="red"):
    b = math.sin(2 * t) * .6
    w = math.sin(t) * 1.2
    a.tube([(12, 16.4 + b), (6, 15 + b), (1.6, 12 + w)], 3.2, .7, mat, rings=3)
    sw = math.sin(t) * 2.4
    a.tube([(14.6, 19 + b), (16.6 - sw * .5, 22.6), (14 - sw, 25), (16 - sw, 27.4)], 2.2, 1, mat, bias=-.2)
    a.ball(14.6, 16.4 + b, 6.2, 4.8, mat, rot=-.3)
    a.ball(16.4, 18.4 + b, 4, 2.8, "hareb", edge=False, bias=-.06)
    a.tube([(13, 19 + b), (15.4 + sw * .5, 22.6), (12.4 + sw, 25), (14.6 + sw, 27.4)], 2.7, 1.2, mat)
    for x in (9.4, 12, 14.8):
        a.dot(x, 12.8 + b, 1.1, 2.6, bb.RAMPS[stripe][1])
    a.tube([(18.4, 14.4 + b), (20.6, 10.6 + b)], 3, 2.4, mat)
    a.tube([(18.6, 17.4 + b), (21.4, 18.6 + b), (22.2, 17 + b)], .8, .6, mat)
    hx, hy = 21.6, 8.6 + b
    a.poly([(hx - .6, hy - 2.4), (hx - 1.4, hy - 6.6), (hx + 1.8, hy - 2.8)], "bone", 3)
    j = 1 + max(0, math.sin(t + 1)) * 1.4
    a.poly([(hx - 1, hy + 1.4), (hx + 6, hy + 1.4 + j), (hx + 5.4, hy + 3 + j), (hx - 1, hy + 3.4)], mat, 1)
    a.ball(hx, hy, 3.5, 3.1, mat)
    a.poly([(hx, hy - 2.6), (hx + 6, hy - 1.2), (hx + 7, hy + .8), (hx + .6, hy + 1.6)], mat, 3)
    for k in range(3):
        a.dot(hx + 2 + k * 1.7, hy + 1.2, .9, 1.1, (250, 250, 240))
    a.dot(hx + .6, hy - 1.4, 1.5, 1.4, (255, 90, 60))
    a.dot(hx + 1.2, hy - 1.4, .7, 1.4, bb.INK)


def snake(a, t, *_):
    w = math.sin(t)
    a.tube([(2.6, 25.6), (6, 23.6 + w * .5), (10, 26), (15, 24.6), (20.4, 26), (22.4, 22.6)], 1, 2.7, "snake", rings=3)
    a.tube([(22.4, 23), (19, 19.4), (14.6, 20.6), (13.6, 15.6), (17.6, 11.4 + w * .6), (20.8, 9.6 + w)], 2.9, 2.5, "snake", rings=3, belly="hareb")
    hx, hy = 21.6, 8.8 + w
    a.ball(hx, hy, 3.8, 3.1, "snake")
    a.poly([(hx, hy - 2.4), (hx + 5.2, hy - .4), (hx + 5, hy + 1.6), (hx, hy + 2)], "snake", 3)
    a.dot(hx + 3.4, hy + 1.4, .9, 1.7, (250, 250, 240))
    a.dot(hx + 5, hy + 1.4, 2.4, .8, (226, 60, 70))
    a.dot(hx + 1, hy - 1.6, 1.6, 1.4, (255, 226, 90))
    a.dot(hx + 1.6, hy - 1.6, .6, 1.4, bb.INK)


def drake(a, t, *_):
    b = math.sin(2 * t) * .5
    f = math.sin(t) * 3
    a.tube([(10, 20 + b), (5, 22 + b), (2, 18.4 + b)], 2.8, .7, "red", rings=2.6)
    a.poly([(15, 14 + b), (18, 6 - f), (26.6, 3.6 - f), (24.4, 9 - f * .6), (20.8, 13.4 + b)], "red", 1)
    legs(a, t, (11, 17.6), 21.4, 5.4, 1.6, "red", far=True)
    a.ball(13.4, 19 + b, 6, 4.9, "red")
    a.ball(15, 20.8 + b, 4.2, 3.2, "gold", edge=False)
    legs(a, t, (10, 16.6), 21.8, 5.2, 1.9, "red", paw=(244, 238, 220))
    a.poly([(12, 14.6 + b), (8.6, 6.6 - f), (.6, 5.4 - f), (3.4, 10.6 - f * .6), (6.8, 13.8 + b)], "red", 2)
    a.tube([(12, 14.6 + b), (8.6, 6.8 - f), (1, 5.6 - f)], .8, .5, "red")
    a.tube([(17.4, 17 + b), (20.6, 13.4 + b)], 3.2, 2.5, "red", belly="gold")
    hx, hy = 22, 11 + b
    a.poly([(hx - 1, hy - 2), (hx - 4.6, hy - 5.4), (hx + .8, hy - 3)], "bone", 3)
    a.ball(hx, hy, 3.9, 3.5, "red")
    a.poly([(hx, hy - 1.8), (hx + 5.6, hy - .4), (hx + 5.8, hy + 1.8), (hx, hy + 2.6)], "red", 3)
    a.dot(hx + 3, hy + 2, .9, 1.2, (250, 250, 240))
    a.dot(hx + 4.8, hy - .2, .8, .8, bb.INK)
    a.dot(hx + .6, hy - 1.6, 1.8, 1.8, (255, 240, 120))
    a.dot(hx + 1.4, hy - 1.6, .8, 1.8, bb.INK)


bb.RAMPS.update({
    "bat": [(38, 28, 58), (64, 48, 92), (96, 74, 130), (134, 108, 168), (180, 158, 206)],
    "batb": [(94, 74, 104), (132, 108, 140), (172, 148, 174), (206, 188, 206), (236, 226, 236)],
    "spider": [(20, 20, 30), (38, 38, 54), (60, 60, 80), (90, 92, 112), (136, 138, 156)],
    "yspider": [(88, 56, 20), (146, 100, 28), (204, 152, 44), (240, 200, 84), (255, 236, 160)],
    "snake": [(28, 62, 44), (46, 100, 58), (76, 142, 70), (126, 184, 90), (190, 220, 134)],
    "rock": [(52, 50, 62), (84, 82, 96), (120, 118, 132), (160, 160, 170), (206, 208, 212)],
})

# ключ: (рисовалка, масштаб портрета, центр портрета в единицах)
BEASTS = {
    "wolf": (wolf, 2.5, (24.4, 9.6)),
    "snow_wolf": (lambda a, t: wolf(a, t, "snow", "snow", eye=(120, 200, 255)), 2.5, (24.4, 9.6)),
    "pack_leader": (lambda a, t: wolf(a, t, "alpha", "wolf", eye=(255, 90, 70), scar=True, tail=1.25), 2.6, (24.2, 9.6)),
    "hyena": (lambda a, t: wolf(a, t, "hyena", "hyena", eye=(255, 236, 140), tail=.7, spots=True, slope=1.6, ears=.86), 2.5, (24.4, 9.8)),
    "holy_beast": (lambda a, t: wolf(a, t, "holy", "holy", eye=(120, 170, 255), tail=1.5, ears=1.05), 2.5, (24.4, 9.6)),
    "rabbit": (rabbit, 2.3, (20.4, 11.4)),
    "boar": (boar, 2.3, (23.6, 17)),
    "bear": (bear, 2.4, (24.6, 11)),
    "frost_bear": (lambda a, t: bear(a, t, "polar", "polar", eye=(140, 210, 255)), 2.4, (24.6, 11)),
    "scorpion": (scorpion, 1.2, (16.5, 16)),
    "bat": (bat, 1.5, (15.5, 14)),
    "spider": (spider, 1.8, (17.4, 18)),
    "spider2": (lambda a, t: spider(a, t, "yspider", eye=(60, 30, 30)), 1.8, (17.4, 18)),
    "treant": (treant, 1.7, (16, 12)),
    "lizard2": (lambda a, t: lizard(a, t, "rock", "hareb"), 2.4, (23.4, 16)),
    "trex": (raptor, 2.3, (21.6, 9.4)),
    "snake": (snake, 2.1, (20, 11.4)),
    "dragonling": (drake, 2.0, (21, 11)),
}
# рост на карте и в бою (1 — почти вся клетка 32×32)
SIZE = {"wolf": .86, "snow_wolf": .86, "hyena": .84, "holy_beast": .92, "rabbit": .80, "boar": .92, "scorpion": .96, "spider": .92, "spider2": .96, "treant": 1.0}


def frame(key, i):
    """Кадр i (0..3) шага, смотрит вправо."""
    s = SIZE.get(key, 1.0)
    a = Scaled(32, 32, s, 16 - 15.5 * s, 30 - 27 * s)
    BEASTS[key][0](a, i / 4 * math.tau)
    return a.a.image()


def portrait(key):
    fn, s, (cx, cy) = BEASTS[key]
    a = Scaled(38, 38, s, 19 - cx * s, 20 - cy * s)
    fn(a, 0.0)
    out = Image.new("RGBA", (38, 38), (20, 27, 27, 255))
    im = a.a.image()
    out.paste(im, (0, 0), im)
    return out


def tint(im, ramp, skip_dark=60):
    """Перекрасить по яркости в свою палитру."""
    px = np.array(im)
    lum = px[..., :3].astype(float) @ np.array([.3, .59, .11])
    m = (px[..., 3] > 0) & (lum > skip_dark)
    if not m.any():
        return im
    lo, hi = lum[m].min(), lum[m].max()
    idx = np.clip(((lum - lo) / max(1, hi - lo) * len(ramp)).astype(int), 0, len(ramp) - 1)
    px[m, :3] = np.array(ramp)[idx][m]
    return Image.fromarray(px)


ICE = [(58, 110, 196), (92, 168, 236), (156, 218, 250), (226, 248, 255)]
OWL = [(112, 126, 156), (176, 190, 212), (222, 230, 242), (255, 255, 255)]


def preview(path):
    ks = list(BEASTS)
    out = Image.new("RGB", (len(ks) * 200, 420), (104, 140, 92))
    for k, key in enumerate(ks):
        for i, (x, y) in enumerate(((0, 0), (96, 0), (0, 96), (96, 96))):
            im = frame(key, i).resize((96, 96), Image.NEAREST)
            out.paste(im, (k * 200 + x, y), im)
        out.paste(portrait(key).resize((190, 190), Image.NEAREST), (k * 200 + 2, 210))
    out.save(path)


def build():
    path = os.path.join(IMG, "sprites.json")
    man = json.load(open(path, encoding="utf-8"))
    mobs = Image.open(os.path.join(IMG, "mobs.png")).convert("RGBA")
    faces = Image.open(os.path.join(IMG, "faces.png")).convert("RGBA")
    for key in BEASTS:
        r = man["mobs"].get(key)
        if r is None:
            r = mobs.height // 32
            man["mobs"][key] = r
            big = Image.new("RGBA", (mobs.width, (r + 1) * 32))
            big.paste(mobs, (0, 0))
            mobs = big
        for i in range(4):
            right = frame(key, i)
            left = right.transpose(Image.FLIP_LEFT_RIGHT)
            # вниз и вправо — вправо, влево и вверх — влево
            for d, im in ((0, right), (1, left), (2, right), (3, left)):
                mobs.paste(im, ((d * 4 + i) * 32, r * 32))
        n = man["mobFaces"].get(key)
        if n is None:
            n = max(list(man["faces"].values()) + list(man["mobFaces"].values())) + 1
            man["mobFaces"][key] = n
            need = (n // 16 + 1) * 38
            if need > faces.height:
                big = Image.new("RGBA", (faces.width, need))
                big.paste(faces, (0, 0))
                faces = big
        faces.paste(portrait(key), ((n % 16) * 38, (n // 16) * 38))
    for key, ramp in (("ice_wisp", ICE), ("snow_owl", OWL)):
        r = man["mobs"][key]
        row = mobs.crop((0, r * 32, mobs.width, r * 32 + 32))
        mobs.paste(tint(row, ramp), (0, r * 32))
        n = man["mobFaces"][key]
        box = ((n % 16) * 38, (n // 16) * 38, (n % 16) * 38 + 38, (n // 16) * 38 + 38)
        faces.paste(tint(faces.crop(box), ramp), box[:2])
    mobs.save(os.path.join(IMG, "mobs.png"))
    faces.save(os.path.join(IMG, "faces.png"))
    json.dump(man, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("зверей:", len(BEASTS))


if __name__ == "__main__":
    preview(sys.argv[1]) if len(sys.argv) > 1 else build()
