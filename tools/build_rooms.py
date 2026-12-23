"""Комнаты: полы, стены, ковры и мелочи для домов — рисуются кодом (подключает tools/build_tiles.py).

    python3 tools/build_rooms.py /tmp/x.png — только показать лист для просмотра

Тайлы (16×16): fl_<пол>_1..4, wl_<стена>_1..3, rg_<цвет>_<маска соседей>, o_mat.
Предметы: окна, лампы, картины, гобелены, посуда на столах и прочее (names в things()).
"""
import math
import random
import sys

from PIL import Image

T = 16


def mix(a, b, t):
    return tuple(int(round(a[i] * (1 - t) + b[i] * t)) for i in range(3))


def new(w=T, h=T):
    im = Image.new("RGBA", (w, h))
    return im, im.load()


def put(px, x, y, c, w=T, h=T):
    if 0 <= x < w and 0 <= y < h:
        px[x, y] = tuple(c) + ((255,) if len(c) == 3 else ())


# ------------------------------------------------------------------ полы

BOARDS = {  # доска, светлая кромка, щель
    "oak": ((196, 140, 90), (210, 156, 104), (158, 106, 66)),
    "walnut": ((142, 96, 66), (158, 110, 76), (106, 68, 46)),
    "pale": ((206, 178, 136), (218, 192, 152), (174, 142, 102)),
    "grey": ((146, 132, 118), (160, 146, 130), (112, 98, 88)),
    "log": ((170, 120, 80), (186, 136, 94), (128, 86, 58)),
}


def boards(kind, var):
    base, hi, seam = BOARDS[kind]
    im, px = new()
    r = random.Random(f"{kind}{var}")
    for b in range(4):
        tone = mix(base, seam if r.random() < 0.5 else hi, r.uniform(0.0, 0.28))
        joint = (3 + b * 7 + var * 5) % 16
        for x in range(T):
            for k in range(4):
                c = tone
                if k == 0:
                    c = mix(tone, hi, 0.55)
                if k == 3:
                    c = seam
                put(px, x, b * 4 + k, c)
        for k in range(3):
            put(px, joint, b * 4 + k, mix(seam, tone, 0.25))
        for _ in range(2):  # прожилки
            x0, n = r.randrange(16), r.randrange(2, 5)
            for x in range(x0, x0 + n):
                put(px, x % 16, b * 4 + 1 + r.randrange(2), mix(tone, seam, 0.3))
    return im


def parquet(var):
    """Ёлочка: университет."""
    a, b, s = (200, 168, 124), (184, 150, 106), (150, 118, 80)
    im, px = new()
    for y in range(T):
        for x in range(T):
            u = (x + y) % 16 // 8
            v = (x - y) % 16 // 8
            along = ((x + y) if v else (x - y)) % 4
            c = a if (u ^ v) else b
            if along == 0 and (x * 3 + y) % 2 == 0:
                c = mix(c, s, 0.6)
            if (x - y) % 8 == 0:
                c = mix(c, s, 0.75)
            put(px, x, y, c)
    return im


FLAGS = {
    "flag": ((150, 150, 160), (168, 168, 178), (112, 112, 126)),
    "sandflag": ((204, 172, 128), (218, 188, 146), (164, 130, 92)),
    "darkflag": ((92, 86, 108), (108, 102, 126), (62, 56, 78)),
}


def flags(kind, var):
    """Каменные плиты вразбежку."""
    base, hi, seam = FLAGS[kind]
    im, px = new()
    r = random.Random(f"{kind}{var}")
    cuts = [(0, 8, [0, 9]), (8, 16, [5, 13])]
    for y0, y1, xs in cuts:
        for i, x0 in enumerate(xs):
            x1 = xs[(i + 1) % len(xs)] if i + 1 < len(xs) else xs[0] + 16
            tone = mix(base, r.choice((hi, seam)), r.uniform(0, 0.25))
            for x in range(x0, x1):
                for y in range(y0, y1):
                    c = tone
                    if y == y0 or x == x0:
                        c = mix(tone, hi, 0.6)
                    if y == y1 - 1 or x == x1 - 1:
                        c = seam
                    elif r.random() < 0.05:
                        c = mix(tone, seam, 0.35)
                    put(px, x % 16, y, c)
    return im


def marble(var, dark=False):
    """Шахматный мрамор."""
    a, b = ((226, 220, 214), (190, 182, 186)) if not dark else ((86, 76, 112), (60, 52, 84))
    im, px = new()
    r = random.Random(f"marble{var}{dark}")
    for y in range(T):
        for x in range(T):
            c = a if (x // 8 + y // 8) % 2 == 0 else b
            if x % 8 == 7 or y % 8 == 7:
                c = mix(c, (40, 34, 60), 0.22)
            if x % 8 == 0 or y % 8 == 0:
                c = mix(c, (255, 255, 255), 0.25)
            put(px, x, y, c)
    x, y = r.randrange(16), 0
    while y < 16:
        c = px[x % 16, y]
        put(px, x % 16, y, mix(c[:3], (120, 110, 130), 0.25))
        x += r.choice((0, 1, 1))
        y += 1
    return im


# ------------------------------------------------------------------ стены (лицевая сторона)

def wall(kind, var):
    im, px = new()
    r = random.Random(f"w{kind}{var}")
    beam, beam2 = (92, 60, 42), (118, 80, 54)

    def rows(y0, y1, c):
        for y in range(y0, y1):
            for x in range(T):
                put(px, x, y, c)

    if kind in ("plaster", "wine", "blue", "adobe"):
        body, spot, skirt = {
            "plaster": ((232, 216, 184), (214, 196, 162), (150, 104, 68)),
            "wine": ((142, 52, 62), (122, 42, 54), (92, 52, 42)),
            "blue": ((128, 146, 180), (112, 130, 166), (92, 96, 124)),
            "adobe": ((210, 170, 122), (192, 150, 104), (150, 110, 74)),
        }[kind]
        rows(0, 16, body)
        for _ in range(9):
            x, y = r.randrange(16), r.randrange(3, 11)
            put(px, x, y, spot)
            put(px, x + 1, y, spot)
        if kind == "wine":
            for y in range(3, 12):
                for x in range(T):
                    if (x + y) % 8 == 0 or (x - y) % 8 == 0:
                        put(px, x, y, mix(body, (226, 180, 96), 0.28))
        trim = (226, 184, 100) if kind in ("wine", "blue") else beam2
        rows(0, 2, beam if kind not in ("blue",) else (70, 78, 108))
        rows(2, 3, trim)
        rows(12, 15, skirt)
        rows(12, 13, mix(skirt, (255, 255, 255), 0.25))
        if kind == "plaster" and var == 2:  # деревянная стойка
            for y in range(2, 13):
                put(px, 7, y, beam2)
                put(px, 8, y, beam)
        if kind == "adobe" and var == 2:
            for x, y in ((4, 5), (5, 6), (5, 7), (6, 8), (10, 6), (11, 7)):
                put(px, x, y, mix(body, (110, 70, 40), 0.5))
    elif kind in ("panel", "log"):
        a, b = ((152, 104, 70), (124, 82, 54)) if kind == "panel" else ((176, 126, 84), (136, 92, 60))
        if kind == "panel":
            for x in range(T):
                for y in range(T):
                    put(px, x, y, b if x % 5 == 4 else mix(a, b, 0.25 if x % 5 == 3 else 0))
            for _ in range(5):
                put(px, r.randrange(16), r.randrange(3, 12), b)
        else:
            for y in range(T):
                for x in range(T):
                    put(px, x, y, (b if y % 5 == 4 else mix(a, (255, 255, 255), 0.14) if y % 5 == 0 else a))
        rows(0, 2, beam)
        rows(13, 15, mix(b, (0, 0, 0), 0.25))
    else:
        base, hi, seam = {
            "stone": ((158, 156, 164), (178, 176, 184), (118, 116, 130)),
            "marble": ((216, 210, 214), (234, 230, 232), (176, 168, 180)),
            "necro": ((78, 68, 98), (94, 84, 118), (50, 42, 66)),
        }[kind]
        rows(0, 16, base)
        for b in range(4):
            y = b * 4
            for x in range(T):
                put(px, x, y + 3, seam)
                put(px, x, y, mix(base, hi, 0.7))
            for x in ((b % 2) * 4 + 1, (b % 2) * 4 + 9):
                for k in range(3):
                    put(px, x % 16, y + k, seam)
            if r.random() < 0.6:
                x = r.randrange(16)
                put(px, x, y + 1, hi)
                put(px, x + 1, y + 1, hi)
        if kind == "marble":
            rows(0, 2, (214, 176, 96))
            rows(12, 15, (190, 182, 192))
    rows(15, 16, (46, 34, 40))
    return im


# ------------------------------------------------------------------ ковры: маска соседей 1 — сверху, 2 — справа, 4 — снизу, 8 — слева

RUGS = {
    "red": ((166, 44, 52), (196, 72, 66), (232, 188, 102)),
    "blue": ((50, 72, 146), (76, 104, 182), (224, 206, 140)),
    "teal": ((40, 100, 108), (66, 134, 138), (232, 214, 160)),
    "plum": ((104, 58, 126), (138, 86, 160), (232, 196, 120)),
    "brown": ((140, 92, 58), (170, 120, 78), (232, 210, 160)),
}


def rug(kind, mask):
    body, hi, gold = RUGS[kind]
    im, px = new()
    n, e, s, w = mask & 1, mask & 2, mask & 4, mask & 8
    for y in range(T):
        for x in range(T):
            dn, ds = (99 if n else y), (99 if s else 15 - y)
            dw, de = (99 if w else x), (99 if e else 15 - x)
            d = min(dn, ds, dw, de)
            if d == 0:
                if min(dn, ds) == 0 and x % 2 == 0 and min(dw, de) > 0:
                    put(px, x, y, gold)  # бахрома
                continue
            c = body
            if d == 1:
                c = mix(body, (0, 0, 0), 0.3)
            elif d == 3:
                c = gold
            elif d > 4:
                u, v = (x + y) % 8, (x - y) % 8
                if u == 0 or v == 0:
                    c = mix(body, hi, 0.55)
                if (x % 8, y % 8) in ((4, 4), (3, 4), (5, 4), (4, 3), (4, 5)):
                    c = mix(gold, body, 0.25)
            put(px, x, y, c)
    return im


def mat():
    im, px = new()
    for y in range(3, 14):
        for x in range(1, 15):
            c = (122, 86, 58) if y in (3, 13) or x in (1, 14) else ((170, 126, 84) if y % 2 else (152, 110, 72))
            put(px, x, y, c)
    return im


def tiles():
    out = []
    for k in BOARDS:
        out += [(f"fl_{k}_{v}", boards(k, v)) for v in range(1, 5)]
    out += [(f"fl_parquet_{v}", parquet(v)) for v in range(1, 5)]
    for k in FLAGS:
        out += [(f"fl_{k}_{v}", flags(k, v)) for v in range(1, 5)]
    out += [(f"fl_marble_{v}", marble(v)) for v in range(1, 5)]
    out += [(f"fl_onyx_{v}", marble(v, True)) for v in range(1, 5)]
    for k in ("plaster", "wine", "blue", "adobe", "panel", "log", "stone", "marble", "necro"):
        out += [(f"wl_{k}_{v}", wall(k, v)) for v in range(1, 4)]
    for k in RUGS:
        out += [(f"rg_{k}_{m}", rug(k, m)) for m in range(16)]
    out.append(("o_mat", mat()))
    return out


# ------------------------------------------------------------------ предметы (буквами)

INK = (34, 26, 34)
PAL = {
    "k": INK, "w": (250, 246, 236), "W": (214, 206, 196), "b": (92, 60, 42), "B": (138, 92, 60), "n": (178, 126, 80), "N": (212, 164, 110),
    "g": (226, 184, 100), "G": (168, 122, 52), "r": (190, 58, 58), "R": (132, 36, 46), "s": (150, 208, 240), "S": (196, 232, 250), "c": (96, 150, 196),
    "l": (110, 164, 84), "L": (70, 116, 66), "o": (240, 150, 60), "y": (255, 226, 130), "m": (164, 170, 184), "M": (108, 114, 132), "p": (146, 92, 170),
    "P": (96, 58, 122), "u": (70, 98, 170), "U": (44, 62, 122), "t": (206, 172, 128), "e": (236, 214, 176), "h": (200, 98, 60),
}


def art(rows, w=16, h=16, ox=0, oy=0):
    im, px = new(w, h)
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch in PAL:
                put(px, x + ox, y + oy, PAL[ch], w, h)
    return im


def things():
    """Имя → картинка. Настенное рисуется на клетке стены, мелочи со стола — в верхней половине клетки."""
    t = {}
    t["window"] = art([
        "  bbbbbbbbbb  ",
        "  bSSSsbSssb  ",
        "  bSSssbSssb  ",
        "  bSsssbsssb  ",
        "  bbbbbbbbbb  ",
        "  bSsssbSssb  ",
        "  bsssccsscb  ",
        "  bssscbsccb  ",
        " nnnnnnnnnnnn ",
        " BBBBBBBBBBBB ",
    ], ox=1, oy=2)
    t["window_tall"] = art([
        "   bbbbbb   ",
        "  bSSbSsb  ",
        " bSSsbSssb ",
        " bSsgbgssb ",
        " bbbbbbbbb ",
        " bSsrbrssb ",
        " bsssbsscb ",
        " bssgbgccb ",
        " bbbbbbbbb ",
        " bsssbsccb ",
        " bbbbbbbbb ",
    ], ox=2, oy=1)
    t["window_dark"] = art([
        "  kkkkkkkk  ",
        " kUUukUUuk ",
        " kUuukUuuk ",
        " kUuukuuuk ",
        " kkkkkkkkk ",
        " kUuukUuuk ",
        " kuuukuuuk ",
        " kkkkkkkkk ",
    ], ox=2, oy=2)
    t["wall_lamp"] = art([
        "  yy  ",
        " yowy ",
        " yooy ",
        "  oo  ",
        " kBBk ",
        "  bb  ",
        "  kk  ",
    ], ox=5, oy=3)
    t["paint_land"] = art([
        "GGGGGGGGGGGG",
        "GsssssSSsssG",
        "GssSSsssyysG",
        "GssssssssssG",
        "GlllssslllLG",
        "GLlllllllLLG",
        "GGGGGGGGGGGG",
    ], ox=2, oy=3)
    t["paint_face"] = art([
        "gGGGGGGg",
        "GPPbbPPG",
        "GPbeebPG",
        "GPbekePG",
        "GPPeePPG",
        "GPrrrrPG",
        "GrrrrrrG",
        "gGGGGGGg",
    ], ox=4, oy=3)
    t["paint_ship"] = art([
        "GGGGGGGGGG",
        "GSSSwSSSSG",
        "GSSwwwSSSG",
        "GSwwwwSSSG",
        "GccBBBBccG",
        "GcccccccuG",
        "GGGGGGGGGG",
    ], ox=3, oy=3)
    t["tapestry"] = art([
        "GggggggggG",
        " rrrgrrrr ",
        " rRrgrRrr ",
        " rrgggrrr ",
        " rgggggrr ",
        " rrgggrrr ",
        " rRrgrRrr ",
        " rrrgrrrr ",
        " rrrrrrrr ",
        " r r rr r ",
    ], ox=3, oy=2)
    t["tapestry_blue"] = art([
        "GggggggggG",
        " uuuwuuuu ",
        " uUwwwUuu ",
        " uwwuwwuu ",
        " uuwwwuuu ",
        " uUuwuUuu ",
        " uuuwuuuu ",
        " uuuuuuuu ",
        " u u uu u ",
    ], ox=3, oy=2)
    t["clock"] = art([
        " BBBBBB ",
        "BwwwwwwB",
        "BwwkwwwB",
        "BwwkkkwB",
        "BwwwwwwB",
        " BBBBBB ",
        "  bggb  ",
        "  b  b  ",
        "   gg   ",
    ], ox=4, oy=2)
    t["jars"] = art([
        "  kk  kk  kk ",
        " krrkkllkkoo k",
        " krrkkllkkook",
        " kRRkkLLkkhhk",
        "bbbbbbbbbbbbbb",
        "BBBBBBBBBBBBBB",
        " b          b",
    ], ox=1, oy=4)
    t["swords"] = art([
        "m          m",
        " m        m ",
        "  m kkkk m  ",
        "   mrrrrm   ",
        "   rmrrmr   ",
        "   rrmmrr   ",
        "   rmrrmr   ",
        "   mrrrrm   ",
        "  GgkRRkgG  ",
        "  g  kk  g  ",
    ], ox=2, oy=2)
    t["antlers_wall"] = art([
        "n  n    n  n",
        "nn n    n nn",
        " nnn    nnn ",
        "   nnnnnn   ",
        "    BnnB    ",
        "    BkkB    ",
        "   bBBBBb   ",
        "    bbbb    ",
    ], ox=2, oy=3)
    t["map_wall"] = art([
        "eeeeeeeeeeee",
        "etteeeeeltte",
        "ellteeelllte",
        "elltesselltr",
        "eettsssseere",
        "eeessseeette",
        "eeeeeeeeeeee",
    ], ox=2, oy=4)
    t["blackboard"] = art([
        "nnnnnnnnnnnnnnnn",
        "nLLLLLLLLLLLLLLn",
        "nLwwLLwLLLwwwLLn",
        "nLwLwLLwLwLLLwLn",
        "nLwwLLwLLLwwwLLn",
        "nLLLLLLLLLLLLLLn",
        "nLwwwwwwLLwLwLLn",
        "nLLLLLLLLLLLLLLn",
        "nnnnnnnnnnnnnnnn",
    ], ox=0, oy=3)
    # на столах (верхняя половина клетки: столешница)
    t["mugs"] = art([
        "  www    ",
        " BnnBk ww",
        " BnnBkBnB",
        " BBBB BBB",
    ], ox=3, oy=3)
    t["plate_food"] = art([
        "  hhoo  ",
        " whhoow ",
        "WwwwwwwW",
        " WWWWWW ",
    ], ox=4, oy=4)
    t["candle"] = art([
        "  y ",
        " yo ",
        "  w ",
        "  w ",
        "  w ",
        " GgG",
    ], ox=6, oy=1)
    t["papers"] = art([
        "  wwwwww ",
        " wkwkkww ",
        " wwwwwwU ",
        " wkkwkwU ",
        " wwwwwww ",
    ], ox=3, oy=3)
    t["vase"] = art([
        " r  y ",
        "rrryyy",
        " rLLy ",
        "  uu  ",
        " uUuu ",
        " uuuu ",
        "  uu  ",
    ], ox=5, oy=0)
    t["open_book"] = art([
        " wwwkwww ",
        "wkkwkwkkw",
        "wwwwkwwww",
        "wkkwkwkkw",
        " RRRRRRR ",
    ], ox=3, oy=3)
    t["flasks"] = art([
        " k    k ",
        " w k  w ",
        "wrw wwlw",
        "rrrkuwll",
        "rrruuull",
    ], ox=4, oy=2)
    t["bread"] = art([
        "  nnnn  ",
        " nNnNnn ",
        "nnnnnnnB",
        "BBBBBBB ",
        "tttttttt",
    ], ox=4, oy=3)
    return t


if __name__ == "__main__":
    ts, th = tiles(), things()
    z = 4
    w = 24
    sheet = Image.new("RGBA", (w * (T + 2), ((len(ts) + w - 1) // w + (len(th) + w - 1) // w + 1) * (T + 2)), (60, 50, 60, 255))
    for i, (_, im) in enumerate(ts):
        sheet.alpha_composite(im, (i % w * (T + 2), i // w * (T + 2)))
    y0 = ((len(ts) + w - 1) // w) * (T + 2)
    for i, im in enumerate(th.values()):
        base = wall("plaster", 1) if i < 14 else boards("walnut", 1)
        sheet.alpha_composite(base, (i % w * (T + 2), y0 + i // w * (T + 2)))
        sheet.alpha_composite(im, (i % w * (T + 2), y0 + i // w * (T + 2)))
    sheet.resize((sheet.width * z, sheet.height * z), Image.NEAREST).save(sys.argv[1] if len(sys.argv) > 1 else "/tmp/rooms.png")
    print(len(ts), "тайлов,", len(th), "предметов")
