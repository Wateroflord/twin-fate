/// Магия: стихии, заклинания, статусы.
library;

enum MagicElement {
  fire('Огонь', 'огня'),
  water('Вода', 'воды'),
  wind('Ветер', 'ветра'),
  earth('Земля', 'земли'),
  heal('Исцеление', 'исцеления');

  const MagicElement(this.title, this.genitive);
  final String title;
  final String genitive;

  static MagicElement? byName(String n) {
    for (final e in values) {
      if (e.name == n) return e;
    }
    return null;
  }
}

enum Status {
  wet('Мокрый'),
  burning('Горит'),
  slowed('Увяз'),
  frozen('Обледенел'),
  blinded('Ослеплён'),
  stunned('Оглушён'),
  defDown('Открылся'),
  atkUp('В ярости'),
  guarded('Под защитой'),
  counter('Стойка Воды'),
  defending('Защита'),
  poisoned('Отравлен'),
  armored('В доспехе'),

  /// Стойка врага сбита: пропускает ход и получает больше урона.
  broken('Пробит'),

  /// Ходит последним в этом раунде.
  delayed('Отброшен'),

  /// Притягивает удары врагов в ближнем бою.
  taunting('Вызов'),

  /// Барьер босса: гасит большую часть урона, снимается комбо или пробоем.
  barrier('Барьер');

  const Status(this.title);
  final String title;
}

enum SpellTarget { enemy, allEnemies, ally, allAllies }

class Spell {
  const Spell({
    required this.id,
    required this.name,
    required this.element,
    required this.rank,
    required this.mp,
    required this.power,
    required this.target,
    required this.desc,
    required this.chant,
    this.applies,
    this.turns = 2,
    this.cures = false,
  });

  final String id;
  final String name;
  final MagicElement element;
  final int rank;
  final int mp;
  final int power;
  final SpellTarget target;
  final String desc;

  /// Слова заклинания (наше собственное, не из книг).
  final String chant;
  final Status? applies;
  final int turns;
  final bool cures;

  bool get heals => element == MagicElement.heal;
  bool get onAllies => target == SpellTarget.ally || target == SpellTarget.allAllies;
}

const List<Spell> spells = [
  // ---- Огонь
  Spell(
    id: 'fireball', name: 'Огненный шар', element: MagicElement.fire, rank: 0, mp: 4, power: 12,
    target: SpellTarget.enemy, applies: Status.burning, turns: 2,
    desc: 'Сгусток пламени. Поджигает цель.',
    chant: 'Пламя, что спит в ладони, проснись и лети!'),
  Spell(
    id: 'flame_wall', name: 'Стена огня', element: MagicElement.fire, rank: 1, mp: 9, power: 12,
    target: SpellTarget.allEnemies, applies: Status.burning, turns: 2,
    desc: 'Огненная стена по всем врагам.',
    chant: 'Встань, огонь, стеной между мной и врагом!'),
  Spell(
    id: 'blaze_lance', name: 'Копьё пламени', element: MagicElement.fire, rank: 2, mp: 14, power: 34,
    target: SpellTarget.enemy, applies: Status.burning, turns: 3,
    desc: 'Раскалённое копьё. Сильный урон одной цели.',
    chant: 'Сожми жар в остриё и пронзи!'),
  Spell(
    id: 'inferno', name: 'Пылающая буря', element: MagicElement.fire, rank: 3, mp: 26, power: 36,
    target: SpellTarget.allEnemies, applies: Status.burning, turns: 3,
    desc: 'Огненный вихрь Святого ранга.',
    chant: 'Небо, стань пламенем, и пусть ничто не уцелеет!'),
  // ---- Вода
  Spell(
    id: 'water_ball', name: 'Водяной шар', element: MagicElement.water, rank: 0, mp: 3, power: 10,
    target: SpellTarget.enemy, applies: Status.wet, turns: 2,
    desc: 'Шар воды. Цель становится мокрой (ветер её заморозит).',
    chant: 'Вода, собери себя в шар и ударь!'),
  Spell(
    id: 'ice_spear', name: 'Ледяное копьё', element: MagicElement.water, rank: 1, mp: 8, power: 20,
    target: SpellTarget.enemy, applies: Status.slowed, turns: 2,
    desc: 'Копьё льда. Сковывает движения.',
    chant: 'Холод, заостри воду в копьё!'),
  Spell(
    id: 'water_wave', name: 'Волна', element: MagicElement.water, rank: 2, mp: 14, power: 18,
    target: SpellTarget.allEnemies, applies: Status.wet, turns: 2,
    desc: 'Волна сбивает всех врагов и делает их мокрыми.',
    chant: 'Река, поднимись и смой всё перед собой!'),
  Spell(
    id: 'cumulonimbus', name: 'Грозовое облако', element: MagicElement.water, rank: 3, mp: 30, power: 34,
    target: SpellTarget.allEnemies, applies: Status.stunned, turns: 1,
    desc: 'Заклинание Святого ранга воды: ливень и молнии над полем боя.',
    chant: 'Облака, сгуститесь, и пусть небо обрушит гнев!'),
  // ---- Ветер
  Spell(
    id: 'wind_blade', name: 'Клинок ветра', element: MagicElement.wind, rank: 0, mp: 3, power: 10,
    target: SpellTarget.enemy,
    desc: 'Режущий порыв. Мокрую цель замораживает.',
    chant: 'Ветер, стань лезвием!'),
  Spell(
    id: 'gust', name: 'Порыв', element: MagicElement.wind, rank: 1, mp: 7, power: 8,
    target: SpellTarget.allEnemies, applies: Status.defDown, turns: 2,
    desc: 'Сбивает всех врагов с ног: их защита падает.',
    chant: 'Сорвись, ветер, и опрокинь их!'),
  Spell(
    id: 'tornado', name: 'Смерч', element: MagicElement.wind, rank: 2, mp: 15, power: 24,
    target: SpellTarget.allEnemies,
    desc: 'Вихрь по всем врагам.',
    chant: 'Закружись, воздух, до самого неба!'),
  // ---- Земля
  Spell(
    id: 'stone_bullet', name: 'Каменная пуля', element: MagicElement.earth, rank: 0, mp: 4, power: 13,
    target: SpellTarget.enemy,
    desc: 'Камень, выпущенный как из пращи.',
    chant: 'Земля, дай мне камень и силу его бросить!'),
  Spell(
    id: 'quagmire', name: 'Трясина', element: MagicElement.earth, rank: 1, mp: 8, power: 4,
    target: SpellTarget.allEnemies, applies: Status.slowed, turns: 3,
    desc: 'Земля под врагами становится болотом: они ходят последними.',
    chant: 'Размякни, земля, и не отпускай!'),
  Spell(
    id: 'stone_cannon', name: 'Каменная пушка', element: MagicElement.earth, rank: 1, mp: 9, power: 26,
    target: SpellTarget.enemy,
    desc: 'Тяжёлый вращающийся снаряд. Сильнее по увязшим.',
    chant: 'Сожмись, камень, закрутись и пробей!'),
  Spell(
    id: 'earth_wall', name: 'Земляная стена', element: MagicElement.earth, rank: 2, mp: 10, power: 0,
    target: SpellTarget.allAllies, applies: Status.guarded, turns: 2,
    desc: 'Стена из земли прикрывает отряд: урон по вам меньше.',
    chant: 'Поднимись, земля, и укрой нас!'),
  // ---- Исцеление
  Spell(
    id: 'heal', name: 'Лечение', element: MagicElement.heal, rank: 0, mp: 4, power: 16,
    target: SpellTarget.ally,
    desc: 'Затягивает раны.',
    chant: 'Пусть сила божья исцелит эти раны.'),
  Spell(
    id: 'detox', name: 'Очищение', element: MagicElement.heal, rank: 0, mp: 3, power: 4,
    target: SpellTarget.ally, cures: true,
    desc: 'Снимает яд, ожоги, оглушение и слепоту.',
    chant: 'Пусть всё дурное покинет это тело.'),
  Spell(
    id: 'group_heal', name: 'Лечение отряда', element: MagicElement.heal, rank: 1, mp: 10, power: 14,
    target: SpellTarget.allAllies,
    desc: 'Лечит весь отряд.',
    chant: 'Свет, коснись каждого, кто рядом со мной.'),
  Spell(
    id: 'greater_heal', name: 'Высшее лечение', element: MagicElement.heal, rank: 2, mp: 14, power: 48,
    target: SpellTarget.ally,
    desc: 'Почти полностью восстанавливает здоровье.',
    chant: 'Великий свет, верни этому телу целостность.'),
];

final Map<String, Spell> spellById = {for (final s in spells) s.id: s};

List<Spell> spellsOf(MagicElement e) => spells.where((s) => s.element == e).toList();
