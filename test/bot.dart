/// Бот, который проходит игру сам: идёт по целям сюжета (goals.dart), дерётся, покупает вещи, растёт.
/// Нужен тесту прохождения и настройке силы боссов (test/calibrate.dart).
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/goals.dart';
import 'package:twin_fate/content/story.dart';
import 'package:twin_fate/content/world.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/battle_ai.dart';
import 'package:twin_fate/core/dialogue.dart' show isQuestReady;
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/core/items.dart';
import 'package:twin_fate/core/perks.dart';
import 'package:twin_fate/core/quests.dart';
import 'package:twin_fate/core/world.dart';
import 'package:twin_fate/services/game_controller.dart';
import 'package:twin_fate/services/save_service.dart';

class NoSaves extends SaveService {
  @override
  Future<void> write(String slot, String json) async {}
  @override
  Future<String?> read(String slot) async => null;
  @override
  Future<void> delete(String slot) async {}
  @override
  Future<List<SlotInfo>> list() async => const [];
  @override
  Future<Settings> loadSettings() async => Settings();
  @override
  Future<void> saveSettings(Settings s) async {}
}

/// Какие лавки где стоят.
const _shopsOf = <String, List<String>>{
  'buena_store': ['buena_store'],
  'road': ['road_merchant'],
  'roa': ['roa_market', 'roa_smith'],
  'rikarisu': ['rik_market'],
  'wind_port': ['port_market'],
  'zant': ['port_market'],
  'doldia': ['doldia_trade'],
  'millishion': ['millis_market'],
  'fittoa_ruins': ['camp_shop'],
  'rosenberg': ['rosen_market'],
  'sharia': ['sharia_market', 'sharia_magic'],
  'rapan': ['rapan_market', 'rapan_weapons'],
  'ars': ['ars_market', 'ars_armory'],
  'irel': ['irel_market', 'irel_armory'],
};

class Bot {
  Bot(this.c, {this.prefer = const [], this.fightShare = 1.0});
  final GameController c;
  final List<String> prefer;

  /// Доля монстров на пути, с которыми бот дерётся (1 — со всеми).
  final double fightShare;

  final log = <String>[];
  final bossLog = <String>[];
  final losses = <String>[];
  int fights = 0;
  int potions = 0;
  final _cleared = <String>{};
  int _chapter = -1;
  int steps = 0;
  final _tries = <String, int>{};
  int battleRounds = 0;

  /// Вызывается перед каждым боем с боссом (настройка силы).
  void Function(GameController c, EncounterGroup g)? onBoss;

  /// Вызывается, когда началась новая сцена.
  void Function(GameController c, String id)? onScene;
  String? _sc;

  /// Вызывается, когда началась новая глава.
  void Function(GameController c, int chapter)? onChapter;

  /// Обычные бои по главам: сколько, раундов всего, сумма худшей доли здоровья отряда.
  final fieldStats = <int, (int, int, double)>{};

  void grow() {
    for (final m in [...c.state.party, ...c.state.reserve]) {
      final sheet = c.state.characters[m];
      if (sheet == null) continue;
      if (sheet.statPoints > 0) c.autoAllocate(m);
      final branch = switch (m) {
        'hero' => PerkBranch.sword,
        'rudeus' || 'roxy' || 'fitz' || 'sylphie' => PerkBranch.mage,
        _ => PerkBranch.sword,
      };
      for (var guard = 0; guard < 40 && sheet.perkPoints > 0; guard++) {
        final before = sheet.perkPoints;
        for (final p in [...perks.where((p) => p.branch == branch), ...perks]) {
          c.learnPerk(m, p.id);
          if (sheet.perkPoints < before) break;
        }
        if (sheet.perkPoints == before) break;
      }
    }
  }

  void gear() {
    final s = c.state;
    for (final shop in _shopsOf[s.mapId] ?? const <String>[]) {
      for (final id in shops[shop]?.items ?? const <String>[]) {
        final d = itemById[id];
        if (d == null || (d.kind != ItemKind.weapon && d.kind != ItemKind.armor)) continue;
        for (final m in s.party) {
          final sh = s.characters[m]!;
          final mage = m == 'rudeus' || m == 'roxy' || m == 'fitz' || m == 'sylphie';
          if (d.kind == ItemKind.weapon && mage != (d.magic > d.atk)) continue;
          if (!gearIsBetter(d, weapon: sh.weapon, armor: sh.armor, accessory: sh.accessory)) continue;
          if (s.money < c.priceOf(id) * 1.2) continue;
          c.buy(id);
          c.equip(m, id);
        }
      }
      // запас зелий
      for (final id in ['elixir', 'hi_potion', 'potion']) {
        if (!(shops[shop]?.items.contains(id) ?? false)) continue;
        while (s.count(id) < 4 && s.money > c.priceOf(id) * 8) {
          c.buy(id);
        }
      }
    }
    // вещи из сундуков и наград
    for (final id in s.items.keys.toList()) {
      final d = itemById[id];
      if (d == null) continue;
      if (d.kind != ItemKind.weapon && d.kind != ItemKind.armor && d.kind != ItemKind.accessory) continue;
      for (final m in s.party) {
        final sh = s.characters[m]!;
        final mage = m == 'rudeus' || m == 'roxy' || m == 'fitz' || m == 'sylphie';
        if (d.kind == ItemKind.weapon && mage != (d.magic > d.atk)) continue;
        if (s.count(id) > 0 && gearIsBetter(d, weapon: sh.weapon, armor: sh.armor, accessory: sh.accessory)) c.equip(m, id);
      }
    }
  }

  void battle() {
    var b = c.battle!;
    final boss = b.group.boss;
    if (boss && onBoss != null) {
      onBoss!(c, b.group);
      b = c.battle = c.makeBattle(b.group);
    }
    var low = 1.0;
    final ai = AutoBattle(useItems: boss, thriftyMana: !boss);
    fights++;
    for (var i = 0; i < 400 && c.mode == Mode.battle; i++) {
      switch (c.battlePhase) {
        case BattlePhase.choosing:
          final cmd = ai.choose(b, c.currentMember!);
          if (cmd is ItemCmd) potions++;
          c.command(cmd);
        case BattlePhase.log:
          low = math.min(low, hpShare(b));
          c.battleContinue();
        case BattlePhase.result:
          c.battleContinue();
      }
    }
    if (!boss) {
      final (n, r, l) = fieldStats[c.state.chapter] ?? (0, 0, 0.0);
      fieldStats[c.state.chapter] = (n + 1, r + b.round, l + low);
    }
    battleRounds += b.round;
    final line = 'гл.${c.state.chapter} ${b.group.id}: ${b.outcome.name}, р.${b.round}, худшее ${(100 * low).round()}%, конец ${(100 * hpShare(b)).round()}% '
        '(ур.${c.state.hero.level}, отряд ${b.party.length})';
    if (boss) bossLog.add(line);
    if (b.outcome == BattleOutcome.lost) losses.add(line);
    grow();
  }

  static double hpShare(Battle b) =>
      b.party.fold<int>(0, (a, m) => a + m.hp) / math.max(1, b.party.fold<int>(0, (a, m) => a + m.maxHp));

  /// Диалоги, бои и мини-игры — пока игра не вернётся на карту.
  void settle() {
    final picked = <String, int>{};
    for (var i = 0; i < 4000; i++) {
      switch (c.mode) {
        case Mode.battle:
          battle();
        case Mode.dialogue:
          final d = c.dialogue!;
          if (c.sceneId != _sc) {
            _sc = c.sceneId;
            if (_sc != null) onScene?.call(c, _sc!);
          }
          if (d.choices.isEmpty) {
            c.advance();
            continue;
          }
          // первый вариант, который ещё не пробовали в этом разговоре
          final open = d.choices.where((x) => x.enabled).toList();
          var pick = open.first;
          for (final x in open) {
            if ((picked[x.text] ?? 0) < (picked[pick.text] ?? 0)) pick = x;
          }
          for (final p in prefer) {
            final m = d.choices.where((x) => x.enabled && x.text.contains(p));
            if (m.isNotEmpty) {
              if ((picked[m.first.text] ?? 0) > 3) continue;
              pick = m.first;
              break;
            }
          }
          picked[pick.text] = (picked[pick.text] ?? 0) + 1;
          c.choose(pick.index);
        case Mode.lesson:
          c.finishLesson(8);
        case Mode.armor:
          c.finishArmor(8);
        case Mode.spar:
          c.finishSpar(6);
        case Mode.checkers:
          c.finishCheckers(true);
        case Mode.contest:
          c.closeContest();
        case Mode.menu:
          c.closeMenu();
        case Mode.shop:
        case Mode.board:
        case Mode.forge:
        case Mode.cooking:
        case Mode.cards:
        case Mode.alchemy:
        case Mode.fishing:
          c.closePanel();
        case Mode.explore:
          c.checkBeats();
          if (c.mode == Mode.explore) return;
        case Mode.title:
          return;
      }
    }
    fail('бот застрял в режиме ${c.mode}: ${c.dialogue?.text}');
  }

  void rest() {
    // передохнуть перед следующим боем: у костра или в таверне (как сделал бы игрок)
    c.healParty();
  }

  void sweep() {
    // монстры на карте по дороге
    final s = c.state;
    final key = '${s.chapter}:${s.mapId}';
    if (!_cleared.add(key)) return;
    final here = [for (final sp in mapDefs[s.mapId]!.spawns) if (c.spawnActive(sp)) sp];
    final n = (here.length * fightShare).ceil();
    for (final sp in here.take(n)) {
      final g = groupByIdOf(sp);
      if (g) continue; // боссов на карте — только если ведёт цель
      if (c.mode != Mode.explore || c.state.mapId != s.mapId) return;
      final share = s.partySheets.fold<int>(0, (a, m) => a + m.hp) / s.partySheets.fold<int>(0, (a, m) => a + m.maxHp);
      if (share < 0.5) rest();
      c.encounter(sp);
      settle();
    }
  }

  bool groupByIdOf(SpawnDef sp) => groupById[sp.group]!.boss;

  void walkTo(String map) {
    for (var hop = 0; hop < 40 && c.state.mapId != map; hop++) {
      final s = c.state;
      final path = routeTo(s, s.mapId, map) ?? routeTo(s, s.mapId, map, openOnly: false);
      if (path == null) fail('нет дороги из ${s.mapId} в $map (глава ${s.chapter}): ${s.objective}');
      final step = path.first;
      final from = s.mapId;
      if (step.portal) {
        final p = portals.firstWhere((p) => p.from == from && p.to == step.map && (p.when == null || p.when!(s)));
        final keep = [...prefer];
        _portalPrefer = _portalWords[step.map] ?? const [];
        if (p.npc != null) {
          c.interactNpc(mapDefs[from]!.npcs.firstWhere((n) => n.id == p.npc));
        } else {
          c.interactObject(mapDefs[from]!.objects.firstWhere((o) => o.id == p.obj));
        }
        _settleWith([..._portalPrefer, ...keep]);
      } else {
        final w = mapDefs[from]!.warps.firstWhere((w) => w.at == step.point);
        c.onWarp(w);
        settle();
      }
      if (c.state.mapId == from) return; // не пустили — пусть решает цель
      c.state.setFlag('visited_${c.state.mapId}');
      gear();
      sweep();
      settle();
    }
  }

  List<String> _portalPrefer = const [];
  static const _portalWords = <String, List<String>>{
    'zant': ['Зант'],
    'sky_fortress': ['В Небесную крепость'],
    'asura_road': ['Отправиться в Асуру', 'Готовы'],
    'rikarisu': ['Демонический континент'],
    'irel': ['В Бихейрил'],
    'sharia_woods': ['Вернуться'],
    'necross': ['Некросс'],
    'stone_forest': ['Каменный лес'],
    'darius_manor': ['Спуститься'],
    'rapan': ['Встать в круг'],
    'uni_library': ['Встать в круг', 'Домой', 'Вернуться'],
  };

  void _settleWith(List<String> words) {
    final b = Bot(c, prefer: words, fightShare: fightShare)..onBoss = onBoss..onScene = onScene;
    b.settle();
    fights += b.fights;
    potions += b.potions;
    bossLog.addAll(b.bossLog);
    losses.addAll(b.losses);
  }

  /// Отпечаток состояния: изменился — значит, цель сработала.
  String mark() {
    final s = c.state;
    return '${s.chapter}|${s.day}|${s.mapId}|${s.objective}|${s.flags.length}|${s.flags.values.fold<int>(0, (a, b) => a + b)}|'
        '${s.defeated.length}|${s.quests.values.map((q) => '${q.status}${q.progress}').join(',')}|${s.items.length}|${s.party.length}';
  }

  void act(Goal g) {
    walkTo(g.map);
    if (c.state.mapId != g.map || c.mode != Mode.explore) return;
    final m = mapDefs[g.map]!;
    if (c.state.partySheets.any((p) => p.hp < p.maxHp * 0.8)) rest();
    switch (g.kind) {
      case GoalKind.npc:
        final n = m.npcs.firstWhere((n) => n.id == g.id, orElse: () => fail('нет ${g.id} на ${g.map}'));
        if (!c.npcVisible(n)) return;
        c.interactNpc(n);
      case GoalKind.object:
        final o = m.objects.firstWhere((o) => o.id == g.id);
        if (!c.objectAvailable(o)) return;
        if (o.kind == ObjKind.board) {
          board(g.map);
        } else {
          c.interactObject(o);
        }
      case GoalKind.trigger:
        final t = m.triggers.firstWhere((t) => t.scene == g.id);
        // дорога в лабиринте: плиты, сферы и печати бот проходит как игрок с подсказкой
        lab(t);
        c.onTrigger(t);
      case GoalKind.spawn:
        final sp = m.spawns.firstWhere((x) => x.id == g.id);
        if (!c.spawnActive(sp)) {
          c.sleep();
          return;
        }
        c.encounter(sp);
      case GoalKind.sleep:
        c.sleep();
        c.checkBeats(wake: true);
      case GoalKind.visit:
        break;
    }
    settle();
  }

  void lab(TriggerDef t) {
    if (c.state.mapId == 'lab_f1' && t.scene == 'roxy_rescue') {
      for (final o in mapDefs['lab_f1']!.objects) {
        c.stepOnObject(o);
      }
    }
  }

  void board(String map) {
    final s = c.state;
    for (final q in quests.where((q) => q.guild)) {
      if (isQuestReady(s, q.id)) c.completeQuest(q.id);
    }
    for (final q in quests.where((q) => q.guild && q.id.startsWith(map == 'rik_guild' ? 'd_' : 'g_'))) {
      if (!s.quests.containsKey(q.id) && s.guildRank >= q.minRank) c.acceptQuest(q.id);
    }
  }

  /// Пройти игру до [untilChapter] (или до эпилога).
  void run({int untilChapter = 99, int maxSteps = 1500}) {
    settle();
    var stuck = 0;
    while (steps < maxSteps) {
      steps++;
      final s = c.state;
      if (s.chapter != _chapter) {
        _chapter = s.chapter;
        onChapter?.call(c, _chapter);
        log.add('глава $_chapter: ур.${s.hero.level}/${GameController.expectedLevel(_chapter)}, день ${s.day}, '
            'деньги ${s.money}, боёв $fights, зелий $potions, шагов $steps, поражений ${losses.length}');
      }
      if (s.chapter >= untilChapter) return;
      if (s.flag('epilogue_done')) return;
      grow();
      gear();
      final goals = storyGoals(s);
      if (goals.isEmpty) fail('нет цели: глава ${s.chapter}, ${s.objective}');
      final before = mark();
      var moved = false;
      for (final g in goals) {
        final k = '${s.chapter}/${g.map}/${g.id}/${g.kind.name}';
        if ((_tries[k] = (_tries[k] ?? 0) + 1) > 60) {
          fail('цель не выполняется: $k «${g.text}» — ${s.objective}\n${log.join('\n')}');
        }
        act(g);
        if (mark() != before) {
          moved = true;
          break;
        }
      }
      if (moved) {
        stuck = 0;
        continue;
      }
      // может, нужно другое время дня
      for (var i = 0; i < 60 * 3; i++) {
        c.tickSecond();
      }
      settle();
      if (++stuck > 12) {
        fail('тупик в главе ${s.chapter} на ${s.mapId}: цель «${s.objective}», шаги: ${goals.map((g) => '${g.map}/${g.id}').join(', ')}\n'
            '${log.join('\n')}');
      }
    }
    fail('слишком долго: глава ${c.state.chapter}, ${c.state.objective}\n${log.join('\n')}');
  }
}
