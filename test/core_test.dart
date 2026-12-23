// Ядро: бой без случайности, сейвы и их перенос, каст без слов, языки, дорога по клеткам.
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/cast.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/character.dart';
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/core/game_state.dart';
import 'package:twin_fate/core/languages.dart';
import 'package:twin_fate/core/magic.dart';
import 'package:twin_fate/core/pathing.dart';
import 'package:twin_fate/core/progression.dart';
import 'package:twin_fate/core/ranks.dart';
import 'package:twin_fate/core/save_codec.dart';
import 'package:twin_fate/core/sword.dart';

GameState _state() {
  final s = GameState(heroName: 'Тест');
  s.characters['hero'] = makeHero('Тест')..weapon = 'wood_sword';
  s.characters['rudeus'] = makeRudeus();
  s.party.add('rudeus');
  s.items['herb'] = 3;
  s.flags['x'] = 1;
  s.languages['human'] = 70;
  return s;
}

List<String> _fight(Battle b) {
  final all = <String>[];
  for (var i = 0; i < 40 && b.outcome == BattleOutcome.ongoing; i++) {
    final cmds = <String, BattleCommand>{};
    final target = b.enemies.firstWhere((e) => e.alive).key;
    for (final p in b.party.where((p) => p.alive)) {
      final s = p.sheet!.knownSpells.where((s) => !s.onAllies && p.mp >= s.mp).toList();
      cmds[p.key] = s.isNotEmpty ? SpellCmd(s.first.id, target, silent: p.sheet!.canSilent(s.first)) : AttackCmd(target);
    }
    all.addAll(b.resolveRound(cmds));
  }
  return all;
}

void main() {
  test('ранги: экзамен нужен для Святого', () {
    expect(rankFor(0, 0), 0);
    expect(rankFor(150, 0), 1);
    expect(rankFor(900, 0), 2, reason: 'без экзамена выше Высшего нельзя');
    expect(rankFor(900, 3), 3);
  });

  test('бой детерминирован: одинаковые ходы — одинаковый результат', () {
    final a = Battle(group: groupById['wolves2']!, partySheets: _state().partySheets, items: {});
    final b = Battle(group: groupById['wolves2']!, partySheets: _state().partySheets, items: {});
    final la = _fight(a);
    final lb = _fight(b);
    expect(la, lb);
    expect(a.outcome, BattleOutcome.won);
    expect(a.xpReward, greaterThan(0));
    expect(a.drops['wolf_pelt'], 2);
  });

  test('бой: каст без слов срабатывает сразу, вслух — в конце раунда', () {
    final s = _state();
    gainMagicXp(s.hero, MagicElement.fire, 10);
    final b = Battle(group: groupById['wolf1']!, partySheets: [s.hero], items: {});
    final log = b.resolveRound({'p:hero': SpellCmd('fireball', 'e:0', silent: false)});
    expect(log.any((l) => l.contains('читает заклинание')), isTrue);
    final cast = log.indexWhere((l) => l.contains('«Огненный шар»'));
    final wolf = log.indexWhere((l) => l.contains('Лесной волк —'));
    expect(cast, greaterThan(wolf), reason: 'волк успевает укусить, пока герой читает заклинание');
  });

  test('бой: вода + ветер = обледенение, враг пропускает ход', () {
    final s = _state();
    gainMagicXp(s.hero, MagicElement.water, 10);
    gainMagicXp(s.hero, MagicElement.wind, 10);
    s.hero.silent.addAll(['water_ball', 'wind_blade']);
    s.hero.manaBonus = 50;
    s.hero.restore();
    final b = Battle(group: groupById['treant']!, partySheets: [s.hero], items: {});
    b.resolveRound({'p:hero': const SpellCmd('water_ball', 'e:0', silent: true)});
    expect(b.enemies.first.has(Status.wet), isTrue);
    final log = b.resolveRound({'p:hero': const SpellCmd('wind_blade', 'e:0', silent: true)});
    expect(log.join(' '), contains('ОБЛЕДЕНЕНИЕ'));
  });

  test('бой: стойка Бога Воды гасит удар и контратакует', () {
    final s = _state();
    gainSwordXp(s.hero, SwordSchool.waterGod, 10);
    final b = Battle(group: groupById['wolf1']!, partySheets: [s.hero], items: {});
    final log = b.resolveRound({'p:hero': const TechCmd('flow_stance', '')});
    expect(log.join(' '), contains('контратакует'));
  });

  test('побег зависит от ловкости, без случайности', () {
    final s = _state();
    s.hero.stats[Stat.agi] = 1;
    final slow = Battle(group: groupById['rabbits']!, partySheets: [s.hero], items: {});
    slow.resolveRound({'p:hero': const FleeCmd()});
    expect(slow.outcome, isNot(BattleOutcome.fled));
    s.hero.stats[Stat.agi] = 20;
    final fast = Battle(group: groupById['rabbits']!, partySheets: [s.hero], items: {});
    fast.resolveRound({'p:hero': const FleeCmd()});
    expect(fast.outcome, BattleOutcome.fled);
  });

  test('предметы в бою тратятся и лечат', () {
    final s = _state();
    s.hero.hp = 5;
    final b = Battle(group: groupById['dummy']!, partySheets: [s.hero], items: s.items);
    b.resolveRound({'p:hero': const ItemCmd('herb', 'p:hero')});
    expect(b.usedItems['herb'], 1);
    expect(b.party.first.hp, greaterThan(5));
    expect(b.itemsLeft('herb'), 2);
  });

  test('сейв: сохранить → загрузить даёт то же самое', () {
    final s = _state();
    s.hero.magicXp[MagicElement.water] = 333;
    s.hero.silent.add('water_ball');
    s.quests.clear();
    final text = encodeSave(s, place: 'Тест');
    final back = decodeSave(text);
    expect(back.toJson(), s.toJson());
    expect(decodeSummary(text)!.name, 'Тест');
  });

  test('сейв: старый формат 0 переносится, новый — понятная ошибка', () {
    const old = '{"heroName":"Старый","day":400}';
    final back = decodeSave(old);
    expect(back.heroName, 'Старый');
    expect(back.day, 400);
    expect(back.characters.containsKey('hero'), isTrue, reason: 'герой создаётся, если его не было');
    expect(() => decodeSave('{"format": 999, "state": {}}'), throwsA(isA<SaveException>()));
  });

  test('сейв: перенос текстом между телефонами', () {
    final text = encodeSave(_state(), place: 'Тест');
    final exported = exportSave(text);
    expect(exported.startsWith(exportPrefix), isTrue);
    expect(importSave(exported), text);
    expect(() => importSave('ерунда'), throwsA(isA<SaveException>()));
  });

  test('каст без слов: учится повторением и Контролем маны', () {
    final c = makeHero('Тест');
    gainMagicXp(c, MagicElement.water, 10);
    final sp = spellById['water_ball']!;
    c.stats[Stat.ctrl] = 2;
    for (var i = 0; i < 20; i++) {
      onSpellCast(c, sp, silentCast: false, age: 4);
    }
    expect(c.canSilent(sp), isFalse, reason: 'мало Контроля маны');
    c.stats[Stat.ctrl] = 6;
    onSpellCast(c, sp, silentCast: false, age: 4);
    expect(c.canSilent(sp), isTrue);
  });

  test('мана растёт от тренировки только в детстве', () {
    final kid = makeHero('a');
    final before = kid.maxMp;
    manaTraining(kid, 5);
    expect(kid.maxMp, greaterThan(before));
    final adult = makeHero('b');
    final b2 = adult.maxMp;
    manaTraining(adult, 15);
    expect(adult.maxMp, b2);
  });

  test('язык: тарабарщина стабильна, а выученный — понятен', () {
    const phrase = 'Ты пахнешь лесом и дорогой';
    expect(garble(phrase, 'beast', 100), phrase);
    final g1 = garble(phrase, 'beast', 10);
    expect(g1, isNot(phrase));
    expect(garble(phrase, 'beast', 10), g1);
    // ремарки в скобках понятны всегда
    expect(garble('(держится за бок) Мы проиграли', 'demon', 0), startsWith('(держится за бок) '));
    expect(garble('Этот — Рудеус. А этот…', 'human', 0), contains('Рудеус.'));
  });

  test('уровни дают очки характеристик', () {
    final c = makeHero('a');
    final msgs = gainXp(c, 500);
    expect(c.level, greaterThan(1));
    expect(c.statPoints, (c.level - 1) * 2);
    expect(msgs, isNotEmpty);
  });

  group('дорога по нажатию', () {
    // '#' — стена, 'm' — лучше обойти
    (int, int, Int32List) field(List<String> rows) {
      final w = rows.first.length, h = rows.length;
      final c = Int32List(w * h);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          c[y * w + x] = switch (rows[y][x]) { '#' => -1, 'm' => 50, _ => 0 };
        }
      }
      return (w, h, c);
    }

    test('обходит стену и не режет углы', () {
      final rows = ['.....', '.###.', '.....'];
      final (w, h, c) = field(rows);
      final p = findWalk(w: w, h: h, cost: c, from: (2, 0), gx: 2.5, gy: 2.5)!;
      expect(p.tiles.last, (2, 2));
      expect(p.left, 0);
      var (x, y) = (2, 0);
      for (final (nx, ny) in p.tiles) {
        expect((nx - x).abs() <= 1 && (ny - y).abs() <= 1, isTrue);
        expect(rows[ny][nx], isNot('#'));
        if (nx != x && ny != y) {
          expect(rows[y][nx], isNot('#'), reason: 'срезал угол');
          expect(rows[ny][x], isNot('#'), reason: 'срезал угол');
        }
        (x, y) = (nx, ny);
      }
    });

    test('в стену нажали — встаёт рядом, за глухую стену не идёт', () {
      final (w, h, c) = field(['...#...', '...#...', '...#...']);
      final near = findWalk(w: w, h: h, cost: c, from: (0, 1), gx: 3.5, gy: 1.5)!;
      expect(near.tiles.last, (2, 1));
      expect(findWalk(w: w, h: h, cost: c, from: (0, 1), gx: 6.5, gy: 1.5), isNull);
      expect(findWalk(w: w, h: h, cost: c, from: (0, 1), gx: 0.5, gy: 1.5)!.tiles, isEmpty);
    });

    test('опасные клетки обходит, если есть где', () {
      final (w, h, c) = field(['.....', '.mmm.', '.....']);
      final p = findWalk(w: w, h: h, cost: c, from: (0, 1), gx: 4.5, gy: 1.5)!;
      expect(p.tiles.any((t) => t.$2 == 1 && t.$1 > 0 && t.$1 < 4), isFalse);
      final (w2, h2, c2) = field(['.mmm.']);
      expect(findWalk(w: w2, h: h2, cost: c2, from: (0, 0), gx: 4.5, gy: 0.5)!.tiles.length, 4);
    });
  });
}
