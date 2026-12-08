/// Таланты: за каждый уровень — очко таланта. Три ветки по пять ступеней.
/// Эффекты простые и предсказуемые (без случайностей), их проверяют лист персонажа и бой.
library;

enum PerkBranch {
  mage('Маг', 'Мана и заклинания'),
  sword('Мечник', 'Клинок и стойка'),
  adventurer('Авантюрист', 'Здоровье, травы, торговля');

  const PerkBranch(this.title, this.hint);
  final String title;
  final String hint;
}

class PerkDef {
  const PerkDef(this.id, this.branch, this.tier, this.name, this.desc, {this.minLevel = 1});
  final String id;
  final PerkBranch branch;

  /// Ступень 1..5: чтобы взять ступень N, нужна ступень N-1 той же ветки.
  final int tier;
  final String name;
  final String desc;
  final int minLevel;
}

const List<PerkDef> perks = [
  PerkDef('mana_well', PerkBranch.mage, 1, 'Глубокий источник', 'Максимум маны +15%.'),
  PerkDef('focus', PerkBranch.mage, 2, 'Сосредоточенность', 'Сила магии +3.'),
  PerkDef('thrift', PerkBranch.mage, 3, 'Экономия', 'Заклинания стоят на 1 ману меньше (минимум 1).', minLevel: 4),
  PerkDef('silent_mind', PerkBranch.mage, 4, 'Тихий разум', 'Каст без слов учится вдвое быстрее.', minLevel: 6),
  PerkDef('mana_flow', PerkBranch.mage, 5, 'Ток маны', 'В бою: +2 маны в конце каждого раунда.', minLevel: 8),
  PerkDef('grip', PerkBranch.sword, 1, 'Крепкая хватка', 'Атака +2.'),
  PerkDef('stance', PerkBranch.sword, 2, 'Устойчивая стойка', 'Защита +2.'),
  PerkDef('riposte', PerkBranch.sword, 3, 'Ответный удар', 'Контратаки (Стиль Воды) сильнее на 30%.', minLevel: 4),
  PerkDef('executioner', PerkBranch.sword, 4, 'Добивание', '+30% урона оружием по врагу, у которого меньше трети здоровья.',
      minLevel: 6),
  PerkDef('battle_aura', PerkBranch.sword, 5, 'Боевая аура', 'Аура мечника гасит ещё 10% урона.', minLevel: 8),
  PerkDef('tough', PerkBranch.adventurer, 1, 'Крепкое здоровье', 'Максимум здоровья +15%.'),
  PerkDef('herbalist', PerkBranch.adventurer, 2, 'Травник', 'Лечебные предметы лечат на 50% сильнее.'),
  PerkDef('haggler', PerkBranch.adventurer, 3, 'Торг', 'В лавках и у кузнеца на 10% дешевле.', minLevel: 4),
  PerkDef('scholar', PerkBranch.adventurer, 4, 'Прилежный ученик', 'Опыт за бои и задания +20%.', minLevel: 6),
  PerkDef('lucky', PerkBranch.adventurer, 5, 'Везунчик', 'После победы — ещё одна единица каждой добычи.', minLevel: 8),
];

final Map<String, PerkDef> perkById = {for (final p in perks) p.id: p};
