/// Магия: стихии, заклинания, статусы.
library;

enum MagicElement {
  fire('Огонь', 'огня', '🔥'),
  water('Вода', 'воды', '💧'),
  wind('Ветер', 'ветра', '🌀'),
  earth('Земля', 'земли', '⛰'),
  heal('Исцеление', 'исцеления', '✚');

  const MagicElement(this.title, this.genitive, this.icon);
  final String title;
  final String genitive;
  final String icon;

  static MagicElement? byName(String n) {
    for (final e in values) {
      if (e.name == n) return e;
    }
    return null;
  }
}

enum Status {
  wet('Мокрый', '💧'),
  burning('Горит', '🔥'),
  slowed('Увяз', '🐌'),
  frozen('Обледенел', '❄'),
  blinded('Ослеплён', '🙈'),
  stunned('Оглушён', '💫'),
  defDown('Открылся', '⬇'),
  atkUp('В ярости', '⚔'),
  guarded('Под защитой', '🛡'),
  counter('Стойка Воды', '🌊'),
  defending('Защита', '🛡'),
  poisoned('Отравлен', '☠'),
  armored('В доспехе', '🤖'),

  /// Стойка врага сбита: пропускает ход и получает больше урона.
  broken('Пробит', '💥'),

  /// Ходит последним в этом раунде.
  delayed('Отброшен', '⏳'),

  /// Притягивает удары врагов в ближнем бою.
  taunting('Вызов', '📣'),

  /// Барьер босса: гасит большую часть урона, снимается комбо или пробоем.
  barrier('Барьер', '🔮');

  const Status(this.title, this.icon);
  final String title;

  /// Значок для карточек боя.
  final String icon;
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
  Spell(
    id: 'crimson_sun', name: 'Багровое солнце', element: MagicElement.fire, rank: 4, mp: 40, power: 78,
    target: SpellTarget.enemy, applies: Status.burning, turns: 3,
    desc: 'Маленькое солнце в ладони. Огромный урон одной цели, Королевский ранг.',
    chant: 'Солнце, сойди с неба на один удар сердца!'),
  Spell(
    id: 'white_flame', name: 'Белое пламя', element: MagicElement.fire, rank: 5, mp: 58, power: 84,
    target: SpellTarget.allEnemies, applies: Status.burning, turns: 3,
    desc: 'Пламя без дыма и цвета. Императорский ранг: горит всё, даже камень.',
    chant: 'Пусть останется только свет, и ничего, кроме света!'),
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
  Spell(
    id: 'lightning', name: 'Молния', element: MagicElement.water, rank: 4, mp: 42, power: 88,
    target: SpellTarget.enemy, applies: Status.stunned, turns: 1,
    desc: 'Всё грозовое облако — в одной молнии. Королевский ранг, гордость Рокси.',
    chant: 'Буря, собери весь гнев в одну нить!'),
  Spell(
    id: 'absolute_zero', name: 'Абсолютный ноль', element: MagicElement.water, rank: 5, mp: 60, power: 72,
    target: SpellTarget.allEnemies, applies: Status.frozen, turns: 1,
    desc: 'Мир замирает. Императорский ранг: все враги покрываются льдом и пропускают ход.',
    chant: 'Да остановится всё, что движется.'),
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
  Spell(
    id: 'sky_rend', name: 'Разрыв небес', element: MagicElement.wind, rank: 3, mp: 25, power: 46,
    target: SpellTarget.enemy, applies: Status.defDown, turns: 2,
    desc: 'Лезвие ветра длиной в улицу. Святой ранг, защита врага падает.',
    chant: 'Небо, раскройся под моей рукой!'),
  Spell(
    id: 'vacuum_blade', name: 'Вакуумный клинок', element: MagicElement.wind, rank: 4, mp: 38, power: 64,
    target: SpellTarget.allEnemies,
    desc: 'Воздух исчезает — и возвращается ударом. Королевский ранг, бьёт всех.',
    chant: 'Исчезни, воздух, и вернись лезвием!'),
  Spell(
    id: 'heaven_storm', name: 'Гнев небес', element: MagicElement.wind, rank: 5, mp: 56, power: 82,
    target: SpellTarget.allEnemies, applies: Status.defDown, turns: 2,
    desc: 'Буря, которую видно из соседней страны. Императорский ранг.',
    chant: 'Все ветра мира — ко мне!'),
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
  Spell(
    id: 'stone_hail', name: 'Каменный град', element: MagicElement.earth, rank: 3, mp: 27, power: 38,
    target: SpellTarget.allEnemies, applies: Status.slowed, turns: 2,
    desc: 'Святой ранг: сотни камней падают на поле боя и придавливают врагов.',
    chant: 'Горы, осыпьтесь на моих врагов!'),
  Spell(
    id: 'cannon_limit', name: 'Каменная пушка: предел', element: MagicElement.earth, rank: 4, mp: 40, power: 86,
    target: SpellTarget.enemy,
    desc: 'Коронный выстрел Рудеуса, доведённый до предела. Королевский ранг.',
    chant: 'Крепче. Быстрее. Ещё быстрее!'),
  Spell(
    id: 'mountain_fall', name: 'Падение горы', element: MagicElement.earth, rank: 5, mp: 58, power: 80,
    target: SpellTarget.allEnemies, applies: Status.slowed, turns: 2,
    desc: 'Императорский ранг: небо темнеет, потому что это уже не небо.',
    chant: 'Гора, вспомни, что ты умеешь падать!'),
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
  Spell(
    id: 'saint_heal', name: 'Святое исцеление', element: MagicElement.heal, rank: 3, mp: 28, power: 46,
    target: SpellTarget.allAllies,
    desc: 'Святой ранг: сильно лечит весь отряд.',
    chant: 'Пусть ни одна рана не переживёт этот свет.'),
  Spell(
    id: 'king_heal', name: 'Королевское исцеление', element: MagicElement.heal, rank: 4, mp: 34, power: 150,
    target: SpellTarget.ally,
    desc: 'Королевский ранг: возвращает почти любого с самого края.',
    chant: 'Ещё не время. Вернись.'),
  Spell(
    id: 'dawn', name: 'Рассвет', element: MagicElement.heal, rank: 5, mp: 60, power: 110,
    target: SpellTarget.allAllies,
    desc: 'Императорский ранг: весь отряд встаёт так, будто боя и не было.',
    chant: 'Ночь закончилась. Поднимайтесь.'),
];

final Map<String, Spell> spellById = {for (final s in spells) s.id: s};

List<Spell> spellsOf(MagicElement e) => spells.where((s) => s.element == e).toList();
