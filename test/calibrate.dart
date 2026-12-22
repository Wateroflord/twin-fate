// Настройка силы боссов ботом (не входит в обычные тесты): печатает таблицу для lib/core/boss_tune.dart.
// Запуск: dart run с обёрткой тестов; бот проходит игру, а перед каждым боссом перебирает множители.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/battle_ai.dart';
import 'package:twin_fate/core/boss_tune.dart';
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/core/items.dart';
import 'package:twin_fate/services/game_controller.dart';
import 'package:twin_fate/services/world_assets.dart';

import 'bot.dart';

/// Побочные боссы: в начале какой главы бот меряется с ними силой.
const sideBosses = <int, List<String>>{
  4: ['pack_leader', 'slime_king', 'cyclops', 'elite_wolf', 'elite_slime'],
  6: ['fire_spirit', 'elite_lizard'],
  7: ['sand_giant', 'elite_bandit'],
  8: ['frog_king', 'elite_bear'],
  9: ['jaw_tengu', 'elite_drake', 'arena_champ'],
  10: ['elite_slime2'],
  11: ['duel_r3', 'duel_final', 'exam_golem', 'legend_stag', 'legend_yeti'],
  12: ['legend_worm'],
  14: ['water_guardian', 'mad_archmage', 'nina_duel'],
  15: ['knights_open', 'reida_short', 'legend_knight', 'legend_lich'],
  16: ['legend_rex', 'biheiril_army', 'biheiril_army_trap'],
};

/// Последние бои арок — дольше обычных.
const longOnes = {'manatite_hydra', 'atofe', 'alexander', 'reida', 'orsted13', 'mad_archmage', 'legend_rex', 'legend_lich'};

class Sim {
  Sim(this.won, this.rounds, this.low, this.end);
  final bool won;
  final int rounds;
  final double low;
  final double end;
}

/// Игра «не думая»: лучшее заклинание в первого врага, умения и комбо по готовности, зелье — когда совсем плохо.
BattleCommand casual(Battle b, Combatant m) {
  final target = b.enemies.firstWhere((e) => e.alive, orElse: () => b.enemies.first).key;
  final low = b.party.where((p) => p.alive && p.hp < p.maxHp * 0.3).toList();
  if (low.isNotEmpty) {
    for (final id in b.battleItems) {
      if ((itemById[id]?.hp ?? 0) > 0 && b.itemsLeft(id) > 0) return ItemCmd(id, low.first.key);
    }
  }
  if (b.canCombo(m)) return ComboCmd(b.enemies.where((e) => e.alive).length > 1 ? 'blade_storm' : 'stone_cannon', target);
  if (b.canSignature(m)) return SignatureCmd(target);
  final spells = m.sheet!.knownSpells.where((s) => !s.onAllies && m.mp >= b.costOf(m, s)).toList()
    ..sort((x, y) => y.power - x.power);
  if (spells.isNotEmpty && spells.first.power + m.magicPower > m.baseAtk) {
    return SpellCmd(spells.first.id, target, silent: m.sheet!.canSilent(spells.first));
  }
  return AttackCmd(target);
}

Sim simulate(GameController c, EncounterGroup g, BossTune t, {bool dumb = false}) {
  final b = c.makeBattle(g, tune: t);
  const ai = AutoBattle(useItems: true);
  var low = 1.0;
  while (b.outcome == BattleOutcome.ongoing && b.round < 30) {
    final cmds = <String, BattleCommand>{};
    for (final m in b.party) {
      if (!m.alive || cmds.containsKey(m.key)) continue;
      final cmd = dumb ? casual(b, m) : ai.choose(b, m);
      cmds[m.key] = cmd;
      if (cmd is ComboCmd) {
        final p = b.partnerOf(m);
        if (p != null) cmds[p.key] = const PartnerCmd();
      }
    }
    b.resolveRound(cmds);
    low = math.min(low, Bot.hpShare(b));
  }
  return Sim(b.outcome == BattleOutcome.won, b.round, low, Bot.hpShare(b));
}

void main() {
  test('настройка боссов', () async {
    final c = GameController(await WorldAssets.load(), NoSaves());
    c.newGame('Бот');
    final out = <String>[];
    void tune(GameController c, EncounterGroup g) {
      if (g.scriptedLoss || g.id == 'mirror_self' || g.id == 'sword_exam') return;
      if (tuneOverrides.containsKey(g.id)) return;
      final ch = c.state.chapter;
      final survive = g.survive > 0;
      final wantRounds = survive ? 0 : (ch <= 4 ? 4 : ch <= 7 ? 5 : 6) + (longOnes.contains(g.id) ? 2 : 0);
      final wantLow = ch <= 4 ? 0.68 : 0.6;
      for (final p in c.state.partySheets) {
        p.hp = p.maxHp;
        p.mp = p.maxMp;
      }
      BossTune? best;
      Sim? bestSim;
      var bestScore = 1e9;
      for (var hp = 0.8; hp < 6; hp *= 1.12) {
        if (survive && (hp < 0.99 || hp > 1.1)) {
          if (hp < 0.99) continue;
          break;
        }
        final h = survive ? 1.0 : hp;
        for (var atk = 0.8; atk < 4.2; atk *= 1.09) {
          final s = simulate(c, g, BossTune(h, atk));
          if (!s.won) break;
          // запас: чуть более сильный босс тоже должен падать
          if (!simulate(c, g, BossTune(h * 1.12, atk * 1.12)).won) break;
          // и у игрока, который бьёт не думая, шанс должен быть
          final d = simulate(c, g, BossTune(h, atk), dumb: true);
          if (!d.won || d.rounds > 14) break;
          final score = (survive ? 0 : (s.rounds - 1 - wantRounds).abs() * 0.09) + (s.low - wantLow).abs();
          if (score < bestScore) {
            bestScore = score;
            best = BossTune(double.parse(h.toStringAsFixed(2)), double.parse(atk.toStringAsFixed(2)));
            bestSim = s;
          }
        }
      }
      if (best == null) {
        out.add("  // '${g.id}': не подобрано");
        return;
      }
      final done = simulate(c, g, best);
      final dumb = simulate(c, g, best, dumb: true);
      tuneOverrides[g.id] = best;
      out.add("  '${g.id}': BossTune(${best.hp}, ${best.atk}), // гл.$ch, раундов ${done.rounds - 1}, худшее ${(100 * done.low).round()}%; не думая: ${dumb.rounds - 1}, ${(100 * dumb.low).round()}%"
          "${bestSim == null || done.won ? '' : ' !!'}");
    }

    final bot = Bot(c, prefer: const ['Поехать с Рудеусом', 'Каждый день', 'Попробовать повторить'])
      ..onBoss = tune
      ..onChapter = (c, ch) {
        for (final id in sideBosses[ch] ?? const <String>[]) {
          tune(c, groupById[id]!);
        }
      };
    try {
      bot.run();
    } finally {
      tune(c, groupById['legend_deer']!);
      // ignore: avoid_print
      print([...out, '— боссы —', ...bot.bossLog, '— поражения —', ...bot.losses].join('\n'));
    }
  });
}
