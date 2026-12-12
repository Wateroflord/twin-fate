/// Карты: тайлы из JSON (tools/build_maps.py) и описание того, что на них есть (NPC, двери, монстры).
library;

import 'dialogue.dart';

const int tileSize = 16;

/// Полоса кадров в листе (боссы, эффекты): верх полосы, размер кадра и сколько их.
class Strip {
  const Strip(this.y, this.w, this.h, this.n);
  final int y;
  final int w;
  final int h;
  final int n;
}

Map<String, int> _ints(Object? j) =>
    ((j as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt()));

Map<String, Strip> _strips(Object? j) => ((j as Map?) ?? const {}).map((k, v) {
      final m = (v as Map).cast<String, dynamic>();
      return MapEntry(k as String,
          Strip((m['y'] as num).toInt(), (m['w'] as num).toInt(), (m['h'] as num).toInt(), (m['n'] as num).toInt()));
    });

/// assets/images/sprites.json — что где лежит в картинках (собирает tools/import_ninja.py + build_maps.py).
class SpriteManifest {
  SpriteManifest({
    required this.solid,
    required this.chars,
    required this.mobs,
    required this.bosses,
    required this.faces,
    required this.mobFaces,
    required this.fx,
    required this.icons,
    required this.ground,
    required this.groundPerRow,
    required this.objects,
  });

  /// Символы карты, сквозь которые нельзя пройти.
  final String solid;
  final Map<String, int> chars;
  final Map<String, int> mobs;
  final Map<String, Strip> bosses;
  final Map<String, int> faces;
  final Map<String, int> mobFaces;
  final Map<String, Strip> fx;
  final Map<String, int> icons;
  final Map<String, int> ground;
  final int groundPerRow;

  /// имя → [x, y, w, h] в objects.png
  final Map<String, List<int>> objects;

  bool isSolid(String ch) => solid.contains(ch);

  static SpriteManifest fromJson(Map<String, dynamic> j) => SpriteManifest(
        solid: j['solid'] as String? ?? ' ',
        chars: _ints(j['chars']),
        mobs: _ints(j['mobs']),
        bosses: _strips(j['bosses']),
        faces: _ints(j['faces']),
        mobFaces: _ints(j['mobFaces']),
        fx: _strips(j['fx']),
        icons: _ints(j['icons']),
        ground: _ints(j['ground']),
        groundPerRow: (j['groundPerRow'] as num?)?.toInt() ?? 16,
        objects: ((j['objects'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, (v as List).map((e) => (e as num).toInt()).toList())),
      );
}

/// Объект на карте: имя спрайта, x — центр, y — низ (в пикселях). По y сортируется глубина.
class MapObject {
  const MapObject(this.name, this.x, this.y);
  final String name;
  final int x;
  final int y;
}

class MapData {
  MapData({
    required this.id,
    required this.w,
    required this.h,
    required this.rows,
    required this.points,
    required this.rects,
    this.ground = const [],
    this.overlay = const [],
    this.objects = const [],
  });

  final String id;
  final int w;
  final int h;
  final List<String> rows;
  final Map<String, List<int>> points;
  final Map<String, List<int>> rects;

  /// Номер тайла земли в ground.png для каждой клетки [y][x].
  final List<List<int>> ground;

  /// [x, y, тайл] — цветы, мосты, поле поверх земли.
  final List<List<int>> overlay;
  final List<MapObject> objects;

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

  static List<int> _il(Object? v) => (v as List).map((e) => (e as num).toInt()).toList();

  static MapData fromJson(Map<String, dynamic> j) => MapData(
        id: j['id'] as String,
        w: (j['w'] as num).toInt(),
        h: (j['h'] as num).toInt(),
        rows: (j['rows'] as List).cast<String>(),
        points: (j['points'] as Map).map((k, v) => MapEntry(k as String, _il(v))),
        rects: ((j['rects'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, _il(v))),
        ground: [for (final r in (j['ground'] as List? ?? const [])) _il(r)],
        overlay: [for (final r in (j['overlay'] as List? ?? const [])) _il(r)],
        objects: [
          for (final o in (j['objects'] as List? ?? const []))
            MapObject((o as List)[0] as String, (o[1] as num).toInt(), (o[2] as num).toInt()),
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

/// herb и ore — собираемое (возвращается через respawnDays), fishing — место для рыбалки.
enum ObjKind {
  chest, shelf, sign, bed, board, well, dummy, herb, ore, fishing, generic,

  /// Нажимная плита: наступил — опустилась (флаг plate_<id>).
  plate,

  /// Шипы: то выдвигаются, то прячутся; ранят, если наступить на выдвинутые.
  trap,

  /// Запечатанная дверь/преграда: твёрдая, пока [ObjDef.when] истинно.
  barrier,
}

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
    this.secret = false,
  });

  final String id;
  final String point;
  final ObjKind kind;

  /// Тайник: не виден, пока не подойдёшь вплотную (с «Чутьём на клады» — издалека); добыча вдвое больше с этим талантом.
  final bool secret;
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
    this.fog = false,
  });

  final String id;
  final String name;

  /// Туман: мини-карта показывает только исследованное (лабиринты).
  final bool fog;
  final List<NpcDef> npcs;
  final List<ObjDef> objects;
  final List<WarpDef> warps;
  final List<SpawnDef> spawns;
  final List<TriggerDef> triggers;
  final String battleBg;
  final bool indoor;
}
