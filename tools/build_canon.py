"""Цвета героев истории — как в тексте: у Рокси синие волосы, у Эрис красные, у Гислен серебряная грива и так далее.
Набор Ninja Adventure красит их по-своему; здесь цвета меняются точь-в-точь по палитре.

    python3 tools/build_canon.py && python3 tools/build_looks.py   (после tools/import_ninja.py; повторный запуск безопасен)
"""
import json
import os

import numpy as np
from PIL import Image

IMG = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "images")

SKIN, SHADE = (246, 198, 152), (212, 142, 106)
MAPS = {
    # Рудеус: светло-каштановые волосы
    "rudeus": {(78, 72, 74): (190, 140, 84), (59, 54, 67): (138, 94, 58), (163, 117, 78): SKIN, (150, 83, 64): SHADE},
    # Рокси: синие косы
    "tutor": {(224, 57, 76): (92, 154, 228), (143, 62, 86): (52, 90, 168)},
    # Эрис: красные волосы, светлый цветок
    "noble_girl": {(78, 72, 74): (216, 60, 56), (59, 54, 67): (150, 32, 48), (163, 117, 78): SKIN, (150, 83, 64): SHADE,
                   (224, 57, 76): (253, 240, 214), (143, 62, 86): (232, 188, 96)},
    "ariel": {(163, 117, 78): SKIN, (150, 83, 64): SHADE},
    # Гислен: серебряная грива, смуглая
    "ghislaine": {(143, 62, 86): (142, 150, 176), (209, 75, 52): (212, 220, 234), (215, 139, 74): (142, 86, 58), (241, 196, 113): (188, 124, 82)},
    # Пол: каштановый
    "father": {(209, 75, 52): (184, 130, 78), (143, 62, 86): (128, 84, 56), (239, 145, 79): SKIN},
    "mother": {(239, 145, 79): SKIN},
    # Сильфи и Фитц: светлая кожа
    "kid_quiet": {(239, 145, 79): SKIN, (209, 75, 52): (222, 122, 98)},
    "fitz": {(239, 145, 79): SKIN, (209, 75, 52): (222, 122, 98)},
    # Орстед: серебряные волосы, золотые глаза
    "orsted": {(215, 139, 74): (138, 148, 178), (241, 196, 113): (200, 208, 228), (209, 75, 52): (252, 204, 72)},
    # Нанахоси: чёрные волосы и белая маска
    "nanahoshi": {(121, 184, 206): (74, 70, 90), (84, 135, 137): (54, 50, 68), (45, 105, 123): (36, 32, 48)},
    # Кисирика: лиловая императрица
    "kishirika": {(95, 113, 96): (140, 88, 184), (78, 72, 74): (88, 50, 126), (59, 54, 67): (58, 30, 88)},
}
# Лилия: из рисунка Эрис — тёмно-каштановые волосы, белый чепец, синее платье с фартуком
MAID_FROM = "noble_girl"
MAID = {(216, 60, 56): (122, 62, 62), (150, 32, 48): (78, 38, 48), (253, 240, 214): (246, 248, 252), (232, 188, 96): (200, 208, 224),
        (241, 196, 113): (240, 242, 248), (215, 139, 74): (74, 88, 134), (141, 151, 127): (54, 64, 104)}
# Клиффу набор не нарисовал волос — красим верх головы
CLIFF_SKIN = {(242, 173, 125), (239, 145, 79), (209, 75, 52), (239, 160, 66)}
CLIFF_HAIR = ((132, 88, 58), (92, 58, 42))


def swap(im, table):
    px = np.array(im)
    src = px[..., :3].copy()
    for a, b in table.items():
        m = (src == np.array(a)).all(-1) & (px[..., 3] > 0)
        px[m, :3] = b
    return Image.fromarray(px)


def cliff_hair(im, depth, back=False):
    """Волосы — всё от макушки на depth пикселей вниз; у вида сзади — почти вся голова."""
    im = im.copy()
    px = im.load()
    w, h = im.size
    ok = lambda x, y: px[x, y][3] and px[x, y][:3] in CLIFF_SKIN
    top = min((y for y in range(h) for x in range(w) if ok(x, y)), default=None)
    if top is None:
        return im
    for y in range(top, min(h, top + depth)):
        xs = [x for x in range(w) if ok(x, y)]
        for x in xs:
            low = y >= top + depth - 1 and not back
            if low and (x * 7 + y) % 3 == 0:
                continue  # рваная чёлка
            dark = px[x, y][:3] in ((239, 145, 79), (209, 75, 52)) or y == top + depth - 1
            px[x, y] = CLIFF_HAIR[1 if dark else 0] + (px[x, y][3],)
    return im


def hero_skin(im, tall):
    """Герой: кожа светлая, как у брата; рыжим остаётся только то, что растёт на голове."""
    from build_looks import hair_mask

    im = im.copy()
    px = im.load()
    if not any(px[x, y][:3] == (239, 145, 79) for y in range(im.height) for x in range(im.width)):
        return im  # уже сделано
    keep = hair_mask(im, tall)
    if im.width == 38:
        keep = {(x, y) for x, y in keep if y < 17 or px[x, y][:3] == (150, 83, 64) or (x < 8 and y < 23)}
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[:3] == (239, 145, 79):
                px[x, y] = SKIN + (c[3],)
            elif c[:3] == (209, 75, 52) and (x, y) not in keep:
                px[x, y] = SHADE + (c[3],)
    return im


def main():
    man = json.load(open(os.path.join(IMG, "sprites.json"), encoding="utf-8"))
    chars = Image.open(os.path.join(IMG, "chars.png")).convert("RGBA")
    faces = Image.open(os.path.join(IMG, "faces.png")).convert("RGBA")

    def face_box(name):
        i = man["faces"].get(name, man["mobFaces"].get(name))
        return None if i is None else ((i % 16) * 38, (i // 16) * 38, (i % 16) * 38 + 38, (i // 16) * 38 + 38)

    for name, table in MAPS.items():
        r = man["chars"][name]
        box = (0, r * 16, chars.width, r * 16 + 16)
        chars.paste(swap(chars.crop(box), table), box[:2])
        fb = face_box(name)
        if fb:
            faces.paste(swap(faces.crop(fb), table), fb[:2])
    # Лилия
    src, dst = man["chars"][MAID_FROM], man["chars"]["maid"]
    chars.paste(swap(chars.crop((0, src * 16, chars.width, src * 16 + 16)), MAID), (0, dst * 16))
    faces.paste(swap(faces.crop(face_box(MAID_FROM)), MAID), face_box("maid")[:2])
    # герой
    r = man["chars"]["hero"]
    for f in range(chars.width // 16):
        cell = chars.crop((f * 16, r * 16, f * 16 + 16, r * 16 + 16))
        chars.paste(hero_skin(cell, 3), (f * 16, r * 16))
    faces.paste(hero_skin(faces.crop(face_box("hero")), 4), face_box("hero")[:2])
    r = man["chars"]["cliff"]
    mark = CLIFF_HAIR[0]
    row = chars.crop((0, r * 16, chars.width, r * 16 + 16))
    if not (np.array(row)[..., :3] == np.array(mark)).all(-1).any():  # ещё не красили
        for f in range(chars.width // 16):
            cell = row.crop((f * 16, 0, f * 16 + 16, 16))
            d = f // 4 if f < 16 else f - 16  # вниз, влево, вправо, вверх
            chars.paste(cliff_hair(cell, 8 if d == 3 else 4, d == 3), (f * 16, r * 16))
        fb = face_box("cliff")
        faces.paste(cliff_hair(faces.crop(fb), 9), fb[:2])
    light = {(239, 145, 79): SKIN, (209, 75, 52): SHADE}
    box = (0, r * 16, chars.width, r * 16 + 16)
    chars.paste(swap(chars.crop(box), light), box[:2])
    faces.paste(swap(faces.crop(face_box("cliff")), light), face_box("cliff")[:2])
    chars.save(os.path.join(IMG, "chars.png"))
    faces.save(os.path.join(IMG, "faces.png"))
    print("перекрашено:", len(MAPS) + 1)


if __name__ == "__main__":
    main()
