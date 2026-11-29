"""Рисует заглушки графики для Mushoku: Twin Fate.

Запуск: python3 tools/gen_assets.py
Пишет:
  assets/images/tiles.png   — тайлы 16x16 в один ряд по 16 штук
  assets/images/chars.png   — персонажи: строка = персонаж, 12 кадров 16x16
                              (вниз x3, влево x3, вправо x3, вверх x3)
  assets/images/mobs.png    — монстры: строка = монстр, 2 кадра 16x16 (смотрят влево)
  assets/images/decor.png   — большие объекты (дерево на холме и т.п.)
  assets/images/sprites.json — какой тайл/персонаж/монстр где лежит (игра читает его сама)
  assets/icon/icon.png      — иконка приложения

Свои спрайты можно положить поверх этих файлов в том же формате — игра подхватит.
"""
import json
import math
import os
import random

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IMG = os.path.join(ROOT, "assets", "images")
T = 16


def hx(c):
    c = c.lstrip("#")
    return tuple(int(c[i:i + 2], 16) for i in (0, 2, 4)) + (255,)


def new(w=T, h=T, color=None):
    return Image.new("RGBA", (w, h), hx(color) if color else (0, 0, 0, 0))


def px(im, x, y, c):
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), hx(c) if isinstance(c, str) else c)


def rect(im, x, y, w, h, c):
    for yy in range(y, y + h):
        for xx in range(x, x + w):
            px(im, xx, yy, c)


def noise(im, colors, density, seed, x0=0, y0=0, w=None, h=None):
    rnd = random.Random(seed)
    w = w or im.width
    h = h or im.height
    for yy in range(y0, y0 + h):
        for xx in range(x0, x0 + w):
            if rnd.random() < density:
                px(im, xx, yy, rnd.choice(colors))


def disc(im, cx, cy, r, c):
    for yy in range(int(cy - r - 1), int(cy + r + 2)):
        for xx in range(int(cx - r - 1), int(cx + r + 2)):
            if (xx + 0.5 - cx) ** 2 + (yy + 0.5 - cy) ** 2 <= r * r:
                px(im, xx, yy, c)


def outline(im, color="#15141c"):
    src = im.copy()
    w, h = im.size
    for y in range(h):
        for x in range(w):
            if src.getpixel((x, y))[3] != 0:
                continue
            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                xx, yy = x + dx, y + dy
                if 0 <= xx < w and 0 <= yy < h and src.getpixel((xx, yy))[3] != 0:
                    px(im, x, y, color)
                    break
    return im


# ------------------------------------------------------------------ тайлы

GRASS = ["#5c9e3c", "#549636", "#67ab45"]


def t_grass(seed=1, dark=False):
    base = "#4f8f34" if dark else "#5c9e3c"
    im = new(color=base)
    cols = ["#447d2c", "#3f752a", "#5a9a3a"] if dark else ["#549636", "#67ab45", "#4f8f34"]
    noise(im, cols, 0.35, seed)
    rnd = random.Random(seed + 7)
    for _ in range(4):
        x, y = rnd.randrange(16), rnd.randrange(2, 16)
        px(im, x, y, "#7cc256" if not dark else "#5f9a40")
        px(im, x, y - 1, "#7cc256" if not dark else "#5f9a40")
    return im


def t_flowers():
    im = t_grass(3)
    rnd = random.Random(11)
    for _ in range(5):
        x, y = rnd.randrange(1, 15), rnd.randrange(1, 15)
        c = rnd.choice(["#f2e14c", "#f06a8a", "#ffffff", "#9b7cf0"])
        px(im, x, y, c)
        px(im, x + 1, y, c)
        px(im, x, y + 1, c)
        px(im, x + 1, y + 1, "#f7b733")
    return im


def t_path():
    im = new(color="#b48c5c")
    noise(im, ["#a57e50", "#c09a68", "#9c7448"], 0.4, 21)
    rnd = random.Random(22)
    for _ in range(3):
        x, y = rnd.randrange(1, 14), rnd.randrange(1, 14)
        rect(im, x, y, 2, 1, "#8a6a44")
    return im


def t_cobble():
    im = new(color="#8c8c94")
    for y in range(0, 16, 4):
        off = 0 if (y // 4) % 2 == 0 else 2
        for x in range(-off, 16, 4):
            rect(im, x + 1, y + 1, 3, 3, "#a2a2aa")
            px(im, x + 1, y + 1, "#b8b8c0")
    noise(im, ["#7a7a82"], 0.08, 31)
    return im


def t_water():
    im = new(color="#3a74c4")
    noise(im, ["#356cb8", "#4280cf"], 0.3, 41)
    for y in (3, 9, 14):
        for x in range(16):
            if (x + y) % 7 < 3:
                px(im, x, y, "#6fa6ea")
    return im


def t_bridge():
    im = t_water()
    rect(im, 0, 2, 16, 12, "#9a6a3a")
    for x in range(0, 16, 4):
        rect(im, x, 2, 1, 12, "#7a5028")
    rect(im, 0, 2, 16, 1, "#6a4420")
    rect(im, 0, 13, 16, 1, "#6a4420")
    return im


def t_tree(dark=False):
    im = t_grass(5, dark)
    trunk = "#6b4a2a"
    rect(im, 7, 11, 3, 5, trunk)
    px(im, 7, 15, "#55391f")
    c1, c2, c3 = ("#2c6628", "#3b8233", "#1f4d1d") if not dark else ("#22501f", "#2e6a28", "#163a15")
    disc(im, 8, 7, 6.5, c3)
    disc(im, 8, 6.5, 5.8, c1)
    disc(im, 6.5, 5, 3, c2)
    disc(im, 10, 7.5, 2.2, c2)
    px(im, 6, 4, "#5aa64a")
    return im


def t_bush():
    im = t_grass(6)
    disc(im, 8, 9, 5.5, "#2c6628")
    disc(im, 7, 8, 3.5, "#3b8233")
    px(im, 6, 7, "#5aa64a")
    px(im, 10, 10, "#c8384a")
    px(im, 5, 11, "#c8384a")
    return im


def t_rock():
    im = t_grass(7)
    disc(im, 8, 9, 5.5, "#6c6c74")
    disc(im, 7, 8, 4, "#8a8a92")
    px(im, 6, 6, "#a8a8b0")
    px(im, 7, 6, "#a8a8b0")
    return im


def t_fence():
    im = t_grass(8)
    rect(im, 0, 6, 16, 2, "#a07444")
    rect(im, 0, 11, 16, 2, "#a07444")
    for x in (2, 13):
        rect(im, x, 3, 2, 12, "#8a6236")
        px(im, x, 3, "#b88a56")
    return im


def t_wheat():
    im = new(color="#a88a3c")
    for x in range(0, 16, 2):
        for y in range(0, 16, 4):
            off = (x * 3) % 4
            rect(im, x, y + off, 1, 3, "#e0c25a")
            px(im, x, y + off, "#f2d878")
    return im


def t_roof(base, light, dark):
    im = new(color=base)
    for y in range(0, 16, 4):
        rect(im, 0, y + 3, 16, 1, dark)
        off = 0 if (y // 4) % 2 == 0 else 4
        for x in range(off, 16, 8):
            rect(im, x, y, 1, 3, dark)
        rect(im, 0, y, 16, 1, light)
    return im


def t_wall():
    im = new(color="#c8a878")
    for y in range(0, 16, 4):
        rect(im, 0, y, 16, 1, "#a8885a")
    rect(im, 0, 0, 1, 16, "#8a6a40")
    rect(im, 15, 0, 1, 16, "#8a6a40")
    noise(im, ["#bf9e6e"], 0.08, 61)
    return im


def t_window():
    im = t_wall()
    rect(im, 4, 3, 8, 8, "#5a4028")
    rect(im, 5, 4, 6, 6, "#9cd0f0")
    rect(im, 7, 4, 1, 6, "#5a4028")
    rect(im, 5, 6, 6, 1, "#5a4028")
    px(im, 5, 4, "#dff2ff")
    return im


def t_door():
    im = t_wall()
    rect(im, 3, 2, 10, 14, "#5a3a1e")
    rect(im, 4, 3, 8, 13, "#7a5028")
    for x in (6, 9):
        rect(im, x, 3, 1, 13, "#6a4420")
    px(im, 10, 9, "#e8c050")
    return im


def t_stonewall():
    im = new(color="#6e6e78")
    for y in range(0, 16, 4):
        off = 0 if (y // 4) % 2 == 0 else 4
        rect(im, 0, y, 16, 1, "#52525a")
        for x in range(off, 16, 8):
            rect(im, x, y, 1, 4, "#52525a")
    noise(im, ["#7c7c86", "#64646e"], 0.15, 71)
    return im


def t_gate():
    im = t_cobble()
    rect(im, 0, 0, 3, 16, "#52525a")
    rect(im, 13, 0, 3, 16, "#52525a")
    rect(im, 0, 0, 16, 2, "#52525a")
    return im


def t_inwall():
    im = new(color="#8a6a48")
    rect(im, 0, 0, 16, 10, "#e2d2b0")
    noise(im, ["#d8c6a2"], 0.1, 81, 0, 0, 16, 10)
    rect(im, 0, 10, 16, 1, "#5a4028")
    rect(im, 0, 11, 16, 5, "#9a7a52")
    for x in range(0, 16, 4):
        rect(im, x, 11, 1, 5, "#7a5a36")
    return im


def t_floor():
    im = new(color="#b07c4a")
    for y in range(0, 16, 4):
        rect(im, 0, y, 16, 1, "#8e5e34")
        off = 0 if (y // 4) % 2 == 0 else 8
        rect(im, off, y, 1, 4, "#8e5e34")
    noise(im, ["#bc8854"], 0.1, 91)
    return im


def t_stonefloor():
    im = new(color="#9a9aa2")
    for y in range(0, 16, 8):
        rect(im, 0, y, 16, 1, "#7e7e86")
        rect(im, 0 if y == 0 else 8, y, 1, 8, "#7e7e86")
    noise(im, ["#a6a6ae"], 0.1, 101)
    return im


def t_rug():
    im = t_floor()
    rect(im, 0, 1, 16, 14, "#8a2a2a")
    rect(im, 0, 3, 16, 10, "#a83a34")
    for x in range(1, 16, 4):
        px(im, x, 7, "#e0b050")
        px(im, x + 1, 8, "#e0b050")
    return im


def t_bed():
    im = t_floor()
    rect(im, 2, 1, 12, 14, "#6a4420")
    rect(im, 3, 2, 10, 4, "#f2f2f2")
    rect(im, 3, 6, 10, 8, "#3a6aa8")
    rect(im, 3, 6, 10, 1, "#5a8ac8")
    return im


def t_shelf():
    im = t_inwall()
    rect(im, 1, 0, 14, 16, "#6a4420")
    rnd = random.Random(111)
    for y in (1, 6, 11):
        rect(im, 2, y, 12, 4, "#3a2412")
        x = 2
        while x < 14:
            w = rnd.choice([1, 2])
            rect(im, x, y + rnd.choice([0, 1]), w, 4 - rnd.choice([0, 1]),
                 rnd.choice(["#a83a34", "#3a6aa8", "#3a8a4a", "#c8a040", "#7a4aa8"]))
            x += w + 1
    return im


def t_chest():
    im = t_floor()
    rect(im, 2, 5, 12, 9, "#7a4a1e")
    rect(im, 2, 5, 12, 3, "#9a6a34")
    rect(im, 2, 8, 12, 1, "#e0b050")
    rect(im, 7, 7, 2, 3, "#e0b050")
    return im


def t_table():
    im = t_floor()
    rect(im, 1, 3, 14, 8, "#7a4a22")
    rect(im, 1, 3, 14, 2, "#9a6a3a")
    rect(im, 2, 11, 2, 4, "#5a3416")
    rect(im, 12, 11, 2, 4, "#5a3416")
    return im


def t_chair():
    im = t_floor()
    rect(im, 4, 2, 8, 3, "#7a4a22")
    rect(im, 4, 7, 8, 4, "#9a6a3a")
    rect(im, 4, 11, 2, 3, "#5a3416")
    rect(im, 10, 11, 2, 3, "#5a3416")
    return im


def t_counter():
    im = t_floor()
    rect(im, 0, 2, 16, 12, "#6a3a1a")
    rect(im, 0, 2, 16, 3, "#a06a3a")
    return im


def t_board():
    im = t_inwall()
    rect(im, 1, 1, 14, 11, "#7a4a22")
    rect(im, 2, 2, 12, 9, "#c8a46a")
    for (x, y) in ((3, 3), (8, 3), (4, 7), (9, 7)):
        rect(im, x, y, 4, 3, "#f2ead6")
        px(im, x + 1, y, "#c83a3a")
    return im


def t_well():
    im = t_grass(9)
    disc(im, 8, 9, 6, "#6e6e78")
    disc(im, 8, 9, 4, "#2a4a7a")
    rect(im, 2, 2, 1, 8, "#6a4420")
    rect(im, 13, 2, 1, 8, "#6a4420")
    rect(im, 2, 2, 12, 1, "#8a5a2a")
    return im


def t_sign():
    im = t_grass(10)
    rect(im, 7, 8, 2, 8, "#6a4420")
    rect(im, 2, 3, 12, 6, "#a07444")
    rect(im, 3, 4, 10, 1, "#6a4420")
    rect(im, 3, 6, 7, 1, "#6a4420")
    return im


def t_dummy():
    im = t_grass(12)
    rect(im, 7, 4, 2, 12, "#6a4420")
    rect(im, 3, 6, 10, 2, "#6a4420")
    disc(im, 8, 4, 3, "#d8c070")
    rect(im, 6, 8, 4, 5, "#d8c070")
    return im


def t_plant():
    im = t_floor()
    rect(im, 5, 10, 6, 5, "#a8502a")
    disc(im, 8, 7, 4, "#3b8233")
    px(im, 7, 5, "#5aa64a")
    return im


def t_sand():
    im = new(color="#d8c48a")
    noise(im, ["#cbb57a", "#e4d29c"], 0.35, 131)
    return im


def t_fireplace():
    im = t_inwall()
    rect(im, 1, 2, 14, 14, "#6e6e78")
    rect(im, 4, 7, 8, 9, "#1a1418")
    disc(im, 8, 13, 3, "#e8702a")
    disc(im, 8, 13, 1.6, "#f8d050")
    return im


def t_exit():
    im = t_floor()
    rect(im, 2, 6, 12, 8, "#4a6a3a")
    rect(im, 3, 7, 10, 6, "#6a8a4a")
    return im


def t_market():
    im = t_cobble()
    rect(im, 1, 0, 14, 6, "#c83a3a")
    for x in range(1, 15, 4):
        rect(im, x, 0, 2, 6, "#f2ead6")
    rect(im, 2, 6, 12, 8, "#7a4a22")
    rect(im, 3, 7, 3, 2, "#e8702a")
    rect(im, 8, 7, 3, 2, "#5aa64a")
    return im


def t_crate():
    im = t_cobble()
    rect(im, 2, 3, 12, 12, "#9a6a34")
    rect(im, 2, 3, 12, 1, "#b88a50")
    rect(im, 2, 8, 12, 1, "#6a4420")
    rect(im, 7, 3, 1, 12, "#6a4420")
    return im


def t_void():
    return new(color="#0b0a10")


def t_bigtree_base():
    return t_grass(13)


def t_forest_floor():
    im = new(color="#3f6e2c")
    noise(im, ["#355f25", "#4a7c34", "#2f5521"], 0.4, 141)
    rnd = random.Random(142)
    for _ in range(3):
        px(im, rnd.randrange(16), rnd.randrange(16), "#7a5a34")
    return im


def t_cave():
    im = new(color="#3a3640")
    noise(im, ["#34303a", "#46424c"], 0.3, 151)
    return im


def t_carpet_blue():
    im = t_stonefloor()
    rect(im, 1, 0, 14, 16, "#2a3a7a")
    rect(im, 2, 0, 1, 16, "#d8b050")
    rect(im, 13, 0, 1, 16, "#d8b050")
    return im


# (символ, функция, твёрдый ли тайл, описание)
TILES = [
    (" ", t_void, True, "пустота"),
    (".", lambda: t_grass(1), False, "трава"),
    (",", lambda: t_grass(2, True), False, "тёмная трава"),
    ('"', t_flowers, False, "цветы"),
    (":", t_path, False, "тропа"),
    ("=", t_cobble, False, "мостовая"),
    ("~", t_water, True, "вода"),
    ("B", t_bridge, False, "мост"),
    ("T", t_tree, True, "дерево"),
    ("Y", lambda: t_tree(True), True, "тёмное дерево"),
    ("t", t_bush, True, "куст"),
    ("o", t_rock, True, "камень"),
    ("f", t_fence, True, "забор"),
    ("w", t_wheat, False, "пшеница"),
    ("R", lambda: t_roof("#a83a34", "#c85a4a", "#7a2420"), True, "крыша красная"),
    ("Q", lambda: t_roof("#3a5aa8", "#5a7ac8", "#24387a"), True, "крыша синяя"),
    ("H", t_wall, True, "стена дома"),
    ("W", t_window, True, "окно"),
    ("D", t_door, False, "дверь"),
    ("S", t_stonewall, True, "каменная стена"),
    ("g", t_gate, False, "ворота"),
    ("#", t_inwall, True, "стена внутри"),
    ("-", t_floor, False, "деревянный пол"),
    ("+", t_stonefloor, False, "каменный пол"),
    ("m", t_rug, False, "ковёр"),
    ("b", t_bed, True, "кровать"),
    ("k", t_shelf, True, "книжная полка"),
    ("c", t_chest, True, "сундук"),
    ("x", t_table, True, "стол"),
    ("h", t_chair, False, "стул"),
    ("n", t_counter, True, "стойка"),
    ("q", t_board, True, "доска заданий"),
    ("u", t_well, True, "колодец"),
    ("y", t_sign, True, "табличка"),
    ("d", t_dummy, True, "манекен"),
    ("p", t_plant, True, "растение в горшке"),
    ("L", t_bigtree_base, True, "большое дерево"),
    ("_", t_sand, False, "песок"),
    ("F", t_fireplace, True, "камин"),
    ("E", t_exit, False, "выход"),
    ("M", t_market, True, "прилавок"),
    ("C", t_crate, True, "ящик"),
    ("G", t_forest_floor, False, "лесная подстилка"),
    ("v", t_cave, False, "камень пещеры"),
    ("K", t_carpet_blue, False, "синий ковёр"),
    ("O", t_stonefloor, True, "основание фонтана"),
]


# ------------------------------------------------------------------ персонажи

def body(style):
    """Возвращает маску 16x16 с буквами: H волосы, S кожа, E глаза, C одежда, A акцент, P штаны, O обувь, X шляпа."""
    return style


def char_frames(p):
    """p — параметры персонажа. Возвращает 12 картинок 16x16."""
    frames = []
    for facing in ("down", "left", "right", "up"):
        for step in (0, 1, 2):
            frames.append(draw_char(p, facing, step))
    return frames


def draw_char(p, facing, step):
    im = new()
    hair, skin, cloth, pants, boots = p["hair"], p["skin"], p["cloth"], p["pants"], p["boots"]
    accent = p.get("accent", cloth)
    style = p.get("style", "shirt")
    hs = p.get("hairstyle", "short")
    small = p.get("small", False)  # ребёнок — на 2 пикселя ниже ростом
    oy = 1 if small else 0
    mirror = facing == "right"
    f = "left" if facing == "right" else facing

    def P(x, y, c):
        if mirror:
            x = 15 - x
        px(im, x, y + oy, c)

    def R(x, y, w, h, c):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                P(xx, yy, c)

    # --- ноги
    leg_y = 13 - (1 if small else 0)
    legs = [(5, 7), (8, 10)]
    lift = {0: (0, 0), 1: (0, 1), 2: (1, 0)}[step]
    if style not in ("robe", "dress"):
        for i, (a, b) in enumerate(legs):
            up = lift[i]
            R(a, leg_y, b - a + 1, 2 - up, pants)
            R(a, leg_y + 2 - up, b - a + 1, 1, boots)
    else:
        R(4, leg_y - 1, 8, 2, cloth)
        R(3, leg_y + 1, 10, 1, accent if style == "dress" else cloth)
        for i, (a, b) in enumerate(legs):
            if lift[i] == 0:
                R(a, leg_y + 2, b - a + 1, 1, boots)
    # --- тело
    R(4, 9, 8, 4, cloth)
    if style == "armor":
        R(3, 9, 10, 2, "#9aa0ac")
        R(4, 11, 8, 1, "#6a707c")
    if style == "maid":
        R(6, 9, 4, 4, "#f2f2f2")
    if style == "robe":
        R(7, 9, 2, 4, accent)
    R(5, 12 if style not in ("robe", "dress") else 11, 6, 1, accent if style == "shirt" else cloth)
    # руки
    arm = 1 if step == 1 else (-1 if step == 2 else 0)
    if f == "down" or f == "up":
        R(3, 10 + (arm if f == "down" else -arm) * 0, 1, 3, cloth)
        R(12, 10, 1, 3, cloth)
        P(3, 12 + max(arm, 0), skin)
        P(12, 12 + max(-arm, 0), skin)
    else:
        R(7 + arm, 10, 2, 2, cloth)
        P(7 + arm, 12, skin)
    # --- голова
    R(4, 3, 8, 6, skin)
    R(5, 2, 6, 1, skin)
    if f == "down":
        R(3, 1, 10, 3, hair)
        R(4, 0, 8, 1, hair)
        R(3, 4, 1, 3, hair)
        R(12, 4, 1, 3, hair)
        if hs == "long":
            R(3, 4, 1, 6, hair)
            R(12, 4, 1, 6, hair)
        if hs == "spiky":
            P(5, -1 if oy == 0 else 0, hair)
            P(9, -1 if oy == 0 else 0, hair)
        R(5, 4, 6, 1, hair) if hs == "bangs" else None
        P(5, 6, "#22202c")
        P(10, 6, "#22202c")
        P(5, 5, "#22202c") if p.get("brows") else None
        P(7, 8, "#c87a6a")
        P(8, 8, "#c87a6a")
    elif f == "up":
        R(3, 0, 10, 8, hair)
        R(4, 8, 8, 1, hair)
        if hs == "long":
            R(4, 8, 8, 3, hair)
    else:  # смотрит влево
        R(3, 1, 10, 3, hair)
        R(4, 0, 8, 1, hair)
        R(8, 4, 5, 4, hair)
        if hs == "long":
            R(9, 4, 4, 7, hair)
        P(5, 6, "#22202c")
        P(3, 6, skin)
        P(3, 7, skin)
    # головной убор
    hat = p.get("hat")
    if hat == "wizard":
        R(2, 1, 12, 1, p.get("hatcolor", "#3a3a6a"))
        R(4, -2 if oy else 0, 8, 2, p.get("hatcolor", "#3a3a6a"))
        R(6, -4 if oy else -2, 4, 2, p.get("hatcolor", "#3a3a6a"))
    elif hat == "band":
        R(4, 2, 8, 1, "#f2f2f2")
    elif hat == "hood":
        R(3, 0, 10, 4, p.get("hatcolor", "#3a3030"))
        R(3, 4, 1, 5, p.get("hatcolor", "#3a3030"))
        R(12, 4, 1, 5, p.get("hatcolor", "#3a3030"))
    elif hat == "helmet":
        R(3, 0, 10, 4, "#9aa0ac")
        R(3, 3, 10, 1, "#6a707c")
    ears = p.get("ears")
    if ears == "beast":
        P(3, -1 if not oy else 0, hair)
        P(4, -2 if not oy else -1, hair)
        P(12, -1 if not oy else 0, hair)
        P(11, -2 if not oy else -1, hair)
    elif ears == "pointy":
        P(2, 5, skin)
        P(13, 5, skin)
    return outline(im)


SKIN = "#f2c8a0"
SKIN2 = "#e0b08a"
SKIN3 = "#c89068"

CHARS = [
    ("hero", dict(hair="#3a2a20", skin=SKIN, cloth="#3a5a8a", accent="#c8a040", pants="#4a3a2a", boots="#2a1e16", hairstyle="spiky", small=True)),
    ("rudeus", dict(hair="#8a5a34", skin=SKIN, cloth="#4a7a4a", accent="#2a4a2a", pants="#4a3a2a", boots="#2a1e16", small=True)),
    ("father", dict(hair="#6a4a2a", skin=SKIN2, cloth="#6a5a4a", accent="#3a2a1a", pants="#3a3a4a", boots="#2a1e16", style="armor", brows=True)),
    ("mother", dict(hair="#e0c070", skin=SKIN, cloth="#f0e8d8", accent="#7aa0c8", pants="#7aa0c8", boots="#6a4a2a", style="dress", hairstyle="long")),
    ("maid", dict(hair="#5a4a42", skin=SKIN, cloth="#2a2a3a", accent="#2a2a3a", pants="#2a2a3a", boots="#1a1a22", style="maid", hat="band", hairstyle="long")),
    ("tutor", dict(hair="#7a5ab0", skin=SKIN, cloth="#3a4a7a", accent="#c8a040", pants="#3a4a7a", boots="#4a3020", style="robe", hat="wizard", hatcolor="#2a2a4a", small=True)),
    ("kid_quiet", dict(hair="#c8c0a0", skin=SKIN, cloth="#c8b88a", accent="#8a7a5a", pants="#6a5a4a", boots="#4a3020", small=True, hairstyle="bangs", ears="pointy")),
    ("kid_bully", dict(hair="#a05a2a", skin=SKIN2, cloth="#8a3a2a", accent="#5a2418", pants="#4a3a2a", boots="#2a1e16", small=True, hairstyle="spiky")),
    ("kid_b", dict(hair="#2a2a2a", skin=SKIN, cloth="#5a6a3a", accent="#3a4a2a", pants="#4a3a2a", boots="#2a1e16", small=True)),
    ("villager_m", dict(hair="#5a3a22", skin=SKIN2, cloth="#8a6a3a", accent="#5a4422", pants="#4a4a5a", boots="#2a1e16")),
    ("villager_f", dict(hair="#a0582a", skin=SKIN, cloth="#a85a6a", accent="#f0e0d0", pants="#5a3a3a", boots="#3a2418", style="dress", hairstyle="long")),
    ("old_woman", dict(hair="#d8d8d8", skin=SKIN2, cloth="#6a5a7a", accent="#4a3a5a", pants="#4a3a5a", boots="#2a1e16", style="dress")),
    ("farmer", dict(hair="#7a6a3a", skin=SKIN3, cloth="#7a8a4a", accent="#c8b070", pants="#5a4a2a", boots="#3a2418", hat="hood", hatcolor="#c8b070")),
    ("guard", dict(hair="#4a3a2a", skin=SKIN2, cloth="#5a6a8a", accent="#c8a040", pants="#3a3a4a", boots="#2a1e16", style="armor", hat="helmet")),
    ("clerk", dict(hair="#3a2a4a", skin=SKIN, cloth="#5a3a6a", accent="#f0e0d0", pants="#3a2a3a", boots="#2a1e16", style="dress", hairstyle="long")),
    ("merchant", dict(hair="#4a2a1a", skin=SKIN2, cloth="#a07a2a", accent="#6a2a2a", pants="#4a3a2a", boots="#2a1e16", brows=True)),
    ("adv_m", dict(hair="#2a1a1a", skin=SKIN3, cloth="#6a4a3a", accent="#3a2a1a", pants="#3a3a3a", boots="#1a1414", style="armor", hairstyle="spiky")),
    ("adv_f", dict(hair="#c8503a", skin=SKIN, cloth="#3a6a5a", accent="#2a4a3a", pants="#3a3a3a", boots="#1a1414", hairstyle="long")),
    ("beast_warrior", dict(hair="#6a5a4a", skin=SKIN3, cloth="#4a3a2a", accent="#a03a2a", pants="#3a2a1a", boots="#1a1414", ears="beast", hairstyle="long")),
    ("noble_girl", dict(hair="#b03a2a", skin=SKIN, cloth="#7a2a3a", accent="#e0c070", pants="#7a2a3a", boots="#3a2418", style="dress", hairstyle="long", small=True)),
    ("noble_m", dict(hair="#8a7a5a", skin=SKIN, cloth="#2a3a6a", accent="#e0c070", pants="#2a2a3a", boots="#1a1414", brows=True)),
    ("priest", dict(hair="#c0c0c8", skin=SKIN2, cloth="#e8e8f0", accent="#c8a040", pants="#e8e8f0", boots="#6a5a4a", style="robe")),
    ("goblin", dict(hair="#3a5a2a", skin="#6aa04a", cloth="#6a4a2a", accent="#4a3018", pants="#4a3018", boots="#2a1e16", small=True, ears="pointy")),
    ("bandit", dict(hair="#2a2020", skin=SKIN2, cloth="#4a3a3a", accent="#a02a2a", pants="#2a2a2a", boots="#1a1414", hat="hood", hatcolor="#2a2424")),
    ("baby", dict(hair="#5a4030", skin=SKIN, cloth="#f0f0f0", accent="#f0f0f0", pants="#f0f0f0", boots="#f0e0d0", small=True)),
]


# ------------------------------------------------------------------ монстры (смотрят влево, 2 кадра)

def mob_wolf(frame, dark=False):
    im = new()
    c1, c2, c3 = ("#7a7a86", "#9a9aa6", "#5a5a66") if not dark else ("#3a3440", "#56505e", "#26222c")
    eye = "#f2d84a" if not dark else "#f24a4a"
    # тело
    rect(im, 4, 7, 9, 4, c1)
    rect(im, 5, 6, 7, 1, c2)
    # голова
    rect(im, 1, 5, 5, 4, c1)
    rect(im, 0, 7, 2, 2, c2)
    px(im, 2, 4, c3)
    px(im, 4, 4, c3)
    px(im, 2, 6, eye)
    px(im, 0, 8, "#1a1a1a")
    # хвост
    rect(im, 13, 6, 2, 2, c1)
    px(im, 15, 5, c2)
    # ноги
    off = 1 if frame else 0
    for x in (5 + off, 7 - off, 10 + off, 12 - off):
        rect(im, x, 11, 1, 3, c3)
    return outline(im)


def mob_rabbit(frame):
    im = new()
    oy = 1 if frame else 0
    disc(im, 9, 10 + oy, 4, "#e8e0d0")
    disc(im, 5, 8 + oy, 3, "#e8e0d0")
    rect(im, 5, 2 + oy, 1, 4, "#e8e0d0")
    rect(im, 7, 2 + oy, 1, 4, "#e8e0d0")
    px(im, 4, 7 + oy, "#c83a3a")
    # рог
    px(im, 3, 5 + oy, "#d8c070")
    px(im, 2, 4 + oy, "#d8c070")
    px(im, 1, 3 + oy, "#f2e8b0")
    px(im, 13, 10 + oy, "#ffffff")
    return outline(im)


def mob_boar(frame):
    im = new()
    rect(im, 3, 5, 11, 7, "#6a4a2a")
    rect(im, 4, 4, 9, 1, "#5a3a1e")
    rect(im, 0, 7, 4, 4, "#7a5a34")
    px(im, 1, 11, "#f2ead6")
    px(im, 0, 10, "#f2ead6")
    px(im, 2, 8, "#1a1a1a")
    for x in range(4, 13, 2):
        px(im, x, 4, "#3a2412")
    off = 1 if frame else 0
    for x in (4 + off, 6 - off, 10 + off, 12 - off):
        rect(im, x, 12, 1, 2, "#3a2412")
    return outline(im)


def mob_slime(frame):
    im = new()
    h = 5 if frame else 6
    disc(im, 8, 15 - h, h, "#4aa0c8")
    rect(im, 3, 11, 10, 4, "#4aa0c8")
    px(im, 6, 9, "#ffffff")
    px(im, 10, 9, "#ffffff")
    px(im, 5, 8, "#a8e0f8")
    return outline(im)


def mob_dummy(frame):
    im = new()
    rect(im, 7, 4, 2, 12, "#6a4420")
    rect(im, 3, 6 + frame, 10, 2, "#6a4420")
    disc(im, 8, 4, 3, "#d8c070")
    rect(im, 6, 8, 4, 5, "#d8c070")
    return outline(im)


def mob_treant(frame):
    im = new()
    rect(im, 6, 7, 5, 8, "#5a3a1e")
    disc(im, 8, 5, 5, "#2c5a24")
    disc(im, 6, 4, 2.5, "#3b7a33")
    px(im, 7, 9, "#f2d84a")
    px(im, 9, 9, "#f2d84a")
    off = 1 if frame else 0
    rect(im, 4 - off, 9, 2, 1, "#5a3a1e")
    rect(im, 11 + off, 9, 2, 1, "#5a3a1e")
    return outline(im)


MOBS = [
    ("wolf", lambda f: mob_wolf(f)),
    ("pack_leader", lambda f: mob_wolf(f, True)),
    ("rabbit", mob_rabbit),
    ("boar", mob_boar),
    ("slime", mob_slime),
    ("dummy", mob_dummy),
    ("treant", mob_treant),
]


# ------------------------------------------------------------------ большие объекты

def decor_bigtree():
    im = new(48, 48)
    rect(im, 20, 30, 8, 18, "#6b4a2a")
    rect(im, 22, 30, 2, 18, "#82603a")
    rect(im, 16, 44, 16, 4, "#5a3a1e")
    disc(im, 24, 18, 18, "#1f4d1d")
    disc(im, 24, 17, 16.5, "#2c6628")
    disc(im, 18, 12, 8, "#3b8233")
    disc(im, 31, 16, 7, "#3b8233")
    disc(im, 22, 24, 6, "#357a2e")
    rnd = random.Random(201)
    for _ in range(40):
        x, y = rnd.randrange(8, 40), rnd.randrange(2, 30)
        if (x - 24) ** 2 + (y - 17) ** 2 < 240:
            px(im, x, y, "#5aa64a")
    return outline(im)


def decor_fountain():
    im = new(32, 32)
    disc(im, 16, 18, 13, "#6e6e78")
    disc(im, 16, 18, 11, "#3a74c4")
    disc(im, 16, 18, 3, "#8a8a92")
    rect(im, 15, 6, 2, 12, "#8a8a92")
    disc(im, 16, 6, 3, "#6fa6ea")
    for x, y in ((12, 15), (20, 21), (10, 22)):
        px(im, x, y, "#a8d0f8")
    return outline(im)


DECOR = [("bigtree", decor_bigtree), ("fountain", decor_fountain)]


def make_icon():
    s = 512
    im = Image.new("RGBA", (s, s), hx("#101828"))
    big = new(64, 64, "#101828")
    # две луны — близнецы
    disc(big, 26, 30, 16, "#e8d8a0")
    disc(big, 32, 26, 14, "#101828")
    disc(big, 40, 34, 12, "#a8c8f0")
    disc(big, 45, 30, 10, "#101828")
    # посох
    for i in range(30):
        px(big, 14 + i, 56 - i, "#8a5a2a")
    disc(big, 45, 25, 3, "#6fd0ff")
    for y in range(64):
        for x in range(64):
            if big.getpixel((x, y))[:3] != hx("#101828")[:3]:
                continue
            if (x * 7 + y * 13) % 97 == 0:
                px(big, x, y, "#ffffff")
    im = big.resize((s, s), Image.NEAREST)
    os.makedirs(os.path.join(ROOT, "assets", "icon"), exist_ok=True)
    im.save(os.path.join(ROOT, "assets", "icon", "icon.png"))


def main():
    os.makedirs(IMG, exist_ok=True)
    per_row = 16
    rows = math.ceil(len(TILES) / per_row)
    sheet = new(per_row * T, rows * T)
    tiles = {}
    for i, (ch, fn, solid, name) in enumerate(TILES):
        sheet.paste(fn(), ((i % per_row) * T, (i // per_row) * T))
        tiles[ch] = {"i": i, "solid": solid, "name": name}
    sheet.save(os.path.join(IMG, "tiles.png"))

    cs = new(12 * T, len(CHARS) * T)
    chars = {}
    for r, (name, p) in enumerate(CHARS):
        for i, fr in enumerate(char_frames(p)):
            cs.paste(fr, (i * T, r * T), fr)
        chars[name] = r
    cs.save(os.path.join(IMG, "chars.png"))

    ms = new(2 * T, len(MOBS) * T)
    mobs = {}
    for r, (name, fn) in enumerate(MOBS):
        for f in (0, 1):
            fr = fn(f)
            ms.paste(fr, (f * T, r * T), fr)
        mobs[name] = r
    ms.save(os.path.join(IMG, "mobs.png"))

    x = 0
    decor = {}
    parts = [(n, fn()) for n, fn in DECOR]
    dw = sum(p.width for _, p in parts)
    dh = max(p.height for _, p in parts)
    ds = new(dw, dh)
    for n, p in parts:
        ds.paste(p, (x, 0), p)
        decor[n] = [x, 0, p.width, p.height]
        x += p.width
    ds.save(os.path.join(IMG, "decor.png"))

    manifest = {"tile": T, "tilesPerRow": per_row, "tiles": tiles, "chars": chars, "mobs": mobs, "decor": decor}
    with open(os.path.join(IMG, "sprites.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)
    make_icon()
    print("tiles", len(TILES), "chars", len(CHARS), "mobs", len(MOBS))


if __name__ == "__main__":
    main()
