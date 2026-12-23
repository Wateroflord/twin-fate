"""Иконка приложения: близнецы на фоне двух лун. python3 tools/build_app_icon.py"""
import json
import math
import os
import random

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IMG = os.path.join(ROOT, "assets", "images")
N, PX = 96, 10
man = json.load(open(os.path.join(IMG, "sprites.json"), encoding="utf-8"))
faces = Image.open(os.path.join(IMG, "faces.png")).convert("RGBA")


def face(name, flip=False):
    i = man["faces"][name]
    f = faces.crop(((i % 16) * 38, (i // 16) * 38, (i % 16) * 38 + 38, (i // 16) * 38 + 38))
    px = f.load()
    bg = px[1, 1][:3]
    todo = [(x, y) for x in range(38) for y in range(38) if (y == 0 or x in (0, 37)) and px[x, y][:3] == bg]
    seen = set(todo)
    while todo:
        x, y = todo.pop()
        px[x, y] = (0, 0, 0, 0)
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = x + dx, y + dy
            if 0 <= a < 38 and 0 <= b < 38 and (a, b) not in seen and px[a, b][:3] == bg:
                seen.add((a, b))
                todo.append((a, b))
    return f.transpose(Image.FLIP_LEFT_RIGHT) if flip else f


im = Image.new("RGBA", (N, N))
p = im.load()
sky = [(20, 18, 54), (44, 34, 92), (92, 54, 124), (168, 84, 120), (232, 134, 104), (250, 190, 120)]
for y in range(N):
    k = y / N * (len(sky) - 1)
    c = sky[min(len(sky) - 1, int(k + (0.5 if (y % 2) else 0.2)))]
    for x in range(N):
        p[x, y] = c + (255,)
rnd = random.Random(7)
for _ in range(46):
    x, y = rnd.randrange(N), rnd.randrange(44)
    p[x, y] = (255, 250, 230, 255)
for cx, cy, r, col, dark in ((61, 27, 13, (250, 236, 186), (228, 206, 146)), (33, 23, 7, (176, 210, 250), (138, 172, 226))):
    for y in range(N):
        for x in range(N):
            d = math.hypot(x - cx, y - cy)
            if d <= r:
                p[x, y] = (dark if math.hypot(x - cx + r * .3, y - cy - r * .25) > r * .95 else col) + (255,)
            elif d <= r + 3:
                a = p[x, y]
                p[x, y] = tuple(int(a[i] + (col[i] - a[i]) * .22) for i in range(3)) + (255,)
for y in range(N):  # холмы
    for x in range(N):
        if y > 72 + 4 * math.sin(x / 9) + 2 * math.sin(x / 4):
            p[x, y] = (46, 40, 84, 255)


def stamp(f, x0, y0):
    q = f.load()
    for ring in (2, 1):
        for y in range(38):
            for x in range(38):
                if q[x, y][3]:
                    for dx in range(-ring, ring + 1):
                        for dy in range(-ring, ring + 1):
                            a, b = x0 + x + dx, y0 + y + dy
                            if 0 <= a < N and 0 <= b < N:
                                p[a, b] = (255, 244, 214, 255) if ring == 2 else (20, 24, 32, 255)
    for y in range(38):
        for x in range(38):
            if q[x, y][3] and 0 <= x0 + x < N and 0 <= y0 + y < N:
                p[x0 + x, y0 + y] = q[x, y]
    # плечи до низа иконки
    for x in range(38):
        if q[x, 37][3]:
            for b in range(y0 + 38, N):
                if 0 <= x0 + x < N:
                    p[x0 + x, b] = q[x, 37]


stamp(face("rudeus"), 46, 48)
stamp(face("hero"), 13, 46)
im.resize((N * PX, N * PX), Image.NEAREST).convert("RGB").save(os.path.join(ROOT, "assets", "icon", "icon.png"))
