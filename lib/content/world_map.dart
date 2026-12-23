/// Карта мира: места, их точки на рисунке 640×360 (tools/build_worldmap.py) и путь близнецов по главам.
library;

import 'homes.dart';
import '../core/game_state.dart';

enum PlaceKind { village, town, capital, port, fort, camp, ruin, forest, cave, tower, sky, road }

class MapPlace {
  const MapPlace(this.id, this.name, this.x, this.y, this.kind, this.maps, this.note, {this.when});

  final String id;
  final String name;

  /// Точка на рисунке карты.
  final double x, y;
  final PlaceKind kind;

  /// Карты игры, которые относятся к этому месту (первая — главная).
  final List<String> maps;
  final String note;

  /// Когда место есть на карте (Роа сменяется развалинами Фиттоа).
  final bool Function(GameState s)? when;
}

bool _beforeDisaster(GameState s) => s.chapter < 5 || s.flag('epilogue_done');
bool _afterDisaster(GameState s) => s.chapter >= 5;

const double worldMapW = 640, worldMapH = 360;

const List<MapPlace> mapPlaces = [
  MapPlace('buena', 'Буэна', 264, 186, PlaceKind.village, ['buena', 'greyrat_house', 'buena_store', 'buena_elder', 'forest'],
      'Деревня среди полей, где родились близнецы.', when: _beforeDisaster),
  MapPlace('road', 'Дорога в Роа', 254, 177, PlaceKind.road, ['road'], 'День пути через перелески.', when: _beforeDisaster),
  MapPlace('roa', 'Роа', 243, 168, PlaceKind.town, ['roa', 'guild', 'roa_inn', 'manor', 'house_roa'], 'Столица области Фиттоа. Здесь поместье Бореасов.',
      when: _beforeDisaster),
  MapPlace('mine', 'Старая шахта', 232, 154, PlaceKind.cave, ['mine'], 'Заброшенные штольни у подножия хребта.', when: _beforeDisaster),
  MapPlace('fittoa_ruins', 'Лагерь Фиттоа', 246, 170, PlaceKind.camp, ['fittoa_ruins', 'refugee_hq'],
      'Там, где стоял Роа, — ровное поле и шатры беженцев.', when: _afterDisaster),
  MapPlace('wasteland', 'Пустошь', 586, 90, PlaceKind.road, ['wasteland'], 'Сюда вас выбросил Инцидент Телепортации.'),
  MapPlace('rikarisu', 'Рикарис', 560, 68, PlaceKind.town, ['rikarisu', 'rik_guild', 'rik_inn'], 'Город демонов внутри древнего кратера.'),
  MapPlace('ruins', 'Руины супердов', 540, 94, PlaceKind.ruin, ['ruins'], 'Всё, что осталось от деревни народа Руйерда.'),
  MapPlace('desert', 'Пустыня каравана', 502, 114, PlaceKind.road, ['desert'], 'Барханы между Рикарисом и морем.'),
  MapPlace('wind_port', 'Ветряной порт', 472, 160, PlaceKind.port, ['wind_port', 'port_inn', 'customs', 'warehouse', 'ship'],
      'Самый южный город Демонического континента.'),
  MapPlace('necross', 'Некросс', 497, 60, PlaceKind.fort, ['necross', 'necross_hall'], 'Крепость бессмертной Атофе.'),
  MapPlace('stone_forest', 'Каменный лес', 534, 44, PlaceKind.forest, ['stone_forest'], 'Деревья здесь давно стали камнем.'),
  MapPlace('zant', 'Порт Зант', 477, 208, PlaceKind.port, ['zant', 'zant_inn'], 'Ворота континента Миллис.'),
  MapPlace('great_forest', 'Великий лес', 503, 222, PlaceKind.forest, ['great_forest', 'slaver_den'], 'Три месяца в году здесь идёт дождь.'),
  MapPlace('doldia', 'Деревня Дольдиа', 533, 218, PlaceKind.village, ['doldia', 'doldia_jail'], 'Дома на деревьях и народ зверолюдов.'),
  MapPlace('millishion', 'Миллишион', 531, 288, PlaceKind.capital, ['millishion', 'millis_tavern', 'house_millis'],
      'Святой город: белые стены, золотой собор.'),
  MapPlace('red_jaw', 'Красная Челюсть', 285, 144, PlaceKind.fort, ['red_jaw'], 'Единственный проход через хребет Красных Драконов.'),
  MapPlace('north_road', 'Северная дорога', 262, 116, PlaceKind.road, ['north_road'], 'Снег, волки и редкие обозы.'),
  MapPlace('rosenberg', 'Розенберг', 225, 92, PlaceKind.town, ['rosenberg', 'rosen_inn', 'rosen_guild'], 'Город авантюристов у края снегов.'),
  MapPlace('ice_cave', 'Ледяная пещера', 212, 70, PlaceKind.cave, ['ice_cave'], 'Здесь лёд не тает даже летом.'),
  MapPlace('sharia', 'Шария', 150, 78, PlaceKind.capital,
      ['sharia', 'uni_hall', 'dorm', 'uni_library', 'family_home', 'family_yard', 'family_basement', 'orsted_office'],
      'Город магов. Университет Раноа и дом Грейратов.'),
  MapPlace('sharia_woods', 'Лес за Шарией', 127, 93, PlaceKind.forest, ['sharia_woods'], 'Тихий сосновый лес за городской стеной.'),
  MapPlace('tower', 'Забытая башня магов', 180, 72, PlaceKind.tower, ['tower_f1', 'tower_f2', 'tower_f3', 'tower_top'],
      'Башня, которой нет ни в одной летописи.'),
  MapPlace('rapan', 'Лапан', 190, 304, PlaceKind.town, ['rapan', 'rapan_tavern'], 'Город у Лабиринта Телепортации, континент Бегарит.'),
  MapPlace('begaritt_dunes', 'Дюны Бегарита', 217, 316, PlaceKind.road, ['begaritt_dunes'], 'Песок, жара и скорпионы.'),
  MapPlace('labyrinth', 'Лабиринт Телепортации', 243, 300, PlaceKind.cave, ['lab_f1', 'lab_f2', 'lab_deep_a', 'lab_deep_b', 'lab_deep_c', 'lab_hydra'],
      'Каждый неверный шаг — прыжок неизвестно куда.'),
  MapPlace('sky_fortress', 'Хаос Брейкер', 318, 40, PlaceKind.sky, ['sky_fortress'], 'Небесная крепость Перугиуса. Парит над облаками.'),
  MapPlace('asura_road', 'Тракт на Арс', 172, 184, PlaceKind.road, ['asura_road'], 'Лучшая дорога в мире — и самая опасная для принцессы.'),
  MapPlace('ars', 'Арс', 120, 186, PlaceKind.capital, ['ars', 'ars_palace', 'darius_manor', 'catacombs_f1', 'catacombs_f2'], 'Столица Асуры, самый большой город мира.'),
  MapPlace('irel', 'Ирель', 346, 106, PlaceKind.town, ['irel', 'irel_inn'], 'Второй город Бихейрила. Пахнет смолой и опилками.'),
  MapPlace('superd_forest', 'Лес супердов', 352, 125, PlaceKind.forest, ['superd_forest'], 'Последняя деревня супердов прячется здесь.'),
  MapPlace('sokas_cave', 'Пещера Сокаса', 324, 94, PlaceKind.cave, ['sokas_cave'], 'Здесь растёт трава, которая лечит чуму.'),
];

/// Как близнецы прошли мир: места по порядку. Отрезок виден, когда побывали на обоих концах.
/// Третье поле — чем ехали: 'walk' (пешком), 'sea' (морем), 'magic' (телепортация).
const List<(String, String, String)> mapRoute = [
  ('buena', 'road', 'walk'),
  ('road', 'roa', 'walk'),
  ('roa', 'mine', 'walk'),
  ('fittoa_ruins', 'wasteland', 'magic'),
  ('wasteland', 'rikarisu', 'walk'),
  ('rikarisu', 'ruins', 'walk'),
  ('rikarisu', 'desert', 'walk'),
  ('desert', 'wind_port', 'walk'),
  ('wind_port', 'zant', 'sea'),
  ('zant', 'great_forest', 'walk'),
  ('great_forest', 'doldia', 'walk'),
  ('doldia', 'millishion', 'walk'),
  ('millishion', 'red_jaw', 'sea'),
  ('red_jaw', 'fittoa_ruins', 'walk'),
  ('red_jaw', 'north_road', 'walk'),
  ('north_road', 'rosenberg', 'walk'),
  ('rosenberg', 'ice_cave', 'walk'),
  ('rosenberg', 'sharia', 'walk'),
  ('sharia', 'sharia_woods', 'walk'),
  ('sharia', 'tower', 'walk'),
  ('sharia', 'rapan', 'magic'),
  ('rapan', 'begaritt_dunes', 'walk'),
  ('begaritt_dunes', 'labyrinth', 'walk'),
  ('sharia', 'sky_fortress', 'magic'),
  ('sky_fortress', 'asura_road', 'magic'),
  ('asura_road', 'ars', 'walk'),
  ('sharia', 'necross', 'magic'),
  ('necross', 'stone_forest', 'walk'),
  ('sharia', 'irel', 'magic'),
  ('irel', 'superd_forest', 'walk'),
  ('irel', 'sokas_cave', 'walk'),
];

MapPlace? placeById(String id) {
  for (final p in mapPlaces) {
    if (p.id == id) return p;
  }
  return null;
}

/// Место, к которому относится карта игры.
MapPlace? placeOfMap(String map, GameState s) {
  final mapId = townOf(map);
  for (final p in mapPlaces) {
    if (p.maps.contains(mapId) && (p.when == null || p.when!(s))) return p;
  }
  for (final p in mapPlaces) {
    if (p.maps.contains(mapId)) return p;
  }
  return null;
}

bool placeVisited(MapPlace p, GameState s) => p.maps.any((m) => s.flag('visited_$m') || s.mapId == m);

/// Места, которые сейчас показаны на карте: посещённые и нужные прямо сейчас ([goal] — карта цели).
List<MapPlace> shownPlaces(GameState s, {String? goal}) => [
      for (final p in mapPlaces)
        if ((p.when == null || p.when!(s)) && (placeVisited(p, s) || (goal != null && p.maps.contains(goal)))) p,
    ];

/// Подписи больших земель: появляются, когда герои туда добрались.
const List<(String, double, double, String)> mapRegions = [
  ('Асура', 175, 208, 'buena'),
  ('Северные земли', 178, 54, 'rosenberg'),
  ('Демонический континент', 530, 128, 'wasteland'),
  ('Миллис', 545, 262, 'zant'),
  ('Бегарит', 160, 336, 'rapan'),
  ('Небесный континент', 420, 58, 'sky_fortress'),
];
