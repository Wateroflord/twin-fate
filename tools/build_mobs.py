"""Вожак стаи: крупный серый волк со шрамом вместо чужого зверя из набора.

    python3 tools/build_mobs.py   — правит строку pack_leader в mobs.png и портрет в faces.png (повторный запуск безопасен)
"""
import json
import os

from PIL import Image

IMG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "images")
man = json.load(open(os.path.join(IMG, "sprites.json"), encoding="utf-8"))
mobs = Image.open(os.path.join(IMG, "mobs.png")).convert("RGBA")
faces = Image.open(os.path.join(IMG, "faces.png")).convert("RGBA")
W, L = man["mobs"]["wolf"], man["mobs"]["pack_leader"]


def lum(c):
    return (c[0] * 3 + c[1] * 6 + c[2]) / 10


RAMP = [(20, 22, 32), (52, 58, 78), (92, 100, 124), (142, 150, 172), (196, 202, 216), (236, 240, 246)]


def tone(c):
    k = min(0.999, max(0.0, lum(c) / 255)) * (len(RAMP) - 1)
    i = int(k)
    a, b = RAMP[i], RAMP[min(i + 1, len(RAMP) - 1)]
    return tuple(round(a[j] + (b[j] - a[j]) * (k - i)) for j in range(3))


# --- спрайт: волк в полтора раза крупнее
for f in range(16):
    cell = mobs.crop((f * 32, W * 32, f * 32 + 32, W * 32 + 32))
    box = cell.getbbox()
    out = Image.new("RGBA", (32, 32))
    if box:
        part = cell.crop(box)
        k = min(1.5, 30 / part.width, 30 / part.height)
        big = part.resize((round(part.width * k), round(part.height * k)), Image.NEAREST)
        px = big.load()
        lums = [lum(px[x, y]) for y in range(big.height) for x in range(big.width) if px[x, y][3]]
        lo, hi = min(lums), max(lums)
        for y in range(big.height):
            for x in range(big.width):
                r, g, b, a = px[x, y]
                if not a:
                    continue
                v = (lum((r, g, b)) - lo) / max(1, hi - lo)
                # холка седая, лапы тёмные
                shade = v * 0.62 + (0.26 if y < big.height * 0.34 and v > 0.15 else 0)
                px[x, y] = tone((round(shade * 255),) * 3) + (a,)
        cx = (box[0] + box[2]) / 2
        out.paste(big, (round(max(0, min(32 - big.width, cx - big.width / 2))), 31 - big.height), big)
    mobs.paste(Image.new("RGBA", (32, 32)), (f * 32, L * 32))
    mobs.paste(out, (f * 32, L * 32), out)
mobs.save(os.path.join(IMG, "mobs.png"))

# --- портрет: серый, с красным глазом и шрамом
wi, li = man["mobFaces"]["wolf"], man["mobFaces"]["pack_leader"]
face = faces.crop(((wi % 16) * 38, (wi // 16) * 38, (wi % 16) * 38 + 38, (wi // 16) * 38 + 38)).copy()
px = face.load()
bg = px[1, 1]
for y in range(38):
    for x in range(38):
        r, g, b, a = px[x, y]
        if not a or (r, g, b) == bg[:3]:
            continue
        v = lum((r, g, b)) / 255
        px[x, y] = tone((round(v * 0.60 * 255),) * 3) + (a,)
faces.paste(face, ((li % 16) * 38, (li // 16) * 38))
fp = faces.load()
ox, oy = (li % 16) * 38, (li // 16) * 38
dark = [(x, y) for y in range(10, 24) for x in range(4, 24) if lum(fp[ox + x, oy + y]) < 40 and fp[ox + x, oy + y][:3] != bg[:3]]
print("тёмные точки морды:", dark[:12])
for i in range(9):  # шрам через глаз
    fp[ox + 15 + i // 2, oy + 9 + i] = (214, 96, 92, 255)
faces.save(os.path.join(IMG, "faces.png"))
print("вожак готов")
