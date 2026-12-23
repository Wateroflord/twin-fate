/// Пошаговый бой в стиле JRPG. Без случайности: исход решают статы, порядок ходов и приёмы.
///
/// Раунд: игрок выбирает действия для всего отряда → все ходят по убыванию Ловкости
/// (Выпад и Клинок света — раньше всех) → заклинания, которые читаются вслух,
/// срабатывают в конце раунда. Каст без слов срабатывает сразу, в свой ход.
library;

import 'dart:math' as math;

import 'character.dart';
import 'enemies.dart';
import 'items.dart';
import 'magic.dart';
import 'signatures.dart';
import 'sword.dart';

class Combatant {
  Combatant._({
    required this.key,
    required this.name,
    required this.sprite,
    required this.isEnemy,
    required this.hp,
    required this.maxHp,
    required this.mp,
    required this.maxMp,
    required this.baseAtk,
    required this.baseDef,
    required this.baseMres,
    required this.baseAgi,
    required this.magicPower,
    this.sheet,
    this.enemy,
    this.aura = 0,
    this.bond = 0,
  });

  /// [bond] — дружба с отрядом (0..3): 1 — +2 к атаке и защите, 2 — +3/+2 и «плечом к плечу» (раз за бой не падает),
  /// 3 — «неразлучны»: +5/+4. Умения спутников тоже сильнее от дружбы.
  /// [mood] — настрой (0..100, только у Рудеуса в главе 9): ниже 30 — слабее, выше 70 — сильнее.
  factory Combatant.fromSheet(CharacterSheet s, {int bond = 0, int? mood}) => Combatant._(
        key: 'p:${s.id}',
        name: s.name,
        sprite: 'char:${s.sprite}',
        isEnemy: false,
        hp: s.hp.clamp(1, s.maxHp),
        maxHp: s.maxHp,
        mp: s.mp,
        maxMp: s.maxMp,
        baseAtk: ((s.attack + const [0, 2, 3, 5][bond.clamp(0, 3)]) * _moodMul(mood)).round(),
        baseDef: s.defense + const [0, 2, 2, 4][bond.clamp(0, 3)],
        baseMres: s.magicDefense,
        baseAgi: s.battleAgi + (s.hasPerk('demon_eye') ? 3 : 0),
        magicPower: (s.magicPower * _moodMul(mood)).round(),
        sheet: s,
        aura: s.aura,
        bond: bond,
      );

  /// Враг. [hpMul]/[atkMul] — сложность; [elite] — элитный вариант (сильнее, ценнее).
  factory Combatant.fromEnemy(EnemyDef d, int index, String suffix,
      {double hpMul = 1, double atkMul = 1, double defMul = 1, double agiMul = 1, bool elite = false}) {
    final hp = (d.hp * hpMul * (elite ? 1.8 : 1)).round();
    final name = suffix.isEmpty ? d.name : '${d.name} $suffix';
    return Combatant._(
      key: 'e:$index',
      name: elite ? 'Элитный: $name' : name,
      sprite: d.sprite,
      isEnemy: true,
      hp: hp,
      maxHp: hp,
      mp: 0,
      maxMp: 0,
      baseAtk: (d.atk * atkMul * (elite ? 1.25 : 1)).round(),
      baseDef: (d.def * defMul).round() + (elite ? 4 : 0),
      baseMres: (d.mres * defMul).round() + (elite ? 4 : 0),
      baseAgi: (d.agi * agiMul).round() + (elite ? 3 : 0),
      magicPower: (d.intel * 2 * atkMul).round(),
      enemy: d,
    )..elite = elite;
  }

  final String key;
  final String name;
  final String sprite;
  final bool isEnemy;
  final CharacterSheet? sheet;
  final EnemyDef? enemy;
  int hp;
  final int maxHp;
  int mp;
  final int maxMp;
  final int baseAtk;
  final int baseDef;
  final int baseMres;
  final int baseAgi;
  final int magicPower;
  final double aura;
  final int bond;

  static double _moodMul(int? mood) => mood == null
      ? 1.0
      : mood < 30
          ? 0.75
          : mood >= 70
              ? 1.2
              : 1.0;

  /// «Плечом к плечу» уже спасло в этом бою.
  bool stoodFast = false;

  /// Элитный враг.
  bool elite = false;

  /// Задний ряд: в ближнем бою по нему не бьют (пока жив хоть кто-то впереди), сам вблизи бьёт слабее.
  bool back = false;

  /// Стрелок: из заднего ряда бьёт без ослабления.
  bool ranged = false;

  /// Стойка врага (0 — врага нельзя пробить). На нуле — пробой: пропуск хода и +40% урона по нему.
  int stance = 0;
  int maxStance = 0;

  /// С какого раунда врага снова можно оглушить или сковать льдом (после контроля он какое-то время стоит крепко).
  int controlFree = 0;

  /// Одноразовое за бой: второе дыхание, удар из засады (Ловкач), мираж (сет «Пустынник»).
  bool secondWindUsed = false;
  bool ambushUsed = false;

  /// Раунд последней засады (мастер-Призрак бьёт из засады каждые 3 раунда).
  int ambushRound = -99;
  bool mirageUsed = false;

  String? get weaponTrait => traitOf(sheet?.weapon);

  final Map<Status, int> statuses = {};
  final Map<String, int> damageFrom = {};
  final Map<String, int> cooldowns = {};
  int patternIndex = 0;

  /// Босс перешёл во вторую фазу.
  bool phased = false;
  double counterNegate = 0.5;
  double counterMult = 1.0;

  bool get alive => hp > 0;
  bool has(Status s) => statuses.containsKey(s);
  int get agi => has(Status.slowed) ? baseAgi ~/ 2 : baseAgi;
  bool hasPerk(String id) => sheet?.hasPerk(id) ?? false;
  String? get id => sheet?.id;
  bool get isTwin => id == 'hero' || id == 'rudeus';

  /// Через сколько раундов вернётся снятый барьер (0 — не возвращается сейчас).
  int barrierBack = 0;

  /// Сколько раз бессмертный уже вставал.
  int revives = 0;

  /// Слабости и сопротивления с учётом второй фазы.
  Set<MagicElement> get weakSet =>
      phased && (enemy?.phase2Weak.isNotEmpty ?? false) ? enemy!.phase2Weak : (enemy?.weak ?? const {});
  Set<MagicElement> get resistSet =>
      phased && (enemy?.phase2Weak.isNotEmpty ?? false) ? enemy!.phase2Resist : (enemy?.resist ?? const {});
  bool get canAct => alive && !has(Status.stunned) && !has(Status.frozen);

  /// Следующий ход врага (чтобы показывать подсказку «готовит: …»).
  EnemyMove? get nextMove => moveAt(0);

  /// Ход врага через [offset] ходов (Глаз предвидения показывает на один дальше).
  EnemyMove? moveAt(int offset) {
    final p = phased && (enemy?.phase2.isNotEmpty ?? false) ? enemy!.phase2 : enemy?.pattern;
    if (p == null || p.isEmpty) return null;
    return p[(patternIndex + offset) % p.length];
  }
}

/// Испытание «быстро»: за сколько раундов уложиться (по умолчанию 8).
/// Множители силы врагов (для «Новой игры+»). По умолчанию — обычная игра.
class EnemyScale {
  const EnemyScale({this.hp = 1, this.atk = 1, this.def = 1, this.agi = 1, this.xp = 1});
  final double hp;
  final double atk;
  final double def;
  final double agi;
  final double xp;

  /// Тот же множитель, но здоровье и удары ещё в [k] раз (поблажка после поражений).
  EnemyScale times(double k) => k == 1 ? this : EnemyScale(hp: hp * k, atk: atk * k, def: def, agi: agi, xp: xp);

  /// Сила врагов для круга [lap] «Новой игры+»: глава ждёт уровень [expected], а герой начал круг на уровне [startLevel].
  factory EnemyScale.newGamePlus({required int lap, required int startLevel, required int expected}) {
    if (lap <= 0) return const EnemyScale();
    return EnemyScale.toLevel(from: expected, to: startLevel + expected - 1, extra: 1 + 0.1 * (lap - 1));
  }

  /// Настройка силы босса: здоровье в [h] раз, удары в [a] раз.
  EnemyScale tuned(double h, double a) =>
      h == 1 && a == 1 ? this : EnemyScale(hp: hp * h, atk: atk * a, def: def, agi: agi, xp: xp);

  /// Враги, рассчитанные на уровень [from], становятся соперниками для уровня [to].
  factory EnemyScale.toLevel({required int from, required int to, double extra = 1}) {
    if (to <= from && extra == 1) return const EnemyScale();
    final e = from.toDouble();
    final t = math.max(to, from).toDouble();
    double hpAt(double l) => l <= 33 ? 18 + 0.5 * l * l : 562.5 + 17 * (l - 33);
    // выше 40-го уровня снаряжение героя уже не растёт — удары и броня врагов прибавляют медленнее
    final soft = t <= 40 ? t : 40 + (t - 40) * 0.55;
    return EnemyScale(
      hp: hpAt(t) / hpAt(e) * extra,
      atk: (4 + 1.6 * soft) / (4 + 1.6 * e) * extra,
      def: (2 + 0.75 * soft) / (2 + 0.75 * e),
      agi: (7 + 0.7 * t) / (7 + 0.7 * e),
      xp: (12 + 8 * t * t) / (12 + 8 * e * e),
    );
  }
}

const bossPar = <String, int>{
  'manatite_hydra': 14,
  'atofe': 12,
  'mirror_self': 16,
  'alexander': 12,
  'gal_farion': 10,
  'spider_queen': 10,
  'geese_final': 8,
  'legend_rex': 12,
  'legend_deer': 10,
  'stone_raid': 9,
  'orsted13': 12,
  'mad_archmage': 10,
  'water_guardian': 12,
};

sealed class BattleCommand {
  const BattleCommand();
}

class AttackCmd extends BattleCommand {
  const AttackCmd(this.target);
  final String target;
}

class SpellCmd extends BattleCommand {
  const SpellCmd(this.spellId, this.target, {required this.silent});
  final String spellId;
  final String target;
  final bool silent;
}

class TechCmd extends BattleCommand {
  const TechCmd(this.techId, this.target);
  final String techId;
  final String target;
}

class ItemCmd extends BattleCommand {
  const ItemCmd(this.itemId, this.target);
  final String itemId;
  final String target;
}

class DefendCmd extends BattleCommand {
  const DefendCmd();
}

/// Магический доспех (глава 13): несколько раундов бьёшь сильнее и держишь удар, но доспех тянет ману.
class ArmorCmd extends BattleCommand {
  const ArmorCmd();
}

class FleeCmd extends BattleCommand {
  const FleeCmd();
}

/// Комбо близнецов (шкала связи заполнена): тратит ход обоих братьев.
class ComboCmd extends BattleCommand {
  const ComboCmd(this.comboId, this.target);
  final String comboId;
  final String target;
}

/// Ход второго близнеца занят комбо.
class PartnerCmd extends BattleCommand {
  const PartnerCmd();
}

/// Особое умение спутника.
class SignatureCmd extends BattleCommand {
  const SignatureCmd(this.target);
  final String target;
}

/// Перейти в другой ряд (передний ⇄ задний).
class RowCmd extends BattleCommand {
  const RowCmd();
}

enum BattleOutcome { ongoing, won, lost, fled }

/// Что показать на экране боя: кто бьёт, по кому, сколько, какой эффект.
/// line — сколько строк лога уже написано к этому моменту (чтобы текст шёл вместе с анимацией).
enum FxKind { cast, chant, hit, miss, heal, status, guard, down, skip, flee }

class BattleFx {
  const BattleFx(this.kind,
      {required this.line, this.actor, this.target, this.amount = 0, this.anim, this.text, this.hpAfter, this.mpAfter, this.big = false, this.spell});
  final FxKind kind;

  /// Какое заклинание сейчас творится (id) — у каждого своя анимация. У приёмов меча — 'tech:<школа>'.
  final String? spell;
  final int line;
  final String? actor;
  final String? target;
  final int amount;

  /// Имя анимации из fx.png (fire, water, slash...).
  final String? anim;
  final String? text;
  final int? hpAfter;
  final int? mpAfter;

  /// Сильный удар — трясти экран.
  final bool big;
}

String elementAnim(MagicElement el) => switch (el) {
      MagicElement.fire => 'fire',
      MagicElement.water => 'water',
      MagicElement.wind => 'wind',
      MagicElement.earth => 'rock',
      MagicElement.heal => 'heal',
    };

class UsageEvent {
  const UsageEvent(this.member, {this.spellId, this.silent = false, this.techId});
  final String member;
  final String? spellId;
  final bool silent;
  final String? techId;
}

class Battle {
  Battle(
      {required this.group,
      required List<CharacterSheet> partySheets,
      required Map<String, int> items,
      Map<String, int> bonds = const {},
      Map<String, int> moods = const {},
      this.petName,
      this.petPower = 0,
      this.armorTurns = 0,
      this.difficulty = 1,
      this.scale = const EnemyScale(),
      this.elite = false,
      Set<String> backRow = const {},
      Set<String> rangedIds = const {},
      this.sigUpgraded = const {},
      this.weather = 'clear'})
      : party = [for (final s in partySheets) Combatant.fromSheet(s, bond: bonds[s.id] ?? 0, mood: moods[s.id])],
        enemies = _makeEnemies(group, difficulty, elite, scale),
        _items = Map.of(items) {
    for (final p in party) {
      p.back = backRow.contains(p.id);
      p.ranged = rangedIds.contains(p.id);
      if (signatures.containsKey(p.id)) p.cooldowns['sig'] = 1;
      if (p.hasPerk('arcane_shield') || (p.sheet?.hasSet('set_guardian') ?? false)) p.statuses[Status.guarded] = 2;
    }
    for (final p in party.where((p) => p.sheet?.hasSet('set_asura') ?? false)) {
      p.statuses[Status.atkUp] = 2; // клятва гвардии Асуры
    }
    if (party.any((p) => p.hasPerk('commander'))) {
      for (final p in party) {
        p.statuses[Status.atkUp] = 2;
      }
    }
    for (final e in enemies) {
      e.maxStance = group.survive > 0 ? 0 : (group.boss ? 8 : (e.maxHp >= 400 ? 4 : 3)) + (e.elite ? 1 : 0);
      if (e.enemy?.barrier ?? false) e.statuses[Status.barrier] = 99;
      e.stance = e.maxStance;
    }
    final hero = party.where((p) => p.id == 'hero');
    twinLink = hero.isEmpty ? 0 : (10 * hero.first.bond).clamp(0, 30);
  }

  /// Сложность: 0 — лёгкая, 1 — обычная, 2 — сложная.
  final int difficulty;

  /// «Новая игра+»: во сколько раз враги сильнее обычного.
  final EnemyScale scale;

  /// Первый враг группы — элитный.
  final bool elite;

  /// Спутники, чьё умение усилено личным заданием (+25%).
  final Set<String> sigUpgraded;

  /// Погода боя: rain, storm, snow, heat, dust, fog или clear. Меняет силу стихий.
  final String weather;

  /// Множитель стихии от погоды.
  double weatherMul(MagicElement el) => switch ((weather, el)) {
        ('rain', MagicElement.water) => 1.2,
        ('rain', MagicElement.fire) => 0.8,
        ('storm', MagicElement.wind) => 1.25,
        ('storm', MagicElement.water) => 1.1,
        ('snow', MagicElement.water) => 1.15,
        ('snow', MagicElement.fire) => 0.9,
        ('heat', MagicElement.fire) => 1.2,
        ('heat', MagicElement.water) => 0.9,
        ('dust', MagicElement.earth) => 1.2,
        ('dust', MagicElement.wind) => 1.1,
        _ => 1.0,
      };

  static const weatherEffects = {
    'rain': 'вода +20%, огонь −20%',
    'storm': 'ветер +25%, вода +10%',
    'snow': 'вода +15%, огонь −10%',
    'heat': 'огонь +20%, вода −10%',
    'dust': 'земля +20%, ветер +10%',
    'fog': 'по заднему ряду −20% урона',
  };

  static const weatherTitles = {
    'rain': '🌧 Дождь',
    'storm': '⛈ Гроза',
    'snow': '❄ Снег',
    'heat': '☀ Жара',
    'dust': '🌪 Пыль',
    'fog': '🌫 Туман',
  };

  /// Шкала связи близнецов (0..100): полная — доступно комбо.
  int twinLink = 0;
  static const linkMax = 100;

  /// Слабости врагов, которые уже открыты в этом бою (id врага → стихии).
  final Map<String, Set<MagicElement>> revealed = {};

  static List<Combatant> _makeEnemies(EncounterGroup g, int difficulty, bool elite, EnemyScale scale) {
    final hpMul = const [0.8, 1.0, 1.25][difficulty.clamp(0, 2)] * scale.hp;
    final atkMul = const [0.85, 1.0, 1.15][difficulty.clamp(0, 2)] * scale.atk;
    final counts = <String, int>{};
    for (final id in g.enemies) {
      counts[id] = (counts[id] ?? 0) + 1;
    }
    final seen = <String, int>{};
    final out = <Combatant>[];
    for (var i = 0; i < g.enemies.length; i++) {
      final id = g.enemies[i];
      final def = enemyById[id]!;
      seen[id] = (seen[id] ?? 0) + 1;
      final suffix = counts[id]! > 1 ? String.fromCharCode(0x0410 + seen[id]! - 1) : '';
      out.add(Combatant.fromEnemy(def, i, suffix,
          hpMul: hpMul, atkMul: atkMul, defMul: scale.def, agiMul: scale.agi, elite: elite && i == 0 && !g.boss));
    }
    return out;
  }

  final EncounterGroup group;

  /// Питомец, который помогает в бою (с 3-го уровня): имя и сила укуса.
  final String? petName;
  final int petPower;

  /// Сколько раундов держится магический доспех (0 — доспеха нет).
  final int armorTurns;

  /// Бой на выживание выигран: отряд продержался.
  bool survived = false;

  /// Мана за раунд в доспехе.
  static const armorDrain = 8;

  /// Может ли боец надеть доспех прямо сейчас (герой или Рудеус, раз за бой).
  bool canArmor(Combatant c) =>
      armorTurns > 0 &&
      (c.sheet?.id == 'hero' || c.sheet?.id == 'rudeus') &&
      !c.cooldowns.containsKey('armor') &&
      c.mp >= armorDrain;
  final List<Combatant> party;
  final List<Combatant> enemies;
  final Map<String, int> _items;
  final Map<String, int> usedItems = {};
  final List<UsageEvent> usage = [];
  final List<String> defeatedEnemyIds = [];

  /// События последнего раунда для анимации.
  final List<BattleFx> fx = [];
  int round = 1;

  /// Доля удара, которая проходит через любую броню.
  static const double minHit = 0.12;
  BattleOutcome outcome = BattleOutcome.ongoing;

  Iterable<Combatant> get all => [...party, ...enemies];
  /// Точные нажатия за бой: всего и из них идеальных.
  int timedHits = 0, perfectHits = 0;

  /// Игрок нажал вовремя, пока показывали удар [e]: 1 — вовремя, 2 — идеально.
  /// Раунд уже посчитан, поэтому правится итог: свой удар сильнее, чужой — слабее.
  /// change — на сколько, counter — ответный урон (идеальная защита), saved — устоял вместо падения.
  ({int change, int counter, bool saved}) timedHit(BattleFx e, int grade) {
    const none = (change: 0, counter: 0, saved: false);
    final t = e.target == null ? null : byKey(e.target!);
    final a = e.actor == null ? null : byKey(e.actor!);
    if (t == null || e.kind != FxKind.hit || e.amount <= 0 || grade <= 0 || outcome == BattleOutcome.fled) return none;
    timedHits++;
    if (grade >= 2) perfectHits++;
    _link(grade);
    if (t.isEnemy) {
      if (!t.alive) return none;
      final extra = math.min(math.max(1, (e.amount * (grade >= 2 ? 0.25 : 0.12)).round()), t.hp - 1);
      t.hp -= extra;
      return (change: extra, counter: 0, saved: false);
    }
    var back = math.max(1, (e.amount * (grade >= 2 ? 0.5 : 0.3)).round());
    var saved = false;
    if (!t.alive) {
      if (e.hpAfter != 0 || outcome == BattleOutcome.won) return none; // упал от другого удара
      t.hp = back;
      saved = true;
      if (outcome == BattleOutcome.lost) outcome = BattleOutcome.ongoing;
    } else {
      back = math.min(back, t.maxHp - t.hp);
      t.hp += back;
    }
    var counter = 0;
    if (grade >= 2 && a != null && a.isEnemy && a.alive) {
      counter = math.min(math.max(1, (e.amount * 0.25).round()), a.hp - 1);
      a.hp -= counter;
    }
    return (change: back, counter: counter, saved: saved);
  }

  Combatant? byKey(String k) {
    for (final c in all) {
      if (c.key == k) return c;
    }
    return null;
  }

  int itemsLeft(String id) => _items[id] ?? 0;
  List<String> get battleItems =>
      [for (final e in _items.entries) if (e.value > 0 && (itemById[e.key]?.usableInBattle ?? false)) e.key];

  int get xpReward {
    final base = enemies.where((e) => survived || !e.alive).fold(0.0, (a, e) => a + e.enemy!.xp * (e.elite ? 2.5 : 1));
    return (base * (difficulty >= 2 ? 1.15 : 1.0) * scale.xp).round();
  }

  int get moneyReward {
    if (group.nonLethal) return 0;
    final base = enemies.where((e) => !e.alive).fold(0.0, (a, e) => a + e.enemy!.money * (e.elite ? 2 : 1));
    return (base * (party.any((p) => p.hasPerk('scavenger')) ? 1.25 : 1.0) * scale.atk).round();
  }

  Map<String, int> get drops {
    final out = <String, int>{};
    if (group.nonLethal) return out;
    for (final e in enemies.where((e) => !e.alive)) {
      e.enemy!.drops.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
      if (e.elite) out['elite_core'] = (out['elite_core'] ?? 0) + 1;
    }
    return out;
  }

  // ------------------------------------------------------------------ комбо, умения, порядок ходов

  Combatant? _twin(String id) {
    for (final p in party) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Второй близнец для [c].
  Combatant? partnerOf(Combatant c) => c.id == 'hero' ? _twin('rudeus') : (c.id == 'rudeus' ? _twin('hero') : null);

  /// Комбо доступно: шкала полна, оба брата в бою и могут действовать.
  bool canCombo(Combatant c) {
    if (!c.isTwin || twinLink < linkMax || !c.canAct) return false;
    final p = partnerOf(c);
    return p != null && p.canAct;
  }

  double get _linkRate {
    final h = _twin('hero');
    final r = _twin('rudeus');
    var rate = 1 + 0.2 * (h?.bond ?? 0);
    if ((h?.hasPerk('link') ?? false) || (r?.hasPerk('link') ?? false)) rate *= 1.3;
    return rate;
  }

  void _link(int n) {
    if (_twin('hero') == null || _twin('rudeus') == null) return;
    twinLink = math.min(linkMax, twinLink + (n * _linkRate).round());
  }

  /// Умение спутника готово.
  bool canSignature(Combatant c) => signatures.containsKey(c.id) && (c.cooldowns['sig'] ?? 0) == 0 && c.canAct;

  /// Через сколько раундов умение будет готово (0 — готово).
  int signatureWait(Combatant c) => c.cooldowns['sig'] ?? 0;

  /// Порядок ходов, как его видно сейчас (по Ловкости; отброшенные — в конце).
  List<Combatant> turnOrder() {
    final list = all.where((c) => c.alive).toList();
    int rank(Combatant c) => c.has(Status.delayed) || c.has(Status.broken) ? 0 : 1;
    list.sort((a, b) {
      if (rank(a) != rank(b)) return rank(b) - rank(a);
      if (a.agi != b.agi) return b.agi - a.agi;
      if (a.isEnemy != b.isEnemy) return a.isEnemy ? 1 : -1;
      return 0;
    });
    return list;
  }

  /// Слабости врага, которые видны игроку (открыты в бою или известны по бестиарию).
  Set<MagicElement> visibleWeak(Combatant e, {bool known = false}) =>
      known ? e.weakSet.toSet() : (revealed[e.enemy!.id] ?? const <MagicElement>{}).intersection(e.weakSet);

  void _reveal(Combatant t, MagicElement el) {
    if (t.enemy == null) return;
    (revealed[t.enemy!.id] ??= {}).add(el);
  }

  /// Сбить стойку врага на [n]. На нуле — пробой.
  void _flushRevive(List<String> log) {
    if (_reviveLog.isEmpty) return;
    for (final l in _reviveLog) {
      log.add(l);
    }
    for (final e in enemies.where((e) => e.alive && e.revives > 0 && (e.enemy?.revive ?? false))) {
      _fx(log, FxKind.status, target: e.key, anim: 'heal', text: 'встаёт!', big: true);
    }
    _reviveLog.clear();
  }

  /// Загадки боссов: барьер и защита кристаллов.
  double _shieldMul(Combatant t, List<String> notes) {
    if (!t.isEnemy) return 1;
    if (t.has(Status.barrier)) {
      notes.add('барьер');
      return 0.15;
    }
    final g = t.enemy?.guardedBy ?? const <String>{};
    if (g.isNotEmpty && enemies.any((e) => e != t && e.alive && g.contains(e.enemy?.id))) {
      notes.add('под защитой');
      return 0.2;
    }
    return 1;
  }

  void _breakBarrier(Combatant t, List<String> log, String how) {
    if (!t.has(Status.barrier)) return;
    t.statuses.remove(Status.barrier);
    t.barrierBack = 3;
    log.add('$how разбивает барьер: ${t.name} открыт!');
    _fx(log, FxKind.status, target: t.key, anim: 'explosion', text: 'барьер разбит!', big: true);
  }

  /// Оглушить или сковать. Врага нельзя держать без хода бесконечно: после оглушения он ход стоит крепко, босс — два.
  bool _control(Combatant t, Status st, List<String> log, {int turns = 1}) {
    if (t.isEnemy) {
      if (round < t.controlFree) {
        log.add('${t.name} стоит крепко — оглушить снова пока нельзя.');
        _fx(log, FxKind.status, target: t.key, text: 'стойкость', anim: 'shield');
        return false;
      }
      t.controlFree = round + (group.boss ? 3 : 2);
    }
    t.statuses[st] = turns;
    return true;
  }

  void _stanceHit(Combatant t, int n, List<String> log) {
    if (!t.isEnemy || t.maxStance <= 0 || !t.alive || n <= 0 || t.has(Status.broken)) return;
    t.stance = math.max(0, t.stance - n);
    if (t.stance > 0) return;
    t.controlFree = round + (group.boss ? 3 : 2);
    t.statuses[Status.broken] = 2;
    t.statuses[Status.delayed] = 1;
    _breakBarrier(t, log, 'Пробой');
    if (group.boss) {
      // босс тоже теряет ход, но после каждого пробоя стоит крепче
      t.statuses[Status.stunned] = 1;
      t.maxStance = math.min(14, t.maxStance + 2);
      log.add('ПРОБОЙ! ${t.name} шатается и пропустит ход. Следующий пробой будет труднее.');
    } else {
      t.statuses[Status.stunned] = 1;
      log.add('ПРОБОЙ! ${t.name} теряет равновесие: пропустит ход и получит больше урона.');
    }
    _fx(log, FxKind.status, target: t.key, text: 'ПРОБОЙ!', anim: 'explosion', big: true);
  }

  /// Может ли этот участник прочитать заклинание (ранг, мана).
  bool canCast(Combatant c, Spell s) => c.mp >= costOf(c, s);

  /// Цена заклинания с учётом талантов.
  int costOf(Combatant c, Spell s) => c.sheet?.costOf(s) ?? s.mp;

  // ------------------------------------------------------------------ раунд

  List<String> resolveRound(Map<String, BattleCommand> commands) {
    final log = <String>[];
    fx.clear();
    if (outcome != BattleOutcome.ongoing) return log;

    final order = <({Combatant actor, BattleCommand? cmd, int prio})>[];
    for (final p in party.where((p) => p.alive)) {
      final cmd = commands[p.key] ?? const DefendCmd();
      var prio = 0;
      if (cmd is TechCmd && techniqueById[cmd.techId]?.kind == TechKind.first) prio = 1;
      if (cmd is AttackCmd && p.weaponTrait == 'swift') prio = 1;
      if (cmd is ComboCmd) prio = 1;
      if (cmd is DefendCmd ||
          cmd is ArmorCmd ||
          cmd is RowCmd ||
          (cmd is TechCmd && techniqueById[cmd.techId]?.kind == TechKind.counter)) {
        prio = 2;
      }
      if (cmd is SignatureCmd && signatures[p.id]?.kind == SigKind.guardAll) prio = 2;
      if (p.has(Status.delayed)) prio = -1;
      order.add((actor: p, cmd: cmd, prio: prio));
    }
    for (final e in enemies.where((e) => e.alive)) {
      var prio = e.nextMove?.kind == MoveKind.guard ? 2 : 0;
      if (e.has(Status.delayed) || e.has(Status.broken)) prio = -1;
      order.add((actor: e, cmd: null, prio: prio));
    }
    order.sort((a, b) {
      if (a.prio != b.prio) return b.prio - a.prio;
      if (a.actor.agi != b.actor.agi) return b.actor.agi - a.actor.agi;
      if (a.actor.isEnemy != b.actor.isEnemy) return a.actor.isEnemy ? 1 : -1;
      return 0;
    });

    final chants = <({Combatant actor, SpellCmd cmd})>[];
    for (final o in order) {
      if (outcome != BattleOutcome.ongoing) break;
      final a = o.actor;
      if (!a.alive) continue;
      if (a.has(Status.frozen) || a.has(Status.stunned)) {
        log.add('${a.name} ${a.has(Status.frozen) ? 'скован льдом' : 'оглушён'} и пропускает ход.');
        _fx(log, FxKind.skip, actor: a.key, text: a.has(Status.frozen) ? 'лёд' : 'оглушён', anim: a.has(Status.frozen) ? 'ice' : 'spark');
        a.statuses.remove(Status.frozen);
        a.statuses.remove(Status.stunned);
        continue;
      }
      if (a.isEnemy) {
        _enemyTurn(a, log);
      } else {
        final cmd = o.cmd!;
        if (cmd is PartnerCmd) continue;
        if (cmd is SpellCmd && !cmd.silent) {
          final s = spellById[cmd.spellId]!;
          log.add('${a.name} читает заклинание: «${s.chant}»');
          _fx(log, FxKind.chant, actor: a.key, anim: 'aura');
          chants.add((actor: a, cmd: cmd));
        } else {
          _partyTurn(a, cmd, log);
        }
      }
      _flushRevive(log);
      _checkOutcome();
    }

    // Заклинания вслух — в конце раунда (если чтеца не оглушили).
    for (final c in chants) {
      if (outcome != BattleOutcome.ongoing) break;
      if (!c.actor.alive) continue;
      _castSpell(c.actor, c.cmd, log);
      _flushRevive(log);
      _checkOutcome();
    }

    if (outcome == BattleOutcome.ongoing) _endOfRound(log);
    _flushRevive(log);
    _checkOutcome();
    if (outcome == BattleOutcome.ongoing && (_twin('hero')?.alive ?? false) && (_twin('rudeus')?.alive ?? false)) _link(6);
    if (outcome == BattleOutcome.ongoing && group.survive > 0 && round >= group.survive) {
      outcome = BattleOutcome.won;
      survived = true;
      log.add('Отряд выстоял ${group.survive} раундов!');
      _fx(log, FxKind.status, target: enemies.first.key, anim: 'aura', text: 'выстояли!', big: true);
    }
    if (outcome == BattleOutcome.won && survived) {
      log.add('Испытание выдержано! Опыт: $xpReward.');
    } else if (outcome == BattleOutcome.won) {
      log.add(group.nonLethal ? 'Победа!' : 'Победа! Опыт: $xpReward.');
    } else if (outcome == BattleOutcome.lost) {
      log.add(group.nonLethal ? 'Ты проиграл. Ничего, в другой раз.' : 'Отряд повержен…');
    }
    round++;
    return log;
  }

  void _checkOutcome() {
    if (outcome != BattleOutcome.ongoing) return;
    if (enemies.every((e) => !e.alive)) {
      outcome = BattleOutcome.won;
    } else if (party.every((p) => !p.alive)) {
      outcome = BattleOutcome.lost;
    }
  }

  String? _spellNow;

  void _fx(List<String> log, FxKind k,
      {String? actor, String? target, int amount = 0, String? anim, String? text, bool big = false}) {
    final t = target == null ? null : byKey(target);
    final a = actor == null ? null : byKey(actor);
    fx.add(BattleFx(k,
        line: log.length,
        actor: actor,
        target: target,
        amount: amount,
        anim: anim,
        text: text,
        hpAfter: t?.hp,
        mpAfter: a?.mp,
        spell: _spellNow,
        big: big));
  }

  Combatant _target(String key, {required bool enemySide}) {
    final side = enemySide ? enemies : party;
    final t = byKey(key);
    if (t != null && t.alive && t.isEnemy == enemySide) return t;
    return side.firstWhere((c) => c.alive, orElse: () => side.first);
  }

  // ------------------------------------------------------------------ ходы отряда

  void _partyTurn(Combatant a, BattleCommand cmd, List<String> log) {
    switch (cmd) {
      case final AttackCmd c:
        {
          final t = _target(c.target, enemySide: true);
          var mult = 1.0;
          if (a.sheet?.heroClass == 'rogue' && (!a.ambushUsed || (a.sheet!.classTier3 && round - a.ambushRound >= 3))) {
            a.ambushUsed = true;
            a.ambushRound = round;
            mult = 2.0;
            log.add('${a.name} бьёт из засады!');
          }
          if (_boltsWithStaff(a)) {
            _staffBolt(a, t, mult, log);
          } else if (a.hasPerk('sword_saint')) {
            _physical(a, t, mult * 0.6, log, verb: 'бьёт');
            if (t.alive) _physical(a, t, 0.6, log, verb: 'и ещё раз');
          } else {
            _physical(a, t, mult, log, verb: 'бьёт');
          }
        }
      case final ComboCmd c:
        _combo(a, c, log);
      case PartnerCmd():
        break;
      case final SignatureCmd c:
        _signature(a, c, log);
      case RowCmd():
        {
          a.back = !a.back;
          log.add('${a.name} переходит в ${a.back ? 'задний' : 'передний'} ряд.');
          _fx(log, FxKind.guard, actor: a.key, anim: 'boost', text: a.back ? 'назад' : 'вперёд');
        }
      case final SpellCmd c:
        _castSpell(a, c, log);
      case final TechCmd c:
        _technique(a, c, log);
      case final ItemCmd c:
        _useItem(a, c, log);
      case DefendCmd():
        {
          a.statuses[Status.defending] = 1;
          if (a.sheet?.heroClass == 'guard') {
            a.statuses[Status.taunting] = 1;
            if (a.sheet!.classTier2) a.statuses[Status.guarded] = 1;
            log.add('${a.name} встаёт стеной и вызывает врагов на себя.');
          } else {
            log.add('${a.name} защищается.');
          }
          _fx(log, FxKind.guard, actor: a.key, anim: 'shield');
        }
      case ArmorCmd():
        _armorOn(a, log);
      case FleeCmd():
        _flee(a, log);
    }
  }

  void _combo(Combatant a, ComboCmd cmd, List<String> log) {
    final combo = twinComboById[cmd.comboId];
    final p = partnerOf(a);
    if (combo == null || p == null || !p.canAct || twinLink < linkMax) {
      log.add('${a.name}: брат не может поддержать — комбо срывается.');
      _physical(a, _target(cmd.target, enemySide: true), 1.0, log, verb: 'бьёт');
      return;
    }
    twinLink = 0;
    final hero = a.id == 'hero' ? a : p;
    final rud = a.id == 'rudeus' ? a : p;
    log.add('Комбо близнецов: «${combo.name}»!');
    for (final e in enemies.where((e) => e.alive && e.has(Status.barrier))) {
      if (combo.allEnemies || combo.onAllies || e.key == cmd.target || !enemies.any((x) => x.key == cmd.target && x.alive)) {
        _breakBarrier(e, log, 'Комбо близнецов');
      }
    }
    _fx(log, FxKind.cast, actor: a.key, anim: 'aura', text: combo.name, big: true);
    _fx(log, FxKind.cast, actor: p.key, anim: 'circle', text: 'вместе!');
    switch (combo.id) {
      case 'blade_storm':
        for (final t in enemies.where((e) => e.alive).toList()) {
          _physical(hero, t, 1.1, log, verb: 'рассекает', canCounter: false, stanceDmg: 2);
          if (t.alive) _magical(rud, t, MagicElement.wind, 16, log, stanceDmg: 1);
        }
      case 'stone_cannon':
        {
          final t = _target(cmd.target, enemySide: true);
          _magical(rud, t, MagicElement.earth, 42, log, stanceDmg: 2);
          if (t.alive) _physical(hero, t, 1.7, log, verb: 'вбивает камень в', canCounter: false, stanceDmg: 2);
          if (t.alive) {
            t.statuses[Status.delayed] = 2;
            _fx(log, FxKind.status, target: t.key, text: 'отброшен', anim: 'rock');
          }
        }
      default:
        for (final m in party.where((m) => m.alive)) {
          final before = m.hp;
          m.hp = math.min(m.maxHp, m.hp + (m.maxHp * 0.25).round());
          m.statuses[Status.guarded] = 2;
          log.add('${m.name}: +${m.hp - before} здоровья, под защитой.');
          _fx(log, FxKind.heal, target: m.key, amount: m.hp - before, anim: 'heal', text: 'щит');
        }
    }
  }

  void _signature(Combatant a, SignatureCmd cmd, List<String> log) {
    final sig = signatures[a.id];
    if (sig == null || (a.cooldowns['sig'] ?? 0) > 0) {
      log.add('${a.name}: умение ещё не готово.');
      return;
    }
    a.cooldowns['sig'] = sig.cooldown + 1;
    final pw = signaturePower(a.bond) * (sigUpgraded.contains(a.id) ? 1.25 : 1.0);
    log.add('${a.name}: «${sig.name}»!');
    _fx(log, FxKind.cast, actor: a.key, anim: 'aura', text: sig.name, big: true);
    switch (sig.kind) {
      case SigKind.strike:
        {
          final t = _target(cmd.target, enemySide: true);
          _physical(a, t, sig.mult * pw, log, verb: 'обрушивается на', stanceDmg: 3, pierce: a.id == 'zanoba');
        }
      case SigKind.multi:
        for (var i = 0; i < sig.hits; i++) {
          final t = _target(cmd.target, enemySide: true);
          if (!t.alive) break;
          _physical(a, t, sig.mult * pw, log, verb: 'режет', stanceDmg: 1);
        }
      case SigKind.sweep:
        for (final t in enemies.where((e) => e.alive).toList()) {
          _physical(a, t, sig.mult * pw, log, verb: 'осыпает стрелами', canCounter: false, stanceDmg: 1);
          if (t.alive) t.statuses[Status.delayed] = 1;
        }
      case SigKind.healAll:
        for (final m in party.where((m) => m.alive)) {
          final before = m.hp;
          m.hp = math.min(m.maxHp, m.hp + (m.maxHp * sig.mult * pw).round());
          if (a.id == 'fitz') {
            m.statuses.remove(Status.poisoned);
            m.statuses.remove(Status.burning);
          }
          if (m.hp > before) log.add('${m.name} +${m.hp - before} здоровья.');
          _fx(log, FxKind.heal, target: m.key, amount: m.hp - before, anim: 'heal');
        }
      case SigKind.guardAll:
        {
          for (final m in party.where((m) => m.alive)) {
            m.statuses[Status.guarded] = 2;
          }
          a.statuses[Status.taunting] = 2;
          a.statuses[Status.defending] = 1;
          log.add('Отряд под защитой. ${a.name} принимает удары на себя!');
          _fx(log, FxKind.guard, actor: a.key, anim: 'shield', text: 'крепость');
        }
      case SigKind.mark:
        for (final t in enemies.where((e) => e.alive)) {
          t.statuses[Status.defDown] = sigUpgraded.contains(a.id) ? 3 : 2;
          for (final el in t.weakSet) {
            _reveal(t, el);
          }
          _stanceHit(t, (1 * pw).round(), log);
          _fx(log, FxKind.status, target: t.key, text: 'открыт', anim: 'spark');
        }
      case SigKind.rain:
        for (final t in enemies.where((e) => e.alive).toList()) {
          _magical(a, t, MagicElement.water, sig.mult * pw, log, applies: Status.wet, turns: 2);
        }
    }
  }

  /// Маг с посохом не машет им, как дубиной: обычная атака — искра маны, она бьёт от Силы магии.
  bool _boltsWithStaff(Combatant a) {
    final w = itemById[a.sheet?.weapon ?? ''];
    return w != null && w.magic > w.atk && a.magicPower * 0.6 > a.baseAtk;
  }

  void _staffBolt(Combatant a, Combatant t, double mult, List<String> log) {
    final power = a.magicPower * 0.6 * mult * (a.has(Status.armored) ? 1.3 : 1);
    var dmg = math.max(power * minHit, power - t.baseMres * (t.has(Status.defDown) ? 0.3 : 0.6));
    final notes = <String>[];
    if (t.has(Status.guarded)) dmg *= 0.6;
    if (t.has(Status.defending)) dmg *= 0.6;
    if (t.has(Status.broken)) {
      dmg *= 1.4 + (a.hasPerk('opportunist') ? 0.25 : 0);
      notes.add('пробит');
    }
    dmg *= _shieldMul(t, notes);
    final d = math.max(1, dmg.round());
    _applyDamage(a, t, d);
    log.add('${a.name} пускает искру из посоха — ${t.name}: $d урона${notes.isEmpty ? '' : ' (${notes.join(', ')})'}.');
    _flushStood(log);
    _fx(log, FxKind.hit, actor: a.key, target: t.key, amount: d, anim: 'spark', big: d >= t.maxHp * 0.25);
    if (!t.alive) {
      log.add(_downText(t));
      _fx(log, FxKind.down, target: t.key, anim: 'smoke');
    } else {
      _stanceHit(t, 1, log);
    }
    _checkPhase(t, log);
  }

  void _armorOn(Combatant a, List<String> log) {
    if (!canArmor(a)) {
      log.add('${a.name}: доспех не отвечает — не хватает маны.');
      return;
    }
    a.cooldowns['armor'] = 999;
    a.statuses[Status.armored] = armorTurns;
    log.add('${a.name} надевает магический доспех! Камень и манатит смыкаются вокруг тела.');
    _fx(log, FxKind.status, actor: a.key, target: a.key, anim: 'aura', text: 'доспех!', big: true);
  }

  void _flee(Combatant a, List<String> log) {
    if (!group.canFlee) {
      log.add('Сбежать отсюда нельзя!');
      return;
    }
    final ourAgi = party.where((p) => p.alive).map((p) => p.agi).fold<int>(0, (x, y) => x > y ? x : y);
    final theirAgi = enemies.where((e) => e.alive).map((e) => e.agi).fold<int>(0, (x, y) => x > y ? x : y);
    if (ourAgi >= theirAgi) {
      log.add('Отряд убегает!');
      _fx(log, FxKind.flee, text: 'побег');
      outcome = BattleOutcome.fled;
    } else {
      log.add('Сбежать не вышло: враги быстрее (Ловкость $ourAgi против $theirAgi).');
      _fx(log, FxKind.flee, text: 'не вышло');
    }
  }

  void _castSpell(Combatant a, SpellCmd cmd, List<String> log) {
    _spellNow = cmd.spellId;
    try {
      _castNow(a, cmd, log);
    } finally {
      _spellNow = null;
    }
  }

  void _castNow(Combatant a, SpellCmd cmd, List<String> log) {
    final s = spellById[cmd.spellId]!;
    final cost = costOf(a, s);
    if (a.mp < cost) {
      log.add('${a.name}: не хватает маны на «${s.name}».');
      return;
    }
    a.mp -= cost;
    usage.add(UsageEvent(a.sheet?.id ?? a.key, spellId: s.id, silent: cmd.silent));
    final rank = a.sheet?.magicRank(s.element) ?? 0;
    log.add(cmd.silent ? '${a.name} без слов: «${s.name}»!' : '«${s.name}»!');
    _fx(log, FxKind.cast, actor: a.key, anim: s.onAllies ? 'heal' : 'circle', text: cmd.silent ? 'без слов' : null);
    if (s.onAllies) {
      final targets = s.target == SpellTarget.allAllies
          ? party.where((p) => p.alive).toList()
          : [_target(cmd.target, enemySide: false)];
      for (final t in targets) {
        if (s.cures) {
          final removed = [Status.poisoned, Status.burning, Status.blinded, Status.stunned, Status.frozen]
              .where(t.has)
              .toList();
          for (final r in removed) {
            t.statuses.remove(r);
          }
          log.add(removed.isEmpty ? '${t.name}: снимать нечего.' : '${t.name} очищен.');
          _fx(log, FxKind.status, target: t.key, anim: 'heal', text: 'очищен');
        }
        if (s.applies != null) {
          t.statuses[s.applies!] = s.turns;
          log.add('${t.name}: ${s.applies!.title.toLowerCase()}.');
          _fx(log, FxKind.status, target: t.key, anim: s.applies == Status.guarded ? 'shield' : 'boost',
              text: s.applies!.title.toLowerCase());
        }
        if (s.power > 0 && !s.cures && s.applies == null) {
          final amount = s.power + a.magicPower ~/ 2 + rank * 4;
          final before = t.hp;
          t.hp = math.min(t.maxHp, t.hp + amount);
          log.add(t.hp > before ? '${t.name} +${t.hp - before} здоровья.' : '${t.name}: здоровье и так полное.');
          _fx(log, FxKind.heal, target: t.key, amount: t.hp - before, anim: 'heal');
        }
      }
      return;
    }
    final targets =
        s.target == SpellTarget.allEnemies ? enemies.where((e) => e.alive).toList() : [_target(cmd.target, enemySide: true)];
    final wide = a.hasPerk('archmage') || (a.sheet?.hasSet('set_archmage') ?? false);
    var scale = s.target == SpellTarget.allEnemies && !wide ? 0.75 : 1.0;
    final trait = a.weaponTrait;
    if (trait == 'spellpower') scale *= 1.1;
    if ((a.sheet?.hasSet('set_north') ?? false) && (s.element == MagicElement.water || s.element == MagicElement.wind)) {
      scale *= 1.15;
    }
    for (final t in targets) {
      _magical(a, t, s.element, (s.power + rank * 4) * scale, log, applies: s.applies, turns: s.turns);
      if (trait == 'chill' && t.alive && (s.element == MagicElement.water || s.element == MagicElement.wind)) {
        t.statuses[Status.slowed] = 1;
      }
    }
    if (trait == 'manasteal') a.mp = math.min(a.maxMp, a.mp + 3);
    if (trait == 'tide') a.hp = math.min(a.maxHp, a.hp + (a.maxHp * 0.05).round());
  }

  void _technique(Combatant a, TechCmd cmd, List<String> log) {
    final tech = techniqueById[cmd.techId]!;
    if ((a.cooldowns[tech.id] ?? 0) > 0) {
      log.add('${a.name}: «${tech.name}» ещё не готов.');
      return;
    }
    final cut = a.sheet?.heroClass == 'sword' ? 1 : 0;
    if (tech.cooldown > 0) a.cooldowns[tech.id] = math.max(1, tech.cooldown - cut) + 1;
    usage.add(UsageEvent(a.sheet?.id ?? a.key, techId: tech.id));
    final rank = tech.perk != null ? 2 : (a.sheet?.swordRank(tech.school) ?? 0);
    final bonus = 1 + 0.1 * rank;
    _techStance = 1 +
        (a.hasPerk('breaker') ? 1 : 0) +
        (a.sheet?.heroClass == 'sword' && a.sheet!.classTier2 ? 1 : 0) +
        (a.sheet?.heroClass == 'sword' && a.sheet!.classTier3 ? 1 : 0);
    _techActor = a;
    _spellNow = 'tech:${tech.school.name}';
    try {
      _techSwitch(a, tech, cmd, bonus, rank, log);
    } finally {
      _techStance = 0;
      _techActor = null;
      _spellNow = null;
    }
  }

  /// Сколько стойки сбивает текущий приём (0 — сейчас не приём) и кто его применяет.
  int _techStance = 0;
  Combatant? _techActor;

  void _techSwitch(Combatant a, Technique tech, TechCmd cmd, double bonus, int rank, List<String> log) {
    switch (tech.kind) {
      case TechKind.counter:
        {
          a.statuses[Status.counter] = 1;
          a.counterNegate = tech.id == 'mirror_flow' ? 1.0 : (rank >= 2 ? 1.0 : (rank == 1 ? 0.75 : 0.5));
          a.counterMult = tech.mult * bonus * ((a.sheet?.hasPerk('riposte') ?? false) ? 1.3 : 1.0);
          log.add('${a.name}: «${tech.name}». Ждёт удара…');
          _fx(log, FxKind.guard, actor: a.key, anim: 'shield', text: 'стойка');
        }
      case TechKind.sweep:
        {
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'boost', text: tech.name);
          for (final t in enemies.where((e) => e.alive).toList()) {
            _physical(a, t, tech.mult * bonus, log, verb: 'задевает');
          }
        }
      case TechKind.multi:
        {
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'boost', text: tech.name);
          for (var i = 0; i < tech.hits; i++) {
            final t = _target(cmd.target, enemySide: true);
            if (!t.alive) break;
            _physical(a, t, tech.mult * bonus, log, verb: 'режет');
          }
        }
      case TechKind.feint:
        {
          final t = _target(cmd.target, enemySide: true);
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'boost', text: tech.name);
          _physical(a, t, tech.mult * bonus, log, verb: 'обманывает и бьёт');
          if (t.alive) {
            t.statuses[Status.defDown] = 2;
            log.add('${t.name} открылся: защита падает.');
            _fx(log, FxKind.status, target: t.key, text: 'защита ↓', anim: 'spark');
          }
        }
      case TechKind.blind:
        {
          final t = _target(cmd.target, enemySide: true);
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'boost', text: tech.name);
          _physical(a, t, tech.mult * bonus, log, verb: 'швыряет песок в');
          if (t.alive) {
            t.statuses[Status.blinded] = 2;
            log.add('${t.name} ничего не видит!');
            _fx(log, FxKind.status, target: t.key, text: 'ослеп', anim: 'smoke');
          }
        }
      case TechKind.disturb:
        {
          final t = _target(cmd.target, enemySide: true);
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'spark', text: tech.name);
          _physical(a, t, tech.mult * bonus, log, verb: 'сбивает поток маны у');
          if (t.alive) {
            final removed = [Status.atkUp, Status.guarded, Status.defending, Status.counter].where(t.has).toList();
            for (final st in removed) {
              t.statuses.remove(st);
            }
            final next = t.nextMove;
            final interrupt = next != null &&
                (next.kind == MoveKind.spell || next.kind == MoveKind.heal || next.kind == MoveKind.howl || next.kind == MoveKind.dispel);
            if (interrupt) {
              t.patternIndex++;
              t.statuses[Status.stunned] = 1;
              log.add('«${next.name}» сорвано! ${t.name} сбит с толку.');
              _fx(log, FxKind.status, target: t.key, text: 'сорвано!', anim: 'spark', big: true);
            } else if (removed.isNotEmpty) {
              log.add('С ${t.name} слетают усиления.');
              _fx(log, FxKind.status, target: t.key, text: 'усиления сняты', anim: 'smoke');
            }
          }
        }
      case TechKind.grab:
        {
          final t = _target(cmd.target, enemySide: true);
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'boost', text: tech.name);
          _physical(a, t, tech.mult * bonus, log, verb: 'бросает о землю');
          if (t.alive) {
            t.statuses[Status.defDown] = 2;
            if (!group.boss && _control(t, Status.stunned, log)) {
              log.add('${t.name} оглушён и открылся!');
            } else {
              log.add('${t.name} открылся: защита падает.');
            }
            _fx(log, FxKind.status, target: t.key, text: group.boss ? 'защита ↓' : 'оглушён', anim: 'spark');
          }
        }
      case TechKind.strike:
      case TechKind.first:
        {
          final t = _target(cmd.target, enemySide: true);
          log.add('${a.name}: «${tech.name}»!');
          _fx(log, FxKind.cast, actor: a.key, anim: 'boost', text: tech.name);
          _physical(a, t, tech.mult * bonus, log, verb: 'бьёт');
          if (tech.id == 'parry_strike') a.statuses[Status.defending] = 1;
        }
    }
  }

  void _useItem(Combatant a, ItemCmd cmd, List<String> log) {
    final item = itemById[cmd.itemId];
    if (item == null || (_items[cmd.itemId] ?? 0) <= 0) {
      log.add('${a.name}: предмет закончился.');
      return;
    }
    _items[cmd.itemId] = _items[cmd.itemId]! - 1;
    usedItems[cmd.itemId] = (usedItems[cmd.itemId] ?? 0) + 1;
    final t = _target(cmd.target, enemySide: false);
    final hpBefore = t.hp;
    final mpBefore = t.mp;
    final herbal = (a.sheet?.hasPerk('herbalist') ?? false) ? 1.5 : 1.0;
    t.hp = math.min(t.maxHp, t.hp + (item.hp * herbal).round());
    t.mp = math.min(t.maxMp, t.mp + item.mp);
    if (item.cures) {
      t.statuses.remove(Status.poisoned);
      t.statuses.remove(Status.burning);
      t.statuses.remove(Status.blinded);
    }
    final parts = <String>[];
    if (t.hp > hpBefore) parts.add('+${t.hp - hpBefore} здоровья');
    if (t.mp > mpBefore) parts.add('+${t.mp - mpBefore} маны');
    if (item.cures) parts.add('очищен');
    log.add('${a.name} даёт ${t.name == a.name ? 'себе' : t.name} «${item.name}»: ${parts.isEmpty ? 'без эффекта' : parts.join(', ')}.');
    _fx(log, FxKind.heal, actor: a.key, target: t.key, amount: t.hp - hpBefore, anim: 'heal',
        text: t.mp > mpBefore ? '+${t.mp - mpBefore} маны' : null);
    if (a.hasPerk('field_medic') && item.hp > 0) {
      for (final m in party.where((m) => m.alive && m != t)) {
        final before = m.hp;
        m.hp = math.min(m.maxHp, m.hp + (item.hp * herbal * 0.5).round());
        if (m.hp > before) _fx(log, FxKind.heal, target: m.key, amount: m.hp - before, anim: 'heal', text: 'медик');
      }
      log.add('Полевой медик: остальным — половина.');
    }
  }

  // ------------------------------------------------------------------ ходы врагов

  void _enemyTurn(Combatant e, List<String> log) {
    final move = e.nextMove;
    e.patternIndex++;
    if (move == null) return;
    final alive = party.where((p) => p.alive).toList();
    if (alive.isEmpty) return;
    // ближний бой достаёт только передний ряд (пока там кто-то стоит); вызов притягивает удары
    final melee = move.kind == MoveKind.hit || move.kind == MoveKind.stunHit || move.kind == MoveKind.poisonHit;
    final front = alive.where((p) => !p.back).toList();
    final pool = melee && front.isNotEmpty ? front : alive;
    Combatant target = pool.first;
    var best = -1;
    for (final p in pool) {
      final d = e.damageFrom[p.key] ?? 0;
      if (d > best) {
        best = d;
        target = p;
      }
    }
    final taunt = pool.where((p) => p.has(Status.taunting));
    if (melee && taunt.isNotEmpty) target = taunt.first;
    switch (move.kind) {
      case MoveKind.hit:
        _physical(e, target, move.mult, log, verb: '— «${move.name}» —');
      case MoveKind.hitAll:
        {
          log.add('${e.name}: «${move.name}»!');
          _fx(log, FxKind.cast, actor: e.key, anim: 'circle_slash', text: move.name);
          for (final p in alive) {
            _physical(e, p, move.mult * (p.back ? 0.75 : 1.0), log, verb: 'задевает');
          }
        }
      case MoveKind.stunHit:
        {
          final d = _physical(e, target, move.mult, log, verb: '— «${move.name}» —');
          if (d > 0 && target.alive && !target.has(Status.defending)) {
            target.statuses[Status.stunned] = 1;
            log.add('${target.name} оглушён!');
            _fx(log, FxKind.status, target: target.key, text: 'оглушён', anim: 'spark');
          }
        }
      case MoveKind.poisonHit:
        {
          final d = _physical(e, target, move.mult, log, verb: '— «${move.name}» —');
          if (d > 0 && target.alive) {
            target.statuses[Status.poisoned] = 3;
            log.add('${target.name} отравлен!');
            _fx(log, FxKind.status, target: target.key, text: 'яд', anim: 'smoke');
          }
        }
      case MoveKind.howl:
        {
          for (final x in enemies.where((x) => x.alive)) {
            x.statuses[Status.atkUp] = 2;
          }
          log.add('${e.name}: «${move.name}». Враги в ярости!');
          _fx(log, FxKind.status, actor: e.key, target: e.key, text: 'ярость', anim: 'boost');
        }
      case MoveKind.heal:
        {
          final amount = (e.maxHp * move.mult).round();
          final before = e.hp;
          e.hp = math.min(e.maxHp, e.hp + amount);
          log.add('${e.name}: «${move.name}», +${e.hp - before} здоровья.');
          _fx(log, FxKind.heal, actor: e.key, target: e.key, amount: e.hp - before, anim: 'heal');
        }
      case MoveKind.guard:
        {
          e.statuses[Status.defending] = 1;
          log.add('${e.name}: «${move.name}».');
          _fx(log, FxKind.guard, actor: e.key, anim: 'shield');
        }
      case MoveKind.spell:
        {
          log.add('${e.name}: «${move.name}»!');
          _fx(log, FxKind.cast, actor: e.key, anim: 'circle', text: move.name);
          _magical(e, target, move.element ?? MagicElement.fire, 10 * move.mult, log);
        }
      case MoveKind.dispel:
        {
          log.add('${e.name}: «${move.name}»! Воздух дрожит — магия рассыпается.');
          _fx(log, FxKind.cast, actor: e.key, anim: 'circle', text: move.name);
          for (final p in alive) {
            final had = [Status.armored, Status.guarded, Status.atkUp, Status.counter].where(p.has).toList();
            for (final st in had) {
              p.statuses.remove(st);
            }
            if (had.contains(Status.armored)) {
              log.add('Доспех ${p.name} гаснет!');
              _fx(log, FxKind.status, target: p.key, anim: 'smoke', text: 'доспех погас');
            }
            _magical(e, p, MagicElement.wind, 6 * move.mult, log);
          }
        }
    }
  }

  // ------------------------------------------------------------------ урон

  int _physical(Combatant a, Combatant t, double mult, List<String> log,
      {required String verb, bool canCounter = true, int stanceDmg = 0, bool pierce = false, bool cleaveOk = true}) {
    if (!t.alive) return 0;
    if (a.has(Status.blinded)) {
      a.statuses.remove(Status.blinded);
      log.add('${a.name} бьёт вслепую и промахивается.');
      _fx(log, FxKind.miss, actor: a.key, target: t.key, text: 'мимо');
      return 0;
    }
    if (a.isEnemy && !t.isEnemy && !t.mirageUsed && (t.sheet?.hasSet('set_desert') ?? false)) {
      t.mirageUsed = true;
      log.add('${a.name} бьёт по миражу — ${t.name} уже в стороне.');
      _fx(log, FxKind.miss, actor: a.key, target: t.key, text: 'мираж');
      return 0;
    }
    final trait = a.isEnemy ? null : a.weaponTrait;
    var atk = a.baseAtk * mult;
    if (a.has(Status.atkUp)) atk *= 1.3;
    if (a.has(Status.armored)) atk *= 1.6;
    var def = t.baseDef.toDouble();
    if (t.has(Status.defDown)) def *= 0.5;
    if (pierce || trait == 'pierce') def *= 0.7;
    if (!t.isEnemy && !t.back && t.hasPerk('frontliner')) def += 3;
    // броня не гасит удар целиком: хотя бы малая часть проходит
    var dmg = math.max(1.0, math.max(atk * minHit, atk - def));
    final notes = <String>[];
    if (!a.isEnemy && a.back && !a.ranged) {
      dmg *= 0.6;
      notes.add('из второго ряда');
    }
    if (t.has(Status.broken)) {
      dmg *= 1.4 + (a.hasPerk('opportunist') ? 0.25 : 0);
      notes.add('пробит');
    }
    if (a.sheet?.heroClass == 'rogue' && a.sheet!.classTier2 && (t.has(Status.broken) || t.has(Status.stunned))) dmg *= 1.5;
    if (group.boss && (a.sheet?.hasSet('set_dragon') ?? false)) dmg *= 1.1;
    if (a.hp == a.maxHp && (a.sheet?.hasSet('set_captain') ?? false)) dmg *= 1.15;
    if (!t.isEnemy && t.back && t.hasPerk('backline')) dmg *= 0.8;
    if (weather == 'fog' && t.back) {
      dmg *= 0.8;
      notes.add('туман');
    }
    if ((a.sheet?.hasPerk('executioner') ?? false) && t.hp * 3 < t.maxHp) {
      dmg *= 1.3;
      notes.add('добивание');
    }
    // стихия оружия (врождённая или от зачарования кузнеца)
    final weapon = a.sheet?.weapon;
    final weaponEl = weapon == null ? null : MagicElement.byName(elementOf(weapon) ?? '');
    var stance = stanceDmg + (_techStance > 0 && a == _techActor ? _techStance : 0);
    if (weaponEl != null) {
      var bonus = 3.0 + plusOf(weapon!);
      if (t.weakSet.contains(weaponEl)) {
        bonus *= 2;
        stance += 2 + (a.hasPerk('elemental_mastery') ? 1 : 0);
        _reveal(t, weaponEl);
      }
      if (t.resistSet.contains(weaponEl)) bonus *= 0.3;
      dmg += bonus;
    }
    if (trait == 'stagger') stance += 1;
    if (a.sheet?.heroClass == 'sword' && a.sheet!.classTier3) stance += 1;
    if (a.agi > 0 && t.agi >= a.agi * 2) {
      dmg *= 0.5;
      notes.add('вскользь');
    }
    if (t.has(Status.defending)) dmg *= 0.5;
    if (t.has(Status.guarded)) dmg *= 0.6;
    if (t.has(Status.armored)) {
      dmg *= 0.55;
      notes.add('доспех');
    }
    if (!t.isEnemy && t.aura > 0) {
      dmg *= (1 - t.aura);
      notes.add('аура');
    }
    Combatant? counterBy;
    if (canCounter && t.has(Status.counter)) {
      dmg *= (1 - t.counterNegate);
      t.statuses.remove(Status.counter);
      counterBy = t;
      notes.add(t.counterNegate >= 1 ? 'принято на клинок' : 'смягчено стойкой');
    }
    if (!t.isEnemy && a.isEnemy && _bastion) dmg *= 0.9;
    dmg *= _shieldMul(t, notes);
    final d = math.max(1, dmg.round());
    _applyDamage(a, t, d);
    final tail = notes.isEmpty ? '' : ' (${notes.join(', ')})';
    log.add('${a.name} $verb ${t.name}: $d урона$tail.');
    _flushStood(log);
    _fx(log, FxKind.hit,
        actor: a.key,
        target: t.key,
        amount: d,
        anim: weaponEl != null
            ? elementAnim(weaponEl)
            : a.isEnemy
                ? (a.sprite.startsWith('mob:') || a.sprite.startsWith('boss:') ? 'claw' : 'slash')
                : 'slash',
        text: notes.isEmpty ? null : notes.first,
        big: d >= t.maxHp * 0.25);
    if (!t.alive) {
      log.add(_downText(t));
      _fx(log, FxKind.down, target: t.key, anim: 'smoke');
    }
    if (weaponEl != null && t.alive) _weaponEffect(t, weaponEl, log);
    if (t.alive && d > 0) _stanceHit(t, stance, log);
    if (trait == 'vamp' && d > 0) {
      final heal = math.max(1, (d * 0.15).round());
      a.hp = math.min(a.maxHp, a.hp + heal);
      _fx(log, FxKind.heal, target: a.key, amount: heal, anim: 'heal', text: 'вампиризм');
    }
    if (trait == 'poison' && t.alive && d > 0 && !t.has(Status.poisoned)) {
      t.statuses[Status.poisoned] = 2;
      _fx(log, FxKind.status, target: t.key, text: 'яд', anim: 'smoke');
    }
    if (trait == 'cleave' && cleaveOk && d > 0) {
      final other = enemies.where((e) => e.alive && e != t).toList();
      if (other.isNotEmpty) _physical(a, other.first, mult * 0.4, log, verb: 'задевает', canCounter: false, cleaveOk: false);
    }
    _checkPhase(t, log);
    if (counterBy != null && counterBy.alive && a.alive) {
      log.add('${counterBy.name} контратакует!');
      _physical(counterBy, a, counterBy.counterMult, log, verb: 'отвечает ударом по', canCounter: false);
    }
    return d;
  }

  void _magical(Combatant a, Combatant t, MagicElement el, double power, List<String> log,
      {Status? applies, int turns = 2, int stanceDmg = 0}) {
    if (!t.alive) return;
    var base = power + a.magicPower;
    final notes = <String>[];
    var apply = applies;
    var stance = stanceDmg;
    if (t.enemy != null) {
      if (t.weakSet.contains(el)) {
        base *= 1.5 + (a.hasPerk('elemental_mastery') ? 0.2 : 0);
        notes.add('уязвимость');
        stance += 2 + (a.hasPerk('elemental_mastery') ? 1 : 0);
        _reveal(t, el);
      } else if (t.resistSet.contains(el)) {
        base *= 0.5;
        notes.add('сопротивление');
      }
    }
    if (t.has(Status.wet) && el == MagicElement.wind) {
      base *= 1.2;
      t.statuses.remove(Status.wet);
      _control(t, Status.frozen, log);
      notes.add('ОБЛЕДЕНЕНИЕ');
    } else if (t.has(Status.wet) && el == MagicElement.fire) {
      base *= 0.6;
      t.statuses.remove(Status.wet);
      apply = null;
      notes.add('пар шипит');
    } else if (t.has(Status.burning) && el == MagicElement.water) {
      t.statuses.remove(Status.burning);
      notes.add('огонь погас');
    }
    if (t.has(Status.slowed) && el == MagicElement.earth) {
      base *= 1.3;
      notes.add('увяз');
    }
    final wm = weatherMul(el);
    if (wm != 1.0) {
      base *= wm;
      notes.add(wm > 1 ? 'погода +' : 'погода −');
    }
    if (notes.contains('ОБЛЕДЕНЕНИЕ') || notes.contains('пар шипит')) stance += 1;
    if (a.sheet?.heroClass == 'mage' && a.sheet!.classTier3) stance += 1;
    final mres = t.has(Status.defDown) ? t.baseMres ~/ 2 : t.baseMres;
    var dmg = math.max(1.0, base - mres);
    if (t.has(Status.guarded)) dmg *= 0.6;
    if (t.has(Status.armored)) dmg *= 0.55;
    if (t.has(Status.broken)) {
      dmg *= 1.4 + (a.hasPerk('opportunist') ? 0.25 : 0);
      notes.add('пробит');
    }
    if (!t.isEnemy && t.back && t.hasPerk('backline')) dmg *= 0.8;
    if (weather == 'fog' && t.back) {
      dmg *= 0.8;
      notes.add('туман');
    }
    if (group.boss && (a.sheet?.hasSet('set_dragon') ?? false)) dmg *= 1.1;
    if (!t.isEnemy && a.isEnemy && _bastion) dmg *= 0.9;
    dmg *= _shieldMul(t, notes);
    final d = math.max(1, dmg.round());
    _applyDamage(a, t, d);
    log.add('${t.name}: $d урона (${el.title.toLowerCase()}${notes.isEmpty ? '' : ', ${notes.join(', ')}'}).');
    _flushStood(log);
    final combo = notes.contains('ОБЛЕДЕНЕНИЕ')
        ? 'ice'
        : notes.contains('пар шипит')
            ? 'explosion'
            : null;
    _fx(log, FxKind.hit,
        actor: a.key,
        target: t.key,
        amount: d,
        anim: combo ?? elementAnim(el),
        text: notes.isEmpty ? null : notes.first,
        big: combo != null || d >= t.maxHp * 0.3);
    if (!t.alive) {
      log.add(_downText(t));
      _fx(log, FxKind.down, target: t.key, anim: 'smoke');
    } else if (apply != null &&
        (apply == Status.stunned || apply == Status.frozen ? _control(t, apply, log, turns: turns) : true)) {
      t.statuses[apply] = turns;
      log.add('${t.name}: ${apply.title.toLowerCase()}.');
      _fx(log, FxKind.status, target: t.key, text: apply.title.toLowerCase(), anim: 'spark');
    }
    if (t.alive && d > 0) _stanceHit(t, stance, log);
    _checkPhase(t, log);
  }

  /// Эффект стихийного оружия после удара — те же сочетания, что у магии.
  void _weaponEffect(Combatant t, MagicElement el, List<String> log) {
    String? text;
    switch (el) {
      case MagicElement.water:
        if (t.has(Status.burning)) {
          t.statuses.remove(Status.burning);
          text = 'огонь погас';
        } else {
          t.statuses[Status.wet] = 2;
          text = 'мокрый';
        }
      case MagicElement.fire:
        if (t.has(Status.wet)) {
          t.statuses.remove(Status.wet);
          text = 'пар';
        } else {
          t.statuses[Status.burning] = 1;
          text = 'горит';
        }
      case MagicElement.wind:
        if (t.has(Status.wet)) {
          t.statuses.remove(Status.wet);
          if (_control(t, Status.frozen, log)) text = 'ОБЛЕДЕНЕНИЕ';
        }
      case MagicElement.earth:
        t.statuses[Status.slowed] = 1;
        text = 'увяз';
      case MagicElement.heal:
        break;
    }
    if (text != null) {
      log.add('${t.name}: $text.');
      _fx(log, FxKind.status, target: t.key, text: text, anim: 'spark');
    }
  }

  /// Босс на половине здоровья меняет ходы (вторая фаза).
  void _checkPhase(Combatant t, List<String> log) {
    final e = t.enemy;
    if (e == null || t.phased || !t.alive || e.phase2.isEmpty || t.hp * 2 > t.maxHp) return;
    t.phased = true;
    t.patternIndex = 0;
    t.statuses[Status.atkUp] = 2;
    log.add(e.phase2Text.isEmpty ? '${t.name} меняет тактику!' : e.phase2Text);
    if (e.phase2Weak.isNotEmpty) log.add('${t.name}: слабости изменились — ищи новые!');
    _fx(log, FxKind.status, target: t.key, anim: 'explosion', text: 'вторая фаза!', big: true);
  }

  final List<Combatant> _stood = [];

  /// Для испытаний: кто-то из отряда падал без сил.
  bool someoneFell = false;
  final List<String> _reviveLog = [];

  /// Испытания есть только у настоящих боссов (не «продержись», не тренировка).
  bool get hasMedals => group.boss && group.survive == 0 && !group.nonLethal;

  /// Сколько раундов на испытание «быстро».
  int get parRounds => bossPar[group.id] ?? 8;

  /// Испытания: без зелий, быстро, все живы.
  List<bool> get medals => [usedItems.isEmpty, round <= parRounds, !someoneFell];

  /// Мастер-Страж жив — весь отряд получает на 10% меньше урона.
  bool get _bastion => party.any((p) => p.alive && p.sheet?.heroClass == 'guard' && p.sheet!.classTier3);

  /// Бессмертный встаёт, если добили не пробитым (до трёх раз).
  void _reviveCheck(Combatant t) {
    if (t.alive || !t.isEnemy || !(t.enemy?.revive ?? false) || t.has(Status.broken) || t.revives >= 3) return;
    t.revives++;
    t.hp = (t.maxHp * 0.35).round();
    _reviveLog.add('${t.name} встаёт снова — бессмертная! Добить можно только пробитую.');
  }

  void _applyDamage(Combatant a, Combatant t, int d) {
    t.hp = math.max(0, t.hp - d);
    if (!t.alive && !t.isEnemy && t.bond >= 2 && !t.stoodFast && !group.nonLethal) {
      t.hp = 1;
      t.stoodFast = true;
      _stood.add(t);
    }
    if (!t.alive && !t.isEnemy) someoneFell = true;
    _reviveCheck(t);
    if (t.alive && !t.isEnemy && !t.secondWindUsed && t.hasPerk('second_wind') && t.hp * 4 < t.maxHp) {
      t.secondWindUsed = true;
      t.hp = math.min(t.maxHp, t.hp + (t.maxHp * 0.3).round());
      _winded.add(t);
    }
    if (d > 0 && a.isTwin && t.isEnemy) _link(5);
    if (d > 0 && t.isTwin && a.isEnemy) _link(3);
    t.damageFrom[a.key] = (t.damageFrom[a.key] ?? 0) + d;
    if (!t.alive && t.isEnemy) defeatedEnemyIds.add(t.enemy!.id);
  }

  final List<Combatant> _winded = [];

  /// Сообщить, кто устоял благодаря друзьям (и кому открылось второе дыхание).
  void _flushStood(List<String> log) {
    for (final t in _stood) {
      log.add('${t.name} держится на ногах ради друзей!');
      _fx(log, FxKind.status, target: t.key, anim: 'aura', text: 'плечом к плечу');
    }
    _stood.clear();
    for (final t in _winded) {
      log.add('${t.name}: второе дыхание!');
      _fx(log, FxKind.heal, target: t.key, anim: 'heal', text: 'второе дыхание');
    }
    _winded.clear();
  }

  String _downText(Combatant t) {
    if (t.isEnemy) return group.nonLethal ? '${t.name} сдаётся.' : '${t.name} повержен.';
    return '${t.name} без сил!';
  }

  void _endOfRound(List<String> log) {
    if (group.scriptedLoss && round >= 4 && party.any((p) => p.alive)) {
      // так решила судьба: враг просто заканчивает бой
      final foe = enemies.firstWhere((e) => e.alive, orElse: () => enemies.first);
      log.add('${foe.name}: «Достаточно».');
      for (final p in party.where((p) => p.alive)) {
        _fx(log, FxKind.hit, actor: foe.key, target: p.key, amount: p.hp, anim: 'slash', big: true);
        p.hp = 0;
      }
      log.add('Один шаг. Один удар. Вы даже не успели понять, кто из вас упал первым.');
      return;
    }
    // питомец кусает первого живого врага
    if (petName != null && petPower > 0 && party.any((p) => p.alive)) {
      final targets = enemies.where((e) => e.alive).toList();
      if (targets.isNotEmpty) {
        final t = targets.first;
        final d = math.max(1, petPower - t.baseDef ~/ 3);
        t.hp = math.max(0, t.hp - d);
        _reviveCheck(t);
        log.add('$petName кусает ${t.name}: $d урона.');
        _fx(log, FxKind.hit, target: t.key, amount: d, anim: 'claw', text: petName);
        if (!t.alive) {
          log.add(_downText(t));
          _fx(log, FxKind.down, target: t.key, anim: 'smoke');
          defeatedEnemyIds.add(t.enemy!.id);
        }
      }
    }
    for (final c in all.where((c) => c.alive).toList()) {
      if (c.has(Status.burning)) {
        final d = math.max(2, (c.maxHp * 0.08).round());
        c.hp = math.max(0, c.hp - d);
        _reviveCheck(c);
        log.add('${c.name} горит: $d урона.');
        _fx(log, FxKind.hit, target: c.key, amount: d, anim: 'fire', text: 'горит');
        if (!c.alive) {
          log.add(_downText(c));
          _fx(log, FxKind.down, target: c.key, anim: 'smoke');
          if (c.isEnemy) defeatedEnemyIds.add(c.enemy!.id);
        }
      }
      if (c.alive && c.has(Status.poisoned)) {
        final d = math.max(2, (c.maxHp * 0.06).round());
        c.hp = math.max(0, c.hp - d);
        _reviveCheck(c);
        log.add('${c.name}: яд, $d урона.');
        _fx(log, FxKind.hit, target: c.key, amount: d, anim: 'smoke', text: 'яд');
        if (!c.alive) {
          log.add(_downText(c));
          _fx(log, FxKind.down, target: c.key, anim: 'smoke');
          if (c.isEnemy) defeatedEnemyIds.add(c.enemy!.id);
        }
      }
      if (c.alive && (c.sheet?.hasPerk('mana_flow') ?? false)) c.mp = math.min(c.maxMp, c.mp + 2);
      if (c.alive && (c.sheet?.hasSet('set_manatite') ?? false)) c.mp = math.min(c.maxMp, c.mp + 3);
      if (c.alive && c.has(Status.armored)) {
        c.mp = math.max(0, c.mp - armorDrain);
        if (c.mp < armorDrain || c.statuses[Status.armored]! <= 1) {
          c.statuses.remove(Status.armored);
          log.add(c.mp < armorDrain ? '${c.name}: мана кончилась — доспех гаснет.' : '${c.name}: доспех гаснет и рассыпается в пыль.');
          _fx(log, FxKind.status, target: c.key, anim: 'smoke', text: 'доспех погас');
        }
      }
      c.statuses.remove(Status.defending);
      c.statuses.remove(Status.counter);
      for (final s in c.statuses.keys.toList()) {
        if (s == Status.frozen || s == Status.stunned || s == Status.blinded) continue;
        final left = c.statuses[s]! - 1;
        if (left <= 0) {
          c.statuses.remove(s);
        } else {
          c.statuses[s] = left;
        }
      }
      for (final k in c.cooldowns.keys.toList()) {
        c.cooldowns[k] = math.max(0, c.cooldowns[k]! - 1);
      }
      if (c.isEnemy && c.maxStance > 0 && c.stance == 0 && !c.has(Status.broken)) {
        c.stance = c.maxStance;
        log.add('${c.name} снова в стойке.');
      }
      if (c.isEnemy && c.alive && c.barrierBack > 0) {
        c.barrierBack--;
        if (c.barrierBack == 0 && (c.enemy?.barrier ?? false)) {
          c.statuses[Status.barrier] = 99;
          log.add('${c.name} снова закрывается барьером.');
        }
      }
    }
  }

  /// Записать здоровье и ману обратно в листы персонажей.
  void writeBack() {
    for (final p in party) {
      final s = p.sheet;
      if (s == null) continue;
      s.hp = group.nonLethal ? math.max(p.hp, s.maxHp ~/ 2) : math.max(1, p.hp);
      s.mp = p.mp;
      s.clampVitals();
    }
  }
}
