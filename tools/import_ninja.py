"""Импорт графики и звука из набора Ninja Adventure (Pixel-boy & AAA, лицензия CC0) в формат игры.

Запуск (путь к распакованному набору — папке «Ninja Adventure - Asset Pack»):
    python3 -I tools/import_ninja.py "/путь/к/Ninja Adventure - Asset Pack"

Пишет в assets/:
  images/chars.png    персонаж = строка из 20 кадров 16x16:
                      вниз ×4, влево ×4, вправо ×4, вверх ×4 (шаги), удар вниз/влево/вправо/вверх
  images/faces.png    портреты 38x38 (персонажи и монстры), по 16 в ряд
  images/mobs.png     монстр/животное = строка из 16 кадров в клетках 32x32 (по 4 на направление)
  images/bosses.png   боссы: полоса кадров на строку (размеры — в sprites.json)
  images/fx.png       эффекты боя и погоды: полоса кадров на строку
  images/icons.png    иконки предметов и заклинаний 24x24, по 16 в ряд
  images/ground.png   тайлы земли 16x16 (с краями для дорожек, воды, мостовой, поля)
  images/objects.png  деревья, дома, мебель — то, что рисуется поверх по глубине
  images/ui/*.png     рамки окон
  images/sprites.json какой спрайт где лежит
  audio/music/*.ogg, audio/sfx/*.wav
Карты потом собирает tools/build_maps.py.
"""
import json
import os
import random
import shutil
import subprocess
import sys

from PIL import Image, ImageDraw, ImageEnhance

PACK = sys.argv[1] if len(sys.argv) > 1 else ""
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
IMG = os.path.join(ROOT, "assets", "images")
AUD = os.path.join(ROOT, "assets", "audio")
T = 16


def P(*parts):
    return os.path.join(PACK, *parts)


def load(*parts):
    return Image.open(P(*parts)).convert("RGBA")


def tile(img, cx, cy, w=1, h=1):
    return img.crop((cx * T, cy * T, (cx + w) * T, (cy + h) * T))


def new(w, h, color=(0, 0, 0, 0)):
    return Image.new("RGBA", (w, h), color)


# ------------------------------------------------------------------ персонажи

CHARS = {
    "hero": "Boy",
    "rudeus": "Villager3",
    "father": "Hunter",
    "mother": "Woman",
    "maid": "Villager2",
    "tutor": "SorcererBlack",
    "kid_quiet": "Cavegirl",
    "kid_bully": "Villager",
    "kid_b": "Caveman",
    "villager_m": "ManGreen",
    "villager_f": "Cavegirl2",
    "old_woman": "OldWoman",
    "farmer": "OldMan3",
    "guard": "Knight",
    "clerk": "SorcererOrange",
    "merchant": "Sultan",
    "adv_m": "FighterRed",
    "adv_f": "Samurai",
    "beast_warrior": "LionOrange",
    "noble_girl": "Princess",
    "noble_m": "Noble",
    "priest": "OldMan",
    "goblin": "DemonGreen",
    "bandit": "NinjaDark",
    "baby": "Villager4",
    "ghislaine": "LionYellow",
    "sauros": "Master",
    "innkeeper": "Monk2",
    "smith": "Lion",
    "fisher": "OldMan2",
    "kidnapper": "NinjaRed",
    "skeleton": "Skeleton",
    "townsman": "Villager5",
    "townswoman": "Village6",
    "mage_enemy": "SorcererOrange",
    "knight_gold": "KnightGold",
    "monk": "Monk",
    "eskimo": "Eskimo",
    # глава 5: Демонический континент
    "ruijerd": "NinjaGreen",
    "hitogami": "Spirit",
    "demon_m": "DemonRed",
    "demon_f": "Vampire",
    "demon_elder": "Shaman",
    "demon_guard": "SkeletonDemon",
    "tengu": "Tengu",
    "gladiator": "RedGladiator",
    "demon_merchant": "Sultan2",
    "demon_kid": "MaskFrog",
    "lion_boy": "LionBoy",
    # глава 6: Ветряной порт
    "kishirika": "NinjaMageBlack",
    "captain": "SamuraiBlue",
    "sailor": "NinjaBlue2",
    "customs_officer": "Inspector",
    "smuggler": "NinjaBomb",
    # глава 7: Миллис, Великий лес, Дольдиа
    "gyes": "CaveLion",
    "doldia_chief": "ShamanLion",
    "beast_girl": "CaveLion2",
    "geese": "Monkey",
    "norn": "EggGirl",
    "slaver": "NinjaGray",
    "slaver_boss": "NinjaMasked",
    "paul_ally": "FighterWhite",
    # глава 8
    "orsted": "NinjaThunder",
    "nanahoshi": "NinjaEskimo",
    # глава 9: север
    "sara": ("Cavegirl2", {(143, 62, 86): (178, 86, 52), (84, 60, 82): (112, 52, 40)}),
    "suzanne": ("Samurai", {(143, 62, 86): (70, 100, 160), (224, 57, 76): (112, 150, 210), (209, 75, 52): (84, 120, 180)}),
    "timothy": "NinjaMageOrange",
    "north_guard": "NinjaBlue",
    "snow_bandit": "NinjaRed2",
    # глава 10: Раноа (часть — перекраска готовых спрайтов)
    "fitz": ("Cavegirl", {(86, 134, 76): (228, 232, 238), (52, 90, 82): (150, 160, 182)}, "glasses"),
    "ariel": ("Princess", {(59, 54, 67): (214, 168, 72), (78, 72, 74): (246, 212, 118)}),
    "luke": ("Knight", {(141, 151, 127): (160, 184, 222), (95, 113, 96): (96, 118, 170)}),
    "cliff": ("Villager", {(84, 135, 137): (226, 226, 232), (121, 184, 206): (250, 250, 255)}),
    "zanoba": "EggBoy",
    "julie": "Child",
    "linia": "MaskGoldRacoon",
    "pursena": "MaskRacoon",
    "talhand": "Caveman2",
    # глава 12: Айша — рыжая, в чепчике служанки (из образа Норн)
    "aisha": ("EggGirl", {(241, 196, 113): (196, 78, 52), (215, 139, 74): (150, 52, 40), (155, 167, 170): (70, 90, 140),
                          (95, 113, 96): (50, 60, 100)}),
}


def hue_shift(im, degrees):
    """Повернуть оттенок цветных пикселей (серые не трогаем)."""
    import colorsys
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
            if s < 0.12:
                continue
            r2, g2, b2 = colorsys.hls_to_rgb((h + degrees / 360) % 1, l, s)
            px[x, y] = (int(r2 * 255), int(g2 * 255), int(b2 * 255), a)
    return im


def recolor(im, mapping):
    """Заменить цвета палитры (для своих персонажей из готовых спрайтов)."""
    im = im.convert("RGBA")
    px = im.load()
    for y in range(im.height):
        for x in range(im.width):
            p = px[x, y]
            if p[3] and p[:3] in mapping:
                px[x, y] = mapping[p[:3]] + (p[3],)
    return im


def glasses(face):
    """Тёмные очки на портрете (38x38) — Фитц прячет глаза."""
    face = face.convert("RGBA")
    px = face.load()
    dark, shine = (26, 28, 38, 255), (128, 140, 168, 255)
    for x0 in (8, 16):
        for y in range(20, 24):
            for x in range(x0, x0 + 5):
                px[x, y] = dark
        px[x0 + 1, 20] = shine
    for x in range(13, 16):
        px[x, 21] = dark
    return face

# NA: столбцы — вниз, вверх, влево, вправо; строки 0–3 — шаги, 4 — удар.
NA_DIR = {"down": 0, "up": 1, "left": 2, "right": 3}
OUR_DIRS = ["down", "left", "right", "up"]


def char_row(folder):
    base = os.path.join("Actor", "Character", folder)
    sheet = [f for f in os.listdir(P(base)) if f.lower().startswith("spritesheet")][0]
    im = load(base, sheet)
    rows = im.height // T
    row = new(20 * T, T)
    for di, d in enumerate(OUR_DIRS):
        c = NA_DIR[d]
        for f in range(4):
            r = f if rows >= 4 else f % max(1, min(rows, 2))
            row.paste(tile(im, c, r), ((di * 4 + f) * T, 0))
        atk = 4 if rows >= 5 else 0
        row.paste(tile(im, c, atk), ((16 + di) * T, 0))
    face = [f for f in os.listdir(P(base)) if f.lower().startswith("faceset")]
    return row, (load(base, face[0]) if face else None)


# ------------------------------------------------------------------ монстры и животные (клетка 32x32)

MOBS = {
    # имя: (папка, тип) — monster: лист 64x64 (столбцы — направления), animal: 2 кадра сбоку (смотрит вправо)
    "wolf": ("Animal/DogBlack", "animal"),
    "pack_leader": ("Monster/Beast", "monster"),
    "rabbit": ("Monster/Mole", "monster"),
    "boar": ("Animal/WildBoar", "animal"),
    "slime": ("Monster/Slime", "monster"),
    "slime_red": ("Monster/Slime2", "monster"),
    "treant": ("Monster/Bamboo", "monster"),
    "bat": ("Monster/BlueBat", "monster"),
    "spider": ("Monster/SpiderRed", "monster"),
    "snake": ("Monster/Snake", "monster"),
    "kappa": ("Monster/KappaGreen", "monster"),
    "ghost": ("Monster/Spirit", "monster"),
    "lizard": ("Monster/Lizard", "monster"),
    "mushroom": ("Monster/Mushroom", "monster"),
    "eye": ("Monster/Eye", "monster"),
    "cyclops": ("Monster/Cyclope", "monster"),
    "skull": ("Monster/Skull", "monster"),
    # животные для деревни
    "chicken": ("Animal/Chicken", "animal"),
    "cow": ("Animal/Cow", "animal"),
    "cat": ("Animal/CatOrange", "animal"),
    "dog": ("Animal/Dog", "animal"),
    "horse": ("Animal/Horse", "animal"),
    "pig": ("Animal/Pig", "animal"),
    "donkey": ("Animal/Donkey", "animal"),
    "frog": ("Animal/Frog", "animal"),
    # Демонический континент
    "lizard2": ("Monster/Lizard2", "monster"),
    "reptile": ("Monster/Reptile", "monster"),
    "trex": ("Monster/TRex", "monster"),
    "flam": ("Monster/Flam", "monster"),
    "larva": ("Monster/Larva", "monster"),
    "skull_blue": ("Monster/SkullBlue", "monster"),
    "ghost2": ("Monster/Spirit2", "monster"),
    "owl": ("Monster/Owl", "monster"),
    "mole2": ("Monster/Mole2", "monster"),
    "dragonling": ("Monster/Dragon", "monster"),
    "octopus": ("Monster/Octopus", "monster"),
    "hyena": ("Animal/Hyena", "animal"),
    "bear": ("Monster/Bear", "monster"),
    "spider2": ("Monster/SpiderYellow", "monster"),
    "racoon": ("Monster/Racoon", "monster"),
    "kappa_red": ("Monster/KappaRed", "monster"),
    "holy_beast": ("Animal/Dog2", "animal"),
    "snow_wolf": ("Animal/DogBlack", "animal"),  # перекрашивается в белый (FROST)
    "ice_wisp": ("Monster/Spirit2", "monster"),
    "frost_slime": ("Monster/Slime3", "monster"),
    "snow_owl": ("Monster/Owl2", "monster"),
    "frost_bear": ("Monster/Panda", "monster"),
}


# эти мобы перекрашиваются в морозно-белый
FROST = {"snow_wolf"}


def frost(im):
    """Перекрасить спрайт в бело-голубой, сохранив светотень."""
    im = im.convert("RGBA")
    px = im.load()
    lo, hi = (52, 64, 92), (238, 244, 252)
    for y in range(im.height):
        for x in range(im.width):
            r, g, b, a = px[x, y]
            if a == 0:
                continue
            t = min(1.0, ((r * 299 + g * 587 + b * 114) / 1000 / 255) * 2.4)
            px[x, y] = tuple(int(lo[i] + (hi[i] - lo[i]) * t) for i in range(3)) + (a,)
    return im


def mob_sheet(folder):
    base = os.path.join("Actor", folder)
    pngs = sorted(f for f in os.listdir(P(base)) if f.endswith(".png") and "Face" not in f and "Gray" not in f)
    pick = [f for f in pngs if f.lower().startswith("spritesheet")] or pngs
    return load(base, pick[0]), base


def mob_row(folder, kind):
    im, base = mob_sheet(folder)
    row = new(16 * 32, 32)
    if kind == "monster":
        fw = im.width // 4
        fh = im.height // 4
        for di, d in enumerate(OUR_DIRS):
            c = NA_DIR[d]
            for f in range(4):
                fr = im.crop((c * fw, f * fh, (c + 1) * fw, (f + 1) * fh))
                row.alpha_composite(fr, ((di * 4 + f) * 32 + (32 - fw) // 2, 32 - fh - 2))
    else:
        fw = im.width // 2
        fh = im.height
        right = [im.crop((i * fw, 0, (i + 1) * fw, fh)) for i in range(2)]
        left = [r.transpose(Image.FLIP_LEFT_RIGHT) for r in right]
        seq = {"down": left, "left": left, "right": right, "up": right}
        for di, d in enumerate(OUR_DIRS):
            for f in range(4):
                fr = seq[d][f % 2]
                row.alpha_composite(fr, ((di * 4 + f) * 32 + (32 - fw) // 2, 32 - fh - 2))
    face = [f for f in os.listdir(P(base)) if f.lower().startswith("faceset") and "Gray" not in f]
    return row, (load(base, face[0]) if face else None)


def scarecrow_row():
    """Соломенный манекен — статичный «монстр» для тренировок."""
    el = load("Backgrounds", "Tilesets", "TilesetElement.png")
    fr = tile(el, 15, 0)
    row = new(16 * 32, 32)
    for i in range(16):
        dx = 1 if i % 4 == 1 else 0
        row.alpha_composite(fr, (i * 32 + 8 + dx, 14))
    return row


# ------------------------------------------------------------------ боссы

BOSSES = {
    "boss_slime": ("GiantSlime", "Idle.png", 5),
    "boss_cyclops": ("DemonCyclop", "Idle.png", 5),
    "boss_racoon": ("GiantRacoon", "Idle.png", 6),
    "boss_frog": ("GiantFrog", "Idle40x40.png", 5),
    "boss_spirit": ("GiantSpirit", "Idle.png", 5),
    "boss_flam": ("GiantFlam", "Idle.png", 5),
    "boss_bamboo": ("GiantBamboo", "Idle.png", 6),
    "boss_samurai": ("GiantRedSamurai", "Idle.png", 12),
    "boss_tengu": ("TenguRed", "Idle.png", 6),
    "boss_squid": ("SquidGreen", "Idle.png", 4),
    "boss_cyclops2": ("DemonCyclop2", "Idle.png", 5),
    "boss_frog2": ("GiantFrog2", "Idle.png", 5),
    "boss_bamboo2": ("GiantBamboo2", "Idle.png", 6),
    "boss_spirit": ("GiantSpirit", "Idle.png", 5),
    "boss_slime2": ("GiantSlime2", "Idle.png", 5),
    # гидра из манатита — перекрашенный зелёный кальмар (сдвиг оттенка)
    "boss_hydra": ("SquidGreen", "Idle.png", 4, 150),
}

# ------------------------------------------------------------------ эффекты: (путь, ширина кадра, кадров)

FX = {
    "fire": ("FX/Elemental/Flam/SpriteSheet.png", 25, 8),
    "water": ("FX/Elemental/Water/SpriteSheet.png", 40, 11),
    "pillar": ("FX/Elemental/WaterPillar/SpriteSheet.png", 30, 9),
    "ice": ("FX/Elemental/Ice/SpriteSheet.png", 32, 10),
    "rock": ("FX/Elemental/Rock/SpriteSheet.png", 30, 14),
    "spike": ("FX/Elemental/RockSpike/SpriteSheet.png", 54, 10),
    "thunder": ("FX/Elemental/Thunder/SpriteSheet.png", 20, 8),
    "wind": ("FX/Elemental/Plant/SpriteSheet.png", 30, 8),
    "explosion": ("FX/Elemental/Explosion/SpriteSheet.png", 40, 9),
    "cut": ("FX/Attack/Cut/SpriteSheet.png", 32, 4),
    "cutx": ("FX/Attack/CutX/SpriteSheet.png", 32, 4),
    "claw": ("FX/Attack/Claw/SpriteSheet.png", 32, 4),
    "slash": ("FX/Attack/SlashCurved/SpriteSheet.png", 32, 4),
    "circle_slash": ("FX/Attack/CircularSlash/SpriteSheet.png", 32, 4),
    "heal": ("FX/Magic/Spirit/SpriteSheet.png", 32, 5),
    "circle": ("FX/Magic/Circle/SpriteSheetWhite.png", 32, 4),
    "shield": ("FX/Magic/Shield/SpriteSheetBlue.png", 24, 6),
    "spark": ("FX/Magic/Spark/SpriteSheet.png", 30, 9),
    "boost": ("FX/Magic/Boost/SpriteSheet.png", 53, 8),
    "aura": ("FX/Magic/Aura/SpriteSheet.png", 25, 5),
    "smoke": ("FX/Smoke/Smoke/SpriteSheet.png", 32, 6),
    "rain": ("FX/Particle/Rain.png", 8, 3),
    "leaf": ("FX/Particle/Leaf.png", 12, 6),
    "snow": ("FX/Particle/Snow.png", 8, 7),
    "ember": ("FX/Particle/Fire.png", 8, 12),
}

# ------------------------------------------------------------------ иконки 24x24

ICONS = {
    # предметы
    "herb": "Items/Resource/Grass.png",
    "bread": "Items/Food/Onigiri.png",
    "potion": "Items/Potion/LifePot.png",
    "mana_water": "Items/Potion/WaterPot.png",
    "antidote": "Items/Potion/MilkPot.png",
    "honey": "Items/Food/Honey.png",
    "meat": "Items/Food/Meat.png",
    "fish": "Items/Food/Fish.png",
    "fish_big": "Items/Food/Calamari.png",
    "beef": "Items/Food/Beaf.png",
    "nut": "Items/Food/Nut.png",
    "wood_sword": "Items/Weapons/Stick/Sprite.png",
    "short_sword": "Items/Weapons/Sword/Sprite.png",
    "iron_sword": "Items/Weapons/BigSword/Sprite.png",
    "rapier": "Items/Weapons/Rapier/Sprite.png",
    "katana": "Items/Weapons/Katana/Sprite.png",
    "lance": "Items/Weapons/Lance/Sprite.png",
    "axe": "Items/Weapons/Axe/Sprite.png",
    "hammer": "Items/Weapons/Hammer/Sprite.png",
    "staff": "Items/Weapons/MagicWand/Sprite.png",
    "book_w": "Items/Weapons/Book/Sprite.png",
    "rod": "Items/Weapons/Fishing Rod/Sprite.png",
    "pelt": "Items/Resource/Branch.png",
    "gem_green": "Items/Resource/GemGreen.png",
    "gem_red": "Items/Resource/GemRed.png",
    "gem_purple": "Items/Resource/GemPurple.png",
    "gem_yellow": "Items/Resource/GemYellow.png",
    "bar_iron": "Items/Resource/BarIron.png",
    "bar_copper": "Items/Resource/BarCopper.png",
    "bar_silver": "Items/Resource/BarSilver.png",
    "bar_gold": "Items/Resource/BarGold.png",
    "bar_mithril": "Items/Resource/BarMithril.png",
    "letter": "Items/Other/Letter.png",
    "book": "Items/Object/Book.png",
    "bag": "Items/Object/Bag.png",
    "money": "Items/Object/MoneyBag.png",
    "key": "Items/Treasure/GoldKey.png",
    "cup": "Items/Treasure/GoldCup.png",
    "scroll": "Items/Scroll/Scroll.png",
    "scroll_fire": "Items/Scroll/ScrollFire.png",
    "scroll_ice": "Items/Scroll/ScrollIce.png",
    "scroll_rock": "Items/Scroll/ScrollRock.png",
    "scroll_thunder": "Items/Scroll/ScrollThunder.png",
    "hourglass": "Items/Object/Hourglass.png",
    "gourd": "Items/Object/Gourd.png",
    "heart": "Items/Potion/Heart.png",
    "coin": "Items/Treasure/GoldCoin.png",
    "seed": "Items/Food/Seed1.png",
    # снаряжение (иконки умений)
    "armor": "Ui/Skill Icon/Items & Weapon/Armor.png",
    "helmet": "Ui/Skill Icon/Items & Weapon/Helmet.png",
    "ring": "Ui/Skill Icon/Items & Weapon/Ring.png",
    "amulet": "Ui/Skill Icon/Items & Weapon/Amulet.png",
    "boot": "Ui/Skill Icon/Items & Weapon/Boot.png",
    "guard": "Ui/Skill Icon/Items & Weapon/Guard.png",
    # заклинания и умения
    "sp_fire": "Ui/Skill Icon/Spell/Fireball.png",
    "sp_fire2": "Ui/Skill Icon/Spell/OrbFire.png",
    "sp_fire3": "Ui/Skill Icon/Spell/BookFire.png",
    "sp_explosion": "Ui/Skill Icon/Spell/Explosion.png",
    "sp_water": "Ui/Skill Icon/Spell/OrbWater.png",
    "sp_water2": "Ui/Skill Icon/Spell/WaterCanon.png",
    "sp_ice": "Ui/Skill Icon/Spell/BookIce.png",
    "sp_thunder": "Ui/Skill Icon/Spell/BookThunder.png",
    "sp_wind": "Ui/Skill Icon/Spell/BookWind.png",
    "sp_mist": "Ui/Skill Icon/Spell/Mist.png",
    "sp_rock": "Ui/Skill Icon/Spell/RockSpike.png",
    "sp_rock2": "Ui/Skill Icon/Spell/BookRock.png",
    "sp_plant": "Ui/Skill Icon/Spell/OrbPlant.png",
    "sp_heal": "Ui/Skill Icon/Spell/Heal.png",
    "sp_light": "Ui/Skill Icon/Spell/OrbLight.png",
    "sp_light2": "Ui/Skill Icon/Spell/BookLight.png",
    "sp_shield": "Ui/Skill Icon/Spell/DefenseUpgrade.png",
    "sp_attack_up": "Ui/Skill Icon/Spell/AttackUpgrade.png",
    "sp_counter": "Ui/Skill Icon/Spell/Counter.png",
    "sp_cut": "Ui/Skill Icon/Spell/Cut.png",
    "sp_camo": "Ui/Skill Icon/Spell/Camouflage.png",
    "sp_vision": "Ui/Skill Icon/Spell/Vision.png",
    "sp_luck": "Ui/Skill Icon/Spell/LuckUpgrade.png",
    "sp_weapon": "Ui/Skill Icon/Spell/MagicWeapon.png",
    "sp_upgrade": "Ui/Skill Icon/Spell/Upgrade.png",
    "sp_downgrade": "Ui/Skill Icon/Spell/Downgrade.png",
    "sp_alchemy": "Ui/Skill Icon/Spell/Alchemy.png",
    "sp_death": "Ui/Skill Icon/Spell/Death.png",
    "act_punch": "Ui/Skill Icon/Job & Action/Punch.png",
    "act_potion": "Ui/Skill Icon/Job & Action/Potion.png",
    "act_cook": "Ui/Skill Icon/Job & Action/Cook.png",
    "act_mine": "Ui/Skill Icon/Job & Action/Mine.png",
    "act_interact": "Ui/Skill Icon/Job & Action/Interact.png",
    "sun": "Ui/Skill Icon/Meteo/Sun.png",
    "moon": "Ui/Skill Icon/Meteo/Moon.png",
    "rain_icon": "Ui/Skill Icon/Meteo/Rain.png",
}

# ------------------------------------------------------------------ земля (тайлы 16x16)

# Блок автотайла 4x4: 3x3 «остров», столбец 3 — вертикальная полоса, строка 3 — горизонтальная, (3,3) — одиночный.
AUTOTILE = {
    "dirt": ("Backgrounds/Tilesets/TilesetFloor.png", 0, 7),
    "dirt_dark": ("Backgrounds/Tilesets/TilesetFloor.png", 11, 7),
    "water": ("Backgrounds/Tilesets/TilesetWater.png", 0, 6),
    "cobble": ("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png", 0, 12),
    "cave": ("Backgrounds/Tilesets/TilesetFloor.png", 11, 14),
    # север: снег, тропа по снегу, лёд
    "snow": ("Backgrounds/Tilesets/TilesetFloor.png", 0, 14),
    "dirt_snow": ("Backgrounds/Tilesets/TilesetFloor.png", 11, 14),
    "ice": ("Backgrounds/Tilesets/TilesetFloor.png", 0, 21),
}
# маска соседей того же типа: N=1, E=2, S=4, W=8 → (столбец, строка) в блоке
MASK = {
    15: (1, 1), 14: (1, 0), 13: (2, 1), 11: (1, 2), 7: (0, 1),
    6: (0, 0), 12: (2, 0), 3: (0, 2), 9: (2, 2),
    10: (1, 3), 2: (0, 3), 8: (2, 3),
    5: (3, 1), 4: (3, 0), 1: (3, 2), 0: (3, 3),
}

SINGLE = {
    # имя: (файл, столбец, строка)
    "grass": ("Backgrounds/Tilesets/TilesetFloor.png", 0, 12),
    "grass_t1": ("Backgrounds/Tilesets/TilesetFloor.png", 1, 12),
    "grass_t2": ("Backgrounds/Tilesets/TilesetFloor.png", 2, 12),
    "grass_t3": ("Backgrounds/Tilesets/TilesetFloor.png", 3, 12),
    "grass_t4": ("Backgrounds/Tilesets/TilesetFloor.png", 4, 12),
    "dgrass": ("Backgrounds/Tilesets/TilesetFloor.png", 11, 12),
    "dgrass_t1": ("Backgrounds/Tilesets/TilesetFloor.png", 12, 12),
    "dgrass_t2": ("Backgrounds/Tilesets/TilesetFloor.png", 13, 12),
    "dgrass_t3": ("Backgrounds/Tilesets/TilesetFloor.png", 14, 12),
    "dgrass_t4": ("Backgrounds/Tilesets/TilesetFloor.png", 15, 12),
    "snow_t1": ("Backgrounds/Tilesets/TilesetFloor.png", 0, 18),
    "snow_t2": ("Backgrounds/Tilesets/TilesetFloor.png", 1, 18),
    "snow_t3": ("Backgrounds/Tilesets/TilesetFloor.png", 1, 19),
    "snow_t4": ("Backgrounds/Tilesets/TilesetFloor.png", 3, 19),
    "plank": ("Backgrounds/Tilesets/TilesetWater.png", 1, 13),
    "plank2": ("Backgrounds/Tilesets/TilesetWater.png", 6, 13),
    "stone": ("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png", 12, 1),
    "stone_green": ("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png", 12, 7),
    "brick": ("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png", 1, 1),
    "brick_orange": ("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png", 1, 7),
    "cobble_dark": ("Backgrounds/Tilesets/Interior/TilesetInteriorFloor.png", 12, 13),
    "flower1": ("Backgrounds/Tilesets/TilesetNature.png", 0, 11),
    "flower2": ("Backgrounds/Tilesets/TilesetNature.png", 2, 11),
    "flower3": ("Backgrounds/Tilesets/TilesetNature.png", 3, 11),
    "flower4": ("Backgrounds/Tilesets/TilesetNature.png", 6, 11),
    "wheat_c": ("Backgrounds/Tilesets/TilesetElement.png", 14, 5),
    "wheat_t": ("Backgrounds/Tilesets/TilesetElement.png", 14, 4),
    "wheat_b": ("Backgrounds/Tilesets/TilesetElement.png", 14, 6),
    "wheat_l": ("Backgrounds/Tilesets/TilesetElement.png", 13, 5),
    "wheat_r": ("Backgrounds/Tilesets/TilesetElement.png", 15, 5),
    "wheat_tl": ("Backgrounds/Tilesets/TilesetElement.png", 13, 4),
    "wheat_tr": ("Backgrounds/Tilesets/TilesetElement.png", 15, 4),
    "wheat_bl": ("Backgrounds/Tilesets/TilesetElement.png", 13, 6),
    "wheat_br": ("Backgrounds/Tilesets/TilesetElement.png", 15, 6),
}

# ------------------------------------------------------------------ объекты (рисуются по глубине)

OBJECTS = {
    # имя: (файл, столбец, строка, ширина, высота) в тайлах
    "tree1": ("Backgrounds/Tilesets/TilesetNature.png", 0, 0, 32, 40, "px"),
    "pine": ("Backgrounds/Tilesets/TilesetNature.png", 32, 0, 32, 40, "px"),
    "dead_tree": ("Backgrounds/Tilesets/TilesetNature.png", 64, 0, 32, 40, "px"),
    "tree3": ("Backgrounds/Tilesets/TilesetNature.png", 96, 0, 32, 40, "px"),
    "tree2": ("Backgrounds/Tilesets/TilesetNature.png", 256, 0, 32, 40, "px"),
    "tree_yellow": ("Backgrounds/Tilesets/TilesetNature.png", 288, 0, 32, 40, "px"),
    "small_tree": ("Backgrounds/Tilesets/TilesetNature.png", 96, 128, 32, 32, "px"),
    "bigtree": ("Backgrounds/Tilesets/TilesetNature.png", 48, 280, 48, 56, "px"),
    "blossom": ("Backgrounds/Tilesets/TilesetNature.png", 0, 280, 48, 56, "px"),
    "bush": ("Backgrounds/Tilesets/TilesetNature.png", 1, 10, 1, 1),
    "bush2": ("Backgrounds/Tilesets/TilesetNature.png", 2, 10, 1, 1),
    "bush3": ("Backgrounds/Tilesets/TilesetNature.png", 0, 10, 1, 1),
    "fern": ("Backgrounds/Tilesets/TilesetNature.png", 5, 11, 1, 1),
    "rock": ("Backgrounds/Tilesets/TilesetNature.png", 4, 13, 1, 1),
    "rock2": ("Backgrounds/Tilesets/TilesetNature.png", 5, 13, 1, 1),
    "boulder": ("Backgrounds/Tilesets/TilesetNature.png", 14, 8, 2, 2),
    "boulder_grey": ("Backgrounds/Tilesets/TilesetNature.png", 17, 8, 2, 2),
    "stump": ("Backgrounds/Tilesets/TilesetNature.png", 4, 8, 1, 1),
    "big_stump": ("Backgrounds/Tilesets/TilesetNature.png", 0, 8, 2, 2),
    "crystal": ("Backgrounds/Tilesets/TilesetNature.png", 1, 14, 1, 1),
    # Лабиринт Телепортации: плиты, шипы, печати, сферы
    "plate": ("Backgrounds/Tilesets/TilesetDungeon.png", 0, 1, 1, 1),
    "plate_down": ("Backgrounds/Tilesets/TilesetDungeon.png", 1, 1, 1, 1),
    "spikes": ("Backgrounds/Tilesets/TilesetDungeon.png", 4, 1, 1, 1),
    "spikes_off": ("Backgrounds/Tilesets/TilesetDungeon.png", 5, 1, 1, 1),
    "door_sealed": ("Backgrounds/Tilesets/TilesetDungeon.png", 0, 0, 1, 1),
    "orb_green": ("Backgrounds/Tilesets/TilesetDungeon.png", 3, 2, 1, 1),
    "orb_blue": ("Backgrounds/Tilesets/TilesetDungeon.png", 4, 2, 1, 1),
    "orb_white": ("Backgrounds/Tilesets/TilesetDungeon.png", 5, 2, 1, 1),
    "orb_red": ("Backgrounds/Tilesets/TilesetDungeon.png", 6, 2, 1, 1),
    "manatite": ("Backgrounds/Tilesets/TilesetDungeon.png", 7, 3, 1, 1),
    "crystal2": ("Backgrounds/Tilesets/TilesetNature.png", 2, 14, 1, 1),
    "ore": ("Backgrounds/Tilesets/TilesetNature.png", 5, 14, 1, 1),
    # дома (ширина × высота, дверь — в описании build_maps)
    "house_orange": ("Backgrounds/Tilesets/TilesetHouse.png", 0, 0, 4, 3),
    "house_beige": ("Backgrounds/Tilesets/TilesetHouse.png", 4, 0, 4, 3),
    "house_orange2": ("Backgrounds/Tilesets/TilesetHouse.png", 8, 0, 4, 3),
    "house_red": ("Backgrounds/Tilesets/TilesetHouse.png", 12, 0, 4, 3),
    "shop": ("Backgrounds/Tilesets/TilesetHouse.png", 16, 0, 3, 3),
    "house_dark": ("Backgrounds/Tilesets/TilesetHouse.png", 19, 0, 4, 3),
    "house_round": ("Backgrounds/Tilesets/TilesetHouse.png", 23, 0, 3, 3),
    "house_wood": ("Backgrounds/Tilesets/TilesetHouse.png", 26, 0, 3, 3),
    "hall": ("Backgrounds/Tilesets/TilesetHouse.png", 25, 7, 4, 7),
    "inn": ("Backgrounds/Tilesets/TilesetHouse.png", 25, 15, 4, 4),
    "forge": ("Backgrounds/Tilesets/TilesetHouse.png", 29, 4, 3, 4),
    "barrel_big": ("Backgrounds/Tilesets/TilesetHouse.png", 18, 11, 1, 1),
    "statue": ("Backgrounds/Tilesets/TilesetHouse.png", 1, 15, 2, 3),
    "banner_red": ("Backgrounds/Tilesets/TilesetHouse.png", 24, 20, 1, 2),
    # реквизит
    "crate": ("Backgrounds/Tilesets/TilesetElement.png", 0, 0, 1, 1),
    "barrel": ("Backgrounds/Tilesets/TilesetElement.png", 1, 0, 1, 1),
    "pot": ("Backgrounds/Tilesets/TilesetElement.png", 4, 0, 1, 1),
    "bucket": ("Backgrounds/Tilesets/TilesetElement.png", 5, 0, 1, 1),
    "cabinet": ("Backgrounds/Tilesets/TilesetElement.png", 7, 0, 1, 1),
    "small_table": ("Backgrounds/Tilesets/TilesetElement.png", 8, 0, 1, 1),
    "desk": ("Backgrounds/Tilesets/TilesetElement.png", 10, 0, 1, 1),
    "stool": ("Backgrounds/Tilesets/TilesetElement.png", 11, 0, 1, 1),
    "oven": ("Backgrounds/Tilesets/TilesetElement.png", 12, 0, 1, 1),
    "lamp_post": ("Backgrounds/Tilesets/TilesetElement.png", 13, 0, 1, 1),
    "scarecrow": ("Backgrounds/Tilesets/TilesetElement.png", 15, 0, 1, 1),
    "sack": ("Backgrounds/Tilesets/TilesetElement.png", 1, 1, 1, 1),
    "basket": ("Backgrounds/Tilesets/TilesetElement.png", 2, 1, 1, 1),
    "chest": ("Backgrounds/Tilesets/TilesetElement.png", 3, 1, 1, 1),
    "cauldron": ("Backgrounds/Tilesets/TilesetElement.png", 4, 1, 1, 1),
    "bench": ("Backgrounds/Tilesets/TilesetElement.png", 11, 1, 3, 1),
    "sign": ("Backgrounds/Tilesets/TilesetElement.png", 0, 2, 1, 1),
    "grave": ("Backgrounds/Tilesets/TilesetElement.png", 4, 2, 1, 1),
    "well": ("Backgrounds/Tilesets/TilesetElement.png", 7, 1, 1, 2),
    "books": ("Backgrounds/Tilesets/TilesetElement.png", 9, 2, 1, 1),
    "cart": ("Backgrounds/Tilesets/TilesetElement.png", 0, 3, 2, 2),
    "hay": ("Backgrounds/Tilesets/TilesetElement.png", 4, 4, 2, 1),
    "plant": ("Backgrounds/Tilesets/TilesetElement.png", 0, 7, 1, 2),
    "drawer": ("Backgrounds/Tilesets/TilesetElement.png", 1, 8, 1, 1),
    "shelf": ("Backgrounds/Tilesets/TilesetElement.png", 3, 7, 1, 2),
    "shelf_empty": ("Backgrounds/Tilesets/TilesetElement.png", 4, 7, 1, 2),
    "dresser": ("Backgrounds/Tilesets/TilesetElement.png", 6, 8, 2, 1),
    "bigshelf": ("Backgrounds/Tilesets/TilesetElement.png", 8, 7, 2, 2),
    "chair": ("Backgrounds/Tilesets/TilesetElement.png", 0, 9, 1, 1),
    "board": ("Backgrounds/Tilesets/TilesetElement.png", 4, 9, 1, 1),
    "curtain": ("Backgrounds/Tilesets/TilesetElement.png", 7, 9, 1, 1),
    "longtable": ("Backgrounds/Tilesets/TilesetElement.png", 2, 10, 3, 1),
    "picture": ("Backgrounds/Tilesets/TilesetElement.png", 8, 10, 1, 1),
    "counter": ("Backgrounds/Tilesets/TilesetElement.png", 2, 11, 3, 1),
    "bed_red": ("Backgrounds/Tilesets/tileset_bed.png", 5, 3, 1, 2),
    "bed_blue": ("Backgrounds/Tilesets/tileset_bed.png", 12, 3, 1, 2),
    "bed_green": ("Backgrounds/Tilesets/tileset_bed.png", 12, 0, 1, 2),
    "bed_double": ("Backgrounds/Tilesets/tileset_bed.png", 0, 3, 2, 3),
    "rug_big": ("Backgrounds/Tilesets/tileset_bed.png", 2, 6, 3, 2),
}

MUSIC = {
    "title": "38 - Intro.ogg",
    "sad": "7 - Sad Theme.ogg",
    "home": "5 - Peaceful.ogg",
    "village": "33 - Calm Village.ogg",
    "forest": "11 - Clearing.ogg",
    "road": "23 - Road.ogg",
    "city": "4 - Village.ogg",
    "manor": "32 - Manor.ogg",
    "tavern": "27 - Chill.ogg",
    "battle": "17 - Fight.ogg",
    "boss": "28 - Tension.ogg",
    "cave": "2 - The Cave.ogg",
    "story": "6 - Story.ogg",
    "night": "9 - Quiet.ogg",
    # сборка 7: свои треки для глав и важных сцен
    "dragon": "24 - Final Area.ogg",
    "temple": "12 - Temple.ogg",
    "lost_village": "26 - Lost Village.ogg",
    "dark_forest": "37 - Dark Forest.ogg",
    "arena": "34  - Fight.ogg",
    "festival": "20 - Good Time.ogg",
    "curse": "14 - Curse.ogg",
    "lament": "29 - Lament.ogg",
    "farewell": "16 - Melancholia.ogg",
    "boat": "39 - Boat.ogg",
    "sunny": "31 - Sunny.ogg",
    "dungeon": "21 - Dungeon.ogg",
    "mystic": "13 - Mystical.ogg",
    "adventure": "35 - Adventure.ogg",
    # сборка 9: север и Раноа
    "north": "19 - Ascension.ogg",
    "ice": "18 - Aquatic.ogg",
    "academy": "36 - Village.ogg",
    "study": "22 - Dream.ogg",
    "dorm": "25 - End Theme 2.ogg",
    "revelation": "3 - Revelation.ogg",
    # сборка 10: Бегарит и лабиринт
    "bazaar": "1 - Adventure Begin.ogg",
    "desert": "30 - Ruins.ogg",
    "crypt": "40 - Crypt.ogg",
    "lair": "10 - Dark Castle.ogg",
    # сборка 12: семейный дом и Орстед
    "family": "8 - End Theme.ogg",
    "mentor": "15 - Credit Theme.ogg",
}

SFX = {
    "hit": "Sounds/Hit & Impact/Hit1.wav",
    "hit2": "Sounds/Hit & Impact/Hit5.wav",
    "impact": "Sounds/Hit & Impact/Impact.wav",
    "slash": "Sounds/Whoosh & Slash/Slash.wav",
    "slash2": "Sounds/Whoosh & Slash/Slash3.wav",
    "whoosh": "Sounds/Whoosh & Slash/Whoosh.wav",
    "fire": "Sounds/Elemental/Fireball.wav",
    "water": "Sounds/Elemental/Water2.wav",
    "splash": "Sounds/Elemental/Water5.wav",
    "wind": "Sounds/Whoosh & Slash/Whoosh2.wav",
    "earth": "Sounds/Hit & Impact/Impact3.wav",
    "explosion": "Sounds/Elemental/Explosion2.wav",
    "thunder": "Sounds/Elemental/Explosion5.wav",
    "heal": "Sounds/Magic & Skill/Heal.wav",
    "magic": "Sounds/Magic & Skill/Magic1.wav",
    "buff": "Sounds/Magic & Skill/Magic3.wav",
    "spirit": "Sounds/Magic & Skill/Spirit.wav",
    "accept": "Sounds/Menu/Accept.wav",
    "cancel": "Sounds/Menu/Cancel.wav",
    "move": "Sounds/Menu/Move1.wav",
    "menu": "Sounds/Menu/Menu5.wav",
    "coin": "Sounds/Bonus/Coin.wav",
    "bonus": "Sounds/Bonus/Bonus.wav",
    "powerup": "Sounds/Bonus/PowerUp1.wav",
    "alert": "Sounds/Alert/Alert.wav",
    "voice": "Sounds/Voice/Voice1.wav",
    "voice2": "Sounds/Voice/Voice4.wav",
    "jump": "Sounds/Jump & Bounce/Jump.wav",
    "bounce": "Sounds/Jump & Bounce/Bounce.wav",
    "dog": "Sounds/Creature/Dog.wav",
    "bird": "Sounds/Creature/Bird.wav",
    "levelup": "Jingles/LevelUp1.wav",
    "victory": "Jingles/Success1.wav",
    "gameover": "Jingles/GameOver.wav",
    "secret": "Jingles/Secret1.wav",
    "rain": "Sounds/Ambient/Rain.wav",
    "river": "Sounds/Ambient/River.wav",
    # окружение и действия (сборка 7)
    "wind_loop": "Sounds/Ambient/Wind.wav",
    "waves": "Sounds/Ambient/Wave.wav",
    "storm": "Sounds/Ambient/Storm.wav",
    "duck": "Sounds/Creature/Duck.wav",
    "wings": "Sounds/Creature/Wings.wav",
    "door": "Sounds/Hit & Impact/Impact4.wav",
    "voice3": "Sounds/Voice/Voice2.wav",
    "voice4": "Sounds/Voice/Voice6.wav",
    "voice5": "Sounds/Voice/Voice8.wav",
    "voice6": "Sounds/Voice/Voice10.wav",
    "close": "Sounds/Menu/Cancel2.wav",
    # сборка 12: доспех, крит, сон, добивание
    "clank": "Sounds/Hit & Impact/Hit7.wav",
    "armor_on": "Sounds/Magic & Skill/Magic5.wav",
    "crit": "Sounds/Hit & Impact/Impact5.wav",
    "dream": "Sounds/Magic & Skill/Strange.wav",
    "finisher": "Sounds/Elemental/Explosion6.wav",
}

UI = {
    "dialog": "Ui/Dialog/DialogBox.png",
    "dialog_face": "Ui/Dialog/DialogBoxFaceset.png",
    "faceset_box": "Ui/Dialog/FacesetBox.png",
    "choice": "Ui/Dialog/ChoiceBox.png",
    "panel": "Ui/Theme/Theme Wood/nine_path_panel.png",
    "panel2": "Ui/Theme/Theme Wood/nine_path_panel_2.png",
    "panel_interior": "Ui/Theme/Theme Wood/nine_path_panel_interior.png",
    "button": "Ui/Theme/Theme Wood/button_normal.png",
    "button_pressed": "Ui/Theme/Theme Wood/button_pressed.png",
    "cell": "Ui/Theme/Theme Wood/inventory_cell.png",
}

EMOTES = {"emote_excl": "Ui/Emote/emote2.png", "emote_q": "Ui/Emote/emote3.png", "emote_heart": "Ui/Emote/emote8.png",
          "emote_music": "Ui/Emote/emote10.png", "emote_zzz": "Ui/Emote/emote14.png", "emote_angry": "Ui/Emote/emote6.png"}


# ------------------------------------------------------------------ процедурные дополнения в стиле набора

OUT = (32, 26, 38, 255)


def proc_fence(kind):
    """Деревянный забор в стиле набора: h — горизонтальный, v — вертикальный, p — столбик."""
    im = new(T, T)
    d = ImageDraw.Draw(im)
    wood, light, dark = (196, 120, 64, 255), (232, 160, 92, 255), (122, 68, 40, 255)
    if kind in ("h", "p"):
        if kind == "h":
            for y in (6, 11):
                d.rectangle((0, y - 1, 15, y + 1), fill=OUT)
                d.rectangle((0, y, 15, y), fill=wood)
                d.line((0, y - 1, 15, y - 1), fill=light)
        for x in (2, 12) if kind == "h" else (7,):
            d.rectangle((x - 2, 2, x + 2, 15), fill=OUT)
            d.rectangle((x - 1, 3, x + 1, 14), fill=wood)
            d.line((x - 1, 3, x - 1, 14), fill=light)
            d.line((x + 1, 3, x + 1, 14), fill=dark)
    else:
        d.rectangle((5, 0, 10, 15), fill=OUT)
        d.rectangle((6, 0, 9, 15), fill=wood)
        d.line((6, 0, 6, 15), fill=light)
        for y in (3, 11):
            d.rectangle((4, y - 2, 11, y + 2), fill=OUT)
            d.rectangle((5, y - 1, 10, y + 1), fill=wood)
    return im


def proc_wall_top(color=(46, 38, 54, 255), rim=(78, 66, 88, 255)):
    im = new(T, T, color)
    d = ImageDraw.Draw(im)
    rnd = random.Random(7)
    for _ in range(6):
        x, y = rnd.randrange(16), rnd.randrange(16)
        d.point((x, y), fill=rim)
    return im


def proc_wall_face(brick):
    im = brick.copy()
    shade = new(T, 3, (0, 0, 0, 90))
    im.alpha_composite(shade, (0, 13))
    top = new(T, 2, (24, 20, 28, 255))
    im.alpha_composite(top, (0, 0))
    return im


def proc_void():
    return new(T, T, (11, 10, 16, 255))


def proc_mat(base):
    im = base.copy()
    d = ImageDraw.Draw(im)
    d.rectangle((2, 4, 13, 12), fill=OUT)
    d.rectangle((3, 5, 12, 11), fill=(88, 120, 70, 255))
    d.rectangle((4, 6, 11, 10), fill=(110, 150, 86, 255))
    return im


def proc_rug(base, color=(150, 44, 44, 255), trim=(220, 170, 80, 255)):
    im = base.copy()
    d = ImageDraw.Draw(im)
    d.rectangle((0, 1, 15, 14), fill=color)
    for x in range(1, 16, 4):
        d.point((x, 7), fill=trim)
        d.point((x + 1, 8), fill=trim)
    return im


def proc_fountain():
    im = new(32, 32)
    d = ImageDraw.Draw(im)
    d.ellipse((1, 9, 30, 30), fill=OUT)
    d.ellipse((2, 10, 29, 29), fill=(150, 150, 162, 255))
    d.ellipse((5, 13, 26, 27), fill=(70, 150, 210, 255))
    d.ellipse((7, 15, 24, 25), fill=(100, 180, 230, 255))
    d.rectangle((14, 4, 17, 19), fill=OUT)
    d.rectangle((15, 5, 16, 19), fill=(170, 170, 180, 255))
    d.ellipse((10, 1, 21, 8), fill=OUT)
    d.ellipse((11, 2, 20, 7), fill=(130, 200, 240, 255))
    for x, y in ((9, 18), (21, 21), (12, 23)):
        d.point((x, y), fill=(230, 245, 255, 255))
    return im


def proc_stall():
    im = new(T, 24)
    d = ImageDraw.Draw(im)
    d.rectangle((0, 0, 15, 8), fill=OUT)
    for i, x in enumerate(range(1, 15, 3)):
        d.rectangle((x, 1, x + 2, 7), fill=(200, 60, 60, 255) if i % 2 == 0 else (240, 230, 210, 255))
    d.rectangle((1, 8, 2, 23), fill=OUT)
    d.rectangle((13, 8, 14, 23), fill=OUT)
    d.rectangle((0, 14, 15, 23), fill=OUT)
    d.rectangle((1, 15, 14, 22), fill=(170, 104, 56, 255))
    d.rectangle((2, 13, 5, 15), fill=(240, 140, 50, 255))
    d.rectangle((7, 13, 9, 15), fill=(110, 180, 70, 255))
    d.rectangle((11, 13, 13, 15), fill=(220, 200, 90, 255))
    return im


def proc_city_wall(top=True):
    base = new(T, T, (112, 112, 122, 255))
    d = ImageDraw.Draw(base)
    for y in range(0, 16, 4):
        d.line((0, y, 15, y), fill=(84, 84, 94, 255))
        off = 0 if (y // 4) % 2 == 0 else 4
        for x in range(off, 16, 8):
            d.line((x, y, x, y + 3), fill=(84, 84, 94, 255))
    if top:
        d.rectangle((0, 0, 15, 2), fill=(140, 140, 150, 255))
        d.line((0, 0, 15, 0), fill=OUT)
    return base


# ------------------------------------------------------------------ упаковка


class Packer:
    """Простая полочная упаковка разных по размеру картинок в один лист."""

    def __init__(self, width=512):
        self.w = width
        self.x = self.y = self.row_h = 0
        self.items = []

    def add(self, name, im):
        if self.x + im.width > self.w:
            self.x = 0
            self.y += self.row_h + 1
            self.row_h = 0
        self.items.append((name, im, self.x, self.y))
        self.x += im.width + 1
        self.row_h = max(self.row_h, im.height)

    def build(self):
        h = self.y + self.row_h + 1
        sheet = new(self.w, h)
        rects = {}
        for name, im, x, y in self.items:
            sheet.alpha_composite(im, (x, y))
            rects[name] = [x, y, im.width, im.height]
        return sheet, rects


def fit24(im):
    out = new(24, 24)
    if im.width > 24 or im.height > 24:
        k = min(24 / im.width, 24 / im.height)
        im = im.resize((max(1, int(im.width * k)), max(1, int(im.height * k))), Image.NEAREST)
    elif im.width <= 12 and im.height <= 12:
        im = im.resize((im.width * 2, im.height * 2), Image.NEAREST)
    out.alpha_composite(im, ((24 - im.width) // 2, (24 - im.height) // 2))
    return out


def main():
    if not PACK or not os.path.isdir(P("Actor")):
        sys.exit("Укажи путь к папке «Ninja Adventure - Asset Pack»")
    os.makedirs(IMG, exist_ok=True)
    manifest = {"tile": T}

    # персонажи + портреты
    rows, faces, chars, face_idx = [], [], {}, {}
    for name, spec in CHARS.items():
        folder = spec if isinstance(spec, str) else spec[0]
        row, face = char_row(folder)
        if not isinstance(spec, str):
            row = recolor(row, spec[1])
            face = recolor(face, spec[1]) if face is not None else None
            if len(spec) > 2 and spec[2] == "glasses" and face is not None:
                face = glasses(face.resize((38, 38), Image.NEAREST))
        chars[name] = len(rows)
        rows.append(row)
        if face is not None:
            face_idx[name] = len(faces)
            faces.append(face.resize((38, 38), Image.NEAREST) if face.size != (38, 38) else face)
    sheet = new(20 * T, len(rows) * T)
    for i, r in enumerate(rows):
        sheet.alpha_composite(r, (0, i * T))
    sheet.save(os.path.join(IMG, "chars.png"))
    manifest["chars"] = chars

    # монстры
    mrows, mobs, mob_face = [], {}, {}
    for name, (folder, kind) in MOBS.items():
        row, face = mob_row(folder, kind)
        if name in FROST:
            row = frost(row)
            face = frost(face) if face is not None else None
        mobs[name] = len(mrows)
        mrows.append(row)
        if face is not None:
            mob_face[name] = len(faces)
            faces.append(face.resize((38, 38), Image.NEAREST) if face.size != (38, 38) else face)
    mobs["dummy"] = len(mrows)
    mrows.append(scarecrow_row())
    ms = new(16 * 32, len(mrows) * 32)
    for i, r in enumerate(mrows):
        ms.alpha_composite(r, (0, i * 32))
    ms.save(os.path.join(IMG, "mobs.png"))
    manifest["mobs"] = mobs

    # боссы
    boss_meta, boss_rows = {}, []
    y = 0
    for name, spec in BOSSES.items():
        folder, fname, n = spec[:3]
        im = load("Actor", "Boss", folder, fname)
        if len(spec) > 3:
            im = hue_shift(im, spec[3])
        fw = im.width // n
        boss_meta[name] = {"y": y, "w": fw, "h": im.height, "n": n}
        boss_rows.append(im)
        face = [f for f in os.listdir(P("Actor", "Boss", folder)) if f.startswith("Faceset")]
        if face:
            mob_face[name] = len(faces)
            fc = load("Actor", "Boss", folder, face[0])
            if len(spec) > 3:
                fc = hue_shift(fc, spec[3])
            faces.append(fc.resize((38, 38), Image.NEAREST) if fc.size != (38, 38) else fc)
        y += im.height
    bs = new(max(r.width for r in boss_rows), y)
    yy = 0
    for r in boss_rows:
        bs.alpha_composite(r, (0, yy))
        yy += r.height
    bs.save(os.path.join(IMG, "bosses.png"))
    manifest["bosses"] = boss_meta

    # портреты
    fs = new(16 * 38, ((len(faces) + 15) // 16) * 38)
    for i, f in enumerate(faces):
        fs.alpha_composite(f.crop((0, 0, 38, 38)), ((i % 16) * 38, (i // 16) * 38))
    fs.save(os.path.join(IMG, "faces.png"))
    manifest["faces"] = face_idx
    manifest["mobFaces"] = mob_face

    # эффекты
    fx_meta, fx_rows, y = {}, [], 0
    for name, (path, fw, n) in FX.items():
        im = load(*path.split("/"))
        fx_meta[name] = {"y": y, "w": fw, "h": im.height, "n": n}
        fx_rows.append(im.crop((0, 0, fw * n, im.height)))
        y += im.height
    fxs = new(max(r.width for r in fx_rows), y)
    yy = 0
    for r in fx_rows:
        fxs.alpha_composite(r, (0, yy))
        yy += r.height
    fxs.save(os.path.join(IMG, "fx.png"))
    manifest["fx"] = fx_meta

    # иконки
    icon_idx = {}
    ic = new(16 * 24, ((len(ICONS) + 15) // 16) * 24)
    for i, (name, path) in enumerate(ICONS.items()):
        icon_idx[name] = i
        ic.alpha_composite(fit24(load(*path.split("/"))), ((i % 16) * 24, (i // 16) * 24))
    ic.save(os.path.join(IMG, "icons.png"))
    manifest["icons"] = icon_idx

    # земля
    ground_tiles, ground = [], {}

    def add_ground(name, im):
        ground[name] = len(ground_tiles)
        ground_tiles.append(im)

    for name, (path, cx, cy) in SINGLE.items():
        add_ground(name, tile(load(*path.split("/")), cx, cy))
    for name, (path, ox, oy) in AUTOTILE.items():
        src = load(*path.split("/"))
        for mask, (dx, dy) in MASK.items():
            add_ground(f"{name}_{mask}", tile(src, ox + dx, oy + dy))
    brick = ground_tiles[ground["brick"]]
    add_ground("wall_top", proc_wall_top())
    add_ground("wall_face", proc_wall_face(brick))
    add_ground("cave_wall_top", proc_wall_top((40, 34, 30, 255), (70, 60, 50, 255)))
    add_ground("cave_wall_face", proc_wall_face(ImageEnhance.Brightness(
        ImageEnhance.Color(ground_tiles[ground["cobble_dark"]]).enhance(0.4)).enhance(0.8)))
    add_ground("city_wall_top", proc_city_wall(True))
    add_ground("city_wall_face", proc_city_wall(False))
    add_ground("void", proc_void())
    add_ground("mat", proc_mat(ground_tiles[ground["plank"]]))
    add_ground("rug", proc_rug(ground_tiles[ground["plank"]]))
    add_ground("rug_blue", proc_rug(ground_tiles[ground["stone"]], (44, 64, 140, 255)))
    gs = new(16 * T, ((len(ground_tiles) + 15) // 16) * T)
    for i, t in enumerate(ground_tiles):
        gs.alpha_composite(t, ((i % 16) * T, (i // 16) * T))
    gs.save(os.path.join(IMG, "ground.png"))
    manifest["ground"] = ground
    manifest["groundPerRow"] = 16

    # объекты
    pk = Packer(512)
    for name, spec in OBJECTS.items():
        path, cx, cy, w, h = spec[:5]
        src = load(*path.split("/"))
        if len(spec) > 5 and spec[5] == "px":
            pk.add(name, src.crop((cx, cy, cx + w, cy + h)))
        else:
            pk.add(name, tile(src, cx, cy, w, h))
    pk.add("fence_h", proc_fence("h"))
    pk.add("fence_v", proc_fence("v"))
    pk.add("fence_p", proc_fence("p"))
    pk.add("fountain", proc_fountain())
    pk.add("stall", proc_stall())
    sheet, rects = pk.build()
    sheet.save(os.path.join(IMG, "objects.png"))
    manifest["objects"] = rects

    # интерфейс
    os.makedirs(os.path.join(IMG, "ui"), exist_ok=True)
    for name, path in {**UI, **EMOTES}.items():
        shutil.copy(P(*path.split("/")), os.path.join(IMG, "ui", name + ".png"))

    with open(os.path.join(IMG, "sprites.json"), "w", encoding="utf-8") as f:
        json.dump(manifest, f, ensure_ascii=False, indent=1)

    # звук: музыка пережимается в ogg 64 кбит/с (меньше размер APK)
    os.makedirs(os.path.join(AUD, "music"), exist_ok=True)
    os.makedirs(os.path.join(AUD, "sfx"), exist_ok=True)
    for name, fname in MUSIC.items():
        src = P("Audio", "Musics", fname)
        dst = os.path.join(AUD, "music", name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-c:a", "libvorbis", "-b:a", "64k", dst], check=True)
    for name, path in SFX.items():
        src = P("Audio", *path.split("/"))
        dst = os.path.join(AUD, "sfx", name + ".ogg")
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", src, "-ac", "1", "-c:a", "libvorbis", "-q:a", "3", dst],
                       check=True)
    shutil.copy(P("LICENSE.txt"), os.path.join(ROOT, "assets", "NINJA_ADVENTURE_LICENSE.txt"))
    print("chars", len(chars), "mobs", len(mobs), "faces", len(faces), "ground", len(ground_tiles), "objects", len(rects),
          "icons", len(icon_idx), "fx", len(fx_meta))


if __name__ == "__main__":
    main()
