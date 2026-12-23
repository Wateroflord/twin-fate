// Проверка содержимого: карты, точки, переходы, сцены, бои — всё ссылается на существующее.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/achievements.dart';
import 'package:twin_fate/content/daily.dart';
import 'package:twin_fate/content/pets.dart';
import 'package:twin_fate/content/stagecraft.dart';
import 'package:twin_fate/content/story.dart';
import 'package:twin_fate/content/touch.dart';
import 'package:twin_fate/content/barks.dart';
import 'package:twin_fate/content/crowds.dart';
import 'package:twin_fate/core/crowd.dart';
import 'package:twin_fate/content/finds.dart';
import 'package:twin_fate/content/world.dart';
import 'package:twin_fate/content/world_map.dart';
import 'package:twin_fate/core/game_state.dart';
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/core/items.dart';
import 'package:twin_fate/core/quests.dart';
import 'package:twin_fate/core/world.dart';
import 'package:twin_fate/content/epithets.dart';
import 'package:twin_fate/content/homes.dart';
import 'package:twin_fate/services/world_assets.dart';

Map<String, dynamic> _json(String path) => (jsonDecode(File(path).readAsStringSync()) as Map).cast<String, dynamic>();

void main() {
  final manifest = SpriteManifest.fromJson(_json('assets/images/sprites.json'));
  final maps = <String, MapData>{
    for (final id in mapDefs.keys) id: MapData.fromJson(_json('assets/maps/$id.json')),
  };

  bool solid(MapData m, int x, int y) => manifest.isSolid(m.tileAt(x, y));
  bool hasArea(MapData m, String name) => m.points.containsKey(name) || m.rects.containsKey(name);

  test('все карты из описаний мира загружаются', () {
    for (final id in mapDefs.keys) {
      if (homeById.containsKey(id)) continue; // дома загружаются по списку homes
      expect(WorldAssets.mapIds, contains(id), reason: 'карта $id не загружается в WorldAssets.mapIds');
    }
  });

  test('у каждой карты есть файл, строки ровные, тайлы известны', () {
    for (final m in maps.values) {
      expect(m.rows.length, m.h, reason: m.id);
      for (final r in m.rows) {
        expect(r.length, m.w, reason: '${m.id}: строка «$r»');
      }
      expect(m.ground.length, m.h, reason: '${m.id}: слой земли');
      for (final r in m.ground) {
        expect(r.length, m.w, reason: '${m.id}: строка земли');
      }
      for (final o in m.objects) {
        expect(manifest.objects.containsKey(o.name), isTrue, reason: '${m.id}: объект ${o.name}');
      }
    }
  });

  test('все точки на картах существуют, NPC и монстры стоят на проходимых клетках', () {
    for (final def in mapDefs.values) {
      final m = maps[def.id]!;
      for (final n in def.npcs) {
        expect(m.points.containsKey(n.point), isTrue, reason: '${def.id}: NPC ${n.id} → точка ${n.point}');
        final p = m.point(n.point);
        expect(solid(m, p[0], p[1]), isFalse, reason: '${def.id}: NPC ${n.id} в стене');
        expect(
            n.sprite.startsWith('mob:') ? manifest.mobs.containsKey(n.sprite.substring(4)) : manifest.chars.containsKey(n.sprite),
            isTrue,
            reason: 'спрайт ${n.sprite}');
        for (final t in n.talk) {
          expect(allScenes.containsKey(t.scene), isTrue, reason: '${n.id} → сцена ${t.scene}');
        }
      }
      for (final o in def.objects) {
        expect(m.points.containsKey(o.point), isTrue, reason: '${def.id}: объект ${o.id} → ${o.point}');
        for (final t in o.talk) {
          expect(allScenes.containsKey(t.scene), isTrue, reason: '${o.id} → сцена ${t.scene}');
        }
        for (final it in o.loot.keys) {
          expect(itemById.containsKey(it), isTrue, reason: '${o.id}: предмет $it');
        }
      }
      for (final s in def.spawns) {
        expect(m.points.containsKey(s.point), isTrue, reason: '${def.id}: монстр ${s.id}');
        final p = m.point(s.point);
        expect(solid(m, p[0], p[1]), isFalse, reason: '${def.id}: монстр ${s.id} в стене');
        expect(groupById.containsKey(s.group), isTrue, reason: 'группа ${s.group}');
        final sp = s.sprite;
        if (sp.startsWith('mob:')) {
          expect(manifest.mobs.containsKey(sp.substring(4)), isTrue, reason: sp);
        } else if (sp.startsWith('boss:')) {
          expect(manifest.bosses.containsKey(sp.substring(5)), isTrue, reason: sp);
        } else {
          expect(manifest.chars.containsKey(sp.substring(5)), isTrue, reason: sp);
        }
      }
      for (final t in def.triggers) {
        expect(hasArea(m, t.area), isTrue, reason: '${def.id}: зона ${t.area}');
        expect(allScenes.containsKey(t.scene), isTrue, reason: 'сцена ${t.scene}');
      }
      for (final w in def.warps) {
        expect(hasArea(m, w.at), isTrue, reason: '${def.id}: переход ${w.at}');
        if (w.blockedScene != null) expect(allScenes.containsKey(w.blockedScene), isTrue, reason: w.blockedScene);
        if (w.toMap.isEmpty) continue;
        if (w.toMap.startsWith('@')) {
          // круги лабиринта: у круга должна быть клетка выхода рядом
          if (w.toMap == '@pad') expect(m.points.containsKey('${w.at}_out'), isTrue, reason: '${def.id}: ${w.at}_out');
          continue;
        }
        expect(maps.containsKey(w.toMap), isTrue, reason: 'карта ${w.toMap}');
        final target = maps[w.toMap]!;
        expect(target.points.containsKey(w.toPoint), isTrue, reason: '${w.toMap}: точка ${w.toPoint}');
        final p = target.point(w.toPoint);
        expect(solid(target, p[0], p[1]), isFalse, reason: '${w.toMap}.${w.toPoint} в стене');
        // точка прибытия не должна сама быть переходом (иначе вечный телепорт)
        final back = mapDefs[w.toMap]!.warps.where((x) {
          final pp = target.points[x.at];
          final rr = target.rects[x.at];
          if (pp != null) return pp[0] == p[0] && pp[1] == p[1];
          if (rr != null) return p[0] >= rr[0] && p[0] < rr[0] + rr[2] && p[1] >= rr[1] && p[1] < rr[1] + rr[3];
          return false;
        });
        expect(back, isEmpty, reason: '${w.toMap}.${w.toPoint} стоит на переходе');
      }
    }
  });

  test('у героя есть, где проснуться', () {
    expect(maps['greyrat_house']!.points.containsKey('hero_wake'), isTrue);
    expect(maps['roa_inn']!.points.containsKey('beds'), isTrue);
  });

  test('сцены: все переходы ведут в существующие узлы, бои — в существующие группы', () {
    for (final sc in allScenes.values) {
      for (final node in sc.nodes.values) {
        if (node.next != null) {
          expect(sc.nodes.containsKey(node.next), isTrue, reason: '${sc.id}.${node.id} → ${node.next}');
        }
        for (final (_, to) in node.alts) {
          expect(sc.nodes.containsKey(to), isTrue, reason: '${sc.id}.${node.id} → $to');
        }
        for (final c in node.choices) {
          if (c.to != null) expect(sc.nodes.containsKey(c.to), isTrue, reason: '${sc.id}.${node.id} → ${c.to}');
        }
        final b = node.battle;
        if (b != null) {
          // '@road' — разбойники в дороге, группа выбирается по главе (проверено отдельно ниже).
          if (b.group != '@road') expect(groupById.containsKey(b.group), isTrue, reason: '${sc.id}: группа ${b.group}');
          expect(sc.nodes.containsKey(b.win), isTrue, reason: '${sc.id}: win ${b.win}');
          expect(sc.nodes.containsKey(b.lose), isTrue, reason: '${sc.id}: lose ${b.lose}');
        }
      }
    }
    for (final b in beats) {
      expect(allScenes.containsKey(b.scene), isTrue, reason: 'событие ${b.id}');
    }
  });

  test('враги, группы, задания и магазины ссылаются на существующее', () {
    for (final g in encounterGroups) {
      for (final e in g.enemies) {
        expect(enemyById.containsKey(e), isTrue, reason: '${g.id}: $e');
      }
    }
    for (final e in enemies) {
      for (final d in e.drops.keys) {
        expect(itemById.containsKey(d), isTrue, reason: '${e.id}: добыча $d');
      }
      expect(e.pattern, isNotEmpty, reason: e.id);
    }
    for (final q in quests) {
      if (q.type == QuestType.kill) expect(enemyById.containsKey(q.target), isTrue, reason: q.id);
      if (q.type == QuestType.collect) expect(itemById.containsKey(q.target), isTrue, reason: q.id);
      for (final r in q.rewardItems.keys) {
        expect(itemById.containsKey(r), isTrue, reason: '${q.id}: награда $r');
      }
    }
    for (final s in shops.values) {
      for (final i in s.items) {
        expect(itemById.containsKey(i), isTrue, reason: '${s.id}: $i');
        expect(itemById[i]!.price, greaterThan(0), reason: '${s.id}: $i без цены');
      }
    }
  });

  test('сцены, где герой спит или открывает магазин, существуют', () {
    for (final id in ['prologue', 'roxy_arrives', 'roxy_exam_ready', 'paul_lesson', 'sylphie_bullies', 'roa_plan', 'clerk']) {
      expect(allScenes.containsKey(id), isTrue, reason: id);
    }
    // Choice без when не должен быть скрыт навсегда
    for (final sc in allScenes.values) {
      for (final node in sc.nodes.values) {
        for (final c in node.choices) {
          if (c.hide) expect(c.when, isNotNull, reason: '${sc.id}.${node.id}: «${c.text}»');
        }
      }
    }
  });
  test('всё на картах достижимо пешком: NPC, монстры, предметы, двери', () {
    const starts = {
      'buena': 'greyrat_front',
      'greyrat_house': 'entry',
      'buena_store': 'entry',
      'buena_elder': 'entry',
      'guild': 'entry',
      'roa_inn': 'entry',
      'manor': 'entry',
      'forest': 'entry',
      'road': 'from_buena',
      'roa': 'entry',
      'mine': 'entry',
      'wasteland': 'arrival',
      'rikarisu': 'entry',
      'rik_guild': 'entry',
      'rik_inn': 'entry',
      'ruins': 'entry',
      'desert': 'entry',
      'wind_port': 'entry',
      'port_inn': 'entry',
      'customs': 'entry',
      'warehouse': 'entry',
      'ship': 'entry',
    };
    for (final def in mapDefs.values) {
      final m = maps[def.id]!;
      final start = m.point(starts[def.id] ?? 'entry');
      final seen = <int>{start[1] * m.w + start[0]};
      final queue = [start];
      // круги телепортации внутри этажа: наступил — оказался у другого круга
      final jumps = <int, List<List<int>>>{};
      final pads = [for (final w in def.warps) if (w.toMap == '@pad') w.at];
      for (final w in def.warps) {
        final at = m.points[w.at];
        if (at == null) continue;
        final key = at[1] * m.w + at[0];
        if (w.toMap == def.id) jumps[key] = [m.point(w.toPoint)];
        if (w.toMap == '@pad') jumps[key] = [for (final p in pads) if (p != w.at) m.point('${p}_out')];
      }
      while (queue.isNotEmpty) {
        final p = queue.removeLast();
        for (final j in jumps[p[1] * m.w + p[0]] ?? const <List<int>>[]) {
          if (seen.add(j[1] * m.w + j[0])) queue.add(j);
        }
        for (final d in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
          final x = p[0] + d.$1, y = p[1] + d.$2;
          if (x < 0 || y < 0 || x >= m.w || y >= m.h || solid(m, x, y)) continue;
          if (seen.add(y * m.w + x)) queue.add([x, y]);
        }
      }
      bool near(int x, int y) => [(0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)]
          .any((d) => seen.contains((y + d.$2) * m.w + x + d.$1));
      bool reach(String name) {
        final p = m.points[name];
        if (p != null) return near(p[0], p[1]);
        final r = m.rects[name]!;
        for (var y = r[1]; y < r[1] + r[3]; y++) {
          for (var x = r[0]; x < r[0] + r[2]; x++) {
            if (near(x, y)) return true;
          }
        }
        return false;
      }

      for (final n in def.npcs) {
        expect(reach(n.point), isTrue, reason: '${def.id}: до NPC ${n.id} не дойти');
      }
      for (final o in def.objects) {
        expect(reach(o.point), isTrue, reason: '${def.id}: до объекта ${o.id} не дойти');
      }
      for (final sp in def.spawns) {
        expect(reach(sp.point), isTrue, reason: '${def.id}: до монстра ${sp.id} не дойти');
      }
      for (final w in def.warps) {
        expect(reach(w.at), isTrue, reason: '${def.id}: до перехода ${w.at} не дойти');
      }
    }
  });

  test('id сцен не повторяются', () {
    final seen = <String>{};
    for (final sc in sceneList) {
      expect(seen.add(sc.id), isTrue, reason: 'сцена ${sc.id} объявлена дважды');
    }
  });

  test('питомцы, заказы дня и достижения ссылаются на существующее', () {
    for (final p in pets) {
      expect(manifest.mobs.containsKey(p.sprite.substring(4)), isTrue, reason: 'питомец ${p.id}');
    }
    dailyPool.forEach((region, list) {
      for (final t in list) {
        expect(t.kill ? enemyById.containsKey(t.target) : itemById.containsKey(t.target), isTrue,
            reason: 'заказ дня $region: ${t.target}');
        if (t.kill) {
          expect(encounterGroups.any((g) => g.enemies.contains(t.target)), isTrue, reason: 'с ${t.target} нигде не подраться');
        }
      }
    });
    expect(achievements.map((a) => a.id).toSet().length, achievements.length, reason: 'id достижений повторяются');
  });

  test('карта мира: у каждой карты игры есть место, маршруты ссылаются на места', () {
    final s = GameState(heroName: 'Т');
    final lost = [
      for (final m in mapDefs.keys)
        if (placeOfMap(m, s) == null) m,
    ];
    expect(lost, isEmpty);
    for (final p in mapPlaces) {
      expect(p.x > 0 && p.x < worldMapW && p.y > 0 && p.y < worldMapH, isTrue, reason: p.id);
      for (final m in p.maps) {
        expect(mapDefs.containsKey(m), isTrue, reason: '${p.id}: $m');
      }
    }
    for (final (a, b, _) in mapRoute) {
      expect(placeById(a), isNotNull, reason: a);
      expect(placeById(b), isNotNull, reason: b);
    }
  });

  test('постановка: сцены и узлы существуют', () {
    for (final k in [...stageBackdrops.keys, ...stageCasts.keys]) {
      final [scene, node] = k.split('/');
      expect(allScenes.containsKey(scene), isTrue, reason: k);
      if (node != '*') expect(allScenes[scene]!.nodes.containsKey(node), isTrue, reason: k);
    }
  });

  test('блёстки и клады: на каждой открытой карте есть места, и до них можно дойти', () {
    for (final id in mapDefs.keys.where(hasFinds)) {
      final m = maps[id]!;
      final start = m.point(m.hasPoint('entry') ? 'entry' : (m.hasPoint('greyrat_front') ? 'greyrat_front' : m.points.keys.first));
      final free = walkable(m, start, (x, y) => solid(m, x, y));
      expect(free.length, greaterThan(80), reason: '$id: мало места (${free.length})');
      for (final day in [1, 2, 300]) {
        final a = findSpots(m, free, day);
        expect(a.length, greaterThanOrEqualTo(2), reason: '$id, день $day');
        expect(a.toString(), findSpots(m, free, day).toString(), reason: 'места постоянны в течение дня');
        for (final p in a) {
          expect(solid(m, p[0], p[1]), isFalse);
        }
      }
      expect(findSpots(m, free, 5000, count: 1), hasLength(1), reason: id);
    }
    for (final m in treasurePlaces) {
      expect(hasFinds(m), isTrue, reason: m);
    }
  });

  test('прохожие: ходят только по свободным клеткам, доходят до дверей, ночью расходятся', () {
    for (final e in crowds.entries) {
      final m = maps[e.key]!;
      for (final sp in [...e.value.folk, ...e.value.kids, ...e.value.guards]) {
        expect(manifest.chars.containsKey(sp), isTrue, reason: '${e.key}: $sp');
      }
      final gates = [
        for (final p in m.points.entries)
          if (p.key.endsWith('_out')) (p.value[0], p.value[1]),
        for (final r in m.rects.entries)
          if (r.key.startsWith('exit_')) (r.value[0] + r.value[2] ~/ 2, r.value[1] + r.value[3] ~/ 2),
      ];
      final crowd = Crowd(
        w: m.w,
        h: m.h,
        solid: (x, y) => solid(m, x, y),
        cost: (x, y) => '=+:_'.contains(m.tileAt(x, y)) ? 1 : 4,
        gates: gates,
        folk: e.value.folk,
        kids: e.value.kids,
        guards: e.value.guards,
        seed: 7,
      );
      expect(crowd.ready, isTrue, reason: e.key);
      crowd.fill(e.value.count);
      expect(crowd.walkers.length, greaterThan(e.value.count ~/ 2), reason: '${e.key}: улицы пустые');
      final was = {for (final a in crowd.walkers) a: (a.x, a.y)};
      for (var i = 0; i < 60 * 30; i++) {
        crowd.update(1 / 30, want: e.value.count, heroX: -99, heroY: -99);
        for (final a in crowd.walkers) {
          if (a.alpha <= 0) continue;
          expect(solid(m, (a.x / 16).floor(), ((a.y - 3) / 16).floor()), isFalse, reason: '${e.key}: ${a.sprite} в стене ${a.x},${a.y}');
        }
      }
      expect(crowd.walkers.length, inInclusiveRange(e.value.count - 2, e.value.count), reason: e.key);
      expect(was.entries.where((x) => (x.key.x - x.value.$1).abs() + (x.key.y - x.value.$2).abs() > 16), isNotEmpty, reason: '${e.key}: стоят на месте');
      for (var i = 0; i < 200 * 10; i++) {
        crowd.update(0.1, want: 1, watch: e.value.guards.isEmpty ? 0 : 2, heroX: -99, heroY: -99);
      }
      expect(crowd.walkers.where((a) => !a.watch).length, lessThanOrEqualTo(2), reason: '${e.key}: ночью не расходятся');
      expect(crowd.walkers.where((a) => a.watch).length, e.value.guards.isEmpty ? 0 : 2, reason: '${e.key}: нет дозора');
    }
  });

  test('реплики прохожих: ключи — настоящие жители и карты, тексты короткие', () {
    final ids = {for (final m in mapDefs.values) for (final n in m.npcs) n.id};
    for (final e in barks.entries) {
      if (e.key.startsWith('@')) {
        expect(mapDefs.containsKey(e.key.substring(1)), isTrue, reason: e.key);
      } else if (e.key != '*' && !e.key.startsWith('walker')) {
        expect(ids.contains(e.key), isTrue, reason: e.key);
      }
      for (final b in e.value) {
        expect(b.text.length, lessThanOrEqualTo(72), reason: b.text);
      }
    }
    final s = GameState(heroName: 'Т')..mapId = 'roa';
    expect(barksFor(s, 'market1', 'Торговец'), isNotEmpty);
    expect(barksFor(s, 'eris_yard', 'Эрис'), isNotEmpty);
  });

  test('жилые дома: у каждой двери города есть дом, подарки и просьбы — настоящие вещи', () {
    expect(homes.map((h) => h.id).toSet().length, homes.length);
    for (final h in homes) {
      expect(maps[h.town]!.hasPoint('${h.door}_door'), isTrue, reason: h.id);
      expect(mapDefs[h.town]!.warps.where((w) => w.at == '${h.door}_door').length, 1, reason: '${h.id}: одна дверь — один дом');
      final m = maps[h.id]!;
      expect(h.guests.length, lessThanOrEqualTo(3));
      for (final g in h.guests) {
        expect(g.lines, isNotEmpty);
        for (final id in [g.gift, g.wish?.item, g.wish?.gift]) {
          if (id != null) expect(itemById.containsKey(id), isTrue, reason: '${h.id}: вещь $id');
        }
      }
      expect(m.hasPoint('entry') && m.hasPoint('exit_l') && m.hasPoint('exit_r'), isTrue);
      if (h.book != null) expect(h.book! < homeBooks.length && m.hasPoint('shelf'), isTrue, reason: h.id);
    }
    // ни одной запертой двери в городах
    for (final town in homes.map((h) => h.town).toSet()) {
      for (final p in maps[town]!.points.keys.where((k) => k.endsWith('_door'))) {
        expect(mapDefs[town]!.warps.any((w) => w.at == p) || mapDefs[town]!.objects.any((o) => o.point == p), isTrue, reason: '$town: дверь $p никуда не ведёт');
      }
    }
  });

  test('прозвища боссов: каждому главному врагу — своё', () {
    for (final id in epithets.keys) {
      expect(enemyById.containsKey(id), isTrue, reason: 'нет врага $id');
    }
    for (final g in groupById.values.where((g) => g.boss)) {
      final main = g.enemies.map((e) => enemyById[e]!).reduce((a, b) => b.hp > a.hp ? b : a);
      if (main.id.startsWith('biheiril')) continue; // армия — без прозвища
      expect(epithets.containsKey(main.id), isTrue, reason: '${g.id}: ${main.id} — ${main.name}');
    }
  });

  test('вещи, которые можно потрогать: слова, звуки и находки на месте', () {
    final names = {
      for (final f in Directory('assets/maps').listSync().whereType<File>())
        for (final o in (jsonDecode(f.readAsStringSync()) as Map)['objects'] as List) (o as List).first as String,
    };
    final kinds = {for (final n in names) if (touchKind(n) case final k?) k};
    for (final k in kinds) {
      expect(touches.containsKey(k), isTrue, reason: 'нет слов для «$k»');
    }
    for (final e in touches.entries) {
      expect(kinds, contains(e.key), reason: '«${e.key}» нигде не стоит');
      expect(File('assets/audio/sfx/${e.value.sound}.ogg').existsSync(), isTrue, reason: '${e.key}: звук ${e.value.sound}');
      for (final id in e.value.loot.keys) {
        expect(itemById.containsKey(id), isTrue, reason: '${e.key}: вещь $id');
      }
      for (final l in [...e.value.lines, ...e.value.winter]) {
        expect(l.length, lessThan(90), reason: l);
      }
    }
  });

  test('ответы спутников: у каждого есть общая реплика, темы настоящие, всё влезает в облачко', () {
    const themes = {'nature', 'town', 'home', 'magic', '*'};
    expect(touches.keys.map(touchTheme).toSet(), {'nature', 'town', 'home', 'magic'});
    for (final e in touchReplies.entries) {
      expect(e.value.keys.toSet().difference(themes), isEmpty, reason: e.key);
      expect(e.value['*'], isNotEmpty, reason: e.key);
      for (final l in e.value.values.expand((x) => x)) {
        expect(l.length, lessThan(90), reason: l);
      }
      expect(touchReply(e.key, 'home', 3), isNotNull);
    }
  });
}
