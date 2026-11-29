/// Карты: тайлы из JSON (tools/build_maps.py) и описание того, что на них есть (NPC, двери, монстры).
library;

import 'dialogue.dart';

const int tileSize = 16;

class TileInfo {
  const TileInfo(this.index, this.solid, this.name);
  final int index;
  final bool solid;
  final String name;
}

/// assets/images/sprites.json — какой тайл/персонаж/монстр где лежит в картинках.
class SpriteManifest {
  SpriteManifest({
    required this.tilesPerRow,
    required this.tiles,
    required this.chars,
    required this.mobs,
    required this.decor,
  });

  final int tilesPerRow;
  final Map<String, TileInfo> tiles;
  final Map<String, int> chars;
  final Map<String, int> mobs;
  final Map<String, List<int>> decor;

  static SpriteManifest fromJson(Map<String, dynamic> j) {
    final tiles = <String, TileInfo>{};
    (j['tiles'] as Map).forEach((k, v) {
      final m = (v as Map).cast<String, dynamic>();
      tiles[k as String] = TileInfo((m['i'] as num).toInt(), m['solid'] as bool, m['name'] as String? ?? '');
    });
    return SpriteManifest(
      tilesPerRow: (j['tilesPerRow'] as num).toInt(),
      tiles: tiles,
      chars: (j['chars'] as Map).map((k, v) => MapEntry(k as String, (v as num).toInt())),
      mobs: (j['mobs'] as Map).map((k, v) => MapEntry(k as String, (v as num).toInt())),
      decor: (j['decor'] as Map)
          .map((k, v) => MapEntry(k as String, (v as List).map((e) => (e as num).toInt()).toList())),
    );
  }
}

class MapData {
  MapData({
    required this.id,
    required this.w,
    required this.h,
    required this.rows,
    required this.points,
    required this.rects,
    required this.decor,
  });

  final String id;
  final int w;
  final int h;
  final List<String> rows;
  final Map<String, List<int>> points;
  final Map<String, List<int>> rects;
  final List<({String kind, int x, int y})> decor;

  String tileAt(int x, int y) {
    if (x < 0 || y < 0 || x >= w || y >= h) return ' ';
    return rows[y][x];
  }

  List<int> point(String name) {
    final p = points[name];
    if (p == null) throw StateError('На карте $id нет точки «$name»');
    return p;
  }

  bool hasPoint(String name) => points.containsKey(name);

  static MapData fromJson(Map<String, dynamic> j) => MapData(
        id: j['id'] as String,
        w: (j['w'] as num).toInt(),
        h: (j['h'] as num).toInt(),
        rows: (j['rows'] as List).cast<String>(),
        points: (j['points'] as Map)
            .map((k, v) => MapEntry(k as String, (v as List).map((e) => (e as num).toInt()).toList())),
        rects: ((j['rects'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, (v as List).map((e) => (e as num).toInt()).toList())),
        decor: [
          for (final d in (j['decor'] as List? ?? const []))
            (kind: (d as Map)['kind'] as String, x: (d['x'] as num).toInt(), y: (d['y'] as num).toInt()),
        ],
      );
}

/// Пара «условие → сцена». Берётся первая подходящая.
class Talk {
  const Talk(this.scene, [this.when]);
  final String scene;
  final Cond? when;
}

class NpcDef {
  const NpcDef({
    required this.id,
    required this.name,
    required this.sprite,
    required this.point,
    required this.talk,
    this.when,
    this.facing = 'down',
    this.wander = 0,
    this.mark,
  });

  final String id;
  final String name;
  final String sprite;
  final String point;
  final List<Talk> talk;

  /// Когда NPC стоит на карте (null — всегда).
  final Cond? when;
  final String facing;

  /// Бродит в радиусе N клеток.
  final int wander;

  /// Показывать «!» над головой (сюжет ждёт).
  final Cond? mark;
}

enum ObjKind { chest, shelf, sign, bed, board, well, dummy, herb, generic }

class ObjDef {
  const ObjDef({
    required this.id,
    required this.point,
    required this.kind,
    this.talk = const [],
    this.when,
    this.loot = const {},
    this.money = 0,
    this.respawnDays = 0,
  });

  final String id;
  final String point;
  final ObjKind kind;
  final List<Talk> talk;
  final Cond? when;

  /// Сундук / трава: что даёт.
  final Map<String, int> loot;
  final int money;

  /// Трава вырастает снова через N дней (0 — один раз).
  final int respawnDays;
}

class WarpDef {
  const WarpDef({
    required this.at,
    required this.toMap,
    required this.toPoint,
    this.when,
    this.blocked = '',
    this.blockedScene,
  });

  /// Имя точки или прямоугольника на карте.
  final String at;
  final String toMap;
  final String toPoint;
  final Cond? when;

  /// Что сказать, если пройти пока нельзя.
  final String blocked;
  final String? blockedScene;
}

class SpawnDef {
  const SpawnDef({
    required this.id,
    required this.point,
    required this.group,
    required this.sprite,
    this.respawnDays = 3,
    this.when,
    this.wander = 3,
    this.aggro = 4,
  });

  final String id;
  final String point;
  final String group;
  final String sprite;

  /// Через сколько дней появится снова (-1 — никогда).
  final int respawnDays;
  final Cond? when;
  final int wander;
  final int aggro;
}

class TriggerDef {
  const TriggerDef({required this.area, required this.scene, this.when, this.once = true});
  final String area;
  final String scene;
  final Cond? when;
  final bool once;
}

class MapDef {
  const MapDef({
    required this.id,
    required this.name,
    this.npcs = const [],
    this.objects = const [],
    this.warps = const [],
    this.spawns = const [],
    this.triggers = const [],
    this.battleBg = 'field',
    this.indoor = false,
  });

  final String id;
  final String name;
  final List<NpcDef> npcs;
  final List<ObjDef> objects;
  final List<WarpDef> warps;
  final List<SpawnDef> spawns;
  final List<TriggerDef> triggers;
  final String battleBg;
  final bool indoor;
}
