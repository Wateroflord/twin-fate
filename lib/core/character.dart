/// Лист персонажа: статы, уровень, ранги магии и меча, снаряжение.
library;

import 'items.dart';
import 'magic.dart';
import 'ranks.dart';
import 'sword.dart';

enum Stat {
  str('Сила', 'урон оружием'),
  agi('Ловкость', 'кто ходит первым, уклонение, побег'),
  vit('Выносливость', 'здоровье и защита'),
  intel('Интеллект', 'сила заклинаний'),
  ctrl('Контроль маны', 'мана и каст без слов'),
  cha('Харизма', 'разговоры, цены, убеждение');

  const Stat(this.title, this.hint);
  final String title;
  final String hint;
}

class CharacterSheet {
  CharacterSheet({
    required this.id,
    required this.name,
    this.sprite = 'hero',
    this.level = 1,
    this.xp = 0,
    this.statPoints = 0,
    Map<Stat, int>? stats,
    this.hp = -1,
    this.mp = -1,
    this.manaBonus = 0,
    Map<MagicElement, int>? magicXp,
    Map<SwordSchool, int>? swordXp,
    Map<String, int>? certs,
    Map<String, int>? spellUses,
    Set<String>? silent,
    this.silentTalent = false,
    this.allSilent = false,
    this.weapon,
    this.armor,
    this.accessory,
    Set<String>? perks,
    this.perkPoints = 0,
  })  : perks = perks ?? {},
        stats = stats ?? {for (final s in Stat.values) s: 3},
        magicXp = magicXp ?? {},
        swordXp = swordXp ?? {},
        certs = certs ?? {},
        spellUses = spellUses ?? {},
        silent = silent ?? {} {
    if (hp < 0) hp = maxHp;
    if (mp < 0) mp = maxMp;
  }

  final String id;
  String name;
  String sprite;
  int level;
  int xp;
  int statPoints;
  final Map<Stat, int> stats;
  int hp;
  int mp;

  /// Прибавка к максимуму маны от тренировок (в детстве мана растёт, если её тратить).
  int manaBonus;

  /// Опыт по стихиям. Нет ключа — стихия не изучена.
  final Map<MagicElement, int> magicXp;

  /// Опыт по школам меча. Нет ключа — школа не изучена.
  final Map<SwordSchool, int> swordXp;

  /// Сданные экзамены: 'water' → 3 (Святой).
  final Map<String, int> certs;

  /// Сколько раз заклинание читалось вслух (нужно, чтобы научиться без слов).
  final Map<String, int> spellUses;

  /// Заклинания, которые получаются без слов.
  final Set<String> silent;

  /// Чутьё к касту без слов (тренировка маны с младенчества) — учится намного быстрее.
  bool silentTalent;

  /// Колдует всё без слов (как Рудеус).
  bool allSilent;

  String? weapon;
  String? armor;
  String? accessory;

  /// Взятые таланты (core/perks.dart) и свободные очки талантов.
  final Set<String> perks;
  int perkPoints;

  bool hasPerk(String id) => perks.contains(id);

  int stat(Stat s) => stats[s] ?? 0;

  ItemDef? get _w => weapon == null ? null : itemById[weapon];
  ItemDef? get _a => armor == null ? null : itemById[armor];
  ItemDef? get _x => accessory == null ? null : itemById[accessory];

  int _eq(int Function(ItemDef) f) => [_w, _a, _x].whereType<ItemDef>().fold(0, (a, b) => a + f(b));

  /// Надетые сеты: сет → сколько предметов (только если 2 и больше).
  Map<GearSet, int> get activeSets {
    final eq = [weapon, armor, accessory];
    return {
      for (final g in gearSets)
        if (setPieces(g, eq) >= 2) g: setPieces(g, eq),
    };
  }

  int _set(int Function(GearSet) f) => activeSets.keys.fold(0, (a, g) => a + f(g));

  /// Полный сет (3 предмета) — его особое свойство работает в бою.
  bool hasSet(String id) => activeSets.entries.any((e) => e.key.id == id && e.value >= 3);

  /// Путь героя (с 10-го уровня): 'sword', 'mage', 'guard', 'rogue' или null.
  String? get heroClass {
    for (final c in const ['sword', 'mage', 'guard', 'rogue']) {
      if (hasPerk('class_$c')) return c;
    }
    return null;
  }

  /// Путь усилен на 20-м уровне.
  bool get classTier2 => heroClass != null && hasPerk('class2_$heroClass');

  /// Мастер пути — второй шаг пути на 30-м уровне.
  bool get classTier3 => heroClass != null && hasPerk('class3_$heroClass');

  double _cls(String c, double t1, double t2, double t3) =>
      heroClass != c ? 1.0 : (classTier3 ? t3 : (classTier2 ? t2 : t1));

  int get maxHp {
    final base = 16 + stat(Stat.vit) * 4 + level * 3 + _eq(effHp) + _set((g) => g.hp);
    return ((hasPerk('tough') ? base * 1.15 : base) * _cls('guard', 1.1, 1.2, 1.3)).round();
  }

  int get maxMp {
    final base = 6 + stat(Stat.intel) * 2 + stat(Stat.ctrl) * 2 + manaBonus + level * 2 + _eq((i) => i.mp) + _set((g) => g.mp);
    return hasPerk('mana_well') ? (base * 1.15).round() : base;
  }

  int get attack =>
      ((3 + stat(Stat.str) * 2 + _eq(effAtk) + (hasPerk('grip') ? 2 : 0) + _set((g) => g.atk)) * _cls('sword', 1.12, 1.2, 1.28)).round();
  int get defense =>
      ((stat(Stat.vit) + _eq(effDef) + (hasPerk('stance') ? 2 : 0) + _set((g) => g.def)) * _cls('guard', 1.2, 1.3, 1.4)).round();
  int get magicDefense => stat(Stat.ctrl) + stat(Stat.intel) ~/ 2 + _eq(effMres) + _set((g) => g.mres);
  int get magicPower =>
      ((stat(Stat.intel) * 2 + _eq(effMagic) + (hasPerk('focus') ? 3 : 0) + _set((g) => g.magic)) * _cls('mage', 1.12, 1.2, 1.3)).round();

  /// Ловкость в бою (Ловкач быстрее).
  int get battleAgi => (stat(Stat.agi) * _cls('rogue', 1.25, 1.35, 1.5)).round();

  /// Сколько маны стоит заклинание этому персонажу.
  int costOf(Spell s) {
    var cut = (hasPerk('thrift') ? 1 : 0) + (hasSet('set_scholar') ? 1 : 0);
    if (heroClass == 'mage') cut += classTier3 ? 3 : (classTier2 ? 2 : 1);
    return cut == 0 ? s.mp : (s.mp - cut).clamp(1, 999);
  }

  int magicRank(MagicElement e) => magicXp.containsKey(e) ? rankFor(magicXp[e]!, certs[e.name] ?? 0) : -1;
  int swordRank(SwordSchool s) => swordXp.containsKey(s) ? rankFor(swordXp[s]!, certs[s.name] ?? 0) : -1;

  bool knows(MagicElement e) => magicXp.containsKey(e);

  /// Высший ранг среди школ меча (-1 — меча не знает).
  int get bestSwordRank => SwordSchool.values.map(swordRank).fold(-1, (a, b) => a > b ? a : b);

  /// Боевая аура: доля урона, которую гасит тело мечника (от ранга Среднего и выше).
  double get aura {
    final r = bestSwordRank;
    if (r < 1) return hasPerk('battle_aura') ? 0.1 : 0;
    return (0.05 * r + 0.05 + (hasPerk('battle_aura') ? 0.1 : 0)).clamp(0, 0.45).toDouble();
  }

  List<Spell> get knownSpells =>
      spells.where((s) => knows(s.element) && s.rank <= magicRank(s.element)).toList();

  List<Technique> get knownTechniques => techniques
      .where((t) => t.perk != null ? hasPerk(t.perk!) : swordXp.containsKey(t.school) && t.rank <= swordRank(t.school))
      .toList();

  bool canSilent(Spell s) => allSilent || silent.contains(s.id);

  static int xpForLevel(int level) => 12 + level * level * 8;

  void restore() {
    hp = maxHp;
    mp = maxMp;
  }

  void clampVitals() {
    hp = hp.clamp(0, maxHp);
    mp = mp.clamp(0, maxMp);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'sprite': sprite,
        'level': level,
        'xp': xp,
        'statPoints': statPoints,
        'stats': {for (final e in stats.entries) e.key.name: e.value},
        'hp': hp,
        'mp': mp,
        'manaBonus': manaBonus,
        'magicXp': {for (final e in magicXp.entries) e.key.name: e.value},
        'swordXp': {for (final e in swordXp.entries) e.key.name: e.value},
        'certs': certs,
        'spellUses': spellUses,
        'silent': silent.toList(),
        'silentTalent': silentTalent,
        'allSilent': allSilent,
        'weapon': weapon,
        'armor': armor,
        'accessory': accessory,
        'perks': perks.toList(),
        'perkPoints': perkPoints,
      };

  static CharacterSheet fromJson(Map<String, dynamic> j) {
    Map<String, dynamic> m(String k) => (j[k] as Map?)?.cast<String, dynamic>() ?? {};
    final stats = <Stat, int>{for (final s in Stat.values) s: 3};
    m('stats').forEach((k, v) {
      for (final s in Stat.values) {
        if (s.name == k) stats[s] = (v as num).toInt();
      }
    });
    final magic = <MagicElement, int>{};
    m('magicXp').forEach((k, v) {
      final e = MagicElement.byName(k);
      if (e != null) magic[e] = (v as num).toInt();
    });
    final sword = <SwordSchool, int>{};
    m('swordXp').forEach((k, v) {
      final s = SwordSchool.byName(k);
      if (s != null) sword[s] = (v as num).toInt();
    });
    final c = CharacterSheet(
      id: j['id'] as String? ?? 'hero',
      name: j['name'] as String? ?? 'Герой',
      sprite: j['sprite'] as String? ?? 'hero',
      level: (j['level'] as num?)?.toInt() ?? 1,
      xp: (j['xp'] as num?)?.toInt() ?? 0,
      statPoints: (j['statPoints'] as num?)?.toInt() ?? 0,
      stats: stats,
      hp: (j['hp'] as num?)?.toInt() ?? -1,
      mp: (j['mp'] as num?)?.toInt() ?? -1,
      manaBonus: (j['manaBonus'] as num?)?.toInt() ?? 0,
      magicXp: magic,
      swordXp: sword,
      certs: m('certs').map((k, v) => MapEntry(k, (v as num).toInt())),
      spellUses: m('spellUses').map((k, v) => MapEntry(k, (v as num).toInt())),
      silent: ((j['silent'] as List?) ?? const []).cast<String>().toSet(),
      silentTalent: j['silentTalent'] as bool? ?? false,
      allSilent: j['allSilent'] as bool? ?? false,
      weapon: j['weapon'] as String?,
      armor: j['armor'] as String?,
      accessory: j['accessory'] as String?,
      perks: ((j['perks'] as List?) ?? const []).cast<String>().toSet(),
      // старые сейвы: очки талантов за уже набранные уровни
      perkPoints: (j['perkPoints'] as num?)?.toInt() ?? (((j['level'] as num?)?.toInt() ?? 1) - 1),
    );
    c.clampVitals();
    return c;
  }
}

/// Подбор снаряжения под бойца.
extension GearFit on CharacterSheet {
  String? wornIn(ItemKind slot) => switch (slot) {
        ItemKind.weapon => weapon,
        ItemKind.armor => armor,
        _ => accessory,
      };

  double fit(ItemDef? d) => gearScore(d, str: stat(Stat.str), intel: stat(Stat.intel));

  /// Вещь подходит этому бойцу лучше той, что надета.
  bool betterThanWorn(ItemDef d) {
    if (!d.equippable) return false;
    final cur = wornIn(d.kind);
    return cur != d.id && fit(d) > (cur == null ? 0 : fit(itemById[cur])) + 0.01;
  }
}
