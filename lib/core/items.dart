/// Предметы, снаряжение и деньги.
library;

enum ItemKind { consumable, weapon, armor, accessory, material, key, book }

/// Редкость: цвет рамки и имени в интерфейсе.
enum Rarity {
  common('Обычный', 0xFFD8D4C8),
  fine('Добротный', 0xFF7AD07A),
  rare('Редкий', 0xFF5AA8F0),
  epic('Эпический', 0xFFC07AF0),
  legendary('Легендарный', 0xFFF0B040);

  const Rarity(this.title, this.color);
  final String title;
  final int color;
}

/// Улучшения кузнеца: id предмета → +N (общие на все экземпляры, хранятся в GameState.upgrades).
Map<String, int> itemPlus = {};

int plusOf(String id) => itemPlus[id] ?? 0;

/// Зачарования оружия: id предмета → стихия ('fire', 'water', 'wind', 'earth'). Хранятся в GameState.enchants.
Map<String, String> itemEnchant = {};

/// Стихия оружия: врождённая или от зачарования.
String? elementOf(String id) => itemEnchant[id] ?? itemById[id]?.element;

const Map<String, String> elementTitles = {'fire': 'огня', 'water': 'воды', 'wind': 'ветра', 'earth': 'земли'};
const int maxPlus = 5;

/// Можно ли улучшать у кузнеца.
bool upgradable(ItemDef i) => i.kind == ItemKind.weapon || i.kind == ItemKind.armor;

/// Ступени +4 и +5 дают больше, чем первые три.
int _weaponPlus(int p) => p * 2 + (p > 3 ? p - 3 : 0);
int _armorPlus(int p) => p + (p > 3 ? p - 3 : 0);

int effAtk(ItemDef i) =>
    i.atk + (i.kind == ItemKind.weapon && i.magic == 0 ? _weaponPlus(plusOf(i.id)) : 0) + (runeOf(i.id) == 1 ? 4 : 0);
int effMagic(ItemDef i) =>
    i.magic + (i.kind == ItemKind.weapon && i.magic > 0 ? _weaponPlus(plusOf(i.id)) : 0) + (runeOf(i.id) == 2 ? 4 : 0);
int effDef(ItemDef i) => i.def + (i.kind == ItemKind.armor ? _armorPlus(plusOf(i.id)) : 0) + (runeOf(i.id) == 3 ? 4 : 0);
int effMres(ItemDef i) =>
    i.mres + (i.kind == ItemKind.armor && i.mres > 0 ? _armorPlus(plusOf(i.id)) : 0) + (runeOf(i.id) == 4 ? 5 : 0);
int effHp(ItemDef i) => i.hp + (runeOf(i.id) == 5 ? 25 : 0);

// ------------------------------------------------------------------ руны в снаряжении

/// Флаги игры (ссылка на GameState.flags): руна предмета хранится как rune_<id> = номер руны.
Map<String, int> runeFlags = {};

int runeOf(String id) => runeFlags['rune_$id'] ?? 0;

class RuneDef {
  const RuneDef(this.index, this.name, this.effect, this.forWeapon);
  final int index;
  final String name;
  final String effect;

  /// true — для оружия, false — для брони.
  final bool forWeapon;
}

const runes = <RuneDef>[
  RuneDef(1, 'Руна мощи', 'атака +4 (мечи)', true),
  RuneDef(2, 'Руна фокуса', 'сила магии +4 (посохи)', true),
  RuneDef(3, 'Руна стража', 'защита +4', false),
  RuneDef(4, 'Руна оберега', 'защита от магии +5', false),
  RuneDef(5, 'Руна жизни', 'здоровье +25', false),
];

/// Можно ли вставить эту руну в этот предмет.
bool runeFits(RuneDef r, ItemDef d) {
  if (r.forWeapon != (d.kind == ItemKind.weapon)) return false;
  if (d.kind != ItemKind.weapon && d.kind != ItemKind.armor) return false;
  if (r.index == 1) return d.magic == 0;
  if (r.index == 2) return d.magic > 0;
  return true;
}

/// Цена вырезания руны: ядро элиты + деньги.
const int runeCores = 1;
const int runeMoney = 800;

// ------------------------------------------------------------------ особые свойства оружия

/// Особое свойство оружия (id предмета → свойство). Работает в бою у того, кто держит оружие.
const Map<String, String> weaponTraits = {
  'rapier': 'pierce',
  'katana': 'swift',
  'cyclops_axe': 'cleave',
  'giant_hammer': 'stagger',
  'fang_blade': 'vamp',
  'scorpion_blade': 'poison',
  'flame_blade': 'stagger',
  'eris_blade': 'cleave',
  'paul_sword': 'swift',
  'manatite_staff': 'manasteal',
  'sage_staff': 'spellpower',
  'tide_staff': 'tide',
  'frost_staff': 'chill',
  'demon_staff': 'spellpower',
  'silver_staff': 'manasteal',
  'archmage_staff': 'spellpower',
  'tower_blade': 'vamp',
  'dwarf_hammer': 'stagger',
  'notos_blade': 'swift',
  'north_fang': 'poison',
  'asura_guard_sword': 'cleave',
  'worm_tooth': 'pierce',
};

const Map<String, String> traitTitles = {
  'pierce': 'Пронзание: не замечает 30% защиты',
  'swift': 'Быстрый удар: обычная атака — раньше всех',
  'cleave': 'Рассечение: 40% урона второму врагу',
  'stagger': 'Тяжёлый удар: каждый удар сбивает стойку',
  'vamp': 'Вампиризм: лечит на 15% нанесённого урона',
  'poison': 'Яд: удар отравляет',
  'manasteal': 'Манатит: +3 маны за каждое заклинание',
  'spellpower': 'Сила посоха: заклинания на 10% сильнее',
  'tide': 'Прилив: заклинание лечит чтеца на 5% здоровья',
  'chill': 'Холод: вода и ветер замедляют врага',
};

String? traitOf(String? itemId) => itemId == null ? null : weaponTraits[itemId];

// ------------------------------------------------------------------ сеты экипировки

/// Набор: оружие, броня и украшение одной темы. 2 предмета — бонус к статам, 3 — особое свойство.
class GearSet {
  const GearSet(this.id, this.name, this.pieces, this.bonus2, this.bonus3,
      {this.atk = 0, this.def = 0, this.mres = 0, this.magic = 0, this.hp = 0, this.mp = 0});
  final String id;
  final String name;
  final List<String> pieces;
  final String bonus2;
  final String bonus3;
  final int atk, def, mres, magic, hp, mp;
}

const List<GearSet> gearSets = [
  GearSet('set_north', 'Север', ['frost_staff', 'fur_cloak', 'tengu_fan'], '+6 к защите от магии',
      'вода и ветер на 15% сильнее', mres: 6),
  GearSet('set_desert', 'Пустынник', ['scorpion_blade', 'desert_cloak', 'superd_fang'], '+4 к атаке',
      'мираж: первый удар врага в бою мимо', atk: 4),
  GearSet('set_dragon', 'Драконоборец', ['fang_blade', 'dragon_mail', 'superd_pendant'], '+5 к защите, +20 здоровья',
      '+10% урона по боссам', def: 5, hp: 20),
  GearSet('set_manatite', 'Манатит', ['manatite_staff', 'manatite_mail', 'cliff_amulet'], '+15 маны',
      '+3 маны в конце каждого раунда', mp: 15),
  GearSet('set_guardian', 'Страж', ['giant_hammer', 'guardian_armor', 'amulet_ward'], '+6 к защите',
      'бой начинается под защитой (2 раунда)', def: 6),
  GearSet('set_scholar', 'Раноа', ['sage_staff', 'scholar_robe', 'uni_crest'], '+5 к силе магии',
      'заклинания на 1 ману дешевле', magic: 5),
  GearSet('set_captain', 'Капитан', ['katana', 'captain_coat', 'champion_belt'], '+3 к атаке и защите',
      '+15% урона, пока здоровье полное', atk: 3, def: 3),
  GearSet('set_archmage', 'Архимаг', ['archmage_staff', 'archmage_robe', 'archmage_eye'], '+6 к силе магии, +10 маны',
      'заклинания по всем врагам — без ослабления', magic: 6, mp: 10),
  GearSet('set_asura', 'Гвардия Асуры', ['asura_guard_sword', 'asura_guard_mail', 'ariel_seal'], '+4 к атаке и защите',
      'клятва гвардии: первые 2 раунда боя — ярость (+30% к урону)', atk: 4, def: 4),
];

/// Сколько предметов сета надето.
int setPieces(GearSet g, Iterable<String?> equipped) => g.pieces.where(equipped.contains).length;

/// Имя с «+N».
String itemTitle(String id) {
  final d = itemById[id];
  if (d == null) return id;
  final p = plusOf(id);
  final e = itemEnchant[id];
  final base = p > 0 ? '${d.name} +$p' : d.name;
  return e == null ? base : '$base (${elementTitles[e] ?? e})';
}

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
    this.sprite = 'bag',
    this.rarity = Rarity.common,
    this.element,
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

  /// Пиксельная иконка из icons.png.
  final String sprite;
  final Rarity rarity;

  /// Врождённая стихия оружия (удар добавляет её урон и эффект).
  final String? element;

  bool get usableInBattle => kind == ItemKind.consumable;
  bool get equippable => kind == ItemKind.weapon || kind == ItemKind.armor || kind == ItemKind.accessory;
}

const List<ItemDef> items = [
  // Расходники
  ItemDef(id: 'herb', name: 'Лечебная трава', kind: ItemKind.consumable, hp: 20, price: 8, icon: '🌿', sprite: 'herb',
      desc: 'Растёт в лесу у Буэны. Восстанавливает 20 здоровья.'),
  ItemDef(id: 'bread', name: 'Хлеб Лилии', kind: ItemKind.consumable, hp: 12, price: 4, icon: '🍞', sprite: 'bread',
      desc: 'Свежий и ещё тёплый. +12 здоровья.'),
  ItemDef(id: 'potion', name: 'Зелье лечения', kind: ItemKind.consumable, hp: 50, price: 40, icon: '🧪', sprite: 'potion',
      desc: 'Аптечное зелье. +50 здоровья.'),
  ItemDef(id: 'mana_water', name: 'Эликсир маны', kind: ItemKind.consumable, mp: 20, price: 45, icon: '💧', sprite: 'mana_water',
      desc: 'Горьковатый эликсир. +20 маны.'),
  ItemDef(id: 'antidote', name: 'Противоядие', kind: ItemKind.consumable, hp: 5, cures: true, price: 15, icon: '⚗', sprite: 'antidote',
      desc: 'Снимает яд, ожоги и слепоту.'),
  ItemDef(id: 'honey', name: 'Лесной мёд', kind: ItemKind.consumable, hp: 15, mp: 5, price: 12, icon: '🍯', sprite: 'honey',
      desc: '+15 здоровья и +5 маны.'),
  // Оружие
  ItemDef(id: 'wood_sword', name: 'Деревянный меч', kind: ItemKind.weapon, atk: 3, price: 20, icon: '🗡', sprite: 'wood_sword',
      desc: 'Учебный меч, который выстругал Пол.'),
  ItemDef(id: 'short_sword', name: 'Короткий меч', kind: ItemKind.weapon, atk: 7, price: 150, icon: '🗡', sprite: 'short_sword',
      desc: 'Настоящий клинок, лёгкий для детской руки.'),
  ItemDef(id: 'iron_sword', name: 'Железный меч', kind: ItemKind.weapon, atk: 12, price: 420, icon: '⚔', sprite: 'iron_sword', rarity: Rarity.fine,
      desc: 'Добротный меч из кузницы Роа.'),
  ItemDef(id: 'apprentice_staff', name: 'Посох ученика', kind: ItemKind.weapon, atk: 1, magic: 4, price: 120, icon: '🪄', sprite: 'staff',
      desc: 'Простой посох с кристаллом. Усиливает заклинания.'),
  ItemDef(id: 'mage_staff', name: 'Посох мага', kind: ItemKind.weapon, atk: 2, magic: 9, price: 520, icon: '🪄', sprite: 'staff', rarity: Rarity.fine,
      desc: 'Посох с камнем маны. Заметно усиливает заклинания.'),
  // Броня
  ItemDef(id: 'cloth', name: 'Детская одежда', kind: ItemKind.armor, def: 1, price: 10, icon: '👕', sprite: 'armor',
      desc: 'Зенит сшила её сама.'),
  ItemDef(id: 'leather', name: 'Кожаная куртка', kind: ItemKind.armor, def: 4, price: 140, icon: '🧥', sprite: 'armor',
      desc: 'Плотная кожа. Защищает от когтей.'),
  ItemDef(id: 'robe', name: 'Мантия ученика', kind: ItemKind.armor, def: 2, mres: 4, price: 160, icon: '🥋', sprite: 'armor',
      desc: 'Мантия с вышитыми знаками. Защищает от магии.'),
  ItemDef(id: 'chain', name: 'Кольчуга', kind: ItemKind.armor, def: 8, price: 480, icon: '🛡', sprite: 'armor', rarity: Rarity.fine,
      desc: 'Тяжёлая, но надёжная.'),
  // Аксессуары
  ItemDef(id: 'charm', name: 'Оберег из клыка', kind: ItemKind.accessory, def: 1, mres: 1, price: 60, icon: '📿', sprite: 'amulet',
      desc: 'Говорят, отгоняет волков. Точно не отгоняет.'),
  ItemDef(id: 'mana_ring', name: 'Кольцо маны', kind: ItemKind.accessory, mp: 10, price: 300, icon: '💍', sprite: 'ring', rarity: Rarity.rare,
      desc: '+10 к максимуму маны.'),
  // Праздник из прошлой жизни (scenes_yolka)
  ItemDef(id: 'snow_scarf', name: 'Полосатый шарф', kind: ItemKind.accessory, hp: 12, def: 1, mres: 2, price: 120, icon: '🧣', sprite: 'amulet',
      rarity: Rarity.fine, desc: 'Мама связала его за одну ночь. Одна полоска шире других — значит, в этом месте она уснула.'),
  ItemDef(id: 'holiday_cap', name: 'Праздничный колпак', kind: ItemKind.accessory, hp: 24, mp: 14, atk: 2, mres: 2, icon: '🎅', sprite: 'amulet',
      rarity: Rarity.rare, desc: 'Красный, с белым помпоном. Бубенчик внутри звенит, только когда никто не смотрит.'),
  ItemDef(id: 'wooden_star', name: 'Деревянная звезда', kind: ItemKind.accessory, hp: 60, mp: 20, def: 4, mres: 6, icon: '⭐', sprite: 'amulet',
      rarity: Rarity.epic, desc: 'Пол вырезал её в Буэне. Пять лучей, два приклеены. Кривая. Лучшая. Продать нельзя — рука не поднимется.'),
  // Память о людях, которым помог (scenes_early)
  ItemDef(id: 'tim_charm', name: 'Медяк Тима', kind: ItemKind.accessory, hp: 25, atk: 2, def: 2, price: 200, icon: '🪙', sprite: 'amulet',
      rarity: Rarity.rare, desc: 'Продырявленный медяк на шнурке. «Долг. Возвращаю». +25 к здоровью.'),
  ItemDef(id: 'superd_cap', name: 'Шапочка соседей', kind: ItemKind.accessory, mres: 4, mp: 8, price: 260, icon: '🧢', sprite: 'amulet',
      rarity: Rarity.rare, desc: 'Зелёная, с белым кантом. Связана по узору, которому больше четырёхсот лет.'),
  ItemDef(id: 'mia_bracelet', name: 'Браслет Мии', kind: ItemKind.accessory, atk: 3, hp: 15, price: 260, icon: '📿', sprite: 'ring',
      rarity: Rarity.rare, desc: 'Перегрызенная верёвка с жёлудем. Для Дольдиа такой подарок — почти клятва.'),
  ItemDef(id: 'storm_lantern', name: 'Фонарь Бернта', kind: ItemKind.accessory, def: 2, mres: 4, hp: 20, price: 400, icon: '🏮', sprite: 'amulet',
      rarity: Rarity.epic, desc: 'Горел три ночи подряд. С ним метель кажется тише.'),
  // Материалы
  ItemDef(id: 'wolf_pelt', name: 'Волчья шкура', kind: ItemKind.material, price: 14, icon: '🐺', sprite: 'pelt',
      desc: 'Кожевники в Роа покупают такие.'),
  ItemDef(id: 'rabbit_horn', name: 'Рог кролика', kind: ItemKind.material, price: 10, icon: '🦴', sprite: 'nut',
      desc: 'Рог рогатого кролика. Аптекари толкут из него порошок.'),
  ItemDef(id: 'boar_tusk', name: 'Клык кабана', kind: ItemKind.material, price: 22, icon: '🦷', sprite: 'nut',
      desc: 'Крепкий клык.'),
  ItemDef(id: 'slime_gel', name: 'Желе слизня', kind: ItemKind.material, price: 8, icon: '🫧', sprite: 'gem_green',
      desc: 'Липкое и холодное.'),
  ItemDef(id: 'treant_bark', name: 'Кора древня', kind: ItemKind.material, price: 30, icon: '🪵', sprite: 'seed',
      desc: 'Кора ожившего дерева. Твёрдая как камень.'),
  ItemDef(id: 'leader_fang', name: 'Клык вожака', kind: ItemKind.material, price: 120, icon: '🦷', sprite: 'gem_red', rarity: Rarity.rare,
      desc: 'Доказательство, что вожак стаи побеждён.'),
  // Еда и улов
  ItemDef(id: 'fish', name: 'Речная рыба', kind: ItemKind.consumable, hp: 18, price: 10, icon: '🐟', sprite: 'fish',
      desc: 'Свежая рыба из реки. +18 здоровья.'),
  ItemDef(id: 'fish_big', name: 'Крупный карп', kind: ItemKind.consumable, hp: 35, price: 26, icon: '🐟', sprite: 'fish_big',
      rarity: Rarity.fine, desc: 'Тяжёлый, жирный. +35 здоровья.'),
  ItemDef(id: 'map_scrap', name: 'Обрывок карты', kind: ItemKind.key, price: 0, icon: '📜', sprite: 'scroll',
      desc: 'Кусок старой карты с красным крестиком. Соберёшь три — узнаешь, где зарыт клад.'),
  ItemDef(id: 'golden_fish', name: 'Золотая рыбка', kind: ItemKind.material, price: 320, icon: '✨', sprite: 'fish_big',
      rarity: Rarity.epic, desc: 'Говорят, приносит удачу. Коллекционеры в Роа платят серебром.'),
  ItemDef(id: 'meat', name: 'Жареное мясо', kind: ItemKind.consumable, hp: 28, price: 18, icon: '🍖', sprite: 'meat',
      desc: '+28 здоровья.'),
  ItemDef(id: 'nut', name: 'Лесные орехи', kind: ItemKind.consumable, hp: 6, mp: 4, price: 6, icon: '🌰', sprite: 'nut',
      desc: '+6 здоровья и +4 маны.'),
  // Руда и материалы шахты
  ItemDef(id: 'ore_iron', name: 'Железная руда', kind: ItemKind.material, price: 18, icon: '⛏', sprite: 'bar_iron',
      desc: 'Кузнец в Роа делает из неё мечи и броню.'),
  ItemDef(id: 'ore_copper', name: 'Медная руда', kind: ItemKind.material, price: 14, icon: '⛏', sprite: 'bar_copper',
      desc: 'Мягкий металл для украшений и колец.'),
  ItemDef(id: 'ore_silver', name: 'Серебряная руда', kind: ItemKind.material, price: 60, icon: '⛏', sprite: 'bar_silver',
      rarity: Rarity.fine, desc: 'Редкая жила в старой шахте. Хорошо проводит ману.'),
  ItemDef(id: 'crystal_shard', name: 'Осколок кристалла', kind: ItemKind.material, price: 45, icon: '💎', sprite: 'gem_purple',
      rarity: Rarity.fine, desc: 'Светится в темноте. Маги любят такие.'),
  ItemDef(id: 'bat_wing', name: 'Крыло летучей мыши', kind: ItemKind.material, price: 9, icon: '🦇', sprite: 'pelt',
      desc: 'Перепончатое и неприятное на ощупь.'),
  ItemDef(id: 'spider_silk', name: 'Паучий шёлк', kind: ItemKind.material, price: 24, icon: '🕸', sprite: 'scroll',
      desc: 'Прочная нить. Из неё шьют лёгкие мантии.'),
  ItemDef(id: 'old_bone', name: 'Старая кость', kind: ItemKind.material, price: 6, icon: '🦴', sprite: 'nut',
      desc: 'Кость скелета из шахты. Брр.'),
  ItemDef(id: 'eye_lens', name: 'Хрусталик глаза', kind: ItemKind.material, price: 70, icon: '👁', sprite: 'gem_green',
      rarity: Rarity.fine, desc: 'Прозрачный, как стекло.'),
  ItemDef(id: 'cyclops_horn', name: 'Рог циклопа', kind: ItemKind.material, price: 260, icon: '📯', sprite: 'gem_yellow',
      rarity: Rarity.rare, desc: 'Доказательство победы над хозяином шахты.'),
  ItemDef(id: 'slime_crown', name: 'Корона слизней', kind: ItemKind.material, price: 220, icon: '👑', sprite: 'gem_red',
      rarity: Rarity.rare, desc: 'Студенистая «корона» Короля слизней.'),
  // Кованое и редкое снаряжение
  ItemDef(id: 'rapier', name: 'Рапира', kind: ItemKind.weapon, atk: 10, price: 300, icon: '🗡', sprite: 'rapier',
      rarity: Rarity.fine, desc: 'Тонкий клинок аристократов. Любимое оружие учителей фехтования в Роа.'),
  ItemDef(id: 'katana', name: 'Изогнутый клинок', kind: ItemKind.weapon, atk: 16, price: 900, icon: '⚔', sprite: 'katana',
      rarity: Rarity.rare, desc: 'Выкован по чертежу с востока. Острый, как слово Гислен.'),
  ItemDef(id: 'cyclops_axe', name: 'Топор циклопа', kind: ItemKind.weapon, atk: 20, price: 1400, icon: '🪓', sprite: 'axe',
      rarity: Rarity.epic, desc: 'Огромный топор хозяина шахты, перекованный под детскую руку.'),
  ItemDef(id: 'silver_staff', name: 'Серебряный посох', kind: ItemKind.weapon, atk: 3, magic: 14, price: 950, icon: '🪄',
      sprite: 'staff', rarity: Rarity.rare, desc: 'Серебро и кристалл: мана течёт сама.'),
  ItemDef(id: 'iron_armor', name: 'Железный нагрудник', kind: ItemKind.armor, def: 11, price: 700, icon: '🛡', sprite: 'armor',
      rarity: Rarity.fine, desc: 'Тяжёлый нагрудник из кузницы Роа.'),
  ItemDef(id: 'silk_robe', name: 'Шёлковая мантия', kind: ItemKind.armor, def: 4, mres: 9, mp: 6, price: 760, icon: '🥋',
      sprite: 'armor', rarity: Rarity.rare, desc: 'Сшита из паучьего шёлка. Лёгкая и почти не пропускает магию.'),
  ItemDef(id: 'ring_power', name: 'Кольцо силы', kind: ItemKind.accessory, atk: 3, price: 400, icon: '💍', sprite: 'ring',
      rarity: Rarity.rare, desc: '+3 к атаке.'),
  ItemDef(id: 'amulet_ward', name: 'Амулет-оберег', kind: ItemKind.accessory, def: 1, mres: 5, price: 420, icon: '📿',
      sprite: 'amulet', rarity: Rarity.rare, desc: 'Кристалл в оправе из коры древня.'),
  ItemDef(id: 'swift_boots', name: 'Сапоги следопыта', kind: ItemKind.accessory, hp: 15, def: 1, price: 380, icon: '👢',
      sprite: 'boot', rarity: Rarity.fine, desc: 'Мягкие и прочные. +15 к здоровью.'),
  // Демонический континент
  ItemDef(id: 'lizard_scale', name: 'Чешуя ящера', kind: ItemKind.material, price: 30, icon: '🦎', sprite: 'gem_green',
      desc: 'Твёрдая, как железо. Кузнецы Рикариса делают из неё броню.'),
  ItemDef(id: 'hyena_pelt', name: 'Шкура гиены', kind: ItemKind.material, price: 20, icon: '🐾', sprite: 'pelt',
      desc: 'Жёсткая снаружи, мягкая внутри. Из подшёрстка прядут тёплую нить.'),
  ItemDef(id: 'hyena_fang', name: 'Клык гиены', kind: ItemKind.material, price: 22, icon: '🦷', sprite: 'nut',
      desc: 'Острый, зазубренный.'),
  ItemDef(id: 'ghost_dust', name: 'Пыль духа', kind: ItemKind.material, price: 55, icon: '✨', sprite: 'gem_purple',
      rarity: Rarity.fine, desc: 'Светящаяся пыль. Нужна для зачарования оружия.'),
  ItemDef(id: 'flame_core', name: 'Сердце пламени', kind: ItemKind.material, price: 400, icon: '🔥', sprite: 'gem_red',
      rarity: Rarity.epic, desc: 'Всё ещё горячее ядро огненного духа.'),
  ItemDef(id: 'guardian_steel', name: 'Сталь стража', kind: ItemKind.material, price: 450, icon: '⚙', sprite: 'bar_mithril',
      rarity: Rarity.epic, desc: 'Тёмный металл из доспеха стража руин.'),
  ItemDef(id: 'demon_meat', name: 'Мясо ящера', kind: ItemKind.consumable, hp: 30, price: 14, icon: '🍖', sprite: 'meat',
      desc: 'Жёсткое, но сытное. Демоны жарят его на камнях. +30 здоровья.'),
  ItemDef(id: 'scale_armor', name: 'Чешуйчатая броня', kind: ItemKind.armor, def: 14, mres: 3, price: 1300, icon: '🛡',
      sprite: 'armor', rarity: Rarity.rare, desc: 'Броня из чешуи скальных ящериц.'),
  ItemDef(id: 'flame_blade', name: 'Пламенный клинок', kind: ItemKind.weapon, atk: 24, price: 3000, icon: '🔥', sprite: 'katana',
      rarity: Rarity.legendary, element: 'fire', desc: 'Клинок с сердцем огненного духа внутри. Каждый удар обжигает.'),
  ItemDef(id: 'guardian_armor', name: 'Доспех стража', kind: ItemKind.armor, def: 18, mres: 8, hp: 20, price: 3200, icon: '🛡',
      sprite: 'helmet', rarity: Rarity.legendary, desc: 'Перекованный доспех древнего стража. Почти неуязвим.'),
  ItemDef(id: 'superd_pendant', name: 'Подвеска супердов', kind: ItemKind.accessory, hp: 20, def: 2, mres: 4, price: 2000,
      icon: '📿', sprite: 'amulet', rarity: Rarity.legendary,
      desc: 'Подарок Руйерда. Говорят, она хранила его воинов четыреста лет.'),
  ItemDef(id: 'demon_staff', name: 'Посох рогатого мага', kind: ItemKind.weapon, atk: 4, magic: 18, mp: 10, price: 2400,
      icon: '🪄', sprite: 'staff', rarity: Rarity.epic, desc: 'Посох из рога и кристалла. Сильнее серебряного.'),
  // Семейный дом: огород и ужины
  ItemDef(id: 'seed_herb', name: 'Семена трав', kind: ItemKind.material, price: 12, icon: '🌱', sprite: 'herb',
      desc: 'Посади на грядке во дворе. Растёт за день.'),
  ItemDef(id: 'seed_carrot', name: 'Семена моркови', kind: ItemKind.material, price: 24, icon: '🌱', sprite: 'herb',
      desc: 'Два дня — и три морковки. Айша говорит, из них лучшая похлёбка.'),
  ItemDef(id: 'seed_pumpkin', name: 'Семечки тыквы', kind: ItemKind.material, price: 40, icon: '🌱', sprite: 'herb',
      desc: 'Три дня роста. Одна большая тыква — на пирог.'),
  ItemDef(id: 'carrot', name: 'Морковь', kind: ItemKind.consumable, hp: 25, price: 10, icon: '🥕', sprite: 'gourd',
      desc: 'Своя, с грядки. Сладкая.'),
  ItemDef(id: 'pumpkin', name: 'Тыква', kind: ItemKind.consumable, hp: 40, price: 30, icon: '🎃', sprite: 'gourd',
      desc: 'Большая и оранжевая. Для пирога.'),
  ItemDef(id: 'veggie_stew', name: 'Овощное рагу', kind: ItemKind.consumable, hp: 120, price: 60, icon: '🍲', sprite: 'gourd',
      desc: 'Морковь, травы и терпение. Пахнет домом.'),
  ItemDef(id: 'pumpkin_pie', name: 'Тыквенный пирог', kind: ItemKind.consumable, hp: 160, mp: 30, price: 90, icon: '🥧',
      sprite: 'gourd', rarity: Rarity.rare, desc: 'Айша печёт его по рецепту Лилии. Зенит берёт второй кусок.'),
  ItemDef(id: 'future_diary', name: 'Дневник из будущего', kind: ItemKind.key, icon: '📔', sprite: 'book',
      desc: 'Почерк Рудеуса, только старше и дрожащий. «Не верь Человеку-Богу».'),
  // Бегарит
  ItemDef(id: 'paul_sword', name: 'Меч Пола', kind: ItemKind.key, atk: 30, price: 0, icon: '🗡', sprite: 'katana',
      desc: 'Старый добрый меч. Пол точит его каждый вечер.'),
  ItemDef(id: 'roxy_staff', name: 'Посох Рокси', kind: ItemKind.key, atk: 6, magic: 30, price: 0, icon: '🪄', sprite: 'staff',
      desc: '«Аквахартия». Рокси с ним не расстаётся.'),
  ItemDef(id: 'talhand_axe', name: 'Топор Талханда', kind: ItemKind.key, atk: 32, price: 0, icon: '🪓', sprite: 'axe',
      desc: 'Гномья работа. Тяжёлый, как характер хозяина.'),
  ItemDef(id: 'manatite_shard', name: 'Осколок манатита', kind: ItemKind.material, price: 260, icon: '🔷', sprite: 'gem_purple',
      rarity: Rarity.rare, desc: 'Кристалл, который пьёт магию. Из лабиринта.'),
  ItemDef(id: 'manatite_breaker', name: 'Молот-раскалыватель', kind: ItemKind.key, icon: '🔨', sprite: 'hammer',
      desc: 'Талханд выковал его из манатита. Бьёт туда, где магия бессильна — в сердце кристалла.'),
  ItemDef(id: 'desert_cloak', name: 'Плащ пустынника', kind: ItemKind.armor, def: 20, mres: 14, hp: 40, price: 7400, icon: '🧥',
      sprite: 'armor', rarity: Rarity.epic, desc: 'Белый плащ кочевников Бегарита. Днём не жарко, ночью не холодно.'),
  ItemDef(id: 'scorpion_blade', name: 'Скорпионий клинок', kind: ItemKind.weapon, atk: 40, price: 9800, icon: '🗡',
      sprite: 'katana', rarity: Rarity.epic, desc: 'Изогнутый клинок из жала пустынного скорпиона. Лёгкий и злой.'),
  ItemDef(id: 'manatite_staff', name: 'Манатитовый посох', kind: ItemKind.weapon, atk: 10, magic: 40, mp: 40, price: 0,
      icon: '🪄', sprite: 'staff', rarity: Rarity.legendary, desc: 'Работа Талханда. Манатит в навершии не пьёт, а копит ману.'),
  ItemDef(id: 'manatite_mail', name: 'Манатитовая кольчуга', kind: ItemKind.armor, def: 26, mres: 26, hp: 50, price: 0, icon: '🛡',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'Чужая магия стекает по ней, как вода.'),
  // Раноа, год учёбы
  ItemDef(id: 'ariel_ring', name: 'Кольцо Ариэль', kind: ItemKind.accessory, atk: 4, mres: 6, hp: 25, price: 3000, icon: '💍',
      sprite: 'ring', rarity: Rarity.epic, desc: 'Золото Асуры с гербом. Здесь — просто память о ночи у её двери.'),
  ItemDef(id: 'cliff_amulet', name: 'Амулет-барьер Клиффа', kind: ItemKind.accessory, def: 6, mres: 12, price: 2800, icon: '🔰',
      sprite: 'amulet', rarity: Rarity.epic, desc: '«Не благодари». Но он явно ждёт благодарности.'),
  ItemDef(id: 'earth_bottle', name: 'Бутылка из другого мира', kind: ItemKind.key, icon: '🧴', sprite: 'potion',
      desc: 'Мятая пластиковая бутылка. Этикетка на японском. Нанахоси больно на неё смотреть.'),
  // Раноа
  ItemDef(id: 'fitz_wand', name: 'Жезл Фитца', kind: ItemKind.key, atk: 4, magic: 14, price: 0, icon: '🪄', sprite: 'staff',
      desc: 'Короткий белый жезл. Фитц почти не пользуется им — колдует без слов.'),
  ItemDef(id: 'zanoba_fists', name: 'Кулаки Божьего дитя', kind: ItemKind.key, atk: 26, price: 0, icon: '✊', sprite: 'act_punch',
      desc: 'Заноба не носит оружия. Оно ему не нужно.'),
  ItemDef(id: 'student_badge', name: 'Значок студента Раноа', kind: ItemKind.key, icon: '🎓', sprite: 'amulet',
      desc: 'Сова на раскрытой книге. Особый студент — учёба бесплатно.'),
  ItemDef(id: 'figure_rough', name: 'Кривая фигурка', kind: ItemKind.material, price: 60, icon: '🗿', sprite: 'gem_yellow',
      desc: 'Что-то среднее между человеком и картошкой. Заноба вежливо промолчал.'),
  ItemDef(id: 'figure', name: 'Фигурка', kind: ItemKind.material, price: 220, icon: '🗿', sprite: 'gem_yellow',
      rarity: Rarity.rare, desc: 'Аккуратная фигурка из камня. В Шарии такие охотно покупают.'),
  ItemDef(id: 'figure_fine', name: 'Фигурка мастера', kind: ItemKind.material, price: 520, icon: '🗿', sprite: 'gem_yellow',
      rarity: Rarity.epic, desc: 'Заноба плакал. Коллекционеры дерутся за такие.'),
  ItemDef(id: 'uni_crest', name: 'Герб чемпиона Раноа', kind: ItemKind.accessory, magic: 6, mres: 8, mp: 20, price: 3800,
      icon: '🦉', sprite: 'amulet', rarity: Rarity.legendary, desc: 'Серебряная сова. Её носят победители университетского турнира.'),
  ItemDef(id: 'nanahoshi_charm', name: 'Талисман Нанахоси', kind: ItemKind.accessory, magic: 5, mp: 30, price: 2600,
      icon: '🔮', sprite: 'ring', rarity: Rarity.epic, desc: 'Странные значки по кругу. Нанахоси говорит, что это «иероглифы».'),
  ItemDef(id: 'sage_staff', name: 'Посох мудреца', kind: ItemKind.weapon, atk: 8, magic: 34, mp: 30, price: 6800, icon: '🪄',
      sprite: 'staff', rarity: Rarity.epic, desc: 'Посох преподавателей Раноа. Тяжёлый от рун.'),
  ItemDef(id: 'scholar_robe', name: 'Мантия Раноа', kind: ItemKind.armor, def: 12, mres: 18, mp: 20, hp: 20, price: 5200,
      icon: '🥋', sprite: 'armor', rarity: Rarity.epic, desc: 'Тёмно-синяя мантия с совой. Хорошо держит чужую магию.'),
  ItemDef(id: 'arrow_bow', name: 'Лук «Ответной стрелы»', kind: ItemKind.key, atk: 20, price: 0, icon: '🏹', sprite: 'rod',
      desc: 'Лук Сары. Тетива звенит, как струна.'),
  ItemDef(id: 'arrow_sword', name: 'Меч командира', kind: ItemKind.key, atk: 22, price: 0, icon: '⚔', sprite: 'iron_sword',
      desc: 'Меч Сюзанны. Простой, надёжный, весь в зазубринах.'),
  ItemDef(id: 'ruijerd_spear', name: 'Трезубец супердов', kind: ItemKind.key, atk: 22, price: 0, icon: '🔱', sprite: 'lance',
      rarity: Rarity.legendary, desc: 'Копьё Руйерда. Он не расстаётся с ним четыреста лет.'),
  // Готовка
  ItemDef(id: 'fish_stew', name: 'Рыбная похлёбка', kind: ItemKind.consumable, hp: 60, price: 40, icon: '🍲', sprite: 'cup',
      rarity: Rarity.fine, desc: 'Горячая, с травами. +60 здоровья.'),
  ItemDef(id: 'meat_skewer', name: 'Шашлык из ящера', kind: ItemKind.consumable, hp: 55, mp: 8, price: 45, icon: '🍢',
      sprite: 'beef', rarity: Rarity.fine, desc: '+55 здоровья, +8 маны.'),
  ItemDef(id: 'honey_bread', name: 'Медовый хлеб', kind: ItemKind.consumable, hp: 35, mp: 15, price: 30, icon: '🍞',
      sprite: 'bread', rarity: Rarity.fine, desc: '+35 здоровья, +15 маны.'),
  ItemDef(id: 'mana_tea', name: 'Травяной чай маны', kind: ItemKind.consumable, mp: 28, price: 40, icon: '🍵', sprite: 'gourd',
      rarity: Rarity.fine, desc: '+28 маны.'),
  ItemDef(id: 'hero_feast', name: 'Пир героя', kind: ItemKind.consumable, hp: 130, mp: 35, cures: true, price: 160, icon: '🍱',
      sprite: 'heart', rarity: Rarity.rare, desc: 'Карп, мясо и мёд. +130 здоровья, +35 маны, снимает яд и ожоги.'),
  // Пустыня и море
  ItemDef(id: 'giant_core', name: 'Сердце исполина', kind: ItemKind.material, price: 500, icon: '🪨', sprite: 'gem_yellow',
      rarity: Rarity.epic, desc: 'Камень, в котором ещё бьётся сила песчаного исполина.'),
  ItemDef(id: 'kraken_ink', name: 'Чернила кракена', kind: ItemKind.material, price: 600, icon: '🦑', sprite: 'gem_purple',
      rarity: Rarity.epic, desc: 'Густые, переливаются, как ночное море.'),
  ItemDef(id: 'sea_bread', name: 'Морской сухарь', kind: ItemKind.consumable, hp: 20, price: 8, icon: '🍞', sprite: 'bread',
      desc: 'Твёрдый, как доска. +20 здоровья.'),
  ItemDef(id: 'giant_hammer', name: 'Молот исполина', kind: ItemKind.weapon, atk: 27, price: 3600, icon: '🔨', sprite: 'hammer',
      rarity: Rarity.legendary, element: 'earth', desc: 'Каменный молот с сердцем исполина. Враги вязнут после удара.'),
  ItemDef(id: 'tide_staff', name: 'Посох прилива', kind: ItemKind.weapon, atk: 5, magic: 23, mp: 15, price: 3800, icon: '🪄',
      sprite: 'staff', rarity: Rarity.legendary, element: 'water', desc: 'Посох с чернилами кракена. Пахнет морем.'),
  ItemDef(id: 'captain_coat', name: 'Капитанский камзол', kind: ItemKind.armor, def: 12, mres: 10, hp: 25, price: 2800,
      icon: '🧥', sprite: 'armor', rarity: Rarity.epic, desc: 'Подарок капитана «Морской ласточки».'),
  ItemDef(id: 'ship_ticket', name: 'Билет на корабль', kind: ItemKind.key, icon: '🎫', sprite: 'scroll',
      desc: 'Место на «Морской ласточке» до порта Зант.'),
  ItemDef(id: 'bone_whistle', name: 'Костяной свисток', kind: ItemKind.key, price: 120, icon: '📯', sprite: 'key',
      desc: 'Свисни — и питомец прибежит.'),
  // Великий лес и Миллис
  ItemDef(id: 'bear_pelt', name: 'Медвежья шкура', kind: ItemKind.material, price: 60, icon: '🐻', sprite: 'pelt',
      desc: 'Тёплая и толстая. Кузнецы делают из неё куртки.'),
  ItemDef(id: 'beast_fang', name: 'Клык Святого леса', kind: ItemKind.material, price: 300, icon: '🦷', sprite: 'gem_green',
      rarity: Rarity.rare, desc: 'Подарок народа Дольдиа. Острый, как их когти.'),
  ItemDef(id: 'holy_fur', name: 'Шерсть Святого Зверя', kind: ItemKind.material, price: 900, icon: '✨', sprite: 'gem_yellow',
      rarity: Rarity.epic, desc: 'Светится мягким светом. Говорят, хранит от зла.'),
  ItemDef(id: 'frog_crown', name: 'Корона жабьего короля', kind: ItemKind.accessory, magic: 6, mres: 8, mp: 10, price: 1400,
      icon: '👑', sprite: 'ring', rarity: Rarity.epic, desc: 'Склизкая, но магию усиливает отлично.'),
  ItemDef(id: 'doldia_charm', name: 'Оберег Дольдиа', kind: ItemKind.accessory, def: 4, mres: 6, hp: 20, price: 900,
      icon: '📿', sprite: 'amulet', rarity: Rarity.rare, desc: 'Вождь Густав дарит его друзьям звериного народа.'),
  ItemDef(id: 'bear_coat', name: 'Медвежья куртка', kind: ItemKind.armor, def: 14, hp: 30, price: 1600, icon: '🧥',
      sprite: 'armor', rarity: Rarity.rare, desc: 'Тяжёлая, тёплая, пахнет лесом.'),
  ItemDef(id: 'fang_blade', name: 'Клинок-клык', kind: ItemKind.weapon, atk: 29, price: 4200, icon: '🗡', sprite: 'katana',
      rarity: Rarity.legendary, element: 'wind', desc: 'Клинок с клыком Святого леса. Режет быстрее ветра.'),
  ItemDef(id: 'holy_robe', name: 'Мантия Святого Зверя', kind: ItemKind.armor, def: 11, mres: 16, mp: 20, hp: 20, price: 4000,
      icon: '🥋', sprite: 'armor', rarity: Rarity.legendary, desc: 'Сшита с шерстью Святого Зверя. Магия отскакивает.'),
  ItemDef(id: 'white_bread', name: 'Белый хлеб Миллиса', kind: ItemKind.consumable, hp: 45, price: 18, icon: '🥖',
      sprite: 'bread', desc: 'Мягкий, как облако. +45 здоровья.'),
  ItemDef(id: 'holy_water', name: 'Святая вода', kind: ItemKind.consumable, hp: 70, cures: true, price: 90, icon: '💧',
      sprite: 'mana_water', rarity: Rarity.fine, desc: 'Освящена в соборе Миллишиона. +70 здоровья, снимает яд.'),
  ItemDef(id: 'search_list', name: 'Список пропавших Фиттоа', kind: ItemKind.key, icon: '📜', sprite: 'letter',
      desc: 'Отряд Пола ищет беженцев. Твоё имя вычеркнуто — ты жив.'),
  // Королевство Драконов и Асура
  ItemDef(id: 'dragon_scale', name: 'Драконья чешуя', kind: ItemKind.material, price: 160, icon: '🐉', sprite: 'gem_red',
      rarity: Rarity.fine, desc: 'Горячая на ощупь. Не горит даже в кузнечном горне.'),
  ItemDef(id: 'tengu_fan', name: 'Веер тэнгу', kind: ItemKind.accessory, magic: 9, mres: 7, mp: 15, price: 2600, icon: '🪭',
      sprite: 'staff', rarity: Rarity.epic, desc: 'Взмах — и поднимается горный ветер.'),
  ItemDef(id: 'dragon_mail', name: 'Драконья кольчуга', kind: ItemKind.armor, def: 19, mres: 9, hp: 35, price: 5200, icon: '🛡',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'Чешуя красных дракончиков на серебряной сетке.'),
  ItemDef(id: 'superd_fang', name: 'Клык супердов', kind: ItemKind.accessory, atk: 5, def: 4, hp: 20, price: 2000, icon: '🦷',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Прощальный подарок Руйерда. «Воин не бросает товарища».'),
  ItemDef(id: 'eris_letter', name: 'Письмо Эрис', kind: ItemKind.key, icon: '✉', sprite: 'letter',
      desc: 'Короткое письмо крупным упрямым почерком. Перечитывать больно и нужно.'),
  ItemDef(id: 'champion_belt', name: 'Пояс чемпиона', kind: ItemKind.accessory, atk: 6, def: 6, hp: 40, price: 4000,
      icon: '🏆', sprite: 'ring', rarity: Rarity.legendary, desc: 'Золотой пояс чемпиона арены. Тяжёлый и очень блестящий.'),
  // Север
  ItemDef(id: 'frost_crystal', name: 'Кристалл вечной мерзлоты', kind: ItemKind.material, price: 700, icon: '❄', sprite: 'gem_purple',
      rarity: Rarity.epic, desc: 'Не тает даже в горне. Холодит руку через перчатку.'),
  ItemDef(id: 'fur_cloak', name: 'Меховой плащ севера', kind: ItemKind.armor, def: 16, mres: 12, hp: 35, price: 4400, icon: '🧥',
      sprite: 'armor', rarity: Rarity.epic, desc: 'Медвежий мех и кристалл мерзлоты в застёжке. Не страшна никакая вьюга.'),
  ItemDef(id: 'frost_staff', name: 'Посох вечной зимы', kind: ItemKind.weapon, atk: 9, magic: 30, mp: 25, price: 5600, icon: '🪄',
      sprite: 'staff', rarity: Rarity.legendary, element: 'water', desc: 'Посох с сердцем духа мерзлоты. Вода в нём сразу становится льдом.'),
  ItemDef(id: 'hot_soup', name: 'Горячий северный суп', kind: ItemKind.consumable, hp: 60, mp: 10, price: 30, icon: '🍲',
      sprite: 'gourd', desc: 'Согревает до кончиков пальцев. +60 здоровья, +10 маны.'),
  ItemDef(id: 'ranoa_letter', name: 'Письмо из Раноа', kind: ItemKind.key, icon: '✉', sprite: 'letter',
      desc: 'Приглашение в Магический университет Раноа. Печать — сова на раскрытой книге.'),
  // Алхимия
  ItemDef(id: 'hi_potion', name: 'Сильное зелье', kind: ItemKind.consumable, hp: 120, price: 120, icon: '🧪', sprite: 'potion',
      rarity: Rarity.fine, desc: 'Сварено алхимиком. +120 здоровья.'),
  ItemDef(id: 'mana_brew', name: 'Отвар маны', kind: ItemKind.consumable, mp: 45, price: 110, icon: '🫙', sprite: 'mana_water',
      rarity: Rarity.fine, desc: 'Горький, но голова проясняется. +45 маны.'),
  ItemDef(id: 'panacea', name: 'Панацея', kind: ItemKind.consumable, hp: 60, cures: true, price: 160, icon: '💊', sprite: 'potion',
      rarity: Rarity.rare, desc: 'Снимает яд и любые недуги, +60 здоровья.'),
  ItemDef(id: 'elixir', name: 'Эликсир', kind: ItemKind.consumable, hp: 220, mp: 70, cures: true, price: 600, icon: '⚗',
      sprite: 'potion', rarity: Rarity.epic, desc: 'Вершина алхимии. Возвращает почти всё.'),
  // Инструменты и подарки
  ItemDef(id: 'rod', name: 'Удочка', kind: ItemKind.key, price: 60, icon: '🎣', sprite: 'rod',
      desc: 'Нужна, чтобы рыбачить у реки и пруда.'),
  ItemDef(id: 'pickaxe', name: 'Кирка', kind: ItemKind.key, price: 90, icon: '⛏', sprite: 'hammer',
      desc: 'Нужна, чтобы добывать руду в шахте.'),
  ItemDef(id: 'ribbon', name: 'Алая лента', kind: ItemKind.key, price: 150, icon: '🎀', sprite: 'gem_red', rarity: Rarity.fine,
      desc: 'Шёлковая лента для волос. Подарок?'),
  ItemDef(id: 'toy_sword', name: 'Расписной меч', kind: ItemKind.key, price: 180, icon: '🗡', sprite: 'wood_sword',
      rarity: Rarity.fine, desc: 'Деревянный меч с золотой росписью. Для тех, кто любит драться.'),
  ItemDef(id: 'poem_book', name: 'Сборник стихов', kind: ItemKind.key, price: 120, icon: '📖', sprite: 'book',
      desc: 'Стихи о рыцарях и принцессах.'),
  // Ключевые
  ItemDef(id: 'letter_rudeus', name: 'Письмо Рудеуса', kind: ItemKind.key, icon: '✉', sprite: 'letter',
      desc: 'Рудеус зовёт тебя в поместье Бореас.'),
  ItemDef(id: 'manor_pass', name: 'Пропуск в поместье', kind: ItemKind.key, icon: '🪪', sprite: 'key', rarity: Rarity.fine,
      desc: 'Печать Бореасов. Стража пропускает тебя к поместью.'),
  ItemDef(id: 'letter_roa', name: 'Письмо из Роа', kind: ItemKind.key, icon: '✉', sprite: 'letter',
      desc: 'Письмо гильдии старосте Буэны.'),
  ItemDef(id: 'guild_card', name: 'Карточка гильдии', kind: ItemKind.key, icon: '🪪', sprite: 'scroll',
      desc: 'Карточка авантюриста. Ранг написан в углу.'),
  ItemDef(id: 'roxy_gift', name: 'Подарок наставницы', kind: ItemKind.key, icon: '🎁', sprite: 'bag', rarity: Rarity.rare,
      desc: 'Подарок, который Рокси оставила тебе на прощание.'),
  // Книги
  ItemDef(id: 'book_magic', name: 'Учебник магии', kind: ItemKind.book, icon: '📘', sprite: 'book',
      desc: 'Основы магии атаки и исцеления.'),
  ItemDef(id: 'book_demon', name: 'Язык Бога Демонов', kind: ItemKind.book, icon: '📕', sprite: 'book',
      desc: 'Самоучитель языка демонов от Рокси.'),
  ItemDef(id: 'book_beast', name: 'Язык Бога Зверей', kind: ItemKind.book, price: 200, icon: '📗', sprite: 'book',
      desc: 'Разговорник звериного народа.'),
  ItemDef(id: 'book_races', name: 'Расы мира', kind: ItemKind.book, price: 80, icon: '📙', sprite: 'book',
      desc: 'Энциклопедия рас Центрального континента.'),
  // Сборка 13: элиты и Забытая башня магов
  ItemDef(id: 'elite_core', name: 'Ядро элиты', kind: ItemKind.material, price: 320, icon: '💠', sprite: 'gem_purple',
      rarity: Rarity.rare, desc: 'Сгусток силы элитного монстра. Дорого стоит у торговцев и нужен кузнецам.'),
  ItemDef(id: 'archmage_staff', name: 'Посох безумного архимага', kind: ItemKind.weapon, magic: 30, atk: 4, price: 0,
      icon: '🪄', sprite: 'staff', rarity: Rarity.legendary,
      desc: 'Сила посоха: заклинания на 10% сильнее. Часть сета «Архимаг».'),
  ItemDef(id: 'archmage_robe', name: 'Мантия архимага', kind: ItemKind.armor, def: 12, mres: 20, hp: 20, price: 0, icon: '🥻',
      sprite: 'armor', rarity: Rarity.epic, desc: 'Расшита рунами всех стихий. Часть сета «Архимаг».'),
  ItemDef(id: 'archmage_eye', name: 'Око архимага', kind: ItemKind.accessory, magic: 6, mp: 15, price: 0, icon: '👁',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Видит потоки маны. Часть сета «Архимаг».'),
  ItemDef(id: 'tower_blade', name: 'Клинок хранителя башни', kind: ItemKind.weapon, atk: 34, price: 0, icon: '🗡',
      sprite: 'katana', rarity: Rarity.epic, desc: 'Вампиризм: лечит владельца на 15% нанесённого урона.'),
  // глава 14: Асура
  ItemDef(id: 'perugius_brooch', name: 'Брошь Перугиуса', kind: ItemKind.accessory, mres: 10, mp: 25, price: 0, icon: '📿',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Знак расположения Повелителя Драконов. Фамильяры узнают её владельца.'),
  ItemDef(id: 'notos_blade', name: 'Клинок Нотосов', kind: ItemKind.weapon, atk: 38, price: 0, icon: '🗡', sprite: 'katana',
      rarity: Rarity.epic, desc: 'Семейный меч Нотос Грейратов. Люк отдал его в знак долга. Бьёт первым.'),
  ItemDef(id: 'north_fang', name: 'Клык Северного императора', kind: ItemKind.weapon, atk: 41, price: 0, icon: '🗡', sprite: 'katana',
      rarity: Rarity.legendary, desc: 'Странный изогнутый клинок Обера Корвина. Отравляет.'),
  ItemDef(id: 'isolde_charm', name: 'Оберег Изольды', kind: ItemKind.accessory, def: 6, mres: 6, hp: 20, price: 0, icon: '💧',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Королева Воды отдала его со словами: «Бабушка бы хотела, чтобы он служил живым».'),
  ItemDef(id: 'asura_guard_sword', name: 'Меч гвардии Асуры', kind: ItemKind.weapon, atk: 36, price: 12000, icon: '⚔',
      sprite: 'iron_sword', rarity: Rarity.rare, desc: 'Клинок королевской гвардии. Часть сета «Гвардия Асуры».'),
  ItemDef(id: 'asura_guard_mail', name: 'Доспех гвардии Асуры', kind: ItemKind.armor, def: 24, mres: 8, price: 12500, icon: '🛡',
      sprite: 'armor', rarity: Rarity.rare, desc: 'Белая сталь с гербом Асуры. Часть сета «Гвардия Асуры».'),
  ItemDef(id: 'ariel_seal', name: 'Печать Ариэль', kind: ItemKind.accessory, def: 4, mres: 6, hp: 40, price: 0, icon: '👑',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Личная печать будущей королевы. Часть сета «Гвардия Асуры».'),
  ItemDef(id: 'darius_ledger', name: 'Гроссбух Дариуса', kind: ItemKind.key, icon: '📕', sprite: 'book',
      desc: 'Записи о продаже людей и подложных письмах против дома Бореас. Подпись Дариуса — на каждой странице.'),

  ItemDef(id: 'paul_letter', name: 'Письмо Пола', kind: ItemKind.key, icon: '✉', sprite: 'book',
      desc: '«Если вы читаете это — значит, я вас нашёл. Или вы — меня». Неровный почерк, пятна от песка.'),

  // глава 15
  ItemDef(id: 'atofe_gauntlet', name: 'Перчатка Атофе', kind: ItemKind.accessory, atk: 6, def: 4, price: 0, icon: '🧤',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Атофе сняла её с руки: «Носи. Кто бьёт в ней — бьёт как я!»'),
  ItemDef(id: 'stone_heart', name: 'Каменное сердце', kind: ItemKind.accessory, hp: 45, def: 3, price: 0, icon: '🪨',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Подарок каменной деревни. Тяжёлое и тёплое — как обещание.'),

  // глава 16
  ItemDef(id: 'sokas_grass', name: 'Трава сокас', kind: ItemKind.key, icon: '🌿', sprite: 'herb',
      desc: 'Растёт только в темноте. Лекарство от болезни, что косит супердов.'),
  ItemDef(id: 'king_dragon_shard', name: 'Осколок Меча Короля Драконов', kind: ItemKind.accessory, atk: 8, def: 3, price: 0,
      icon: '🗡', sprite: 'amulet', rarity: Rarity.legendary,
      desc: 'Осколок проклятого меча Александра. Тяжёлый, как сама земля.'),
  ItemDef(id: 'gal_sword', name: 'Меч Галла Фариона', kind: ItemKind.weapon, atk: 50, price: 0, icon: '⚔', sprite: 'katana',
      rarity: Rarity.legendary, desc: 'Меч бывшего Бога Меча. Он отдал его ученице, которая его победила.'),
  ItemDef(id: 'pine_blade', name: 'Клинок из Иреля', kind: ItemKind.weapon, atk: 42, price: 16000, icon: '⚔',
      sprite: 'iron_sword', rarity: Rarity.epic, desc: 'Северная сталь, закалённая в смоле. Лучший меч, что продают в Бихейриле.'),
  ItemDef(id: 'ranger_mail', name: 'Доспех лесного стража', kind: ItemKind.armor, def: 28, mres: 10, price: 16500, icon: '🛡',
      sprite: 'armor', rarity: Rarity.epic, desc: 'Кольчуга под зелёным плащом. Не звенит в лесу.'),
  ItemDef(id: 'pine_staff', name: 'Посох из сердца сосны', kind: ItemKind.weapon, magic: 30, price: 15000, icon: '🪄',
      sprite: 'staff', rarity: Rarity.epic, element: 'earth', desc: 'Посох друидов Бихейрила. Земля его слушает.'),
  ItemDef(id: 'superd_charm', name: 'Оберег супердов', kind: ItemKind.accessory, hp: 60, def: 4, mres: 4, price: 0, icon: '📿',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Зелёная бусина на шнурке. Суперды дарят такие только своим.'),

  // награды побочных заданий после главы 14
  ItemDef(id: 'merc_badge', name: 'Значок наёмников', kind: ItemKind.accessory, atk: 3, def: 2, mres: 2, price: 0, icon: '🐾',
      sprite: 'amulet', rarity: Rarity.rare, desc: 'Первый значок отряда Линии и Пурсены. На нём — то ли кошка, то ли собака.'),
  ItemDef(id: 'lenora_brooch', name: 'Брошь из Фиттоа', kind: ItemKind.accessory, hp: 30, mres: 5, price: 0, icon: '🌾',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Брошь в виде колоса — герб старой Фиттоа. Тёплая, как дом.'),
  ItemDef(id: 'euclid_ring', name: 'Кольцо Эвклида', kind: ItemKind.accessory, atk: 4, mp: 10, price: 0, icon: '💍',
      sprite: 'ring', rarity: Rarity.rare, desc: 'Кольцо графского дома. Пограничная стража узнаёт его издалека.'),
  ItemDef(id: 'necross_banner', name: 'Знамя Некросса', kind: ItemKind.accessory, atk: 5, def: 5, price: 0, icon: '🏴',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Чёрное знамя Атофе, свёрнутое до размера платка. Рыцари идут за ним в огонь.'),
  ItemDef(id: 'timo_notes', name: 'Записи Тимо', kind: ItemKind.book, icon: '📓', sprite: 'book',
      desc: 'Конспект студента о рунах. Читать раз в день — понемногу растёт магия.'),

  // легенды
  ItemDef(id: 'badigadi_crown', name: 'Корона Бадигади', kind: ItemKind.accessory, hp: 50, atk: 4, def: 4, price: 0, icon: '👑',
      sprite: 'helmet', rarity: Rarity.legendary, desc: 'Старая корона короля демонов. Немного погнута. Бадигади часто на неё садился.'),
  ItemDef(id: 'immortal_plate', name: 'Нагрудник Атофе', kind: ItemKind.armor, def: 34, hp: 60, price: 0, icon: '🛡',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'Чёрный нагрудник Бессмертной Королевы. Вмятин больше, чем ровных мест.'),
  ItemDef(id: 'abyss_ring', name: 'Кольцо десятого этажа', kind: ItemKind.accessory, atk: 5, magic: 5, mp: 15, price: 0, icon: '💍',
      sprite: 'ring', rarity: Rarity.epic, desc: 'Найдено у костра на десятом этаже Бездны. Холодное, но не остывает.'),
  ItemDef(id: 'abyss_mantle', name: 'Мантия Бездны', kind: ItemKind.armor, def: 30, mres: 16, hp: 50, price: 0, icon: '🧥',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'Соткана из темноты двадцатого этажа. Удары в ней тонут.'),
  ItemDef(id: 'abyss_heart', name: 'Сердце Бездны', kind: ItemKind.accessory, hp: 80, atk: 8, magic: 8, def: 6, mres: 6, price: 0,
      icon: '🖤', sprite: 'amulet', rarity: Rarity.legendary, desc: 'Тридцатый этаж. Оно бьётся в такт твоим шагам.'),
  ItemDef(id: 'gauntlet_ribbon', name: 'Лента череды', kind: ItemKind.accessory, hp: 30, atk: 3, def: 3, price: 0, icon: '🎗',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Пять узлов — пять побед подряд. Малая череда арены.'),
  ItemDef(id: 'gauntlet_crown', name: 'Венок чемпиона череды', kind: ItemKind.accessory, hp: 60, atk: 6, magic: 6, price: 0, icon: '🏵',
      sprite: 'helmet', rarity: Rarity.legendary, desc: 'Дают тому, кто прошёл Большую череду. Трибуны помнят.'),
  ItemDef(id: 'mirror_shard', name: 'Осколок зеркала арены', kind: ItemKind.accessory, atk: 9, magic: 9, def: 5, mres: 5, price: 0,
      icon: '🪞', sprite: 'amulet', rarity: Rarity.legendary, desc: 'В нём улыбается тот, кого ты победил. То есть ты.'),
  ItemDef(id: 'tyrant_scale', name: 'Чешуя Тирана', kind: ItemKind.armor, def: 32, mres: 8, hp: 40, price: 0, icon: '🦖',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'Каменная чешуя древнего ящера. Тяжёлая, но меч её не берёт.'),
  ItemDef(id: 'frost_antler', name: 'Рога из инея', kind: ItemKind.accessory, magic: 10, mres: 10, mp: 20, price: 0, icon: '❄',
      sprite: 'helmet', rarity: Rarity.legendary, desc: 'Ледяные рога, которые не тают. Магия рядом с ними звенит.'),
  ItemDef(id: 'stag_crown', name: 'Венец Владыки', kind: ItemKind.accessory, hp: 50, mres: 8, price: 0, icon: '🦌',
      sprite: 'helmet', rarity: Rarity.legendary, desc: 'Живые ветви, сплетённые в венец. Тёплые на ощупь.'),
  ItemDef(id: 'yeti_pelt', name: 'Шкура Белого Ужаса', kind: ItemKind.armor, def: 26, mres: 12, hp: 30, price: 0, icon: '🐻',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'В ней не холодно даже в метель. И страшно — тем, кто смотрит.'),
  ItemDef(id: 'worm_tooth', name: 'Зуб Левиафана', kind: ItemKind.weapon, atk: 44, price: 0, icon: '🦷', sprite: 'katana',
      rarity: Rarity.legendary, desc: 'Клинок из зуба песчаного червя. Пробивает любую броню.'),
  ItemDef(id: 'headless_cloak', name: 'Плащ Безголового', kind: ItemKind.armor, def: 22, mres: 18, price: 0, icon: '🧥',
      sprite: 'armor', rarity: Rarity.legendary, desc: 'Плащ казнённого гвардейца. Он ушёл с миром — вы его выслушали.'),
  ItemDef(id: 'lich_phylactery', name: 'Филактерия лича', kind: ItemKind.accessory, magic: 10, mp: 30, price: 0, icon: '💀',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Пустой кристалл, в котором тысячу лет пряталась чужая жизнь. Теперь — сила магии.'),

  // награды личных заданий
  ItemDef(id: 'ruijerd_rattle', name: 'Погремушка Руйерда', kind: ItemKind.accessory, def: 3, mres: 3, hp: 20, price: 0, icon: '🪇',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Орехи в старой кости. Тот, кто её вырезал, бережёт чужих детей.'),
  ItemDef(id: 'kalman_belt', name: 'Пояс Кальмана', kind: ItemKind.accessory, atk: 8, def: 6, hp: 40, price: 0, icon: '🥋',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'В нём Северный бог перестал быть богом — и начал ждать сына.'),
  ItemDef(id: 'eris_ribbon', name: 'Лента Святилища Меча', kind: ItemKind.accessory, atk: 6, hp: 25, price: 0, icon: '🎀',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Её носят Короли Меча. Эрис отдала свою — тебе.'),
  ItemDef(id: 'miko_gloves', name: 'Перчатки Мико', kind: ItemKind.accessory, atk: 5, def: 3, price: 0, icon: '🧤',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Сшиты из ткани древней куклы. Руки кажутся сильнее.'),
  ItemDef(id: 'fitz_glasses', name: 'Очки Фитца', kind: ItemKind.accessory, mres: 8, mp: 10, price: 0, icon: '🕶',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Сквозь них видно, как течёт мана.'),
  ItemDef(id: 'roxy_hat', name: 'Шляпа Рокси', kind: ItemKind.accessory, magic: 6, mp: 15, price: 0, icon: '🎩',
      sprite: 'helmet', rarity: Rarity.epic, desc: 'Старая шляпа мага воды. Приносит удачу.'),
  ItemDef(id: 'greyrat_crest', name: 'Герб Грейратов', kind: ItemKind.accessory, atk: 4, def: 4, hp: 30, price: 0, icon: '🛡',
      sprite: 'amulet', rarity: Rarity.legendary, desc: 'Его носил дед. Потом — Пол. Теперь — ты.'),
  ItemDef(id: 'dwarf_hammer', name: 'Гномий молот Талханда', kind: ItemKind.weapon, atk: 40, price: 0, icon: '🔨',
      sprite: 'hammer', rarity: Rarity.legendary, desc: 'Тяжёлый удар: каждый удар сбивает стойку. Руны в рукояти.'),
  ItemDef(id: 'ancient_doll', name: 'Древняя кукла', kind: ItemKind.key, icon: '🪆', sprite: 'gem_yellow',
      desc: 'Потрескавшаяся фигурка с тонкими рунами внутри. Заноба будет в восторге.'),
  ItemDef(id: 'tower_note', name: 'Записка из башни', kind: ItemKind.key, icon: '📜', sprite: 'scroll',
      desc: '«Огонь будит, вода гасит, ветер уносит. Сначала разбуди, потом погаси, потом отпусти». Почерк безумный.'),
  // Глава 13: Бог Драконов
  ItemDef(id: 'hitogami_charm', name: 'Амулет из сна', kind: ItemKind.accessory, atk: 4, magic: 4, mres: 4, price: 0, icon: '🔮',
      sprite: 'amulet', rarity: Rarity.epic, desc: 'Ты проснулся, сжимая его в руке. Тёплый. Слишком тёплый.'),
  ItemDef(id: 'orsted_bracelet', name: 'Браслет Бога Драконов', kind: ItemKind.accessory, hp: 30, def: 4, mres: 8, price: 0,
      icon: '📿', sprite: 'ring', rarity: Rarity.legendary,
      desc: 'Подарок Орстеда. Глушит его проклятие — рядом с ним больше не хочется бежать.'),
  ItemDef(id: 'magic_armor', name: 'Магический доспех', kind: ItemKind.key, icon: '🤖', sprite: 'armor', rarity: Rarity.legendary,
      desc: 'Версия первая. Камень, манатит и руны Клиффа. В бою — кнопка «Доспех» у героя и Рудеуса.'),
  ItemDef(id: 'apostle_note', name: 'Записка апостола', kind: ItemKind.key, icon: '📜', sprite: 'scroll',
      desc: '«Помочь близнецам убить Бога Драконов. Потом — нож в спину». Почерк дрожит, как у человека, который это записал во сне.'),
  ItemDef(id: 'orsted_letter', name: 'Письмо Орстеда', kind: ItemKind.key, icon: '✉', sprite: 'scroll',
      desc: 'Для Ариэль Анемой Асуры. Запечатано знаком дракона.'),
  ItemDef(id: 'zenith_scarf', name: 'Шарф от Зенит', kind: ItemKind.accessory, hp: 25, def: 3, mres: 3, price: 0, icon: '🧣',
      sprite: 'armor', rarity: Rarity.epic, desc: 'Зенит связала два одинаковых. Петли неровные. Самый тёплый шарф на свете.'),
  ItemDef(id: 'eris_blade', name: 'Клинок Королевы Меча', kind: ItemKind.key, atk: 40, price: 0, icon: '⚔', sprite: 'katana',
      rarity: Rarity.legendary, desc: 'Меч Эрис из Святилища Меча. Она не даёт его даже подержать.'),
  ItemDef(id: 'sanctum_garb', name: 'Одежда Святилища Меча', kind: ItemKind.key, def: 18, hp: 40, price: 0, icon: '🥋',
      sprite: 'armor', rarity: Rarity.epic, desc: 'Простая, без лишнего. Как и её хозяйка.'),
  ItemDef(id: 'zanoba_figure_twins', name: 'Фигурка «Близнецы»', kind: ItemKind.key, icon: '🗿', sprite: 'gem_yellow',
      rarity: Rarity.epic, desc: 'Заноба вырезал вас обоих. Нос у Рудеуса почему-то больше. Заноба клянётся, что так и есть.'),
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


/// Сокровища для коллекции: достаточно однажды получить.
const List<String> treasureIds = [
  'golden_fish', 'leader_fang', 'flame_core', 'guardian_steel', 'giant_core', 'kraken_ink', 'frog_crown', 'beast_fang',
  'holy_fur', 'tengu_fan', 'dragon_scale', 'superd_pendant',
];

/// Сравнение вещи с тем, что сейчас надето в том же слоте: «↑ атака +3 · ↓ защита −2».
/// Пустая строка — вещь не надевается. «надето» — это она и есть.
String compareGear(ItemDef d, {String? weapon, String? armor, String? accessory}) {
  if (!d.equippable) return '';
  final curId = switch (d.kind) {
    ItemKind.weapon => weapon,
    ItemKind.armor => armor,
    _ => accessory,
  };
  if (curId == d.id) return 'надето';
  final cur = curId == null ? null : itemById[curId];
  final diffs = <(String, int)>[
    ('атака', effAtk(d) - (cur == null ? 0 : effAtk(cur))),
    ('защита', effDef(d) - (cur == null ? 0 : effDef(cur))),
    ('от магии', effMres(d) - (cur == null ? 0 : effMres(cur))),
    ('сила магии', effMagic(d) - (cur == null ? 0 : effMagic(cur))),
    ('мана', d.mp - (cur?.mp ?? 0)),
    ('здоровье', d.hp - (cur?.hp ?? 0)),
  ].where((x) => x.$2 != 0).toList();
  if (diffs.isEmpty) return cur == null ? '' : 'как надетое';
  return diffs.map((x) => x.$2 > 0 ? '↑ ${x.$1} +${x.$2}' : '↓ ${x.$1} −${-x.$2}').join(' · ');
}

/// Вещь в целом лучше надетой (сумма прибавок больше нуля).
bool gearIsBetter(ItemDef d, {String? weapon, String? armor, String? accessory}) {
  if (!d.equippable) return false;
  final curId = switch (d.kind) {
    ItemKind.weapon => weapon,
    ItemKind.armor => armor,
    _ => accessory,
  };
  if (curId == d.id) return false;
  final cur = curId == null ? null : itemById[curId];
  int score(ItemDef? i) => i == null ? 0 : effAtk(i) * 2 + effDef(i) * 2 + effMres(i) + effMagic(i) * 2 + i.mp ~/ 3 + i.hp ~/ 5;
  return score(d) > score(cur);
}

/// Насколько вещь полезна бойцу: мечнику важна атака, магу — сила магии, остальным всё понемногу.
/// [str]/[intel] — сила и интеллект владельца.
double gearScore(ItemDef? i, {required int str, required int intel}) {
  if (i == null) return 0;
  final mage = intel > str * 1.3, fighter = str > intel * 1.3;
  final wAtk = mage ? 0.5 : (fighter ? 2.2 : 1.5), wMag = fighter ? 0.4 : (mage ? 2.2 : 1.5);
  return effAtk(i) * wAtk +
      effMagic(i) * wMag +
      effDef(i) * 1.8 +
      effMres(i) * 1.2 +
      i.mp / (fighter ? 8 : 3) +
      i.hp / 5 +
      (traitOf(i.id) != null ? 3 : 0);
}
