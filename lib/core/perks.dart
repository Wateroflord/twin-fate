/// Таланты: за каждый уровень — очко таланта. Три ветки по восемь ступеней и ветка «Тактик» из пяти.
/// Эффекты простые и предсказуемые (без случайностей), их проверяют лист персонажа и бой.
library;

enum PerkBranch {
  mage('Маг', 'Мана и заклинания'),
  sword('Мечник', 'Клинок и стойка'),
  adventurer('Авантюрист', 'Здоровье, травы, торговля'),
  tactician('Тактик', 'Ряды, стойка, комбо');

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
  // вершины веток (сборка 13)
  PerkDef('elemental_mastery', PerkBranch.mage, 6, 'Повелитель стихий',
      'Удар по слабости: ещё +20% урона и сбивает на 1 стойки больше.', minLevel: 12),
  PerkDef('arcane_shield', PerkBranch.mage, 7, 'Магический щит', 'Бой начинается под защитой (2 раунда).', minLevel: 16),
  PerkDef('archmage', PerkBranch.mage, 8, 'Архимаг', 'Заклинания по всем врагам бьют в полную силу.', minLevel: 22),
  PerkDef('breaker', PerkBranch.sword, 6, 'Ломатель стоек', 'Приёмы меча сбивают 2 стойки вместо 1.', minLevel: 12),
  PerkDef('second_wind', PerkBranch.sword, 7, 'Второе дыхание',
      'Раз за бой, упав ниже четверти здоровья, сразу лечишься на 30%.', minLevel: 16),
  PerkDef('sword_saint', PerkBranch.sword, 8, 'Святой меча', 'Обычная атака — два удара по 60%.', minLevel: 22),
  PerkDef('scavenger', PerkBranch.adventurer, 6, 'Мародёр', 'Денег за бои +25%.', minLevel: 12),
  PerkDef('field_medic', PerkBranch.adventurer, 7, 'Полевой медик',
      'Лечебный предмет в бою лечит и остальных — на половину силы.', minLevel: 16),
  PerkDef('treasure_sense', PerkBranch.adventurer, 8, 'Чутьё на клады',
      'Тайники видно издалека, в них вдвое больше добычи.', minLevel: 22),
  PerkDef('frontliner', PerkBranch.tactician, 1, 'Передовая', 'В переднем ряду: защита +3.'),
  PerkDef('backline', PerkBranch.tactician, 2, 'Тыл', 'В заднем ряду: урон по тебе −20%.'),
  PerkDef('link', PerkBranch.tactician, 3, 'Связь', 'Шкала комбо близнецов растёт на 30% быстрее.', minLevel: 5),
  PerkDef('opportunist', PerkBranch.tactician, 4, 'Оппортунист', 'По пробитым врагам: ещё +25% урона.', minLevel: 8),
  PerkDef('commander', PerkBranch.tactician, 5, 'Командир', 'Бой начинается с ярости всего отряда (2 раунда).',
      minLevel: 11),
];

final Map<String, PerkDef> perkById = {for (final p in perks) p.id: p};
