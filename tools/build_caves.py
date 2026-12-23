"""Подземелья: у каждого — свой пол, свои стены и мелочи (подключает tools/build_tiles.py).

    python3 tools/build_caves.py /tmp/x.png — только показать лист

Тайлы: cf_<тема>_1..4 — пол, cw_<тема>_1..3 — стена, cu_<тема>_1..2 — верх стены (второй ряд), ct_<тема>_1..4 — скала сверху,
       cr_<сторона> — светлая кромка скалы, dc_<имя> — мелочи на полу.
"""
import random
import sys

from PIL import Image

from build_rooms import art, mix, new, put

T = 16

# пол: цвет, светлее, темнее; стена: цвет, светлее, темнее; верх скалы
THEMES = {
    "mine": (((124, 94, 70), (142, 110, 82), (96, 70, 54)), ((104, 80, 66), (134, 106, 84), (66, 48, 44)), (38, 30, 32)),
    "den": (((116, 90, 70), (134, 106, 80), (88, 66, 54)), ((92, 72, 64), (118, 94, 80), (58, 44, 44)), (34, 28, 32)),
    "ice": (((172, 204, 228), (206, 230, 244), (136, 172, 208)), ((108, 150, 196), (180, 220, 244), (62, 96, 150)), (30, 44, 78)),
    "moss": (((126, 134, 120), (148, 156, 138), (92, 100, 92)), ((104, 112, 104), (134, 142, 126), (66, 74, 74)), (34, 42, 44)),
    "crypt": (((98, 92, 98), (116, 110, 114), (68, 62, 74)), ((82, 76, 90), (108, 102, 116), (50, 46, 60)), (30, 26, 38)),
    "lab": (((92, 100, 128), (112, 122, 152), (64, 70, 98)), ((76, 86, 122), (108, 122, 164), (44, 50, 82)), (24, 26, 48)),
    "hydra": (((74, 100, 138), (100, 134, 172), (50, 70, 106)), ((58, 88, 134), (104, 150, 196), (32, 50, 90)), (18, 26, 50)),
    "tower": (((106, 88, 134), (128, 110, 158), (76, 60, 102)), ((92, 74, 124), (126, 106, 162), (58, 44, 86)), (32, 24, 50)),
    "sokas": (((88, 108, 92), (108, 130, 104), (62, 80, 72)), ((70, 92, 84), (100, 124, 104), (42, 58, 60)), (22, 34, 38)),
}
BRICK = {"moss", "crypt", "lab", "hydra", "tower"}


def floor(theme, var):
    base, hi, lo = THEMES[theme][0]
    im, px = new()
    r = random.Random(f"cf{theme}{var}")
    if theme in BRICK:
        # плиты: у каждой темы свой рисунок
        size = {"moss": 8, "crypt": 8, "lab": 16, "hydra": 16, "tower": 8}[theme]
        for y in range(T):
            for x in range(T):
                row = y // size
                xx = (x + (size // 2 if row % 2 and theme != "tower" else 0)) % T
                bx, by = xx // size, row
                k = random.Random(f"{theme}{var}{bx}{by}").uniform(-0.2, 0.2)
                c = mix(base, hi if k > 0 else lo, abs(k))
                if theme == "tower" and (bx + by) % 2:
                    c = mix(c, lo, 0.45)
                if xx % size == 0 or y % size == 0:
                    c = mix(c, hi, 0.55)
                if xx % size == size - 1 or y % size == size - 1:
                    c = lo
                put(px, x, y, c)
        for _ in range(5):
            put(px, r.randrange(16), r.randrange(16), mix(base, lo, 0.6))
        if theme == "moss":
            for _ in range(2 + var):
                x, y = r.randrange(14), r.randrange(14)
                for dx, dy in ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1)):
                    if r.random() < 0.75:
                        put(px, x + dx, y + dy, r.choice(((96, 138, 74), (118, 160, 86))))
        if theme in ("lab", "hydra") and var == 4:  # потухшая руна
            for x, y in ((7, 4), (8, 4), (6, 5), (9, 5), (7, 6), (8, 6), (7, 7), (7, 8), (8, 9), (6, 10), (9, 10), (7, 11), (8, 11)):
                put(px, x, y, mix(base, (110, 220, 240), 0.35))
        if theme == "crypt" and var == 3:
            for x, y in ((3, 3), (4, 4), (5, 4), (6, 5), (6, 6), (7, 7)):
                put(px, x, y, lo)
    else:
        # земля и лёд: мягкие пятна, которые сходятся на краях клетки
        blobs = [(r.uniform(0, 16), r.uniform(0, 16), r.uniform(2.5, 5), r.choice((-1, 1))) for _ in range(5)]
        for y in range(T):
            for x in range(T):
                v = 0.0
                for bx, by, rad, s in blobs:
                    dx, dy = min(abs(x - bx), 16 - abs(x - bx)), min(abs(y - by), 16 - abs(y - by))
                    if dx * dx + dy * dy < rad * rad:
                        v += 0.16 * s
                c = mix(base, hi if v > 0 else lo, min(0.4, abs(v)))
                put(px, x, y, c)
        if theme == "ice":
            x = r.randrange(16)
            for y in range(r.randrange(5, 14)):
                put(px, x % 16, y, mix(base, (255, 255, 255), 0.55))
                if r.random() < 0.6:
                    x += 1
            for _ in range(4):
                put(px, r.randrange(16), r.randrange(16), (236, 248, 255))
        else:
            for _ in range(5):
                x, y = r.randrange(15), r.randrange(15)
                put(px, x, y, hi)
                put(px, x + 1, y, hi)
                put(px, x, y + 1, lo)
                put(px, x + 1, y + 1, lo)
            if theme == "sokas":
                for _ in range(3 + var):
                    put(px, r.randrange(16), r.randrange(16), r.choice(((110, 160, 100), (90, 140, 96), (130, 210, 200))))
    return im


def rockface(theme, var, upper=False):
    base, hi, lo = THEMES[theme][1]
    im, px = new()
    r = random.Random(f"cw{theme}{var}{upper}")
    if upper:
        base, hi, lo = mix(base, lo, 0.35), mix(hi, lo, 0.35), mix(lo, (0, 0, 0), 0.15)
    if theme in BRICK:
        for y in range(T):
            for x in range(T):
                row = y // 5
                xx = (x + (4 if row % 2 else 0)) % 8
                c = mix(base, hi, 0.5) if y % 5 == 0 else base
                if y % 5 == 4 or xx == 7:
                    c = lo
                put(px, x, y, c)
        for _ in range(5):
            put(px, r.randrange(16), r.randrange(15), mix(base, lo, 0.5))
        if theme == "crypt" and var == 2 and not upper:  # ниша с черепом
            for y in range(4, 13):
                for x in range(4, 12):
                    put(px, x, y, (28, 22, 34) if not (y == 4 and x in (4, 11)) else lo)
            for y, row in enumerate(("wwww", "wkkw", "wwww", " ww ")):
                for x, ch in enumerate(row):
                    if ch != " ":
                        put(px, 6 + x, 7 + y, (222, 214, 196) if ch == "w" else (30, 24, 36))
        if theme in ("lab", "hydra") and not upper and var == 3:  # резная руна
            for y, row in enumerate(("  c  ", " c c ", "c   c", " c c ", "  c  ", "  c  ", " ccc ")):
                for x, ch in enumerate(row):
                    if ch == "c":
                        put(px, 5 + x, 4 + y, (120, 226, 244) if theme == "lab" else (150, 240, 255))
        if theme == "tower" and not upper:
            for x in range(T):
                put(px, x, 1, (214, 176, 96))
                put(px, x, 2, (150, 112, 60))
        if theme == "moss":
            for x in range(T):
                n = r.randrange(0, 5)
                for y in range(n):
                    put(px, x, y, r.choice(((96, 138, 74), (74, 112, 66))))
    elif theme == "ice":
        for x in range(T):
            k = (x + r.randrange(2)) % 5
            for y in range(T):
                c = hi if k == 0 else mix(base, hi, 0.35) if k == 1 else lo if k == 4 else base
                put(px, x, y, mix(c, lo, y / 40))
        for x0 in (1, 6, 11):
            n = r.randrange(5, 11)
            for y in range(n):
                w = max(1, 3 - y * 3 // n)
                for x in range(w):
                    put(px, x0 + x + (3 - w) // 2, y, (232, 246, 255) if x == 0 else (190, 224, 246))
    else:
        # камень: глыбы с бликом сверху
        for y in range(T):
            for x in range(T):
                put(px, x, y, lo)
        for _ in range(9):
            w, h = r.randrange(4, 8), r.randrange(3, 6)
            x0, y0 = r.randrange(-1, 13), r.randrange(0, 12)
            for y in range(y0, y0 + h):
                for x in range(x0, x0 + w):
                    if (x in (x0, x0 + w - 1)) and (y in (y0, y0 + h - 1)):
                        continue
                    put(px, x % 16, y, hi if y == y0 else mix(base, lo, 0.35) if y == y0 + h - 1 else base)
        if theme == "sokas":
            for x in range(T):
                for y in range(r.randrange(0, 6)):
                    put(px, x, y, r.choice(((92, 140, 92), (70, 112, 80))))
    if not upper:
        for x in range(T):
            put(px, x, 15, mix(lo, (0, 0, 0), 0.45))
            put(px, x, 14, mix(im.getpixel((x, 14))[:3], (0, 0, 0), 0.3))
    return im


def top(theme, var):
    c0 = THEMES[theme][2]
    im, px = new()
    r = random.Random(f"ct{theme}{var}")
    for y in range(T):
        for x in range(T):
            put(px, x, y, c0)
    for _ in range(6):
        x, y = r.randrange(15), r.randrange(15)
        put(px, x, y, mix(c0, THEMES[theme][1][1], 0.16))
        if r.random() < 0.5:
            put(px, x + 1, y, mix(c0, THEMES[theme][1][1], 0.10))
        put(px, x, y + 1, mix(c0, (0, 0, 0), 0.25))
    return im


def rim(theme, side):
    """Кромка скалы, за которой начинается пол: светлая линия и тень."""
    hi, lo = THEMES[theme][1][1], THEMES[theme][1][2]
    im, px = new()
    r = random.Random(f"cr{theme}{side}")
    for a in range(T):
        d = r.choice((0, 0, 1))
        for b, c in ((0, mix(hi, lo, 0.25)), (1, lo), (2, mix(lo, THEMES[theme][2], 0.5))):
            q = b + (d if b else 0)
            x, y = {"n": (a, q), "s": (a, 15 - q), "w": (q, a), "e": (15 - q, a)}[side]
            put(px, x, y, c)
    return im


CIRCLES = {"tower": ((232, 196, 110), 0.62), "hydra": ((130, 232, 250), 0.5), "crypt": ((186, 60, 66), 0.55)}


def circle(kind):
    """Большой круг на полу зала: 96×96, режется на клетки 6×6 (mc_<вид>_<номер>)."""
    import cmath
    import math
    col, alpha = CIRCLES[kind]
    n = 96
    im = Image.new("RGBA", (n, n))
    px = im.load()
    r = random.Random(kind)

    def dot(x, y, k=1.0):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < n and 0 <= y < n and r.random() > 0.10:  # местами стёрся
            a = int(255 * alpha * k)
            px[x, y] = col + (max(px[x, y][3], a),)

    def ring(rad, k=1.0):
        m = int(rad * 7)
        for i in range(m):
            z = cmath.rect(rad, i / m * math.tau)
            dot(47.5 + z.real, 47.5 + z.imag, k)

    def seg(a, b, k=1.0):
        m = int(abs(a - b)) + 1
        for i in range(m + 1):
            z = a + (b - a) * i / m
            dot(47.5 + z.real, 47.5 + z.imag, k)

    for rad, k in ((46, 1), (45, 0.7), (38, 1), (18, 1), (17, 0.6)):
        ring(rad, k)
    pts = {"tower": 6, "hydra": 8, "crypt": 5}[kind]
    skip = {"tower": 2, "hydra": 3, "crypt": 2}[kind]
    v = [cmath.rect(38, i / pts * math.tau - math.pi / 2) for i in range(pts)]
    for i in range(pts):
        seg(v[i], v[(i + skip) % pts])
    # письмена между кольцами
    for i in range(24):
        z = cmath.rect(42, i / 24 * math.tau)
        for _ in range(5):
            dot(47.5 + z.real + r.randrange(-2, 3), 47.5 + z.imag + r.randrange(-2, 3), 0.9)
    return [im.crop((x * T, y * T, x * T + T, y * T + T)) for y in range(6) for x in range(6)]


SMALL = {
    "bones": (["w   w", " www ", "  w  ", " www ", "w   w"], 5, 6),
    "skull": ([" www ", "wkwkw", "wwwww", " wkw "], 5, 7),
    "rubble": (["  mm    ", " mMMm m ", "mMMMMmMm", " kkkkkk "], 4, 7),
    "gravel": (["m    m ", "M  m M ", "   M   ", " m   m ", " M   M "], 4, 5),
    "straw": (["g  g  g ", " gg  gg ", "g  gg  g", " g    g "], 4, 7),
    "books": (["  rrrr  ", " uuuuu  ", "  gggggg", " rrrrr  "], 4, 7),
    "ice_shard": (["   S   ", "  Ss S ", " Sss Ss", " ssscss"], 4, 6),
    "pick": (["  mmmm ", " m  bmm", "    b m", "   b   ", "  b    ", " b     "], 4, 5),
    "rails_h": (["b  b  b  b  b  b", "mmmmmmmmmmmmmmmm", "b  b  b  b  b  b", "b  b  b  b  b  b", "mmmmmmmmmmmmmmmm", "b  b  b  b  b  b"], 0, 5),
    "web": (["wwwwwwww", "w w  w  ", "ww w    ", "w w w   ", "ww   w  ", "w       ", "w       "], 0, 0),
    "chain": (["mm      ", "m mm    ", " m m mm ", " mm mmmm"], 4, 7),
    "drip": (["  cSSc  ", " cSwSSc ", "  cccc  "], 4, 8),
}


def tiles():
    out = []
    for k in THEMES:
        out += [(f"cf_{k}_{v}", floor(k, v)) for v in range(1, 5)]
        out += [(f"cw_{k}_{v}", rockface(k, v)) for v in range(1, 4)]
        out += [(f"cu_{k}_{v}", rockface(k, v, True)) for v in range(1, 3)]
        out += [(f"ct_{k}_{v}", top(k, v)) for v in range(1, 5)]
        out += [(f"cr_{k}_{s}", rim(k, s)) for s in "nsew"]
    for k in CIRCLES:
        out += [(f"mc_{k}_{i}", im) for i, im in enumerate(circle(k))]
    out += [(f"dc_{k}", art(rows, ox=x, oy=y)) for k, (rows, x, y) in SMALL.items()]
    return out


def cave_mouth(snow=True):
    """Вход в пещеру: скала 48×48 с тёмной аркой посередине."""
    w, h = 48, 48
    im = Image.new("RGBA", (w, h))
    px = im.load()
    r = random.Random("mouth")
    base, hi, lo, ink = (112, 116, 134), (150, 156, 174), (72, 74, 94), (30, 30, 44)
    jag = [r.uniform(-2.5, 2.5) for _ in range(9)]

    def top(x):
        k = (x - 23.5) / 23.5
        i = x / 6
        a = jag[int(i)] * (1 - i % 1) + jag[min(8, int(i) + 1)] * (i % 1)
        return 6 + 30 * abs(k) ** 2.4 + a

    for x in range(w):
        t = top(x)
        for y in range(h):
            if y < t:
                continue
            c = base
            if y < t + 1.2 or x < 1 or x > w - 2 or y > h - 2:
                c = ink
            elif y < t + 5 + (x * 7 % 3) and snow:
                c = (240, 246, 252) if y < t + 4 else (204, 218, 236)
            else:
                k = (x + y // 5 * 5) % 13
                c = lo if y % 7 == 6 or k == 12 else hi if y % 7 == 0 else base
            px[x, y] = c + (255,)
    for y in range(20, h):  # арка
        for x in range(12, 36):
            dx, dy = (x - 23.5) / 9.5, (y - 32) / 11
            inside = abs(dx) <= 1 if y >= 32 else dx * dx + dy * dy <= 1
            rim = abs(x - 23.5) <= 11.5 if y >= 32 else ((x - 23.5) / 11.8) ** 2 + ((y - 32) / 13.4) ** 2 <= 1
            if inside:
                k = min(1.0, (h - y) / 26)
                px[x, y] = mix((40, 44, 74), (10, 10, 20), k) + (255,)
            elif rim:
                px[x, y] = (hi if y < 28 else lo) + (255,)
    if snow:
        for x0, n in ((17, 6), (21, 4), (26, 7), (30, 4)):  # сосульки
            for k in range(n):
                px[x0, 22 + k] = (214, 238, 252, 255)
                if k < n // 2:
                    px[x0 + 1, 22 + k] = (170, 208, 238, 255)
    return im


def things():
    return {
        "cave_mouth": cave_mouth(),
        "glowshroom": art([
            "   ss    ",
            "  sSSs   ",
            " sSSSSs s",
            " ssssss S",
            "   ww  sSs",
            " s ww   w",
            "sSsww   w",
            " w ww   w",
        ], ox=3, oy=7),
        "rune_stone": art([
            "  MMMM  ",
            " MmmmmM ",
            " MmSSmM ",
            " MSmmSM ",
            " MmSSmM ",
            " MmSmmM ",
            " MmmSmM ",
            "MMmmmmMM",
            "MMMMMMMM",
        ], ox=4, oy=6),
        "coffin": art([
            "  bbbbb  ",
            " bnnnnnb ",
            "bnnngnnnb",
            "bnngggnnb",
            "bnnngnnnb",
            "bnnngnnnb",
            " bnnnnnb ",
            " bnnnnnb ",
            "  bnnnb  ",
            "  bbbbb  ",
        ], ox=3, oy=5),
        "urn": art([
            "  kkkk ",
            "  khhk ",
            " khhhhk",
            " khghhk",
            " khhghk",
            " khhhhk",
            "  khhk ",
            "  kkkk ",
        ], ox=4, oy=7),
        "ice_crystal": art([
            "    k    ",
            "   kSk   ",
            "   kSsk  ",
            " k kSsk k",
            "kSkkSskks",
            "kSskSsksc",
            "kSskSskSc",
            " kkkkkkk ",
        ], ox=3, oy=7),
    }


if __name__ == "__main__":
    ts = tiles()
    w = 17
    sheet = Image.new("RGBA", (w * (T + 1), (len(ts) // w + 3) * (T + 1)), (90, 80, 70, 255))
    for i, (_, im) in enumerate(ts + [(k, v) for k, v in things().items()]):
        sheet.alpha_composite(im, (i % w * (T + 1), i // w * (T + 1)))
    sheet.resize((sheet.width * 4, sheet.height * 4), Image.NEAREST).save(sys.argv[1] if len(sys.argv) > 1 else "/tmp/caves.png")
    print(len(ts), "тайлов")
