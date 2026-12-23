"""Строит карты Mushoku: Twin Fate на графике Ninja Adventure (CC0).

Запуск: python3 tools/build_maps.py   (сначала tools/import_ninja.py — он режет графику)

Каждая карта описана сеткой символов (что где стоит и куда можно ходить). Скрипт превращает её в
assets/maps/<id>.json:
  rows     — сетка символов (твёрдые символы перечислены в sprites.json → "solid")
  ground   — номер тайла земли для каждой клетки (у тропинок, воды и мостовой — края)
  overlay  — [x, y, тайл] — цветы, мосты, пшеница поверх земли
  objects  — [имя, x, y] — деревья, дома, мебель; x — центр, y — низ спрайта в пикселях
  points   — именованные точки (NPC, двери, сундуки), rects — зоны
и превью docs/maps/<id>.png. Игра ссылается на точки по имени (lib/content/world.dart).

Символы:
  .  трава      ,  трава (вариант)   "  цветы    :  тропа      =  мостовая   ~  вода     B  мост
  w  пшеница    G  тёмная трава (лес)          T  дерево   Y  ель   t  куст   o  камень
  f  забор      X  дом (твёрдый)   D  дверь    L  большое дерево   O  фонтан   ^  твёрдое под объектом
  u  колодец    y  табличка   d  манекен   M  прилавок   C  ящик/бочка   S  городская стена   g  ворота
  внутри: #  стена   -  доски   +  камень   m  ковёр   K  синий ковёр   E  выход   b  кровать
          k  полка   c  сундук  x  стол    h  стул    n  стойка   q  доска заданий   F  печь   p  растение
  шахта:  v  пол пещеры   V  стена пещеры   r  руда   *  кристалл
  (пробел) — пустота
"""
import json
import os
import random
from collections import Counter

from PIL import Image

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
OUT = os.path.join(ROOT, "assets", "maps")
DOCS = os.path.join(ROOT, "docs", "maps")
T = 16

with open(os.path.join(ROOT, "assets", "images", "sprites.json"), encoding="utf-8") as f:
    MAN = json.load(f)
GROUND = MAN["ground"]
OBJ = MAN["objects"]

SOLID = set(" ~TYtofXLOuydMCS#bkcxnqFpVr*^")
ALL = set(' .,":=~BwGTYtofXDLOuydMCSg#-+mKEbkcxhnqFpvVr*^;_%I')
INTERIOR_MAPS = {"greyrat_house", "buena_store", "buena_elder", "guild", "roa_inn", "manor", "rik_guild", "rik_inn",
                 "zant_inn", "doldia_jail", "millis_tavern", "refugee_hq", "house_roa", "house_millis", "rosen_inn",
                 "rosen_guild", "uni_hall", "dorm", "uni_library", "rapan_tavern", "family_home", "family_basement", "orsted_office",
                 "port_inn", "customs", "warehouse", "sky_fortress", "ars_palace", "darius_manor", "necross_hall",
                 "irel_inn"}
# Демонический континент: деревья мёртвые, камни крупные
DEMON_MAPS = {"wasteland", "rikarisu", "ruins", "desert", "wind_port", "red_jaw", "rapan", "begaritt_dunes", "stone_forest", "necross"}
# вода без травяных краёв (порт, корабль)
SEA_MAPS = {"wind_port", "ship", "zant"}
# тёмная лесная трава и тёмные тропы
FOREST_MAPS = {"forest", "great_forest", "sharia_woods", "superd_forest"}
# снежный север: снег вместо травы, тропы по снегу, лёд «I» (по нему можно ходить)
SNOW_MAPS = {"rosenberg", "north_road"}

# готовые дома: ширина, высота (в клетках), смещение двери от левого верхнего угла
HOUSES = {
    "house_orange": (4, 3, 1, 2),
    "house_beige": (4, 3, 1, 2),
    "house_orange2": (4, 3, 1, 2),
    "house_red": (4, 3, 1, 2),
    "shop": (3, 3, 1, 2),
    "house_dark": (4, 3, 2, 2),
    "house_round": (3, 3, 1, 2),
    "house_wood": (3, 3, 1, 2),
    "hall": (4, 7, 1, 6),
    "inn": (4, 4, 1, 3),
    "forge": (3, 4, 1, 3),
}


class Grid:
    def __init__(self, mid, w, h, fill="."):
        self.id = mid
        self.w, self.h = w, h
        self.g = [[fill] * w for _ in range(h)]
        self.points = {}
        self.rects = {}
        self.prefabs = []  # (имя, x, y, w, h) — спрайт по центру площадки, низ — по её низу
        self.extra = []  # (имя, px, py) — свободные украшения без твёрдости
        self.locks = 0  # запертых домов (дверь есть, внутрь нельзя)

    def set(self, x, y, ch):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.g[y][x] = ch

    def get(self, x, y):
        return self.g[y][x] if 0 <= x < self.w and 0 <= y < self.h else None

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

    def scatter(self, ch, density, seed, on=(".",), area=None, open_only=False):
        rnd = random.Random(seed)
        x0, y0, w, h = area or (0, 0, self.w, self.h)
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w):
                if self.get(x, y) in on and rnd.random() < density:
                    if open_only and any(self.get(x + dx, y + dy) not in on
                                         for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                        continue
                    self.set(x, y, ch)

    def blob(self, cx, cy, r, ch, seed, on=None):
        rnd = random.Random(seed)
        for y in range(cy - r - 1, cy + r + 2):
            for x in range(cx - r - 1, cx + r + 2):
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
                if d <= r - 0.3 + rnd.random() * 0.9 and (on is None or self.get(x, y) in on):
                    self.set(x, y, ch)

    def smooth(self, ch, fill, passes=3):
        """Убирает одиночные выступы у пятна (вода из blob), чтобы края тайлов сходились."""
        for _ in range(passes):
            changed = False
            for y in range(self.h):
                for x in range(self.w):
                    n = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if self.get(x + dx, y + dy) == ch)
                    if self.g[y][x] == ch and n < 2:
                        self.g[y][x] = fill
                        changed = True
                    elif self.g[y][x] != ch and n >= 3:
                        self.g[y][x] = ch
                        changed = True
                    elif self.g[y][x] == ch and n == 2:
                        # «перешеек» в одну клетку по диагонали — тоже убрать
                        h = self.get(x - 1, y) == ch and self.get(x + 1, y) == ch
                        v = self.get(x, y - 1) == ch and self.get(x, y + 1) == ch
                        if not h and not v:
                            continue
            if not changed:
                break

    def path(self, pts, ch=":", width=2):
        for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
            steps = max(abs(x2 - x1), abs(y2 - y1), 1)
            for s in range(steps + 1):
                x = round(x1 + (x2 - x1) * s / steps)
                y = round(y1 + (y2 - y1) * s / steps)
                for dx in range(width):
                    for dy in range(width):
                        self.set(x + dx, y + dy, ch)

    def house(self, x, y, kind):
        """Готовый дом из набора. Возвращает клетку двери."""
        w, h, dx, dy = HOUSES[kind]
        self.prefab(kind, x, y, w, h, "X")
        door = (x + dx, y + dy)
        self.set(*door, "D")
        return door

    def locked(self, x, y, kind):
        """Чужой дом: дверь настоящая, но на стук никто не открывает (точки lock0_door, lock1_door…)."""
        door = self.house(x, y, kind)
        self.point(f"lock{self.locks}_door", *door)
        self.locks += 1
        return door

    def prefab(self, kind, x, y, w, h, solid="^"):
        self.rect(x, y, w, h, solid)
        self.prefabs.append((kind, x, y, w, h))

    def thing(self, kind, x, y, w=1, h=1):
        """Предмет из набора, стоящий на площадке w×h клеток (площадка твёрдая)."""
        self.prefab(kind, x, y, w, h, "^")

    def point(self, name, x, y):
        self.points[name] = [x, y]

    def area(self, name, x, y, w, h):
        self.rects[name] = [x, y, w, h]

    def tree_border(self, thick=2, ch="T", gaps=()):
        for y in range(self.h):
            for x in range(self.w):
                if (x < thick or y < thick or x >= self.w - thick or y >= self.h - thick) and (x, y) not in gaps:
                    self.set(x, y, ch)

    def make_points_walkable(self, base):
        objects = ("chest", "sign", "shelf", "counter", "board", "well", "dummy", "bed", "fire", "door", "ore",
                   "crystal", "forge", "desk")
        for name, (x, y) in self.points.items():
            if any(o in name for o in objects):
                continue
            if self.get(x, y) in SOLID:
                self.set(x, y, base)
        # перед дверью дома всегда можно встать
        for name, (x, y) in self.points.items():
            if name.endswith("_door") and self.get(x, y + 1) in SOLID and self.get(x, y + 1) != "X":
                self.set(x, y + 1, base)


# ------------------------------------------------------------------ земля и объекты

def hsh(x, y, salt=0):
    return (x * 73856093 ^ y * 19349663 ^ salt * 83492791) & 0x7fffffff


# ------------------------------------------------------------------ глава 7: порт Зант

def zant():
    g = Grid("zant", 48, 34, "=")
    g.frame(0, 0, 48, 28, "S", gaps=gaps_rect(23, 0, 2, 1))
    g.hline(1, 46, 27, "=")
    for y in range(27, 34):
        for x in range(48):
            g.set(x, y, "~")
    for (x, y1, y2) in ((10, 27, 31), (23, 27, 32), (36, 27, 30)):
        for y in range(y1, y2 + 1):
            g.set(x, y, "B")
            g.set(x + 1, y, "B")
    g.set(23, 0, "g")
    g.set(24, 0, "g")
    g.rect(1, 1, 46, 2, ".")
    g.scatter("T", 0.22, 700, on=(".",), area=(1, 1, 46, 2))
    for x in (23, 24):
        g.set(x, 1, ":")
        g.set(x, 2, ":")
    # храм Миллиса
    d = g.house(6, 4, "hall")
    g.point("church_door", *d)
    g.point("church_front", d[0], d[1] + 1)
    g.thing("statue", 11, 9)
    g.set(d[0] + 2, d[1] + 1, "y")
    g.point("church_sign", d[0] + 2, d[1] + 1)
    d = g.house(34, 5, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    for i, (x, y, kind) in enumerate([(16, 5, "house_beige"), (27, 6, "house_red"), (41, 13, "house_orange"),
                                      (4, 17, "house_orange2"), (14, 18, "house_wood")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    g.rect(20, 13, 9, 7, "_")
    g.prefab("fountain", 23, 15, 2, 2, "O")
    for (x, y, w, h) in ((2, 10, 3, 5), (43, 4, 3, 6)):
        g.rect(x, y, w, h, ".")
        g.scatter("T", 0.5, 702 + x, area=(x, y, w, h))
    for x in range(30, 39, 3):
        g.set(x, 21, "M")
    g.point("market", 31, 22)
    for p in ((19, 12), (29, 12), (19, 20), (29, 20), (8, 24), (40, 24)):
        g.thing("lamp_post", *p)
    g.scatter("C", 0.03, 701, area=(2, 23, 44, 3), on=("=",), open_only=True)
    g.point("dock", 23, 26)
    g.point("ship_back", 24, 31)
    g.area("ship_zone", 23, 32, 2, 1)
    g.point("captain_z", 26, 26)
    g.point("entry", 23, 3)
    g.point("exit_north", 23, 0)
    g.area("exit_north_zone", 23, 0, 2, 1)
    g.point("gate_guard", 21, 3)
    g.point("priest", 9, 12)
    g.point("townsman1", 16, 14)
    g.point("townsman2", 33, 17)
    g.point("beast_trader", 42, 22)
    g.point("fisher3", 11, 26)
    g.point("fish_zant", 12, 28)
    g.point("cat", 30, 16)
    return save(g)


def zant_inn():
    rows = [
        "################",
        "#kk#nnnn#-----F#",
        "#--------b-b-b-#",
        "#-xx-----b-b-b-#",
        "#-hh-----------#",
        "#F---------xx--#",
        "#----------hh--#",
        "#######EE#######",
    ]
    return save(interior("zant_inn", rows, {"entry": (7, 6), "exit_l": (7, 7), "exit_r": (8, 7), "keeper": (6, 2),
                                            "beds": (10, 4), "stove": (1, 5), "guest": (12, 4)}))


# ------------------------------------------------------------------ глава 7: Великий лес

def great_forest():
    g = Grid("great_forest", 64, 46, "G")
    g.scatter("Y", 0.13, 800, on=("G",))
    g.scatter("T", 0.06, 801, on=("G",))
    for i, (cx, cy, r) in enumerate([(8, 8, 6), (52, 10, 7), (10, 36, 6), (54, 38, 6), (30, 6, 4), (40, 24, 4)]):
        g.blob(cx, cy, r, "Y", 810 + i)
    # тропа с юга (Зант) на север (Дольдиа)
    g.path([(31, 45), (31, 40), (24, 34), (24, 26), (32, 20), (34, 12), (30, 6), (30, 0)])
    # река с мостом
    for x in range(64):
        y = 16 + round(2 * __import__("math").sin(x / 6))
        for d in range(3):
            g.set(x, y + d, "~")
    for y in range(12, 22):
        for x in (33, 34):
            if g.get(x, y) == "~":
                g.set(x, y, "B")
    # поляна с клеткой работорговцев
    g.blob(12, 26, 4, ".", 820, on=("G", "Y", "T", "L"))
    g.path([(24, 28), (14, 27)], ":", 1)
    g.thing("cart", 10, 24, 2, 1)
    g.point("cage", 12, 26)
    g.area("cage_area", 9, 24, 7, 6)
    # болото с королём жаб
    g.blob(50, 30, 6, ".", 821, on=("G", "Y", "T", "L"))
    g.blob(52, 31, 3, "~", 822)
    g.smooth("~", ".")
    g.path([(32, 30), (44, 30)], ":", 1)
    g.point("frog_boss", 47, 29)
    g.area("frog_area", 44, 25, 12, 11)
    g.set(55, 26, "c")
    g.point("chest_swamp", 55, 26)
    # привал
    g.blob(28, 38, 2, ".", 823, on=("G", "Y", "T", "L"))
    g.point("camp", 27, 38)
    g.scatter("t", 0.03, 803, on=("G",))
    g.scatter("o", 0.012, 804, on=("G",))
    g.tree_border(2, "Y", gaps_rect(30, 0, 2, 2) | gaps_rect(31, 44, 2, 2))
    for (x, y) in gaps_rect(30, 0, 2, 3):
        g.set(x, y, ":")
    for (x, y) in gaps_rect(31, 43, 2, 3):
        g.set(x, y, ":")
    g.point("entry", 31, 43)
    g.point("exit_south", 31, 45)
    g.area("exit_south_zone", 31, 45, 2, 1)
    g.point("from_doldia", 30, 2)
    g.point("exit_north", 30, 0)
    g.area("exit_north_zone", 30, 0, 2, 1)
    g.area("north_area", 28, 3, 6, 4)
    for i, p in enumerate([(20, 33), (40, 8), (18, 10), (46, 20), (8, 18), (38, 36)]):
        g.point(f"herb{i + 1}", *p)
    g.point("bear1", 20, 36)
    g.point("bear2", 44, 10)
    g.point("spider1", 16, 12)
    g.point("spider2", 38, 32)
    g.point("racoon1", 26, 24)
    g.point("kappa1", 8, 15)
    g.point("kappa2", 46, 15)
    g.point("snake1", 36, 26)
    g.point("fish_river", 22, 19)
    g.set(6, 40, "c")
    g.point("chest_forest", 6, 40)
    g.point("sign", 33, 41)
    g.set(33, 41, "y")
    g.point("bounty", 44, 21)
    g.point("legend", 24, 35)  # легендарный монстр (по слухам)
    return save(g)


# ------------------------------------------------------------------ глава 7: деревня Дольдиа

def doldia():
    g = Grid("doldia", 52, 40, ".")
    g.tree_border(3, "Y", gaps_rect(25, 0, 2, 3) | gaps_rect(25, 37, 2, 3) | gaps_rect(49, 19, 3, 2))
    g.scatter('"', 0.05, 900, on=(".",))
    # великое древо в центре
    g.blob(26, 17, 3, "Y", 905)
    g.set(26, 17, "T")
    g.point("great_tree", 26, 21)
    g.path([(25, 0), (25, 14)], ":", 2)
    g.path([(25, 21), (25, 39)], ":", 2)
    g.path([(29, 19), (51, 19)], ":", 2)
    g.path([(8, 22), (22, 22)], ":", 2)
    # святилище Святого Зверя
    g.rect(34, 5, 9, 6, ":")
    g.scatter('"', 0.25, 906, area=(34, 5, 9, 6), on=(":",))
    g.thing("statue", 37, 5, 2, 1)
    g.point("shrine", 38, 8)
    g.point("holy_beast", 36, 8)
    # дома
    d = g.house(8, 6, "hall")
    g.point("chief_door", *d)
    g.point("chief_front", d[0], d[1] + 1)
    d = g.house(6, 25, "house_dark")
    g.point("jail_door", *d)
    g.point("jail_front", d[0], d[1] + 1)
    for i, (x, y, kind) in enumerate([(15, 5, "house_wood"), (40, 26, "house_round"), (16, 30, "house_wood"),
                                      (34, 31, "house_round"), (44, 12, "house_wood")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    g.thing("hay", 12, 16, 2, 1)
    g.thing("cauldron", 30, 24)
    g.thing("big_stump", 20, 25)
    for p in ((22, 13), (29, 13), (22, 22), (29, 22)):
        g.thing("lamp_post", *p)
    g.blob(40, 33, 2, "~", 901)
    g.smooth("~", ".")
    g.point("fish_doldia", 37, 33)
    # поле и огороды
    g.rect(5, 32, 8, 3, "w")
    g.frame(4, 31, 10, 5, "f", gaps={(8, 31)})
    g.thing("scarecrow", 9, 33)
    g.scatter("t", 0.05, 907, on=(".",), area=(3, 3, 46, 34), open_only=True)
    for p in ((14, 24), (36, 22), (44, 17)):
        g.thing("barrel", *p)
    g.thing("fence_h", 30, 28, 3, 1)
    g.point("entry", 25, 36)
    g.point("exit_south", 25, 39)
    g.area("exit_south_zone", 25, 39, 2, 1)
    g.point("from_millis", 25, 3)
    g.point("exit_north", 25, 0)
    g.area("exit_north_zone", 25, 0, 2, 1)
    g.point("from_den", 48, 19)
    g.point("exit_east", 51, 19)
    g.area("exit_east_zone", 51, 19, 1, 2)
    g.point("chief", 11, 12)
    g.point("gyes", 20, 23)
    g.point("minitona", 31, 26)
    g.point("tersena", 33, 26)
    g.point("warrior1", 24, 3)
    g.point("warrior2", 47, 20)
    g.point("elder_w", 14, 12)
    g.point("kid1", 28, 28)
    g.point("kid2", 18, 34)
    g.point("camp", 22, 26)
    g.point("cooking", 30, 25)
    g.point("chicken1", 13, 19)
    g.point("chicken2", 16, 20)
    return save(g)


def doldia_jail():
    rows = [
        "################",
        "#--#--#--#kk--p#",
        "#--#--#--#-----#",
        "#ff#ff#ff#-xx--#",
        "#----------hh--#",
        "#--------------#",
        "#######EE#######",
    ]
    return save(interior("doldia_jail", rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "cell": (1, 1),
                                               "gyes_cell": (4, 1), "guard": (12, 2), "bars": (1, 3)}))


# ------------------------------------------------------------------ глава 7: логово работорговцев

def slaver_den():
    g = Grid("slaver_den", 40, 30, "V")
    rooms = [(20, 25, 3), (20, 17, 4), (8, 17, 4), (9, 7, 3), (22, 7, 4), (32, 13, 4), (32, 4, 3)]
    for i, (cx, cy, r) in enumerate(rooms):
        g.blob(cx, cy, r, "v", 950 + i)
    for a, b in [(0, 1), (1, 2), (2, 3), (3, 4), (1, 4), (4, 5), (5, 6)]:
        (x1, y1, _), (x2, y2, _) = rooms[a], rooms[b]
        g.path([(x1, y1), (x1, y2), (x2, y2)], "v", 2)
    g.vline(20, 25, 29, "v", 2)
    g.scatter("o", 0.06, 960, on=("v",), open_only=True)
    g.scatter("C", 0.04, 961, on=("v",), open_only=True)
    g.point("entry", 20, 27)
    g.point("exit", 20, 29)
    g.area("exit_zone", 20, 29, 2, 1)
    g.point("guards1", 20, 17)
    g.point("guards2", 8, 17)
    g.point("mage", 22, 7)
    g.point("kids", 9, 6)
    g.area("kids_area", 7, 5, 5, 4)
    g.point("boss", 32, 13)
    g.area("boss_area", 29, 10, 7, 7)
    g.point("holy_beast", 32, 4)
    g.area("beast_area", 30, 2, 5, 5)
    g.set(35, 15, "c")
    g.point("chest_den", 35, 15)
    g.set(6, 19, "c")
    g.point("chest_loot", 6, 19)
    return save(g)


# ------------------------------------------------------------------ глава 7: святой город Миллишион

def millishion():
    g = Grid("millishion", 60, 44, "=")
    g.frame(0, 0, 60, 44, "S", gaps=gaps_rect(29, 43, 2, 1) | gaps_rect(50, 0, 2, 1))
    g.frame(1, 1, 58, 42, "S", gaps=gaps_rect(29, 42, 2, 1) | gaps_rect(50, 1, 2, 1))
    for p in ((29, 43), (30, 43), (29, 42), (30, 42), (50, 0), (51, 0), (50, 1), (51, 1)):
        g.set(*p, "g")
    g.point("from_north", 50, 3)
    g.point("exit_north", 50, 0)
    g.area("exit_north_zone", 50, 0, 2, 1)
    # собор
    g.rect(20, 2, 20, 12, "_")
    d = g.house(28, 3, "hall")
    g.point("cathedral_door", *d)
    g.point("cathedral_front", d[0], d[1] + 1)
    g.house(22, 4, "house_beige")
    g.house(34, 4, "house_beige")
    for p in ((21, 11), (38, 11)):
        g.thing("statue", *p)
    g.prefab("fountain", 29, 11, 2, 2, "O")
    g.point("cathedral_sign", 31, 10)
    g.set(31, 10, "y")
    # квартал авантюристов
    d = g.house(6, 24, "inn")
    g.point("tavern_door", *d)
    g.point("tavern_front", d[0], d[1] + 1)
    g.set(d[0] + 2, d[1] + 1, "y")
    g.point("tavern_sign", d[0] + 2, d[1] + 1)
    d = g.house(14, 21, "hall")
    g.point("guild_door", *d)
    g.point("guild_front", d[0], d[1] + 1)
    g.prefab("forge", 4, 33, 3, 4, "X")
    g.point("forge", 5, 37)
    g.point("smith", 7, 37)
    for i, (x, y, kind) in enumerate([(44, 6, "house_red"), (50, 6, "house_beige"), (44, 24, "house_orange"),
                                      (50, 24, "house_red"), (40, 32, "house_beige"), (48, 33, "house_orange2"),
                                      (6, 6, "house_beige"), (12, 6, "house_red")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    g.rect(24, 18, 12, 8, "_")
    for x in range(25, 35, 3):
        g.set(x, 19, "M")
    g.point("market", 26, 20)
    g.thing("bench", 26, 24, 3, 1)
    for p in ((22, 17), (37, 17), (22, 27), (37, 27), (27, 40), (33, 40), (10, 30), (46, 30)):
        g.thing("lamp_post", *p)
    # канал через город и сады
    for x in range(2, 58):
        for y in (30, 31):
            g.set(x, y, "~")
    for bx in (10, 29, 47):
        for y in (30, 31):
            g.set(bx, y, "B")
            g.set(bx + 1, y, "B")
    for (x, y, w, h) in ((3, 12, 14, 4), (43, 13, 13, 5), (21, 35, 6, 4), (33, 35, 6, 4), (52, 36, 4, 5)):
        g.rect(x, y, w, h, ".")
        g.scatter("T", 0.3, 1001 + x, area=(x, y, w, h))
        g.scatter('"', 0.3, 1101 + x, area=(x, y, w, h))
    g.point("entry", 29, 40)
    g.point("exit_south", 29, 43)
    g.area("exit_south_zone", 29, 43, 2, 1)
    g.point("knight1", 27, 40)
    g.point("knight2", 32, 40)
    g.point("priest", 30, 15)
    g.point("townsman1", 18, 34)
    g.point("townsman2", 40, 20)
    g.point("bard", 34, 24)
    g.point("geese", 12, 29)
    g.point("search_board", 18, 28)
    g.set(18, 28, "q")
    g.point("cat", 44, 37)
    g.point("dog", 16, 36)
    g.point("realtor", 47, 10)
    g.point("arena_master", 40, 21)
    g.point("fair_master", 46, 21)
    g.point("home_front", 45, 9)
    return save(g)


def millis_tavern():
    rows = [
        "####################",
        "#kk#nnnnn#---F-----#",
        "#--------------xx--#",
        "#-xx----mm-----hh--#",
        "#-hh----mm---------#",
        "#----------xx--b-b-#",
        "#F---------hh--b-b-#",
        "########EE##########",
    ]
    return save(interior("millis_tavern", rows, {"entry": (8, 6), "exit_l": (8, 7), "exit_r": (9, 7), "keeper": (6, 2),
                                                  "paul": (3, 5), "norn": (4, 5), "vierra": (16, 4), "beds": (15, 4),
                                                  "stove": (1, 6), "cards": (12, 4)}))


# ------------------------------------------------------------------ глава 8: Красная Челюсть

def red_jaw():
    g = Grid("red_jaw", 60, 42, ";")
    g.tree_border(3, "o", gaps_rect(28, 0, 3, 3) | gaps_rect(28, 39, 3, 3))
    # «челюсть» — два ряда скальных зубьев поперёк ущелья, проход посередине
    for x in range(3, 57):
        if not 24 <= x <= 34:
            if x % 3 != 1:
                g.set(x, 14, "o")
                g.set(x, 28, "o")
    for x in range(3, 57, 4):
        if not 22 <= x <= 36:
            g.set(x, 13, "o")
            g.set(x + 1, 29, "o")
    g.scatter("o", 0.05, 1200, on=(";",))
    g.scatter("T", 0.025, 1201, on=(";",))
    g.scatter("%", 0.06, 1202, on=(";",))
    g.path([(29, 41), (29, 32), (24, 26), (30, 20), (34, 14), (29, 6), (29, 0)], ":", 2)
    # уступ тэнгу
    g.blob(48, 8, 4, "%", 1203, on=(";", "o", "T", "%"))
    g.path([(36, 12), (46, 9)], ":", 1)
    g.point("tengu", 48, 8)
    g.area("tengu_area", 44, 5, 8, 7)
    g.set(51, 6, "c")
    g.point("chest_tengu", 51, 6)
    # место встречи с Орстедом
    g.blob(29, 21, 3, ":", 1204, on=(";", "o", "T", "%"))
    g.area("orsted_area", 25, 19, 9, 5)
    g.point("orsted", 29, 18)
    g.point("nanahoshi", 31, 18)
    # граница Асуры наверху
    g.area("border_area", 26, 3, 7, 3)
    g.point("ruijerd_farewell", 30, 4)
    g.point("camp", 22, 34)
    g.point("entry", 29, 39)
    g.point("exit_south", 29, 41)
    g.area("exit_south_zone", 28, 41, 3, 1)
    g.point("from_asura", 29, 2)
    g.point("exit_north", 29, 0)
    g.area("exit_north_zone", 28, 0, 3, 1)
    g.point("drake1", 14, 34)
    g.point("drake2", 44, 22)
    g.point("raptor1", 18, 20)
    g.point("raptor2", 40, 34)
    g.point("owl1", 10, 8)
    g.point("owl2", 20, 10)
    g.set(6, 37, "c")
    g.point("chest_jaw", 6, 37)
    g.point("bounty", 20, 32)
    return save(g)


# ------------------------------------------------------------------ глава 8: развалины Фиттоа

def fittoa_ruins():
    g = Grid("fittoa_ruins", 56, 40, ".")
    g.tree_border(2, "Y", gaps_rect(27, 38, 2, 2) | gaps_rect(27, 0, 2, 2))
    g.path([(27, 0), (27, 13)], ":", 2)
    g.point("from_north", 27, 2)
    g.point("exit_north", 27, 0)
    g.area("exit_north_zone", 27, 0, 2, 1)
    g.scatter("o", 0.03, 1300, on=(".",))
    g.scatter("T", 0.02, 1301, on=(".",))
    # то, что осталось от Буэны: обломки фундаментов и заборов
    for (x, y, w, h) in ((8, 8, 5, 4), (16, 6, 4, 3), (38, 7, 5, 4), (44, 16, 4, 3), (10, 28, 5, 3)):
        g.frame(x, y, w, h, "f", gaps={(x + 1, y), (x + w - 1, y + 1), (x, y + h - 1)})
        g.set(x + w // 2, y + h // 2, "o")
    g.path([(27, 39), (27, 26), (27, 20)], ":", 2)
    # лагерь беженцев в центре
    g.rect(20, 14, 16, 10, ":")
    d = g.house(25, 14, "hall")
    g.point("hq_door", *d)
    g.point("hq_front", d[0], d[1] + 1)
    for p in ((21, 21), (33, 21), (22, 15), (34, 16)):
        g.thing("crate", *p)
    g.thing("cart", 31, 22, 2, 1)
    g.thing("stall", 21, 18)
    g.thing("cauldron", 30, 19)
    g.point("cooking", 30, 20)
    g.point("camp_merchant", 22, 19)
    for p in ((19, 13), (36, 13), (19, 24), (36, 24)):
        g.thing("lamp_post", *p)
    # памятник Буэне
    g.rect(44, 28, 7, 5, ":")
    for x in (45, 47, 49):
        g.thing("grave", x, 29)
    g.point("memorial", 47, 31)
    g.point("refugee1", 24, 22)
    g.point("refugee2", 33, 17)
    g.point("refugee3", 15, 18)
    g.point("old_farmer", 12, 32)
    g.point("eris_spot", 40, 22)
    g.point("entry", 27, 36)
    g.point("exit_south", 27, 39)
    g.area("exit_south_zone", 27, 39, 2, 1)
    g.point("fish_fittoa", 8, 20)
    g.blob(6, 20, 2, "~", 1302)
    g.smooth("~", ".")
    g.point("cat", 30, 26)
    return save(g)


def refugee_hq():
    rows = [
        "################",
        "#kk#nnnn#xx--bb#",
        "#-------------b#",
        "#-xx---mm----bb#",
        "#-hh---mm-----b#",
        "#F------------p#",
        "#######EE#######",
    ]
    return save(interior("refugee_hq", rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "alphonse": (5, 2),
                                              "beds": (12, 3), "stove": (1, 5), "clerk": (10, 2)}))


# ------------------------------------------------------------------ свой дом (одна планировка в Роа и Миллишионе)

def my_house(mid):
    rows = [
        "################",
        "#-k---------b-F#",
        "#-----mm----b--#",
        "#-xx--mm-------#",
        "#-hh---------p-#",
        "#c-------------#",
        "#######EE#######",
    ]
    return save(interior(mid, rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "shelf": (2, 1),
                                     "bed": (12, 2), "garden": (13, 4), "storage": (1, 5), "stove": (14, 1)}))


# ------------------------------------------------------------------ глава 9: север (Басерант)

def north_road():
    g = Grid("north_road", 60, 44, ".")
    g.scatter("Y", 0.10, 1400, on=(".",))
    g.scatter("t", 0.02, 1401, on=(".",))
    g.scatter("o", 0.015, 1402, on=(".",))
    for i, (cx, cy, r) in enumerate([(8, 8, 6), (50, 8, 5), (10, 36, 5), (52, 36, 6), (40, 22, 3)]):
        g.blob(cx, cy, r, "Y", 1410 + i)
    g.path([(29, 43), (29, 34), (22, 28), (22, 18), (30, 12), (30, 0)], ":", 2)
    # замёрзшая река поперёк — по льду можно идти
    for x in range(60):
        y = 24 + round(1.5 * __import__("math").sin(x / 5))
        for d in range(3):
            if g.get(x, y + d) in (".", "Y", "t", "o", ":"):
                g.set(x, y + d, "I")
    # волчье логово на западе
    g.blob(9, 22, 3, ".", 1420, on=("Y", "t", "o", "."))
    g.area("wolf_den", 6, 19, 7, 6)
    g.point("wolf_den", 9, 22)
    # лагерь снежных разбойников на востоке
    g.blob(48, 16, 4, ":", 1421, on=("Y", "t", "o", "."))
    g.thing("cart", 46, 14, 2, 1)
    g.thing("crate", 50, 15)
    g.point("bandit_camp", 48, 17)
    g.area("bandit_area", 44, 13, 9, 7)
    # вход в ледяную пещеру
    g.blob(52, 30, 2, ".", 1422, on=("Y", "t", "o", "."))
    g.rect(53, 27, 3, 4, "^")
    g.prefabs.append(("cave_mouth", 53, 28, 3, 3))
    g.rect(51, 31, 6, 2, ".")
    g.set(54, 30, "v")
    g.point("cave_door", 54, 30)
    g.area("cave_zone", 54, 30, 1, 1)
    g.point("from_cave", 52, 31)
    g.point("camp", 26, 36)
    g.point("wolf_cub", 14, 30)
    g.point("ice_fish", 30, 25)
    g.tree_border(2, "Y", gaps_rect(29, 42, 2, 2) | gaps_rect(30, 0, 2, 2))
    for (x, y) in gaps_rect(29, 41, 2, 3):
        g.set(x, y, ":")
    for (x, y) in gaps_rect(30, 0, 2, 3):
        g.set(x, y, ":")
    g.point("entry", 29, 41)
    g.point("exit_south", 29, 43)
    g.area("exit_south_zone", 29, 43, 2, 1)
    g.point("from_rosen", 30, 2)
    g.point("exit_north", 30, 0)
    g.area("exit_north_zone", 30, 0, 2, 1)
    for i, p in enumerate([(18, 34), (38, 34), (16, 12), (42, 8), (36, 30)]):
        g.point(f"herb{i + 1}", *p)
    g.point("wolves1", 18, 16)
    g.point("wolves2", 38, 36)
    g.point("wisp1", 34, 18)
    g.point("slime1", 14, 38)
    g.point("owl1", 44, 28)
    g.point("bear1", 24, 8)
    g.point("bounty_n", 40, 10)
    g.point("legend", 23, 33)  # легендарный монстр (по слухам)
    return save(g)


def rosenberg():
    g = Grid("rosenberg", 52, 40, ".")
    g.tree_border(3, "Y", gaps_rect(25, 37, 2, 3) | gaps_rect(0, 20, 4, 2))
    g.frame(4, 4, 44, 32, "f", gaps=gaps_rect(25, 35, 2, 1) | gaps_rect(4, 20, 1, 2))
    g.path([(25, 39), (25, 20), (0, 20), (42, 20)], ":", 2)
    g.path([(25, 20), (25, 8)], ":", 2)
    d = g.house(22, 5, "hall")
    g.point("guild_door", *d)
    g.point("guild_front", d[0], d[1] + 1)
    d = g.house(32, 9, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    for i, (x, y, kind) in enumerate([(7, 7, "house_wood"), (13, 7, "house_dark"), (40, 7, "house_wood"),
                                      (7, 24, "house_wood"), (14, 25, "house_round"), (38, 25, "house_dark"),
                                      (43, 14, "house_wood")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    g.prefab("forge", 15, 14, 3, 4, "X")
    g.point("forge", 16, 18)
    g.point("smith", 18, 18)
    for x in range(28, 37, 3):
        g.set(x, 22, "M")
    g.point("market", 29, 23)
    g.point("alchemist", 35, 23)
    # замёрзший пруд — каток и подлёдная рыбалка
    g.blob(40, 31, 3, "I", 1500)
    g.point("ice_fish", 38, 31)
    g.point("winter_master", 34, 30)
    g.point("kids", 31, 32)
    for p in ((20, 19), (31, 19), (20, 23), (31, 23), (25, 33)):
        g.thing("lamp_post", *p)
    g.thing("barrel", 12, 19)
    g.thing("hay", 9, 15, 2, 1)
    g.point("entry", 25, 36)
    g.point("exit_south", 25, 39)
    g.area("exit_south_zone", 25, 39, 2, 1)
    g.point("from_west", 2, 20)
    g.area("exit_west_zone", 0, 20, 1, 2)
    g.set(6, 19, "y")
    g.point("ranoa_sign", 6, 19)
    g.point("guard", 23, 34)
    g.point("townsman1", 18, 21)
    g.point("townsman2", 36, 18)
    g.point("old_man", 10, 22)
    g.point("chicken1", 8, 16)
    return save(g)


def sharia():
    """Город магии Шария: на севере — Магический университет Раноа за стеной, на юге — город."""
    g = Grid("sharia", 58, 46, "=")
    g.frame(0, 0, 58, 46, "S", gaps=gaps_rect(28, 45, 2, 1) | gaps_rect(57, 29, 1, 2))
    g.set(28, 45, "g")
    g.set(29, 45, "g")
    # стена университета с воротами
    g.hline(1, 56, 20, "S")
    g.set(28, 20, "g")
    g.set(29, 20, "g")
    g.point("uni_gate", 28, 21)
    # кампус: трава, дорожки, корпуса
    g.rect(1, 1, 56, 19, ".")
    g.scatter('"', 0.05, 1601, area=(1, 1, 56, 19))
    g.path([(28, 20), (28, 12), (12, 12), (46, 12)], ":", 2)
    g.path([(28, 12), (28, 6)], ":", 2)
    d = g.house(26, 1, "hall")
    g.point("hall_door", *d)
    g.point("hall_front", d[0], d[1] + 1)
    d = g.house(42, 6, "inn")
    g.point("dorm_door", *d)
    g.point("dorm_front", d[0], d[1] + 1)
    d = g.house(10, 7, "house_dark")
    g.point("library_door", *d)
    g.point("library_front", d[0], d[1] + 1)
    # дуэльная площадка клуба
    g.rect(4, 14, 14, 5, ":")
    for x in (5, 16):
        g.set(x, 15, "d")
    g.point("duel_master", 10, 15)
    g.point("club_board", 20, 14)
    g.set(20, 14, "y")
    g.prefab("fountain", 33, 14, 2, 2, "O")
    for p in ((23, 5), (32, 5)):
        g.thing("statue", *p)
    for p in ((38, 2), (44, 2), (50, 2), (20, 2), (14, 2), (52, 9)):
        g.thing("blossom", *p)
    g.thing("bench", 36, 17, 3, 1)
    g.thing("bench", 22, 17, 3, 1)
    for p in ((24, 9), (33, 9), (24, 17), (33, 17)):
        g.thing("lamp_post", *p)
    g.scatter("T", 0.25, 1602, area=(48, 13, 8, 6))
    g.scatter("T", 0.25, 1603, area=(2, 2, 7, 4))
    g.point("student1", 31, 16)
    g.point("student2", 22, 13)
    g.point("linia_spot", 38, 16)
    g.point("pursena_spot", 40, 16)
    g.point("ariel_spot", 35, 10)
    g.point("luke_spot", 37, 10)
    g.point("cliff_spot", 18, 11)
    g.point("fitz_spot", 30, 4)
    # город
    d = g.house(6, 24, "hall")
    g.point("guild_door", *d)
    g.point("guild_front", d[0], d[1] + 1)
    g.point("guild_board", d[0] + 2, d[1] + 1)
    g.set(d[0] + 2, d[1] + 1, "y")
    for i, (x, y, kind) in enumerate([(44, 24, "house_red"), (50, 24, "house_beige"), (44, 33, "house_orange"),
                                      (16, 36, "house_orange2"), (6, 36, "house_beige"), (50, 35, "house_red")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
        if i == 2:
            # дом с привидениями — будущий семейный дом (глава 12)
            g.point("ghost_front", d[0], d[1] + 1)
            g.point("realtor", d[0] + 2, d[1] + 2)
    g.rect(22, 26, 14, 7, "_")
    for x in range(23, 35, 3):
        g.set(x, 27, "M")
    g.point("market", 24, 28)
    g.point("magic_shop", 30, 28)
    g.point("alchemist", 33, 28)
    g.prefab("forge", 38, 36, 3, 4, "X")
    g.point("forge", 39, 40)
    g.point("smith", 41, 40)
    for p in ((22, 24), (36, 24), (22, 34), (36, 34), (26, 42), (32, 42)):
        g.thing("lamp_post", *p)
    g.thing("bench", 26, 31, 3, 1)
    g.set(12, 31, "u")
    g.point("well", 12, 31)
    g.scatter("T", 0.3, 1604, area=(2, 40, 10, 4), on=("=",))
    g.scatter("T", 0.3, 1605, area=(46, 40, 10, 4), on=("=",))
    for p in ((3, 22), (54, 22), (3, 32), (54, 31)):
        g.thing("tree_yellow", *p)
    g.point("townsman1", 18, 30)
    g.point("townswoman1", 40, 29)
    g.point("old_mage", 14, 41)
    g.point("entry", 28, 42)
    g.point("exit_south", 28, 45)
    g.area("exit_south_zone", 28, 45, 2, 1)
    # глава 13: восточные ворота — в лес, к поляне и конторе Орстеда
    g.point("from_woods", 55, 29)
    g.point("apostle_spot", 35, 31)
    g.area("exit_east_zone", 57, 29, 1, 2)
    g.point("secret_statue", 23, 5)  # тайник: под левой статуей у университета
    g.point("chronicler", 21, 31)  # летописец легенд
    g.point("yolka", 31, 30)  # зимой — ёлка на площади
    return save(g)


def sharia_woods():
    """Лес к востоку от Шарии: тропа к поляне (бой с Орстедом) и домик-контора Орстеда."""
    g = Grid("sharia_woods", 46, 34, "G")
    g.scatter("Y", 0.12, 2501, on=("G",))
    g.scatter("T", 0.05, 2502, on=("G",))
    for i, (cx, cy, r) in enumerate([(8, 6, 4), (40, 6, 4), (8, 28, 4), (40, 28, 5)]):
        g.blob(cx, cy, r, "Y", 2510 + i)
    # поляна
    g.blob(30, 17, 7, ".", 2520, on=("G", "Y", "T"))
    for y in range(12, 23):
        for x in range(24, 37):
            if (x - 30) ** 2 + (y - 17) ** 2 <= 30 and g.get(x, y) in ("Y", "T", "t", "o", "G"):
                g.set(x, y, ".")
    g.scatter('"', 0.08, 2521, area=(24, 11, 13, 13), on=(".",))
    g.thing("boulder", 34, 20)
    g.point("clearing", 30, 17)
    g.point("orsted_spot", 31, 14)
    g.point("golem_spot", 30, 13)
    g.area("clearing_area", 26, 13, 9, 9)
    # тропа от ворот Шарии
    g.path([(0, 17), (12, 17), (18, 15), (25, 16), (30, 17)], ":", 2)
    # домик Орстеда в чаще
    g.blob(15, 7, 4, ".", 2530, on=("G", "Y", "T"))
    d = g.house(13, 4, "house_dark")
    g.point("office_door", *d)
    g.point("office_front", d[0], d[1] + 1)
    g.path([(d[0], d[1] + 1), (d[0], 15)], ":", 1)
    g.thing("bench", 17, 9, 2, 1)
    g.scatter("t", 0.03, 2503, on=("G",))
    g.scatter("o", 0.01, 2504, on=("G",))
    # северная тропа к Забытой башне магов
    g.path([(30, 17), (31, 10), (32, 2), (32, 0)], ":", 2)
    g.tree_border(2, "Y", gaps_rect(0, 17, 2, 2) | gaps_rect(32, 0, 2, 2))
    for (x, y) in gaps_rect(0, 17, 3, 2):
        g.set(x, y, ":")
    for (x, y) in gaps_rect(32, 0, 2, 3):
        g.set(x, y, ":")
    g.point("entry", 3, 17)
    g.area("exit_west_zone", 0, 17, 1, 2)
    g.point("from_tower", 32, 3)
    g.area("tower_path_zone", 32, 0, 2, 1)
    # тайники: дупло сухого дерева и камень у поляны
    g.point("secret_tree", 24, 3)
    g.point("secret_rock", 25, 7)
    # глава 14: круг телепорта Орстеда у конторы
    g.blob(21, 9, 2, ".", 2540, on=("G", "Y", "T", "t", "o"))
    g.point("sky_circle", 21, 9)
    g.point("ariel_circle", 22, 10)
    g.point("circle_front", 20, 10)
    g.point("legend", 14, 24)  # легендарный монстр (по слухам)
    g.point("merc_wagon", 8, 20)
    # разлом Бездны на краю поляны
    g.thing("crystal2", 35, 20)
    g.point("abyss_crystal", 35, 20)
    return save(g)


# ---------------------------------------------------------------------- глава 14: Асура

def sky_fortress():
    """Небесная крепость Хаос Брейкер: тронный зал Перугиуса над облаками."""
    w, h = 30, 15
    rows = []
    for y in range(h):
        if y == 0:
            rows.append("#" * w)
        elif y == h - 1:
            rows.append("#" * 13 + "#EE#" + "#" * 13)
        else:
            r = ["#"] + ["+"] * (w - 2) + ["#"]
            for x in range(13, 17):
                r[x] = "K"
            if y == 1:
                r[1] = r[2] = r[27] = r[28] = "k"
            if y in (3, 9):
                r[3] = r[26] = "p"
            if y == 6:
                for x in list(range(5, 13)) + list(range(17, 25)):
                    r[x] = "m"
            rows.append("".join(r))
    rows[-1] = "#" * 14 + "EE" + "#" * 14
    g = interior("sky_fortress", rows, {
        "entry": (14, 12), "exit_l": (14, 14), "exit_r": (15, 14),
        "perugius": (14, 2), "throne": (14, 1), "sylvaril": (11, 3), "arumanfi": (18, 3),
        "familiar1": (5, 4), "familiar2": (24, 4), "window": (8, 10),
    }, {"duel_area": (10, 5, 10, 4)})
    for p in ((6, 2), (23, 2), (6, 10), (23, 10)):
        g.thing("statue", *p)
    return save(g)


def asura_road():
    """Дорога в Асуру: лесной тракт от круга телепорта до столицы, засада рыцарей Дариуса."""
    g = Grid("asura_road", 54, 26, ".")
    g.scatter("T", 0.16, 3101)
    g.scatter('"', 0.06, 3102)
    g.scatter("t", 0.03, 3103)
    g.path([(0, 13), (12, 13), (20, 11), (30, 13), (40, 14), (53, 13)], ":", 2)
    for (x, y) in gaps_rect(0, 12, 54, 4):
        if g.get(x, y) in ("T", "t"):
            g.set(x, y, ".")
    # круг телепорта Орстеда на западе
    g.rect(2, 10, 5, 6, ".")
    g.thing("crystal", 3, 11)
    g.thing("crystal", 6, 11)
    g.point("circle", 4, 13)
    # лагерь у дороги и засада
    g.rect(22, 15, 8, 6, ".")
    g.thing("bench", 24, 18, 3, 1)
    g.point("camp", 25, 17)
    g.area("ambush_area", 30, 11, 4, 5)
    g.point("knight_spot", 35, 13)
    g.point("knight2_spot", 36, 12)
    g.point("ariel_road", 10, 12)
    g.point("ghislaine_road", 12, 14)
    g.tree_border(2, "T", gaps_rect(52, 13, 2, 2) | gaps_rect(0, 13, 2, 2))
    for (x, y) in gaps_rect(51, 13, 3, 2) | gaps_rect(0, 13, 2, 2):
        g.set(x, y, ":")
    g.point("entry", 5, 13)
    g.point("from_ars", 50, 13)
    g.area("exit_east_zone", 53, 13, 1, 2)
    g.point("legend_spot", 44, 20)
    return save(g)


def ars():
    """Арс — столица Королевства Асура: дворец на севере, особняки знати, рынок, ворота на юг."""
    g = Grid("ars", 60, 46, "=")
    g.frame(0, 0, 60, 46, "S", gaps=gaps_rect(29, 45, 2, 1))
    g.set(29, 45, "g")
    g.set(30, 45, "g")
    # дворец за внутренней стеной
    g.hline(1, 58, 14, "S")
    g.set(29, 14, "g")
    g.set(30, 14, "g")
    g.rect(1, 1, 58, 13, ".")
    g.scatter('"', 0.06, 3201, area=(1, 1, 58, 13))
    g.path([(29, 14), (29, 9)], ":", 2)
    d = g.house(28, 2, "hall")
    g.point("palace_door", *d)
    g.point("palace_front", d[0], d[1] + 1)
    g.point("palace_guard", d[0] - 2, d[1] + 2)
    for p in ((22, 5), (36, 5)):
        g.thing("statue", *p)
    g.prefab("fountain", 13, 6, 2, 2, "O")
    g.prefab("fountain", 45, 6, 2, 2, "O")
    for p in ((4, 3), (10, 3), (50, 3), (55, 3), (4, 11), (55, 11)):
        g.thing("blossom", *p)
    g.point("gate_inner", 29, 15)
    # особняки
    homes = [(6, 17, "house_red", "notos"), (14, 17, "house_beige", "boreas"), (44, 17, "house_dark", "darius"),
             (52, 17, "house_orange", "salon"), (6, 34, "house_orange2", "h1"), (50, 34, "house_beige", "h2")]
    for (x, y, kind, name) in homes:
        d = g.house(x, y, kind)
        g.point(f"{name}_door", *d)
        g.point(f"{name}_front", d[0], d[1] + 1)
    # рынок и площадь
    g.rect(22, 22, 16, 8, "_")
    for x in range(23, 37, 3):
        g.set(x, 23, "M")
    g.point("market", 24, 24)
    g.point("armory", 30, 24)
    g.point("herbalist", 34, 24)
    g.prefab("fountain", 29, 27, 2, 2, "O")
    g.prefab("forge", 40, 36, 3, 4, "X")
    g.point("forge", 41, 40)
    g.point("smith", 43, 40)
    d = g.house(14, 33, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    g.point("bard", d[0] + 2, d[1] + 2)
    for p in ((21, 21), (38, 21), (21, 31), (38, 31), (26, 42), (34, 42), (10, 28), (49, 28)):
        g.thing("lamp_post", *p)
    g.scatter("T", 0.3, 3202, area=(2, 40, 10, 4), on=("=",))
    g.scatter("T", 0.3, 3203, area=(48, 40, 10, 4), on=("=",))
    g.point("luke_spot", 9, 21)
    g.point("ghislaine_spot", 18, 21)
    g.point("noble1", 50, 22)
    g.point("noble2", 54, 22)
    g.point("noble3", 56, 25)
    g.point("townsman1", 18, 30)
    g.point("townswoman1", 40, 29)
    g.point("rumor", 18, 37)
    g.point("entry", 29, 42)
    g.point("exit_south", 29, 45)
    g.area("exit_south_zone", 29, 45, 2, 1)
    g.point("secret_ars", 3, 44)
    g.point("catacomb_hatch", 12, 41)
    g.point("from_catacombs", 12, 40)
    return save(g)


def ars_palace():
    """Дворец в Арсе: слева — покои Ариэль, справа — банкетный зал."""
    w, h = 38, 12
    rows = []
    for y in range(h):
        r = ["#"] * w
        if 0 < y < h - 1:
            for x in range(1, 13):
                r[x] = "-"
            for x in range(14, w - 1):
                r[x] = "+"
            r[13] = "#"
            if y in (5, 6):
                r[13] = "-"
            for x in range(24, 28):
                r[x] = "K"
            if y == 1:
                for x in (1, 2, 5):
                    r[x] = "k"
                r[10] = "b"
                for x in range(15, 37):
                    r[x] = "m" if r[x] == "+" else r[x]
            if y in (2, 8):
                for x in list(range(16, 21)) + list(range(30, 35)):
                    r[x] = "x"
            if y in (3, 9):
                for x in list(range(16, 21)) + list(range(30, 35)):
                    r[x] = "h"
            if y == 3:
                r[3] = r[4] = "x"
            if y == 4:
                r[3] = r[4] = "h"
            if y == 8:
                r[1] = "p"
            if y == 2:
                r[11] = "p"
        rows.append("".join(r))
    last = ["#"] * w
    last[6] = last[7] = "E"
    last[25] = last[26] = "E"
    rows[-1] = "".join(last)
    return save(interior("ars_palace", rows, {
        "entry": (6, 10), "exit_l": (6, 11), "exit_r": (7, 11),
        "hall_entry": (25, 10), "hall_exit_l": (25, 11), "hall_exit_r": (26, 11),
        "ariel_room": (7, 4), "fitz_room": (9, 6), "luke_room": (4, 7), "bed": (10, 1),
        "throne": (25, 1), "darius": (19, 5), "grabel": (21, 4), "perugius_spot": (31, 5),
        "noble_a": (17, 6), "noble_b": (33, 6), "night_spot": (6, 6),
    }, {"night_area": (2, 5, 10, 4)}))


def darius_manor():
    """Подвал-склад особняка Дариуса: ящики, стража, тайная комната с гроссбухом."""
    w, h = 32, 20
    g = Grid("darius_manor", w, h, "#")
    g.rect(1, 1, 30, 18, "+")
    # перегородки
    g.vline(10, 1, 12, "#")
    g.vline(21, 6, 18, "#")
    g.hline(10, 21, 12, "#")
    for (x, y) in ((10, 6), (10, 7), (21, 9), (21, 10), (15, 12), (16, 12)):
        g.set(x, y, "+")
    # ящики и бочки
    for (x, y) in ((2, 2), (3, 2), (2, 3), (7, 2), (8, 2), (12, 2), (13, 2), (18, 3), (19, 3), (12, 9), (13, 10),
                   (23, 2), (24, 2), (28, 2), (29, 3), (23, 15), (24, 16), (29, 16), (2, 15), (3, 16), (6, 16)):
        g.set(x, y, "C")
    g.set(26, 13, "x")
    g.set(28, 12, "k")
    g.set(29, 12, "k")
    g.set(27, 16, "c")
    g.rect(13, 17, 6, 2, "+")
    g.set(15, 19, "E")
    g.set(16, 19, "E")
    pts = {"entry": (15, 17), "exit_l": (15, 19), "exit_r": (16, 19), "guard1": (5, 8), "guard2": (16, 5),
           "guard3": (26, 9), "ledger": (27, 16), "desk": (26, 13), "eris_spot": (14, 15), "cell": (4, 12)}
    for k, v in pts.items():
        g.point(k, *v)
    g.area("vault_area", 22, 13, 8, 5)
    return save(g)


def catacombs_f1():
    """Катакомбы под Арсом, верхний ярус: два рычага открывают решётку к лестнице вниз."""
    g = Grid("catacombs_f1", 40, 26, "V")
    g.rect(17, 16, 7, 10, "v")       # вход
    g.rect(4, 12, 32, 5, "v")        # главный коридор
    g.rect(2, 2, 10, 9, "v")         # левый склеп
    g.rect(28, 2, 10, 9, "v")        # правый склеп
    g.rect(15, 1, 10, 9, "v")        # зал с лестницей
    g.rect(6, 10, 2, 2, "v")
    g.rect(32, 10, 2, 2, "v")
    g.rect(19, 10, 2, 2, "v")
    for (x, y) in ((3, 3), (10, 3), (29, 3), (36, 3), (5, 15), (34, 15)):
        g.set(x, y, "*")
    g.point("entry", 20, 23)
    g.point("up", 20, 25)
    g.set(20, 25, "v")
    g.set(21, 25, "v")
    g.area("up_zone", 20, 25, 2, 1)
    g.point("lever_a", 6, 4)
    g.point("lever_b", 33, 4)
    g.point("gate", 19, 10)
    g.point("gate2", 20, 10)
    g.point("down", 20, 2)
    g.point("from_down", 20, 4)
    g.point("mob1", 8, 14)
    g.point("mob2", 31, 14)
    g.point("mob3", 6, 7)
    g.point("mob4", 32, 7)
    g.point("secret_crypt", 36, 9)
    g.point("crypt_note", 22, 19)
    return save(g)


def catacombs_f2():
    """Катакомбы, нижний ярус: зал Древнего лича."""
    g = Grid("catacombs_f2", 34, 24, "V")
    g.rect(15, 0, 4, 8, "v")
    g.rect(4, 7, 26, 15, "v")
    for (x, y) in ((6, 9), (27, 9), (6, 19), (27, 19)):
        g.set(x, y, "*")
    g.point("entry", 17, 2)
    g.point("up", 17, 0)
    g.area("up_zone", 15, 0, 4, 1)
    g.point("lich", 17, 13)
    g.area("lich_area", 12, 10, 11, 7)
    g.point("chest_lich", 17, 20)
    g.point("mob1", 8, 16)
    g.point("mob2", 26, 16)
    return save(g)


# ---------------------------------------------------------------------- глава 15: Демонический континент

def necross():
    """Некросс — замок Бессмертной Королевы Демонов Атофе на скалах: двор, чёрные рыцари, вход в тронный зал."""
    g = Grid("necross", 46, 34, "v")
    g.tree_border(2, "V", gaps_rect(22, 32, 2, 2))
    g.scatter("o", 0.04, 4101, on=("v",), open_only=True)
    g.scatter("Y", 0.02, 4102, on=("v",), open_only=True)
    # крепостная стена с воротами
    g.hline(3, 42, 13, "S")
    g.set(22, 13, "g")
    g.set(23, 13, "g")
    g.rect(3, 3, 40, 10, "=")
    d = g.house(19, 3, "hall")
    g.point("hall_door", *d)
    g.point("hall_front", d[0], d[1] + 1)
    for p in ((10, 6), (35, 6), (10, 10), (35, 10)):
        g.thing("statue", *p)
    for p in ((16, 11), (29, 11)):
        g.thing("lamp_post", *p)
    g.path([(22, 33), (22, 14)], ";", 2)
    g.rect(14, 18, 18, 8, ";")
    for p in ((15, 19), (30, 19), (15, 24), (30, 24)):
        g.thing("barrel", *p)
    g.point("entry", 22, 30)
    g.point("exit_south", 22, 33)
    g.area("exit_south_zone", 22, 33, 2, 1)
    g.area("gate_zone", 21, 14, 3, 1)
    g.point("gate_back", 22, 17)
    g.point("gate_knight1", 20, 14)
    g.point("gate_knight2", 25, 14)
    g.point("moore", 26, 11)
    g.point("badigadi_spot", 18, 20)
    g.point("knight_yard1", 16, 22)
    g.point("knight_yard2", 28, 22)
    g.point("wild1", 8, 26)
    g.point("wild2", 38, 27)
    g.point("secret_necross", 40, 4)
    return save(g)


def necross_hall():
    """Тронный зал Атофе: тёмный камень, красный ковёр, трон на возвышении."""
    w, h = 26, 14
    rows = []
    for y in range(h):
        r = ["#"] * w
        if 0 < y < h - 1:
            for x in range(1, w - 1):
                r[x] = "+"
            for x in range(11, 15):
                r[x] = "m"
            if y == 1:
                r[1] = r[2] = r[23] = r[24] = "k"
            if y in (3, 7, 10):
                r[3] = r[22] = "p"
        rows.append("".join(r))
    last = ["#"] * w
    last[12] = last[13] = "E"
    rows[-1] = "".join(last)
    return save(interior("necross_hall", rows, {
        "entry": (12, 11), "exit_l": (12, 13), "exit_r": (13, 13),
        "atofe": (12, 2), "moore_hall": (16, 3), "knight_l": (8, 5), "knight_r": (17, 5), "badigadi_hall": (9, 8),
    }, {"duel_area": (8, 4, 10, 6)}))


def stone_forest():
    """Каменный лес на юге Демонического континента: окаменевшие деревья, деревня демонов, Руйерд."""
    g = Grid("stone_forest", 54, 36, "v")
    g.scatter("o", 0.14, 4201, on=("v",))
    g.scatter("Y", 0.05, 4202, on=("v",), open_only=True)
    g.scatter(";", 0.05, 4203, on=("v",))
    g.path([(26, 35), (26, 26), (16, 20), (14, 10), (26, 6), (40, 12), (42, 24), (26, 26)], ";", 2)
    for (x, y) in gaps_rect(24, 33, 5, 3):
        g.set(x, y, ";")
    # деревня демонов
    g.rect(30, 3, 20, 12, "v")
    for (x, y, k) in ((32, 4, "house_dark"), (42, 4, "house_dark")):
        d = g.house(x, y, k)
        g.point("hut%d_door" % (0 if x == 32 else 1), *d)
    g.prefab("fountain", 38, 11, 2, 2, "O")
    g.thing("cart", 46, 12)
    g.point("village", 39, 13)
    g.point("elder15", 36, 12)
    g.point("ruijerd15", 41, 9)
    g.area("village_area", 30, 10, 20, 5)
    g.point("raid1", 34, 16)
    g.point("raid2", 44, 16)
    g.point("beast1", 12, 24)
    g.point("beast2", 10, 12)
    g.point("beast3", 44, 26)
    g.point("entry", 26, 32)
    g.point("exit_south", 26, 35)
    g.area("exit_south_zone", 25, 35, 3, 1)
    g.point("secret_stone", 4, 4)
    g.point("legend", 8, 30)
    g.tree_border(2, "V", gaps_rect(25, 34, 3, 2))
    for (x, y) in gaps_rect(25, 34, 3, 2):
        g.set(x, y, ";")
    return save(g)


def irel():
    """Ирель — второй город королевства Бихейрил: каменные улицы, рынок, таверна, круг Орстеда у западной стены."""
    g = Grid("irel", 50, 36, ".")
    g.tree_border(2, "T", gaps_rect(48, 17, 2, 2))
    g.frame(3, 3, 44, 30, "f", gaps=gaps_rect(46, 17, 1, 2))
    g.path([(5, 18), (49, 18)], "=", 2)
    g.path([(25, 18), (25, 6)], "=", 2)
    g.path([(25, 19), (25, 30)], "=", 2)
    d = g.house(21, 4, "hall")
    g.point("hall_door", *d)
    g.point("hall_front", d[0], d[1] + 1)
    d = g.house(33, 9, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    for i, (x, y, kind) in enumerate([(6, 6, "house_wood"), (12, 6, "house_round"), (38, 4, "house_wood"),
                                      (6, 22, "house_dark"), (13, 24, "house_wood"), (34, 23, "house_round"),
                                      (40, 24, "house_wood")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    for x in range(28, 37, 3):
        g.set(x, 20, "M")
    g.point("market", 29, 21)
    g.point("herbalist", 35, 21)
    for p in ((20, 17), (30, 17), (20, 21), (30, 21)):
        g.thing("lamp_post", *p)
    # круг Орстеда
    g.rect(5, 13, 5, 4, ".")
    g.thing("crystal", 5, 14)
    g.thing("crystal", 9, 14)
    g.point("circle", 7, 15)
    g.point("entry", 7, 17)
    g.set(18, 16, "y")
    g.point("notice", 18, 16)
    g.point("sandor", 22, 19)
    g.point("gate_guard", 44, 16)
    g.point("townsman1", 15, 19)
    g.point("townswoman1", 32, 15)
    g.point("kid", 12, 28)
    g.point("priest", 27, 26)
    g.point("exit_east", 49, 18)
    g.point("from_forest", 46, 18)
    g.area("exit_east_zone", 49, 17, 1, 2)
    g.point("secret_irel", 44, 30)
    return save(g)


def irel_inn():
    rows = [
        "##################",
        "#kk#nnnn#-------F#",
        "#--------b-b-b-b-#",
        "#-xx-----b-b-b-b-#",
        "#-hh------mm-----#",
        "#F--------mm-xx--#",
        "#------------hh--#",
        "########EE########",
    ]
    return save(interior("irel_inn", rows, {"entry": (8, 6), "exit_l": (8, 7), "exit_r": (9, 7), "keeper": (6, 2),
                                            "beds": (11, 4), "stove": (1, 5), "bard": (13, 6)}))


def superd_forest():
    """Лес супердов: густая чаща, тропа от Иреля, деревня супердов на поляне, вход в Пещеру Сокаса."""
    g = Grid("superd_forest", 58, 42, "G")
    g.scatter("Y", 0.16, 4301, on=("G",))
    g.scatter("T", 0.07, 4302, on=("G",))
    for i, (cx, cy, r) in enumerate([(10, 8, 6), (48, 36, 6), (8, 34, 5), (30, 32, 4)]):
        g.blob(cx, cy, r, "Y", 4310 + i)
    g.path([(0, 30), (12, 28), (20, 22), (30, 20), (38, 14), (44, 10)], ":", 2)
    g.path([(20, 22), (16, 32), (12, 38), (12, 41)], ":", 2)
    # деревня супердов на поляне
    g.blob(44, 9, 8, ".", 4320, on=("G", "Y", "T"))
    g.rect(36, 3, 16, 12, ".")
    for (x, y, k, name) in ((37, 4, "house_wood", "hut0"), (46, 4, "house_round", "hut1"), (38, 11, "house_wood", "hut2")):
        d = g.house(x, y, k)
        g.point(name + "_door", *d)
    g.set(45, 11, "u")
    g.point("well", 45, 11)
    g.point("village", 44, 13)
    g.point("superd_elder", 42, 9)
    g.point("ruijerd16", 47, 13)
    g.point("sick1", 40, 13)
    g.point("sick2", 49, 10)
    g.area("village_gate", 34, 12, 3, 5)
    g.point("front", 33, 16)
    g.point("geese_spot", 30, 24)
    # пещера Сокаса — тропа уходит на юг, в скалы
    for (x, y) in ((9, 38), (10, 39), (15, 38), (14, 39), (9, 36), (15, 36)):
        g.set(x, y, "o")
    g.point("cave_sign", 14, 36)
    g.area("cave_zone", 12, 41, 2, 1)
    g.point("from_cave", 12, 39)
    g.point("legend_bh", 22, 8)
    g.point("wolves1", 18, 14)
    g.point("wolves2", 28, 28)
    g.set(54, 34, ".")
    g.point("secret_superd", 54, 34)
    g.point("entry", 2, 30)
    g.point("exit_west", 0, 30)
    g.area("exit_west_zone", 0, 29, 1, 3)
    g.tree_border(2, "Y", gaps_rect(0, 29, 2, 3) | gaps_rect(12, 40, 2, 2))
    for (x, y) in gaps_rect(0, 29, 3, 3) | gaps_rect(12, 38, 2, 4):
        g.set(x, y, ":")
    g.set(14, 36, "y")
    return save(g)


def sokas_cave():
    """Пещера Сокаса: тёмные залы, где растёт трава сокас — лекарство для супердов. В глубине — королева пауков."""
    g = Grid("sokas_cave", 42, 30, "V")
    rooms = [(20, 25, 3), (10, 19, 4), (30, 18, 4), (12, 8, 4), (30, 7, 4), (21, 12, 3)]
    for i, (cx, cy, r) in enumerate(rooms):
        g.blob(cx, cy, r, "v", 4400 + i)
    for a, b in [(0, 1), (0, 2), (1, 3), (2, 4), (1, 5), (5, 4)]:
        (x1, y1, _), (x2, y2, _) = rooms[a], rooms[b]
        g.path([(x1, y1), (x1, y2), (x2, y2)], "v", 2)
    g.vline(20, 25, 29, "v", 2)
    g.scatter("o", 0.04, 4410, on=("v",), open_only=True)
    g.point("entry", 20, 27)
    g.point("exit", 20, 29)
    g.area("exit_zone", 20, 29, 2, 1)
    g.point("grass1", 8, 18)
    g.point("grass2", 32, 20)
    g.point("grass3", 11, 7)
    g.point("mob1", 10, 20)
    g.point("mob2", 29, 17)
    g.point("mob3", 21, 12)
    g.point("boss", 30, 6)
    g.area("boss_area", 27, 4, 7, 6)
    g.set(33, 5, "c")
    g.point("chest_sokas", 33, 5)
    g.point("secret_sokas", 5, 19)
    return save(g)


def _tower(id_, seed):
    """Этаж башни: круглый зал, печать у лестницы, три руны, записка."""
    g = Grid(id_, 30, 24, "V")
    for y in range(24):
        for x in range(30):
            if (x - 15) ** 2 + ((y - 12) * 1.15) ** 2 <= 110:
                g.set(x, y, "_")
    # лестница вниз (вход) и площадка у неё
    g.rect(14, 21, 3, 3, "_")
    g.point("entry", 15, 21)
    g.point("down", 15, 23)
    # печать: стена поперёк, проход — посередине
    g.hline(8, 22, 6, "V")
    for x in range(8, 23):
        if (x - 15) ** 2 + ((6 - 12) * 1.15) ** 2 > 110:
            g.set(x, 6, "V")
    g.set(15, 6, "_")
    g.prefab("door_sealed", 15, 6, 1, 1, "_")
    g.point("seal", 15, 6)
    g.point("up", 15, 2)
    g.point("from_up", 15, 3)
    for el, (x, y), thing in (("fire", (8, 11), "orb_red"), ("water", (22, 11), "orb_blue"), ("wind", (15, 15), "orb_green")):
        g.thing(thing, x, y)
        g.point("rune_" + el, x, y)
    g.set(11, 18, "y")
    g.point("riddle", 11, 18)
    g.point("mob1", 10, 14)
    g.point("mob2", 20, 14)
    for (x, y) in ((6, 8), (24, 8), (6, 15), (24, 15)):
        g.thing("crystal", x, y)
    return g


def tower_f1():
    g = _tower("tower_f1", 1)
    g.set(21, 4, "c")
    g.point("chest_t1", 21, 4)
    g.point("secret_t1", 4, 12)     # «третья плита у западной стены»
    g.point("lost_student", 19, 17)
    return save(g)


def tower_f2():
    g = _tower("tower_f2", 2)
    g.set(26, 12, "c")
    g.point("chest_doll", 26, 12)
    g.area("guardian_area", 13, 7, 5, 3)
    g.point("guardian", 15, 8)
    return save(g)


def tower_f3():
    g = _tower("tower_f3", 3)
    g.set(9, 4, "c")
    g.point("chest_t3", 9, 4)
    g.point("secret_t3", 7, 7)       # северо-западный угол нижнего зала
    return save(g)


def tower_top():
    g = Grid("tower_top", 30, 24, "V")
    for y in range(24):
        for x in range(30):
            if (x - 15) ** 2 + ((y - 12) * 1.15) ** 2 <= 110:
                g.set(x, y, "_")
    g.rect(14, 21, 3, 3, "_")
    g.point("entry", 15, 21)
    g.point("down", 15, 23)
    g.area("boss_area", 11, 9, 9, 5)
    g.point("archmage", 15, 7)
    for i, x in enumerate((10, 15, 20)):
        g.set(x, 4, "c")
        g.point(f"chest_top{i}", x, 4)
    for (x, y) in ((6, 8), (24, 8), (6, 16), (24, 16)):
        g.thing("crystal", x, y)
    return save(g)


def orsted_office():
    rows = [
        "##############",
        "#kk--k--kkk-F#",
        "#------------#",
        "#--xxx-------#",
        "#--hhh----p--#",
        "#------------#",
        "######EE######",
    ]
    return save(interior("orsted_office", rows, {
        "entry": (6, 5), "exit_l": (6, 6), "exit_r": (7, 6),
        "orsted": (4, 2), "desk": (4, 3), "map_board": (9, 1),
    }))


def uni_hall():
    rows = [
        "##########################",
        "#kkkk-q-kkkk#kk-k-k-kk-kk#",
        "#-----------#------------#",
        "#-xx-xx-xx--#---xxx------#",
        "#-hh-hh-hh--#---hhh---p--#",
        "#-xx-xx-xx--#-------mmmm-#",
        "#-hh-hh-hh----------mmmm-#",
        "#-----------#-------mmmm-#",
        "#p----------#####-########",
        "#-----------+++++-+++++++#",
        "#++++++++++++++++++++++++#",
        "############EE############",
    ]
    return save(interior("uni_hall", rows, {
        "entry": (12, 10), "exit_l": (12, 11), "exit_r": (13, 11),
        "teacher": (6, 2), "lesson_desk": (6, 3), "board": (6, 1), "classmate1": (2, 4), "classmate2": (8, 6),
        "jinas": (17, 2), "jinas_desk": (17, 3), "exam_spot": (20, 6), "office_shelf": (14, 1),
        "corridor_student": (20, 9),
    }))


def dorm():
    rows = [
        "########################",
        "#b-b--k#kkkkk#kk-b-----#",
        "#b-b---#-----#------x--#",
        "#------#--x--#--xx--h--#",
        "#c-----#--h--#--hh-----#",
        "###-####-----####-######",
        "#F-------------------p-#",
        "#--xxx-------mmm-------#",
        "#--hhh-------mmm-----c-#",
        "#----------------------#",
        "###########EE###########",
    ]
    return save(interior("dorm", rows, {
        "entry": (11, 9), "exit_l": (11, 10), "exit_r": (12, 10),
        "beds": (1, 2), "chest_dorm": (1, 4), "rudeus_spot": (3, 3), "stove": (1, 6), "hero_wake": (2, 3),
        "zanoba": (10, 2), "julie": (11, 4), "figure_shelf": (9, 1), "workbench": (10, 3),
        "fitz_room": (19, 3), "fitz_desk": (20, 2), "common_student": (16, 8), "dorm_chest": (21, 8), "zanoba_meet": (9, 4), "yolka": (8, 9),
    }))


def uni_library():
    rows = [
        "######################",
        "#kkkkkkk-kkkkkk#kk-kk#",
        "#--------------#-----#",
        "#-kk-kk-kk-kk--#-KKK-#",
        "#--------------#-KKK-#",
        "#-kk-kk-kk-kk----KKK-#",
        "#--------------#-----#",
        "#--xxx----xxx--#x--p-#",
        "#--hhh----hhh--#h----#",
        "##########EE##########",
    ]
    return save(interior("uni_library", rows, {
        "entry": (10, 8), "exit_l": (10, 9), "exit_r": (11, 9),
        "librarian": (7, 2), "book_shelf": (4, 1), "reader": (4, 8),
        "nanahoshi": (18, 2), "summon_circle": (18, 4), "lab_desk": (16, 7),
    }))


# ------------------------------------------------------------------ Бегарит и Лабиринт Телепортации

# ------------------------------------------------------------------ глава 12: семейный дом в Шарии

def family_home():
    rows = [
        "##########################",
        "#b-b-k#b-b-k#b--b-#kkk-F-#",
        "#-----#-----#-----#------#",
        "#c----#-----#-x---#--xx--#",
        "###-#####-#####-#######-##",
        "#------------------------#",
        "#--mmmmmm-----xxxx----k--#",
        "#--mmmmmm-----hhhh-------#",
        "#------------------------#",
        "#--x--------------------E#",
        "#--h---------------------#",
        "###########EE########EE###",
    ]
    g = interior("family_home", rows, {
        "entry": (11, 10), "exit_l": (11, 11), "exit_r": (12, 11),
        "back_l": (21, 11), "back_r": (22, 11), "from_yard": (21, 10),
        "beds": (1, 2), "hero_wake": (2, 2), "rudeus_spot": (3, 2), "chest_home": (1, 3),
        "norn": (8, 2), "aisha": (10, 2), "zenith": (14, 2), "lilia": (16, 2),
        "stove": (23, 1), "kitchen": (21, 2),
        "dinner_table": (15, 6), "dinner_spot": (16, 8),
        "game_table": (3, 9), "game_spot": (4, 10),
        "basement": (24, 9), "basement_out": (23, 9),
        "family_shelf": (21, 6), "aisha_hall": (8, 5), "guest": (19, 8), "yolka": (8, 9),
    })
    return save(g)


def family_basement():
    rows = [
        "################",
        "#kk----c-----kk#",
        "#--------------#",
        "#-x--------x---#",
        "#--------------#",
        "#--------------#",
        "##############E#",
    ]
    return save(interior("family_basement", rows, {
        "entry": (14, 5), "exit": (14, 6), "doll_boss": (7, 2), "chest_doll": (7, 1),
        "zanoba_ws": (4, 4), "cliff_ws": (9, 4), "workbench": (11, 3),
    }, {"dolls_area": (3, 2, 10, 2)}))


def family_yard():
    g = Grid("family_yard", 28, 18, ".")
    g.frame(0, 0, 28, 18, "f")
    g.rect(10, 0, 8, 2, "S")
    g.set(13, 1, "_")
    g.point("door", 13, 1)
    g.point("entry", 13, 3)
    g.path([(13, 2), (13, 9), (5, 9), (22, 9)], ":", 1)
    # огород: две грядки по три лунки
    g.rect(3, 4, 7, 3, ":")
    for i, (x, y) in enumerate([(4, 5), (6, 5), (8, 5), (4, 12), (6, 12), (8, 12)]):
        g.point(f"plot_{i}", x, y)
    g.rect(3, 11, 7, 3, ":")
    g.thing("scarecrow", 10, 5)
    # тренировочная площадка
    g.rect(17, 11, 8, 5, ":")
    g.set(19, 12, "d")
    g.set(23, 12, "d")
    g.point("spar_spot", 21, 14)
    g.point("paul_yard", 21, 13)
    # тихий уголок под деревом
    g.thing("bigtree", 20, 3, 2, 2)
    g.thing("grave", 23, 5)
    g.point("grave", 23, 6)
    g.thing("bench", 18, 6, 2, 1)
    g.scatter('"', 0.06, 2401, on=(".",))
    g.scatter("w", 0.02, 2402, on=(".",))
    for y in range(g.h):
        for x in range(g.w):
            if g.g[y][x] == "w":
                g.g[y][x] = '"'
    return save(g)


def rapan():
    """Лапан — город у оазиса в пустыне Бегарит."""
    g = Grid("rapan", 50, 36, "+")
    g.frame(0, 0, 50, 36, "S", gaps=gaps_rect(49, 17, 1, 2))
    g.blob(25, 15, 5, ".", 1701, on=("+",))
    g.blob(25, 15, 3, "~", 1702)
    g.smooth("~", ".")
    for p in ((20, 11), (30, 11), (19, 18), (31, 19), (24, 21)):
        g.set(*p, "T")
    g.point("oasis", 25, 20)
    g.path([(49, 17), (36, 17), (36, 26), (8, 26), (8, 17), (14, 17)], "=", 2)
    g.path([(36, 17), (36, 6), (14, 6)], "=", 2)
    d = g.house(8, 8, "inn")
    g.point("tavern_door", *d)
    g.point("tavern_front", d[0], d[1] + 1)
    for i, (x, y, kind) in enumerate([(40, 4, "house_beige"), (40, 27, "house_orange"), (14, 27, "house_beige"),
                                      (2, 27, "house_orange2"), (24, 27, "house_beige")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    g.rect(18, 2, 12, 3, "_")
    for x in range(19, 29, 3):
        g.set(x, 2, "M")
    g.point("market", 20, 4)
    g.point("weapon_shop", 26, 4)
    # руины древнего круга (обратно в Шарию)
    g.rect(2, 2, 6, 5, "_")
    g.thing("statue", 2, 2)
    g.point("circle", 5, 4)
    g.point("from_circle", 5, 5)
    g.point("explorer", 33, 22)
    g.point("townsman1", 16, 20)
    g.point("townswoman1", 32, 13)
    g.point("kid1", 22, 24)
    g.point("talhand_forge", 45, 10)
    g.prefab("forge", 44, 11, 3, 4, "X")
    g.point("entry", 46, 17)
    g.point("exit_east", 49, 17)
    g.area("exit_east_zone", 49, 17, 1, 2)
    g.scatter("o", 0.02, 1703, on=("+",), open_only=True)
    return save(g)


def rapan_tavern():
    rows = [
        "##################",
        "#kk#nnnn#-------F#",
        "#----------b-b-b-#",
        "#-xx--xx---b-b-b-#",
        "#-hh--hh---------#",
        "#F-----------xx--#",
        "#------------hh--#",
        "########EE########",
    ]
    return save(interior("rapan_tavern", rows, {"entry": (8, 6), "exit_l": (8, 7), "exit_r": (9, 7), "keeper": (6, 2),
                                                "beds": (11, 4), "stove": (1, 5), "paul": (3, 5), "talhand": (6, 5),
                                                "rudeus_spot": (14, 4), "paul_meet": (7, 6)}))


def begaritt_dunes():
    g = Grid("begaritt_dunes", 60, 30, "+")
    g.tree_border(2, "o", gaps_rect(0, 14, 2, 2))
    g.path([(0, 14), (18, 15), (32, 12), (46, 14), (52, 14)], ";", 2)
    g.blob(14, 6, 3, ".", 1801, on=("+",))
    g.blob(14, 6, 1, "~", 1802)
    g.set(12, 4, "T")
    g.set(16, 8, "T")
    g.scatter("o", 0.04, 1803, on=("+",), open_only=True)
    g.scatter("*", 0.006, 1804, on=("+",), open_only=True)
    # вход в лабиринт: каменная арка в скале
    g.rect(50, 8, 8, 12, "V")
    g.rect(51, 12, 5, 5, "_")
    g.set(53, 11, "_")
    g.rect(48, 14, 4, 2, ";")
    g.thing("statue", 50, 9)
    g.thing("statue", 56, 9)
    g.point("lab_gate", 53, 11)
    g.point("lab_gate_out", 53, 13)
    g.point("scorpions1", 22, 20)
    g.point("scorpions2", 38, 8)
    g.point("worm1", 30, 22)
    g.point("mummy1", 44, 20)
    g.point("raiders", 26, 8)
    g.set(8, 24, "c")
    g.point("chest_dune", 8, 24)
    g.point("bounty", 40, 24)
    g.point("entry", 2, 14)
    g.point("exit_west", 0, 14)
    g.area("exit_west_zone", 0, 14, 1, 2)
    g.point("legend", 5, 21)  # легендарный монстр (по слухам)
    return save(g)


def _lab(id_, w, h):
    return Grid(id_, w, h, "V")


def _room(g, x, y, w, h):
    g.rect(x, y, w, h, "_")


def _pad(g, name, x, y, out_dx=0, out_dy=1):
    """Круг телепортации и клетка, куда выходишь, прибыв к нему."""
    g.point(name, x, y)
    g.point(name + "_out", x + out_dx, y + out_dy)


def lab_f1():
    g = _lab("lab_f1", 44, 30)
    _room(g, 17, 21, 10, 7)      # A — вход
    _room(g, 3, 3, 11, 9)        # B — две плиты
    _room(g, 30, 3, 11, 9)       # C — третья плита и шипы
    _room(g, 17, 3, 10, 12)      # D — печать и камера Рокси
    g.rect(28, 7, 2, 2, "_")     # щель-коридор C—D закрыт стеной (только круги)
    g.rect(28, 7, 2, 2, "V")
    g.point("entry", 21, 26)
    g.point("exit_up", 21, 27)
    _pad(g, "pad_a1", 19, 22)
    _pad(g, "pad_a2", 25, 22)
    _pad(g, "pad_b1", 4, 10, 1, 0)
    _pad(g, "pad_b2", 12, 4, 0, 1)
    _pad(g, "pad_c1", 39, 10, -1, 0)
    _pad(g, "pad_d1", 21, 14, 0, -1)
    for i, (x, y) in enumerate([(6, 6), (10, 8)]):
        g.point(f"f1_p_{i}", x, y)
    g.point("f1_p_2", 35, 5)
    for i, (x, y) in enumerate([(32, 7), (33, 7), (34, 7), (36, 9), (37, 9)]):
        g.point(f"f1_spike{i}", x, y)
    # печать: ряд на y=8 в комнате D, проход — две клетки посередине
    g.hline(17, 26, 8, "V")
    g.set(21, 8, "_")
    g.set(22, 8, "_")
    g.prefab("door_sealed", 21, 8, 1, 1, "_")
    g.prefab("door_sealed", 22, 8, 1, 1, "_")
    g.point("seal_l", 21, 8)
    g.point("seal_r", 22, 8)
    g.point("roxy", 22, 5)
    g.point("roxy_meet", 22, 7)
    g.point("from_f2", 24, 5)
    g.area("roxy_area", 18, 6, 8, 2)
    g.point("down", 25, 4)
    g.set(39, 4, "c")
    g.point("chest_f1", 39, 4)
    g.set(4, 4, "c")
    g.point("chest_f1b", 4, 4)
    g.point("mob1", 8, 9)
    g.point("mob2", 34, 9)
    return save(g)


def lab_f2():
    g = _lab("lab_f2", 44, 30)
    _room(g, 17, 22, 10, 6)      # вход
    g.rect(21, 15, 2, 7, "_")    # коридор с шипами
    _room(g, 12, 5, 20, 10)      # зал сфер
    g.rect(32, 9, 3, 2, "_")     # проход к стражу (печать)
    _room(g, 35, 4, 7, 12)       # страж и лестница
    _room(g, 2, 20, 9, 7)        # боковая комната (через круг)
    g.point("entry", 21, 26)
    g.point("from_f1", 21, 25)
    g.point("up", 18, 26)
    g.point("down_out", 39, 6)
    for i, y in enumerate(range(16, 21)):
        g.point(f"f2_spike{i}", 21 + (i % 2), y)
    for color, x in (("red", 14), ("blue", 19), ("white", 24), ("green", 29)):
        g.thing("orb_" + color, x, 5)
        g.point("orb_" + color, x, 5)
    g.set(22, 13, "y")
    g.point("riddle", 22, 13)
    g.prefab("door_sealed", 33, 9, 1, 1, "_")
    g.prefab("door_sealed", 33, 10, 1, 1, "_")
    g.point("seal_a", 33, 9)
    g.point("seal_b", 33, 10)
    g.area("guardian_area", 35, 8, 2, 4)
    g.point("down", 39, 5)
    _pad(g, "pad_e1", 25, 23)
    _pad(g, "pad_s1", 9, 21, -1, 0)
    g.set(3, 21, "c")
    g.point("chest_f2", 3, 21)
    g.set(40, 14, "c")
    g.point("chest_f2b", 40, 14)
    g.point("mob1", 16, 11)
    g.point("mob2", 28, 11)
    return save(g)


def lab_deep(id_, seed):
    """Случайные глубины: четыре комнаты, круги переставляются при каждом спуске."""
    import random
    rnd = random.Random(seed)
    g = _lab(id_, 40, 30)
    spots = [(3, 3), (22, 3), (3, 17), (22, 17)]
    rnd.shuffle(spots)
    rooms = []
    for (x, y) in spots:
        w, h = rnd.randint(9, 14), rnd.randint(7, 10)
        _room(g, x, y, w, h)
        rooms.append((x, y, w, h))
    # немного «рваных» стен
    g.scatter("V", 0.04, seed + 1, on=("_",), open_only=True)
    names = ["a", "b", "c", "d"]
    for i, (x, y, w, h) in enumerate(rooms):
        cx, cy = x + w // 2, y + h // 2
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                g.set(cx + dx, cy + dy, "_")
        _pad(g, "pad_" + names[i], cx, cy - 1, 0, 1)
        g.point(f"mob{i}", x + 2, y + h - 2)
        g.set(x + w - 2, y + 1, "_")
        if i != 0:
            g.set(x + w - 2, y + 1, "c")
            g.point(f"chest_{i}", x + w - 2, y + 1)
    x, y, w, h = rooms[0]
    g.point("entry", x + w // 2, y + h // 2 + 1)
    g.set(x + 1, y + h - 1, "_")
    g.point("up", x + 1, y + h - 1)
    x, y, w, h = rooms[rnd.randint(1, 3)]
    g.set(x + 1, y + 1, "_")
    g.point("down", x + 1, y + 1)
    for i in range(3):
        x, y, w, h = rooms[rnd.randint(0, 3)]
        g.point(f"spike{i}", x + 2 + i, y + 2)
    return save(g)


def lab_hydra():
    g = _lab("lab_hydra", 36, 28)
    g.blob(18, 13, 10, "_", 1901, on=("V",))
    g.rect(16, 20, 4, 7, "_")
    g.smooth("_", "_")
    for p in ((14, 3), (22, 3), (12, 6), (24, 6)):
        g.thing("manatite", *p)
    g.thing("crystal", 17, 3)
    g.thing("crystal2", 19, 3)
    g.point("zenith", 18, 4)
    g.area("hydra_area", 14, 12, 8, 3)
    g.point("entry", 18, 24)
    g.point("exit_back", 18, 26)
    g.point("hydra", 18, 9)
    g.point("hydra_front", 18, 15)
    return save(g)


def rosen_inn():
    rows = [
        "################",
        "#kk#nnnn#-----F#",
        "#--------b-b-b-#",
        "#-xx-----b-b-b-#",
        "#-hh-----------#",
        "#F---------xx--#",
        "#----------hh--#",
        "#######EE#######",
    ]
    return save(interior("rosen_inn", rows, {"entry": (7, 6), "exit_l": (7, 7), "exit_r": (8, 7), "keeper": (6, 2),
                                             "beds": (10, 4), "stove": (1, 5), "sara": (13, 5), "rudeus_spot": (3, 5)}))


def rosen_guild():
    rows = [
        "################",
        "#kk--nnnn--q---#",
        "#--------------#",
        "#-xx-------xx--#",
        "#-hh-------hh--#",
        "#--------------#",
        "#######EE#######",
    ]
    return save(interior("rosen_guild", rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "clerk": (7, 2),
                                               "board": (11, 1), "suzanne": (3, 5), "timothy": (12, 5)}))


def ice_cave():
    g = Grid("ice_cave", 40, 30, "V")
    rooms = [(20, 25, 3), (12, 18, 4), (26, 16, 4), (18, 8, 4), (31, 6, 3)]
    for i, (cx, cy, r) in enumerate(rooms):
        g.blob(cx, cy, r, "v", 1600 + i)
    for a, b in [(0, 1), (0, 2), (1, 3), (2, 3), (3, 4)]:
        (x1, y1, _), (x2, y2, _) = rooms[a], rooms[b]
        g.path([(x1, y1), (x1, y2), (x2, y2)], "v", 2)
    g.vline(20, 25, 29, "v", 2)
    g.scatter("o", 0.05, 1610, on=("v",), open_only=True)
    g.scatter("*", 0.04, 1611, on=("v",), open_only=True)
    g.point("entry", 20, 27)
    g.point("exit", 20, 29)
    g.area("exit_zone", 20, 29, 2, 1)
    g.point("wisps1", 12, 18)
    g.point("wisps2", 26, 16)
    g.point("boss", 31, 6)
    g.area("boss_area", 28, 3, 7, 7)
    g.set(34, 8, "c")
    g.point("chest_ice", 34, 8)
    g.set(9, 20, "c")
    g.point("chest_ice2", 9, 20)
    return save(g)


# убранство комнат: пол (доски «-»), камень («+»), стена, ковёр («m»), второй ковёр («K»)
THEMES = {
    "home": ("oak", "flag", "plaster", "red", "blue"),
    "tavern": ("walnut", "flag", "panel", "brown", "red"),
    "guild": ("walnut", "flag", "stone", "blue", "red"),
    "uni": ("parquet", "marble", "blue", "blue", "plum"),
    "manor": ("oak", "marble", "wine", "red", "blue"),
    "palace": ("parquet", "marble", "marble", "red", "plum"),
    "dark": ("walnut", "onyx", "necro", "plum", "red"),
    "work": ("grey", "flag", "log", "brown", "brown"),
    "stone": ("grey", "flag", "stone", "brown", "blue"),
    "sand": ("oak", "sandflag", "adobe", "teal", "red"),
    "demon": ("walnut", "darkflag", "adobe", "plum", "teal"),
    "north": ("log", "flag", "log", "red", "teal"),
    "forest": ("pale", "flag", "log", "teal", "brown"),
}
ROOM_OF = {
    "buena_store": "work", "buena_elder": "home", "guild": "guild", "roa_inn": "tavern", "manor": "manor", "rik_guild": "demon", "rik_inn": "demon",
    "zant_inn": "tavern", "doldia_jail": "stone", "millis_tavern": "tavern", "refugee_hq": "work", "rosen_inn": "north", "rosen_guild": "north",
    "uni_hall": "uni", "dorm": "uni", "uni_library": "uni", "rapan_tavern": "sand", "family_basement": "stone", "orsted_office": "dark",
    "port_inn": "tavern", "customs": "work", "warehouse": "work", "sky_fortress": "palace", "ars_palace": "palace", "darius_manor": "manor",
    "necross_hall": "dark", "irel_inn": "tavern",
}


def room_theme(mid):
    if mid.startswith("home_"):
        town = mid.split("_")[1]
        town = {"wind": "wind_port", "stone": "stone_forest", "superd": "superd_forest"}.get(town, town)
        rich = mid.endswith(("notos", "boreas", "salon")) or mid == "home_millishion_house1"
        return THEMES["manor" if rich else {"rikarisu": "demon", "stone_forest": "demon", "wind_port": "sand", "rapan": "sand", "rosenberg": "north",
                      "doldia": "forest", "superd_forest": "forest", "irel": "forest"}.get(town, "home")]
    return THEMES[ROOM_OF.get(mid, "home")]


# подземелья: свой камень, свои мелочи (tools/build_caves.py)
CAVES = {
    "mine": "mine", "ruins": "moss", "ice_cave": "ice", "catacombs_f1": "crypt", "catacombs_f2": "crypt", "lab_f1": "lab", "lab_f2": "lab",
    "lab_deep_a": "lab", "lab_deep_b": "lab", "lab_deep_c": "lab", "lab_hydra": "hydra", "tower_f1": "tower", "tower_f2": "tower",
    "tower_f3": "tower", "tower_top": "tower", "slaver_den": "den", "sokas_cave": "sokas",
}
CAVE_SMALL = {  # мелочи на полу и сколько их на 100 клеток у стен
    "mine": (("gravel", "gravel", "rubble", "pick", "drip"), 16), "den": (("straw", "straw", "bones", "chain", "gravel"), 18),
    "ice": (("ice_shard", "drip", "ice_shard", "bones"), 16), "moss": (("rubble", "gravel", "bones", "rubble"), 14),
    "crypt": (("bones", "skull", "rubble", "bones"), 20), "lab": (("rubble", "gravel", "bones"), 9), "hydra": (("bones", "skull", "rubble"), 10),
    "tower": (("books", "books", "rubble"), 12), "sokas": (("drip", "gravel", "drip"), 14),
}
CAVE_GLOW = {"mine": ("wall_lamp", None), "den": ("wall_lamp", None), "ice": (None, "ice_crystal"), "moss": ("wall_lamp", None), "crypt": ("wall_lamp", "urn"),
             "lab": ("wall_lamp", "rune_stone"), "hydra": (None, "ice_crystal"), "tower": ("wall_lamp", None), "sokas": (None, "glowshroom")}


def carve(g, cat, ground, overlay, objects):
    """Подземелья: камень и пол своей темы, стены в два ряда, кромки скал, лампы и мелочи вдоль стен."""
    theme = CAVES.get(g.id)
    if not theme:
        return
    rock = lambda x, y: g.get(x, y) in ("V", " ", None)
    face = lambda x, y: g.get(x, y) == "V" and not rock(x, y + 1)
    busy = {tuple(p) for p in g.points.values()}
    small, rate = CAVE_SMALL[theme]
    lamp, glow = CAVE_GLOW[theme]
    overlay[:] = [o for o in overlay if g.get(o[0], o[1]) in ("B", '"', "w")]
    lamps = []
    ring = {"tower": "tower", "hydra": "hydra"}.get(theme) or ("crypt" if g.id == "catacombs_f2" else None)
    if ring:
        opened = [(x, y) for y in range(g.h - 5) for x in range(g.w - 5)
                  if all(g.get(x + i, y + j) in FREE_FLOOR for i in range(-1, 7) for j in range(-1, 7))]
        if opened:
            floor_ = [(x, y) for y in range(g.h) for x in range(g.w) if not rock(x, y)]
            mx, my = sum(x for x, _ in floor_) / len(floor_), sum(y for _, y in floor_) / len(floor_)
            ox, oy = min(opened, key=lambda c: abs(c[0] + 2.5 - mx) + abs(c[1] + 2.5 - my))
            for i in range(36):
                overlay.append([ox + i % 6, oy + i // 6, GROUND[f"mc_{ring}_{i}"]])
    for y in range(g.h):
        for x in range(g.w):
            ch = g.g[y][x]
            v = hsh(x, y, 95)
            if ch in " V":
                if ch == "V" and face(x, y):
                    ground[y][x] = GROUND[f"cw_{theme}_{1 + v % 3}"]
                    if lamp and g.get(x, y + 1) in FREE_FLOOR and all(abs(x - a) + abs(y - b) > 5 for a, b in lamps) and v % 3 == 0:
                        lamps.append((x, y))
                        objects.append([lamp, x * T + 8, y * T + T])
                    continue
                if face(x, y + 1):
                    ground[y][x] = GROUND[f"cu_{theme}_{1 + v % 2}"]
                else:
                    ground[y][x] = GROUND[f"ct_{theme}_{1 + v % 4}"]
                for side, dx, dy in SIDES:
                    if not rock(x + dx, y + dy) or (side in "ew" and face(x + dx, y + dy) and not face(x, y + 1)):
                        overlay.append([x, y, GROUND[f"cr_{theme}_{side}"]])
                if not face(x, y + 1) and face(x, y + 2):
                    overlay.append([x, y, GROUND[f"cr_{theme}_s"]])
                continue
            if cat[y][x] in ("water", "ice") and ch in "~BI":
                continue
            ground[y][x] = GROUND[f"cf_{theme}_{1 + v % (4 if v % 5 == 0 else 3)}"]
            if (x, y) in busy or ch not in FREE_FLOOR:
                continue
            wall = [s for s, dx, dy in SIDES if rock(x + dx, y + dy)]
            if not wall:
                continue
            r = hsh(x, y, 96) % 100
            if r < rate:
                name = small[hsh(x, y, 97) % len(small)]
                overlay.append([x, y, GROUND["dc_" + name]])
            elif glow and r < rate + 5 and "n" in wall and (x, y + 1) not in busy:
                objects.append([glow, x * T + 8, y * T + T])
            elif theme in ("crypt", "den", "mine", "tower") and "n" in wall and ("w" in wall) and r < 60:
                overlay.append([x, y, GROUND["dc_web"]])


FREE_FLOOR = set("v_%.;,+")


def furnish(g, objects):
    """Окна, лампы и картины на стенах, посуда на столах. Без случайности: зависит только от места."""
    if not is_interior(g.id):
        return
    theme = next(k for k, v in THEMES.items() if v is room_theme(g.id))
    wall = room_theme(g.id)[2]
    busy = {tuple(p) for p in g.points.values()}
    taken = {(round((x - 8) / T), y // T - 1) for _, x, y in objects} | {(int((x - 8) // T), (y - 1) // T) for _, x, y in objects}
    tall = {(x, y) for y in range(g.h) for x in range(g.w) if g.get(x, y) in tuple("kbFqpnE")}
    art = {
        "home": ["paint_land", "clock", "jars", "paint_ship", "paint_face"], "tavern": ["antlers_wall", "jars", "swords", "paint_ship"],
        "guild": ["swords", "map_wall", "tapestry_blue", "antlers_wall"], "uni": ["tapestry_blue", "map_wall", "clock", "paint_face"],
        "manor": ["paint_face", "tapestry", "paint_land", "clock"], "palace": ["tapestry", "paint_face", "tapestry_blue"],
        "dark": ["tapestry", "swords"], "work": ["map_wall", "jars", "clock"], "stone": ["wall_lamp"], "sand": ["jars", "tapestry", "map_wall"],
        "demon": ["swords", "tapestry", "antlers_wall"], "north": ["antlers_wall", "jars", "swords", "clock"], "forest": ["antlers_wall", "jars", "paint_land"],
    }[theme]
    glass = {"palace": "window_tall", "manor": "window_tall", "uni": "window_tall", "dark": "window_dark", "stone": None}.get(theme, "window")
    k = 0
    for y in range(g.h - 1):
        x = 0
        while x < g.w:
            run = []
            while x < g.w and g.get(x, y) == "#" and g.get(x, y + 1) not in ("#", " ", None):
                run.append(x)
                x += 1
            x += 1
            free = [c for c in run if (c, y + 1) not in tall and (c, y) not in taken]
            if not free:
                continue
            outer = all(g.get(c, yy) in ("#", " ") for c in run for yy in range(0, y))
            # окна и украшения чередуются, между ними — пустая клетка
            step = 0
            last = -9
            if len(run) == 1 and y > 1:  # торец перегородки
                if hsh(run[0], y, 83) % 2:
                    objects.append(["wall_lamp", run[0] * T + 8, y * T + T])
                continue
            for c in free:
                if c - last < 2:
                    continue
                if len(free) > 2 and c == run[0]:
                    continue
                kind = step % 4
                if outer and glass and kind in (0, 2):
                    name = glass
                elif kind == 1:
                    name = "wall_lamp"
                else:
                    name = art[k % len(art)]
                    k += 1
                objects.append([name, c * T + 8, y * T + T])
                step += 1
                last = c
    # посуда и бумаги на столах
    food = ["plate_food", "mugs", "candle", "bread", "vase", "mugs"]
    study = ["open_book", "papers", "candle", "flasks", "papers"]
    pool = study if theme in ("uni", "dark") or "library" in g.id or "elder" in g.id else food
    n = 0
    for y in range(g.h):
        for x in range(g.w):
            if g.g[y][x] == "x" and (x, y) not in busy and hsh(x, y, 81) % 10 < 7:
                objects.append([pool[(hsh(x, y, 82) + n) % len(pool)], x * T + 8, y * T + T + 1])
                n += 1


def is_interior(mid):
    return mid in INTERIOR_MAPS or mid.startswith("home_")


def base_cat(mid):
    if mid in FOREST_MAPS:
        return "dgrass"
    if mid in ("slaver_den", "ice_cave"):
        return "cave"
    if mid in SNOW_MAPS:
        return "snow"
    if mid in ("zant", "millishion"):
        return "cobble"
    if mid == "red_jaw":
        return "dirt_flat"
    if mid == "manor":
        return "stone"
    if is_interior(mid):
        return "plank"
    if mid in ("mine", "wasteland", "ruins", "stone_forest", "necross") or mid.startswith("lab_"):
        return "cave"
    if mid in ("desert", "rapan", "begaritt_dunes"):
        return "stone"
    if mid == "wind_port":
        return "cobble"
    if mid == "ship":
        return "plank"
    if mid == "rikarisu":
        return "cobble_dark"
    return "grass"


CHAR_CAT = {
    " ": "void", ".": "grass", ",": "grass", '"': "grass", "w": "grass", ":": "dirt", "=": "cobble", "g": "cobble",
    "~": "water", "B": "water", "G": "dgrass", "#": "wall", "S": "city_wall", "-": "plank", "+": "stone",
    "m": "rug", "K": "rug_blue", "E": "mat", "v": "cave", "V": "cave_wall",
    ";": "dirt_flat", "_": "cobble_dark", "%": "stone_green", "I": "ice",
}


def categories(g):
    """Тип земли каждой клетки. Под предметами — то, что вокруг них (по большинству соседей)."""
    base = base_cat(g.id)
    cat = [[None] * g.w for _ in range(g.h)]
    for y in range(g.h):
        for x in range(g.w):
            ch = g.g[y][x]
            if ch in CHAR_CAT:
                c = CHAR_CAT[ch]
                if g.id in FOREST_MAPS and c == "grass":
                    c = "dgrass"
                if g.id in SNOW_MAPS and c in ("grass", "dgrass"):
                    c = "snow"
                cat[y][x] = c
    for y in range(g.h):
        for x in range(g.w):
            if cat[y][x] is not None:
                continue
            ch = g.g[y][x]
            if ch in "TYtoL" and g.id not in ("mine", "slaver_den") and g.id not in DEMON_MAPS:
                cat[y][x] = "snow" if g.id in SNOW_MAPS else "dgrass" if (ch == "Y" or g.id in FOREST_MAPS) else "grass"
                continue
            votes = Counter()
            for r in (1, 2, 3):
                for dy in range(-r, r + 1):
                    for dx in range(-r, r + 1):
                        c = g.get(x + dx, y + dy)
                        if c in CHAR_CAT and CHAR_CAT[c] not in ("wall", "city_wall", "cave_wall", "void", "water"):
                            votes[CHAR_CAT[c]] += 1
                if votes:
                    break
            cat[y][x] = votes.most_common(1)[0][0] if votes else base
    if g.id in SNOW_MAPS:
        for y in range(g.h):
            for x in range(g.w):
                if cat[y][x] in ("grass", "dgrass"):
                    cat[y][x] = "snow"
    # одинокие серые плитки посреди другой земли смотрятся как дырки — закрашиваем соседней
    for y in range(1, g.h - 1):
        for x in range(1, g.w - 1):
            if cat[y][x] == "stone_green":
                near = [cat[y + dy][x + dx] for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))]
                if "stone_green" not in near:
                    good = [c for c in near if c not in ("wall", "city_wall", "cave_wall", "void", "water")]
                    if good:
                        cat[y][x] = Counter(good).most_common(1)[0][0]
    return cat


# города и деревни, где у домов появляются клумбы, ящики и кусты
TOWNS = {"buena", "roa", "rikarisu", "wind_port", "zant", "millishion", "rosenberg", "sharia", "rapan", "ars", "irel", "necross"}
FREE = set('.,:=_;+G"')


def walkable(g):
    return {(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] not in SOLID}


def flood(cells, start):
    seen = {start}
    st = [start]
    while st:
        x, y = st.pop()
        for c in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if c in cells and c not in seen:
                seen.add(c)
                st.append(c)
    return seen


def fill_towns(g):
    """Пустые площади больших городов: жилые дома, скверики с деревом и лавкой, телеги, фонари."""
    plan = {"roa": 7, "sharia": 8, "ars": 11, "millishion": 9, "rikarisu": 7, "wind_port": 6, "zant": 5, "rosenberg": 6, "rapan": 7,
            "irel": 5}.get(g.id, 0)
    if not plan:
        return
    paved = set("=_+") if g.id not in ("rosenberg", "irel") else set(".=_")
    busy = set()
    for x, y in g.points.values():
        for dy in range(-2, 3):
            for dx in range(-2, 3):
                busy.add((x + dx, y + dy))
    for x, y, w, h in g.rects.values():
        for yy in range(y - 2, y + h + 2):
            for xx in range(x - 2, x + w + 2):
                busy.add((xx, yy))
    start = tuple(g.points.get("entry") or next(iter(g.points.values())))
    demon = g.id in DEMON_MAPS
    homes = (["house_round", "house_dark", "house_wood", "house_orange2"] if demon else
             ["house_orange2", "house_beige", "house_red", "house_wood", "house_orange", "house_dark"])
    spots = []
    for y in range(3, g.h - 9):
        for x in range(3, g.w - 10):
            if all(g.get(xx, yy) in paved and (xx, yy) not in busy for yy in range(y, y + 7) for xx in range(x, x + 8)):
                spots.append((hsh(x, y, 41) % 1000, x, y))
    spots.sort()
    used = []
    filled = []
    k = 0
    for _, x, y in spots:
        if k >= plan:
            break
        if any(abs(x - a) < 9 and abs(y - b) < 8 for a, b in used):
            continue
        before = [row[:] for row in g.g]
        np, ne = len(g.prefabs), len(g.extra)
        was = len(flood(walkable(g), start))
        kind = k % 3
        if kind != 1:
            h = homes[(k + len(g.id)) % len(homes)]
            w, hh, _, _ = HOUSES[h]
            filled.append((x + 2, y + 2, h))
            g.prefab(h, x + 2, y + 2, w, hh, "X")
            for px, py in ((x + 1, y + 1 + hh), (x + 2 + w, y + hh)):
                g.set(px, py, "C" if hsh(px, py, 42) % 2 or demon else "t")
            g.thing("lamp_post", x + 2 + w, y + 2 + hh)
        elif demon:
            g.thing("cart", x + 2, y + 2, 2, 1)
            g.set(x + 4, y + 2, "C")
            g.set(x + 3, y + 4, "C")
            g.thing("lamp_post", x + 5, y + 3)
        else:
            # скверик: трава, дерево, цветы, лавка и фонарь
            for yy in range(y + 1, y + 6):
                for xx in range(x + 1, x + 7):
                    if (xx in (x + 1, x + 6)) and (yy in (y + 1, y + 5)):
                        continue
                    g.set(xx, yy, '"' if hsh(xx, yy, 43) % 4 == 0 else ".")
            big = "blossom" if g.id in ("sharia", "ars", "millishion") else "bigtree"
            g.thing(big, x + 3, y + 3, 2, 1)
            g.set(x + 2, y + 4, "t")
            g.thing("bench", x + 2, y + 5, 3, 1)
            g.thing("lamp_post", x + 6, y + 4)
        now = len(flood(walkable(g), start))
        lost = was - now - sum(1 for yy in range(g.h) for xx in range(g.w) if before[yy][xx] not in SOLID and g.g[yy][xx] in SOLID)
        if lost > 0:
            g.g = before
            del g.prefabs[np:]
            del g.extra[ne:]
            if kind != 1:
                filled.pop()
            continue
        used.append((x, y))
        k += 1
    for x, y, h in filled:
        _, _, dx, dy = HOUSES[h]
        g.set(x + dx, y + dy, "D")
        g.set(x + dx, y + dy + 1, next(iter(paved)) if g.get(x + dx, y + dy + 1) in SOLID else g.get(x + dx, y + dy + 1))
        g.point(f"lock{g.locks}_door", x + dx, y + dy)
        g.locks += 1


# какие города перестраивать: чем засыпать кварталы между улицами
STREETS = {"roa": "green", "sharia": "green", "ars": "green", "millishion": "green", "zant": "green", "wind_port": "port", "rikarisu": "demon",
           "rapan": "desert", "irel": "village", "buena": "village", "doldia": "village", "rosenberg": "snow"}
# сколько ещё домов поставить вдоль улиц
ROWS = {"ars": 10, "millishion": 8, "roa": 6, "sharia": 5, "zant": 3, "rikarisu": 5, "wind_port": 3, "rapan": 5, "irel": 3, "rosenberg": 3}


def lay_streets(g):
    """Вместо сплошной мостовой — улицы: к каждой двери и точке ведёт дорога, между ними кварталы с зеленью и дворами."""
    style = STREETS.get(g.id)
    if not style:
        return
    import heapq
    village = style in ("village", "snow")
    paved = {"rikarisu": "_", "buena": ":", "doldia": ":", "rosenberg": ":"}.get(g.id, "=")
    soil = {"green": ".", "port": ";", "demon": ";", "desert": "+", "village": ".", "snow": "."}[style]
    was_road = {(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] in ":="}
    if style == "desert" or village:  # земля — это и есть кварталы, улицы мостим поверх
        for y in range(g.h):
            for x in range(g.w):
                if g.g[y][x] == soil:
                    g.g[y][x] = paved
    start = tuple(g.points.get("entry") or next(iter(g.points.values())))
    cells = walkable(g)
    reach = flood(cells, start)

    # узлы: всё, куда ходит игрок. Дальние — первыми, чтобы сначала легли главные улицы
    nodes = {tuple(p) for k, p in g.points.items() if not village or k.endswith("_door") or k in ("entry", "well", "square", "market")}
    for k, (x, y, w, h) in g.rects.items():
        if not village or k.startswith("exit_"):
            nodes.add((x + w // 2, y + h // 2))
    fixed = []
    for x, y in nodes:
        if (x, y) in reach:
            fixed.append((x, y))
        else:
            for dx, dy in ((0, 1), (0, -1), (1, 0), (-1, 0)):
                if (x + dx, y + dy) in reach:
                    fixed.append((x + dx, y + dy))
                    break
    # площадь (другое мощение) — центр сети
    square = {(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] in "_+" and paved == "="}
    if style == "desert":
        square = set()
    if village:  # старые дороги остаются — новые тропинки подходят к ним
        square = set(was_road)
    net = set(square & reach) or {start}
    line = set()
    fixed.sort(key=lambda p: (-(abs(p[0] - start[0]) + abs(p[1] - start[1])), p))
    fixed.insert(0, start)

    def near_solid(x, y):
        return sum((x + dx, y + dy) not in reach for dx in (-1, 0, 1) for dy in (-1, 0, 1))

    for node in fixed:
        if node in net:
            continue
        # путь к сети: повороты дорогие, по готовой улице — почти даром
        best = {}
        heap = [(0.0, node, (0, 0), None)]
        back = {}
        goal = None
        while heap:
            d, p, dr, pr = heapq.heappop(heap)
            if (p, dr) in best:
                continue
            best[(p, dr)] = d
            back[(p, dr)] = pr
            if p in net:
                goal = (p, dr)
                break
            for nd in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                q = (p[0] + nd[0], p[1] + nd[1])
                if q not in reach or (q, nd) in best:
                    continue
                if village and g.get(*q) in "wB~":
                    continue
                c = 1 + near_solid(*q) * 0.12 + (0 if dr in (nd, (0, 0)) else 3.5)
                if g.get(*q) not in paved + "_+:":
                    c += 1.5
                heapq.heappush(heap, (d + c, q, nd, (p, dr)))
        while goal is not None:
            line.add(goal[0])
            net.add(goal[0])
            goal = back[goal]
    # улицы в три клетки, у дверей — в две
    street = set()
    if village:
        for x, y in line:
            for c in ((x, y), (x + 1, y), (x, y + 1), (x + 1, y + 1)):
                street.add(c)
        street |= was_road
    for x, y in line if not village else ():
        for dx in (0, 1) if near_solid(x, y) else (-1, 0, 1):
            for dy in (0, 1) if near_solid(x, y) else (-1, 0, 1):
                street.add((x + dx, y + dy))
    for x, y in nodes if not village else ():
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                street.add((x + dx, y + dy))
    for x, y in square if not village else ():
        for dx in (-1, 0, 1):
            for dy in (-1, 0, 1):
                street.add((x + dx, y + dy))
    for k, (x, y, w, h) in g.rects.items() if not village else ():
        for yy in range(y - 1, y + h + 1):
            for xx in range(x - 1, x + w + 1):
                street.add((xx, yy))
    if style == "port":  # набережная
        for y in range(g.h):
            for x in range(g.w):
                if any(g.get(x, y + d) in ("~", "B") for d in (1, 2, 3)):
                    street.add((x, y))
    if g.id == "zant":
        for y in range(g.h):
            for x in range(g.w):
                if any(g.get(x, y + d) in ("~", "B") for d in (1, 2, 3)):
                    street.add((x, y))
    # прилавки стоят на мостовой
    for y in range(g.h):
        for x in range(g.w):
            if g.g[y][x] in "MOu" and not village:
                for dx in (-1, 0, 1, 2):
                    for dy in (-1, 0, 1, 2):
                        street.add((x + dx, y + dy))

    free = {(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] == paved and (x, y) not in street}
    # только цельные кварталы: узкие полоски и огрызки остаются мостовой
    solid2 = {(x, y) for y in range(g.h) for x in range(g.w) if g.g[y][x] in "X^"}
    block = set()
    for x, y in free:
        q = [(x + dx, y + dy) for dx in (0, 1) for dy in (0, 1)]
        if all(c in free or c in solid2 for c in q):
            block |= {c for c in q if c in free}
    seen = set()
    lots = []
    for c in sorted(block):
        if c in seen:
            continue
        lot = flood(block, c)
        seen |= lot
        if len(lot) >= 10:
            lots.append(lot)
    if village:  # всё, что не дорога, — снова трава (снег)
        for x, y in free:
            g.g[y][x] = soil
    # дома вдоль улиц: фасадом к мостовой
    homes_ = {"green": ["house_orange", "house_beige", "house_red", "house_wood", "house_orange2", "house_dark"],
              "port": ["house_wood", "house_beige", "house_round"], "demon": ["house_round", "house_dark", "house_beige", "house_wood"],
              "desert": ["house_beige", "house_round", "house_orange2"], "village": ["house_wood", "house_orange2", "house_beige"],
              "snow": ["house_wood", "house_dark", "house_round"]}[style]
    ground_ = set().union(*lots) if lots else set()
    near_points = {(px + dx, py + dy) for px, py in g.points.values() for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    spots = []
    for x, y in sorted(ground_):
        kind = homes_[hsh(x, y, 71) % len(homes_)]
        w, h, dx, _ = HOUSES[kind]
        foot = [(xx, yy) for xx in range(x - 1, x + w + 1) for yy in range(y, y + h)]
        if not all(c in ground_ and c not in near_points for c in foot):
            continue
        front = [(xx, y + h) for xx in range(x, x + w)]
        gap = 0
        if not all(c in street and g.get(*c) == paved for c in front):
            gap = 1
            if not all(c in ground_ or c in street for c in front) or not all((xx, y + h + 1) in street and g.get(xx, y + h + 1) == paved for xx in range(x, x + w)):
                continue
        spots.append((hsh(x, y, 72) % 1000, x, y, kind, gap))
    spots.sort()
    placed = []
    for _, x, y, kind, gap in spots:
        if len(placed) >= ROWS.get(g.id, 0):
            break
        if any(abs(x - a) < 6 and abs(y - b) < 6 for a, b in placed):
            continue
        w, h, dx, _ = HOUSES[kind]
        g.locked(x, y, kind)
        placed.append((x, y))
        for yy in range(y, y + h):
            for xx in range(x, x + w):
                for lot in lots:
                    lot.discard((xx, yy))
        if gap:
            for xx in (x + dx, x + dx + 1):
                for lot in lots:
                    lot.discard((xx, y + h))
    keep = {tuple(p) for p in g.points.values()}
    zones = {(xx, yy) for x, y, w, h in g.rects.values() for xx in range(x - 1, x + w + 1) for yy in range(y - 1, y + h + 1)}

    def solid_ok(x, y):
        return (x, y) not in keep and (x, y) not in zones and all((x + dx, y + dy) not in keep for dx in (-1, 0, 1) for dy in (-1, 0, 1))

    base = len(flood(walkable(g), start))

    def try_set(x, y, ch):
        nonlocal base
        old = g.g[y][x]
        if old in SOLID or not solid_ok(x, y):
            return False
        g.g[y][x] = ch
        now = len(flood(walkable(g), start))
        if now < base - 1:
            g.g[y][x] = old
            return False
        base = now
        return True

    for n, lot in enumerate(lots):
        for x, y in lot:
            g.g[y][x] = soil
        # внутренность участка (не край) — там деревья, грядки, поклажа
        deep = [(x, y) for x, y in sorted(lot) if all((x + dx, y + dy) in lot for dx in (-1, 0, 1) for dy in (-1, 0, 1))]
        edge = [c for c in sorted(lot) if c not in deep]
        kind = (n + len(g.id)) % 4
        if style == "snow":
            for x, y in sorted(lot):
                r = hsh(x, y, 63) % 100
                if r < (8 if (x, y) in deep else 2):
                    try_set(x, y, "Y")
                elif r < 10:
                    try_set(x, y, "C" if r % 2 else "o")
        elif style in ("green", "village"):
            for x, y in sorted(lot):
                r = hsh(x, y, 61) % 100
                if (x, y) in deep:
                    if kind == 2 and len(deep) >= 12:
                        continue
                    if r < (9 if style == "green" else 5):
                        try_set(x, y, "T")
                    elif r < 15:
                        try_set(x, y, "t")
                    elif r < 27:
                        g.g[y][x] = '"'
                elif r < 7:
                    try_set(x, y, "t")
                elif r < 16:
                    g.g[y][x] = '"'
            if kind == 2 and len(deep) >= 12:
                garden(g, deep, try_set)
        else:
            for x, y in sorted(lot):
                r = hsh(x, y, 62) % 100
                if (x, y) in deep:
                    if r < (5 if style != "desert" else 2):
                        try_set(x, y, "T")
                    elif r < (12 if style != "desert" else 6):
                        try_set(x, y, "o")
                    elif r < (20 if style == "port" else 14):
                        try_set(x, y, "C")
                elif r < (5 if style != "desert" else 3):
                    try_set(x, y, "o" if style == "demon" else "C")


def garden(g, deep, try_set):
    """Огород: забор вокруг, внутри грядки."""
    xs, ys = [x for x, _ in deep], [y for _, y in deep]
    best = None
    s = set(deep)
    for x0 in range(min(xs), max(xs) + 1):
        for y0 in range(min(ys), max(ys) + 1):
            for w in range(4, 9):
                for h in range(3, 7):
                    if all((x, y) in s for x in range(x0, x0 + w) for y in range(y0, y0 + h)):
                        if best is None or w * h > best[2] * best[3]:
                            best = (x0, y0, w, h)
    if not best:
        return
    x0, y0, w, h = best
    for x in range(x0, x0 + w):
        for y in range(y0, y0 + h):
            rim = x in (x0, x0 + w - 1) or y in (y0, y0 + h - 1)
            if rim:
                if not (y == y0 + h - 1 and x == x0 + w // 2):  # калитка
                    try_set(x, y, "f")
            else:
                g.g[y][x] = "w"


def dress_towns(g):
    """Обжитые дворы: клумбы у фасадов, ящики и бочки у стен. Проходы, двери и точки остаются свободны."""
    if g.id not in TOWNS:
        return
    busy = set()
    for x, y in g.points.values():
        for dy in range(-1, 2):
            for dx in range(-1, 2):
                busy.add((x + dx, y + dy))
    for x, y, w, h in g.rects.values():
        for yy in range(y - 1, y + h + 1):
            for xx in range(x - 1, x + w + 1):
                busy.add((xx, yy))
    start = tuple(g.points.get("entry") or next(iter(g.points.values())))
    cells = walkable(g)
    if start not in cells:
        return
    before = flood(cells, start)

    def put(x, y, ch):
        if (x, y) in busy or g.get(x, y) not in FREE:
            return False
        old = g.g[y][x]
        g.g[y][x] = ch
        if ch in SOLID:
            now = flood(walkable(g), start)
            if len(now) < len(before) - put.lost - 1:
                g.g[y][x] = old
                return False
            put.lost += 1
        return True

    put.lost = 0
    green = g.id not in DEMON_MAPS and g.id not in SNOW_MAPS and g.id != "necross"
    for kind, px, py, w, h in list(g.prefabs):
        if kind not in HOUSES:
            continue
        for i in range(w):
            r = hsh(px + i, py, 31) % 100
            if green and r < 60:
                put(px + i, py + h, '"')
            elif r < 22:
                put(px + i, py + h, "C")
        for side in (px - 1, px + w):
            for k in (1, 2):
                r = hsh(side, py + h - k, 32) % 100
                if r < 34:
                    put(side, py + h - k, "C")
                elif green and r < 62:
                    put(side, py + h - k, "t")


SAME = {
    "dirt": {"dirt"},
    "water": {"water"},
    "cobble": {"cobble", "stone", "city_wall", "wall"},
    "ice": {"ice"},
}


def autotile(cat, g, x, y, name, kind):
    m = 0
    for bit, (dx, dy) in ((1, (0, -1)), (2, (1, 0)), (4, (0, 1)), (8, (-1, 0))):
        nx, ny = x + dx, y + dy
        if not (0 <= nx < g.w and 0 <= ny < g.h):
            m |= bit
            continue
        if cat[ny][nx] in SAME[kind] or (kind == "dirt" and g.g[ny][nx] == "D"):
            m |= bit
        elif kind == "dirt" and cat[ny][nx] not in ("grass", "dgrass", "snow"):
            m |= bit  # рядом не трава — кромку нарисует слой краёв
    return f"{name}_{m}"


def inner_corners(g, cat, x, y, t, overlay):
    """Берег или тропа поворачивает внутрь: соседи по сторонам — свои, а по диагонали — трава. Кладём скруглённый уголок."""
    kind, _, mask = t.rpartition("_")
    if kind not in ("water", "watd", "ice", "dirt", "dirt_dark") or not mask.isdigit() or t == "dirt_dark_15" and cat[y][x] == "dirt_flat":
        return
    if kind == "water" and g.id in SEA_MAPS:
        return
    m = int(mask)
    for side, bits, dx, dy in (("nw", 9, -1, -1), ("ne", 3, 1, -1), ("sw", 12, -1, 1), ("se", 6, 1, 1)):
        nx, ny = x + dx, y + dy
        if m & bits == bits and 0 <= nx < g.w and 0 <= ny < g.h and cat[ny][nx] in ("grass", "dgrass", "snow") \
                and all(cat[yy][xx] == cat[y][x] for xx, yy in ((nx, y), (x, ny))):
            overlay.append([x, y, GROUND[f"ic_{kind}_{side}"]])


def wheat(g, x, y):
    n = g.get(x, y - 1) == "w"
    s = g.get(x, y + 1) == "w"
    w = g.get(x - 1, y) == "w"
    e = g.get(x + 1, y) == "w"
    key = ("t" if not n else "b" if not s else "") + ("l" if not w else "r" if not e else "")
    return "wheat_" + (key if key else "c")


def wall_tile(g, x, y, ch, top, face):
    below = g.get(x, y + 1)
    return face if below not in (None, ch, " ") and below not in "#SV" else top


# кто на кого заходит на границе: больше число — сверху
PRIO = {"water": 0, "ice": 0, "stone_green": 2, "dirt_flat": 3, "cave": 4, "cobble_dark": 5, "cobble": 6, "dirt": 6.5, "stone": 7,
        "dgrass": 9, "grass": 9.5, "snow": 10}
EDGE_OF = {"dirt_flat": "dirt_dark"}
SIDES = (("n", 0, -1), ("s", 0, 1), ("w", -1, 0), ("e", 1, 0))


def edges(g, cat, x, y, overlay):
    """Рваные края: более «высокая» земля соседней клетки заходит на эту."""
    c = cat[y][x]
    if c not in PRIO:
        return

    def at(xx, yy):
        return cat[yy][xx] if 0 <= xx < g.w and 0 <= yy < g.h else None

    done = set()
    for side, dx, dy in SIDES:
        n = at(x + dx, y + dy)
        if n is None or n == c:
            continue
        if c == "water":
            # у берега — пена (кроме травяных берегов: у них своя кромка в тайле воды)
            if g.id in SEA_MAPS and g.get(x, y) == "~" and n in ("cobble", "stone", "plank", "dirt", "cave", "dirt_flat"):
                overlay.append([x, y, GROUND[f"e_foam_{side}{1 + hsh(x, y, 11) % 2}"]])
            continue
        if n not in PRIO or n == "water" or n == "ice" or PRIO[n] <= PRIO[c] or c == "ice":
            continue
        if c == "dirt" and n in ("grass", "dgrass"):
            continue  # кромка уже в тайле дорожки
        overlay.append([x, y, GROUND[f"e_{EDGE_OF.get(n, n)}_{side}{1 + hsh(x, y, 12) % 2}"]])
        done.add(side)
    for side, dx, dy in (("ne", 1, -1), ("nw", -1, -1), ("se", 1, 1), ("sw", -1, 1)):
        n = at(x + dx, y + dy)
        if n not in PRIO or n in ("water", "ice") or c in ("water", "ice") or n == c or PRIO[n] <= PRIO[c]:
            continue
        if side[0] in done or side[1] in done or at(x + dx, y) == n or at(x, y + dy) == n:
            continue
        if c == "dirt" and n in ("grass", "dgrass"):
            continue
        overlay.append([x, y, GROUND[f"e_{EDGE_OF.get(n, n)}_{side}"]])


# мелочи на земле: вид земли → (детали, сколько на 1000 клеток)
DETAILS = {
    "grass": (("tall1", "tall2", "tall2", "clover", "clover", "fl_white", "fl_red", "fl_blue"), 90),
    "dgrass": (("tall1", "tall2", "clover", "shroom", "leaf1", "leaf1", "fl_white"), 90),
    "cobble": (("crack1", "crack2", "crack3", "crack1", "pebble1", "moss1", "moss2"), 55),
    "cobble_dark": (("crack1", "crack2", "crack3", "pebble1", "pebble2", "moss1"), 55),
    "stone": (("sandstone1", "sandstone2", "ripple1", "ripple2", "ripple1", "ripple2", "bones1"), 60),
    "cave": (("pebble1", "pebble2", "pebble3", "crack2", "crack3", "bones2"), 55),
    "dirt": (("pebble1", "pebble2", "crack3"), 35),
    "dirt_flat": (("pebble1", "pebble2", "crack1"), 45),
    "stone_green": (("crack1", "crack2", "moss1", "moss2", "pebble3"), 70),
}
RAINY = {"great_forest", "doldia"}


def detail(g, c, ch, x, y, overlay):
    if ch not in '.,:=_;%v+G' or c not in DETAILS or is_interior(g.id):
        return
    names, rate = DETAILS[c]
    if hsh(x, y, 21) % 1000 >= rate:
        return
    name = names[hsh(x, y, 22) % len(names)]
    if name.startswith("bones") and g.id not in DEMON_MAPS and g.id not in ("desert", "begaritt_dunes", "red_jaw"):
        name = "pebble1" if c != "stone" else "ripple1"
    if g.id in ("fittoa_ruins",) and c in ("cobble", "dirt", "grass") and hsh(x, y, 23) % 3 == 0:
        name = "ash"
    if g.id in RAINY and hsh(x, y, 24) % 4 == 0:
        name = "puddle"
    if g.id in SNOW_MAPS:
        return
    overlay.append([x, y, GROUND["d_" + name]])


SOIL = {"grass", "dgrass", "snow", "stone", "cave", "dirt_flat"}


def build(g):
    cat = categories(g)
    dark_path = g.id in FOREST_MAPS
    ground = [[0] * g.w for _ in range(g.h)]
    overlay = []
    objects = []
    for y in range(g.h):
        for x in range(g.w):
            ch = g.g[y][x]
            c = cat[y][x]
            # --- земля
            if c == "void":
                t = "void"
            elif c == "water":
                t = "water_15" if g.id in SEA_MAPS else autotile(cat, g, x, y, "watd" if g.id in FOREST_MAPS else "water", "water")
            elif c == "dirt":
                t = "dirt_snow_15" if g.id in SNOW_MAPS else autotile(cat, g, x, y, "dirt_dark" if dark_path else "dirt", "dirt")
            elif c == "ice":
                t = autotile(cat, g, x, y, "ice", "ice")
            elif c == "snow":
                r = hsh(x, y, 5) % 100
                t = f"snow_t{1 + hsh(x, y, 6) % 4}" if r < 5 else "snow_15"
            elif c == "cobble":
                t = autotile(cat, g, x, y, "cobble", "cobble")
            elif c == "wall":
                t = wall_tile(g, x, y, "#", "wall_top", "wall_face")
            elif c == "city_wall":
                t = wall_tile(g, x, y, "S", "city_wall_top", "city_wall_face")
            elif c == "cave_wall":
                t = wall_tile(g, x, y, "V", "cave_wall_top", "cave_wall_face")
            elif c == "cave":
                t = "cave_15"
            elif c == "dirt_flat":
                t = "dirt_dark_15"
            elif c in ("cobble_dark", "stone_green"):
                t = c
            elif c in ("plank", "stone", "rug", "rug_blue", "mat"):
                t = c
            elif c == "dgrass":
                r = hsh(x, y, 5) % 100
                t = f"dgrass_t{1 + hsh(x, y, 6) % 4}" if r < 7 else "dgrass"
            else:
                r = hsh(x, y, 5) % 100
                t = f"grass_t{1 + hsh(x, y, 6) % 4}" if r < 6 else "grass"
            if is_interior(g.id) and c in ("plank", "stone", "rug", "rug_blue", "mat", "wall"):
                floor, slab, side, rug1, rug2 = room_theme(g.id)
                v = 1 + hsh(x, y, 91) % 4
                if c == "wall":
                    if t == "wall_face":
                        t = f"wl_{side}_{1 + (x % 3)}"
                else:
                    near = Counter(cat[yy][xx] for yy in range(max(0, y - 2), min(g.h, y + 3)) for xx in range(max(0, x - 2), min(g.w, x + 3))
                                   if cat[yy][xx] in ("plank", "stone"))
                    under = c if c in ("plank", "stone") else (near.most_common(1)[0][0] if near else "plank")
                    t = f"fl_{floor if under == 'plank' else slab}_{v}"
                    if c in ("rug", "rug_blue"):
                        m = sum(b for b, dx, dy in ((1, 0, -1), (2, 1, 0), (4, 0, 1), (8, -1, 0))
                                if 0 <= x + dx < g.w and 0 <= y + dy < g.h and cat[y + dy][x + dx] == c)
                        overlay.append([x, y, GROUND[f"rg_{rug1 if c == 'rug' else rug2}_{m}"]])
                    elif c == "mat":
                        overlay.append([x, y, GROUND["o_mat"]])
            # живая земля: бесшовный узор вместо ровного цвета (tools/build_soil.py)
            shore = t  # вид берега нужен внутренним углам
            if t in ("water_15", "watd_15", "ice_15") and not is_interior(g.id):
                t = f"so_{'ice' if c == 'ice' else 'water'}_{x % 6 + y % 6 * 6}"
            if c in SOIL and not is_interior(g.id):
                t = f"so_{c}_{x % 6 + y % 6 * 6}"
            ground[y][x] = GROUND[t]
            # --- поверх земли
            inner_corners(g, cat, x, y, shore, overlay)
            edges(g, cat, x, y, overlay)
            detail(g, c, ch, x, y, overlay)
            if ch == '"':
                overlay.append([x, y, GROUND[f"flower{1 + hsh(x, y, 3) % 4}"]])
            elif ch == "B":
                overlay.append([x, y, GROUND["plank"]])
            elif ch == "w":
                overlay.append([x, y, GROUND[wheat(g, x, y)]])
            # --- объекты (центр по x, низ по y)
            cx = x * T + T // 2
            by = y * T + T
            if ch == "T" and g.id == "desert":
                if (x + y) % 2 == 0 or not any(g.get(x + dx, y + dy) == "T" for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    objects.append([("tree2", "tree1")[hsh(x, y) % 2], cx, by + 4])
            elif ch in "TY" and g.id in DEMON_MAPS:
                if (x + y) % 2 == 0 or not any(g.get(x + dx, y + dy) in ("T", "Y") for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    objects.append([("dead_tree", "dead_tree", "big_stump")[hsh(x, y, 2) % 3], cx, by + 4])
            elif ch in "TY" and g.id in SNOW_MAPS:
                if (x + y) % 2 == 0 or not any(g.get(x + dx, y + dy) in ("T", "Y") for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    objects.append(["pine", cx + (hsh(x, y, 9) % 3) - 1, by + 4])
            elif ch in "TY":
                nb = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if g.get(x + dx, y + dy) in ("T", "Y"))
                if (x + y) % 2 == 0 or nb == 0:
                    if ch == "T":
                        kind = ("tree1", "tree2", "tree3", "tree1", "tree2")[hsh(x, y) % 5]
                        if g.id == "roa" and hsh(x, y, 3) % 4 == 0:
                            kind = "tree_yellow"
                    else:
                        kind = "pine" if hsh(x, y, 2) % 29 else "dead_tree"
                    objects.append([kind, cx + (hsh(x, y, 9) % 3) - 1, by + 4])
            elif ch == "t":
                objects.append([("bush", "bush2", "bush3", "fern")[hsh(x, y, 4) % 4], cx, by])
            elif ch == "o" and CAVES.get(g.id) in ("ice", "sokas"):
                objects.append(["ice_crystal" if g.id == "ice_cave" else "glowshroom", cx, by])
            elif ch == "o":
                if g.id in DEMON_MAPS:
                    crowd = sum(1 for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)) if g.get(x + dx, y + dy) == "o")
                    if crowd >= 2:
                        if (x + y) % 2 == 0:
                            objects.append([("boulder_grey", "boulder")[hsh(x, y, 7) % 2], cx + 8, by + 2])
                    else:
                        objects.append([("rock", "rock2", "boulder_grey", "rock2")[hsh(x, y, 7) % 4], cx, by])
                else:
                    objects.append([("rock", "rock2", "stump", "rock")[hsh(x, y, 7) % 4] if g.id != "mine"
                                    else ("rock", "rock2")[hsh(x, y, 7) % 2], cx, by])
            elif ch == "u":
                objects.append(["well", cx, by])
            elif ch == "y":
                objects.append(["sign", cx, by])
            elif ch == "d":
                objects.append(["scarecrow", cx, by])
            elif ch == "M":
                objects.append(["stall", cx, by])
            elif ch == "C":
                objects.append([("crate", "barrel", "sack", "crate")[hsh(x, y, 8) % 4], cx, by])
            elif ch == "c":
                objects.append(["chest", cx, by])
            elif ch == "k":
                objects.append([("shelf", "shelf", "shelf_empty")[hsh(x, y, 2) % 3] if g.id != "guild" else "shelf",
                                cx, by])
            elif ch == "p":
                objects.append(["plant", cx, by])
            elif ch == "h":
                objects.append(["chair", cx, by - 1])
            elif ch == "q":
                objects.append(["board", cx, by])
            elif ch == "F":
                objects.append(["oven", cx, by])
            elif ch == "r":
                objects.append(["ore", cx, by])
            elif ch == "*":
                objects.append([("crystal", "crystal2")[hsh(x, y, 2) % 2], cx, by])
            elif ch == "f":
                hor = g.get(x - 1, y) == "f" or g.get(x + 1, y) == "f"
                ver = g.get(x, y - 1) == "f" or g.get(x, y + 1) == "f"
                objects.append(["fence_h" if hor else "fence_v" if ver else "fence_p", cx, by])
            elif ch == "b":
                if g.get(x, y - 1) != "b":
                    kind = ("bed_red", "bed_blue", "bed_green")[hsh(x, y) % 3]
                    objects.append([kind, cx, by + T if g.get(x, y + 1) == "b" else by])
            elif ch == "x":
                if g.get(x - 1, y) != "x":
                    run = 1
                    while g.get(x + run, y) == "x":
                        run += 1
                    k = 0
                    while k < run:
                        if run - k >= 3:
                            objects.append(["longtable", (x + k) * T + 24, by])
                            k += 3
                        else:
                            objects.append(["small_table" if g.id != "manor" else "desk", (x + k) * T + 8, by])
                            k += 1
            elif ch == "n":
                if g.get(x - 1, y) != "n":
                    run = 1
                    while g.get(x + run, y) == "n":
                        run += 1
                    k = 0
                    while k < run:
                        if run - k >= 3:
                            objects.append(["counter", (x + k) * T + 24, by])
                            k += 3
                        else:
                            objects.append(["small_table", (x + k) * T + 8, by])
                            k += 1
    for kind, x, y, w, hh in g.prefabs:
        objects.append([kind, x * T + w * T // 2, (y + hh) * T])
    for kind, px, py in g.extra:
        objects.append([kind, px, py])
    furnish(g, objects)
    carve(g, cat, ground, overlay, objects)
    return ground, overlay, objects


# точки ранних историй (scenes_early): люди и места, добавленные после отрисовки карт
STORY_POINTS = {
    "greyrat_house": {"meet_hero": (10, 8), "meet_rudeus": (11, 8), "meet_paul": (13, 8), "meet_roxy": (12, 9)},
    "roa": {"tim": (11, 21)},
    "fittoa_ruins": {"tim_spot": (25, 23)},
    "rikarisu": {"oma": (24, 11)},
    "millishion": {"mia": (27, 22)},
    "rosenberg": {"bernt": (24, 36)},
    "sharia": {"ghost_student": (40, 8)},
    "superd_forest": {"cap_baby": (46, 14)},
}
STORY_AREAS = {
    "roa": {"thief_area": (10, 20, 8, 3)},
    "north_road": {"old_pine": (19, 21, 3, 2)},
}


LOCKS = {}


def save(g):
    for k, (x, y) in STORY_POINTS.get(g.id, {}).items():
        g.point(k, x, y)
    for k, a in STORY_AREAS.get(g.id, {}).items():
        g.area(k, *a)
    if not is_interior(g.id):
        g.make_points_walkable({"forest": "G", "roa": "=", "mine": "v", "wasteland": "v", "ruins": "%",
                                "rikarisu": "_", "desert": "+", "wind_port": "=", "ship": "-", "great_forest": "G",
                                "slaver_den": "v", "zant": "=", "millishion": "=", "red_jaw": ";", "necross": "v",
                                "stone_forest": "v"}.get(g.id, "."))
    fill_towns(g)
    lay_streets(g)
    dress_towns(g)
    ground, overlay, objects = build(g)
    # клетка перед каждой дверью — сюда выходят из домов
    for k in [k for k in g.points if k.endswith("_door")]:
        x, y = g.points[k]
        g.points.setdefault(k[:-5] + "_out", [x, y + 1])
    if g.locks:
        LOCKS[g.id] = g.locks
    data = {
        "id": g.id,
        "w": g.w,
        "h": g.h,
        "rows": ["".join(r) for r in g.g],
        "ground": ground,
        "overlay": overlay,
        "objects": objects,
        "points": g.points,
        "rects": g.rects,
    }
    os.makedirs(OUT, exist_ok=True)
    with open(os.path.join(OUT, g.id + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, separators=(",", ":"))
    return data


def gaps_rect(x, y, w, h):
    return {(xx, yy) for xx in range(x, x + w) for yy in range(y, y + h)}


# ------------------------------------------------------------------ Буэна

def buena():
    g = Grid("buena", 64, 48)
    g.scatter('"', 0.03, 2)
    g.hline(10, 63, 20, ":", 2)
    g.vline(27, 14, 47, ":", 2)
    for y in range(0, 48):
        x = 46 + (1 if 14 < y < 30 else 0)
        for k in range(3):
            g.set(x + k, y, "~")
    for x in range(45, 51):
        for y in (20, 21):
            g.set(x, y, "B" if g.get(x, y) == "~" else ":")
    for x in range(28, 57):
        g.set(x, 40, "B" if g.get(x, 40) == "~" else ":")
    gaps = gaps_rect(27, 46, 2, 2) | gaps_rect(62, 20, 2, 2) | gaps_rect(46, 0, 3, 2) | gaps_rect(46, 46, 3, 2)
    g.tree_border(2, "T", gaps)
    for x in range(0, 64):
        for y in (44, 45):
            if g.get(x, y) not in ("~", ":"):
                g.set(x, y, "T")
    for (x, y) in gaps_rect(46, 0, 3, 2) | gaps_rect(46, 46, 3, 2):
        g.set(x, y, "~")

    # --- дом Грейратов с двором
    g.frame(4, 3, 20, 15, "f", gaps=gaps_rect(10, 17, 3, 1))
    g.rect(5, 4, 18, 13, ".")
    g.scatter('"', 0.06, 3, area=(5, 4, 18, 13))
    door = g.house(10, 5, "house_red")
    g.point("greyrat_door", *door)
    g.point("greyrat_front", door[0], door[1] + 1)
    g.vline(door[0], door[1] + 1, 19, ":")
    g.set(19, 12, "d")
    g.set(20, 12, "d")
    g.point("yard_dummy", 19, 12)
    g.point("yard_paul", 17, 13)
    g.point("yard_gate", 11, 17)
    g.area("yard", 5, 4, 18, 13)
    g.area("yard_gate_zone", 10, 17, 3, 1)
    for p in ((6, 15), (5, 10), (21, 5), (22, 15)):
        g.set(*p, "t")
    g.thing("cart", 6, 6, 2, 1)
    g.thing("hay", 16, 6, 2, 1)
    g.thing("barrel", 14, 7)
    g.point("pet_dog", 8, 13)

    # --- дома деревни
    d = g.house(31, 11, "house_beige")
    g.point("elder_door", *d)
    g.point("elder_front", d[0], d[1] + 1)
    g.vline(d[0], d[1] + 1, 19, ":")
    g.thing("barrel", 34, 14)
    d = g.house(18, 25, "shop")
    g.point("store_door", *d)
    g.point("store_front", d[0], d[1] + 1)
    g.hline(d[0], 27, d[1] + 1, ":")
    g.set(17, 28, "y")
    g.point("store_sign", 17, 28)
    g.thing("crate", 21, 27)
    d = g.house(35, 26, "house_orange")
    g.point("house3_door", *d)
    g.vline(d[0], d[1] + 1, 29, ":")
    g.hline(29, d[0], 29, ":")
    d = g.house(36, 34, "house_orange2")
    g.point("house4_door", *d)
    d = g.house(10, 23, "house_round")
    g.point("house5_door", *d)
    d = g.house(39, 8, "house_wood")
    g.point("house6_door", *d)
    g.thing("hay", 42, 10, 2, 1)
    # колодец и площадь
    g.rect(28, 21, 6, 5, ":")
    g.set(30, 23, "u")
    g.point("well", 30, 23)
    g.point("square", 31, 22)
    g.point("yolka", 36, 23)  # зимой — ёлка на площади
    g.set(33, 21, "y")
    g.point("square_sign", 33, 21)
    g.thing("bench", 31, 25, 3, 1)

    # --- поля
    g.frame(3, 32, 16, 11, "f", gaps=gaps_rect(18, 36, 1, 2))
    g.rect(4, 33, 14, 9, "w")
    g.set(10, 37, "d")
    g.point("field_west", 19, 37)
    g.frame(50, 30, 12, 10, "f", gaps=gaps_rect(55, 39, 2, 1))
    g.rect(51, 31, 10, 8, "w")
    g.point("field_east", 55, 41)
    g.area("field_east_area", 50, 30, 12, 11)
    # пастбище
    g.frame(52, 22, 9, 6, "f", gaps=gaps_rect(52, 24, 1, 2))
    g.point("cow1", 55, 24)
    g.point("cow2", 58, 25)
    g.point("horse", 57, 23)

    # --- холм с большим деревом (у Сильфи)
    g.blob(56, 9, 6, ",", 4, on=(".",))
    g.scatter('"', 0.3, 4, on=(",",))
    g.prefab("bigtree", 55, 8, 3, 2, "L")
    g.vline(56, 11, 19, ":")
    g.point("tree_hill", 56, 12)
    g.point("tree_left", 53, 12)
    g.point("tree_right", 59, 11)
    g.area("tree_area", 50, 4, 12, 12)
    g.point("bully1", 54, 13)
    g.point("bully2", 58, 13)
    g.point("bully3", 56, 14)
    g.point("sylphie_spot", 57, 11)

    # --- выходы и жители
    g.point("exit_forest", 27, 46)
    g.point("from_forest", 27, 43)
    g.point("exit_road", 63, 20)
    g.point("from_road", 61, 20)
    g.area("exit_forest_zone", 26, 46, 4, 2)
    g.area("exit_road_zone", 62, 19, 2, 4)
    g.point("villager1", 29, 19)
    g.point("villager2", 24, 31)
    g.point("farmer", 12, 31)
    g.point("old_woman", 39, 31)
    g.point("kid_b", 35, 22)
    g.point("store_keeper", 20, 31)
    g.point("riverside", 44, 12)
    g.point("fisher", 45, 16)
    g.point("fish_river", 46, 17)
    g.point("chicken1", 14, 28)
    g.point("chicken2", 16, 30)
    g.point("chicken3", 8, 28)
    g.point("cat", 29, 24)
    g.set(43, 6, "c")
    g.point("chest_river", 43, 6)
    g.scatter("t", 0.015, 5)
    g.scatter("o", 0.006, 6)
    g.point("secret_stump", 30, 15)  # тайник: старый пень (слух от бабушки Марты)
    return save(g)


# ------------------------------------------------------------------ интерьеры

def interior(mid, rows, points, rects=None):
    hgt = len(rows)
    w = max(len(r) for r in rows)
    g = Grid(mid, w, hgt)
    for y, r in enumerate(rows):
        assert len(r) == w, (mid, y, len(r), w)
        for x, ch in enumerate(r):
            g.set(x, y, ch)
    for k, v in points.items():
        g.point(k, *v)
    for k, v in (rects or {}).items():
        g.area(k, *v)
    return g


def greyrat_house():
    rows = [
        "#######################",
        "#kkk-#######kk###kkk###",
        "#----#-----##----#---F#",
        "#b-b-#-----x#----#--b-#",
        "#b-b-#-----x#-x--#--b-#",
        "#c---------x#-hk-#----#",
        "##-###-mmm--#----###-##",
        "#F---#-mmm---------p--#",
        "#-xx-#-mmm------------#",
        "#-hh---mmm------xxx---#",
        "#----#-p--------hhh---#",
        "###########EE##########",
    ]
    g = interior("greyrat_house", rows, {
        "entry": (11, 10), "exit_l": (11, 11), "exit_r": (12, 11),
        "bed_hero": (1, 4), "bed_rudeus": (3, 4), "chest_room": (1, 5),
        "study_shelf": (13, 1), "study_table": (14, 4), "study_roxy": (16, 3), "study_shelf2": (15, 5),
        "kitchen": (2, 7), "lilia": (3, 9), "zenith": (9, 8), "paul": (17, 8),
        "parents_bed": (20, 4), "sisters": (19, 4), "rudeus_spot": (4, 4), "hero_wake": (2, 4),
        "fireplace": (1, 7), "family_table": (17, 9), "zenith_room": (19, 3), "yolka": (13, 8),
    }, {"study": (13, 2, 4, 4)})
    g.thing("dresser", 18, 2, 2, 1)
    g.extra.append(("picture", 8 * T + 8, 2 * T - 2))
    g.extra.append(("picture", 15 * T + 8, 2 * T - 2))
    return save(g)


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
    return save(interior("buena_store", rows, {"entry": (7, 6), "exit_l": (7, 7), "exit_r": (8, 7), "keeper": (8, 2),
                                               "counter": (8, 1)}))


def buena_elder():
    rows = [
        "###############",
        "#kk#F#####kkp##",
        "#----#--------#",
        "#b---#--xxx---#",
        "#b---#--hhh---#",
        "#-c----------p#",
        "#######EE######",
    ]
    return save(interior("buena_elder", rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "elder": (9, 2),
                                               "shelf": (2, 1)}))


def guild():
    rows = [
        "#########################",
        "#kk##q###nnnnnnnn###q#kk#",
        "#-----------------------#",
        "#-xx---xx-----------CC--#",
        "#-hh---hh------xx-------#",
        "#--------mmmm--hh--xx---#",
        "#-xx-----mmmm------hh---#",
        "#-hh-----mmmm-----------#",
        "#-------------------p---#",
        "##########EE#############",
    ]
    g = interior("guild", rows, {
        "entry": (10, 8), "exit_l": (10, 9), "exit_r": (11, 9),
        "clerk": (12, 2), "counter": (12, 1), "board": (5, 1), "board2": (20, 1),
        "adv1": (3, 2), "adv2": (17, 4), "adv3": (8, 7), "beast": (21, 6),
    })
    g.extra.append(("banner_red", 3 * T + 8, 2 * T - 4))
    g.extra.append(("banner_red", 18 * T + 8, 2 * T - 4))
    return save(g)


def roa_inn():
    rows = [
        "##################",
        "#kk#nnnn#-------F#",
        "#--------b-b-b-b-#",
        "#-xx-----b-b-b-b-#",
        "#-hh------mm-----#",
        "#F--------mm---p-#",
        "########EE########",
    ]
    return save(interior("roa_inn", rows, {"entry": (8, 5), "exit_l": (8, 6), "exit_r": (9, 6), "keeper": (6, 2),
                                           "beds": (11, 4), "stove": (1, 5), "gambler": (4, 3)}))


def manor():
    """Поместье Бореас: холл и зал Сауроса, кабинет Филиппа, комната Эрис, библиотека, столовая, твоя комната."""
    rows = [
        "################################",
        "#kkk-k#######KKK#######kkkk-kkk#",
        "#-----#+++++++KK++++++#--------#",
        "#-x---#+++++++KK++++++#--xxx---#",
        "#-h---#+p++++hKKh++++p#--hhh---#",
        "#-----#+++++++KK++++++#--------#",
        "##--###+++++++KK++++++##--######",
        "#b----#+++++++KK++++++#------bb#",
        "#b----++++++++KK+++++++------bb#",
        "#c----#+++++++KK++++++#-------c#",
        "#######++++++KKKK+++++#######-##",
        "#kkkkk#+++++KKKKKK++++#-xxxxx--#",
        "#-----++++++KKKKKK+++++-hhhhh--#",
        "#--x--#+p+++KKKKKK+++p#-xxxxx--#",
        "#-----#+++++KKKKKK++++#-hhhhh-p#",
        "################EE##############",
    ]
    g = interior("manor", rows, {
        "entry": (16, 14), "exit_l": (16, 15), "exit_r": (17, 15),
        "sauros": (14, 3), "philip": (25, 2), "eris": (3, 8), "eris_bed": (1, 8),
        "hero_room_bed": (29, 8), "hero_room": (27, 8), "library_shelf": (2, 11), "library": (3, 12),
        "dining": (28, 12), "ghislaine_in": (9, 12), "rudeus_manor": (19, 12), "maid_manor": (24, 9),
        "manor_chest": (30, 9), "eris_chest": (1, 9), "study_desk": (26, 3),
    })
    g.extra.append(("banner_red", 11 * T + 8, 2 * T - 4))
    g.extra.append(("banner_red", 18 * T + 8, 2 * T - 4))
    g.extra.append(("picture", 3 * T + 8, 1 * T + 14))
    return save(g)


# ------------------------------------------------------------------ лес

def forest():
    g = Grid("forest", 56, 44, "G")
    g.scatter("Y", 0.10, 12, on=("G", "."))
    g.scatter("T", 0.05, 13, on=("G", "."))
    for i, (cx, cy, r) in enumerate([(10, 10, 5), (40, 8, 6), (8, 32, 6), (22, 38, 4), (48, 22, 5), (32, 20, 3)]):
        g.blob(cx, cy, r, "Y", 20 + i)
    g.path([(27, 0), (27, 6), (20, 12), (20, 20), (28, 26), (40, 30), (46, 36)])
    g.path([(20, 18), (10, 22), (6, 24)], width=1)
    g.blob(20, 16, 4, ".", 31, on=("G", "Y", "T"))
    g.scatter('"', 0.2, 32, area=(16, 12, 9, 9), on=(".", "G"))
    g.blob(6, 24, 3, '"', 33, on=("G", "Y", "T", "."))
    g.blob(46, 36, 5, ".", 34, on=("G", "Y", "T"))
    g.blob(36, 12, 4, ".", 36, on=("G", "Y", "T"))
    g.blob(36, 12, 3, "~", 35)
    g.smooth("~", ".")
    g.blob(40, 13, 2, ".", 39, on=("G", "Y", "T"))
    for y in range(13, 19):
        if g.get(40, y) != "~":
            g.set(40, y, ".")
    g.scatter("o", 0.02, 37, on=("G", "."))
    g.scatter("t", 0.03, 38, on=("G", "."))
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
    g.point("pond", 36, 16)
    g.point("fish_pond", 36, 16)
    g.set(50, 38, "c")
    g.point("chest_deep", 50, 38)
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
    g.point("slime_king", 40, 12)
    g.point("treant1", 12, 36)
    g.point("mushroom1", 15, 30)
    g.point("snake1", 34, 34)
    g.point("frog1", 32, 12)
    g.point("sign", 29, 4)
    g.set(29, 4, "y")
    g.point("bounty", 40, 13)
    g.point("legend", 19, 13)  # легендарный монстр (по слухам)
    return save(g)


# ------------------------------------------------------------------ дорога в Роа (со входом в шахту)

def road():
    g = Grid("road", 64, 22)
    g.scatter('"', 0.03, 42)
    g.tree_border(2, "T", gaps_rect(0, 10, 2, 2) | gaps_rect(62, 10, 2, 2))
    g.scatter("T", 0.06, 43)
    g.scatter("t", 0.03, 44)
    g.scatter("o", 0.015, 45)
    g.hline(0, 63, 10, ":", 2)
    g.blob(20, 5, 3, "~", 46)
    g.smooth("~", ".")
    g.frame(41, 13, 8, 6, "f", gaps=gaps_rect(41, 15, 1, 2))
    g.rect(42, 14, 6, 4, "w")
    # тропа к шахте на севере: скала с проходом
    for x in range(42, 52):
        for y in range(0, 3):
            g.set(x, y, "V")
    g.path([(46, 9), (46, 2)], width=2)
    for y in range(0, 3):
        g.set(46, y, "v")
        g.set(47, y, "v")
    g.set(44, 4, "y")
    g.point("mine_sign", 44, 4)
    g.point("mine_entry", 46, 3)
    g.area("mine_zone", 46, 0, 2, 1)
    g.thing("boulder", 43, 3, 2, 1)
    g.thing("boulder_grey", 49, 3, 2, 1)
    g.set(32, 8, "y")
    g.point("sign", 32, 8)
    g.point("from_buena", 2, 10)
    g.point("exit_west", 0, 10)
    g.point("from_roa", 61, 10)
    g.point("exit_east", 63, 10)
    g.area("exit_west_zone", 0, 9, 1, 4)
    g.area("exit_east_zone", 63, 9, 1, 4)
    g.point("bandit1", 38, 9)
    g.point("bandit2", 52, 13)
    g.point("boar1", 39, 16)
    g.point("wolf1", 14, 15)
    g.point("merchant", 30, 13)
    g.point("camp", 30, 14)
    g.thing("cart", 27, 13, 2, 1)
    g.point("horse", 25, 14)
    return save(g)


# ------------------------------------------------------------------ шахта (подземелье)

def mine():
    g = Grid("mine", 44, 32, "V")
    rooms = [(21, 26, 3), (21, 19, 4), (10, 20, 4), (9, 9, 4), (22, 7, 4), (34, 11, 4), (34, 23, 4), (36, 4, 3)]
    for i, (cx, cy, r) in enumerate(rooms):
        g.blob(cx, cy, r, "v", 100 + i)
    links = [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (1, 6), (5, 7)]
    for a, b in links:
        (x1, y1, _), (x2, y2, _) = rooms[a], rooms[b]
        g.path([(x1, y1), (x1, y2), (x2, y2)], "v", 2)
    g.vline(21, 26, 31, "v", 2)
    g.scatter("o", 0.09, 72, on=("v",), open_only=True)
    g.scatter("*", 0.02, 73, on=("v",), open_only=True)
    ores = [(8, 7), (12, 22), (37, 11), (33, 25), (6, 10), (24, 5)]
    for i, (x, y) in enumerate(ores):
        g.set(x, y, "r")
        g.point(f"ore{i + 1}", x, y)
    g.point("entry", 21, 29)
    g.point("exit", 21, 31)
    g.area("exit_zone", 21, 31, 2, 1)
    g.point("bat1", 21, 19)
    g.point("bat2", 34, 11)
    g.point("spider1", 10, 20)
    g.point("spider2", 34, 22)
    g.point("skeleton1", 9, 9)
    g.point("eye1", 22, 9)
    g.point("goblins", 18, 20)
    g.point("boss", 36, 4)
    g.area("boss_area", 33, 1, 7, 7)
    g.set(38, 3, "c")
    g.point("chest_boss", 38, 3)
    g.set(7, 11, "c")
    g.point("chest_mine", 7, 11)
    g.point("lost_miner", 20, 6)
    g.point("bounty", 35, 9)
    return save(g)


# ------------------------------------------------------------------ Роа

def roa():
    g = Grid("roa", 56, 44, "=")
    g.frame(0, 0, 56, 44, "S", gaps=gaps_rect(0, 21, 1, 2))
    g.frame(1, 1, 54, 42, "S", gaps=gaps_rect(1, 21, 1, 2))
    for p in ((0, 21), (0, 22), (1, 21), (1, 22)):
        g.set(*p, "g")
    g.rect(2, 2, 52, 2, ".")
    g.scatter("T", 0.3, 52, on=(".",))
    # гильдия, таверна, кузница
    d = g.house(8, 4, "hall")
    g.point("guild_door", *d)
    g.point("guild_front", d[0], d[1] + 1)
    g.set(d[0] + 2, d[1] + 1, "y")
    g.point("guild_sign", d[0] + 2, d[1] + 1)
    d = g.house(36, 6, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    g.set(d[0] + 2, d[1] + 1, "y")
    g.point("inn_sign", d[0] + 2, d[1] + 1)
    g.prefab("forge", 15, 8, 3, 4, "X")
    g.point("forge", 16, 12)
    g.point("smith", 18, 12)
    g.thing("barrel_big", 19, 11)
    g.thing("cauldron", 14, 11)
    # дома
    for i, (x, y, kind) in enumerate([(22, 5, "house_dark"), (46, 5, "house_wood"), (5, 30, "house_orange"),
                                      (15, 32, "house_beige"), (25, 34, "house_orange2")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    # площадь с фонтаном
    g.rect(22, 17, 11, 9, "+")
    g.prefab("fountain", 26, 19, 2, 2, "O")
    g.point("fountain", 27, 22)
    g.point("plaza", 24, 21)
    for x in range(8, 20, 3):
        g.set(x, 17, "M")
        g.set(x, 24, "M")
    g.set(20, 18, "C")
    g.set(20, 19, "C")
    for p in ((21, 16), (33, 16), (21, 26), (33, 26), (6, 19), (6, 24)):
        g.thing("lamp_post", *p)
    g.thing("bench", 29, 17, 3, 1)
    g.thing("bench", 23, 25, 3, 1)
    g.set(44, 15, "u")
    g.point("roa_well", 44, 15)
    g.point("market1", 9, 18)
    g.point("market2", 12, 23)
    g.point("market3", 15, 18)
    # поместье Бореас: сад за стеной, ворота сверху
    g.frame(34, 26, 20, 16, "S", gaps=gaps_rect(43, 26, 2, 1))
    g.rect(35, 27, 18, 14, ".")
    g.scatter('"', 0.12, 53, area=(35, 27, 18, 14))
    d = g.house(42, 29, "hall")
    g.point("manor_door", *d)
    g.point("manor_front", d[0], d[1] + 1)
    g.house(36, 29, "house_red")
    g.house(48, 29, "house_red")
    g.path([(43, 27), (40, 27), (40, 36), (43, 36)], ":", 2)
    g.set(43, 26, "g")
    g.set(44, 26, "g")
    g.point("mansion_gate", 43, 25)
    g.point("mansion_guard1", 42, 25)
    g.point("mansion_guard2", 45, 25)
    g.area("mansion_gate_zone", 43, 26, 2, 1)
    # двор для тренировок
    g.rect(35, 36, 5, 4, ":")
    g.set(35, 36, "d")
    g.set(37, 36, "d")
    g.point("training_dummy", 35, 36)
    g.point("ghislaine_yard", 38, 38)
    g.point("eris_yard", 36, 38)
    for p in ((47, 34), (50, 36), (51, 33), (36, 33)):
        g.set(*p, "t")
    g.thing("lamp_post", 41, 25)
    g.thing("lamp_post", 46, 25)
    g.point("entry", 3, 21)
    g.point("exit_west", 0, 21)
    g.area("exit_west_zone", 0, 21, 1, 2)
    g.point("guard_gate", 3, 19)
    g.point("townsman1", 30, 14)
    g.point("townsman2", 18, 28)
    g.point("bard", 31, 23)
    g.point("pet_cat", 33, 16)
    g.point("dog", 7, 26)
    for (x, y, w, hh) in [(30, 12, 3, 2), (4, 13, 3, 3), (48, 14, 4, 3), (8, 37, 4, 3), (31, 30, 2, 6)]:
        g.rect(x, y, w, hh, ".")
        g.set(x + w // 2, y + hh // 2, "T")
    g.scatter("C", 0.004, 54, on=("=",), open_only=True)
    g.point("realtor", 26, 8)
    g.point("arena_master", 36, 14)
    g.point("fair_master", 36, 20)
    g.point("alchemist", 38, 20)
    g.point("home_front", 24, 8)
    g.point("secret_barrel", 20, 19)  # тайник: бочка в переулке у рынка
    return save(g)


# ------------------------------------------------------------------ Демонический континент: пустошь

def wasteland():
    g = Grid("wasteland", 60, 36, "v")
    g.tree_border(2, "V", gaps_rect(58, 16, 2, 2) | gaps_rect(29, 0, 2, 2))
    for i, (cx, cy, r) in enumerate([(12, 7, 3), (44, 8, 3), (9, 28, 3), (39, 26, 3), (24, 24, 2), (53, 29, 2)]):
        g.blob(cx, cy, r, "o", 200 + i)
    for i, (cx, cy, r) in enumerate([(30, 12, 3), (18, 30, 3), (50, 10, 2)]):
        g.blob(cx, cy, r, ";", 210 + i, on=("v",))
    g.path([(4, 18), (18, 17), (30, 18), (44, 16), (59, 16)], ";", 2)
    g.path([(30, 18), (30, 3), (30, 0)], ";", 2)
    g.scatter("o", 0.035, 203, on=("v", ";"), open_only=True)
    g.scatter("Y", 0.02, 204, on=("v",), open_only=True)
    g.scatter("*", 0.006, 205, on=("v",), open_only=True)
    # ущелье с огненным духом на юго-востоке
    g.blob(48, 22, 4, "v", 206)
    g.path([(44, 17), (48, 22)], "v", 2)
    g.point("arrival", 6, 18)
    g.point("camp", 7, 20)
    g.set(5, 21, "c")
    g.point("chest_camp", 5, 21)
    g.point("ruijerd_meet", 13, 17)
    g.area("ruijerd_area", 10, 14, 6, 9)
    g.point("from_rik", 56, 16)
    g.point("exit_east", 59, 16)
    g.area("exit_east_zone", 59, 15, 1, 4)
    g.point("from_ruins", 30, 3)
    g.point("exit_north", 30, 0)
    g.area("exit_north_zone", 29, 0, 3, 1)
    g.point("lizard1", 22, 12)
    g.point("lizard2", 36, 22)
    g.point("skull1", 46, 13)
    g.point("hyena1", 20, 25)
    g.point("trex1", 34, 9)
    g.point("gorge_boss", 49, 23)
    g.area("gorge_area", 45, 19, 8, 7)
    g.set(51, 25, "c")
    g.point("chest_gorge", 51, 25)
    g.point("sign_ruins", 32, 4)
    g.set(32, 4, "y")
    g.thing("grave", 16, 9)
    g.thing("grave", 17, 10)
    g.point("bounty", 5, 18)
    return save(g)


# ------------------------------------------------------------------ Рикарис — город в кратере

def rikarisu():
    g = Grid("rikarisu", 52, 40, "_")
    g.tree_border(2, "V", gaps_rect(0, 19, 2, 2) | gaps_rect(50, 19, 2, 2))
    for i, (cx, cy, r) in enumerate([(6, 6, 2), (46, 6, 2), (6, 34, 2), (46, 34, 2)]):
        g.blob(cx, cy, r, "o", 300 + i)
    for i, (cx, cy, r) in enumerate([(14, 14, 3), (40, 32, 3), (32, 12, 2), (10, 30, 2)]):
        g.blob(cx, cy, r, "v", 310 + i, on=("_",))
    g.hline(0, 51, 19, "_", 2)
    g.vline(25, 3, 37, "_", 2)
    d = g.house(10, 6, "hall")
    g.point("guild_door", *d)
    g.point("guild_front", d[0], d[1] + 1)
    g.set(d[0] + 2, d[1] + 1, "y")
    g.point("guild_sign", d[0] + 2, d[1] + 1)
    d = g.house(34, 8, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    g.prefab("forge", 16, 25, 3, 4, "X")
    g.point("smith", 19, 29)
    g.thing("barrel_big", 15, 28)
    for i, (x, y, kind) in enumerate([(30, 24, "house_dark"), (38, 26, "house_round"), (8, 24, "house_wood"),
                                      (40, 14, "house_dark"), (18, 8, "house_round")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    for x in range(28, 40, 3):
        g.set(x, 17, "M")
    g.point("market", 31, 18)
    g.scatter("C", 0.012, 304, on=("_",), open_only=True)
    g.set(23, 22, "u")
    g.point("well", 23, 22)
    g.scatter("Y", 0.02, 302, on=("v",), open_only=True)
    g.scatter("o", 0.02, 303, on=("v",), open_only=True)
    g.point("entry", 3, 19)
    g.point("exit_west", 0, 19)
    g.area("exit_west_zone", 0, 19, 1, 2)
    g.point("exit_east", 51, 19)
    g.point("from_desert", 48, 19)
    g.area("exit_east_zone", 51, 19, 1, 2)
    g.point("gate_guard", 4, 17)
    g.point("demon1", 20, 15)
    g.point("demon2", 33, 21)
    g.point("demon3", 12, 31)
    g.point("elder", 27, 13)
    g.point("kid_lost", 44, 31)
    g.point("kid_mother", 29, 30)
    g.point("tengu", 41, 21)
    for p in ((22, 20), (30, 20)):
        g.thing("lamp_post", *p)
    g.point("arena_master", 26, 20)
    # глава 15: круг Орстеда, Кисирика, Бадигади, возница
    for x, y in ((5, 21), (24, 17), (22, 17), (7, 17), (5, 22)):
        g.set(x, y, "_")
    g.thing("crystal", 4, 23)
    g.thing("crystal", 6, 23)
    g.point("circle15", 5, 22)
    g.point("circle15_front", 5, 21)
    g.point("kishirika15", 24, 17)
    g.point("badigadi15", 22, 17)
    g.point("caravan15", 7, 17)
    return save(g)


def rik_guild():
    rows = [
        "#######################",
        "#kk##q###nnnnnn##q#kk#",
        "#---------------------#",
        "#-xx---xx-------xx----#",
        "#-hh---hh-------hh--C-#",
        "#---------mmm---------#",
        "#-xx------mmm-----xx--#",
        "#-hh--------------hh-p#",
        "#########EE############",
    ]
    rows = [r.ljust(23, "#")[:23] if len(r) < 23 else r for r in rows]
    g = interior("rik_guild", rows, {
        "entry": (9, 7), "exit_l": (9, 8), "exit_r": (10, 8),
        "clerk": (11, 2), "counter": (11, 1), "board": (5, 1), "board2": (17, 1),
        "adv1": (3, 2), "adv2": (15, 5), "adv3": (19, 2),
    })
    return save(g)


def rik_inn():
    rows = [
        "##################",
        "#kk#nnnn#-------F#",
        "#--------b-b-b-b-#",
        "#-xx-----b-b-b-b-#",
        "#-hh------mm-----#",
        "#F--------mm-xx--#",
        "#------------hh--#",
        "########EE########",
    ]
    return save(interior("rik_inn", rows, {"entry": (8, 6), "exit_l": (8, 7), "exit_r": (9, 7), "keeper": (6, 2),
                                           "beds": (11, 4), "stove": (1, 5), "cards": (13, 6), "geese15": (4, 5)}))


# ------------------------------------------------------------------ руины супердов (подземелье)

def ruins():
    g = Grid("ruins", 40, 30, "V")
    rooms = [(20, 25, 3), (20, 17, 4), (9, 16, 4), (9, 6, 4), (20, 7, 3), (31, 8, 4), (31, 19, 4)]
    for i, (cx, cy, r) in enumerate(rooms):
        g.blob(cx, cy, r, "%", 400 + i)
    for a, b in [(0, 1), (1, 2), (2, 3), (3, 4), (4, 5), (5, 6), (6, 1)]:
        (x1, y1, _), (x2, y2, _) = rooms[a], rooms[b]
        g.path([(x1, y1), (x1, y2), (x2, y2)], "%", 2)
    g.vline(20, 25, 29, "%", 2)
    g.scatter("o", 0.05, 401, on=("%",), open_only=True)
    g.scatter("*", 0.02, 402, on=("%",), open_only=True)
    g.point("entry", 20, 27)
    g.point("exit", 20, 29)
    g.area("exit_zone", 20, 29, 2, 1)
    g.point("ghost1", 20, 17)
    g.point("ghost2", 9, 16)
    g.point("skull1", 9, 6)
    g.point("larva1", 31, 19)
    g.point("boss", 31, 8)
    g.area("boss_area", 27, 4, 9, 9)
    g.set(34, 6, "c")
    g.point("chest_boss", 34, 6)
    g.set(6, 18, "c")
    g.point("chest_ruins", 6, 18)
    g.point("mural", 20, 6)
    g.set(20, 5, "y")
    g.point("mural_sign", 20, 5)
    for p in ((17, 15), (23, 15)):
        g.thing("statue", p[0], p[1], 2, 1)
    return save(g)


# ------------------------------------------------------------------ глава 6: пустыня каравана

def desert():
    g = Grid("desert", 64, 28, "+")
    g.tree_border(2, "o", gaps_rect(0, 13, 2, 2) | gaps_rect(62, 13, 2, 2))
    g.path([(0, 13), (14, 13), (26, 16), (40, 15), (52, 12), (63, 13)], ";", 2)
    # оазис
    g.blob(30, 6, 4, ".", 500, on=("+",))
    g.blob(30, 6, 2, "~", 501)
    g.smooth("~", ".")
    for p in ((26, 4), (34, 4), (27, 9), (33, 8), (25, 7)):
        g.set(*p, "T")
    g.point("oasis", 30, 9)
    g.point("fish_oasis", 31, 9)
    # стоянка каравана
    g.thing("cart", 34, 19, 2, 1)
    g.thing("hay", 37, 20, 2, 1)
    g.thing("cauldron", 32, 21)
    g.point("caravan", 33, 18)
    g.point("caravan_master", 36, 17)
    g.point("camp", 31, 19)
    g.point("donkey1", 39, 18)
    g.point("horse1", 40, 21)
    g.scatter("o", 0.03, 502, on=("+",), open_only=True)
    g.scatter("Y", 0.015, 503, on=("+",), open_only=True)
    g.scatter("*", 0.004, 504, on=("+",), open_only=True)
    # логово песчаного исполина на юго-востоке
    g.blob(54, 22, 3, "+", 505)
    g.point("giant", 54, 22)
    g.area("giant_area", 50, 19, 8, 7)
    g.set(57, 24, "c")
    g.point("chest_giant", 57, 24)
    g.point("entry", 2, 13)
    g.point("exit_west", 0, 13)
    g.area("exit_west_zone", 0, 12, 1, 4)
    g.point("from_port", 61, 13)
    g.point("exit_east", 63, 13)
    g.area("exit_east_zone", 63, 12, 1, 4)
    g.point("reptile1", 16, 8)
    g.point("reptile2", 44, 8)
    g.point("mole1", 22, 21)
    g.point("bandits", 47, 16)
    g.point("hyena1", 10, 20)
    g.set(6, 6, "c")
    g.point("chest_ruin", 6, 6)
    g.point("bounty", 29, 17)
    return save(g)


# ------------------------------------------------------------------ Ветряной порт

def wind_port():
    g = Grid("wind_port", 56, 40, "=")
    g.tree_border(2, "o", gaps_rect(0, 12, 2, 2))
    for y in range(31, 40):
        for x in range(56):
            g.set(x, y, "~")
    # пирсы
    for (x, y1, y2) in ((12, 31, 35), (30, 31, 38), (44, 31, 35)):
        for y in range(y1, y2 + 1):
            g.set(x, y, "B")
            g.set(x + 1, y, "B")
    g.rect(2, 2, 52, 2, ".")
    g.scatter("T", 0.25, 600, on=(".",))
    d = g.house(25, 17, "hall")
    g.point("customs_door", *d)
    g.point("customs_front", d[0], d[1] + 1)
    g.set(d[0] + 2, d[1] + 1, "y")
    g.point("customs_sign", d[0] + 2, d[1] + 1)
    d = g.house(40, 7, "inn")
    g.point("inn_door", *d)
    g.point("inn_front", d[0], d[1] + 1)
    d = g.house(6, 22, "house_dark")
    g.point("warehouse_door", *d)
    g.point("warehouse_front", d[0], d[1] + 1)
    for i, (x, y, kind) in enumerate([(14, 6, "house_wood"), (22, 5, "house_round"), (48, 18, "house_dark"),
                                      (16, 22, "house_orange2")]):
        d = g.house(x, y, kind)
        g.point(f"house{i}_door", *d)
    for x in range(30, 42, 3):
        g.set(x, 14, "M")
    g.point("market", 33, 15)
    g.point("kishirika", 37, 16)
    g.scatter("C", 0.02, 601, area=(2, 26, 52, 5), on=("=",), open_only=True)
    for p in ((10, 28), (24, 28), (36, 28), (48, 28)):
        g.thing("lamp_post", *p)
    g.point("entry", 3, 12)
    g.point("exit_west", 0, 12)
    g.area("exit_west_zone", 0, 12, 1, 2)
    g.point("sailor", 33, 29)
    g.point("captain", 28, 29)
    g.point("ship_board", 30, 38)
    g.area("ship_zone", 30, 38, 2, 1)
    g.point("fish_port", 13, 35)
    g.point("fisher2", 11, 33)
    g.point("dock_guard", 32, 30)
    g.point("townsman1", 20, 12)
    g.point("townsman2", 44, 24)
    g.point("cat", 26, 26)
    g.point("dog", 9, 15)
    g.point("slum_contact", 4, 26)
    return save(g)


def port_inn():
    rows = [
        "##################",
        "#kk#nnnn#q------F#",
        "#--------b-b-b-b-#",
        "#-xx-----b-b-b-b-#",
        "#-hh------mm-----#",
        "#F--------mm-xx--#",
        "#------------hh-p#",
        "########EE########",
    ]
    return save(interior("port_inn", rows, {"entry": (8, 6), "exit_l": (8, 7), "exit_r": (9, 7), "keeper": (6, 2),
                                            "beds": (11, 4), "stove": (1, 5), "cards": (13, 6), "guest": (3, 6),
                                            "board": (9, 1)}))


def customs():
    rows = [
        "##############",
        "#kk#nnnnn#kkp#",
        "#------------#",
        "#-xx------CC-#",
        "#-hh---------#",
        "######EE######",
    ]
    return save(interior("customs", rows, {"entry": (6, 4), "exit_l": (6, 5), "exit_r": (7, 5), "officer": (6, 2),
                                           "counter": (6, 1), "guard": (11, 4)}))


def warehouse():
    rows = [
        "################",
        "#CC-CCC---CC-CC#",
        "#--------------#",
        "#-CC---xx---C--#",
        "#------hh------#",
        "#C------------C#",
        "#######EE#######",
    ]
    return save(interior("warehouse", rows, {"entry": (7, 5), "exit_l": (7, 6), "exit_r": (8, 6), "boss": (8, 2),
                                             "thug1": (4, 2), "thug2": (12, 2)}))


# ------------------------------------------------------------------ корабль

def ship():
    g = Grid("ship", 32, 16, "~")
    g.rect(4, 3, 24, 10, "-")
    for x in range(5, 27):
        g.set(x, 2, "-")
        g.set(x, 13, "-")
    g.rect(1, 6, 3, 4, "-")
    g.rect(28, 6, 3, 4, "-")
    g.set(15, 7, "X")
    g.set(16, 7, "X")
    g.thing("barrel_big", 6, 4)
    g.thing("crate", 7, 4)
    g.thing("crate", 24, 11)
    g.thing("barrel", 25, 11)
    g.thing("sack", 6, 11)
    g.extra.append(("banner_red", 15 * T + 16, 7 * T - 2))
    g.point("entry", 6, 8)
    g.point("captain", 26, 5)
    g.point("sailor", 10, 10)
    g.point("bunk", 4, 9)
    g.point("bow", 29, 8)
    g.area("bow_area", 27, 5, 4, 6)
    g.point("kraken", 30, 8)
    return save(g)


# ------------------------------------------------------------------ превью

def preview(data):
    gimg = Image.open(os.path.join(ROOT, "assets", "images", "ground.png")).convert("RGBA")
    oimg = Image.open(os.path.join(ROOT, "assets", "images", "objects.png")).convert("RGBA")
    per = MAN["groundPerRow"]
    pad = 64
    im = Image.new("RGBA", (data["w"] * T + pad * 2, data["h"] * T + pad * 2), (11, 10, 16, 255))

    def gt(i):
        return gimg.crop(((i % per) * T, (i // per) * T, (i % per + 1) * T, (i // per + 1) * T))

    for y, row in enumerate(data["ground"]):
        for x, i in enumerate(row):
            im.paste(gt(i), (pad + x * T, pad + y * T))
    for x, y, i in data["overlay"]:
        im.alpha_composite(gt(i), (pad + x * T, pad + y * T))
    for name, cx, by in sorted(data["objects"], key=lambda o: o[2]):
        sx, sy, sw, sh = OBJ[name]
        part = oimg.crop((sx, sy, sx + sw, sy + sh))
        im.alpha_composite(part, (pad + cx - sw // 2, pad + by - sh))
    im = im.crop((pad, pad, pad + data["w"] * T, pad + data["h"] * T))
    os.makedirs(DOCS, exist_ok=True)
    im.save(os.path.join(DOCS, data["id"] + ".png"))


# ------------------------------------------------------------------ жилые дома: в каждую дверь можно войти

HOME_PLANS = {
    "small": ([
        "############",
        "#kk-b---F--#",
        "#---b------#",
        "#-xx----mm-#",
        "#-hh----mm-#",
        "#p-------c-#",
        "#####EE#####",
    ], {"entry": (5, 5), "exit_l": (5, 6), "exit_r": (6, 6), "p1": (6, 3), "p2": (3, 2), "p3": (9, 2), "shelf": (1, 1), "box": (9, 5)}),
    "family": ([
        "##############",
        "#k-b-b-b--F-k#",
        "#--b-b-b-----#",
        "#------------#",
        "#-mm--xxx--p-#",
        "#-mm--hhh----#",
        "#c-----------#",
        "######EE######",
    ], {"entry": (6, 6), "exit_l": (6, 7), "exit_r": (7, 7), "p1": (9, 3), "p2": (3, 3), "p3": (11, 5), "shelf": (12, 1), "box": (1, 6)}),
    "rich": ([
        "################",
        "#kkk--p--p--b-b#",
        "#-----KKKK--b-b#",
        "#-xx--KKKK-----#",
        "#-hh--KKKK--xx-#",
        "#p----KKKK--hh-#",
        "#c----KKKK----p#",
        "#######EE#######",
    ], {"entry": (7, 6), "exit_l": (7, 7), "exit_r": (8, 7), "p1": (7, 2), "p2": (4, 3), "p3": (11, 3), "shelf": (2, 1), "box": (1, 6)}),
    "craft": ([
        "############",
        "#C-C--F--kk#",
        "#----------#",
        "#-xx---xx--#",
        "#-hh---hh-b#",
        "#---------b#",
        "#c--mm-----#",
        "####EE######",
    ], {"entry": (4, 6), "exit_l": (4, 7), "exit_r": (5, 7), "p1": (5, 3), "p2": (8, 5), "p3": (3, 5), "shelf": (9, 1), "box": (1, 6)}),
    "stall": ([
        "##############",
        "#kk-CC---F-b-#",
        "#----------b-#",
        "#nnnn--------#",
        "#------mm--p-#",
        "#c-----mm----#",
        "######EE######",
    ], {"entry": (6, 5), "exit_l": (6, 6), "exit_r": (7, 6), "p1": (3, 2), "p2": (9, 3), "p3": (10, 5), "shelf": (1, 1), "box": (1, 5)}),
    "hut": ([
        "##########",
        "#b--F--kc#",
        "#b-------#",
        "#---mm---#",
        "#x--mm--p#",
        "#h-------#",
        "####EE####",
    ], {"entry": (4, 5), "exit_l": (4, 6), "exit_r": (5, 6), "p1": (5, 2), "p2": (2, 3), "p3": (7, 4), "shelf": (7, 1), "box": (8, 1)}),
    "two": ([
        "################",
        "#kk-b--#--F--k-#",
        "#---b--#-------#",
        "#-mm-------xx--#",
        "#-mm---#---hh--#",
        "#p-----#------c#",
        "#########EE#####",
    ], {"entry": (9, 5), "exit_l": (9, 6), "exit_r": (10, 6), "p1": (9, 3), "p2": (4, 4), "p3": (13, 2), "shelf": (1, 1), "box": (14, 5)}),
    "scholar": ([
        "##############",
        "#kkkkk--b--F-#",
        "#-------b----#",
        "#-xx--mmm----#",
        "#-hh--mmm--p-#",
        "#c-----------#",
        "######EE######",
    ], {"entry": (6, 5), "exit_l": (6, 6), "exit_r": (7, 6), "p1": (7, 3), "p2": (4, 4), "p3": (11, 3), "shelf": (3, 1), "box": (1, 5)}),
}

# город: дверь -> план. Жители и их слова — в lib/content/homes.dart
HOMES = {
    "buena": {"house3": "small", "house4": "family", "house5": "craft", "house6": "two"},
    "roa": {"house1": "family", "house2": "craft", "house3": "small", "house4": "stall"},
    "rikarisu": {"house0": "hut", "house1": "family", "house2": "craft", "house3": "small", "house4": "scholar"},
    "wind_port": {"house0": "small", "house1": "stall", "house2": "two", "house3": "family"},
    "zant": {"house0": "stall", "house1": "family", "house2": "small", "house3": "two", "house4": "craft"},
    "doldia": {"chief": "rich", "house0": "hut", "house1": "hut", "house2": "small", "house3": "hut", "house4": "family"},
    "millishion": {"guild": "stall", "house1": "rich", "house2": "scholar", "house3": "family", "house4": "craft", "house5": "small", "house6": "two", "house7": "stall"},
    "rosenberg": {"house0": "family", "house1": "small", "house2": "craft", "house3": "two", "house4": "stall", "house5": "hut", "house6": "scholar"},
    "sharia": {"house0": "scholar", "house1": "craft", "house3": "family", "house4": "small", "house5": "two"},
    "rapan": {"house0": "stall", "house1": "family", "house2": "craft", "house3": "small", "house4": "two"},
    "ars": {"notos": "rich", "boreas": "rich", "salon": "rich", "h1": "family", "h2": "craft", "inn": "stall"},
    "stone_forest": {"hut0": "hut", "hut1": "hut"},
    "irel": {"house0": "family", "house1": "small", "house2": "craft", "house3": "two", "house4": "stall", "house5": "hut", "house6": "scholar"},
    "superd_forest": {"hut0": "hut", "hut1": "hut", "hut2": "hut"},
}
# каменный пол там, где дома каменные
STONE_HOMES = {"rikarisu", "rapan", "stone_forest"}


def homes():
    out = []
    for town, doors in HOMES.items():
        for door, plan in doors.items():
            rows, pts = HOME_PLANS[plan]
            if town in STONE_HOMES:
                rows = [r.replace("-", "+") for r in rows]
            out.append(save(interior(f"home_{town}_{door}", rows, dict(pts))))
    return out


def main():
    maps = homes() + [irel(), irel_inn(), superd_forest(), sokas_cave(), necross(), necross_hall(), stone_forest(), sky_fortress(), asura_road(), ars(), ars_palace(), darius_manor(), catacombs_f1(), catacombs_f2(), sharia_woods(), tower_f1(), tower_f2(), tower_f3(), tower_top(), orsted_office(), family_home(), family_basement(), family_yard(), rapan(), rapan_tavern(), begaritt_dunes(), lab_f1(), lab_f2(), lab_deep("lab_deep_a", 2101),
            lab_deep("lab_deep_b", 2202), lab_deep("lab_deep_c", 2303), lab_hydra(),
            sharia(), uni_hall(), dorm(), uni_library(), north_road(), rosenberg(), rosen_inn(), rosen_guild(), ice_cave(), my_house("house_roa"), my_house("house_millis"), red_jaw(), fittoa_ruins(), refugee_hq(), zant(), zant_inn(), great_forest(), doldia(), doldia_jail(), slaver_den(), millishion(), millis_tavern(),
            desert(), wind_port(), port_inn(), customs(), warehouse(), ship(),
            wasteland(), rikarisu(), rik_guild(), rik_inn(), ruins(),
            buena(), greyrat_house(), buena_store(), buena_elder(), guild(), roa_inn(), manor(), forest(), road(), roa(),
            mine()]
    with open(os.path.join(ROOT, "lib", "content", "locked_doors.dart"), "w", encoding="utf-8") as f:
        f.write("/// Сколько в городе запертых домов (точки lock0_door, lock1_door…). Пишет tools/build_maps.py.\nlibrary;\n\n"
                "const Map<String, int> lockedDoors = {\n" + "".join(f"  '{k}': {v},\n" for k, v in sorted(LOCKS.items())) + "};\n")
    MAN["solid"] = "".join(sorted(SOLID))
    MAN.pop("tiles", None)
    with open(os.path.join(ROOT, "assets", "images", "sprites.json"), "w", encoding="utf-8") as f:
        json.dump(MAN, f, ensure_ascii=False, indent=1)
    for m in maps:
        for row in m["rows"]:
            assert len(row) == m["w"], (m["id"], row)
            for ch in row:
                assert ch in ALL, (m["id"], repr(ch))
        for name, _, _ in m["objects"]:
            assert name in OBJ, (m["id"], name)
        if not m["id"].startswith("home_"):
            preview(m)
        print(m["id"], m["w"], "x", m["h"], len(m["objects"]), "объектов")


if __name__ == "__main__":
    main()
