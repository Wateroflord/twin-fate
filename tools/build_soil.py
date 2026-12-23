"""Живая земля под открытым небом: трава, лес, снег, песок и пустошь — бесшовные узоры 96×96 вместо одного ровного цвета.

Подключает tools/build_tiles.py. Узор режется на 36 клеток (so_<вид>_<номер>), карта берёт клетку по (x % 6, y % 6).
    python3 tools/build_soil.py /tmp/x.png — посмотреть узоры
"""
import math
import random
import sys

from PIL import Image

N = 96
T = 16


def wrap(a, b):
    d = abs(a - b)
    return min(d, N - d)


def field(seed, count, r0, r1):
    """Мягкие пятна, которые сходятся на краях узора."""
    r = random.Random(seed)
    blobs = [(r.uniform(0, N), r.uniform(0, N), r.uniform(r0, r1), r.choice((-1, 1))) for _ in range(count)]
    out = [[0.0] * N for _ in range(N)]
    for y in range(N):
        for x in range(N):
            v = 0.0
            for bx, by, rad, s in blobs:
                dx, dy = wrap(x, bx), wrap(y, by) * 1.35
                d = math.sqrt(dx * dx + dy * dy) / rad
                if d < 1:
                    v += s * (1 - d)
            out[y][x] = v
    return out


def texture(kind):
    base, lo, hi, sprig = {
        # основа (как в наборе), темнее, светлее, травинки
        "grass": ((173, 188, 58), (161, 179, 54), (184, 197, 68), (142, 164, 48)),
        "dgrass": ((116, 163, 52), (105, 151, 49), (127, 173, 60), (88, 134, 44)),
        "snow": ((233, 240, 249), (222, 231, 243), (241, 246, 252), (206, 218, 234)),
        "stone": ((238, 207, 155), (229, 196, 143), (244, 216, 168), (214, 180, 128)),
        "cave": ((144, 119, 94), (133, 109, 86), (155, 130, 104), (118, 96, 76)),
        "dirt_flat": ((168, 112, 74), (156, 102, 67), (179, 123, 83), (138, 90, 60)),
        "water": ((113, 221, 238), (102, 210, 232), (125, 229, 243), (178, 243, 251)),
        "ice": ((184, 220, 229), (174, 211, 223), (196, 229, 236), (222, 242, 248)),
    }[kind]
    f, g = field(kind + "a", 44, 9, 22), field(kind + "b", 100, 3, 7)
    im = Image.new("RGBA", (N, N))
    px = im.load()
    r = random.Random(kind)
    for y in range(N):
        for x in range(N):
            v = f[y][x] + 0.45 * g[y][x] + (0.10 if (x + y) % 2 else -0.10)  # лёгкая «сетка» на границе тонов
            c = hi if v > 0.62 else lo if v < -0.62 else base
            px[x, y] = c + (255,)

    def put(x, y, c):
        px[x % N, y % N] = c + (255,)

    if kind in ("grass", "dgrass"):
        for _ in range(56 if kind == "grass" else 74):  # пучки
            x, y = r.randrange(N), r.randrange(N)
            for dx, dy in r.choice((((0, 0), (0, 1), (2, 1), (2, 0)), ((0, 1), (1, 0), (2, 1)), ((0, 0), (1, 1), (0, 1)))):
                put(x + dx, y + dy, sprig)
            put(x + 1, y - 1, hi)
    elif kind == "snow":
        for _ in range(20):  # позёмка
            x, y, n = r.randrange(N), r.randrange(N), r.randrange(4, 9)
            for i in range(n):
                put(x + i, y + (1 if 1 < i < n - 2 else 0), sprig)
        for _ in range(26):
            put(r.randrange(N), r.randrange(N), (255, 255, 255))
    elif kind == "water":
        for _ in range(22):  # гребешки волн
            x, y, n = r.randrange(N), r.randrange(N), r.randrange(4, 8)
            for i in range(n):
                put(x + i, y - (1 if 0 < i < n - 1 else 0), sprig)
            if r.random() < 0.5:
                for i in range(1, n - 1):
                    put(x + i, y, lo)
    elif kind == "ice":
        for _ in range(9):  # трещины и блики
            x, y = r.randrange(N), r.randrange(N)
            dx = r.choice((-1, 1))
            for i in range(r.randrange(5, 12)):
                put(x, y, sprig)
                x += dx if r.random() < 0.8 else 0
                y += 1 if r.random() < 0.55 else 0
        for _ in range(10):
            x, y = r.randrange(N), r.randrange(N)
            for i in range(r.randrange(3, 6)):
                put(x + i, y - i, hi)
                put(x + i + 1, y - i, hi)
    elif kind == "stone":
        for _ in range(18):  # рябь песка
            x, y, n = r.randrange(N), r.randrange(N), r.randrange(6, 13)
            for i in range(n):
                put(x + i, y + round(math.sin(i * 0.8) * 0.9), sprig)
                put(x + i, y + round(math.sin(i * 0.8) * 0.9) - 1, hi)
    else:
        for _ in range(50):  # камешки и трещинки
            x, y = r.randrange(N), r.randrange(N)
            if r.random() < 0.6:
                put(x, y, hi)
                put(x + 1, y, hi)
                put(x, y + 1, sprig)
                put(x + 1, y + 1, sprig)
            else:
                for i in range(r.randrange(3, 6)):
                    put(x + i, y + (i // 2) * r.choice((0, 1)), sprig)
    return im


KINDS = ("grass", "dgrass", "snow", "stone", "cave", "dirt_flat", "water", "ice")


def tiles():
    out = []
    for k in KINDS:
        im = texture(k)
        for i in range(36):
            x, y = i % 6 * T, i // 6 * T
            out.append((f"so_{k}_{i}", im.crop((x, y, x + T, y + T))))
    return out


if __name__ == "__main__":
    s = Image.new("RGBA", (N * 2 * 4, N * 2 * 2))
    for i, k in enumerate(KINDS):
        im = texture(k)
        for dx in (0, N):
            for dy in (0, N):
                s.paste(im, (i % 4 * N * 2 + dx, i // 4 * N * 2 + dy))
    s.resize((s.width * 3, s.height * 3), Image.NEAREST).save(sys.argv[1] if len(sys.argv) > 1 else "/tmp/soil.png")
