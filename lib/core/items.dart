/// Предметы, снаряжение и деньги.
library;

enum ItemKind { consumable, weapon, armor, accessory, material, key, book }

class ItemDef {
  const ItemDef({
    required this.id,
    required this.name,
    required this.kind,
    required this.desc,
    this.price = 0,
    this.hp = 0,
    this.mp = 0,
    this.atk = 0,
    this.def = 0,
    this.mres = 0,
    this.magic = 0,
    this.cures = false,
    this.icon = '•',
  });

  final String id;
  final String name;
  final ItemKind kind;
  final String desc;

  /// Цена в медных монетах (продажа — половина).
  final int price;
  final int hp;
  final int mp;
  final int atk;
  final int def;
  final int mres;

  /// Сила магии (посохи).
  final int magic;
  final bool cures;
  final String icon;

  bool get usableInBattle => kind == ItemKind.consumable;
  bool get equippable => kind == ItemKind.weapon || kind == ItemKind.armor || kind == ItemKind.accessory;
}

const List<ItemDef> items = [
  // Расходники
  ItemDef(id: 'herb', name: 'Лечебная трава', kind: ItemKind.consumable, hp: 20, price: 8, icon: '🌿',
      desc: 'Растёт в лесу у Буэны. Восстанавливает 20 здоровья.'),
  ItemDef(id: 'bread', name: 'Хлеб Лилии', kind: ItemKind.consumable, hp: 12, price: 4, icon: '🍞',
      desc: 'Свежий и ещё тёплый. +12 здоровья.'),
  ItemDef(id: 'potion', name: 'Зелье лечения', kind: ItemKind.consumable, hp: 50, price: 40, icon: '🧪',
      desc: 'Аптечное зелье. +50 здоровья.'),
  ItemDef(id: 'mana_water', name: 'Эликсир маны', kind: ItemKind.consumable, mp: 20, price: 45, icon: '💧',
      desc: 'Горьковатый эликсир. +20 маны.'),
  ItemDef(id: 'antidote', name: 'Противоядие', kind: ItemKind.consumable, hp: 5, cures: true, price: 15, icon: '⚗',
      desc: 'Снимает яд, ожоги и слепоту.'),
  ItemDef(id: 'honey', name: 'Лесной мёд', kind: ItemKind.consumable, hp: 15, mp: 5, price: 12, icon: '🍯',
      desc: '+15 здоровья и +5 маны.'),
  // Оружие
  ItemDef(id: 'wood_sword', name: 'Деревянный меч', kind: ItemKind.weapon, atk: 3, price: 20, icon: '🗡',
      desc: 'Учебный меч, который выстругал Пол.'),
  ItemDef(id: 'short_sword', name: 'Короткий меч', kind: ItemKind.weapon, atk: 7, price: 150, icon: '🗡',
      desc: 'Настоящий клинок, лёгкий для детской руки.'),
  ItemDef(id: 'iron_sword', name: 'Железный меч', kind: ItemKind.weapon, atk: 12, price: 420, icon: '⚔',
      desc: 'Добротный меч из кузницы Роа.'),
  ItemDef(id: 'apprentice_staff', name: 'Посох ученика', kind: ItemKind.weapon, atk: 1, magic: 4, price: 120, icon: '🪄',
      desc: 'Простой посох с кристаллом. Усиливает заклинания.'),
  ItemDef(id: 'mage_staff', name: 'Посох мага', kind: ItemKind.weapon, atk: 2, magic: 9, price: 520, icon: '🪄',
      desc: 'Посох с камнем маны. Заметно усиливает заклинания.'),
  // Броня
  ItemDef(id: 'cloth', name: 'Детская одежда', kind: ItemKind.armor, def: 1, price: 10, icon: '👕',
      desc: 'Зенит сшила её сама.'),
  ItemDef(id: 'leather', name: 'Кожаная куртка', kind: ItemKind.armor, def: 4, price: 140, icon: '🧥',
      desc: 'Плотная кожа. Защищает от когтей.'),
  ItemDef(id: 'robe', name: 'Мантия ученика', kind: ItemKind.armor, def: 2, mres: 4, price: 160, icon: '🥋',
      desc: 'Мантия с вышитыми знаками. Защищает от магии.'),
  ItemDef(id: 'chain', name: 'Кольчуга', kind: ItemKind.armor, def: 8, price: 480, icon: '🛡',
      desc: 'Тяжёлая, но надёжная.'),
  // Аксессуары
  ItemDef(id: 'charm', name: 'Оберег из клыка', kind: ItemKind.accessory, def: 1, mres: 1, price: 60, icon: '📿',
      desc: 'Говорят, отгоняет волков. Точно не отгоняет.'),
  ItemDef(id: 'mana_ring', name: 'Кольцо маны', kind: ItemKind.accessory, mp: 10, price: 300, icon: '💍',
      desc: '+10 к максимуму маны.'),
  // Материалы
  ItemDef(id: 'wolf_pelt', name: 'Волчья шкура', kind: ItemKind.material, price: 14, icon: '🐺',
      desc: 'Кожевники в Роа покупают такие.'),
  ItemDef(id: 'rabbit_horn', name: 'Рог кролика', kind: ItemKind.material, price: 10, icon: '🦴',
      desc: 'Рог рогатого кролика. Аптекари толкут из него порошок.'),
  ItemDef(id: 'boar_tusk', name: 'Клык кабана', kind: ItemKind.material, price: 22, icon: '🦷',
      desc: 'Крепкий клык.'),
  ItemDef(id: 'slime_gel', name: 'Желе слизня', kind: ItemKind.material, price: 8, icon: '🫧',
      desc: 'Липкое и холодное.'),
  ItemDef(id: 'treant_bark', name: 'Кора древня', kind: ItemKind.material, price: 30, icon: '🪵',
      desc: 'Кора ожившего дерева. Твёрдая как камень.'),
  ItemDef(id: 'leader_fang', name: 'Клык вожака', kind: ItemKind.material, price: 120, icon: '🦷',
      desc: 'Доказательство, что вожак стаи побеждён.'),
  // Ключевые
  ItemDef(id: 'letter_roa', name: 'Письмо из Роа', kind: ItemKind.key, icon: '✉',
      desc: 'Письмо гильдии старосте Буэны.'),
  ItemDef(id: 'guild_card', name: 'Карточка гильдии', kind: ItemKind.key, icon: '🪪',
      desc: 'Карточка авантюриста. Ранг написан в углу.'),
  ItemDef(id: 'roxy_gift', name: 'Подарок наставницы', kind: ItemKind.key, icon: '🎁',
      desc: 'Подарок, который Рокси оставила тебе на прощание.'),
  // Книги
  ItemDef(id: 'book_magic', name: 'Учебник магии', kind: ItemKind.book, icon: '📘',
      desc: 'Основы магии атаки и исцеления.'),
  ItemDef(id: 'book_demon', name: 'Язык Бога Демонов', kind: ItemKind.book, icon: '📕',
      desc: 'Самоучитель языка демонов от Рокси.'),
  ItemDef(id: 'book_beast', name: 'Язык Бога Зверей', kind: ItemKind.book, price: 200, icon: '📗',
      desc: 'Разговорник звериного народа.'),
  ItemDef(id: 'book_races', name: 'Расы мира', kind: ItemKind.book, price: 80, icon: '📙',
      desc: 'Энциклопедия рас Центрального континента.'),
];

final Map<String, ItemDef> itemById = {for (final i in items) i.id: i};

/// 100 медных = 1 серебряная, 100 серебряных = 1 золотая (монеты Асуры).
String formatMoney(int copper) {
  final g = copper ~/ 10000;
  final s = (copper % 10000) ~/ 100;
  final c = copper % 100;
  final parts = <String>[];
  if (g > 0) parts.add('$g зол.');
  if (s > 0) parts.add('$s сер.');
  if (c > 0 || parts.isEmpty) parts.add('$c мед.');
  return parts.join(' ');
}
