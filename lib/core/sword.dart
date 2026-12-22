/// Три школы меча и их приёмы.
library;

enum SwordSchool {
  swordGod('Бог Меча', 'Стиль Бога Меча', 'Нападение и скорость: бей первым и сильно.'),
  waterGod('Бог Воды', 'Стиль Бога Воды', 'Защита и контратака: прими удар и верни его.'),
  northGod('Бог Севера', 'Стиль Бога Севера', 'Хитрость и неожиданность: финты, грязные приёмы.');

  const SwordSchool(this.title, this.style, this.desc);
  final String title;
  final String style;
  final String desc;

  static SwordSchool? byName(String n) {
    for (final s in values) {
      if (s.name == n) return s;
    }
    return null;
  }
}

enum TechKind {
  /// Удар с множителем урона.
  strike,

  /// Несколько ударов подряд.
  multi,

  /// Удар, который всегда идёт первым в раунде.
  first,

  /// Стойка Бога Воды: следующий удар по тебе отражается.
  counter,

  /// Финт: защита врага падает.
  feint,

  /// Грязный приём: враг слепнет и промахивается.
  blind,

  /// Удар по всем врагам.
  sweep,

  /// «Нарушение магии» (урок Орстеда): снимает с врага усиления и сбивает заклинание или лечение.
  disturb,

  /// «Захват Бога Драконов» (урок Орстеда): бросок — защита врага падает, обычный враг оглушён.
  grab,
}

class Technique {
  const Technique({
    required this.id,
    required this.name,
    required this.school,
    required this.rank,
    required this.kind,
    required this.desc,
    this.mult = 1.0,
    this.hits = 1,
    this.cooldown = 0,
    this.perk,
    this.style,
  });

  final String id;
  final String name;
  final SwordSchool school;
  final int rank;
  final TechKind kind;
  final String desc;
  final double mult;
  final int hits;

  /// Сколько раундов ждать до следующего применения.
  final int cooldown;

  /// Особый приём: известен тому, у кого есть этот «талант» (его дают по сюжету), а не по рангу школы.
  final String? perk;

  /// Подпись стиля для особого приёма (по умолчанию — название школы).
  final String? style;

  String get styleTitle => style ?? school.title;
}

const List<Technique> techniques = [
  // Бог Меча
  Technique(
      id: 'lunge', name: 'Выпад', school: SwordSchool.swordGod, rank: 0, kind: TechKind.first, mult: 1.25,
      desc: 'Быстрый выпад: бьёшь раньше всех.'),
  Technique(
      id: 'double_cut', name: 'Двойной разрез', school: SwordSchool.swordGod, rank: 1, kind: TechKind.multi,
      mult: 0.85, hits: 2, cooldown: 1, desc: 'Два удара подряд.'),
  Technique(
      id: 'light_blade', name: 'Клинок света', school: SwordSchool.swordGod, rank: 2, kind: TechKind.first,
      mult: 2.3, cooldown: 2, desc: 'Удар быстрее взгляда. Огромный урон, идёт первым.'),
  Technique(
      id: 'storm_slash', name: 'Рассекающий вихрь', school: SwordSchool.swordGod, rank: 3, kind: TechKind.sweep,
      mult: 1.6, cooldown: 2, desc: 'Круговой удар по всем врагам.'),
  Technique(
      id: 'silent_light', name: 'Безмолвный клинок света', school: SwordSchool.swordGod, rank: 4, kind: TechKind.first,
      mult: 3.3, cooldown: 3, desc: 'Королевский ранг. Удара никто не видит — видно только, что он уже был.'),
  Technique(
      id: 'thousand_light', name: 'Тысяча огней', school: SwordSchool.swordGod, rank: 5, kind: TechKind.sweep,
      mult: 2.6, cooldown: 3, desc: 'Императорский ранг. Клинок света — в каждого врага сразу.'),
  // Бог Воды
  Technique(
      id: 'flow_stance', name: 'Стойка течения', school: SwordSchool.waterGod, rank: 0, kind: TechKind.counter,
      mult: 1.0, desc: 'Ждёшь удара и отвечаешь. Чем выше ранг, тем меньше урона проходит.'),
  Technique(
      id: 'parry_strike', name: 'Ответный разрез', school: SwordSchool.waterGod, rank: 1, kind: TechKind.strike,
      mult: 1.15, desc: 'Аккуратный удар, после которого ты в защите.'),
  Technique(
      id: 'mirror_flow', name: 'Зеркальная вода', school: SwordSchool.waterGod, rank: 2, kind: TechKind.counter,
      mult: 1.8, cooldown: 1, desc: 'Полностью принимаешь удар и возвращаешь его почти вдвое сильнее.'),
  Technique(
      id: 'river_cut', name: 'Разрез реки', school: SwordSchool.waterGod, rank: 3, kind: TechKind.strike,
      mult: 1.9, cooldown: 1, desc: 'Святой ранг. Удар на выдохе врага: защищаешься и бьёшь одним движением.'),
  Technique(
      id: 'deprive', name: 'Клинок лишения', school: SwordSchool.waterGod, rank: 4, kind: TechKind.counter,
      mult: 2.9, cooldown: 2, desc: 'Тайна Королевского ранга: кто ударит первым, тот проиграет.'),
  // Бог Севера
  Technique(
      id: 'feint', name: 'Финт', school: SwordSchool.northGod, rank: 0, kind: TechKind.feint, mult: 0.8,
      desc: 'Обманный удар: защита врага падает на 2 раунда.'),
  Technique(
      id: 'sand_throw', name: 'Песок в глаза', school: SwordSchool.northGod, rank: 1, kind: TechKind.blind,
      mult: 0.4, cooldown: 2, desc: 'Грязно, но работает: враг промахнётся следующим ударом.'),
  Technique(
      id: 'wild_rush', name: 'Безумный натиск', school: SwordSchool.northGod, rank: 2, kind: TechKind.multi,
      mult: 0.7, hits: 3, cooldown: 2, desc: 'Три непредсказуемых удара.'),
  Technique(
      id: 'four_paws', name: 'Стиль зверя', school: SwordSchool.northGod, rank: 3, kind: TechKind.multi,
      mult: 0.75, hits: 4, cooldown: 2, desc: 'Святой ранг. С четверенек, снизу, сбоку — как угодно, лишь бы попасть.'),
  Technique(
      id: 'hero_blow', name: 'Удар героя', school: SwordSchool.northGod, rank: 4, kind: TechKind.grab,
      mult: 2.6, cooldown: 3, desc: 'Королевский ранг. Так побеждают тех, кого победить нельзя.'),
  // уроки Орстеда (глава 13): не зависят от школы меча
  Technique(
      id: 'o_disturb', name: 'Нарушение магии', school: SwordSchool.northGod, rank: 99, kind: TechKind.disturb,
      mult: 0.6, cooldown: 2, perk: 'o_disturb', style: 'Урок Орстеда',
      desc: 'Сбивает врагу заклинание или лечение и снимает с него усиления.'),
  Technique(
      id: 'o_grab', name: 'Захват Бога Драконов', school: SwordSchool.northGod, rank: 99, kind: TechKind.grab,
      mult: 1.5, cooldown: 3, perk: 'o_grab', style: 'Урок Орстеда',
      desc: 'Бросок: защита врага падает, обычного врага ещё и оглушает.'),
];

final Map<String, Technique> techniqueById = {for (final t in techniques) t.id: t};
