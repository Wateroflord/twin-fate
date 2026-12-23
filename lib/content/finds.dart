/// Находки на земле: блёстки, что загораются в новых местах каждый день, обрывки карт и клады.
library;

import 'dart:math' as math;

import '../core/game_state.dart';
import '../core/items.dart';
import '../core/world.dart';
import 'world.dart';

/// Что можно найти в каждом краю (предмет → вес). Монеты падают всегда.
const Map<String, Map<String, int>> _regionLoot = {
  'asura': {'herb': 6, 'nut': 5, 'carrot': 2, 'honey': 2, 'rabbit_horn': 2, 'crystal_shard': 1, 'potion': 2},
  'demon': {'old_bone': 5, 'hyena_fang': 3, 'lizard_scale': 3, 'ore_iron': 3, 'demon_meat': 2, 'crystal_shard': 2, 'potion': 2},
  'forest': {'herb': 5, 'honey': 3, 'nut': 4, 'treant_bark': 3, 'spider_silk': 2, 'antidote': 2, 'crystal_shard': 1},
  'north': {'nut': 3, 'wolf_pelt': 3, 'ore_silver': 3, 'frost_crystal': 2, 'hot_soup': 1, 'crystal_shard': 3, 'mana_water': 2},
  'desert': {'old_bone': 4, 'ore_copper': 4, 'ore_silver': 3, 'manatite_shard': 1, 'crystal_shard': 3, 'mana_water': 2, 'hi_potion': 1},
  'late': {'manatite_shard': 2, 'crystal_shard': 4, 'ore_silver': 3, 'guardian_steel': 1, 'hi_potion': 2, 'mana_brew': 2, 'frost_crystal': 1},
};

String _regionOf(String map) => switch (map) {
      'wasteland' || 'rikarisu' || 'ruins' || 'desert' || 'wind_port' => 'demon',
      'zant' || 'great_forest' || 'doldia' || 'millishion' || 'superd_forest' || 'irel' => 'forest',
      'red_jaw' || 'north_road' || 'rosenberg' || 'sharia' || 'sharia_woods' || 'ice_cave' => 'north',
      'rapan' || 'begaritt_dunes' => 'desert',
      'necross' || 'stone_forest' || 'ars' || 'asura_road' || 'fittoa_ruins' => 'late',
      _ => 'asura',
    };

/// Карты без находок: подземелья со своими загадками, корабль, крепость.
const _noFinds = {'ship', 'sky_fortress', 'lab_f1', 'lab_f2', 'lab_deep_a', 'lab_deep_b', 'lab_deep_c', 'lab_hydra', 'tower_top', 'family_yard', 'slaver_den'};

bool hasFinds(String map) => mapDefs[map] != null && !mapDefs[map]!.indoor && !_noFinds.contains(map);

/// Клетки, куда можно дойти пешком от [from] (номер = y·w + x).
Set<int> walkable(MapData m, List<int> from, bool Function(int x, int y) solid) {
  final seen = <int>{from[1] * m.w + from[0]};
  final queue = [from];
  while (queue.isNotEmpty) {
    final p = queue.removeLast();
    for (final (dx, dy) in const [(1, 0), (-1, 0), (0, 1), (0, -1)]) {
      final x = p[0] + dx, y = p[1] + dy;
      if (x < 0 || y < 0 || x >= m.w || y >= m.h || solid(x, y)) continue;
      if (seen.add(y * m.w + x)) queue.add([x, y]);
    }
  }
  return seen;
}

int _seed(String s, int n) {
  var h = 7 + n * 7919;
  for (final c in s.codeUnits) {
    h = (h * 31 + c) & 0x3fffffff;
  }
  return h;
}

/// [count] случайных, но постоянных для [salt] клеток: не у дверей, не у жителей и не рядом друг с другом.
List<List<int>> findSpots(MapData m, Set<int> free, int salt, {int count = 3}) {
  final busy = [...m.points.values, for (final r in m.rects.values) [r[0] + r[2] ~/ 2, r[1] + r[3] ~/ 2]];
  final rnd = math.Random(_seed(m.id, salt));
  final cells = free.toList()..sort();
  final out = <List<int>>[];
  for (var tries = 0; tries < 400 && out.length < count && cells.isNotEmpty; tries++) {
    final k = cells[rnd.nextInt(cells.length)];
    final x = k % m.w, y = k ~/ m.w;
    if (x < 2 || y < 2 || x > m.w - 3 || y > m.h - 3) continue;
    // не на мостках и не в узком проходе: вокруг клетки должно быть свободно
    if (![k - 1, k + 1, k - m.w, k + m.w].every(free.contains)) continue;
    if (busy.any((p) => (p[0] - x).abs() + (p[1] - y).abs() < 3)) continue;
    if (out.any((p) => (p[0] - x).abs() + (p[1] - y).abs() < 9)) continue;
    out.add([x, y]);
  }
  return out;
}

/// Что лежит в блёстке: предмет (или null) и сколько меди.
({String? item, int money}) rollFind(GameState s, int index) {
  final rnd = math.Random(_seed(s.mapId, s.day * 13 + index * 5 + 1));
  final money = (4 + rnd.nextInt(8)) * (1 + s.chapter);
  // обрывок карты — пока не собрана карта и нет ненайденного клада
  if (s.chapter >= 2 && s.count('map_scrap') < 3 && treasureMapOf(s) == null && rnd.nextInt(100) < 24) {
    return (item: 'map_scrap', money: 0);
  }
  if (rnd.nextInt(100) < 45) return (item: null, money: money * 2);
  final table = _regionLoot[_regionOf(s.mapId)]!;
  var roll = rnd.nextInt(table.values.fold(0, (a, b) => a + b));
  for (final e in table.entries) {
    roll -= e.value;
    if (roll < 0) return (item: e.key, money: 0);
  }
  return (item: 'herb', money: 0);
}

// ------------------------------------------------------------------ клады

/// Карты, где зарывают клады (порядок не менять — номер лежит в сейве).
const treasurePlaces = [
  'buena', 'forest', 'road', 'roa', 'wasteland', 'rikarisu', 'desert', 'wind_port', 'zant', 'great_forest', 'doldia', 'millishion',
  'red_jaw', 'fittoa_ruins', 'north_road', 'rosenberg', 'sharia', 'sharia_woods', 'rapan', 'begaritt_dunes', 'asura_road', 'ars', 'necross',
  'stone_forest', 'irel', 'superd_forest',
];

/// Карта, где ждёт клад (null — карты клада пока нет).
String? treasureMapOf(GameState s) {
  final i = s.flagValue('treasure_at');
  return i <= 0 || i > treasurePlaces.length ? null : treasurePlaces[i - 1];
}

/// Награда клада: монеты и редкая вещь по силе главы, которой у героев ещё нет.
({int money, String? gear, Map<String, int> extra}) treasureLoot(GameState s) {
  final rnd = math.Random(_seed('клад', s.flagValue('treasures') * 31 + s.day));
  final top = 260 + s.chapter * 330;
  final gear = [
    for (final d in items)
      if (d.equippable && d.rarity != Rarity.common && d.price >= top * 0.25 && d.price <= top && !_owned(s, d.id)) d,
  ]..sort((a, b) => a.price.compareTo(b.price));
  return (
    money: 45 * (1 + s.chapter) + rnd.nextInt(30) * (1 + s.chapter),
    gear: gear.isEmpty ? null : gear[rnd.nextInt(gear.length)].id,
    extra: {'crystal_shard': 1 + rnd.nextInt(2), if (s.chapter >= 6) 'hi_potion': 1 else 'potion': 2},
  );
}

bool _owned(GameState s, String id) =>
    s.has(id) || s.characters.values.any((c) => c.weapon == id || c.armor == id || c.accessory == id);
