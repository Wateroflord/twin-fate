"""Дополнительные тайлы земли и времена года — рисуются кодом поверх набора Ninja Adventure.

    python3 tools/build_tiles.py && python3 tools/build_maps.py

Берёт tools/art/ground_base.png и objects_base.png, пишет в assets/images:
  ground.png / objects.png               — лето (как в наборе) + рваные края между видами земли + мелкие детали
  ground_autumn/winter.png, objects_…    — та же раскладка, но осенние и зимние цвета
и дописывает номера новых тайлов в sprites.json (ground: e_<земля>_<край>, d_<деталь>).
"""
import colorsys
import json
import math
import os
import random

from PIL import Image

import build_caves
import build_rooms
import build_soil

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IMG = os.path.join(ROOT, "assets", "images")
ART = os.path.join(ROOT, "tools", "art")
T = 16
PER = 16
BASE_N = 172  # столько тайлов в исходном наборе

man_path = os.path.join(IMG, "sprites.json")
MAN = json.load(open(man_path, encoding="utf-8"))
MAN["ground"] = {k: v for k, v in MAN["ground"].items() if v < BASE_N}
G = MAN["ground"]
base = Image.open(os.path.join(ART, "ground_base.png")).convert("RGBA")


# у части снежных тайлов другой фон — квадраты на снегу; приводим к белому
def fix_snow():
    white = base.getpixel(((G["snow_15"] % PER) * T + 8, (G["snow_15"] // PER) * T + 8))
    for k, i in G.items():
        if not k.startswith("snow_t"):
            continue
        x0, y0 = (i % PER) * T, (i // PER) * T
        cnt = {}
        for y in range(T):
            for x in range(T):
                c = base.getpixel((x0 + x, y0 + y))
                cnt[c] = cnt.get(c, 0) + 1
        bg = max(cnt, key=cnt.get)
        for y in range(T):
            for x in range(T):
                if base.getpixel((x0 + x, y0 + y)) == bg:
                    base.putpixel((x0 + x, y0 + y), white)


fix_snow()


def tile(i):
    return base.crop(((i % PER) * T, (i // PER) * T, (i % PER + 1) * T, (i // PER + 1) * T))


new = []


def add(name, img):
    G[name] = BASE_N + len(new)
    new.append(img)


def dark(c, k):
    return (int(c[0] * k), int(c[1] * k), int(c[2] * k), c[3])


# ------------------------------------------------------------------ рваные края: земля A заходит на соседнюю клетку

# вид земли → тайл, откуда брать цвет
EDGE = {
    "grass": "grass", "dgrass": "dgrass", "snow": "snow_15", "stone": "stone", "cobble": "cobble_15", "cobble_dark": "cobble_dark",
    "cave": "cave_15", "dirt": "dirt_15", "dirt_dark": "dirt_dark_15", "stone_green": "stone_green",
}
SOFT = {"grass", "dgrass", "snow"}  # край — пучками


def profile(seed, lo, hi):
    """Высота края для 16 столбцов; начало и конец сходятся, чтобы соседние клетки стыковались."""
    r = random.Random(seed)
    h = [(lo + hi) / 2]
    for _ in range(15):
        h.append(min(hi, max(lo, h[-1] + r.choice((-1, -1, 0, 0, 1, 1)))))
    mid = (lo + hi) / 2
    for i in range(4):
        k = (4 - i) / 4
        h[15 - i] = h[15 - i] * (1 - k) + mid * k
    return [int(round(x)) for x in h]


def edge(cat, side, var):
    src = tile(G[EDGE[cat]]).load()
    out = Image.new("RGBA", (T, T))
    px = out.load()
    soft = cat in SOFT
    hs = profile(f"{cat}{side}{var}", 2, 6 if soft else 4)
    if soft:
        r = random.Random(f"tuft{cat}{side}{var}")
        for i in range(0, 16, 3):
            hs[(i + r.randrange(3)) % 16] += r.choice((1, 2))
    for a in range(T):
        for b in range(hs[a] + 1):
            x, y = {"n": (a, b), "s": (a, T - 1 - b), "w": (b, a), "e": (T - 1 - b, a)}[side]
            if not (0 <= x < T and 0 <= y < T):
                continue
            c = src[x, y]
            if b == hs[a]:
                c = dark(c, 0.72 if soft else 0.8)
                if not soft:
                    c = c[:3] + (170,)
            px[x, y] = c
    return out


def corner(cat, side):
    """Уголок по диагонали: ne, nw, se, sw."""
    src = tile(G[EDGE[cat]]).load()
    out = Image.new("RGBA", (T, T))
    px = out.load()
    rad = 5 if cat in SOFT else 3
    for y in range(T):
        for x in range(T):
            dx = x if "w" in side else T - 1 - x
            dy = y if "n" in side else T - 1 - y
            d = (dx * dx + dy * dy) ** 0.5
            if d < rad:
                c = src[x, y]
                px[x, y] = dark(c, 0.74) if d > rad - 1.2 else c
    return out


for cat in EDGE:
    for side in "nsew":
        for var in (1, 2):
            add(f"e_{cat}_{side}{var}", edge(cat, side, var))
    for side in ("ne", "nw", "se", "sw"):
        add(f"e_{cat}_{side}", corner(cat, side))

# пена у берега: светлая кромка на воде
for side in "nsew":
    for var in (1, 2):
        out = Image.new("RGBA", (T, T))
        px = out.load()
        hs = profile(f"foam{side}{var}", 1, 3)
        for a in range(T):
            for b, col in ((hs[a], (255, 255, 255, 235)), (hs[a] + 1, (190, 240, 250, 200)), (hs[a] + 4, (170, 232, 246, 110))):
                if b < T and (b != hs[a] + 4 or a % 5 != var):
                    x, y = {"n": (a, b), "s": (a, T - 1 - b), "w": (b, a), "e": (T - 1 - b, a)}[side]
                    px[x, y] = col
            for b in range(hs[a]):
                x, y = {"n": (a, b), "s": (a, T - 1 - b), "w": (b, a), "e": (T - 1 - b, a)}[side]
                px[x, y] = (150, 112, 84, 255)
        add(f"e_foam_{side}{var}", out)


# ------------------------------------------------------------------ мелкие детали земли (рисунки буквами)

def art(name, rows, pal, ox=0, oy=0):
    out = Image.new("RGBA", (T, T))
    px = out.load()
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in pal and 0 <= x + ox < T and 0 <= y + oy < T:
                px[x + ox, y + oy] = pal[ch]
    add("d_" + name, out)


K = {"o": (0, 0, 0, 40), "d": (0, 0, 0, 70), "l": (255, 255, 255, 70)}
art("crack1", ["..d.......", "...dd.....", ".....d.d..", "......d...", ".....d.dd.", "....d....d"], K, 3, 5)
art("crack2", ["d.......", ".dd...d.", "...d.d..", "....d...", "...d....", "...d...."], K, 4, 4)
art("crack3", [".....d..", "....d...", "..dd....", ".d..dd..", "d.....d."], K, 5, 6)
P = {"a": (150, 150, 158, 255), "b": (112, 112, 124, 255), "c": (188, 188, 196, 255), "o": (0, 0, 0, 60)}
art("pebble1", ["..cc....", ".caab...", ".oabb.c.", "..oo.cab", "......oo"], P, 4, 6)
art("pebble2", [".cc.....", "cabb....", ".oo...c.", ".....cab", "......oo"], P, 3, 4)
art("pebble3", ["....cc..", "...caab.", ".c..obbo", "cab..oo.", ".oo....."], P, 5, 7)
S = {"a": (206, 160, 104, 255), "b": (170, 122, 78, 255), "c": (240, 206, 150, 255), "o": (120, 80, 40, 70)}
art("sandstone1", ["..cc....", ".caab...", ".oabb.c.", "..oo.cab", "......oo"], S, 4, 6)
art("sandstone2", [".cc.....", "cabb....", ".oo...c.", ".....cab", "......oo"], S, 3, 4)
W = {"w": (0, 0, 0, 26), "v": (255, 255, 255, 60)}
art("ripple1", ["vvvv.......", "wwwwvvv....", "....wwwvvvv", ".......wwww"], W, 2, 4)
art("ripple2", ["....vvvv...", ".vvvwwwwvv.", "vwww....wwv", "w.........w"], W, 2, 8)
B = {"a": (240, 232, 214, 255), "b": (200, 186, 160, 255), "o": (0, 0, 0, 60)}
art("bones1", ["a.......a", "aabbbbbaa", "a.o.o.o.a", "..a.a.a..", "..b.b.b.."], B, 3, 5)
art("bones2", [".aaa..", "aoaoa.", "aaaaab", ".aoab.", ".b.b.."], B, 5, 5)
GR = {"g": (120, 172, 40, 255), "h": (90, 140, 40, 255), "y": (236, 214, 90, 255)}
art("tall1", ["..h...h...", "g.h.g.h..g", "gg.hg.hg.g", ".g.hggh.gg", ".gghhghgg."], GR, 3, 8)
art("tall2", ["....g.....", ".h..g..h..", ".hg.gh.hg.", "..ghgh.gh.", "..hghhghg."], GR, 3, 5)
art("clover", ["g.g...", ".hg...", "g.g.g.", "...hgh", "...g.g"], GR, 5, 6)
FL = {"r": (236, 96, 84, 255), "p": (250, 180, 200, 255), "w": (255, 255, 255, 255), "y": (250, 214, 90, 255), "b": (120, 150, 240, 255), "g": (90, 150, 40, 255)}
art("fl_red", [".r...", "ryr..", ".r.r.", ".gryr", "...r."], FL, 5, 5)
art("fl_blue", ["..b..", ".bwb.", "b.b..", "wb...", "g...."], FL, 5, 6)
art("fl_white", [".w...", "wyw..", ".w.w.", "..wyw", ".g.w."], FL, 5, 5)
LE = {"a": (214, 120, 50, 255), "b": (180, 84, 40, 255), "c": (236, 170, 70, 255)}
art("leaf1", ["a....", ".b.c.", "....a", ".c...", "a..b."], LE, 5, 5)
MU = {"r": (208, 66, 56, 255), "w": (250, 240, 230, 255), "s": (222, 206, 180, 255), "o": (0, 0, 0, 50)}
art("shroom", [".rrr..", "rwrwr.", ".ss.r.", ".sorwr", "....s."], MU, 5, 6)
LI = {"g": (72, 150, 70, 255), "h": (110, 190, 90, 255), "p": (250, 190, 210, 255), "o": (30, 90, 130, 90)}
art("lily", [".ggg...", "ghhgg..", "ghg.gg.", ".ggggo.", "..ooopp", ".....pp"], LI, 4, 5)
PU = {"a": (120, 170, 214, 150), "b": (180, 214, 240, 170), "o": (60, 80, 110, 90)}
art("puddle", ["..aaaaa...", ".abbaaaao.", "aabaaaaaao", "aaaaaaaao.", ".ooooooo.."], PU, 3, 6)
MO = {"g": (110, 140, 70, 200), "h": (140, 170, 90, 200)}
art("moss1", [".gg....", "ghhg.g.", ".ghhgg.", "..gg.g."], MO, 4, 6)
art("moss2", ["g..gg..", "hggh...", ".gg..g.", "....ghg"], MO, 5, 4)
ST = {"b": (30, 24, 30, 90), "r": (200, 70, 50, 120)}
art("ash", [".b..b...", "bbb..b..", ".b.bbb.b", "...b.b.."], ST, 4, 6)
art("ember", ["..b.....", ".brb..b.", "..b..brb", "......b."], ST, 4, 6)

# вода в тёмном лесу: берега той же травы, что и вокруг
for _n in range(16):
    if f"water_{_n}" in G:
        _img = tile(G[f"water_{_n}"])
        _p = _img.load()
        for _y in range(T):
            for _x in range(T):
                _p[_x, _y] = {(173, 188, 58, 255): (116, 163, 52, 255), (168, 161, 41, 255): (86, 134, 76, 255)}.get(_p[_x, _y], _p[_x, _y])
        add(f"watd_{_n}", _img)

# внутренние углы: где берег или кромка тропы поворачивает «внутрь», — скруглённый кусочек вместо ступеньки
def _tile_by_name(n):
    return new[G[n] - BASE_N] if G[n] >= BASE_N else tile(G[n])


def inner(name, side):
    full = {c for c in _tile_by_name(f"{name}_15").getdata()}
    ew = _tile_by_name(f"{name}_{7 if side[1] == 'w' else 13}").load()
    ns = _tile_by_name(f"{name}_{14 if side[0] == 'n' else 11}").load()
    row, col = (T - 1 if side[0] == "n" else 0), (T - 1 if side[1] == "w" else 0)
    along_x = [ew[i if side[1] == "w" else T - 1 - i, row] for i in range(T)]
    along_y = [ns[col, i if side[0] == "n" else T - 1 - i] for i in range(T)]

    def depth(line):
        return next((i for i in range(T - 2) if all(c in full for c in line[i:i + 3])), T - 3)

    rx, ry = max(1, depth(along_x)), max(1, depth(along_y))
    out = Image.new("RGBA", (T, T))
    px = out.load()
    for yy in range(T):
        for xx in range(T):
            d = math.hypot(xx + 0.35, yy + 0.35)
            k = math.atan2(yy + 0.35, xx + 0.35) / (math.pi / 2)
            r = rx + (ry - rx) * k
            if d >= r:
                continue
            c = along_x[min(rx - 1, int(d / r * rx))] if k < 0.5 else along_y[min(ry - 1, int(d / r * ry))]
            px[xx if side[1] == "w" else T - 1 - xx, yy if side[0] == "n" else T - 1 - yy] = c
    return out


for _name in ("water", "watd", "ice", "dirt", "dirt_dark"):
    if f"{_name}_15" in G:
        for _side in ("nw", "ne", "sw", "se"):
            add(f"ic_{_name}_{_side}", inner(_name, _side))

# ------------------------------------------------------------------ комнаты: полы, стены, ковры (build_rooms.py)

for _name, _img in build_rooms.tiles() + build_caves.tiles() + build_soil.tiles():
    add(_name, _img)

# ------------------------------------------------------------------ листы

rows = (BASE_N + len(new) + PER - 1) // PER
ground = Image.new("RGBA", (PER * T, rows * T))
ground.paste(base, (0, 0))
for k, im in enumerate(new):
    i = BASE_N + k
    ground.paste(im, ((i % PER) * T, (i // PER) * T))
# снег северных карт — чуть голубоватый, чтобы не слепил
_all = dict(G)
_gp = ground.load()
for k, i in _all.items():
    if "snow" not in k and not k.startswith("ice_") and not k.startswith("e_ice"):
        continue
    for yy in range(T):
        for xx in range(T):
            c = _gp[(i % PER) * T + xx, (i // PER) * T + yy]
            if c[3] and max(c[:3]) - min(c[:3]) < 12 and not k.startswith("so_"):
                v = c[0]
                _gp[(i % PER) * T + xx, (i // PER) * T + yy] = (int(v * 0.915), int(v * 0.945), min(255, int(v * 0.98)), c[3])
ground.save(os.path.join(IMG, "ground.png"))

objects = Image.open(os.path.join(ART, "objects_base.png")).convert("RGBA")
# в наборе у валунов отрезана левая половина большого камня — собираем целый из двух зеркальных половин
for name in ("boulder", "boulder_grey"):
    x, y, w, h = MAN["objects"][name]
    big = objects.crop((x, y, x + 15, y + 32))
    whole = Image.new("RGBA", (32, 32))
    left = big.transpose(Image.FLIP_LEFT_RIGHT)
    lp = left.load()
    for yy in range(left.height):
        for xx in range(left.width):
            c = lp[xx, yy]
            if c[3] and sum(c[:3]) > 120:
                lp[xx, yy] = dark(c, 0.88)
    whole.paste(left, (1, 0), left)
    whole.paste(big, (16, 0), big)
    objects.paste(whole, (x, y))
# у деревьев в вырезку попали макушки соседних спрайтов: снизу — «дуги», у большого дерева сверху — горшки
for name in ("tree1", "pine", "dead_tree", "tree3", "tree2", "tree_yellow"):
    x, y, w, h = MAN["objects"][name]
    part = objects.crop((x, y, x + w, y + 32))
    objects.paste(Image.new("RGBA", (w, h)), (x, y))
    objects.paste(part, (x, y + h - 32))
for name in ("bigtree", "blossom"):
    x, y, w, h = MAN["objects"][name]
    objects.paste(Image.new("RGBA", (w, 8)), (x, y))
# настенное и посуда — отдельными рядами снизу листа
_th = {**build_rooms.things(), **build_caves.things()}
MAN["objects"] = {k: v for k, v in MAN["objects"].items() if k not in _th}
_x = _y = _row = 0
_top = objects.height
_place = {}
for _name, _img in sorted(_th.items(), key=lambda q: -q[1].height):  # полками: сначала высокие
    if _x + _img.width > objects.width:
        _x, _y, _row = 0, _y + _row, 0
    _place[_name] = (_x, _top + _y)
    _x, _row = _x + _img.width, max(_row, _img.height)
_sheet = Image.new("RGBA", (objects.width, _top + _y + _row))
_sheet.paste(objects, (0, 0))
for _name, (_x, _y) in _place.items():
    _sheet.paste(_th[_name], (_x, _y))
    MAN["objects"][_name] = [_x, _y, _th[_name].width, _th[_name].height]
objects = _sheet
objects.save(os.path.join(IMG, "objects.png"))


# ------------------------------------------------------------------ времена года

def is_green(r, g, b):
    h, s, v = colorsys.rgb_to_hsv(r / 255, g / 255, b / 255)
    return 0.15 <= h <= 0.47 and s > 0.24 and v > 0.16, h, s, v


def season(im, mode, boxes=None, flowers=()):
    """boxes — области объектов (для снежных шапок); flowers — тайлы, которые зимой прячем."""
    out = im.copy()
    px = out.load()
    box_of = {}
    if boxes:
        for name, (bx, by, bw, bh) in boxes.items():
            for yy in range(by, by + bh):
                for xx in range(bx, bx + bw):
                    box_of[(xx, yy)] = (name, bx, by, bw, bh)
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            ok, h, s, v = is_green(r, g, b)
            if not ok:
                continue
            bx = box_of.get((x, y))
            if mode == "autumn":
                if bx is None:
                    nh, ns, nv = 0.125 + (h - 0.2) * 0.12, min(1, s * 0.92), min(1, v * 1.0)
                elif bx[0] == "pine":
                    continue
                else:
                    k = (sum(map(ord, bx[0])) % 5) / 5
                    nh, ns, nv = 0.045 + 0.055 * k + (v - 0.5) * 0.05, min(1, s * 1.05), min(1, v * 1.08)
                rr, gg, bb = colorsys.hsv_to_rgb(nh % 1, ns, nv)
                px[x, y] = (int(rr * 255), int(gg * 255), int(bb * 255), a)
            else:
                if bx is None:
                    t = max(0.0, min(1.0, (v - 0.42) / 0.33))
                    lo, hi = (178, 194, 220), (238, 243, 250)
                    px[x, y] = tuple(int(lo[i] + (hi[i] - lo[i]) * t) for i in range(3)) + (a,)
                else:
                    top = (y - bx[2]) / bx[4]
                    lum = v
                    if lum > 0.62 or (top < 0.35 and lum > 0.4):
                        px[x, y] = (240, 245, 252, a)
                    elif lum > 0.42:
                        px[x, y] = (196, 210, 228, a) if bx[0] != "pine" else (104, 140, 132, a)
                    else:
                        px[x, y] = (96, 116, 134, a) if bx[0] != "pine" else (46, 84, 84, a)
    if mode == "winter":
        for i in flowers:
            for yy in range(T):
                for xx in range(T):
                    px[(i % PER) * T + xx, (i // PER) * T + yy] = (0, 0, 0, 0)
    return out


plants = {k: v for k, v in MAN["objects"].items()
          if k in ("tree1", "tree2", "tree3", "tree_yellow", "small_tree", "bigtree", "pine", "blossom", "bush", "bush2", "bush3", "fern", "dead_tree")}
others = {k: v for k, v in MAN["objects"].items() if k not in plants}
hide = [v for k, v in G.items() if k.startswith("flower") or k in ("d_fl_red", "d_fl_blue", "d_fl_white", "d_clover", "d_lily", "d_shroom", "d_leaf1")]
for mode in ("autumn", "winter"):
    season(ground, mode, flowers=hide).save(os.path.join(IMG, f"ground_{mode}.png"))
    o = season(objects, mode, boxes=plants)
    if mode == "autumn":
        # сакура осенью — рыже-красная
        op = o.load()
        x, y, w, h = MAN["objects"]["blossom"]
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                r, g, b, a = op[xx, yy]
                if a and r > 190 and g < 215 and b > 110:
                    v = (r + g + b) / 765
                    op[xx, yy] = (int(255 * min(1, v * 1.15)), int(190 * v * v), int(90 * v * v), a)
    # у домов и мебели зелень не трогаем — возвращаем исходное
    for name, (x, y, w, h) in others.items():
        o.paste(objects.crop((x, y, x + w, y + h)), (x, y))
    if mode == "winter":
        # снег на крышах и предметах: верхние кромки
        op = o.load()
        for name, (x, y, w, h) in others.items():
            if not any(k in name for k in ("house", "hall", "inn", "shop", "forge", "stall", "well", "fence", "boulder", "rock", "statue", "bench", "cart", "crate", "barrel", "stump", "sign", "hay")):
                continue
            depth = 4 if any(k in name for k in ("house", "hall", "inn", "shop", "forge", "statue")) else 2
            for xx in range(x, x + w):
                for yy in range(y, y + h):
                    if op[xx, yy][3] > 200:
                        n = depth + ((xx * 7) % 3 == 0) - ((xx * 5) % 4 == 0)
                        for k in range(1, n + 1):
                            if yy + k < y + h and op[xx, yy + k][3] > 200:
                                op[xx, yy + k] = (240, 245, 252, 255) if k < n else (196, 210, 230, 255)
                        break
        # цветущие деревья зимой — в инее
        x, y, w, h = MAN["objects"]["blossom"]
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                c = op[xx, yy]
                if c[3] and c[0] > 190 and c[1] < 215 and c[2] > 130:
                    op[xx, yy] = (232, 240, 250, c[3])
    o.save(os.path.join(IMG, f"objects_{mode}.png"))

with open(man_path, "w", encoding="utf-8") as f:
    json.dump(MAN, f, ensure_ascii=False, indent=1)
print("тайлов земли:", BASE_N + len(new), "лист", ground.size)
