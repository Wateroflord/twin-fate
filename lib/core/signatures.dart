/// Особые умения спутников и комбо близнецов.
/// Умение спутника — раз в несколько раундов, сила растёт с дружбой (уровни 0–3).
/// Комбо близнецов — когда шкала связи заполнена, брат и Рудеус бьют вместе (тратят оба хода).
library;

enum SigKind {
  /// Один мощный удар, сильно сбивает стойку.
  strike,

  /// Серия ударов по одной цели.
  multi,

  /// Удар по всем врагам.
  sweep,

  /// Лечит весь отряд на долю здоровья.
  healAll,

  /// Весь отряд под защитой, сам — вызывает удары на себя.
  guardAll,

  /// Метка: враги открываются, слабости видны, стойка падает.
  mark,

  /// Ливень: магия воды по всем врагам, все мокрые.
  rain,
}

class Signature {
  const Signature(this.name, this.kind, this.desc, {this.mult = 1.0, this.hits = 1, this.cooldown = 4});
  final String name;
  final SigKind kind;
  final String desc;
  final double mult;
  final int hits;
  final int cooldown;
}

/// Умения спутников (по id персонажа). У героя и Рудеуса вместо умения — комбо.
const Map<String, Signature> signatures = {
  'sylphie': Signature('Тёплый ветерок', SigKind.healAll, 'Лечит весь отряд на 15% здоровья.', mult: 0.15),
  'eris': Signature('Клинок Королевы Меча', SigKind.strike, 'Сокрушительный удар: огромный урон и пробой стойки.', mult: 2.4),
  'ruijerd': Signature('Третий глаз', SigKind.mark, 'Все враги открываются, их слабости видны, стойка падает.'),
  'sara': Signature('Град стрел', SigKind.sweep, 'Стрелы по всем врагам, враги отброшены в конец очереди.', mult: 0.95),
  'suzanne': Signature('Щит «Ответной стрелы»', SigKind.guardAll, 'Весь отряд под защитой, удары — на неё.'),
  'fitz': Signature('Беззвучное исцеление', SigKind.healAll, 'Лечит весь отряд на 22% здоровья и снимает яд и ожоги.', mult: 0.22),
  'zanoba': Signature('Бросок Мико', SigKind.strike, 'Нечеловеческая сила: швыряет врага, пробивая защиту.', mult: 2.8),
  'paul': Signature('Танец трёх стилей', SigKind.multi, 'Три удара — Бог Меча, Бог Воды, Бог Севера.', mult: 0.95, hits: 3),
  'roxy': Signature('Ливень', SigKind.rain, 'Вода по всем врагам; все мокрые — дальше лёд и пар.', mult: 14),
  'talhand': Signature('Каменная крепость', SigKind.guardAll, 'Отряд под защитой, удары врагов — на гнома.'),
  'atofe': Signature('Бессмертная ярость', SigKind.strike, 'Атофе бросается вперёд, не думая о защите. Стойка врага — в щепки.',
      mult: 2.6),
  'sandor': Signature('Четыре стиля Севера', SigKind.multi, 'Финт, подсечка, удар из-за спины и честный удар — все четыре по одной цели.',
      mult: 0.75, hits: 4),
  'badigadi': Signature('Шесть рук', SigKind.sweep, 'Бадигади хохочет и бьёт всех врагов шестью кулаками.', mult: 1.15),
};

/// Насколько умение сильнее от дружбы: +15% за уровень.
double signaturePower(int bond) => 1 + 0.15 * bond;

class TwinCombo {
  const TwinCombo(this.id, this.name, this.desc, {this.onAllies = false, this.allEnemies = false});
  final String id;
  final String name;
  final String desc;
  final bool onAllies;
  final bool allEnemies;
}

const List<TwinCombo> twinCombos = [
  TwinCombo('blade_storm', 'Буря клинков', 'Меч брата и ветер Рудеуса — по всем врагам, сильно сбивает стойку.', allEnemies: true),
  TwinCombo('stone_cannon', 'Пушка близнецов', 'Каменная пушка, разогнанная мечом: огромный урон по одному врагу, он отброшен.'),
  TwinCombo('twin_shield', 'Щит близнецов', 'Земляной барьер и лечение: весь отряд +25% здоровья и защита на 2 раунда.',
      onAllies: true),
];

final Map<String, TwinCombo> twinComboById = {for (final c in twinCombos) c.id: c};
