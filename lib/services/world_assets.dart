/// Загружает карты и описание спрайтов при старте игры.
library;

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../content/homes.dart';
import '../core/world.dart';

class WorldAssets {
  WorldAssets(this.manifest, this.maps);

  final SpriteManifest manifest;
  final Map<String, MapData> maps;

  static const List<String> mapIds = [
    'buena',
    'greyrat_house',
    'buena_store',
    'buena_elder',
    'forest',
    'road',
    'roa',
    'guild',
    'roa_inn',
    'manor',
    'mine',
    'wasteland',
    'rikarisu',
    'rik_guild',
    'rik_inn',
    'ruins',
    'desert',
    'wind_port',
    'port_inn',
    'customs',
    'warehouse',
    'ship',
    'zant',
    'zant_inn',
    'great_forest',
    'doldia',
    'doldia_jail',
    'slaver_den',
    'millishion',
    'millis_tavern',
    'red_jaw',
    'fittoa_ruins',
    'refugee_hq',
    'house_roa',
    'house_millis',
    'north_road',
    'rosenberg',
    'rosen_inn',
    'rosen_guild',
    'ice_cave',
    'sharia',
    'uni_hall',
    'dorm',
    'uni_library',
    'rapan',
    'rapan_tavern',
    'begaritt_dunes',
    'lab_f1',
    'lab_f2',
    'lab_deep_a',
    'lab_deep_b',
    'lab_deep_c',
    'lab_hydra',
    'family_home',
    'family_basement',
    'family_yard',
    'sharia_woods',
    'orsted_office',
    'tower_f1',
    'tower_f2',
    'tower_f3',
    'tower_top',
    'sky_fortress',
    'asura_road',
    'ars',
    'ars_palace',
    'darius_manor',
    'catacombs_f1',
    'catacombs_f2',
    'necross',
    'necross_hall',
    'stone_forest',
    'irel',
    'irel_inn',
    'superd_forest',
    'sokas_cave',
  ];

  static Future<WorldAssets> load() async {
    final manifest = SpriteManifest.fromJson(
        (jsonDecode(await rootBundle.loadString('assets/images/sprites.json')) as Map).cast<String, dynamic>());
    final maps = <String, MapData>{};
    for (final id in [...mapIds, for (final h in homes) h.id]) {
      final j = (jsonDecode(await rootBundle.loadString('assets/maps/$id.json')) as Map).cast<String, dynamic>();
      maps[id] = MapData.fromJson(j);
    }
    return WorldAssets(manifest, maps);
  }

  bool solidAt(MapData m, int x, int y) => manifest.isSolid(m.tileAt(x, y));
}
