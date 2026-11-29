"""Строит карты Mushoku: Twin Fate.

Запуск: python3 tools/build_maps.py
Пишет assets/maps/<id>.json: {"id", "w", "h", "rows": [...строки тайлов...],
"points": {"имя": [x, y]}, "rects": {"имя": [x, y, w, h]}, "decor": [{"kind", "x", "y"}]}
и картинки-превью в docs/maps/<id>.png.

Символы тайлов — в assets/images/sprites.json (их рисует tools/gen_assets.py).
Точки (points) — места для NPC, дверей, сундуков, спавна монстров. Игра ссылается на них по имени
(lib/content/world.dart), поэтому координаты можно менять здесь, не трогая код игры.
"""
import json
import os
import random

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "maps")
DOCS = os.path.join(ROOT, "docs", "maps")


class Grid:
    def __init__(self, mid, w, h, fill="."):
        self.id = mid
        self.w, self.h = w, h
        self.g = [[fill] * w for _ in range(h)]
        self.points = {}
        self.rects = {}
        self.decor = []

    def set(self, x, y, ch):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.g[y][x] = ch

    def get(self, x, y):
        return self.g[y][x] if 0 <= x < self.w and 0 <= y < self.h else " "

    def rect(self, x, y, w, h, ch):
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                self.set(xx, yy, ch)

    def frame(self, x, y, w, h, ch, gaps=()):
        for xx in range(x, x + w):
            for yy in (y, y + h - 1):
                if (xx, yy) not in gaps:
                    self.set(xx, yy, ch)
        for yy in range(y, y + h):
            for xx in (x, x + w - 1):
                if (xx, yy) not in gaps:
                    self.set(xx, yy, ch)

    def hline(self, x1, x2, y, ch, width=1):
        for x in range(min(x1, x2), max(x1, x2) + 1):
            for d in range(width):
                self.set(x, y + d, ch)

    def vline(self, x, y1, y2, ch, width=1):
        for y in range(min(y1, y2), max(y1, y2) + 1):
            for d in range(width):
                self.set(x + d, y, ch)

    def scatter(self, ch, density, seed, on=(".",), area=None):
        rnd = random.Random(seed)
        x0, y0, w, h = area or (0, 0, self.w, self.h)
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                if self.get(x, y) in on and rnd.random() < density:
                    self.set(x, y, ch)

    def blob(self, cx, cy, r, ch, seed, on=None):
        rnd = random.Random(seed)
        for y in range(cy - r - 1, cy + r + 2):
            for x in range(cx - r - 1, cx + r + 2):
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d <= r - 0.3 + rnd.random() * 0.9 and (on is None or self.get(x, y) in on):
                    self.set(x, y, ch)

    def house(self, x, y, w, h, roof="R", door=None, windows=True):
        """Дом: сверху крыша (h-2 строк), снизу 2 строки стены. door — смещение двери по x. Возвращает (x, y) двери."""
        self.rect(x, y, w, h - 2, roof)
        self.rect(x, y + h - 2, w, 2, "H")
        if windows:
            for xx in range(x + 1, x + w - 1, 3):
                self.set(xx, y + h - 2, "W")
        dx = x + (door if door is not None else w // 2)
        self.set(dx, y + h - 1, "D")
        self.set(dx, y + h - 2, "H")
        return dx, y + h - 1

    def point(self, name, x, y):
        self.points[name] = [x, y]

    def make_points_walkable(self, solid, base):
        """NPC и монстры должны стоять на проходимых клетках (объекты вроде сундуков — нет)."""
        objects = ("chest", "sign", "shelf", "counter", "board", "well", "dummy", "bed", "fire", "door", "tree_hill_x")
        for name, (x, y) in self.points.items():
            if any(o in name for o in objects):
                continue
            if self.get(x, y) in solid:
                self.set(x, y, base)

    def area(self, name, x, y, w, h):
        self.rects[name] = [x, y, w, h]

    def tree_border(self, thick=2, ch="T", gaps=()):
        for y in range(self.h):
            for x in range(self.w):
                if (x < thick or y < thick or x >= self.w - thick or y >= self.h - thick) and (x, y) not in gaps:
                    self.set(x, y, ch)

    def save(self):
        os.makedirs(OUT, exist_ok=True)
        with open(os.path.join(ROOT, "assets", "images", "sprites.json"), encoding="utf-8") as f:
            tiles = json.load(f)["tiles"]
        solid = {ch for ch, t in tiles.items() if t["solid"]}
        base = {"forest": "G", "roa": "="}.get(self.id, ".")
        if self.id not in ("greyrat_house", "buena_store", "buena_elder", "guild", "roa_inn"):
            self.make_points_walkable(solid, base)
        data = {
            "id": self.id,
            "w": self.w,
            "h": self.h,
            "rows": ["".join(r) for r in self.g],
            "points": self.points,
            "rects": self.rects,
            "decor": self.decor,
        }
        with open(os.path.join(OUT, self.id + ".json"), "w", encoding="utf-8") as f:
            json.dump(data, f, ensure_ascii=False, indent=0)
        return data


def gaps_rect(x, y, w, h):
    return {(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)}


# ------------------------------------------------------------------ Буэна

def buena():
    g = Grid("buena", 64, 48)
    g.scatter(",", 0.18, 1)
    g.scatter('"', 0.03, 2)
    # дороги: главная (запад-восток) и к лесу (север-юг)
    g.hline(10, 63, 20, ":", 2)
    g.vline(27, 14, 47, ":", 2)
    # река с двумя мостами
    for y in range(0, 48):
        x = 46 + (1 if 14 < y < 30 else 0)
        g.set(x, y, "~")
        g.set(x + 1, y, "~")
        g.set(x - 1, y, "_") if g.get(x - 1, y) != ":" else None
        g.set(x + 2, y, "_") if g.get(x + 2, y) != ":" else None
    for x in range(45, 50):
        for y in (20, 21):
            g.set(x, y, "B" if g.get(x, y) == "~" else ":")
    for x in range(45, 50):
        g.set(x, 40, "B" if g.get(x, 40) == "~" else ":")
    g.hline(28, 44, 40, ":")
    g.hline(50, 56, 40, ":")
    # граница — лес, выходы на юг (в лес) и на восток (дорога в Роа)
    gaps = gaps_rect(27, 46, 2, 2) | gaps_rect(62, 20, 2, 2) | gaps_rect(46, 0, 3, 2) | gaps_rect(46, 46, 3, 2)
    g.tree_border(2, "T", gaps)
    for x in range(0, 64):
        for y in (44, 45):
            if g.get(x, y) not in ("~", ":", "_"):
                g.set(x, y, "Y" if (x * 7 + y) % 3 else "T")
    for (x, y) in gaps_rect(46, 0, 3, 2) | gaps_rect(46, 46, 3, 2):
        g.set(x, y, "~")

    # --- дом Грейратов с двором
    g.frame(4, 3, 20, 15, "f", gaps=gaps_rect(12, 17, 3, 1))
    g.rect(5, 4, 18, 13, ".")
    g.scatter('"', 0.06, 3, area=(5, 4, 18, 13))
    dx, dy = g.house(7, 4, 12, 7, "R", door=6)
    g.vline(dx, dy + 1, 19, ":")
    g.vline(dx + 1, 17, 19, ":")
    g.set(dx, 17, ":")
    g.set(dx + 1, 17, ":")
    g.set(dx + 2, 17, ":")
    g.point("greyrat_door", dx, dy)
    g.point("greyrat_front", dx, dy + 1)
    g.set(20, 13, "d")
    g.set(21, 13, "d")
    g.point("yard_dummy", 20, 13)
    g.point("yard_paul", 18, 14)
    g.point("yard_gate", 13, 17)
    g.area("yard", 5, 4, 18, 13)
    g.area("yard_gate_zone", 12, 17, 3, 1)
    g.set(6, 15, "t")
    g.set(5, 10, "t")
    g.set(22, 5, "T")

    # --- дома деревни
    d = g.house(31, 10, 7, 6, "R", door=3)
    g.point("elder_door", *d)
    g.point("elder_front", d[0], d[1] + 1)
    g.vline(d[0], d[1] + 1, 19, ":")
    d = g.house(17, 24, 7, 6, "R", door=4)
    g.point("store_door", *d)
    g.point("store_front", d[0], d[1] + 1)
    g.hline(d[0], 27, d[1] + 1, ":")
    g.set(d[0] - 1, d[1] + 1, "y")
    g.point("store_sign", d[0] - 1, d[1] + 1)
    d = g.house(32, 25, 6, 5, "R", door=2)
    g.point("house3_door", *d)
    d = g.house(36, 34, 6, 5, "R", door=2)
    g.point("house4_door", *d)
    d = g.house(10, 23, 5, 5, "R", door=2)
    g.point("house5_door", *d)
    # колодец и площадь
    g.rect(29, 22, 5, 5, ":")
    g.set(31, 24, "u")
    g.point("well", 31, 24)
    g.point("square", 30, 23)
    g.set(33, 22, "y")
    g.point("square_sign", 33, 22)

    # --- поля
    g.frame(3, 32, 16, 11, "f", gaps=gaps_rect(18, 36, 1, 2))
    g.rect(4, 33, 14, 9, "w")
    g.point("field_west", 19, 37)
    g.frame(50, 30, 12, 10, "f", gaps=gaps_rect(55, 39, 2, 1))
    g.rect(51, 31, 10, 8, "w")
    g.point("field_east", 55, 40)
    g.area("field_east_area", 50, 30, 12, 11)

    # --- холм с большим деревом (у Сильфи)
    g.blob(56, 9, 6, '"', 4, on=(".", ","))
    g.rect(55, 8, 3, 3, "L")
    g.decor.append({"kind": "bigtree", "x": 55, "y": 8})
    g.vline(56, 11, 19, ":")
    g.point("tree_hill", 56, 12)
    g.point("tree_left", 53, 12)
    g.point("tree_right", 59, 11)
    g.area("tree_area", 50, 4, 12, 12)
    g.point("bully1", 54, 13)
    g.point("bully2", 58, 13)
    g.point("bully3", 56, 14)
    g.point("sylphie_spot", 56, 12)

    # --- выходы
    g.point("exit_forest", 27, 46)
    g.point("from_forest", 27, 44)
    g.point("exit_road", 63, 20)
    g.point("from_road", 61, 20)
    g.area("exit_forest_zone", 26, 46, 4, 2)
    g.area("exit_road_zone", 62, 19, 2, 4)
    # жители
    g.point("villager1", 29, 21)
    g.point("villager2", 24, 31)
    g.point("farmer", 12, 31)
    g.point("old_woman", 38, 31)
    g.point("kid_b", 35, 22)
    g.point("store_keeper", 20, 31)
    g.point("riverside", 43, 12)
    g.point("chest_river", 43, 6)
    g.set(43, 6, "c")
    g.scatter("t", 0.02, 5)
    g.scatter("o", 0.008, 6)
    return g.save()


# ------------------------------------------------------------------ интерьеры

def interior(mid, rows, points, rects=None):
    h = len(rows)
    w = max(len(r) for r in rows)
    g = Grid(mid, w, h)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r.ljust(w, "#")):
            g.set(x, y, ch)
    for k, v in points.items():
        g.point(k, *v)
    for k, v in (rects or {}).items():
        g.area(k, *v)
    return g.save()


def greyrat_house():
    rows = [
        "######################",
        "#kkkk#######kk###kkk##",
        "#----#-----##----#---F#",
        "#b-b-#-----x#----#----#",
        "#----#--m--x#-x--#--b-#",
        "#c---------x#-hk-#----#",
        "##-###-mmm--#----###-##",
        "#F---#-mmm---------p--#",
        "#-xx-#-mmm------------#",
        "#-hh----mmm-----xxx---#",
        "#----#-p--------hhh---#",
        "###########EE##########",
    ]
    return interior("greyrat_house", rows, {
        "entry": (11, 10), "exit_l": (11, 11), "exit_r": (12, 11),
        "bed_hero": (1, 3), "bed_rudeus": (3, 3), "chest_room": (1, 5),
        "study_shelf": (12, 1), "study_table": (14, 4), "study_roxy": (16, 3), "study_shelf2": (15, 5),
        "kitchen": (2, 7), "lilia": (3, 9), "zenith": (9, 8), "paul": (17, 8),
        "parents_bed": (20, 4), "sisters": (19, 4), "rudeus_spot": (4, 4), "hero_wake": (2, 4),
        "fireplace": (1, 7), "family_table": (17, 9), "zenith_room": (19, 3),
    }, {"study": (13, 2, 4, 4)})


def buena_store():
    rows = [
        "################",
        "#kk#pnnnnnp#kkk#",
        "#--#---------#-#",
        "#CC#---------#C#",
        "#-------------C#",
        "#-xx---mmm-----#",
        "#-hh---mmm-----#",
        "#######EE#######",
    ]
    return interior("buena_store", rows, {"entry": (7, 6), "exit_l": (7, 7), "exit_r": (8, 7), "keeper": (8, 2), "counter": (8, 1)})


def buena_elder():
    rows = [
        "##############",
        "#kk#F#####kkp#",
        "#----#--------#",
        "#b---#--xxx---#",
        "#----#--hhh---#",
        "#-c----------p#",
        "#######EE######",
    ]
    return interior("buena_elder", rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "elder": (9, 2), "shelf": (2, 1)})


def guild():
    rows = [
        "########################",
        "#kk##q###nnnnnnnn###q#kk#",
        "#----------------------#",
        "#-xx---xx-----------CC-#",
        "#-hh---hh------xx------#",
        "#--------mmmm--hh--xx--#",
        "#-xx-----mmmm------hh--#",
        "#-hh-----mmmm----------#",
        "#-------------------p--#",
        "##########EE############",
    ]
    return interior("guild", rows, {
        "entry": (10, 8), "exit_l": (10, 9), "exit_r": (11, 9),
        "clerk": (12, 2), "counter": (12, 1), "board": (5, 1), "board2": (20, 1),
        "adv1": (3, 2), "adv2": (17, 4), "adv3": (8, 7), "beast": (21, 6),
    })


def roa_inn():
    rows = [
        "##################",
        "#kk#nnnn#b-b-b-b-#",
        "#---------------##",
        "#-xx---------p---#",
        "#-hh------mm-----#",
        "#F--------mm-----#",
        "########EE########",
    ]
    return interior("roa_inn", rows, {"entry": (8, 5), "exit_l": (8, 6), "exit_r": (9, 6), "keeper": (6, 2), "beds": (11, 2)})


# ------------------------------------------------------------------ лес

def forest():
    g = Grid("forest", 56, 44, "G")
    g.scatter(".", 0.25, 11, on=("G",))
    g.scatter("Y", 0.10, 12, on=("G", "."))
    g.scatter("T", 0.05, 13, on=("G", "."))
    for i, (cx, cy, r) in enumerate([(10, 10, 5), (40, 8, 6), (8, 32, 6), (22, 38, 4), (48, 22, 5), (32, 20, 3)]):
        g.blob(cx, cy, r, "Y", 20 + i)
    # тропы
    path = [(27, 0), (27, 6), (20, 12), (20, 20), (28, 26), (40, 30), (46, 36)]
    for (x1, y1), (x2, y2) in zip(path, path[1:]):
        steps = max(abs(x2 - x1), abs(y2 - y1))
        for s in range(steps + 1):
            x = round(x1 + (x2 - x1) * s / steps)
            y = round(y1 + (y2 - y1) * s / steps)
            g.set(x, y, ":")
            g.set(x + 1, y, ":")
    side = [(20, 18), (10, 22), (6, 24)]
    for (x1, y1), (x2, y2) in zip(side, side[1:]):
        steps = max(abs(x2 - x1), abs(y2 - y1))
        for s in range(steps + 1):
            g.set(round(x1 + (x2 - x1) * s / steps), round(y1 + (y2 - y1) * s / steps), ":")
    # поляны
    g.blob(20, 16, 4, ".", 31, on=("G", "Y", "T", ","))
    g.scatter('"', 0.2, 32, area=(16, 12, 9, 9))
    g.blob(6, 24, 3, '"', 33, on=("G", "Y", "T", "."))
    g.blob(46, 36, 5, ".", 34, on=("G", "Y", "T"))
    g.blob(36, 12, 3, "~", 35)
    g.blob(36, 12, 4, "_", 36, on=("G", ".", "Y", "T"))
    g.blob(36, 12, 3, "~", 35)
    g.scatter("o", 0.02, 37, on=("G", "."))
    g.tree_border(2, "Y", gaps_rect(27, 0, 2, 2))
    for (x, y) in gaps_rect(27, 0, 2, 3):
        g.set(x, y, ":")
    g.point("entry", 27, 2)
    g.point("exit", 27, 0)
    g.area("exit_zone", 26, 0, 4, 1)
    g.point("clearing", 20, 16)
    g.point("herb1", 6, 24)
    g.point("herb2", 17, 13)
    g.point("herb3", 39, 15)
    g.point("herb4", 44, 33)
    g.point("herb5", 24, 18)
    g.point("pond", 36, 15)
    g.point("chest_deep", 50, 38)
    g.set(50, 38, "c")
    g.point("boss", 46, 35)
    g.area("boss_area", 41, 31, 11, 10)
    g.point("wolf1", 22, 9)
    g.point("wolf2", 14, 22)
    g.point("wolf3", 30, 26)
    g.point("rabbit1", 18, 18)
    g.point("rabbit2", 8, 26)
    g.point("boar1", 40, 26)
    g.point("boar2", 26, 34)
    g.point("slime1", 33, 15)
    g.point("treant1", 12, 36)
    g.point("sign", 29, 4)
    g.set(29, 4, "y")
    return g.save()


# ------------------------------------------------------------------ дорога в Роа

def road():
    g = Grid("road", 64, 22)
    g.scatter(",", 0.2, 41)
    g.scatter('"', 0.03, 42)
    g.hline(0, 63, 10, ":", 2)
    g.tree_border(2, "T", gaps_rect(0, 10, 2, 2) | gaps_rect(62, 10, 2, 2))
    g.scatter("T", 0.06, 43)
    g.scatter("t", 0.03, 44)
    g.scatter("o", 0.015, 45)
    for x in range(64):
        for y in (10, 11):
            g.set(x, y, ":")
    g.blob(20, 5, 3, "~", 46)
    g.blob(44, 16, 3, "w", 47)
    g.set(32, 8, "y")
    g.point("sign", 32, 8)
    g.point("from_buena", 2, 10)
    g.point("exit_west", 0, 10)
    g.point("from_roa", 61, 10)
    g.point("exit_east", 63, 10)
    g.area("exit_west_zone", 0, 9, 1, 4)
    g.area("exit_east_zone", 63, 9, 1, 4)
    g.point("bandit1", 38, 9)
    g.point("bandit2", 52, 12)
    g.point("boar1", 44, 15)
    g.point("wolf1", 14, 15)
    g.point("merchant", 30, 12)
    g.point("camp", 30, 13)
    return g.save()


# ------------------------------------------------------------------ Роа

def roa():
    g = Grid("roa", 56, 44, "=")
    g.scatter(".", 0.0, 51)
    # стены
    g.frame(0, 0, 56, 44, "S", gaps=gaps_rect(0, 21, 1, 2))
    g.frame(1, 1, 54, 42, "S", gaps=gaps_rect(1, 21, 1, 2))
    g.set(0, 21, "g")
    g.set(0, 22, "g")
    g.set(1, 21, "g")
    g.set(1, 22, "g")
    # зелень
    g.rect(2, 2, 52, 2, ".")
    g.scatter("T", 0.3, 52, on=("."))
    # гильдия
    d = g.house(6, 5, 12, 7, "Q", door=6)
    g.point("guild_door", *d)
    g.point("guild_front", d[0], d[1] + 1)
    g.set(d[0] - 2, d[1], "y")
    g.point("guild_sign", d[0] - 2, d[1])
    # таверна-гостиница
    d = g.house(34, 5, 10, 6, "R", door=5)
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    g.set(d[0] + 2, d[1], "y")
    g.point("inn_sign", d[0] + 2, d[1])
    # дома
    for i, (x, y, w, h) in enumerate([(22, 5, 7, 5), (46, 5, 7, 6), (5, 29, 8, 5), (15, 31, 6, 5), (24, 33, 7, 5)]):
        d = g.house(x, y, w, h, "Q" if i % 2 else "R", door=w // 2)
        g.point(f"house{i}_door", *d)
    # площадь с фонтаном
    g.rect(22, 17, 11, 9, "+")
    g.rect(26, 19, 2, 2, "O")
    g.decor.append({"kind": "fountain", "x": 26, "y": 19})
    g.point("fountain", 27, 22)
    g.point("plaza", 24, 21)
    # рынок
    for x in range(8, 20, 3):
        g.set(x, 17, "M")
        g.set(x, 24, "M")
    g.set(20, 18, "C")
    g.set(20, 19, "C")
    g.point("market1", 9, 18)
    g.point("market2", 12, 23)
    g.point("market3", 15, 18)
    # поместье Бореас (закрыто в первой версии)
    g.frame(36, 26, 18, 16, "S", gaps=gaps_rect(44, 26, 2, 1))
    g.rect(37, 27, 16, 14, ".")
    g.scatter('"', 0.15, 53, area=(37, 27, 16, 14))
    g.house(39, 29, 12, 8, "Q", door=6)
    g.set(44, 26, "g")
    g.set(45, 26, "g")
    g.point("mansion_gate", 44, 25)
    g.point("mansion_guard1", 43, 25)
    g.point("mansion_guard2", 46, 25)
    g.area("mansion_gate_zone", 44, 26, 2, 1)
    g.point("entry", 3, 21)
    g.point("exit_west", 0, 21)
    g.area("exit_west_zone", 0, 21, 1, 2)
    g.point("guard_gate", 3, 19)
    g.point("townsman1", 30, 14)
    g.point("townsman2", 18, 28)
    g.point("bard", 31, 23)
    g.scatter("C", 0.004, 54, on=("=",))
    # зелёные островки вдоль улиц
    for (x, y, w, h) in [(30, 12, 3, 2), (4, 13, 3, 3), (48, 14, 4, 3), (8, 37, 4, 3), (33, 30, 2, 6)]:
        g.rect(x, y, w, h, ".")
        g.set(x + w // 2, y + h // 2, "T")
    return g.save()


# ------------------------------------------------------------------ превью

def preview(data, manifest, tiles_img, decor_img):
    t = manifest["tile"]
    per = manifest["tilesPerRow"]
    im = Image.new("RGBA", (data["w"] * t, data["h"] * t))
    for y, row in enumerate(data["rows"]):
        for x, ch in enumerate(row):
            i = manifest["tiles"][ch]["i"]
            tile = tiles_img.crop(((i % per) * t, (i // per) * t, (i % per + 1) * t, (i // per + 1) * t))
            im.paste(tile, (x * t, y * t))
    for d in data["decor"]:
        sx, sy, sw, sh = manifest["decor"][d["kind"]]
        part = decor_img.crop((sx, sy, sx + sw, sy + sh))
        im.alpha_composite(part, (d["x"] * t, d["y"] * t))
    os.makedirs(DOCS, exist_ok=True)
    im.save(os.path.join(DOCS, data["id"] + ".png"))


def main():
    maps = [buena(), greyrat_house(), buena_store(), buena_elder(), guild(), roa_inn(), forest(), road(), roa()]
    with open(os.path.join(ROOT, "assets", "images", "sprites.json"), encoding="utf-8") as f:
        manifest = json.load(f)
    tiles_img = Image.open(os.path.join(ROOT, "assets", "images", "tiles.png")).convert("RGBA")
    decor_img = Image.open(os.path.join(ROOT, "assets", "images", "decor.png")).convert("RGBA")
    for m in maps:
        for row in m["rows"]:
            assert len(row) == m["w"], (m["id"], row)
            for ch in row:
                assert ch in manifest["tiles"], (m["id"], ch)
        preview(m, manifest, tiles_img, decor_img)
        print(m["id"], m["w"], "x", m["h"], len(m["points"]), "точек")


if __name__ == "__main__":
    main()
