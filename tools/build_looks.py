"""Внешность героя: шесть причёсок. Перекрашивает волосы у спрайта и портрета 'hero' → 'hero_1'…'hero_5'.

    python3 tools/build_looks.py   (повторный запуск безопасен; список — lib/core/looks.dart)
"""
import json
import os
from collections import deque

from PIL import Image

IMG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "images")
RED, BROWN = (209, 75, 52), (150, 83, 64)
LOOKS = [  # светлый и тёмный тон волос
    ((92, 88, 104), (56, 52, 70)),      # чёрные
    ((244, 206, 104), (190, 136, 62)),  # золотые
    ((222, 230, 240), (142, 152, 176)),  # серебряные
    ((84, 138, 220), (52, 80, 156)),    # синие
    ((112, 190, 96), (58, 122, 72)),    # зелёные
]


def hair_mask(im, tall):
    """Волосы — рыжие и бурые пиксели, связанные с макушкой."""
    w, h = im.size
    px = im.load()
    ok = lambda x, y: px[x, y][3] and px[x, y][:3] in (RED, BROWN)
    top = min((y for y in range(h) for x in range(w) if ok(x, y)), default=None)
    if top is None:
        return set()
    seen = {(x, y) for y in range(top, min(h, top + tall)) for x in range(w) if ok(x, y)}
    q = deque(seen)
    while q:
        x, y = q.popleft()
        for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            a, b = x + dx, y + dy
            if 0 <= a < w and 0 <= b < h and (a, b) not in seen and ok(a, b):
                seen.add((a, b))
                q.append((a, b))
    return seen


def recolor(im, mask, look):
    im = im.copy()
    px = im.load()
    for x, y in mask:
        c = px[x, y]
        px[x, y] = (look[0] if c[:3] == RED else look[1]) + (c[3],)
    return im


def main():
    path = os.path.join(IMG, "sprites.json")
    man = json.load(open(path, encoding="utf-8"))
    chars = Image.open(os.path.join(IMG, "chars.png")).convert("RGBA")
    faces = Image.open(os.path.join(IMG, "faces.png")).convert("RGBA")
    row = man["chars"]["hero"]
    fi = man["faces"]["hero"]
    face = faces.crop(((fi % 16) * 38, (fi // 16) * 38, (fi % 16) * 38 + 38, (fi // 16) * 38 + 38))
    fmask = hair_mask(face, 4)
    # на портрете кожа в тени тоже рыжая: ниже глаз и правее виска волосы — только бурые
    fp = face.load()
    fmask = {(x, y) for x, y in fmask if y < 17 or fp[x, y][:3] == BROWN or (x < 8 and y < 23)}
    for k, look in enumerate(LOOKS, 1):
        name = f"hero_{k}"
        r = man["chars"].get(name)
        if r is None:
            r = chars.height // 16
            man["chars"][name] = r
            big = Image.new("RGBA", (chars.width, (r + 1) * 16))
            big.paste(chars, (0, 0))
            chars = big
        for f in range(chars.width // 16):
            cell = chars.crop((f * 16, row * 16, f * 16 + 16, row * 16 + 16))
            mask = hair_mask(cell, 3)
            chars.paste(recolor(cell, mask, look), (f * 16, r * 16))
        i = man["faces"].get(name)
        if i is None:
            i = max(list(man["faces"].values()) + list(man["mobFaces"].values())) + 1
            man["faces"][name] = i
            need = (i // 16 + 1) * 38
            if need > faces.height:
                big = Image.new("RGBA", (faces.width, need))
                big.paste(faces, (0, 0))
                faces = big
        faces.paste(recolor(face, fmask, look), ((i % 16) * 38, (i // 16) * 38))
    chars.save(os.path.join(IMG, "chars.png"))
    faces.save(os.path.join(IMG, "faces.png"))
    json.dump(man, open(path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
    print("причёсок:", len(LOOKS))


if __name__ == "__main__":
    main()
