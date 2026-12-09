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
];

final Map<String, PetDef> petById = {for (final p in pets) p.id: p};
