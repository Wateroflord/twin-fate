/// Питомцы: ходят следом за отрядом и немного помогают.
library;

class PetDef {
  const PetDef(this.id, this.name, this.sprite, this.bonus, this.where);
  final String id;
  final String name;

  /// Спрайт из mobs.png.
  final String sprite;
  final String bonus;
  final String where;
}

const List<PetDef> pets = [
  PetDef('dog', 'Пёс Бим', 'mob:dog', 'При сборе трав и руды находит ещё одну.', 'Буэна: лохматый пёс во дворе Грейратов'),
  PetDef('cat', 'Кошка Мурка', 'mob:cat', 'После побед денег на четверть больше.', 'Роа: рыжая кошка у барда на площади, любит рыбу'),
  PetDef('hyena', 'Гиенёнок Хохотун', 'mob:hyena', 'После побед опыта на 10% больше.', 'Пустыня: у караванщика на стоянке, 3 серебра'),
  PetDef('snow_wolf', 'Волчонок Буран', 'mob:snow_wolf', 'С первого уровня кусает врагов в бою.',
      'Север: отбился от стаи на дороге к Розенбергу'),
  PetDef('kitten', 'Котёнок Призрак', 'mob:cat', 'После побед отряд восстанавливает немного маны.',
      'Раноа: по ночам кто-то вздыхает в общежитии университета'),
];

/// Уровень питомца (1..5): растёт от побед, в которых он участвовал.
int petLevel(Map<String, int> flags, String id) => (1 + (flags['petxp_$id'] ?? 0) ~/ 20).clamp(1, 5);

/// Опыт до следующего уровня.
int petXpInLevel(Map<String, int> flags, String id) => (flags['petxp_$id'] ?? 0) % 20;

/// Сила укуса в бою: с 3-го уровня (волчонок — сразу).
int petBite(String id, int level) => id == 'snow_wolf' || level >= 3 ? 6 + level * 4 : 0;

/// Текст бонуса с учётом уровня.
String petBonusText(String id, int level) => switch (id) {
      'dog' => 'При сборе находит ещё ${level >= 4 ? 2 : 1}.',
      'cat' => 'После побед денег +${25 + (level - 1) * 5}%.',
      'hyena' => 'После побед опыта +${10 + (level - 1) * 3}%.',
      'kitten' => 'После побед мана отряда +${5 + level * 2}%.',
      _ => 'Кусает врагов в конце каждого хода.',
    } +
    (petBite(id, level) > 0 ? ' Кусает в бою (${petBite(id, level)}).' : ' С 3-го уровня будет кусать врагов в бою.');

final Map<String, PetDef> petById = {for (final p in pets) p.id: p};
