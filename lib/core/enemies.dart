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
      desc: 'Огромный слизень в лесном пруду. Мечи вязнут — нужна магия огня и ветра.'),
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
      desc: 'Одноглазый великан в глубине шахты. Ревёт перед самыми сильными ударами.'),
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
];

final Map<String, EnemyDef> enemyById = {for (final e in enemies) e.id: e};

/// Группа врагов для одного боя.
class EncounterGroup {
  const EncounterGroup(this.id, this.enemies,
      {this.bg = 'forest', this.canFlee = true, this.nonLethal = false, this.boss = false});
  final String id;
  final List<String> enemies;
  final String bg;
  final bool canFlee;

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
  EncounterGroup('pack_leader', ['wolf', 'pack_leader', 'wolf'], canFlee: false),
  EncounterGroup('bandits', ['bandit', 'bandit_mage'], bg: 'road'),
  EncounterGroup('bandit1', ['bandit'], bg: 'road'),
  EncounterGroup('goblins', ['goblin', 'goblin', 'goblin']),
  EncounterGroup('dummy', ['dummy'], bg: 'yard', nonLethal: true),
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
];

final Map<String, EncounterGroup> groupById = {for (final g in encounterGroups) g.id: g};
