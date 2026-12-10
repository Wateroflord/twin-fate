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

  /// [bond] — дружба с отрядом: 1 — +2 к атаке и защите, 2 — ещё и «плечом к плечу» (раз за бой не падает).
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
        baseAtk: ((s.attack + (bond >= 1 ? 2 : 0) + (bond >= 2 ? 1 : 0)) * _moodMul(mood)).round(),
        baseDef: s.defense + (bond >= 1 ? 2 : 0),
        baseMres: s.magicDefense,
        baseAgi: s.stat(Stat.agi) + (s.hasPerk('demon_eye') ? 3 : 0),
        magicPower: (s.magicPower * _moodMul(mood)).round(),
        sheet: s,
        aura: s.aura,
        bond: bond,
      );

  factory Combatant.fromEnemy(EnemyDef d, int index, String suffix) => Combatant._(
        key: 'e:$index',
        name: suffix.isEmpty ? d.name : '${d.name} $suffix',
        sprite: d.sprite,
        isEnemy: true,
        hp: d.hp,
        maxHp: d.hp,
        mp: 0,
        maxMp: 0,
        baseAtk: d.atk,
        baseDef: d.def,
        baseMres: d.mres,
        baseAgi: d.agi,
        magicPower: d.intel * 2,
        enemy: d,
      );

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

  /// Следующий ход врага (чтобы показывать подсказку «готовит: …»).
  EnemyMove? get nextMove => moveAt(0);

  /// Ход врага через [offset] ходов (Глаз предвидения показывает на один дальше).
  EnemyMove? moveAt(int offset) {
    final p = phased && (enemy?.phase2.isNotEmpty ?? false) ? enemy!.phase2 : enemy?.pattern;
    if (p == null || p.isEmpty) return null;
    return p[(patternIndex + offset) % p.length];
  }
}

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

enum BattleOutcome { ongoing, won, lost, fled }

/// Что показать на экране боя: кто бьёт, по кому, сколько, какой эффект.
/// line — сколько строк лога уже написано к этому моменту (чтобы текст шёл вместе с анимацией).
enum FxKind { cast, chant, hit, miss, heal, status, guard, down, skip, flee }

class BattleFx {
  const BattleFx(this.kind,
      {required this.line, this.actor, this.target, this.amount = 0, this.anim, this.text, this.hpAfter, this.mpAfter, this.big = false});
  final FxKind kind;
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
      this.armorTurns = 0})
      : party = [for (final s in partySheets) Combatant.fromSheet(s, bond: bonds[s.id] ?? 0, mood: moods[s.id])],
        enemies = _makeEnemies(group),
        _items = Map.of(items);

  static List<Combatant> _makeEnemies(EncounterGroup g) {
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
      out.add(Combatant.fromEnemy(def, i, suffix));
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
  BattleOutcome outcome = BattleOutcome.ongoing;

  Iterable<Combatant> get all => [...party, ...enemies];
  Combatant? byKey(String k) {
    for (final c in all) {
      if (c.key == k) return c;
    }
    return null;
  }

  int itemsLeft(String id) => _items[id] ?? 0;
  List<String> get battleItems =>
      [for (final e in _items.entries) if (e.value > 0 && (itemById[e.key]?.usableInBattle ?? false)) e.key];

  int get xpReward => enemies.where((e) => survived || !e.alive).fold(0, (a, e) => a + e.enemy!.xp);
  int get moneyReward => group.nonLethal ? 0 : enemies.where((e) => !e.alive).fold(0, (a, e) => a + e.enemy!.money);
  Map<String, int> get drops {
    final out = <String, int>{};
    if (group.nonLethal) return out;
    for (final e in enemies.where((e) => !e.alive)) {
      e.enemy!.drops.forEach((k, v) => out[k] = (out[k] ?? 0) + v);
    }
    return out;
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
      if (cmd is DefendCmd || cmd is ArmorCmd || (cmd is TechCmd && techniqueById[cmd.techId]?.kind == TechKind.counter)) prio = 2;
      order.add((actor: p, cmd: cmd, prio: prio));
    }
    for (final e in enemies.where((e) => e.alive)) {
      order.add((actor: e, cmd: null, prio: e.nextMove?.kind == MoveKind.guard ? 2 : 0));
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
        if (cmd is SpellCmd && !cmd.silent) {
          final s = spellById[cmd.spellId]!;
          log.add('${a.name} читает заклинание: «${s.chant}»');
          _fx(log, FxKind.chant, actor: a.key, anim: 'aura');
          chants.add((actor: a, cmd: cmd));
        } else {
          _partyTurn(a, cmd, log);
        }
      }
      _checkOutcome();
    }

    // Заклинания вслух — в конце раунда (если чтеца не оглушили).
    for (final c in chants) {
      if (outcome != BattleOutcome.ongoing) break;
      if (!c.actor.alive) continue;
      _castSpell(c.actor, c.cmd, log);
      _checkOutcome();
    }

    if (outcome == BattleOutcome.ongoing) _endOfRound(log);
    _checkOutcome();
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
          _physical(a, t, 1.0, log, verb: 'бьёт');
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
          log.add('${a.name} защищается.');
          _fx(log, FxKind.guard, actor: a.key, anim: 'shield');
        }
      case ArmorCmd():
        _armorOn(a, log);
      case FleeCmd():
        _flee(a, log);
    }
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
          log.add('${t.name} +${t.hp - before} здоровья.');
          _fx(log, FxKind.heal, target: t.key, amount: t.hp - before, anim: 'heal');
        }
      }
      return;
    }
    final targets =
        s.target == SpellTarget.allEnemies ? enemies.where((e) => e.alive).toList() : [_target(cmd.target, enemySide: true)];
    final scale = s.target == SpellTarget.allEnemies ? 0.75 : 1.0;
    for (final t in targets) {
      _magical(a, t, s.element, (s.power + rank * 4) * scale, log, applies: s.applies, turns: s.turns);
    }
  }

  void _technique(Combatant a, TechCmd cmd, List<String> log) {
    final tech = techniqueById[cmd.techId]!;
    if ((a.cooldowns[tech.id] ?? 0) > 0) {
      log.add('${a.name}: «${tech.name}» ещё не готов.');
      return;
    }
    if (tech.cooldown > 0) a.cooldowns[tech.id] = tech.cooldown + 1;
    usage.add(UsageEvent(a.sheet?.id ?? a.key, techId: tech.id));
    final rank = tech.perk != null ? 2 : (a.sheet?.swordRank(tech.school) ?? 0);
    final bonus = 1 + 0.1 * rank;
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
            if (!group.boss) {
              t.statuses[Status.stunned] = 1;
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
  }

  // ------------------------------------------------------------------ ходы врагов

  void _enemyTurn(Combatant e, List<String> log) {
    final move = e.nextMove;
    e.patternIndex++;
    if (move == null) return;
    final alive = party.where((p) => p.alive).toList();
    if (alive.isEmpty) return;
    Combatant target = alive.first;
    var best = -1;
    for (final p in alive) {
      final d = e.damageFrom[p.key] ?? 0;
      if (d > best) {
        best = d;
        target = p;
      }
    }
    switch (move.kind) {
      case MoveKind.hit:
        _physical(e, target, move.mult, log, verb: '— «${move.name}» —');
      case MoveKind.hitAll:
        {
          log.add('${e.name}: «${move.name}»!');
          _fx(log, FxKind.cast, actor: e.key, anim: 'circle_slash', text: move.name);
          for (final p in alive) {
            _physical(e, p, move.mult, log, verb: 'задевает');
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

  int _physical(Combatant a, Combatant t, double mult, List<String> log, {required String verb, bool canCounter = true}) {
    if (!t.alive) return 0;
    if (a.has(Status.blinded)) {
      a.statuses.remove(Status.blinded);
      log.add('${a.name} бьёт вслепую и промахивается.');
      _fx(log, FxKind.miss, actor: a.key, target: t.key, text: 'мимо');
      return 0;
    }
    var atk = a.baseAtk * mult;
    if (a.has(Status.atkUp)) atk *= 1.3;
    if (a.has(Status.armored)) atk *= 1.6;
    var def = t.baseDef.toDouble();
    if (t.has(Status.defDown)) def *= 0.5;
    var dmg = math.max(1.0, atk - def);
    final notes = <String>[];
    if ((a.sheet?.hasPerk('executioner') ?? false) && t.hp * 3 < t.maxHp) {
      dmg *= 1.3;
      notes.add('добивание');
    }
    // стихия оружия (врождённая или от зачарования кузнеца)
    final weapon = a.sheet?.weapon;
    final weaponEl = weapon == null ? null : MagicElement.byName(elementOf(weapon) ?? '');
    if (weaponEl != null) {
      var bonus = 3.0 + plusOf(weapon!);
      if (t.enemy?.weak.contains(weaponEl) ?? false) bonus *= 2;
      if (t.enemy?.resist.contains(weaponEl) ?? false) bonus *= 0.3;
      dmg += bonus;
    }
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
    final d = dmg.round();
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
    _checkPhase(t, log);
    if (counterBy != null && counterBy.alive && a.alive) {
      log.add('${counterBy.name} контратакует!');
      _physical(counterBy, a, counterBy.counterMult, log, verb: 'отвечает ударом по', canCounter: false);
    }
    return d;
  }

  void _magical(Combatant a, Combatant t, MagicElement el, double power, List<String> log,
      {Status? applies, int turns = 2}) {
    if (!t.alive) return;
    var base = power + a.magicPower;
    final notes = <String>[];
    var apply = applies;
    if (t.enemy != null) {
      if (t.enemy!.weak.contains(el)) {
        base *= 1.5;
        notes.add('уязвимость');
      } else if (t.enemy!.resist.contains(el)) {
        base *= 0.5;
        notes.add('сопротивление');
      }
    }
    if (t.has(Status.wet) && el == MagicElement.wind) {
      base *= 1.2;
      t.statuses.remove(Status.wet);
      t.statuses[Status.frozen] = 1;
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
    final mres = t.has(Status.defDown) ? t.baseMres ~/ 2 : t.baseMres;
    var dmg = math.max(1.0, base - mres);
    if (t.has(Status.guarded)) dmg *= 0.6;
    if (t.has(Status.armored)) dmg *= 0.55;
    final d = dmg.round();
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
    } else if (apply != null) {
      t.statuses[apply] = turns;
      log.add('${t.name}: ${apply.title.toLowerCase()}.');
      _fx(log, FxKind.status, target: t.key, text: apply.title.toLowerCase(), anim: 'spark');
    }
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
          t.statuses[Status.frozen] = 1;
          text = 'ОБЛЕДЕНЕНИЕ';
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
    _fx(log, FxKind.status, target: t.key, anim: 'explosion', text: 'вторая фаза!', big: true);
  }

  final List<Combatant> _stood = [];

  void _applyDamage(Combatant a, Combatant t, int d) {
    t.hp = math.max(0, t.hp - d);
    if (!t.alive && !t.isEnemy && t.bond >= 2 && !t.stoodFast && !group.nonLethal) {
      t.hp = 1;
      t.stoodFast = true;
      _stood.add(t);
    }
    t.damageFrom[a.key] = (t.damageFrom[a.key] ?? 0) + d;
    if (!t.alive && t.isEnemy) defeatedEnemyIds.add(t.enemy!.id);
  }

  /// Сообщить, кто устоял благодаря друзьям.
  void _flushStood(List<String> log) {
    for (final t in _stood) {
      log.add('${t.name} держится на ногах ради друзей!');
      _fx(log, FxKind.status, target: t.key, anim: 'aura', text: 'плечом к плечу');
    }
    _stood.clear();
  }

  String _downText(Combatant t) {
    if (t.isEnemy) return group.nonLethal ? '${t.name} сдаётся.' : '${t.name} повержен.';
    return '${t.name} без сил!';
  }

  void _endOfRound(List<String> log) {
    // питомец кусает первого живого врага
    if (petName != null && petPower > 0 && party.any((p) => p.alive)) {
      final targets = enemies.where((e) => e.alive).toList();
      if (targets.isNotEmpty) {
        final t = targets.first;
        final d = math.max(1, petPower - t.baseDef ~/ 3);
        t.hp = math.max(0, t.hp - d);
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
        log.add('${c.name}: яд, $d урона.');
        _fx(log, FxKind.hit, target: c.key, amount: d, anim: 'smoke', text: 'яд');
        if (!c.alive) {
          log.add(_downText(c));
          _fx(log, FxKind.down, target: c.key, anim: 'smoke');
          if (c.isEnemy) defeatedEnemyIds.add(c.enemy!.id);
        }
      }
      if (c.alive && (c.sheet?.hasPerk('mana_flow') ?? false)) c.mp = math.min(c.maxMp, c.mp + 2);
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
