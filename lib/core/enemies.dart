/// Враги и группы врагов для боёв.
library;

import 'magic.dart';

enum MoveKind {
  /// Удар по одной цели.
  hit,

  /// Удар по всем.
  hitAll,

  /// Удар, который оглушает.
  stunHit,

  /// Удар с ядом.
  poisonHit,

  /// Ярость всем своим (+30% к атаке).
  howl,

  /// Лечит себя (power — процент от максимума).
  heal,

  /// Встаёт в защиту.
  guard,

  /// Магия (по одной цели), стихия в element.
  spell,

  /// «Нарушение магии»: снимает с отряда усиления (доспех, защиту, ярость) и бьёт магией всех.
  dispel,
}

class EnemyMove {
  const EnemyMove(this.name, this.kind, {this.mult = 1.0, this.element});
  final String name;
  final MoveKind kind;
  final double mult;
  final MagicElement? element;
}

class EnemyDef {
  const EnemyDef({
    required this.id,
    required this.name,
    required this.sprite,
    required this.hp,
    required this.atk,
    required this.def,
    required this.mres,
    required this.agi,
    required this.xp,
    required this.money,
    required this.pattern,
    this.drops = const {},
    this.weak = const {},
    this.resist = const {},
    this.intel = 0,
    this.desc = '',
    this.race,
    this.phase2 = const [],
    this.phase2Text = '',
    this.barrier = false,
    this.guardedBy = const {},
    this.phase2Weak = const {},
    this.phase2Resist = const {},
    this.revive = false,
  });

  final String id;
  final String name;

  /// 'mob:wolf' или 'char:bandit'.
  final String sprite;
  final int hp;
  final int atk;
  final int def;
  final int mres;
  final int agi;
  final int intel;
  final int xp;

  /// Деньги в медных монетах.
  final int money;

  /// Ходы по кругу: враги ходят предсказуемо, их можно выучить.
  final List<EnemyMove> pattern;

  /// Что выпадает всегда (без случайности).
  final Map<String, int> drops;
  final Set<MagicElement> weak;
  final Set<MagicElement> resist;
  final String desc;
  final String? race;

  /// Вторая фаза босса: когда здоровья становится меньше половины, он меняет ходы.
  final List<EnemyMove> phase2;
  final String phase2Text;

  /// Загадка: барьер гасит 85% урона. Снимают его только комбо близнецов или пробой стойки;
  /// через два раунда барьер возвращается.
  final bool barrier;

  /// Загадка: пока жив кто-то из этих врагов (по id), босс получает лишь 20% урона.
  final Set<String> guardedBy;

  /// Загадка: во второй фазе слабости и сопротивления меняются.
  final Set<MagicElement> phase2Weak;
  final Set<MagicElement> phase2Resist;

  /// Загадка: бессмертный — встаёт с 40% здоровья, если добивающий удар пришёлся не по пробитой стойке (до 3 раз).
  final bool revive;

  bool get isPuzzle => barrier || guardedBy.isNotEmpty || phase2Weak.isNotEmpty || revive;
}

const _bite = EnemyMove('Укус', MoveKind.hit);
const _howl = EnemyMove('Вой', MoveKind.howl);

const List<EnemyDef> enemies = [
  EnemyDef(
      id: 'wolf', name: 'Лесной волк', sprite: 'mob:wolf', hp: 22, atk: 7, def: 2, mres: 1, agi: 8, xp: 9, money: 6,
      pattern: [_bite, _bite, _howl], drops: {'wolf_pelt': 1}, weak: {MagicElement.fire},
      desc: 'Охотится стаей. После двух укусов воет — и стая звереет.'),
  EnemyDef(
      id: 'pack_leader', name: 'Вожак стаи', sprite: 'mob:pack_leader', hp: 120, atk: 12, def: 5, mres: 4, agi: 11,
      xp: 80, money: 120,
      pattern: [
        EnemyMove('Рывок', MoveKind.hit, mult: 1.3),
        _howl,
        EnemyMove('Разорвать', MoveKind.hit, mult: 1.6),
        EnemyMove('Вой стаи', MoveKind.hitAll, mult: 0.8),
      ],
      drops: {'leader_fang': 1, 'wolf_pelt': 2}, weak: {MagicElement.fire},
      desc: 'Огромный чёрный волк с красными глазами. Каждый четвёртый ход бьёт по всем.'),
  EnemyDef(
      id: 'rabbit', name: 'Рогатый кролик', sprite: 'mob:rabbit', hp: 12, atk: 5, def: 1, mres: 1, agi: 12, xp: 5,
      money: 3, pattern: [EnemyMove('Бодает рогом', MoveKind.hit)], drops: {'rabbit_horn': 1},
      weak: {MagicElement.wind}, desc: 'Быстрый, но хрупкий.'),
  EnemyDef(
      id: 'boar', name: 'Дикий кабан', sprite: 'mob:boar', hp: 40, atk: 10, def: 4, mres: 2, agi: 4, xp: 16, money: 10,
      pattern: [
        EnemyMove('Разбег', MoveKind.guard),
        EnemyMove('Таран', MoveKind.stunHit, mult: 1.5),
        EnemyMove('Клыки', MoveKind.hit),
      ],
      drops: {'boar_tusk': 1}, weak: {MagicElement.earth},
      desc: 'Сначала разбегается, потом таранит так, что ты пропускаешь ход. Медленный.'),
  EnemyDef(
      id: 'slime', name: 'Слизень', sprite: 'mob:slime', hp: 18, atk: 5, def: 6, mres: 0, agi: 3, xp: 7, money: 4,
      pattern: [EnemyMove('Плевок', MoveKind.poisonHit), EnemyMove('Прыжок', MoveKind.hit)],
      drops: {'slime_gel': 1}, weak: {MagicElement.fire, MagicElement.wind}, resist: {MagicElement.water},
      desc: 'Мечом его бить тяжело, магией — легко.'),
  EnemyDef(
      id: 'treant', name: 'Молодой древень', sprite: 'mob:treant', hp: 55, atk: 9, def: 7, mres: 3, agi: 2, xp: 24,
      money: 15,
      pattern: [
        EnemyMove('Ветви', MoveKind.hitAll, mult: 0.7),
        EnemyMove('Корни', MoveKind.stunHit),
        EnemyMove('Сок земли', MoveKind.heal, mult: 0.2),
      ],
      drops: {'treant_bark': 1}, weak: {MagicElement.fire}, resist: {MagicElement.earth, MagicElement.water},
      desc: 'Ожившее дерево. Лечит себя каждый третий ход.'),
  EnemyDef(
      id: 'goblin', name: 'Гоблин', sprite: 'char:goblin', hp: 20, atk: 6, def: 2, mres: 1, agi: 7, xp: 8, money: 9,
      pattern: [EnemyMove('Дубинка', MoveKind.hit), EnemyMove('Камень', MoveKind.hit, mult: 0.8)],
      race: 'goblin', desc: 'Мелкий и злой.'),
  EnemyDef(
      id: 'bandit', name: 'Разбойник', sprite: 'char:bandit', hp: 42, atk: 9, def: 3, mres: 2, agi: 7, xp: 20,
      money: 40,
      pattern: [
        EnemyMove('Удар ножом', MoveKind.hit),
        EnemyMove('Подлый пинок', MoveKind.stunHit, mult: 0.8),
        EnemyMove('Удар ножом', MoveKind.hit),
        EnemyMove('Пьёт зелье', MoveKind.heal, mult: 0.25),
      ],
      drops: {'potion': 1}, desc: 'Грабит путников на дороге в Роа.'),
  EnemyDef(
      id: 'bandit_mage', name: 'Разбойник-маг', sprite: 'char:bandit', hp: 30, atk: 5, def: 2, mres: 6, agi: 6, xp: 24,
      money: 50, intel: 6,
      pattern: [
        EnemyMove('Огненный шар', MoveKind.spell, mult: 1.0, element: MagicElement.fire),
        EnemyMove('Удар посохом', MoveKind.hit),
      ],
      drops: {'mana_water': 1}, desc: 'Недоучка из магической школы.'),
  // --- тренировки и сюжет
  EnemyDef(
      id: 'dummy', name: 'Манекен', sprite: 'mob:dummy', hp: 30, atk: 0, def: 0, mres: 0, agi: 1, xp: 2, money: 0,
      pattern: [EnemyMove('Стоит', MoveKind.guard)], desc: 'Соломенный манекен во дворе.'),
  EnemyDef(
      id: 'straw_dummy', name: 'Соломенное чучело', sprite: 'mob:dummy', hp: 16, atk: 0, def: 3, mres: 0, agi: 1, xp: 6, money: 0,
      pattern: [EnemyMove('Качается', MoveKind.guard)], weak: {MagicElement.fire}, desc: 'Пол набил его соломой и нарисовал усы.'),
  EnemyDef(
      id: 'jump_shroom', name: 'Гриб-прыгун', sprite: 'mob:mushroom', hp: 38, atk: 5, def: 5, mres: 0, agi: 12, xp: 14, money: 0,
      pattern: [EnemyMove('Прыжок на голову', MoveKind.hit, mult: 0.8), EnemyMove('Скачет туда-сюда', MoveKind.guard)],
      weak: {MagicElement.wind}, desc: 'Рокси привезла его в банке. Безобидный, но попробуй попади.'),
  EnemyDef(
      id: 'paul_spar', name: 'Пол (спарринг)', sprite: 'char:father', hp: 60, atk: 7, def: 4, mres: 2, agi: 9, xp: 20,
      money: 0,
      pattern: [
        EnemyMove('Деревянный меч', MoveKind.hit),
        EnemyMove('Подсечка', MoveKind.stunHit, mult: 0.6),
        EnemyMove('Ждёт удара', MoveKind.guard),
        EnemyMove('Серьёзный удар', MoveKind.hit, mult: 1.4),
      ],
      desc: 'Отец бьёт вполсилы. Но и вполсилы больно.'),
  EnemyDef(
      id: 'bully_leader', name: 'Сомаль', sprite: 'char:kid_bully', hp: 18, atk: 4, def: 1, mres: 0, agi: 5, xp: 6,
      money: 0, pattern: [EnemyMove('Кидает грязь', MoveKind.hit), EnemyMove('Толкает', MoveKind.hit, mult: 1.2)],
      desc: 'Деревенский задира. Главный в своей компании.'),
  EnemyDef(
      id: 'bully', name: 'Мальчишка', sprite: 'char:kid_b', hp: 12, atk: 3, def: 0, mres: 0, agi: 4, xp: 4, money: 0,
      pattern: [EnemyMove('Кидает грязь', MoveKind.hit)], desc: 'Делает то же, что Сомаль.'),
  // --- лес: новые жители
  EnemyDef(
      id: 'mushroom', name: 'Ходячий гриб', sprite: 'mob:mushroom', hp: 26, atk: 6, def: 3, mres: 2, agi: 4, xp: 11,
      money: 5,
      pattern: [EnemyMove('Споры', MoveKind.poisonHit, mult: 0.7), EnemyMove('Шляпкой', MoveKind.hit)],
      drops: {'nut': 1}, weak: {MagicElement.fire}, desc: 'Пыхтит ядовитыми спорами через ход.'),
  EnemyDef(
      id: 'snake', name: 'Болотная змея', sprite: 'mob:snake', hp: 20, atk: 8, def: 2, mres: 1, agi: 10, xp: 10, money: 6,
      pattern: [EnemyMove('Шипит', MoveKind.guard), EnemyMove('Ядовитый укус', MoveKind.poisonHit, mult: 1.1)],
      drops: {'antidote': 1}, weak: {MagicElement.earth}, desc: 'Сначала шипит и сворачивается, потом кусает с ядом.'),
  EnemyDef(
      id: 'slime_king', name: 'Король слизней', sprite: 'boss:boss_slime', hp: 160, atk: 11, def: 9, mres: 1, agi: 3,
      xp: 120, money: 150,
      pattern: [
        EnemyMove('Тяжёлый прыжок', MoveKind.hitAll, mult: 0.8),
        EnemyMove('Кислотный плевок', MoveKind.poisonHit, mult: 1.2),
        EnemyMove('Собирает слизь', MoveKind.heal, mult: 0.15),
        EnemyMove('Раздавить', MoveKind.stunHit, mult: 1.4),
      ],
      drops: {'slime_crown': 1, 'slime_gel': 4}, weak: {MagicElement.fire, MagicElement.wind}, resist: {MagicElement.water},
      phase2: [
        EnemyMove('Делится!', MoveKind.heal, mult: 0.1),
        EnemyMove('Кислотный дождь', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Поглотить', MoveKind.poisonHit, mult: 1.5),
      ],
      phase2Text: 'Король слизней раздувается и кипит!',
      desc: 'Огромный слизень в лесном пруду. Мечи вязнут — нужна магия огня и ветра. На половине здоровья вскипает.'),
  // --- шахта
  EnemyDef(
      id: 'bat', name: 'Пещерная мышь', sprite: 'mob:bat', hp: 16, atk: 7, def: 1, mres: 2, agi: 14, xp: 9, money: 3,
      pattern: [EnemyMove('Налёт', MoveKind.hit), EnemyMove('Визг', MoveKind.stunHit, mult: 0.5)],
      drops: {'bat_wing': 1}, weak: {MagicElement.wind}, desc: 'Быстрая. Визгом может оглушить.'),
  EnemyDef(
      id: 'spider', name: 'Шахтный паук', sprite: 'mob:spider', hp: 34, atk: 9, def: 4, mres: 2, agi: 9, xp: 18, money: 8,
      pattern: [
        EnemyMove('Паутина', MoveKind.guard),
        EnemyMove('Жало', MoveKind.poisonHit, mult: 1.2),
        EnemyMove('Жвала', MoveKind.hit),
      ],
      drops: {'spider_silk': 1}, weak: {MagicElement.fire}, desc: 'Оплетает паутиной, потом жалит.'),
  EnemyDef(
      id: 'skeleton', name: 'Скелет шахтёра', sprite: 'char:skeleton', hp: 44, atk: 11, def: 6, mres: 1, agi: 5, xp: 24,
      money: 14,
      pattern: [
        EnemyMove('Ржавая кирка', MoveKind.hit, mult: 1.1),
        EnemyMove('Собирает кости', MoveKind.heal, mult: 0.2),
        EnemyMove('Ржавая кирка', MoveKind.hit, mult: 1.1),
      ],
      drops: {'old_bone': 2}, weak: {MagicElement.earth, MagicElement.heal}, resist: {MagicElement.water},
      desc: 'Шахтёр, так и не вышедший наверх. Чинит себя из костей.'),
  EnemyDef(
      id: 'eye', name: 'Парящий глаз', sprite: 'mob:eye', hp: 30, atk: 4, def: 2, mres: 8, agi: 8, xp: 22, money: 10,
      intel: 7,
      pattern: [
        EnemyMove('Луч', MoveKind.spell, element: MagicElement.fire),
        EnemyMove('Взгляд', MoveKind.stunHit, mult: 0.4),
      ],
      drops: {'eye_lens': 1}, weak: {MagicElement.earth}, desc: 'Магию почти не замечает, а мечом — легко.'),
  EnemyDef(
      id: 'cyclops', name: 'Циклоп — хозяин шахты', sprite: 'boss:boss_cyclops', hp: 260, atk: 15, def: 8, mres: 5, agi: 6,
      xp: 260, money: 400, intel: 5,
      pattern: [
        EnemyMove('Удар дубиной', MoveKind.hit, mult: 1.4),
        EnemyMove('Землетрясение', MoveKind.hitAll, mult: 0.9),
        EnemyMove('Взгляд циклопа', MoveKind.spell, mult: 1.6, element: MagicElement.fire),
        EnemyMove('Рёв', MoveKind.howl),
        EnemyMove('Сокрушить', MoveKind.stunHit, mult: 1.6),
      ],
      drops: {'cyclops_horn': 1, 'cyclops_axe': 1, 'ore_silver': 2}, weak: {MagicElement.water}, resist: {MagicElement.fire},
      phase2: [
        EnemyMove('Бешенство', MoveKind.howl),
        EnemyMove('Обвал', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Луч глаза', MoveKind.spell, mult: 2.0, element: MagicElement.fire),
        EnemyMove('Сокрушить', MoveKind.stunHit, mult: 1.8),
      ],
      phase2Text: 'Глаз циклопа наливается кровью. Он в бешенстве!',
      desc: 'Одноглазый великан в глубине шахты. Ревёт перед самыми сильными ударами. Раненый — опаснее.'),
  // --- глава 5: Демонический континент
  EnemyDef(
      id: 'lizard', name: 'Скальная ящерица', sprite: 'mob:lizard2', hp: 48, atk: 13, def: 7, mres: 3, agi: 9, xp: 30,
      money: 18,
      pattern: [EnemyMove('Укус', MoveKind.hit), EnemyMove('Хвост', MoveKind.hitAll, mult: 0.7), EnemyMove('Греется', MoveKind.guard)],
      drops: {'lizard_scale': 1}, weak: {MagicElement.water},
      desc: 'Греется на камнях через ход — в это время бить её почти бесполезно.'),
  EnemyDef(
      id: 'hyena', name: 'Пустынная гиена', sprite: 'mob:hyena', hp: 36, atk: 12, def: 4, mres: 2, agi: 14, xp: 24,
      money: 10,
      pattern: [EnemyMove('Хохот', MoveKind.howl), EnemyMove('Рвёт', MoveKind.hit, mult: 1.3), EnemyMove('Рвёт', MoveKind.hit, mult: 1.3)],
      drops: {'hyena_fang': 1, 'hyena_pelt': 1}, weak: {MagicElement.fire}, desc: 'Охотится стаей. Хохочет перед атакой.'),
  EnemyDef(
      id: 'trex', name: 'Рогатый ящер', sprite: 'mob:trex', hp: 80, atk: 16, def: 9, mres: 3, agi: 6, xp: 48, money: 25,
      pattern: [
        EnemyMove('Топот', MoveKind.guard),
        EnemyMove('Таран рогом', MoveKind.stunHit, mult: 1.5),
        EnemyMove('Укус', MoveKind.hit, mult: 1.1),
      ],
      drops: {'lizard_scale': 2}, weak: {MagicElement.water, MagicElement.wind}, desc: 'Топчет, потом таранит. Медленный, но крепкий.'),
  EnemyDef(
      id: 'flying_skull', name: 'Летучий череп', sprite: 'mob:skull_blue', hp: 30, atk: 8, def: 3, mres: 9, agi: 12, xp: 26,
      money: 12, intel: 8,
      pattern: [EnemyMove('Синий огонь', MoveKind.spell, element: MagicElement.fire), EnemyMove('Клацает', MoveKind.hit)],
      drops: {'ghost_dust': 1}, weak: {MagicElement.heal, MagicElement.earth}, resist: {MagicElement.fire},
      desc: 'Плюётся синим огнём. Святая магия и камень бьют его лучше всего.'),
  EnemyDef(
      id: 'ruin_ghost', name: 'Дух руин', sprite: 'mob:ghost2', hp: 40, atk: 9, def: 12, mres: 4, agi: 10, xp: 32, money: 14,
      intel: 9,
      pattern: [EnemyMove('Холод могилы', MoveKind.spell, element: MagicElement.water), EnemyMove('Вой', MoveKind.stunHit, mult: 0.6)],
      drops: {'ghost_dust': 1}, weak: {MagicElement.heal, MagicElement.fire}, resist: {MagicElement.water},
      desc: 'Оружие проходит сквозь него — нужна магия.'),
  EnemyDef(
      id: 'larva', name: 'Пещерная личинка', sprite: 'mob:larva', hp: 34, atk: 10, def: 5, mres: 1, agi: 4, xp: 20, money: 6,
      pattern: [EnemyMove('Кислота', MoveKind.poisonHit), EnemyMove('Жуёт', MoveKind.hit, mult: 1.2)],
      drops: {'spider_silk': 1}, weak: {MagicElement.fire}, desc: 'Медленная и ядовитая.'),
  EnemyDef(
      id: 'fire_spirit', name: 'Огненный дух ущелья', sprite: 'boss:boss_flam', hp: 300, atk: 14, def: 8, mres: 10, agi: 10,
      xp: 360, money: 500, intel: 12,
      pattern: [
        EnemyMove('Пламя', MoveKind.spell, mult: 1.4, element: MagicElement.fire),
        EnemyMove('Огненный вихрь', MoveKind.hitAll, mult: 0.9),
        EnemyMove('Раздувает жар', MoveKind.heal, mult: 0.08),
      ],
      phase2: [
        EnemyMove('Пламя', MoveKind.spell, mult: 1.6, element: MagicElement.fire),
        EnemyMove('Взрыв', MoveKind.hitAll, mult: 1.3),
        EnemyMove('Пламя', MoveKind.spell, mult: 1.6, element: MagicElement.fire),
        EnemyMove('Испепелить', MoveKind.stunHit, mult: 1.7),
      ],
      phase2Text: 'Дух вспыхивает белым огнём!',
      drops: {'flame_core': 1, 'crystal_shard': 2}, weak: {MagicElement.water}, resist: {MagicElement.fire, MagicElement.wind},
      desc: 'Живое пламя в ущелье. Вода гасит его, ветер — только раздувает.'),
  EnemyDef(
      id: 'ruin_guardian', name: 'Страж руин', sprite: 'boss:boss_samurai', hp: 380, atk: 18, def: 11, mres: 7, agi: 12,
      xp: 480, money: 700,
      pattern: [
        EnemyMove('Стойка', MoveKind.guard),
        EnemyMove('Разрез', MoveKind.hit, mult: 1.6),
        EnemyMove('Круговой удар', MoveKind.hitAll, mult: 1.0),
      ],
      phase2: [
        EnemyMove('Ярость стража', MoveKind.howl),
        EnemyMove('Тысяча порезов', MoveKind.hitAll, mult: 1.3),
        EnemyMove('Смертельный выпад', MoveKind.stunHit, mult: 2.0),
        EnemyMove('Разрез', MoveKind.hit, mult: 1.8),
      ],
      phase2Text: 'Доспех стража трескается — из щелей бьёт красный свет!',
      drops: {'guardian_steel': 1, 'ore_silver': 2}, weak: {MagicElement.earth}, resist: {MagicElement.wind},
      desc: 'Древний воин, охраняющий руины деревни супердов. Ждёт в стойке, потом бьёт насмерть.'),
  // --- глава 6: пустыня и море
  EnemyDef(
      id: 'monitor', name: 'Песчаный варан', sprite: 'mob:reptile', hp: 70, atk: 16, def: 9, mres: 4, agi: 11, xp: 46,
      money: 22,
      pattern: [EnemyMove('Зарывается', MoveKind.guard), EnemyMove('Ядовитый укус', MoveKind.poisonHit, mult: 1.3),
          EnemyMove('Хлёст хвостом', MoveKind.hit, mult: 1.2)],
      drops: {'lizard_scale': 1}, weak: {MagicElement.water}, desc: 'Прячется в песке, потом кусает с ядом.'),
  EnemyDef(
      id: 'sand_mole', name: 'Песчаный крот', sprite: 'mob:mole2', hp: 55, atk: 14, def: 12, mres: 2, agi: 7, xp: 38,
      money: 16,
      pattern: [EnemyMove('Подкоп', MoveKind.guard), EnemyMove('Выпрыгивает!', MoveKind.stunHit, mult: 1.4)],
      drops: {'ore_copper': 1}, weak: {MagicElement.water, MagicElement.wind}, desc: 'Твёрдый, как камень. Бьёт снизу.'),
  EnemyDef(
      id: 'desert_bandit', name: 'Пустынный разбойник', sprite: 'char:demon_m', hp: 75, atk: 18, def: 7, mres: 5, agi: 12,
      xp: 52, money: 60,
      pattern: [
        EnemyMove('Ятаган', MoveKind.hit, mult: 1.2),
        EnemyMove('Песок в глаза', MoveKind.stunHit, mult: 0.6),
        EnemyMove('Пьёт зелье', MoveKind.heal, mult: 0.2),
      ],
      drops: {'potion': 1}, desc: 'Грабят караваны между Рикарисом и портом.'),
  EnemyDef(
      id: 'sand_giant', name: 'Песчаный исполин', sprite: 'boss:boss_cyclops2', hp: 520, atk: 21, def: 12, mres: 8,
      agi: 7, xp: 650, money: 900,
      pattern: [
        EnemyMove('Удар кулаком', MoveKind.hit, mult: 1.5),
        EnemyMove('Песчаная буря', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Набирает песок', MoveKind.heal, mult: 0.08),
      ],
      phase2: [
        EnemyMove('Землетрясение', MoveKind.hitAll, mult: 1.3),
        EnemyMove('Глаз-луч', MoveKind.spell, mult: 2.2, element: MagicElement.fire),
        EnemyMove('Раздавить', MoveKind.stunHit, mult: 2.0),
      ],
      phase2Text: 'Исполин рассыпается и собирается снова — ещё больше!',
      drops: {'giant_core': 1, 'ore_silver': 3}, weak: {MagicElement.water}, resist: {MagicElement.earth},
      desc: 'Огромный циклоп из песка и камня. Вода размывает его.'),
  EnemyDef(
      id: 'smuggler', name: 'Контрабандист', sprite: 'char:smuggler', hp: 80, atk: 15, def: 8, mres: 5, agi: 14, xp: 55,
      money: 80,
      pattern: [EnemyMove('Нож', MoveKind.hit, mult: 1.1), EnemyMove('Отравленный нож', MoveKind.poisonHit),
          EnemyMove('Дымовая бомба', MoveKind.guard)],
      drops: {'antidote': 1}, desc: 'Ловкие ребята из портовых складов.'),
  EnemyDef(
      id: 'smuggler_boss', name: 'Главарь Гарос', sprite: 'char:smuggler', hp: 200, atk: 18, def: 10, mres: 8, agi: 15,
      xp: 220, money: 400,
      pattern: [
        EnemyMove('Бомба', MoveKind.hitAll, mult: 0.9),
        EnemyMove('Удар в спину', MoveKind.hit, mult: 1.6),
        EnemyMove('Приказ', MoveKind.howl),
      ],
      drops: {'potion': 2, 'ghost_dust': 1}, desc: 'Хозяин всех тайных путей через пролив.'),
  EnemyDef(
      id: 'kraken', name: 'Кракен пролива', sprite: 'boss:boss_squid', hp: 640, atk: 20, def: 10, mres: 10, agi: 10,
      xp: 900, money: 1200, intel: 12,
      pattern: [
        EnemyMove('Щупальце', MoveKind.hit, mult: 1.4),
        EnemyMove('Волна', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Чернила', MoveKind.stunHit, mult: 0.8),
      ],
      phase2: [
        EnemyMove('Водоворот', MoveKind.hitAll, mult: 1.4),
        EnemyMove('Хватка', MoveKind.stunHit, mult: 1.6),
        EnemyMove('Струя', MoveKind.spell, mult: 2.0, element: MagicElement.water),
        EnemyMove('Щупальце', MoveKind.hit, mult: 1.6),
      ],
      phase2Text: 'Кракен обвивает корабль всеми щупальцами! Палуба трещит!',
      drops: {'kraken_ink': 1, 'crystal_shard': 3}, weak: {MagicElement.fire, MagicElement.wind}, resist: {MagicElement.water},
      desc: 'Хозяин пролива между Демоническим континентом и Миллисом. Огонь и ветер — его слабость.'),
  // --- глава 7: Великий лес, Дольдиа, Миллишион
  EnemyDef(
      id: 'forest_bear', name: 'Лесной медведь', sprite: 'mob:bear', hp: 125, atk: 21, def: 9, mres: 4, agi: 8, xp: 72,
      money: 24,
      pattern: [
        EnemyMove('Лапа', MoveKind.hit, mult: 1.3),
        EnemyMove('Рёв', MoveKind.howl),
        EnemyMove('Медвежья хватка', MoveKind.stunHit, mult: 1.1),
      ],
      drops: {'bear_pelt': 1}, weak: {MagicElement.fire}, desc: 'Хозяин Великого леса. Не любит, когда шумят.'),
  EnemyDef(
      id: 'web_spider', name: 'Жёлтый паук', sprite: 'mob:spider2', hp: 72, atk: 17, def: 6, mres: 6, agi: 16, xp: 50,
      money: 16,
      pattern: [
        EnemyMove('Укус', MoveKind.poisonHit),
        EnemyMove('Паутина', MoveKind.stunHit, mult: 0.5),
        EnemyMove('Жвала', MoveKind.hit, mult: 1.2),
      ],
      drops: {'spider_silk': 1}, weak: {MagicElement.fire}, desc: 'Плетёт сети между деревьями. Яд жжёт до вечера.'),
  EnemyDef(
      id: 'thief_racoon', name: 'Енот-воришка', sprite: 'mob:racoon', hp: 62, atk: 15, def: 5, mres: 5, agi: 21, xp: 42,
      money: 70,
      pattern: [
        EnemyMove('Цап!', MoveKind.hit),
        EnemyMove('Шмыг в кусты', MoveKind.guard),
        EnemyMove('Шишкой в лоб', MoveKind.stunHit, mult: 0.7),
      ],
      drops: {'nut': 2}, desc: 'Ворует у путников всё, что блестит. Деньги прячет в дупле.'),
  EnemyDef(
      id: 'river_kappa', name: 'Красный каппа', sprite: 'mob:kappa_red', hp: 92, atk: 16, def: 8, mres: 10, agi: 12,
      intel: 10, xp: 62, money: 22,
      pattern: [
        EnemyMove('Водяной плевок', MoveKind.spell, mult: 1.3, element: MagicElement.water),
        EnemyMove('Удар клювом', MoveKind.hit, mult: 1.1),
        EnemyMove('Прячется в панцирь', MoveKind.guard),
      ],
      drops: {'fish': 1}, weak: {MagicElement.earth}, resist: {MagicElement.water}, desc: 'Речной дух. Земля его сушит.'),
  EnemyDef(
      id: 'frog_king', name: 'Король болотных жаб', sprite: 'boss:boss_frog2', hp: 760, atk: 21, def: 12, mres: 10, agi: 9,
      intel: 12, xp: 1100, money: 1000,
      pattern: [
        EnemyMove('Язык-хлыст', MoveKind.hit, mult: 1.5),
        EnemyMove('Прыжок', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Ядовитая слизь', MoveKind.poisonHit, mult: 1.2),
      ],
      phase2: [
        EnemyMove('Дождь жаб', MoveKind.hitAll, mult: 1.4),
        EnemyMove('Болотный поток', MoveKind.spell, mult: 2.0, element: MagicElement.water),
        EnemyMove('Проглотить', MoveKind.stunHit, mult: 1.8),
      ],
      phase2Text: 'Король жаб раздувается и зовёт весь болотный хор!',
      drops: {'frog_crown': 1, 'crystal_shard': 2}, weak: {MagicElement.fire}, resist: {MagicElement.water},
      desc: 'Сезон дождей — его время. Огонь заставляет его квакать по-другому.'),
  EnemyDef(
      id: 'beast_warrior', name: 'Воин Дольдиа', sprite: 'char:beast_warrior', hp: 110, atk: 17, def: 9, mres: 6, agi: 19,
      xp: 40, money: 0, race: 'beastfolk',
      pattern: [
        EnemyMove('Когти', MoveKind.hit, mult: 1.2),
        EnemyMove('Рык', MoveKind.howl),
        EnemyMove('Подсечка', MoveKind.stunHit, mult: 0.8),
      ],
      desc: 'Воины звериного народа. Сильны, быстры и очень подозрительны.'),
  EnemyDef(
      id: 'slaver', name: 'Работорговец', sprite: 'char:slaver', hp: 98, atk: 18, def: 9, mres: 6, agi: 14, xp: 66,
      money: 75,
      pattern: [
        EnemyMove('Сабля', MoveKind.hit, mult: 1.3),
        EnemyMove('Кнут', MoveKind.stunHit, mult: 0.8),
        EnemyMove('Грязный приём', MoveKind.poisonHit),
      ],
      drops: {'potion': 1}, desc: 'Охотятся на детей звериного народа. Их ненавидит весь лес.'),
  EnemyDef(
      id: 'slaver_mage', name: 'Маг-работорговец', sprite: 'char:mage_enemy', hp: 82, atk: 8, def: 6, mres: 14, agi: 11,
      intel: 16, xp: 78, money: 85,
      pattern: [
        EnemyMove('Огненный шар', MoveKind.spell, mult: 1.5, element: MagicElement.fire),
        EnemyMove('Ледяная стрела', MoveKind.spell, mult: 1.4, element: MagicElement.water),
        EnemyMove('Усыпляющий туман', MoveKind.stunHit, mult: 0.4),
        EnemyMove('Зелье', MoveKind.heal, mult: 0.2),
      ],
      drops: {'mana_water': 1}, desc: 'Наёмный маг. За деньги усыпит хоть Святого Зверя.'),
  EnemyDef(
      id: 'slaver_boss', name: 'Главарь Гальвин', sprite: 'char:slaver_boss', hp: 400, atk: 24, def: 13, mres: 10,
      agi: 16, xp: 950, money: 1500,
      pattern: [
        EnemyMove('Двойной удар', MoveKind.hit, mult: 1.6),
        EnemyMove('Приказ', MoveKind.howl),
        EnemyMove('Сеть', MoveKind.stunHit, mult: 0.9),
        EnemyMove('Взмах', MoveKind.hitAll, mult: 1.0),
      ],
      phase2: [
        EnemyMove('Ярость', MoveKind.hit, mult: 2.1),
        EnemyMove('Дымовая бомба', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Зелье', MoveKind.heal, mult: 0.1),
      ],
      phase2Text: 'Гальвин срывает маску: «Живыми не уйдёте!»',
      drops: {'potion': 2, 'ore_silver': 2}, desc: 'Главарь работорговцев Великого леса. Холодный и расчётливый.'),
  EnemyDef(
      id: 'paul_drunk', name: 'Пол', sprite: 'char:father', hp: 380, atk: 21, def: 12, mres: 8, agi: 22, xp: 300,
      money: 0,
      pattern: [
        EnemyMove('Пьяный замах', MoveKind.hit, mult: 0.9),
        EnemyMove('Стиль Бога Меча', MoveKind.hit, mult: 1.5),
        EnemyMove('Стойка Бога Воды', MoveKind.guard),
        EnemyMove('Северный финт', MoveKind.stunHit, mult: 1.0),
      ],
      phase2: [
        EnemyMove('Удар без злобы', MoveKind.hit, mult: 1.2),
        EnemyMove('Три стиля разом', MoveKind.hitAll, mult: 1.1),
      ],
      phase2Text: 'Пол вдруг трезвеет. В его глазах — не злость, а боль.',
      desc: 'Твой отец. Пьян, зол и сломлен. Даже так — мастер трёх стилей меча.'),
  // --- глава 8: Королевство Драконов и Красная Челюсть
  EnemyDef(
      id: 'red_drake', name: 'Красный дракончик', sprite: 'mob:dragonling', hp: 150, atk: 24, def: 12, mres: 10, agi: 15,
      intel: 14, xp: 110, money: 45,
      pattern: [
        EnemyMove('Огненный выдох', MoveKind.spell, mult: 1.4, element: MagicElement.fire),
        EnemyMove('Укус', MoveKind.hit, mult: 1.3),
        EnemyMove('Взмах крыльев', MoveKind.hitAll, mult: 0.8),
      ],
      drops: {'dragon_scale': 1}, weak: {MagicElement.water}, resist: {MagicElement.fire},
      desc: 'Детёныш красного дракона. Даже маленький — дышит огнём.'),
  EnemyDef(
      id: 'raptor', name: 'Ящер-скороход', sprite: 'mob:trex', hp: 125, atk: 25, def: 10, mres: 6, agi: 23, xp: 100,
      money: 30,
      pattern: [
        EnemyMove('Рывок', MoveKind.hit, mult: 1.4),
        EnemyMove('Удар хвостом', MoveKind.stunHit, mult: 0.9),
        EnemyMove('Рык', MoveKind.howl),
      ],
      drops: {'meat': 1}, weak: {MagicElement.water}, desc: 'Охотится стаями в ущельях. Быстрее лошади.'),
  EnemyDef(
      id: 'crag_owl', name: 'Скальная сова', sprite: 'mob:owl', hp: 95, atk: 19, def: 8, mres: 15, agi: 25, intel: 14,
      xp: 90, money: 25,
      pattern: [
        EnemyMove('Пике', MoveKind.hit, mult: 1.3),
        EnemyMove('Вихрь', MoveKind.spell, mult: 1.3, element: MagicElement.wind),
        EnemyMove('Гипнотический взгляд', MoveKind.stunHit, mult: 0.5),
      ],
      drops: {'bat_wing': 2}, weak: {MagicElement.earth}, desc: 'Видит в темноте и гипнотизирует взглядом.'),
  EnemyDef(
      id: 'jaw_tengu', name: 'Тэнгу Красной Челюсти', sprite: 'boss:boss_tengu', hp: 950, atk: 26, def: 14, mres: 14,
      agi: 20, intel: 18, xp: 1500, money: 1600,
      pattern: [
        EnemyMove('Веер ветра', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Удар посохом', MoveKind.hit, mult: 1.6),
        EnemyMove('Медитация', MoveKind.heal, mult: 0.08),
      ],
      phase2: [
        EnemyMove('Буря горных духов', MoveKind.spell, mult: 2.0, element: MagicElement.wind),
        EnemyMove('Тысяча перьев', MoveKind.hitAll, mult: 1.4),
        EnemyMove('Оглушающий крик', MoveKind.stunHit, mult: 1.2),
      ],
      phase2Text: 'Тэнгу срывает маску: «Ты достоин настоящего боя!»',
      drops: {'tengu_fan': 1, 'crystal_shard': 3}, weak: {MagicElement.fire}, resist: {MagicElement.wind},
      desc: 'Горный дух, страж перевала. Уважает только силу.'),
  EnemyDef(
      id: 'orsted', name: 'Орстед', sprite: 'char:orsted', hp: 99999, atk: 70, def: 99, mres: 99, agi: 99, xp: 0, money: 0,
      pattern: [
        EnemyMove('Удар ладонью', MoveKind.hit, mult: 1.5),
        EnemyMove('Волна маны', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Стиль Бога Драконов', MoveKind.stunHit, mult: 2.0),
      ],
      desc: 'Бог Драконов. Сильнейший в мире. Его проклятие — все боятся и ненавидят его с первого взгляда.'),
  // --- арена
  EnemyDef(
      id: 'arena_champion', name: 'Чемпион Рагнар', sprite: 'char:gladiator', hp: 1100, atk: 27, def: 14, mres: 11, agi: 19,
      xp: 1200, money: 0,
      pattern: [
        EnemyMove('Удар щитом', MoveKind.stunHit, mult: 1.0),
        EnemyMove('Гладиус', MoveKind.hit, mult: 1.6),
        EnemyMove('На публику!', MoveKind.howl),
        EnemyMove('Вихрь клинка', MoveKind.hitAll, mult: 1.1),
      ],
      phase2: [
        EnemyMove('Ярость арены', MoveKind.hit, mult: 2.0),
        EnemyMove('Вихрь клинка', MoveKind.hitAll, mult: 1.4),
        EnemyMove('Второе дыхание', MoveKind.heal, mult: 0.1),
      ],
      phase2Text: 'Толпа ревёт! Рагнар сбрасывает шлем: «Вот это бой!»',
      drops: {'champion_belt': 1}, desc: 'Непобедимый чемпион арен трёх континентов. Был.'),
  // --- глава 9: север
  EnemyDef(
      id: 'snow_wolf_e', name: 'Снежный волк', sprite: 'mob:snow_wolf', hp: 135, atk: 26, def: 11, mres: 8, agi: 23, xp: 110,
      money: 20,
      pattern: [
        EnemyMove('Укус', MoveKind.hit, mult: 1.3),
        EnemyMove('Вой', MoveKind.howl),
        EnemyMove('Рывок из сугроба', MoveKind.stunHit, mult: 0.9),
      ],
      drops: {'meat': 1}, weak: {MagicElement.fire}, desc: 'Белые, как снег. Охотятся стаями в метель.'),
  EnemyDef(
      id: 'wolf_alpha', name: 'Вожак со шрамом', sprite: 'mob:pack_leader', hp: 480, atk: 29, def: 13, mres: 10, agi: 24,
      xp: 650, money: 300,
      pattern: [
        EnemyMove('Клыки', MoveKind.hit, mult: 1.6),
        EnemyMove('Зов стаи', MoveKind.howl),
        EnemyMove('Прыжок на горло', MoveKind.stunHit, mult: 1.3),
      ],
      drops: {'leader_fang': 1}, weak: {MagicElement.fire}, desc: 'Старый вожак. Шрам — от медведя, которого он загрыз.'),
  EnemyDef(
      id: 'ice_wisp', name: 'Ледяной огонёк', sprite: 'mob:ice_wisp', hp: 80, atk: 14, def: 9, mres: 14, agi: 20, intel: 16,
      xp: 115, money: 25,
      pattern: [
        EnemyMove('Ледяная игла', MoveKind.spell, mult: 1.5, element: MagicElement.water),
        EnemyMove('Морозное касание', MoveKind.stunHit, mult: 0.6),
        EnemyMove('Мерцание', MoveKind.guard),
      ],
      drops: {'ghost_dust': 1}, weak: {MagicElement.fire}, resist: {MagicElement.water},
      desc: 'Холодный свет в пещерах. Заманивает путников вглубь.'),
  EnemyDef(
      id: 'frost_slime', name: 'Морозный слизень', sprite: 'mob:frost_slime', hp: 145, atk: 21, def: 13, mres: 12, agi: 8,
      xp: 120, money: 30,
      pattern: [
        EnemyMove('Ледяная слизь', MoveKind.stunHit, mult: 0.8),
        EnemyMove('Шлепок', MoveKind.hit, mult: 1.3),
        EnemyMove('Затвердеть', MoveKind.guard),
      ],
      drops: {'potion': 1}, weak: {MagicElement.fire}, desc: 'Внутри видно замёрзшую рыбу. И чей-то сапог.'),
  EnemyDef(
      id: 'snow_owl_e', name: 'Полярная сова', sprite: 'mob:snow_owl', hp: 115, atk: 22, def: 9, mres: 16, agi: 28, intel: 16,
      xp: 110, money: 20,
      pattern: [
        EnemyMove('Пике', MoveKind.hit, mult: 1.4),
        EnemyMove('Снежный вихрь', MoveKind.spell, mult: 1.3, element: MagicElement.wind),
      ],
      drops: {'bat_wing': 1}, weak: {MagicElement.earth}, desc: 'Бесшумная. Видишь её, только когда уже поздно.'),
  EnemyDef(
      id: 'frost_bear', name: 'Снежный медведь', sprite: 'mob:frost_bear', hp: 260, atk: 31, def: 16, mres: 8, agi: 10,
      xp: 190, money: 40,
      pattern: [
        EnemyMove('Медвежья лапа', MoveKind.hit, mult: 1.5),
        EnemyMove('Рёв', MoveKind.howl),
        EnemyMove('Обхват', MoveKind.stunHit, mult: 1.1),
      ],
      drops: {'bear_pelt': 2}, weak: {MagicElement.fire}, desc: 'Чёрно-белый великан севера. Ленивый, пока не разбудишь.'),
  EnemyDef(
      id: 'snow_bandit', name: 'Снежный разбойник', sprite: 'char:snow_bandit', hp: 135, atk: 25, def: 12, mres: 8, agi: 18,
      xp: 120, money: 90,
      pattern: [
        EnemyMove('Топор', MoveKind.hit, mult: 1.4),
        EnemyMove('Снежок с камнем', MoveKind.stunHit, mult: 0.8),
        EnemyMove('Грязный приём', MoveKind.poisonHit),
      ],
      drops: {'potion': 1}, desc: 'Грабят обозы на перевалах. Зимой злее обычного.'),
  // Раноа: дуэли и опыты (почти все бои — без смерти)
  EnemyDef(
      id: 'linia_e', name: 'Линия', sprite: 'char:linia', hp: 380, atk: 27, def: 12, mres: 10, agi: 30, xp: 300, money: 0,
      pattern: [
        EnemyMove('Кошачий удар', MoveKind.hit, mult: 1.3),
        EnemyMove('Подсечка', MoveKind.stunHit, mult: 0.9),
        EnemyMove('«Ня-ха!»', MoveKind.howl),
      ],
      desc: 'Принцесса Дольдиа. Заносчивая, ловкая и очень громкая.'),
  EnemyDef(
      id: 'pursena_e', name: 'Пурсена', sprite: 'char:pursena', hp: 430, atk: 29, def: 14, mres: 8, agi: 22, xp: 300, money: 0,
      pattern: [
        EnemyMove('Укус', MoveKind.hit, mult: 1.4),
        EnemyMove('Нюх', MoveKind.guard),
        EnemyMove('Рывок', MoveKind.hit, mult: 1.2),
      ],
      desc: 'Вторая принцесса Дольдиа. Ленивая, пока не запахнет мясом.'),
  EnemyDef(
      id: 'cliff_e', name: 'Клифф', sprite: 'char:cliff', hp: 520, atk: 14, def: 12, mres: 22, agi: 18, intel: 28, xp: 420, money: 0,
      pattern: [
        EnemyMove('Огненный шар', MoveKind.spell, mult: 1.5, element: MagicElement.fire),
        EnemyMove('Барьер', MoveKind.guard),
        EnemyMove('Водяное копьё', MoveKind.spell, mult: 1.3, element: MagicElement.water),
        EnemyMove('Исцеление', MoveKind.heal, mult: 0.1),
      ],
      desc: '«Гений Клифф Гримуар». Сам себя так называет.'),
  EnemyDef(
      id: 'student_mage', name: 'Студент-маг', sprite: 'char:clerk', hp: 190, atk: 12, def: 9, mres: 14, agi: 14, intel: 22,
      xp: 120, money: 0, pattern: [
        EnemyMove('Каменная пуля', MoveKind.spell, mult: 1.3, element: MagicElement.earth),
        EnemyMove('Ветряной клинок', MoveKind.spell, mult: 1.2, element: MagicElement.wind),
      ],
      desc: 'Третий курс. Очень хочет попасть в финал.'),
  EnemyDef(
      id: 'student_sword', name: 'Студент-мечник', sprite: 'char:adv_m', hp: 230, atk: 26, def: 13, mres: 8, agi: 18, xp: 120, money: 0,
      pattern: [
        EnemyMove('Выпад', MoveKind.hit, mult: 1.3),
        EnemyMove('Стойка', MoveKind.guard),
      ],
      desc: 'Учится мечу Бога Воды. Пока — в основном защите.'),
  EnemyDef(
      id: 'duel_ace', name: 'Ас дуэльного клуба', sprite: 'char:adv_f', hp: 640, atk: 31, def: 15, mres: 14, agi: 26, xp: 500, money: 0,
      pattern: [
        EnemyMove('Стиль Бога Меча', MoveKind.hit, mult: 1.5),
        EnemyMove('Встречный удар', MoveKind.guard),
        EnemyMove('Двойной выпад', MoveKind.hitAll, mult: 0.9),
      ],
      desc: 'Непобеждённая два года. Носит соломенную шляпу даже зимой.'),
  EnemyDef(
      id: 'duel_luke', name: 'Люк', sprite: 'char:luke', hp: 820, atk: 33, def: 18, mres: 14, agi: 24, xp: 800, money: 0,
      pattern: [
        EnemyMove('Рыцарский удар', MoveKind.hit, mult: 1.5),
        EnemyMove('Щит принцессы', MoveKind.guard),
        EnemyMove('Северный стиль', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Финт', MoveKind.stunHit, mult: 1.0),
      ],
      phase2: [
        EnemyMove('Всерьёз', MoveKind.hit, mult: 1.8),
        EnemyMove('Северный стиль', MoveKind.hitAll, mult: 1.1),
      ],
      phase2Text: 'Люк перестаёт улыбаться. Теперь — всерьёз.',
      desc: 'Рыцарь принцессы Ариэль. Красивый, наглый и очень хорошо фехтует.'),
  // Дом с привидениями
  EnemyDef(
      id: 'living_doll', name: 'Кукла-голем', sprite: 'boss:wood_doll', hp: 360, atk: 34, def: 18, mres: 18, agi: 20, xp: 320,
      money: 60, pattern: [
        EnemyMove('Фарфоровый кулак', MoveKind.hit, mult: 1.3),
        EnemyMove('Скрип суставов', MoveKind.stunHit, mult: 0.8),
      ],
      desc: 'Фарфоровая кукла в человеческий рост. Охраняет подвал. Кого — уже не помнит.'),
  EnemyDef(
      id: 'doll_queen', name: 'Хозяйка кукол', sprite: 'boss:doll_queen', hp: 900, atk: 38, def: 20, mres: 22, agi: 22, intel: 24,
      xp: 1200, money: 400, pattern: [
        EnemyMove('Нити', MoveKind.stunHit, mult: 1.0),
        EnemyMove('Танец кукол', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Подклеить трещины', MoveKind.heal, mult: 0.06),
      ],
      desc: 'Главная кукла мага-кукольника. Движется, как живая. Почти.'),
  // Бегарит и Лабиринт Телепортации
  EnemyDef(
      id: 'sand_scorpion', name: 'Пустынный скорпион', sprite: 'mob:scorpion', hp: 300, atk: 33, def: 18, mres: 12, agi: 20,
      xp: 260, money: 40, pattern: [
        EnemyMove('Жало', MoveKind.poisonHit, mult: 1.2),
        EnemyMove('Клешни', MoveKind.hit, mult: 1.3),
      ],
      drops: {'ghost_dust': 1}, desc: 'Панцирь крепче кольчуги. Жало — хуже сплетни.'),
  EnemyDef(
      id: 'sand_worm', name: 'Песчаный червь', sprite: 'mob:larva', hp: 520, atk: 37, def: 14, mres: 10, agi: 8, xp: 380,
      money: 60, pattern: [
        EnemyMove('Из-под песка', MoveKind.hit, mult: 1.5),
        EnemyMove('Песчаный вихрь', MoveKind.hitAll, mult: 0.9),
      ],
      desc: 'Слышит шаги за сотню шагов. Ест всё, что шагает.'),
  EnemyDef(
      id: 'mummy_e', name: 'Мумия', sprite: 'char:skeleton', hp: 360, atk: 31, def: 15, mres: 16, agi: 10, xp: 300, money: 50,
      weak: {MagicElement.fire}, pattern: [
        EnemyMove('Бинты', MoveKind.stunHit, mult: 0.9),
        EnemyMove('Проклятое касание', MoveKind.hit, mult: 1.3),
      ],
      drops: {'ghost_dust': 1}, desc: 'Охраняла гробницу. Гробница давно пуста, а привычка осталась.'),
  EnemyDef(
      id: 'desert_raider', name: 'Пустынный налётчик', sprite: 'char:smuggler', hp: 330, atk: 34, def: 16, mres: 12, agi: 24,
      xp: 280, money: 140, pattern: [
        EnemyMove('Ятаган', MoveKind.hit, mult: 1.4),
        EnemyMove('Песок в глаза', MoveKind.stunHit, mult: 0.8),
      ],
      desc: 'Грабят караваны и охотников за сокровищами. Особенно — неудачливых.'),
  EnemyDef(
      id: 'lab_armor', name: 'Живые доспехи', sprite: 'char:demon_guard', hp: 430, atk: 35, def: 26, mres: 10, agi: 10, xp: 360,
      money: 70, pattern: [
        EnemyMove('Удар латной перчаткой', MoveKind.hit, mult: 1.4),
        EnemyMove('Сомкнуть щиты', MoveKind.guard),
      ],
      drops: {'ore_iron': 1}, desc: 'Внутри никого. Совсем никого. Но они всё равно идут.'),
  EnemyDef(
      id: 'lab_wraith', name: 'Призрак лабиринта', sprite: 'mob:ghost', hp: 290, atk: 18, def: 10, mres: 26, agi: 28, intel: 30,
      xp: 340, money: 50, pattern: [
        EnemyMove('Холод пустоты', MoveKind.spell, mult: 1.4, element: MagicElement.wind),
        EnemyMove('Вой', MoveKind.stunHit, mult: 0.7),
      ],
      drops: {'ghost_dust': 1}, desc: 'Тот, кто не нашёл выход. Теперь ищет вас.'),
  EnemyDef(
      id: 'lab_mimic', name: 'Мимик', sprite: 'mob:eye', hp: 460, atk: 39, def: 18, mres: 18, agi: 14, xp: 420, money: 260,
      pattern: [
        EnemyMove('Зубастая крышка', MoveKind.hit, mult: 1.6),
        EnemyMove('Притвориться сундуком', MoveKind.guard),
      ],
      drops: {'manatite_shard': 1}, desc: 'Самый честный сундук лабиринта: сразу показывает, что внутри — зубы.'),
  EnemyDef(
      id: 'manatite_slime', name: 'Манатитовый слизень', sprite: 'mob:slime_red', hp: 340, atk: 30, def: 14, mres: 44, agi: 12,
      xp: 330, money: 60, pattern: [
        EnemyMove('Липкий удар', MoveKind.hit, mult: 1.3),
        EnemyMove('Впитать', MoveKind.heal, mult: 0.08),
      ],
      drops: {'manatite_shard': 1}, desc: 'Магия в него — как вода в песок. Бить надо мечом.'),
  EnemyDef(
      id: 'lab_guardian', name: 'Каменный страж', sprite: 'boss:golem_stone', hp: 1300, atk: 38, def: 24, mres: 20, agi: 10,
      xp: 1600, money: 500, pattern: [
        EnemyMove('Каменный кулак', MoveKind.hit, mult: 1.5),
        EnemyMove('Землетрясение', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Окаменеть', MoveKind.guard),
      ],
      phase2: [
        EnemyMove('Обвал', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Каменный кулак', MoveKind.hit, mult: 1.7),
      ],
      phase2Text: 'Страж трескается — из трещин сыплется песок, он бьёт яростнее!',
      drops: {'manatite_shard': 2}, desc: 'Хранит лестницу вниз уже тысячу лет. Ему не скучно.'),
  EnemyDef(
      id: 'manatite_hydra', name: 'Гидра из манатита', sprite: 'boss:boss_hydra', hp: 2400, atk: 40, def: 22, mres: 60, agi: 16,
      intel: 20, xp: 4200, money: 2000,
      pattern: [
        EnemyMove('Укус', MoveKind.hit, mult: 1.5),
        EnemyMove('Девять голов', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Головы отрастают', MoveKind.heal, mult: 0.05),
      ],
      phase2: [
        EnemyMove('Ярость голов', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Укус', MoveKind.hit, mult: 1.7),
        EnemyMove('Головы отрастают', MoveKind.heal, mult: 0.06),
      ],
      phase2Text: 'Отрубленные головы отрастают с хрустом кристалла. Магия стекает по чешуе!',
      drops: {'manatite_shard': 4}, desc: 'Охраняет дно Лабиринта Телепортации. Чешуя из манатита пьёт любую магию.'),
  EnemyDef(
      id: 'assassin_e', name: 'Убийца в маске', sprite: 'char:kidnapper', hp: 320, atk: 30, def: 12, mres: 12, agi: 30, xp: 380,
      money: 120, pattern: [
        EnemyMove('Отравленный нож', MoveKind.poisonHit, mult: 1.1),
        EnemyMove('Удар из тени', MoveKind.hit, mult: 1.5),
        EnemyMove('Дымовая шашка', MoveKind.guard),
      ],
      desc: 'Наёмник из Асуры. Работает молча и за деньги.'),
  EnemyDef(
      id: 'thief_e', name: 'Карманник', sprite: 'char:smuggler', hp: 240, atk: 22, def: 10, mres: 8, agi: 32, xp: 160, money: 80,
      pattern: [
        EnemyMove('Подножка', MoveKind.stunHit, mult: 0.8),
        EnemyMove('Нож', MoveKind.hit, mult: 1.2),
      ],
      desc: 'Шустрый. Очень шустрый. Но против Пурсены нюх не спрячешь.'),
  EnemyDef(
      id: 'exam_golem', name: 'Голем экзаменаторов', sprite: 'boss:golem_rune', hp: 640, atk: 25, def: 18, mres: 14, agi: 8,
      xp: 400, money: 0, pattern: [
        EnemyMove('Тяжёлый удар', MoveKind.hit, mult: 1.4),
        EnemyMove('Укрепиться', MoveKind.guard),
        EnemyMove('Волна', MoveKind.hitAll, mult: 0.9),
      ],
      desc: 'Голем из заговорённого дерева. Проверяет не силу, а точность.'),
  EnemyDef(
      id: 'summon_beast', name: 'Тварь из разрыва', sprite: 'boss:rift_beast', hp: 1000, atk: 29, def: 15, mres: 16, agi: 18,
      intel: 24, xp: 1800, money: 600,
      pattern: [
        EnemyMove('Когти разрыва', MoveKind.hit, mult: 1.4),
        EnemyMove('Искажение', MoveKind.spell, mult: 1.4, element: MagicElement.wind),
        EnemyMove('Вой пустоты', MoveKind.howl),
      ],
      phase2: [
        EnemyMove('Схлопывание', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Когти разрыва', MoveKind.hit, mult: 1.6),
      ],
      phase2Text: 'Круг под тварью трещит — она тянет силы из разрыва!',
      drops: {'crystal_shard': 3}, desc: 'Пришла из ниоткуда, когда круг Нанахоси вспыхнул не тем цветом.'),
  EnemyDef(
      id: 'ice_spirit', name: 'Дух вечной мерзлоты', sprite: 'boss:boss_spirit', hp: 860, atk: 25, def: 14, mres: 15, agi: 16,
      intel: 21, xp: 2100, money: 1800,
      pattern: [
        EnemyMove('Ледяной луч', MoveKind.spell, mult: 1.6, element: MagicElement.water),
        EnemyMove('Вьюга', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Заморозка', MoveKind.stunHit, mult: 1.0),
      ],
      phase2: [
        EnemyMove('Вечная зима', MoveKind.spell, mult: 1.9, element: MagicElement.water),
        EnemyMove('Ледяные копья', MoveKind.hitAll, mult: 1.25),
        EnemyMove('Сердце льда', MoveKind.heal, mult: 0.06),
      ],
      phase2Text: 'Дух раскалывается — и из трещин бьёт синий холод!',
      drops: {'frost_crystal': 1, 'crystal_shard': 3}, weak: {MagicElement.fire}, resist: {MagicElement.water},
      desc: 'Спал под горой тысячу лет. Огонь — единственное, что он помнит со страхом.'),
  // --- розыск (элитные монстры)
  EnemyDef(
      id: 'elite_wolf', name: 'Седой вожак', sprite: 'mob:pack_leader', hp: 300, atk: 16, def: 8, mres: 6, agi: 15, xp: 320,
      money: 0,
      pattern: [
        EnemyMove('Клыки старого волка', MoveKind.hit, mult: 1.5),
        EnemyMove('Вой стаи', MoveKind.howl),
        EnemyMove('Прыжок', MoveKind.stunHit, mult: 1.1),
      ], weak: {MagicElement.fire}, desc: 'Шерсть седая, глаза умные. Стая слушается его без звука.'),
  EnemyDef(
      id: 'elite_slime', name: 'Королевский желатин', sprite: 'boss:boss_slime', hp: 600, atk: 19, def: 12, mres: 8, agi: 7, xp: 600,
      money: 0,
      pattern: [
        EnemyMove('Поглотить', MoveKind.hit, mult: 1.5),
        EnemyMove('Кислота', MoveKind.poisonHit, mult: 1.2),
        EnemyMove('Делиться', MoveKind.heal, mult: 0.08),
      ], weak: {MagicElement.fire}, desc: 'Огромный и прозрачный. Внутри — чьи-то монеты.'),
  EnemyDef(
      id: 'elite_lizard', name: 'Каменный василиск', sprite: 'mob:lizard2', hp: 850, atk: 24, def: 16, mres: 10, agi: 14, xp: 900,
      money: 0,
      pattern: [
        EnemyMove('Каменный взгляд', MoveKind.stunHit, mult: 1.2),
        EnemyMove('Хвост', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Укус', MoveKind.hit, mult: 1.6),
      ], weak: {MagicElement.water}, desc: 'Его взгляд сковывает, как камень.'),
  EnemyDef(
      id: 'elite_bandit', name: 'Пустынный бей', sprite: 'char:demon_m', hp: 1000, atk: 27, def: 15, mres: 10, agi: 20, xp: 1200,
      money: 0,
      pattern: [
        EnemyMove('Ятаган', MoveKind.hit, mult: 1.7),
        EnemyMove('Песок в глаза', MoveKind.stunHit, mult: 0.9),
        EnemyMove('Свист', MoveKind.howl),
      ], desc: 'Главарь всех разбойников пустыни. Цена за голову — как за дом.'),
  EnemyDef(
      id: 'elite_bear', name: 'Медведь-людоед', sprite: 'mob:bear', hp: 1300, atk: 31, def: 17, mres: 9, agi: 12, xp: 1500,
      money: 0,
      pattern: [
        EnemyMove('Удар лапой', MoveKind.hit, mult: 1.8),
        EnemyMove('Ярость', MoveKind.howl),
        EnemyMove('Сокрушение', MoveKind.hitAll, mult: 1.1),
      ], weak: {MagicElement.fire}, desc: 'Огромный, в шрамах от стрел. Деревни Дольдиа его боятся.'),
  EnemyDef(
      id: 'elite_drake', name: 'Огненный дракон-подросток', sprite: 'boss:fire_dragon', hp: 1600, atk: 33, def: 18, mres: 16, agi: 18, xp: 1900,
      money: 0,
      pattern: [
        EnemyMove('Пламя', MoveKind.spell, mult: 1.8, element: MagicElement.fire),
        EnemyMove('Крылья', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Когти', MoveKind.hit, mult: 1.6),
      ], weak: {MagicElement.water}, desc: 'Почти взрослый. Почти.'),
  EnemyDef(
      id: 'elite_slime2', name: 'Ледяной король слизней', sprite: 'boss:boss_slime2', hp: 1900, atk: 34, def: 20, mres: 18, agi: 10, xp: 2400,
      money: 0,
      pattern: [
        EnemyMove('Ледяная волна', MoveKind.hitAll, mult: 1.3),
        EnemyMove('Заморозить', MoveKind.stunHit, mult: 1.2),
        EnemyMove('Регенерация', MoveKind.heal, mult: 0.06),
      ], weak: {MagicElement.fire}, desc: 'Корона изо льда и аппетит на путников.'),
  // --- глава 4
  EnemyDef(
      id: 'kidnapper', name: 'Похититель', sprite: 'char:kidnapper', hp: 50, atk: 10, def: 4, mres: 2, agi: 9, xp: 30,
      money: 30,
      pattern: [
        EnemyMove('Дубинка', MoveKind.hit),
        EnemyMove('Мешок на голову', MoveKind.stunHit, mult: 0.6),
        EnemyMove('Нож', MoveKind.hit, mult: 1.3),
      ],
      drops: {'potion': 1}, desc: 'Наёмник, который решил продать детей всерьёз.'),
  EnemyDef(
      id: 'kidnap_boss', name: 'Главарь похитителей', sprite: 'char:mage_enemy', hp: 90, atk: 9, def: 4, mres: 7, agi: 8,
      xp: 70, money: 120, intel: 8,
      pattern: [
        EnemyMove('Огненная стрела', MoveKind.spell, mult: 1.2, element: MagicElement.fire),
        EnemyMove('Приказ', MoveKind.howl),
        EnemyMove('Каменная пуля', MoveKind.spell, mult: 1.3, element: MagicElement.earth),
        EnemyMove('Пьёт зелье', MoveKind.heal, mult: 0.2),
      ],
      drops: {'mana_water': 2}, desc: 'Беглый маг. Колдует вслух — но быстро.'),
  EnemyDef(
      id: 'eris_spar', name: 'Эрис (спарринг)', sprite: 'char:noble_girl', hp: 70, atk: 9, def: 3, mres: 2, agi: 12,
      xp: 25, money: 0,
      pattern: [
        EnemyMove('Яростный выпад', MoveKind.hit, mult: 1.3),
        EnemyMove('Ещё выпад!', MoveKind.hit, mult: 1.3),
        EnemyMove('Злится', MoveKind.howl),
        EnemyMove('Удар Бога Меча', MoveKind.stunHit, mult: 1.5),
      ],
      desc: 'Атакует без остановки. Защищаться она не умеет — и не хочет.'),
  EnemyDef(
      id: 'ghislaine_spar', name: 'Гислен (урок)', sprite: 'char:ghislaine', hp: 140, atk: 8, def: 8, mres: 4, agi: 18,
      xp: 45, money: 0,
      pattern: [
        EnemyMove('Смотрит', MoveKind.guard),
        EnemyMove('Шлепок ножнами', MoveKind.hit, mult: 1.0),
        EnemyMove('Свет Бога Меча', MoveKind.stunHit, mult: 1.2),
      ],
      desc: 'Мечница королевского ранга. Бьёт ножнами — и всё равно очень больно.'),
  // глава 13: Бог Драконов
  EnemyDef(
      id: 'orsted13', name: 'Орстед', sprite: 'char:orsted', hp: 99999, atk: 64, def: 99, mres: 99, agi: 99, intel: 22,
      xp: 5200, money: 0,
      pattern: [
        EnemyMove('Захват Бога Драконов', MoveKind.stunHit, mult: 1.35),
        EnemyMove('Волна маны', MoveKind.hitAll, mult: 1.05),
        EnemyMove('Нарушение магии', MoveKind.dispel),
        EnemyMove('Удар ладонью', MoveKind.hit, mult: 1.9),
        EnemyMove('Смотрит и ждёт', MoveKind.guard),
        EnemyMove('Ураган Бога Драконов', MoveKind.hitAll, mult: 1.3),
      ],
      desc: 'Бог Драконов. Победить нельзя — можно только выстоять. Его «Нарушение магии» гасит любые усиления.'),
  EnemyDef(
      id: 'apostle_merc', name: 'Наёмник апостола', sprite: 'char:kidnapper', hp: 400, atk: 34, def: 17, mres: 14, agi: 24,
      xp: 420, money: 120, pattern: [
        EnemyMove('Короткий клинок', MoveKind.hit, mult: 1.3),
        EnemyMove('Отравленный нож', MoveKind.poisonHit, mult: 1.0),
        EnemyMove('Прикрыть хозяина', MoveKind.guard),
      ],
      desc: 'Наёмник с пустыми глазами. Говорит, что ему «приснилось хорошее дело».'),
  EnemyDef(
      id: 'apostle_mage', name: 'Апостол Человека-Бога', sprite: 'char:mage_enemy', hp: 620, atk: 26, def: 13, mres: 28, agi: 22,
      intel: 36, xp: 900, money: 400, pattern: [
        EnemyMove('Огненный шар', MoveKind.spell, mult: 1.6, element: MagicElement.fire),
        EnemyMove('«Бог со мной!»', MoveKind.howl),
        EnemyMove('Целебный свет', MoveKind.heal, mult: 0.06),
        EnemyMove('Ледяное копьё', MoveKind.spell, mult: 1.5, element: MagicElement.wind),
      ],
      drops: {'apostle_note': 1},
      desc: 'Торговец, которому снится белое пространство. Он искренне верит, что спасает мир.'),
  EnemyDef(
      id: 'orsted_golem', name: 'Глиняный страж Орстеда', sprite: 'boss:golem_clay', hp: 1900, atk: 46, def: 26, mres: 30,
      agi: 12, xp: 2300, money: 0,
      pattern: [
        EnemyMove('Глиняный кулак', MoveKind.hit, mult: 1.6),
        EnemyMove('Топот', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Затвердеть', MoveKind.guard),
      ],
      phase2: [
        EnemyMove('Обвал', MoveKind.hitAll, mult: 1.3),
        EnemyMove('Глиняный кулак', MoveKind.hit, mult: 1.9),
      ],
      phase2Text: 'Голем трескается — и бьёт ещё сильнее. Орстед: «Доспех держит? Хорошо».',
      desc: 'Орстед слепил его из земли за минуту. Для проверки доспеха — в самый раз.'),
  EnemyDef(
      id: 'asura_assassin', name: 'Убийца из Асуры', sprite: 'char:kidnapper', hp: 420, atk: 38, def: 15, mres: 16, agi: 30,
      xp: 460, money: 150, pattern: [
        EnemyMove('Удар из тени', MoveKind.hit, mult: 1.5),
        EnemyMove('Отравленный нож', MoveKind.poisonHit, mult: 1.1),
        EnemyMove('Дымовая шашка', MoveKind.guard),
      ],
      desc: 'Пришли за Ариэль. Опоздали: письмо Орстеда пришло раньше.'),
  // глава 15: Демонический континент
  EnemyDef(
      id: 'black_knight', name: 'Чёрный рыцарь', sprite: 'char:demon_guard', hp: 560, atk: 62, def: 28, mres: 18, agi: 22,
      xp: 640, money: 180, pattern: [
        EnemyMove('Тяжёлый удар', MoveKind.hit, mult: 1.45),
        EnemyMove('Строй', MoveKind.guard),
        EnemyMove('Сокрушение', MoveKind.stunHit, mult: 1.1),
      ],
      weak: {MagicElement.earth}, desc: 'Гвардия Атофе. Не думает — бьёт. И гордится этим.'),
  EnemyDef(
      id: 'atofe', name: 'Атофе, Бессмертная Королева', sprite: 'char:demon_f', hp: 2400, atk: 68, def: 28, mres: 22, agi: 34,
      xp: 5200, money: 2500, pattern: [
        EnemyMove('Удар с плеча', MoveKind.hit, mult: 1.7),
        EnemyMove('Хохот', MoveKind.howl),
        EnemyMove('Таран', MoveKind.stunHit, mult: 1.3),
        EnemyMove('Вихрь клинка', MoveKind.hitAll, mult: 1.15),
      ],
      revive: true, weak: {MagicElement.earth}, resist: {MagicElement.fire},
      desc: 'Бессмертная Королева Демонов. Убить её нельзя — она встаёт снова. Но если добить её пробитой, '
          'она признает поражение.'),
  EnemyDef(
      id: 'remnant_knight', name: 'Дезертир Дариуса', sprite: 'char:guard', hp: 420, atk: 40, def: 22, mres: 14, agi: 24,
      xp: 420, money: 140, pattern: [
        EnemyMove('Удар', MoveKind.hit, mult: 1.3),
        EnemyMove('Щит', MoveKind.guard),
        EnemyMove('Подлый удар', MoveKind.stunHit, mult: 1.0),
      ],
      desc: 'Рыцари Дариуса, оставшиеся без хозяина. Теперь грабят тех, кого раньше «охраняли».'),
  EnemyDef(
      id: 'examiner', name: 'Экзаменатор', sprite: 'char:gladiator', hp: 900, atk: 40, def: 20, mres: 18, agi: 30,
      xp: 900, money: 0, pattern: [
        EnemyMove('Проверка защиты', MoveKind.hit, mult: 1.5),
        EnemyMove('Стойка', MoveKind.guard),
        EnemyMove('Проверка духа', MoveKind.stunHit, mult: 1.1),
        EnemyMove('Клинок света', MoveKind.hit, mult: 1.8),
      ],
      desc: 'Принимает испытания на ранг меча. Дерётся ровно так, как должен уметь ты.'),
  // глава 16: Бихейрил
  EnemyDef(
      id: 'biheiril_soldier', name: 'Солдат Бихейрила', sprite: 'char:guard', hp: 600, atk: 56, def: 30, mres: 18, agi: 26,
      xp: 760, money: 200, pattern: [
        EnemyMove('Копьё', MoveKind.hit, mult: 1.4),
        EnemyMove('Строй щитов', MoveKind.guard),
        EnemyMove('Натиск', MoveKind.stunHit, mult: 1.1),
      ],
      desc: 'Солдаты королевства Бихейрил. Им сказали, что суперды сожгли город. Они верят.'),
  EnemyDef(
      id: 'biheiril_mage', name: 'Маг Бихейрила', sprite: 'char:mage_enemy', hp: 440, atk: 30, def: 16, mres: 30, agi: 24, intel: 36,
      xp: 700, money: 180, pattern: [
        EnemyMove('Огненный шар', MoveKind.spell, mult: 1.3, element: MagicElement.fire),
        EnemyMove('Ледяное копьё', MoveKind.spell, mult: 1.2, element: MagicElement.water),
      ],
      weak: {MagicElement.earth}, desc: 'Боевые маги Бихейрила. Бьют издалека.'),
  EnemyDef(
      id: 'forest_wolf', name: 'Лесной волк Бихейрила', sprite: 'mob:wolf', hp: 520, atk: 54, def: 22, mres: 14, agi: 40,
      xp: 560, money: 60, drops: {'wolf_pelt': 1}, pattern: [
        EnemyMove('Укус', MoveKind.hit, mult: 1.35),
        EnemyMove('Вой', MoveKind.howl),
      ],
      weak: {MagicElement.fire}, desc: 'Волки лесов Бихейрила. Суперды зовут их братьями — но голодный брат кусается.'),
  EnemyDef(
      id: 'cave_spider', name: 'Пещерный паук', sprite: 'mob:spider2', hp: 500, atk: 52, def: 24, mres: 16, agi: 34,
      xp: 580, money: 80, pattern: [
        EnemyMove('Укус', MoveKind.poisonHit, mult: 1.2),
        EnemyMove('Паутина', MoveKind.stunHit, mult: 0.8),
      ],
      weak: {MagicElement.fire}, desc: 'Живут в темноте рядом с травой сокас. Свет их злит.'),
  EnemyDef(
      id: 'spider_queen', name: 'Королева пещерных пауков', sprite: 'mob:spider', hp: 2400, atk: 64, def: 28, mres: 22, agi: 30,
      xp: 4200, money: 1500, drops: {'spider_silk': 2}, pattern: [
        EnemyMove('Ядовитые жвала', MoveKind.poisonHit, mult: 1.5),
        EnemyMove('Кокон', MoveKind.stunHit, mult: 1.0),
        EnemyMove('Выводок', MoveKind.howl),
        EnemyMove('Паутина по всем', MoveKind.hitAll, mult: 1.0),
      ],
      guardedBy: {'cave_spider'}, weak: {MagicElement.fire},
      desc: 'Хозяйка Пещеры Сокаса. Пока рядом её дети, она прячется за ними. Огонь — лучший друг.'),
  EnemyDef(
      id: 'gal_farion', name: 'Галл Фарион, бывший Бог Меча', sprite: 'boss:boss_samurai', hp: 2200, atk: 62, def: 26, mres: 22, agi: 44,
      xp: 6000, money: 0, pattern: [
        EnemyMove('Клинок света', MoveKind.hit, mult: 1.8),
        EnemyMove('Стойка', MoveKind.guard),
        EnemyMove('Безмолвный удар', MoveKind.stunHit, mult: 1.3),
        EnemyMove('Тысяча порезов', MoveKind.hitAll, mult: 1.1),
      ],
      phase2: [
        EnemyMove('Последний свет', MoveKind.hit, mult: 2.1),
        EnemyMove('Стойка', MoveKind.guard),
        EnemyMove('Клинок света', MoveKind.hit, mult: 1.8),
      ],
      phase2Text: 'Галл Фарион отбрасывает ножны. «Покажи, чему я тебя научил, Эрис».',
      desc: 'Бывший Бог Меча, учитель Эрис. Самый быстрый клинок, который ты видел. Пробой — единственный способ его замедлить.'),
  EnemyDef(
      id: 'ogre_god', name: 'Бог Огров Малта', sprite: 'boss:boss_cyclops2', hp: 6000, atk: 70, def: 40, mres: 20, agi: 18,
      xp: 3000, money: 0, pattern: [
        EnemyMove('Дубина', MoveKind.hit, mult: 1.6),
        EnemyMove('Рёв огров', MoveKind.howl),
        EnemyMove('Землетрясение', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Таран', MoveKind.stunHit, mult: 1.2),
      ],
      desc: 'Вождь народа огров. Его обманули: пообещали землю супердов. Победить его нельзя — только выстоять и поговорить.'),
  EnemyDef(
      id: 'alexander', name: 'Северный бог Кальман III Александр', sprite: 'char:north_guard', hp: 3600, atk: 76, def: 32, mres: 26, agi: 52,
      xp: 9000, money: 4000, drops: {'king_dragon_shard': 1}, pattern: [
        EnemyMove('Удар героя', MoveKind.hit, mult: 1.8),
        EnemyMove('Гравитация', MoveKind.stunHit, mult: 1.2),
        EnemyMove('Стиль Бога Севера', MoveKind.hitAll, mult: 1.15),
        EnemyMove('Стойка', MoveKind.guard),
      ],
      phase2: [
        EnemyMove('Меч Короля Драконов', MoveKind.hitAll, mult: 1.4),
        EnemyMove('Гравитация', MoveKind.stunHit, mult: 1.3),
        EnemyMove('Удар героя', MoveKind.hit, mult: 2.0),
      ],
      phase2Text: 'Александр поднимает Меч Короля Драконов. Воздух тяжелеет — колени сами подгибаются!',
      barrier: true, phase2Weak: {MagicElement.earth}, resist: {MagicElement.wind},
      desc: 'Северный бог, сын Кальмана II. Хочет стать величайшим героем — любой ценой. Его прикрывает аура героя: '
          'снимается комбо близнецов или пробоем.'),
  EnemyDef(
      id: 'geese', name: 'Гиз', sprite: 'char:geese', hp: 1200, atk: 48, def: 18, mres: 18, agi: 70,
      xp: 3000, money: 3000, pattern: [
        EnemyMove('Песок в глаза', MoveKind.stunHit, mult: 0.8),
        EnemyMove('Отравленный нож', MoveKind.poisonHit, mult: 1.2),
        EnemyMove('Дымовая бомба', MoveKind.hitAll, mult: 0.9),
        EnemyMove('Зелье', MoveKind.heal, mult: 0.15),
      ],
      guardedBy: {'geese_merc'}, desc: 'Последний апостол Человека-Бога. Не умеет ни магии, ни меча. Зато умеет всё остальное.'),
  EnemyDef(
      id: 'geese_merc', name: 'Наёмник Гиза', sprite: 'char:smuggler', hp: 560, atk: 58, def: 26, mres: 16, agi: 34,
      xp: 600, money: 200, pattern: [
        EnemyMove('Удар', MoveKind.hit, mult: 1.4),
        EnemyMove('Прикрыть', MoveKind.guard),
      ],
      desc: 'Купленные Гизом бойцы. Пока они стоят, до Гиза не добраться.'),

  EnemyDef(
      id: 'woods_robber', name: 'Лесной разбойник', sprite: 'char:bandit', hp: 380, atk: 38, def: 18, mres: 12, agi: 30,
      xp: 360, money: 120, pattern: [
        EnemyMove('Дубинка', MoveKind.hit, mult: 1.3),
        EnemyMove('Подсечка', MoveKind.stunHit, mult: 0.9),
      ],
      desc: 'Грабят обозы в лесу у Шарии. Смелые, пока не встретят кого-то смелее.'),
  EnemyDef(
      id: 'stone_lizard', name: 'Каменный ящер', sprite: 'mob:lizard2', hp: 520, atk: 52, def: 30, mres: 14, agi: 18,
      xp: 600, money: 120, pattern: [
        EnemyMove('Укус', MoveKind.hit, mult: 1.4),
        EnemyMove('Каменная шкура', MoveKind.guard),
      ],
      weak: {MagicElement.water}, resist: {MagicElement.earth}, desc: 'Шкура как скала. Вода её размягчает.'),
  EnemyDef(
      id: 'stone_drake', name: 'Каменный дрейк', sprite: 'mob:trex', hp: 1000, atk: 58, def: 30, mres: 18, agi: 20,
      xp: 1100, money: 260, pattern: [
        EnemyMove('Рёв', MoveKind.howl),
        EnemyMove('Хвост', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Клыки', MoveKind.hit, mult: 1.6),
      ],
      weak: {MagicElement.water}, resist: {MagicElement.earth, MagicElement.fire},
      desc: 'Вожак каменных ящеров. Нападает на деревни, когда голоден.'),
  EnemyDef(
      id: 'demon_raider', name: 'Демон-налётчик', sprite: 'char:bandit', hp: 460, atk: 50, def: 20, mres: 14, agi: 28,
      xp: 520, money: 160, pattern: [
        EnemyMove('Кривой нож', MoveKind.hit, mult: 1.3),
        EnemyMove('Яд', MoveKind.poisonHit, mult: 1.1),
      ],
      desc: 'Грабят деревни в Каменном лесу. Боятся только зелёных волос.'),

  // легенды и катакомбы
  EnemyDef(
      id: 'legend_stag', name: 'Лесной Владыка', sprite: 'boss:forest_lord', hp: 2100, atk: 52, def: 24, mres: 26, agi: 30, intel: 30,
      xp: 3000, money: 800, drops: {'stag_crown': 1}, pattern: [
        EnemyMove('Удар рогами', MoveKind.hit, mult: 1.6),
        EnemyMove('Корни', MoveKind.stunHit, mult: 1.1),
        EnemyMove('Цветение', MoveKind.heal, mult: 0.07),
        EnemyMove('Шквал листьев', MoveKind.hitAll, mult: 1.0),
      ],
      guardedBy: {'stag_sapling'}, weak: {MagicElement.fire}, resist: {MagicElement.water, MagicElement.earth},
      desc: 'Олень с рогами из живых ветвей. Пока рядом его побеги, почти неуязвим. Боится огня.'),
  EnemyDef(
      id: 'legend_rex', name: 'Каменный Тиран', sprite: 'boss:stone_tyrant', hp: 2800, atk: 80, def: 38, mres: 20, agi: 22,
      xp: 5000, money: 1500, drops: {'tyrant_scale': 1}, pattern: [
        EnemyMove('Каменные челюсти', MoveKind.hit, mult: 1.8),
        EnemyMove('Каменная шкура', MoveKind.guard),
        EnemyMove('Топот', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Рёв', MoveKind.howl),
      ],
      barrier: true, weak: {MagicElement.water}, resist: {MagicElement.earth, MagicElement.fire},
      desc: 'Вожак всех каменных ящеров, древний, как сам лес. Шкура — сплошной камень: её снимает только комбо или пробой. '
          'Вода размягчает.'),
  EnemyDef(
      id: 'legend_deer', name: 'Инеистый олень', sprite: 'boss:frost_lord', hp: 3000, atk: 66, def: 26, mres: 34, agi: 56, intel: 40,
      xp: 5000, money: 1500, drops: {'frost_antler': 1}, pattern: [
        EnemyMove('Ледяные рога', MoveKind.hit, mult: 1.6),
        EnemyMove('Метель', MoveKind.spell, mult: 1.3, element: MagicElement.water),
        EnemyMove('Иней', MoveKind.stunHit, mult: 1.0),
      ],
      phase2: [
        EnemyMove('Вьюга', MoveKind.hitAll, mult: 1.3),
        EnemyMove('Ледяные рога', MoveKind.hit, mult: 1.9),
      ],
      phase2Text: 'Олень встаёт на дыбы — вокруг него закручивается вьюга. Иней тает только от огня!',
      weak: {MagicElement.earth}, resist: {MagicElement.water}, phase2Weak: {MagicElement.fire},
      phase2Resist: {MagicElement.earth, MagicElement.water},
      desc: 'Белый олень лесов Бихейрила. Суперды зовут его духом зимы. Во второй фазе сменяет слабость.'),
  EnemyDef(
      id: 'mirror_self', name: 'Отражение', sprite: 'char:hero', hp: 5200, atk: 86, def: 34, mres: 30, agi: 46, intel: 44,
      xp: 15000, money: 0, pattern: [
        EnemyMove('Твой удар', MoveKind.hit, mult: 1.7),
        EnemyMove('Твоя защита', MoveKind.guard),
        EnemyMove('Твой огонь', MoveKind.spell, mult: 1.4, element: MagicElement.fire),
        EnemyMove('Твой размах', MoveKind.hitAll, mult: 1.15),
      ],
      phase2: [
        EnemyMove('Зеркальный шквал', MoveKind.hitAll, mult: 1.35),
        EnemyMove('Твой удар', MoveKind.hit, mult: 2.0),
        EnemyMove('Осколки', MoveKind.stunHit, mult: 1.2),
      ],
      phase2Text: 'По отражению бегут трещины. Оно перестаёт повторять тебя — и начинает опережать!',
      barrier: true, revive: true, weak: {MagicElement.earth}, phase2Weak: {MagicElement.wind}, phase2Resist: {MagicElement.earth},
      desc: 'Ты сам — из зеркала арены. Закрыт зеркальной гладью (снимается комбо или пробоем), встаёт, если добить не пробитым, '
          'а во второй фазе меняет слабость.'),
  EnemyDef(
      id: 'stag_sapling', name: 'Побег Владыки', sprite: 'mob:mushroom', hp: 260, atk: 24, def: 10, mres: 10, agi: 10,
      xp: 120, money: 0, pattern: [
        EnemyMove('Хлёст', MoveKind.hit, mult: 1.0),
        EnemyMove('Питать', MoveKind.guard),
      ],
      weak: {MagicElement.fire}, desc: 'Пока побег жив, Лесной Владыка почти неуязвим.'),
  EnemyDef(
      id: 'legend_yeti', name: 'Белый Ужас', sprite: 'boss:white_terror', hp: 2800, atk: 54, def: 26, mres: 20, agi: 24,
      xp: 3200, money: 900, drops: {'yeti_pelt': 1}, pattern: [
        EnemyMove('Лапа', MoveKind.hit, mult: 1.7),
        EnemyMove('Рёв метели', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Ледяные когти', MoveKind.stunHit, mult: 1.2),
      ],
      phase2: [
        EnemyMove('Бешенство', MoveKind.howl),
        EnemyMove('Лапа', MoveKind.hit, mult: 2.0),
        EnemyMove('Рёв метели', MoveKind.hitAll, mult: 1.2),
      ],
      phase2Text: 'Белый Ужас покрывается ледяной коркой — огонь теперь только плавит её!',
      weak: {MagicElement.fire}, phase2Weak: {MagicElement.earth}, phase2Resist: {MagicElement.fire, MagicElement.water},
      desc: 'Медведь втрое больше обычного. Боится огня — пока не покроется льдом. Тогда бей камнем.'),
  EnemyDef(
      id: 'legend_worm', name: 'Песчаный Левиафан', sprite: 'boss:sand_worm_king', hp: 2600, atk: 54, def: 30, mres: 18, agi: 18,
      xp: 3400, money: 1200, drops: {'worm_tooth': 1}, pattern: [
        EnemyMove('Из-под песка', MoveKind.hit, mult: 1.7),
        EnemyMove('Песчаная буря', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Зарыться', MoveKind.guard),
      ],
      barrier: true, weak: {MagicElement.water}, resist: {MagicElement.earth, MagicElement.fire},
      desc: 'Червь длиной с караван. Его песчаный панцирь не пробить по одному — только комбо или пробой. Боится воды.'),
  EnemyDef(
      id: 'legend_knight', name: 'Безголовый Рыцарь', sprite: 'boss:headless_knight', hp: 2600, atk: 56, def: 30, mres: 22, agi: 30,
      xp: 3600, money: 1000, drops: {'headless_cloak': 1}, pattern: [
        EnemyMove('Клинок без суда', MoveKind.hit, mult: 1.6),
        EnemyMove('Скачка', MoveKind.hitAll, mult: 1.1),
        EnemyMove('Глухая стойка', MoveKind.guard),
        EnemyMove('Приговор', MoveKind.stunHit, mult: 1.3),
      ],
      weak: {MagicElement.fire, MagicElement.earth}, resist: {MagicElement.water},
      desc: 'Гвардеец, казнённый по приказу Дариуса. Ищет справедливости.'),
  EnemyDef(
      id: 'legend_lich', name: 'Древний лич', sprite: 'boss:lich_king', hp: 2700, atk: 36, def: 24, mres: 30, agi: 30, intel: 30,
      xp: 4400, money: 2000, drops: {'lich_phylactery': 1}, pattern: [
        EnemyMove('Тёмное пламя', MoveKind.spell, mult: 1.5, element: MagicElement.fire),
        EnemyMove('Касание смерти', MoveKind.poisonHit, mult: 1.3),
        EnemyMove('Нарушение магии', MoveKind.dispel),
        EnemyMove('Ледяной вихрь', MoveKind.hitAll, mult: 1.1),
      ],
      guardedBy: {'lich_crystal'}, barrier: true, weak: {MagicElement.fire}, resist: {MagicElement.water, MagicElement.wind},
      desc: 'Маг времён Лапласа. Пока целы кристаллы — почти неуязвим; потом остаётся барьер — его снимает комбо или пробой.'),
  EnemyDef(
      id: 'lich_crystal', name: 'Кристалл жизни', sprite: 'mob:eye', hp: 220, atk: 20, def: 14, mres: 14, agi: 12, intel: 26,
      xp: 150, money: 0, pattern: [
        EnemyMove('Луч', MoveKind.spell, mult: 1.1, element: MagicElement.wind),
        EnemyMove('Гудение', MoveKind.guard),
      ],
      weak: {MagicElement.earth}, desc: 'Хранит жизнь лича. Разбей — и лич станет уязвим.'),
  EnemyDef(
      id: 'crypt_skeleton', name: 'Страж склепа', sprite: 'char:skeleton', hp: 440, atk: 42, def: 24, mres: 12, agi: 18,
      xp: 480, money: 120, pattern: [
        EnemyMove('Ржавый меч', MoveKind.hit, mult: 1.4),
        EnemyMove('Щит из костей', MoveKind.guard),
      ],
      weak: {MagicElement.fire, MagicElement.earth}, desc: 'Охраняет мёртвых уже тысячу лет. Не устаёт.'),
  EnemyDef(
      id: 'crypt_ghost', name: 'Плакальщица', sprite: 'mob:ghost', hp: 360, atk: 28, def: 10, mres: 32, agi: 30, intel: 34,
      xp: 460, money: 100, pattern: [
        EnemyMove('Плач', MoveKind.spell, mult: 1.3, element: MagicElement.water),
        EnemyMove('Холод', MoveKind.stunHit, mult: 0.9),
      ],
      weak: {MagicElement.fire}, resist: {MagicElement.water}, desc: 'Плачет о ком-то, кого уже никто не помнит.'),

  // рассказы: Эрис в Святилище Меча, Пол на поисках Зенит
  EnemyDef(
      id: 'sanctum_disciple', name: 'Ученик Святилища', sprite: 'char:adv_m', hp: 360, atk: 34, def: 16, mres: 10, agi: 26,
      xp: 360, money: 0, pattern: [
        EnemyMove('Деревянный меч', MoveKind.hit, mult: 1.2),
        EnemyMove('Насмешка', MoveKind.howl),
        EnemyMove('Выпад', MoveKind.hit, mult: 1.5),
      ],
      desc: 'Смеются над новенькой. Пока.'),
  EnemyDef(
      id: 'nina', name: 'Нина Фарион', sprite: 'char:adv_f', hp: 1500, atk: 44, def: 20, mres: 14, agi: 38,
      xp: 1600, money: 0, pattern: [
        EnemyMove('Стиль Бога Меча: Свет', MoveKind.hit, mult: 1.6),
        EnemyMove('Стойка', MoveKind.guard),
        EnemyMove('Двойной удар', MoveKind.hit, mult: 1.1),
        EnemyMove('Подсечка', MoveKind.stunHit, mult: 1.0),
      ],
      desc: 'Внучка Бога Меча Галла Фариона. Лучшая ученица Святилища — до Эрис.'),
  EnemyDef(
      id: 'search_bandit', name: 'Мародёр', sprite: 'char:bandit', hp: 320, atk: 30, def: 14, mres: 8, agi: 20,
      xp: 300, money: 90, pattern: [
        EnemyMove('Дубина', MoveKind.hit, mult: 1.3),
        EnemyMove('Грабёж', MoveKind.hit, mult: 1.0),
      ],
      desc: 'Грабят беженцев Фиттоа. Пол не прощает таких.'),

  // глава 14: Асура
  EnemyDef(
      id: 'asura_knight', name: 'Рыцарь Дариуса', sprite: 'char:knight_gold', hp: 480, atk: 42, def: 24, mres: 14, agi: 20,
      xp: 520, money: 160, pattern: [
        EnemyMove('Удар мечом', MoveKind.hit, mult: 1.3),
        EnemyMove('Стена щитов', MoveKind.guard),
        EnemyMove('Натиск', MoveKind.hit, mult: 1.6),
      ],
      desc: 'Рыцари министра Дариуса. Доспехи дорогие, совесть — дешёвая.'),
  EnemyDef(
      id: 'asura_captain', name: 'Капитан Дариуса', sprite: 'char:knight_gold', hp: 720, atk: 46, def: 26, mres: 18, agi: 22,
      xp: 800, money: 300, pattern: [
        EnemyMove('Приказ: в атаку!', MoveKind.howl),
        EnemyMove('Рубящий удар', MoveKind.hit, mult: 1.5),
        EnemyMove('Сокрушение', MoveKind.stunHit, mult: 1.2),
      ],
      desc: 'Командует засадой. Знает, кто платит, — и молчит, пока его не прижмут.'),
  EnemyDef(
      id: 'darius_guard', name: 'Стражник особняка', sprite: 'char:guard', hp: 430, atk: 40, def: 21, mres: 14, agi: 22,
      xp: 470, money: 140, pattern: [
        EnemyMove('Алебарда', MoveKind.hit, mult: 1.35),
        EnemyMove('Тревога!', MoveKind.howl),
        EnemyMove('Подсечка', MoveKind.stunHit, mult: 1.0),
      ],
      desc: 'Охраняет склад министра. Что внутри — не спрашивает.'),
  EnemyDef(
      id: 'darius_mage', name: 'Маг Дариуса', sprite: 'char:mage_enemy', hp: 380, atk: 22, def: 12, mres: 30, agi: 26, intel: 36,
      xp: 520, money: 180, pattern: [
        EnemyMove('Огненное копьё', MoveKind.spell, mult: 1.5, element: MagicElement.fire),
        EnemyMove('Глушение', MoveKind.dispel),
        EnemyMove('Ледяной шип', MoveKind.spell, mult: 1.4, element: MagicElement.water),
      ],
      weak: {MagicElement.earth}, desc: 'Придворный маг на жалованье у министра.'),
  EnemyDef(
      id: 'arumanfi', name: 'Арманфи Светлый', sprite: 'char:knight_gold', hp: 2200, atk: 54, def: 24, mres: 30, agi: 44,
      intel: 38, xp: 2600, money: 0, pattern: [
        EnemyMove('Луч света', MoveKind.spell, mult: 1.5, element: MagicElement.fire),
        EnemyMove('Сияние', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Светлый щит', MoveKind.guard),
        EnemyMove('Росчерк молнии', MoveKind.spell, mult: 1.6, element: MagicElement.wind),
      ],
      barrier: true, resist: {MagicElement.fire, MagicElement.wind}, weak: {MagicElement.earth},
      desc: 'Второй фамильяр Перугиуса, быстрый как свет. Его щит не пробить поодиночке — только вдвоём или сбив стойку.'),
  EnemyDef(
      id: 'auber', name: 'Северный император Обер', sprite: 'char:gladiator', hp: 2600, atk: 60, def: 26, mres: 24, agi: 40,
      xp: 4200, money: 2000, drops: {'north_fang': 1}, pattern: [
        EnemyMove('Удар из-под земли', MoveKind.hit, mult: 1.6),
        EnemyMove('Ядовитый шип', MoveKind.poisonHit, mult: 1.3),
        EnemyMove('Ложный выпад', MoveKind.stunHit, mult: 1.2),
        EnemyMove('Тысяча клинков', MoveKind.hitAll, mult: 1.1),
      ],
      phase2: [
        EnemyMove('Нырок в землю', MoveKind.guard),
        EnemyMove('Удар из-под земли', MoveKind.hit, mult: 1.9),
        EnemyMove('Тысяча клинков', MoveKind.hitAll, mult: 1.25),
      ],
      phase2Text: 'Обер сбрасывает плащ и уходит под землю — видно лишь, как шевелится пол!',
      guardedBy: {'auber_shadow'},
      weak: {MagicElement.fire}, phase2Weak: {MagicElement.earth}, phase2Resist: {MagicElement.fire},
      desc: 'Северный император Обер Корвин, мастер школы Бога Севера. Дерётся грязно: тени-двойники, яд, удары из-под земли. Пока живы тени, его не задеть. '
          'Когда уходит под землю — достанет только камень.'),
  EnemyDef(
      id: 'auber_shadow', name: 'Тень Обера', sprite: 'char:gladiator', hp: 280, atk: 30, def: 10, mres: 10, agi: 40,
      xp: 150, money: 0, pattern: [
        EnemyMove('Удар тени', MoveKind.hit, mult: 1.1),
        EnemyMove('Подножка', MoveKind.stunHit, mult: 0.7),
      ],
      weak: {MagicElement.fire, MagicElement.wind}, desc: 'Двойник Северного императора. Тает от света и ветра.'),
  EnemyDef(
      id: 'reida', name: 'Богиня Воды Рейда', sprite: 'char:old_woman', hp: 99999, atk: 58, def: 99, mres: 99, agi: 60,
      intel: 20, xp: 4800, money: 0, pattern: [
        EnemyMove('Стойка Воды', MoveKind.guard),
        EnemyMove('Поток', MoveKind.hit, mult: 1.6),
        EnemyMove('Отражённый удар', MoveKind.stunHit, mult: 1.25),
        EnemyMove('Течение', MoveKind.hitAll, mult: 1.0),
      ],
      desc: 'Глава стиля Бога Воды. Старая, маленькая и самая опасная в столице. Победить её нельзя — только выстоять.'),

  // Забытая башня магов
  EnemyDef(
      id: 'tower_imp', name: 'Огненный бесёнок', sprite: 'mob:flam', hp: 300, atk: 30, def: 12, mres: 18, agi: 26, intel: 28,
      xp: 330, money: 60,
      pattern: [
        EnemyMove('Искра', MoveKind.spell, mult: 1.4, element: MagicElement.fire),
        EnemyMove('Укус', MoveKind.hit, mult: 1.1),
      ],
      weak: {MagicElement.water}, resist: {MagicElement.fire}, drops: {'crystal_shard': 1},
      desc: 'Сгусток огня, который архимаг забыл погасить.'),
  EnemyDef(
      id: 'tower_undine', name: 'Ундина', sprite: 'mob:ghost2', hp: 340, atk: 24, def: 10, mres: 26, agi: 24, intel: 32,
      xp: 350, money: 60,
      pattern: [
        EnemyMove('Водяной кнут', MoveKind.spell, mult: 1.4, element: MagicElement.water),
        EnemyMove('Освежиться', MoveKind.heal, mult: 0.08),
      ],
      weak: {MagicElement.wind}, resist: {MagicElement.water}, drops: {'mana_water': 1},
      desc: 'Дух воды. Лечится, если её не торопить.'),
  EnemyDef(
      id: 'tower_sylph', name: 'Сильф бури', sprite: 'mob:eye', hp: 280, atk: 28, def: 10, mres: 20, agi: 36, intel: 30,
      xp: 340, money: 60,
      pattern: [
        EnemyMove('Режущий ветер', MoveKind.spell, mult: 1.5, element: MagicElement.wind),
        EnemyMove('Свист', MoveKind.hit, mult: 0.9),
        EnemyMove('Порыв', MoveKind.stunHit, mult: 0.8),
      ],
      weak: {MagicElement.earth}, resist: {MagicElement.wind}, desc: 'Быстрый, как сквозняк. Камень его прижимает.'),
  EnemyDef(
      id: 'tower_statue', name: 'Руническая статуя', sprite: 'mob:skull_blue', hp: 520, atk: 34, def: 24, mres: 12, agi: 10,
      xp: 420, money: 80,
      pattern: [
        EnemyMove('Каменный кулак', MoveKind.hit, mult: 1.5),
        EnemyMove('Руны щита', MoveKind.guard),
      ],
      weak: {MagicElement.water}, resist: {MagicElement.earth}, drops: {'crystal_shard': 1},
      desc: 'Страж-ученик. Вода размывает руны на нём.'),
  EnemyDef(
      id: 'water_guardian', name: 'Водяной страж', sprite: 'boss:boss_slime', hp: 1500, atk: 38, def: 20, mres: 40, agi: 18,
      intel: 34, xp: 1800, money: 600,
      pattern: [
        EnemyMove('Водяное копьё', MoveKind.spell, mult: 1.5, element: MagicElement.water),
        EnemyMove('Волна', MoveKind.hitAll, mult: 1.0),
        EnemyMove('Набрать воды', MoveKind.heal, mult: 0.06),
        EnemyMove('Гладь', MoveKind.guard),
      ],
      phase2: [
        EnemyMove('Водоворот', MoveKind.hitAll, mult: 1.2),
        EnemyMove('Водяное копьё', MoveKind.spell, mult: 1.8, element: MagicElement.water),
      ],
      phase2Text: 'Страж закручивается в водоворот и мутнеет от поднятого ила!',
      weak: {MagicElement.water}, resist: {MagicElement.fire, MagicElement.wind, MagicElement.earth},
      guardedBy: {'water_crystal'},
      phase2Weak: {MagicElement.earth}, phase2Resist: {MagicElement.fire, MagicElement.wind, MagicElement.water},
      desc: 'Его не берёт ни одна стихия. Кроме той, из которой он сделан, — если она сильнее. Пока целы кристаллы, '
          'почти неуязвим. В водовороте мутнеет — тогда вода уже не помогает, а камень вязнет в иле.'),
  EnemyDef(
      id: 'water_crystal', name: 'Кристалл воды', sprite: 'mob:ghost2', hp: 200, atk: 22, def: 12, mres: 12, agi: 8,
      intel: 18, xp: 120, money: 30,
      pattern: [
        EnemyMove('Брызги', MoveKind.spell, mult: 0.9, element: MagicElement.water),
        EnemyMove('Гладь', MoveKind.guard),
      ],
      weak: {MagicElement.earth}, resist: {MagicElement.water},
      desc: 'Питает Водяного стража. Пока кристалл цел, страж почти неуязвим.'),
  EnemyDef(
      id: 'mad_archmage', name: 'Безумный архимаг Кальдер', sprite: 'boss:boss_spirit', hp: 1900, atk: 36, def: 22, mres: 26,
      agi: 28, intel: 27, xp: 3200, money: 1500,
      pattern: [
        EnemyMove('Огненный шторм', MoveKind.spell, mult: 1.5, element: MagicElement.fire),
        EnemyMove('Ледяное копьё', MoveKind.spell, mult: 1.4, element: MagicElement.water),
        EnemyMove('Нарушение магии', MoveKind.dispel),
        EnemyMove('Режущий вихрь', MoveKind.spell, mult: 1.5, element: MagicElement.wind),
        EnemyMove('Безумный смех', MoveKind.howl),
      ],
      phase2: [
        EnemyMove('Стихийная буря', MoveKind.hitAll, mult: 1.15),
        EnemyMove('Огненный шторм', MoveKind.spell, mult: 1.8, element: MagicElement.fire),
        EnemyMove('Глоток маны', MoveKind.heal, mult: 0.05),
        EnemyMove('Нарушение магии', MoveKind.dispel),
      ],
      phase2Text: 'Кальдер хохочет, и стихии сливаются в одну воронку!',
      weak: {MagicElement.earth}, resist: {MagicElement.fire, MagicElement.water, MagicElement.wind},
      barrier: true,
      desc: 'Искал магию сильнее стихий. Нашёл безумие. Землю так и не выучил. Его барьер не пробить по одному — '
          'только вдвоём (комбо близнецов) или сбив стойку.'),
];

final Map<String, EnemyDef> enemyById = {for (final e in enemies) e.id: e};

/// Группа врагов для одного боя.
class EncounterGroup {
  const EncounterGroup(this.id, this.enemies,
      {this.bg = 'forest', this.canFlee = true, this.nonLethal = false, this.boss = false, this.survive = 0, this.scriptedLoss = false, this.music});
  final String id;
  final List<String> enemies;
  final String bg;
  final bool canFlee;

  /// Бой на выживание: продержаться столько раундов — и это победа (0 — обычный бой).
  final int survive;

  /// Бой, который по сюжету не выиграть: через несколько раундов враг заканчивает его сам.
  final bool scriptedLoss;

  /// Своя музыка боя (null — обычная или музыка босса).
  final String? music;

  /// Бой с боссом — своя музыка.
  final bool boss;

  /// Бой «понарошку»: проигрыш ничего не отнимает.
  final bool nonLethal;
}

const List<EncounterGroup> encounterGroups = [
  EncounterGroup('wolves2', ['wolf', 'wolf']),
  EncounterGroup('wolves3', ['wolf', 'wolf', 'wolf']),
  EncounterGroup('wolf1', ['wolf'], bg: 'field'),
  EncounterGroup('rabbits', ['rabbit', 'rabbit']),
  EncounterGroup('boar', ['boar'], bg: 'field'),
  EncounterGroup('boar_wolf', ['boar', 'wolf']),
  EncounterGroup('slimes', ['slime', 'slime']),
  EncounterGroup('treant', ['treant']),
  EncounterGroup('pack_leader', ['wolf', 'pack_leader', 'wolf'], canFlee: false, boss: true),
  EncounterGroup('bandits', ['bandit', 'bandit_mage'], bg: 'road'),
  EncounterGroup('bandit1', ['bandit'], bg: 'road'),
  EncounterGroup('goblins', ['goblin', 'goblin', 'goblin']),
  EncounterGroup('dummy', ['dummy'], bg: 'yard', nonLethal: true),
  EncounterGroup('roxy_straw', ['straw_dummy', 'straw_dummy', 'straw_dummy'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('roxy_shroom', ['jump_shroom'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('paul_spar', ['paul_spar'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('bullies', ['bully', 'bully_leader', 'bully'], bg: 'field', canFlee: false, nonLethal: true),
  // лес
  EncounterGroup('mushrooms', ['mushroom', 'mushroom']),
  EncounterGroup('snake', ['snake', 'snake']),
  EncounterGroup('slime_king', ['slime', 'slime_king', 'slime'], canFlee: false, boss: true),
  // шахта
  EncounterGroup('bats', ['bat', 'bat', 'bat'], bg: 'cave'),
  EncounterGroup('spiders', ['spider', 'bat'], bg: 'cave'),
  EncounterGroup('spider2', ['spider', 'spider'], bg: 'cave'),
  EncounterGroup('skeletons', ['skeleton', 'skeleton'], bg: 'cave'),
  EncounterGroup('eye', ['eye', 'bat'], bg: 'cave'),
  EncounterGroup('mine_goblins', ['goblin', 'goblin', 'goblin', 'goblin'], bg: 'cave'),
  EncounterGroup('cyclops', ['cyclops'], bg: 'cave', canFlee: false, boss: true),
  // глава 4
  EncounterGroup('kidnappers', ['kidnapper', 'kidnap_boss', 'kidnapper'], bg: 'city', canFlee: false, boss: true),
  EncounterGroup('eris_spar', ['eris_spar'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('ghislaine_spar', ['ghislaine_spar'], bg: 'yard', canFlee: false, nonLethal: true),
  // глава 5
  EncounterGroup('lizards', ['lizard', 'lizard'], bg: 'waste'),
  EncounterGroup('hyenas', ['hyena', 'hyena', 'hyena'], bg: 'waste'),
  EncounterGroup('trex', ['trex'], bg: 'waste'),
  EncounterGroup('skulls', ['flying_skull', 'flying_skull'], bg: 'waste'),
  EncounterGroup('ruin_ghosts', ['ruin_ghost', 'flying_skull'], bg: 'ruins'),
  EncounterGroup('ruin_ghosts2', ['ruin_ghost', 'ruin_ghost'], bg: 'ruins'),
  EncounterGroup('larvae', ['larva', 'larva', 'larva'], bg: 'ruins'),
  EncounterGroup('fire_spirit', ['fire_spirit'], bg: 'waste', canFlee: false, boss: true),
  EncounterGroup('ruin_guardian', ['ruin_guardian'], bg: 'ruins', canFlee: false, boss: true),
  // глава 6
  EncounterGroup('monitors', ['monitor', 'monitor'], bg: 'desert'),
  EncounterGroup('moles', ['sand_mole', 'sand_mole', 'sand_mole'], bg: 'desert'),
  EncounterGroup('desert_bandits', ['desert_bandit', 'desert_bandit', 'desert_bandit'], bg: 'desert'),
  EncounterGroup('sand_giant', ['sand_giant'], bg: 'desert', canFlee: false, boss: true),
  EncounterGroup('smugglers', ['smuggler', 'smuggler_boss', 'smuggler'], bg: 'city', canFlee: false, boss: true),
  EncounterGroup('kraken', ['kraken'], bg: 'sea', canFlee: false, boss: true),
  // глава 7
  EncounterGroup('bears', ['forest_bear']),
  EncounterGroup('spiders2', ['web_spider', 'web_spider']),
  EncounterGroup('racoons', ['thief_racoon', 'thief_racoon', 'thief_racoon']),
  EncounterGroup('kappas', ['river_kappa', 'river_kappa']),
  EncounterGroup('forest_mix', ['forest_bear', 'web_spider']),
  EncounterGroup('frog_king', ['frog_king'], canFlee: false, boss: true),
  EncounterGroup('beast_ambush', ['beast_warrior', 'beast_warrior', 'beast_warrior'], canFlee: false, nonLethal: true),
  EncounterGroup('slavers', ['slaver', 'slaver'], bg: 'cave'),
  EncounterGroup('slavers2', ['slaver', 'slaver_mage', 'slaver'], bg: 'cave'),
  EncounterGroup('slaver_boss', ['slaver_boss', 'slaver_mage'], bg: 'cave', canFlee: false, boss: true),
  EncounterGroup('paul_fight', ['paul_drunk'], bg: 'city', canFlee: false, nonLethal: true, boss: true),
  // розыск
  EncounterGroup('elite_wolf', ['elite_wolf', 'wolf', 'wolf'], canFlee: false, boss: true),
  EncounterGroup('elite_slime', ['elite_slime'], bg: 'cave', canFlee: false, boss: true),
  EncounterGroup('elite_lizard', ['elite_lizard'], bg: 'waste', canFlee: false, boss: true),
  EncounterGroup('elite_bandit', ['desert_bandit', 'elite_bandit', 'desert_bandit'], bg: 'desert', canFlee: false, boss: true),
  EncounterGroup('elite_bear', ['elite_bear'], bg: 'forest', canFlee: false, boss: true),
  EncounterGroup('elite_drake', ['elite_drake'], bg: 'canyon', canFlee: false, boss: true),
  EncounterGroup('elite_slime2', ['elite_slime2', 'frost_slime'], bg: 'snow', canFlee: false, boss: true),
  // глава 9
  EncounterGroup('snow_wolves', ['snow_wolf_e', 'snow_wolf_e'], bg: 'snow'),
  EncounterGroup('snow_wolves_den', ['snow_wolf_e', 'wolf_alpha', 'snow_wolf_e'], bg: 'snow', canFlee: false, boss: true),
  EncounterGroup('wisps', ['ice_wisp', 'ice_wisp'], bg: 'ice'),
  EncounterGroup('frost_slimes', ['frost_slime', 'ice_wisp'], bg: 'snow'),
  EncounterGroup('snow_owls', ['snow_owl_e', 'snow_owl_e'], bg: 'snow'),
  EncounterGroup('frost_bears', ['frost_bear'], bg: 'snow'),
  EncounterGroup('snow_bandits', ['snow_bandit', 'snow_bandit'], bg: 'snow'),
  EncounterGroup('ice_spirit', ['ice_spirit'], bg: 'ice', canFlee: false, boss: true),
  EncounterGroup('linia_pursena', ['linia_e', 'pursena_e'], bg: 'yard', canFlee: false, nonLethal: true, boss: true),
  EncounterGroup('cliff_duel', ['cliff_e'], bg: 'yard', canFlee: false, nonLethal: true, boss: true),
  EncounterGroup('duel_r1', ['student_mage', 'student_sword'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('duel_r2', ['student_sword', 'student_mage', 'student_sword'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('duel_r3', ['duel_ace'], bg: 'yard', canFlee: false, nonLethal: true, boss: true),
  EncounterGroup('duel_final', ['duel_luke'], bg: 'yard', canFlee: false, nonLethal: true, boss: true),
  EncounterGroup('assassins', ['assassin_e', 'assassin_e', 'assassin_e'], bg: 'academy', canFlee: false),
  EncounterGroup('house_dolls', ['living_doll', 'doll_queen', 'living_doll'], bg: 'academy', canFlee: false, boss: true),
  EncounterGroup('scorpions', ['sand_scorpion', 'sand_scorpion'], bg: 'desert'),
  EncounterGroup('scorpions3', ['sand_scorpion', 'sand_scorpion', 'sand_scorpion'], bg: 'desert'),
  EncounterGroup('sand_worm', ['sand_worm'], bg: 'desert'),
  EncounterGroup('mummies', ['mummy_e', 'mummy_e'], bg: 'desert'),
  EncounterGroup('raiders', ['desert_raider', 'desert_raider', 'desert_raider'], bg: 'desert'),
  EncounterGroup('lab_armors', ['lab_armor', 'lab_armor'], bg: 'cave'),
  EncounterGroup('lab_wraiths', ['lab_wraith', 'lab_wraith'], bg: 'cave'),
  EncounterGroup('lab_mix', ['lab_armor', 'lab_wraith', 'manatite_slime'], bg: 'cave'),
  EncounterGroup('lab_mimic', ['lab_mimic'], bg: 'cave'),
  EncounterGroup('manatite_slimes', ['manatite_slime', 'manatite_slime'], bg: 'cave'),
  EncounterGroup('lab_guardian', ['lab_guardian'], bg: 'cave', canFlee: false, boss: true),
  EncounterGroup('manatite_hydra', ['manatite_hydra'], bg: 'ice', canFlee: false, boss: true, music: 'lair'),
  EncounterGroup('pickpockets', ['thief_e', 'thief_e'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('exam_golem', ['exam_golem'], bg: 'academy', canFlee: false, nonLethal: true, boss: true),
  EncounterGroup('summon_beast', ['summon_beast'], bg: 'academy', canFlee: false, boss: true),
  // арена (проигрыш ничего не отнимает)
  EncounterGroup('arena_e', ['wolf', 'wolf', 'pack_leader'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_d', ['bandit', 'bandit', 'bandit_mage'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_c', ['skeleton', 'goblin', 'eye'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_b', ['lizard', 'hyena', 'hyena'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_a', ['desert_bandit', 'smuggler', 'desert_bandit'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_s', ['forest_bear', 'slaver', 'slaver_mage'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_ss', ['raptor', 'red_drake', 'crag_owl'], bg: 'yard', canFlee: false, nonLethal: true),
  EncounterGroup('arena_champ', ['arena_champion'], bg: 'yard', canFlee: false, nonLethal: true, boss: true),
  // глава 8
  EncounterGroup('drakes', ['red_drake'], bg: 'canyon'),
  EncounterGroup('drakes2', ['red_drake', 'red_drake'], bg: 'canyon'),
  EncounterGroup('raptors', ['raptor', 'raptor'], bg: 'canyon'),
  EncounterGroup('owls', ['crag_owl', 'crag_owl'], bg: 'canyon'),
  EncounterGroup('jaw_mix', ['raptor', 'crag_owl'], bg: 'canyon'),
  EncounterGroup('jaw_tengu', ['jaw_tengu'], bg: 'canyon', canFlee: false, boss: true),
  EncounterGroup('orsted', ['orsted'], bg: 'canyon', canFlee: false, nonLethal: true, boss: true, scriptedLoss: true, music: 'dragon'),
  // глава 13
  EncounterGroup('orsted13', ['orsted13'], canFlee: false, boss: true, survive: 6, music: 'dragon'),
  EncounterGroup('apostle_den', ['apostle_merc', 'apostle_mage', 'apostle_merc'], bg: 'road', canFlee: false, boss: true),
  EncounterGroup('orsted_golem', ['orsted_golem'], canFlee: false, boss: true, music: 'lair'),
  EncounterGroup('asura_assassins', ['asura_assassin', 'asura_assassin', 'asura_assassin'], bg: 'academy', canFlee: false),
  // глава 15
  EncounterGroup('black_knights', ['black_knight', 'black_knight'], bg: 'waste'),
  EncounterGroup('atofe', ['atofe'], bg: 'manor', canFlee: false, boss: true, music: 'immortal'),
  EncounterGroup('sword_exam', ['examiner'], bg: 'yard', canFlee: false, nonLethal: true, boss: true),
  // глава 16
  EncounterGroup('forest_wolves', ['forest_wolf', 'forest_wolf'], bg: 'forest'),
  EncounterGroup('cave_spiders', ['cave_spider', 'cave_spider'], bg: 'cave'),
  EncounterGroup('spider_queen', ['cave_spider', 'spider_queen', 'cave_spider'], bg: 'cave', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('biheiril_patrol', ['biheiril_soldier', 'biheiril_mage'], bg: 'forest'),
  EncounterGroup('biheiril_army', ['biheiril_soldier', 'biheiril_mage', 'biheiril_soldier'], bg: 'forest', canFlee: false, boss: true,
      music: 'finale'),
  EncounterGroup('biheiril_army_big', ['biheiril_soldier', 'biheiril_mage', 'biheiril_soldier', 'biheiril_mage'], bg: 'forest',
      canFlee: false, boss: true, music: 'finale'),
  EncounterGroup('biheiril_army_trap', ['biheiril_mage', 'biheiril_soldier'], bg: 'forest', canFlee: false, boss: true, music: 'finale'),
  EncounterGroup('gal_farion', ['gal_farion'], bg: 'forest', canFlee: false, boss: true, music: 'finale'),
  EncounterGroup('ogre_god', ['ogre_god'], bg: 'forest', canFlee: false, boss: true, survive: 5, music: 'finale'),
  EncounterGroup('alexander', ['alexander'], bg: 'forest', canFlee: false, boss: true, music: 'finale'),
  EncounterGroup('geese_final', ['geese_merc', 'geese', 'geese_merc'], bg: 'forest', canFlee: false, boss: true, music: 'finale'),
  EncounterGroup('woods_robbers', ['woods_robber', 'woods_robber', 'woods_robber'], bg: 'forest'),
  EncounterGroup('darius_remnants', ['remnant_knight', 'remnant_knight', 'remnant_knight'], bg: 'road'),
  EncounterGroup('stone_lizards', ['stone_lizard', 'stone_lizard'], bg: 'waste'),
  EncounterGroup('stone_raid', ['demon_raider', 'stone_drake', 'demon_raider'], bg: 'waste', canFlee: false, boss: true,
      music: 'boss'),
  EncounterGroup('demon_raiders', ['demon_raider', 'demon_raider'], bg: 'waste'),
  // легенды и катакомбы
  EncounterGroup('legend_stag', ['stag_sapling', 'legend_stag', 'stag_sapling'], bg: 'forest', canFlee: false, boss: true,
      music: 'boss'),
  EncounterGroup('legend_yeti', ['legend_yeti'], bg: 'snow', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('legend_worm', ['legend_worm'], bg: 'desert', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('legend_knight', ['legend_knight'], bg: 'road', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('mirror_self', ['mirror_self'], bg: 'waste', canFlee: false, boss: true, music: 'finale'),
  EncounterGroup('legend_rex', ['legend_rex'], bg: 'waste', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('legend_deer', ['legend_deer'], bg: 'forest', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('legend_lich', ['lich_crystal', 'legend_lich', 'lich_crystal'], bg: 'ruins', canFlee: false, boss: true,
      music: 'dragon'),
  EncounterGroup('crypt_bones', ['crypt_skeleton', 'crypt_skeleton'], bg: 'ruins'),
  EncounterGroup('crypt_spirits', ['crypt_ghost', 'crypt_ghost'], bg: 'ruins'),
  EncounterGroup('crypt_mix', ['crypt_skeleton', 'crypt_ghost', 'crypt_skeleton'], bg: 'ruins'),
  // рассказы
  EncounterGroup('sanctum_disciples', ['sanctum_disciple', 'sanctum_disciple'], bg: 'snow', canFlee: false),
  EncounterGroup('nina_duel', ['nina'], bg: 'snow', canFlee: false, boss: true, music: 'boss'),
  EncounterGroup('search_bandits', ['search_bandit', 'search_bandit', 'search_bandit'], bg: 'road', canFlee: false),
  // глава 14: Асура
  EncounterGroup('knights_trapped', ['asura_knight', 'asura_captain'], canFlee: false, boss: true, music: 'asura_battle'),
  EncounterGroup('knights_open', ['asura_knight', 'asura_captain', 'asura_knight'], canFlee: false, boss: true, music: 'asura_battle'),
  EncounterGroup('manor_guards', ['darius_guard', 'darius_guard'], bg: 'manor'),
  EncounterGroup('manor_mages', ['darius_guard', 'darius_mage'], bg: 'manor'),
  EncounterGroup('manor_alert', ['darius_guard', 'darius_mage', 'darius_guard'], bg: 'manor', canFlee: false),
  EncounterGroup('arumanfi', ['arumanfi'], bg: 'manor', canFlee: false, boss: true, music: 'asura_battle'),
  EncounterGroup('auber', ['auber_shadow', 'auber', 'auber_shadow'], bg: 'city', canFlee: false, boss: true, music: 'asura_battle'),
  EncounterGroup('reida', ['reida'], bg: 'city', canFlee: false, boss: true, survive: 6, music: 'asura_battle'),
  EncounterGroup('reida_short', ['reida'], bg: 'city', canFlee: false, boss: true, survive: 4, music: 'asura_battle'),

  // Забытая башня магов
  EncounterGroup('tower_fire', ['tower_imp', 'tower_imp', 'tower_statue'], bg: 'cave'),
  EncounterGroup('tower_water', ['tower_undine', 'tower_undine', 'tower_imp'], bg: 'cave'),
  EncounterGroup('tower_wind', ['tower_sylph', 'tower_sylph', 'tower_undine'], bg: 'cave'),
  EncounterGroup('tower_mix', ['tower_statue', 'tower_sylph', 'tower_imp'], bg: 'cave'),
  EncounterGroup('water_guardian', ['water_crystal', 'water_guardian', 'water_crystal'], bg: 'cave', canFlee: false, boss: true,
      music: 'lair'),
  EncounterGroup('mad_archmage', ['mad_archmage'], bg: 'cave', canFlee: false, boss: true,
      music: 'dragon'),
];

final Map<String, EncounterGroup> groupById = {for (final g in encounterGroups) g.id: g};
