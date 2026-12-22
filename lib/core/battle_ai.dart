/// Авто-бой: за бойца решает «толковый игрок». Используется кнопкой «Авто» в бою и ботом в тестах.
/// Чистый Dart, без случайности: одинаковая ситуация — одинаковый ход.
library;

import 'dart:math' as math;

import 'battle.dart';
import 'enemies.dart';
import 'items.dart';
import 'magic.dart';
import 'signatures.dart';
import 'sword.dart';

/// Насколько авто-бой бережёт запасы: зелья он пьёт, только если [useItems].
class AutoBattle {
  const AutoBattle({this.useItems = false, this.thriftyMana = false});
  final bool useItems;

  /// Беречь ману (для обычных монстров на карте).
  final bool thriftyMana;

  BattleCommand choose(Battle b, Combatant m) {
    final foes = b.enemies.where((e) => e.alive).toList();
    if (foes.isEmpty) return const DefendCmd();
    final sheet = m.sheet;
    final target = _focus(b, foes);

    // 1. спасти того, кто падает
    final hurt = b.party.where((p) => p.alive).toList()..sort((x, y) => _share(x).compareTo(_share(y)));
    final incoming = _incoming(b);
    final weakest = hurt.first;
    final danger = _share(weakest) < 0.35 || weakest.hp <= (incoming[weakest.key] ?? 0);
    if (danger) {
      final heal = _heal(b, m, weakest, hurt);
      if (heal != null) return heal;
      if (m == weakest && _share(m) < 0.25 && !m.has(Status.defending)) {
        if (sheet != null && b.canArmor(m)) return const ArmorCmd();
      }
    }

    // 2. комбо и умения
    if (b.canCombo(m)) {
      if (hurt.where((p) => _share(p) < 0.45).length >= 2) return ComboCmd('twin_shield', target.key);
      return ComboCmd(foes.length > 1 ? 'blade_storm' : 'stone_cannon', target.key);
    }
    if (b.canSignature(m)) {
      final sig = signatures[m.id]!;
      final healing = sig.kind == SigKind.healAll;
      final guarding = sig.kind == SigKind.guardAll;
      if (healing ? _share(weakest) < 0.7 : (guarding ? _heavySoon(b) || _share(weakest) < 0.6 : true)) {
        return SignatureCmd(target.key);
      }
    }
    // доспех — если бой обещает быть долгим
    if (b.group.boss && sheet != null && b.canArmor(m) && m.mp >= 24) {
      final foesHp = foes.fold<int>(0, (a, e) => a + e.hp);
      final perRound = b.party.where((p) => p.alive).fold<double>(0, (a, p) => a + _bestGuess(b, p, target));
      if (b.group.survive > 0 || foesHp > perRound * 5) return const ArmorCmd();
    }

    // 3. на бойца идёт тяжёлый удар, а он еле жив — защита
    if (m.hp <= (incoming[m.key] ?? 0) && _share(m) < 0.6) return const DefendCmd();

    // 4. лучший удар из доступных
    BattleCommand best = AttackCmd(target.key);
    var bestScore = _physical(b, m, target, 1.0);
    if (sheet != null) {
      for (final s in sheet.knownSpells) {
        if (s.onAllies) continue;
        final cost = b.costOf(m, s);
        if (m.mp < cost) continue;
        if (thriftyMana && !b.group.boss && m.mp - cost < m.maxMp * 0.35) continue;
        var score = 0.0;
        if (s.target == SpellTarget.allEnemies) {
          for (final t in foes) {
            score += _magic(b, m, s, t) * 0.75;
          }
        } else {
          score = _magic(b, m, s, target);
        }
        final silent = sheet.canSilent(s);
        if (!silent) score *= 0.9;
        // мана тоже чего-то стоит
        score -= cost * (thriftyMana && !b.group.boss ? 0.8 : 0.25);
        if (score > bestScore) {
          bestScore = score;
          best = SpellCmd(s.id, target.key, silent: silent);
        }
      }
      for (final t in sheet.knownTechniques) {
        if ((m.cooldowns[t.id] ?? 0) > 0) continue;
        var score = 0.0;
        switch (t.kind) {
          case TechKind.counter:
            continue;
          case TechKind.sweep:
            for (final e in foes) {
              score += _physical(b, m, e, t.mult);
            }
          case TechKind.multi:
            score = _physical(b, m, target, t.mult) * t.hits;
          default:
            score = _physical(b, m, target, t.mult);
        }
        if (t.kind == TechKind.feint || t.kind == TechKind.grab) score *= 1.15;
        if (score > bestScore) {
          bestScore = score;
          best = TechCmd(t.id, target.key);
        }
      }
    }
    // 5. бить нечем — хотя бы защититься или подлечить
    if (bestScore < 3) {
      if (_share(weakest) < 0.8) {
        final heal = _heal(b, m, weakest, hurt);
        if (heal != null) return heal;
      }
      return const DefendCmd();
    }
    return best;
  }

  /// Сколько урона боец обычно наносит за ход (грубо).
  double _bestGuess(Battle b, Combatant m, Combatant t) {
    var best = _physical(b, m, t, 1.0);
    for (final s in m.sheet?.knownSpells ?? const <Spell>[]) {
      if (!s.onAllies && m.mp >= b.costOf(m, s)) best = math.max(best, _magic(b, m, s, t));
    }
    return best;
  }

  static double _share(Combatant c) => c.hp / math.max(1, c.maxHp);

  /// Кого бить: защитников — раньше тех, кого они прикрывают; потом пробитых, потом почти добитых.
  Combatant _focus(Battle b, List<Combatant> foes) {
    bool guarded(Combatant e) =>
        (e.enemy?.guardedBy.isNotEmpty ?? false) && foes.any((g) => g != e && e.enemy!.guardedBy.contains(g.enemy?.id));
    final open = foes.where((e) => !guarded(e)).toList();
    final list = open.isEmpty ? foes : open;
    // бессмертного добивать только пробитым
    list.sort((x, y) {
      double w(Combatant e) =>
          e.hp.toDouble() * (e.has(Status.broken) ? 0.5 : 1) - (e.enemy != null && _healer(e.enemy!) ? 80 : 0);
      final c = w(x).compareTo(w(y));
      return c != 0 ? c : x.key.compareTo(y.key);
    });
    return list.first;
  }

  static bool _healer(EnemyDef e) => e.pattern.any((m) => m.kind == MoveKind.heal);

  /// Сколько урона бойцы получат в этот раунд по видимым намерениям врагов (грубо).
  Map<String, double> _incoming(Battle b) {
    final out = <String, double>{};
    for (final e in b.enemies.where((e) => e.alive && !e.has(Status.stunned) && !e.has(Status.frozen))) {
      final mv = e.nextMove;
      if (mv == null) continue;
      if (mv.kind == MoveKind.guard || mv.kind == MoveKind.howl || mv.kind == MoveKind.heal) continue;
      for (final p in b.party.where((p) => p.alive)) {
        final d = math.max(1.0, e.baseAtk * mv.mult * (e.has(Status.atkUp) ? 1.3 : 1) - p.baseDef);
        // бьёт всех или кого-то одного — берём худшее
        out[p.key] = (out[p.key] ?? 0) + (mv.kind == MoveKind.hitAll ? d : d * 0.6);
      }
    }
    return out;
  }

  bool _heavySoon(Battle b) => b.enemies.any((e) {
        final mv = e.alive ? e.nextMove : null;
        return mv != null && (mv.kind == MoveKind.hitAll || mv.mult >= 1.6);
      });

  BattleCommand? _heal(Battle b, Combatant m, Combatant weakest, List<Combatant> hurt) {
    final sheet = m.sheet;
    if (sheet == null) return null;
    final manyHurt = hurt.where((p) => _share(p) < 0.6).length >= 2;
    Spell? best;
    for (final s in sheet.knownSpells) {
      if (!s.onAllies || s.power <= 0 || s.cures || s.applies != null) continue;
      if (m.mp < b.costOf(m, s)) continue;
      if (best == null) {
        best = s;
        continue;
      }
      final all = s.target == SpellTarget.allAllies;
      final bestAll = best.target == SpellTarget.allAllies;
      if (manyHurt && all && !bestAll) {
        best = s;
      } else if (all == bestAll && s.power > best.power) {
        best = s;
      }
    }
    if (best != null) return SpellCmd(best.id, weakest.key, silent: sheet.canSilent(best));
    if (useItems) {
      ItemDef? pick;
      final need = weakest.maxHp - weakest.hp;
      for (final id in b.battleItems) {
        final d = itemById[id];
        if (d == null || d.hp <= 0 || b.itemsLeft(id) <= 0) continue;
        if (pick == null || (pick.hp < need && d.hp > pick.hp) || (d.hp >= need && d.hp < pick.hp)) pick = d;
      }
      if (pick != null) return ItemCmd(pick.id, weakest.key);
    }
    return null;
  }

  double _physical(Battle b, Combatant a, Combatant t, double mult) {
    var atk = a.baseAtk * mult;
    if (a.has(Status.atkUp)) atk *= 1.3;
    if (a.has(Status.armored)) atk *= 1.6;
    var def = t.baseDef.toDouble();
    if (t.has(Status.defDown)) def *= 0.5;
    var d = math.max(atk * Battle.minHit, atk - def);
    if (a.back && !a.ranged) d *= 0.6;
    if (t.has(Status.broken)) d *= 1.4;
    if (a.agi > 0 && t.agi >= a.agi * 2) d *= 0.5;
    if (t.has(Status.defending)) d *= 0.5;
    return math.min(d, t.hp + 6.0);
  }

  double _magic(Battle b, Combatant a, Spell s, Combatant t) {
    var base = (s.power + a.magicPower).toDouble();
    if (t.weakSet.contains(s.element)) {
      base *= 1.5;
    } else if (t.resistSet.contains(s.element)) {
      base *= 0.5;
    }
    if (t.has(Status.wet) && s.element == MagicElement.wind) base *= 1.35;
    if (t.has(Status.wet) && s.element == MagicElement.fire) base *= 0.6;
    base *= b.weatherMul(s.element);
    final mres = t.has(Status.defDown) ? t.baseMres ~/ 2 : t.baseMres;
    var d = math.max(1.0, base - mres);
    if (t.has(Status.broken)) d *= 1.4;
    // удар по слабости ещё и сбивает стойку
    if (t.weakSet.contains(s.element)) d *= 1.1;
    return math.min(d, t.hp + 6.0);
  }
}
