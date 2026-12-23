/// Мир на Flame: земля, объекты по глубине, герой, спутники, NPC, монстры, животные,
/// смена дня и ночи, погода, свет, плавные переходы между картами.
/// Вся логика (что делать при разговоре, бое, переходе) — в GameController.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../content/barks.dart';
import '../content/crowds.dart';
import '../content/world.dart' show mapDefs;
import '../core/crowd.dart';
import '../content/pets.dart';
import '../content/touch.dart';
import '../core/pathing.dart';
import '../core/world.dart';
import '../services/game_controller.dart';
import 'atlas.dart';

part 'auto_walk.dart';
part 'labels.dart';

const double _speed = 64; // пикселей в секунду (4 клетки)
const double _mobSpeed = 22;
const double _chaseSpeed = 40;

class _Npc {
  _Npc(this.def, this.x, this.y) : hx = x, hy = y, tx = x, ty = y, facing = def.facing;
  final NpcDef def;
  double x, y;
  final double hx, hy;
  double tx, ty;
  double wait = 1;
  String facing;
  bool moving = false;
  final math.Random rnd = math.Random(1);

  /// Эмоция над головой и сколько ей осталось.
  String? emote;
  double emoteT = 0;
  late double emoteCd = 4 + (def.id.hashCode % 9).abs().toDouble();

  /// Взгляд по сторонам у стоящих на месте.
  double glanceCd = 3;
  double glanceT = 0;

  /// Работа (кузнец бьёт молотом): фаза цикла.
  double work = 0;
  bool get worker => def.id.contains('smith') || def.sprite == 'smith';
}

class _Mob {
  _Mob(this.def, this.x, this.y) : hx = x, hy = y, tx = x, ty = y;
  final SpawnDef def;
  double x, y;
  final double hx, hy;
  double tx, ty;
  double wait = 0.5;
  String facing = 'down';
  late final math.Random rnd = math.Random(def.id.hashCode);
}

/// Мирные животные (куры, коровы, кошки) — просто бродят для жизни.
class _Critter {
  _Critter(this.sprite, this.x, this.y, int seed) : hx = x, hy = y, tx = x, ty = y, rnd = math.Random(seed);
  final String sprite;
  double x, y;
  final double hx, hy;
  double tx, ty;
  double wait = 1;
  String facing = 'down';
  bool moving = false;
  final math.Random rnd;

  /// Погладили: сердечко над головой. Второй раз за прогулку в счёт не идёт.
  double loveT = 0;
  bool petted = false;
}

class _Obj {
  _Obj(this.def, this.tx, this.ty);
  final ObjDef def;
  final int tx, ty;
}

enum _Weather { clear, rain, leaves, snow, dust, petals, storm, fog }

class _Particle {
  _Particle(this.kind, this.x, this.y, this.vx, this.vy, this.life) : max = life;
  final int kind; // 0 дождь, 1 лист, 2 снег, 3 пыль, 4 светлячок, 5 облачко от шагов, 6 брызги
  double x, y, vx, vy, life;
  final double max;
  double phase = 0;
}

class _Light {
  const _Light(this.x, this.y, this.r, this.color);
  final double x, y, r;
  final Color color;
}

class TwinGame extends FlameGame {
  TwinGame(this.ctrl, this.atlas);

  final GameController ctrl;
  final Atlas atlas;

  ui.Image? _groundImage;
  int _loadedMap = -1;
  int _loadedWorld = -1;
  bool _loading = false;
  double zoom = 2, _baseZoom = 2;

  /// Настройка «Камера»: дальше, обычно, ближе.
  double get _camera => const [0.8, 1.0, 1.3][ctrl.settings.cameraZoom];

  final List<_Npc> _npcs = [];
  final List<_Mob> _mobList = [];
  final List<_Obj> _objs = [];
  final List<_Critter> _critters = [];

  /// Прохожие на улицах (только в городах).
  Crowd? _crowd;
  int _crowdSize = 0;
  final Map<String, WarpDef> _warpTiles = {};
  final Map<String, List<TriggerDef>> _triggerTiles = {};
  final List<Offset> _trail = [];

  /// Прогулка по нажатию (lib/game/auto_walk.dart).
  final _Walk _walk = _Walk();
  String? _resumeOn;

  /// Подписи (lib/game/labels.dart): двери и дороги этой карты, готовые надписи, с кем сейчас заговоришь.
  final List<_DoorSign> _signs = [];
  final Map<String, TextPainter> _signText = {};
  _Npc? _focus;
  final Set<String> _hiddenTiles = {};
  final Set<String> _openChests = {};

  // лабиринт: запечатанные двери, плиты, шипы
  final Set<String> _barriers = {};
  final List<_Obj> _plates = [];
  final List<_Obj> _traps = [];
  double _trapCd = 0;
  final List<_Light> _staticLights = [];
  final List<_Particle> _particles = [];
  final math.Random _rnd = math.Random(7);

  double _anim = 0;
  bool _moving = false;

  /// Сколько секунд герой идёт не останавливаясь: через секунду он бежит.
  double _runT = 0;
  bool get _running => _runT > 1;
  double get _walkSpeed => _speed * (1 + 0.45 * ((_runT - 0.9) / 0.5).clamp(0.0, 1.0));
  int _lastTx = -999, _lastTy = -999;
  double _fade = 1; // затемнение при входе на карту
  double _banner = 0; // сколько ещё показывать название места
  String _bannerText = '';
  double _stepDust = 0;
  _Weather _weather = _Weather.clear;

  /// Время года на этой карте (какие листы картинок брать).
  int _season = 1;

  final Paint _shadow = Paint()..color = const Color(0x44000000);

  @override
  Color backgroundColor() => const Color(0xFF0B0A10);

  final Map<String, ui.Image> _emotes = {};
  static const _emoteNames = ['happy', 'dots', 'question', 'love', 'sleep', 'shout', 'shock', 'sad', 'angry'];

  @override
  Future<void> onLoad() async {
    for (final e in _emoteNames) {
      try {
        _emotes[e] = await images.load('emotes/$e.png');
      } catch (_) {}
    }
    camera.viewfinder.anchor = Anchor.center;
    world.add(_WorldRenderer(this));
    await _reloadMap();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.y > 0) _baseZoom = math.max(2.0, (size.y / (11 * tileSize)).floorToDouble());
    zoom = _baseZoom * _camera;
  }

  MapData get _data => ctrl.mapData;
  bool get _indoor => ctrl.mapDef.indoor;

  // ------------------------------------------------------------------ загрузка карты

  Future<void> _reloadMap() async {
    if (!ctrl.inGame) return;
    _loading = true;
    try {
      await _doReload();
    } catch (e, st) {
      debugPrint('WORLD: ошибка загрузки карты ${ctrl.state.mapId}: $e\n$st');
    } finally {
      _loading = false;
    }
  }

  Future<void> _doReload() async {
    final version = ctrl.mapVersion;
    if (_smoke) debugPrint('WORLD: загрузка ${ctrl.state.mapId} v$version');
    final data = _data;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    _season = ctrl.sceneSeason;
    final groundSheet = atlas.groundFor(_season);
    const t = tileSize * 1.0;
    for (var y = 0; y < data.h && y < data.ground.length; y++) {
      final row = data.ground[y];
      for (var x = 0; x < data.w && x < row.length; x++) {
        c.drawImageRect(groundSheet, atlas.groundSrc(row[x]), Rect.fromLTWH(x * t, y * t, t, t), atlas.px);
      }
    }
    for (final o in data.overlay) {
      c.drawImageRect(groundSheet, atlas.groundSrc(o[2]), Rect.fromLTWH(o[0] * t, o[1] * t, t, t), atlas.px);
    }
    // неподвижные тени — сразу в картинку земли, чтобы не рисовать их каждый кадр
    final whole = Rect.fromLTWH(0, 0, data.w * t, data.h * t);
    _drawShadows(c, whole);
    _drawWallShade(c, whole);
    final pic = rec.endRecording();
    final img = await pic.toImage(data.w * tileSize, data.h * tileSize);
    pic.dispose();
    if (version != ctrl.mapVersion) return;
    final oldGround = _groundImage;
    _groundImage = img;
    oldGround?.dispose();
    _indexMap();
    _npcs.clear();
    _mobList.clear();
    _trail.clear();
    _walk
      ..stop()
      ..markT = 0;
    _fanT = 0;
    _particles.clear();
    _spawnCritters();
    _rebuildActors();
    _spawnCrowd();
    _collectLights();
    _collectSigns();
    _focus = null;
    _weather = _pickWeather();
    _ambientSound();
    _loadedMap = version;
    _lastTx = (ctrl.state.x / tileSize).floor();
    _lastTy = ((ctrl.state.y - 3) / tileSize).floor();
    _fade = 1;
    _banner = 2.6;
    _bannerText = ctrl.placeName;
    if (_smoke) debugPrint('WORLD: готово ${ctrl.state.mapId} v$version');
  }

  static const bool _smoke = bool.fromEnvironment('SMOKE');
  double _smokeLog = 0;

  @override
  void lifecycleStateChange(AppLifecycleState state) {
    if (_smoke) debugPrint('WORLD: lifecycle $state');
    super.lifecycleStateChange(state);
  }

  /// Предметы карты, заранее посчитанные: откуда в атласе, куда, на какой глубине, какая клетка.
  final List<({Rect src, Rect dst, double depth, String key, bool chest})> _things = [];

  /// Буферы для рисования предметов одной командой (drawRawAtlas) вместо сотен.
  Float32List _rst = Float32List(0), _rects = Float32List(0), _depths = Float32List(0);

  void _indexMap() {
    _things.clear();
    for (final o in _data.objects) {
      final src = atlas.objectSrc(o.name);
      if (src == null) continue;
      _things.add((
        src: src,
        dst: Rect.fromLTWH(o.x - src.width / 2, o.y - src.height, src.width, src.height),
        depth: o.y - 0.5,
        key: '${(o.x / tileSize).floor()},${((o.y - 1) / tileSize).floor()}',
        chest: o.name == 'chest',
      ));
    }
    // сразу по глубине — при рисовании останется только вплести между ними людей
    _things.sort((a, b) => a.depth != b.depth ? a.depth.compareTo(b.depth) : a.dst.left.compareTo(b.dst.left));
    _rst = Float32List(_things.length * 4);
    _rects = Float32List(_things.length * 4);
    _depths = Float32List(_things.length);
    _warpTiles.clear();
    _triggerTiles.clear();
    final data = _data;
    final def = ctrl.mapDef;
    void mark<T>(Map<String, T> into, String at, T value) {
      final p = data.points[at];
      if (p != null) into['${p[0]},${p[1]}'] = value;
      final r = data.rects[at];
      if (r != null) {
        for (var y = r[1]; y < r[1] + r[3]; y++) {
          for (var x = r[0]; x < r[0] + r[2]; x++) {
            into['$x,$y'] = value;
          }
        }
      }
    }

    for (final w in def.warps) {
      mark(_warpTiles, w.at, w);
    }
    // на одной клетке может быть несколько событий (одна поляна — разные сцены по ходу сюжета)
    for (final t in def.triggers) {
      final tiles = <String, TriggerDef>{};
      mark(tiles, t.area, t);
      for (final k in tiles.keys) {
        (_triggerTiles[k] ??= []).add(t);
      }
    }
  }

  static final RegExp _critterName = RegExp(r'^(chicken|cow|cat|dog|horse|pig|frog|donkey)\d*$');

  void _spawnCritters() {
    _critters.clear();
    if (_indoor) return;
    var seed = 1;
    _data.points.forEach((name, p) {
      final m = _critterName.firstMatch(name);
      if (m == null) return;
      final pos = _pointPos(name);
      _critters.add(_Critter('mob:${m.group(1)}', pos.dx, pos.dy, seed++));
    });
  }

  /// Прохожие выходят из дверей и с дорог за городом. Дешёвые клетки — мостовая и тропы.
  void _spawnCrowd() {
    _crowd = null;
    final def = crowds[_data.id];
    if (def == null || _indoor) return;
    final gates = <(int, int)>[
      for (final e in _data.points.entries)
        if (e.key.endsWith('_out')) (e.value[0], e.value[1]),
      for (final e in _data.rects.entries)
        if (e.key.startsWith('exit_')) (e.value[0] + e.value[2] ~/ 2, e.value[1] + e.value[3] ~/ 2),
    ];
    final crowd = Crowd(
      w: _data.w,
      h: _data.h,
      solid: (x, y) => ctrl.assets.solidAt(_data, x, y),
      cost: (x, y) => '=+:_'.contains(_data.tileAt(x, y)) ? 1 : 4,
      gates: gates,
      folk: def.folk,
      kids: def.kids,
      guards: def.guards,
      seed: ctrl.state.day * 31 + ctrl.mapVersion,
    );
    // стоящих жителей обходят стороной
    for (final n in _npcs) {
      final x = (n.x / tileSize).floor(), y = ((n.y - 3) / tileSize).floor();
      crowd.avoid(x, y);
      crowd.avoid(x, y + 1);
    }
    _crowdSize = def.count;
    crowd.fill(_crowdWant, watch: _crowdWatch);
    _crowd = crowd;
  }

  /// Ёлки близнецов, которые сейчас стоят на этой карте.
  Iterable<_Obj> get _yolkas => _objs.where((o) => o.def.id.startsWith('yolka_') && ctrl.objectAvailable(o.def));

  int get _crowdWant {
    final wet = _weather == _Weather.rain || _weather == _Weather.storm ? 0.5 : 1.0;
    return (_crowdSize * crowdShare(ctrl.timeOfDay) * wet).round();
  }

  int get _crowdWatch => ctrl.isNight ? 2 : 0;

  void _updateCrowd(double dt) {
    final wet = _weather == _Weather.rain || _weather == _Weather.storm;
    _crowd?.update(dt, want: _crowdWant, watch: _crowdWatch, hurry: wet ? 1.7 : 1, heroX: ctrl.state.x, heroY: ctrl.state.y);
  }

  /// Прохожий рядом с героем: на кнопку A отвечает парой слов.
  Walker? _walkerNear() {
    final crowd = _crowd;
    if (crowd == null) return null;
    final at = Offset(ctrl.state.x, ctrl.state.y) + _facingVec * 8;
    Walker? best;
    var bd = 20.0;
    for (final a in crowd.walkers) {
      if (a.alpha < 1) continue;
      final d = (Offset(a.x, a.y) - at).distance;
      if (d < bd) (best, bd) = (a, d);
    }
    return best;
  }

  void _collectLights() {
    _staticLights.clear();
    for (final o in _data.objects) {
      switch (o.name) {
        case 'lamp_post':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 12.0, 58, const Color(0x55FFC46A)));
        case 'oven':
        case 'forge':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 6.0, 44, const Color(0x55FF8A3A)));
        case 'wall_lamp':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 9.0, _dark ? 62 : 40, const Color(0x66FFB45A)));
        case 'glowshroom':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 7.0, 42, const Color(0x5570F0E0)));
        case 'rune_stone':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 7.0, 30, const Color(0x5570D8FF)));
        case 'ice_crystal':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 6.0, 34, const Color(0x55A0E0FF)));
        case 'candle':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 13.0, 22, const Color(0x55FFC878)));
        case 'crystal':
        case 'crystal2':
          _staticLights.add(_Light(o.x.toDouble(), o.y - 6.0, 30, const Color(0x4460E0FF)));
        case 'well':
        case 'fountain':
          if (!_indoor) _staticLights.add(_Light(o.x.toDouble(), o.y - 8.0, 26, const Color(0x2260A0FF)));
      }
      // окна домов ночью светятся тёплым светом
      if (!_indoor && (o.name.startsWith('house') || o.name == 'inn' || o.name == 'hall' || o.name == 'shop')) {
        _staticLights.add(_Light(o.x - 9.0, o.y - 13.0, 15, const Color(0x77FFC060)));
        _staticLights.add(_Light(o.x + 9.0, o.y - 13.0, 15, const Color(0x77FFC060)));
      }
    }
  }

  /// Подземелья: темно, свет только от фонаря героя и кристаллов.
  bool get _dark =>
      const {'mine', 'ruins', 'slaver_den', 'ice_cave', 'sokas_cave'}.contains(_data.id) || _data.id.startsWith('lab_') || _data.id.startsWith('catacombs');

  /// Снежный север: метель или ясные морозные ночи с северным сиянием.
  bool get _north => const {'north_road', 'rosenberg'}.contains(_data.id);

  _Weather _pickWeather() {
    if (!ctrl.settings.weather) return _Weather.clear;
    final w = ctrl.weatherHere();
    return _Weather.values.firstWhere((x) => x.name == w, orElse: () => _Weather.clear);
  }

  Offset _pointPos(String name) {
    final p = _data.points[name];
    if (p == null) return Offset(_data.w * 8.0, _data.h * 8.0);
    return Offset(p[0] * tileSize + tileSize / 2, p[1] * tileSize + tileSize - 3.0);
  }

  void _rebuildActors() {
    final def = ctrl.mapDef;
    final oldNpcs = {for (final n in _npcs) n.def.id: n};
    _npcs
      ..clear()
      ..addAll([
        for (final n in def.npcs)
          if (ctrl.npcVisible(n))
            oldNpcs[n.id] ?? (() {
              final p = _pointPos(n.point);
              return _Npc(n, p.dx, p.dy);
            })(),
      ]);
    final oldMobs = {for (final m in _mobList) m.def.id: m};
    _mobList
      ..clear()
      ..addAll([
        for (final s in def.spawns)
          if (ctrl.spawnActive(s))
            oldMobs[s.id] ?? (() {
              final p = _pointPos(s.point);
              return _Mob(s, p.dx, p.dy);
            })(),
      ]);
    _objs
      ..clear()
      ..addAll([
        for (final o in def.objects)
          if (_data.points[o.point] != null) _Obj(o, _data.points[o.point]![0], _data.points[o.point]![1]),
      ]);
    _hiddenTiles.clear();
    _openChests.clear();
    for (final o in _objs) {
      if (o.def.kind == ObjKind.ore && !ctrl.objectAvailable(o.def)) _hiddenTiles.add('${o.tx},${o.ty}');
      // мебель и сундуки, которых ещё нет (не куплены, босс не побеждён), не рисуются
      if (o.def.when != null && !o.def.when!(ctrl.state)) _hiddenTiles.add('${o.tx},${o.ty}');
      if (o.def.kind == ObjKind.chest && ctrl.chestOpened(o.def)) _openChests.add('${o.tx},${o.ty}');
    }
    _barriers.clear();
    _plates.clear();
    _traps.clear();
    for (final o in _objs) {
      switch (o.def.kind) {
        case ObjKind.barrier:
          if (o.def.when == null || o.def.when!(ctrl.state)) _barriers.add('${o.tx},${o.ty}');
        case ObjKind.plate:
          _plates.add(o);
        case ObjKind.trap:
          _traps.add(o);
        case ObjKind.generic:
          // ёлка занимает клетку, пока стоит
          if (o.def.id.startsWith('yolka_') && o.def.when!(ctrl.state)) _barriers.add('${o.tx},${o.ty}');
        default:
      }
    }
    _loadedWorld = ctrl.worldVersion;
  }

  // ------------------------------------------------------------------ кадр

  @override
  void update(double dt) {
    super.update(dt);
    // Flame зовёт update(0) прямо во время перестройки экрана: думать и сообщать что-то в этот момент нельзя
    if (dt <= 0) {
      if (ctrl.inGame && _loadedMap == ctrl.mapVersion) _updateCamera();
      return;
    }
    try {
      _update(dt);
    } catch (e, st) {
      // ошибка одного кадра не должна останавливать весь мир
      if (!_reported) {
        _reported = true;
        debugPrint('WORLD: ошибка кадра: $e\n$st');
      }
    }
  }

  bool _reported = false;

  /// Поверх мира открыт непрозрачный экран: меню, бой, лавка, мини-игра, нарисованная сцена.
  /// Через полсекунды (когда кончится плавное появление) мир под ним можно не рисовать — телефон греется меньше.
  double _coverT = 0;
  bool get _covered => switch (ctrl.mode) {
        Mode.explore => false,
        Mode.dialogue => (ctrl.dialogue?.bg ?? 'map') != 'map',
        _ => true,
      };

  void _update(double dt) {
    if (!ctrl.inGame) return;
    _coverT = _covered ? _coverT + dt : 0;
    if (_smoke) {
      _smokeLog += dt;
      if (_smokeLog > 3) {
        _smokeLog = 0;
        debugPrint('WORLD: ${ctrl.state.mapId} v${ctrl.mapVersion}/$_loadedMap ${ctrl.mode.name} loading=$_loading');
      }
    }
    if (ctrl.mapVersion != _loadedMap) {
      if (!_loading) _reloadMap();
      return;
    }
    if (ctrl.mode == Mode.explore) _lifeSounds(dt);
    // стемнело или рассвело — сменить фон (сверчки вместо птиц)
    if (_ambNight != ctrl.isNight) {
      _ambNight = ctrl.isNight;
      _ambientSound();
    }
    if (ctrl.worldVersion != _loadedWorld) _rebuildActors();
    dt = math.min(dt, 0.05);
    _anim += dt;
    _fade = math.max(0, _fade - dt * 2.5);
    if (ctrl.mode == Mode.explore) _banner = math.max(0, _banner - dt);
    final exploring = ctrl.mode == Mode.explore;
    if (exploring) {
      // бой по дороге к цели кончился — идём дальше
      if (_resumeOn == ctrl.state.mapId) scheduleMicrotask(() => ctrl.autoGoal.value = ctrl.mode == Mode.explore);
      _resumeOn = null;
      _walkUpdate(dt);
    } else {
      ctrl.tapWorld = null;
      if (ctrl.mode == Mode.battle && ctrl.autoGoal.value) _resumeOn = ctrl.state.mapId;
      _walk.markT = 0;
      if (_walk.on || ctrl.autoGoal.value) _walkStop();
    }
    _movePlayer(exploring ? dt : 0);
    _cineHero(dt);
    _updateNpcs(dt);
    _updateMobs(dt, exploring);
    _updateCritters(dt);
    if (exploring) _updateCrowd(dt);
    _updateBarks(dt);
    if (exploring) {
      _checkTile();
      _checkTraps(dt);
      _interaction();
    } else {
      ctrl.actionRequested = false;
    }
    _updateCamera(dt);
    _updateParticles(dt);
  }

  /// Шипы выдвигаются по очереди: у каждой клетки свой сдвиг по времени.
  bool _spikesUp(_Obj o) => ((_anim + o.tx * 0.37 + o.ty * 0.61) % 2.4) < 1.1;

  void _checkTraps(double dt) {
    _trapCd -= dt;
    if (_traps.isEmpty || _trapCd > 0) return;
    final s = ctrl.state;
    final tx = (s.x / tileSize).floor();
    final ty = ((s.y - 3) / tileSize).floor();
    for (final t in _traps) {
      if (t.tx == tx && t.ty == ty && _spikesUp(t)) {
        ctrl.trapHit();
        _trapCd = 1.0;
        return;
      }
    }
  }

  /// Огород: на грядке видно, что растёт и насколько подросло.
  void _drawCrops(Canvas c) {
    if (_data.id != 'family_yard') return;
    final s = ctrl.state;
    for (final o in _objs) {
      if (!o.def.id.startsWith('plot_')) continue;
      final i = int.tryParse(o.def.id.substring(5)) ?? 0;
      final seed = s.flagValue('plot${i}_seed');
      if (seed == 0) continue;
      const icons = ['herb', 'gourd', 'gourd'];
      const days = [1, 2, 3];
      final k = ((s.day - s.flagValue('plot${i}_day') + 0.3) / days[seed - 1]).clamp(0.3, 1.0);
      final src = atlas.iconSrc(icons[seed - 1]);
      if (src == null) continue;
      final w = src.width * k, h = src.height * k;
      c.drawImageRect(atlas.icons, src,
          Rect.fromLTWH(o.tx * tileSize + (tileSize - w) / 2, o.ty * tileSize + tileSize - h - 1, w, h), atlas.px);
      if (k >= 1) {
        final a = 0.5 + 0.5 * math.sin(_anim * 4 + i);
        c.drawRect(Rect.fromLTWH(o.tx * tileSize + tileSize - 3.0, o.ty * tileSize + 1.0, 2, 2),
            Paint()..color = Color.fromRGBO(255, 240, 150, a));
      }
    }
  }

  /// Плиты, шипы и круги телепортации — плоские, рисуются прямо на полу.
  void _drawLabFloor(Canvas c, Rect view) {
    _drawCrops(c);
    for (final p in _plates) {
      _drawObjAt(c, ctrl.state.flag('plate_${p.def.id}') ? 'plate_down' : 'plate', p.tx, p.ty);
    }
    for (final t in _traps) {
      _drawObjAt(c, _spikesUp(t) ? 'spikes' : 'spikes_off', t.tx, t.ty);
    }
    if (!_data.id.startsWith('lab_')) return;
    for (final w in ctrl.mapDef.warps) {
      final pt = _data.points[w.at];
      if (pt == null) continue;
      final cx = pt[0] * tileSize + tileSize / 2, cy = pt[1] * tileSize + tileSize / 2;
      if (!view.inflate(20).contains(Offset(cx, cy))) continue;
      final deep = w.toMap != '@pad';
      final col = deep ? const Color(0xFFFFB84A) : const Color(0xFF7AD0FF);
      final pulse = 0.55 + 0.25 * math.sin(_anim * 3 + pt[0].toDouble());
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = col.withValues(alpha: pulse);
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 15, height: 9), ring);
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy), width: 9, height: 5), ring..strokeWidth = 0.8);
      final dot = Paint()..color = col.withValues(alpha: 0.9);
      for (var i = 0; i < 5; i++) {
        final a = _anim * (deep ? 1.6 : 2.2) + i * math.pi * 2 / 5;
        c.drawRect(Rect.fromLTWH((cx + math.cos(a) * 7).roundToDouble(), (cy + math.sin(a) * 4).roundToDouble(), 1, 1), dot);
      }
      c.drawOval(Rect.fromCenter(center: Offset(cx, cy - 2), width: 10, height: 6),
          Paint()..color = col.withValues(alpha: 0.12 * pulse));
    }
  }

  void _drawObjAt(Canvas c, String name, int tx, int ty) {
    final src = atlas.objectSrc(name);
    if (src == null) return;
    c.drawImageRect(atlas.objects, src,
        Rect.fromLTWH(tx * tileSize + (tileSize - src.width) / 2, ty * tileSize + tileSize - src.height, src.width, src.height), atlas.px);
  }

  void _movePlayer(double dt) {
    final s = ctrl.state;
    var j = ctrl.joystick;
    if (dt > 0 && j.distance < 0.2) j = _walkDir(dt) ?? Offset.zero;
    final len = j.distance;
    if (dt == 0 || len < 0.2) {
      _moving = false;
      _runT = 0;
      return;
    }
    // долго идёт прямо — переходит на бег
    _runT = (len > 0.9 || _walk.on) && !_indoor ? _runT + dt : 0;
    final speed = _walkSpeed;
    final k = len.clamp(0.0, 1.0);
    final dx = j.dx / len * speed * k * dt;
    final dy = j.dy / len * speed * k * dt;
    s.facing = dx.abs() > dy.abs() ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
    final ox = s.x, oy = s.y;
    _npcBump = false;
    _squeeze = math.max(0, _squeeze - dt);
    if (!_blocked(s.x + dx, s.y)) s.x += dx;
    if (!_blocked(s.x, s.y + dy)) s.y += dy;
    _moving = (s.x - ox).abs() + (s.y - oy).abs() > 0.01;
    final stopped = (s.x - ox).abs() + (s.y - oy).abs() < (dx.abs() + dy.abs()) * 0.3;
    _bumpT = _npcBump && stopped && _squeeze <= 0 ? _bumpT + dt : 0;
    if (_bumpT > 0.45) {
      _bumpT = 0;
      _squeeze = 0.7;
    }
    _walkBump(dt, _moving);
    if (_moving) {
      // след — ровными шажками, чтобы спутники держали расстояние на любой скорости
      final to = Offset(s.x, s.y);
      if (_trail.isEmpty || (_trail.last - to).distance > 40) _trail.add(to);
      for (var gap = to - _trail.last; gap.distance >= 2.1; gap = to - _trail.last) {
        _trail.add(_trail.last + gap / gap.distance * 2.1);
        if (_trail.length > 80) _trail.removeAt(0);
      }
      _stepDust -= dt;
      if (_stepDust <= 0 && !_indoor) {
        _stepDust = _running ? 0.17 : 0.28;
        _particles.add(_Particle(5, s.x + (_rnd.nextDouble() - 0.5) * 4, s.y, 0, -4, 0.45));
      }
      _stepSound -= dt;
      if (_stepSound <= 0) {
        _stepSound = _running ? 0.23 : 0.31;
        ctrl.sound.sfx(_stepKind(s.x, s.y), volume: 0.22, rate: 0.9 + _rnd.nextDouble() * 0.2);
      }
    }
  }

  bool _ambNight = false;
  double _stepSound = 0;
  double _critterSound = 6;

  /// Звук шага по тому, на чём стоит герой.
  String _stepKind(double x, double y) {
    if (_indoor || _data.id == 'ship') return 'step_wood';
    final ch = _data.tileAt((x / tileSize).floor(), ((y - 3) / tileSize).floor());
    if (const {'=', '_', '+', '%', 'g', 'v', 'B'}.contains(ch)) return ch == 'B' ? 'step_wood' : 'step_stone';
    if (const {'desert', 'wasteland'}.contains(_data.id)) return 'step_sand';
    return 'step_grass';
  }

  /// Фон окружения: дождь, метель, волны, сверчки, капли в пещере, гул таверны — по карте, погоде и часу.
  void _ambientSound() {
    final id = _data.id;
    final (loop, vol) = _ambientFor(id);
    ctrl.sound.ambient(loop, volume: vol);
  }

  static const _taverns = {
    'roa_inn', 'rik_inn', 'port_inn', 'zant_inn', 'millis_tavern', 'guild', 'rik_guild', 'rosen_inn', 'rosen_guild', 'rapan_tavern', 'irel_inn',
  };
  static const _markets = {'roa', 'rikarisu', 'millishion', 'sharia', 'rapan', 'ars', 'irel', 'zant'};

  (String?, double) _ambientFor(String id) {
    if (_taverns.contains(id)) return ('crowd', 0.16);
    if (_indoor) return _weather == _Weather.rain ? ('rain', 0.18) : (null, 0.0);
    if (_dark || id.startsWith('catacombs') || id == 'sokas_cave' || id == 'ice_cave') return ('cave_drip', 0.4);
    if (ctrl.settings.weather) {
      if (_weather == _Weather.storm) return ('storm', 0.5);
      if (_weather == _Weather.rain) return ('rain', 0.5);
      if (_weather == _Weather.snow) return ('blizzard', _north ? 0.42 : 0.2);
    }
    if (const {'wind_port', 'zant', 'ship'}.contains(id)) return ('waves', 0.35);
    if (ctrl.isNight) {
      if (id == 'fittoa_ruins' || id == 'desert') return ('campfire', 0.35);
      if (ctrl.sceneSeason != 3) return ('crickets', 0.22);
      return ('blizzard', 0.14);
    }
    if (const {'desert', 'wasteland', 'red_jaw', 'begaritt_dunes', 'necross', 'stone_forest', 'sky_fortress'}.contains(id)) return ('wind_loop', 0.35);
    if (_markets.contains(id)) return ('crowd', 0.12);
    if (const {'buena', 'forest', 'great_forest', 'doldia', 'superd_forest', 'sharia_woods', 'family_yard'}.contains(id)) return ('river', 0.18);
    return (null, 0.0);
  }

  /// Птицы днём на природе, утки у воды, гул в тавернах.
  void _lifeSounds(double dt) {
    _critterSound -= dt;
    if (_critterSound > 0) return;
    _critterSound = 5 + _rnd.nextDouble() * 7;
    final id = _data.id;
    final day = !ctrl.isNight;
    if (_taverns.contains(id)) {
      ctrl.sound.sfx(_rnd.nextBool() ? 'voice' : 'voice3', volume: 0.12, rate: 0.7 + _rnd.nextDouble() * 0.6);
      return;
    }
    if (_indoor || _dark || _weather == _Weather.rain || _weather == _Weather.storm || !day) return;
    if (const {'buena', 'forest', 'road', 'great_forest', 'doldia', 'roa', 'millishion', 'zant'}.contains(id)) {
      ctrl.sound.sfx(_rnd.nextInt(4) == 0 ? 'wings' : 'bird', volume: 0.16, rate: 0.9 + _rnd.nextDouble() * 0.3);
    } else if (const {'wind_port', 'ship'}.contains(id)) {
      ctrl.sound.sfx('bird', volume: 0.12, rate: 0.7);
    }
  }

  bool _solid(double x, double y) {
    final tx = (x / tileSize).floor();
    final ty = (y / tileSize).floor();
    if (_barriers.isNotEmpty && _barriers.contains('$tx,$ty')) return true;
    return ctrl.assets.solidAt(_data, tx, ty);
  }

  bool _blocked(double x, double y) {
    if (ctrl.noClip) return false;
    const hw = 4.5;
    const top = 5.0;
    const bottom = 1.5;
    if (_solid(x - hw, y - top) || _solid(x + hw, y - top) || _solid(x - hw, y + bottom) || _solid(x + hw, y + bottom)) {
      return true;
    }
    final me = Offset(ctrl.state.x, ctrl.state.y);
    for (final n in _npcs) {
      final d = (Offset(n.x, n.y) - Offset(x, y)).distance;
      // не застревать, если уже стоим вплотную: разрешаем отходить
      if (d < 9 && d < (Offset(n.x, n.y) - me).distance) {
        _npcBump = true;
        if (_squeeze <= 0) return true;
      }
    }
    return false;
  }

  /// Кто-то встал в дверях и не пускает: если упираться полсекунды, герой протиснется.
  bool _npcBump = false;
  double _bumpT = 0, _squeeze = 0;

  void _checkTile() {
    final s = ctrl.state;
    final tx = (s.x / tileSize).floor();
    final ty = ((s.y - 3) / tileSize).floor();
    if (tx == _lastTx && ty == _lastTy) return;
    final key = '$tx,$ty';
    final warp = _warpTiles[key];
    if (warp != null) {
      final px = _lastTx, py = _lastTy;
      final ok = ctrl.onWarp(warp);
      if (!ok) {
        _walkStop();
        // отступить назад, на прошлую клетку
        if (px > -999) {
          s.x = px * tileSize + tileSize / 2;
          s.y = py * tileSize + tileSize - 3.0;
        }
        return;
      }
      // перенеслись — старая дорога больше не годится
      _walkStop(goal: false);
      if (ctrl.mapVersion != _loadedMap) return;
    }
    _lastTx = tx;
    _lastTy = ty;
    ctrl.stepOnFind(tx, ty);
    if (ctrl.mapDef.fog) ctrl.state.reveal(_data.id, tx, ty, _data.w, _data.h, 5);
    for (final p in _plates) {
      if (p.tx == tx && p.ty == ty) ctrl.stepOnObject(p.def);
    }
    for (final trig in _triggerTiles[key] ?? const <TriggerDef>[]) {
      if (ctrl.triggerReady(trig)) {
        ctrl.onTrigger(trig);
        break;
      }
    }
  }

  Offset get _facingVec => switch (ctrl.state.facing) {
        'left' => const Offset(-1, 0),
        'right' => const Offset(1, 0),
        'up' => const Offset(0, -1),
        _ => const Offset(0, 1),
      };

  void _interaction() {
    final s = ctrl.state;
    final me = Offset(s.x, s.y - 4);
    final front = me + _facingVec * 13;
    _Npc? npc;
    var best = 18.0;
    for (final n in _npcs) {
      final d = (Offset(n.x, n.y - 4) - front).distance;
      if (d < best) {
        best = d;
        npc = n;
      }
    }
    _Obj? obj;
    if (npc == null) {
      final ftx = (front.dx / tileSize).floor();
      final fty = (front.dy / tileSize).floor();
      final mtx = (me.dx / tileSize).floor();
      final mty = (me.dy / tileSize).floor();
      for (final o in _objs) {
        if (!ctrl.objectAvailable(o.def)) continue;
        if (o.def.kind == ObjKind.plate || o.def.kind == ObjKind.trap || o.def.kind == ObjKind.barrier) continue;
        if ((o.tx == ftx && o.ty == fty) || (o.tx == mtx && o.ty == mty)) {
          obj = o;
          break;
        }
      }
    }
    _focus = npc;
    String? hint;
    if (npc != null) {
      hint = 'Говорить';
    } else if (obj != null) {
      hint = switch (obj.def.kind) {
        ObjKind.chest => ctrl.chestOpened(obj.def) ? 'Пусто' : 'Открыть',
        ObjKind.herb => 'Собрать',
        ObjKind.ore => 'Добыть',
        ObjKind.fishing => 'Рыбачить',
        ObjKind.board => 'Задания',
        ObjKind.sign => 'Читать',
        ObjKind.bed => 'Кровать',
        ObjKind.shelf => 'Книги',
        ObjKind.well => 'Колодец',
        ObjKind.dummy => 'Манекен',
        ObjKind.generic => 'Осмотреть',
        ObjKind.plate || ObjKind.trap || ObjKind.barrier => null,
      };
    }
    final passer = npc == null && obj == null ? _walkerNear() : null;
    if (passer != null) hint = 'Окликнуть';
    final beast = npc == null && obj == null && passer == null ? _critterNear() : null;
    if (beast != null) hint = 'Погладить';
    if (hint != _hint) {
      _hint = hint;
      // не во время перестройки виджетов
      scheduleMicrotask(() => ctrl.actionHint.value = _hint);
    }
    if (ctrl.actionRequested) {
      ctrl.actionRequested = false;
      if (npc != null) {
        npc.facing = _faceTowards(npc.x, npc.y, s.x, s.y);
        ctrl.interactNpc(npc.def);
      } else if (obj != null) {
        ctrl.interactObject(obj.def);
      } else if (passer != null) {
        _hail(passer);
      } else if (beast != null) {
        _petCritter(beast);
      }
    }
  }

  _Critter? _critterNear() {
    final at = Offset(ctrl.state.x, ctrl.state.y) + _facingVec * 9;
    _Critter? best;
    var bd = 17.0;
    for (final a in _critters) {
      final d = (Offset(a.x, a.y) - at).distance;
      if (d < bd) (best, bd) = (a, d);
    }
    return best;
  }

  /// Погладить зверя: замирает, смотрит на героя, над головой — сердечко.
  void _petCritter(_Critter a) {
    if (a.loveT > 0.6) return;
    a
      ..wait = 2.6
      ..moving = false
      ..loveT = 1.8
      ..facing = _faceTowards(a.x, a.y, ctrl.state.x, ctrl.state.y);
    final kind = a.sprite.substring(4);
    switch (kind) {
      case 'dog':
        ctrl.sound.sfx('dog', volume: 0.5);
      case 'chicken':
        ctrl.sound.sfx('bird', volume: 0.4, rate: 0.8);
      case 'cat':
        ctrl.sound.sfx('voice2', volume: 0.3, rate: 1.8);
      case 'frog':
        ctrl.sound.sfx('bounce', volume: 0.3, rate: 0.7);
      default:
        ctrl.sound.sfx('voice3', volume: 0.35, rate: 0.55);
    }
    if (!a.petted) {
      a.petted = true;
      ctrl.pettedAnimal();
    }
  }

  /// Окликнуть прохожего: останавливается, смотрит на героя и отвечает.
  void _hail(Walker a) {
    a
      ..wait = 3
      ..moving = false
      ..chat = null
      ..facing = _faceTowards(a.x, a.y, ctrl.state.x, ctrl.state.y);
    _bark(a.kid ? 'walker_kid' : a.watch ? 'walker_watch' : 'walker', 'Горожанин', () => Offset(a.x, a.y));
  }

  String _faceTowards(double fx, double fy, double tx, double ty) {
    final dx = tx - fx, dy = ty - fy;
    return dx.abs() > dy.abs() ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
  }

  /// Эмоция по характеру: дети радуются, стража скучает, ночью все сонные.
  String _pickEmote(_Npc n) {
    final sp = n.def.sprite;
    if (ctrl.isNight && !sp.contains('guard')) return n.rnd.nextBool() ? 'sleep' : 'dots';
    if (sp.startsWith('kid') || sp == 'julie') return n.rnd.nextBool() ? 'happy' : 'love';
    if (sp.contains('guard') || sp == 'knight_gold') return 'dots';
    if (sp == 'merchant' || n.def.id.contains('market')) return 'happy';
    if (sp == 'linia' || sp == 'pursena') return n.rnd.nextBool() ? 'shout' : 'happy';
    if (sp == 'zanoba') return 'love';
    const pool = ['dots', 'happy', 'question', 'happy', 'shout'];
    return pool[n.rnd.nextInt(pool.length)];
  }

  void _updateNpcLife(_Npc n, double dt, bool near) {
    if (n.emoteT > 0) {
      n.emoteT -= dt;
      if (n.emoteT <= 0) n.emote = null;
    } else if (!near && ctrl.mode == Mode.explore && !n.def.sprite.startsWith('mob:')) {
      n.emoteCd -= dt;
      if (n.emoteCd <= 0) {
        n.emoteCd = 9 + n.rnd.nextDouble() * 14;
        if (n.rnd.nextDouble() < 0.7) {
          n.emote = _pickEmote(n);
          n.emoteT = 1.8;
        }
      }
    }
    if (n.worker) n.work = (n.work + dt) % 1.1;
    // стоящие на месте иногда смотрят по сторонам
    if (n.def.wander == 0 && !near && !n.worker) {
      if (n.glanceT > 0) {
        n.glanceT -= dt;
        if (n.glanceT <= 0) n.facing = n.def.facing;
      } else {
        n.glanceCd -= dt;
        if (n.glanceCd <= 0) {
          n.glanceCd = 4 + n.rnd.nextDouble() * 5;
          n.glanceT = 1.2;
          n.facing = n.rnd.nextBool() ? 'left' : 'right';
        }
      }
    }
  }

  /// Шаг к цели кат-сцены. Возвращает новую позицию и направление; null — дошёл.
  (double, double, String)? _cineStep(double x, double y, String point, double dt) {
    final pt = _data.points[point];
    if (pt == null) return null;
    final tx = pt[0] * tileSize + tileSize / 2, ty = pt[1] * tileSize + tileSize - 3.0;
    final d = Offset(tx - x, ty - y);
    if (d.distance < 1.2) return null;
    final step = math.min(d.distance, 42 * dt);
    final v = d / d.distance * step;
    final facing = v.dx.abs() > v.dy.abs() ? (v.dx > 0 ? 'right' : 'left') : (v.dy > 0 ? 'down' : 'up');
    return (x + v.dx, y + v.dy, facing);
  }

  void _cineHero(double dt) {
    final p = ctrl.cineWalks['hero'];
    if (p == null) return;
    final s = ctrl.state;
    final r = _cineStep(s.x, s.y, p, dt);
    if (r == null) {
      ctrl.cineWalks.remove('hero');
      _moving = false;
      return;
    }
    s.x = r.$1;
    s.y = r.$2;
    s.facing = r.$3;
    _moving = true;
  }

  void _updateNpcs(double dt) {
    final s = ctrl.state;
    for (final n in _npcs) {
      final cine = ctrl.cineWalks[n.def.id];
      if (cine != null) {
        final r = _cineStep(n.x, n.y, cine, dt);
        if (r == null) {
          ctrl.cineWalks.remove(n.def.id);
          n.moving = false;
          // дошёл — смотрит на героя
          final d = Offset(s.x - n.x, s.y - n.y);
          n.facing = d.dx.abs() > d.dy.abs() ? (d.dx > 0 ? 'right' : 'left') : (d.dy > 0 ? 'down' : 'up');
        } else {
          n.x = r.$1;
          n.y = r.$2;
          n.facing = r.$3;
          n.moving = true;
        }
        continue;
      }
      final near = (Offset(n.x, n.y) - Offset(s.x, s.y)).distance < 26;
      _updateNpcLife(n, dt, near);
      if (near || n.def.wander == 0 || ctrl.mode != Mode.explore) {
        n.moving = false;
        if (near) n.facing = _faceTowards(n.x, n.y, s.x, s.y);
        continue;
      }
      if (n.wait > 0) {
        n.wait -= dt;
        n.moving = false;
        if (n.wait <= 0) {
          final r = n.def.wander * tileSize.toDouble();
          n.tx = n.hx + (n.rnd.nextDouble() * 2 - 1) * r;
          n.ty = n.hy + (n.rnd.nextDouble() * 2 - 1) * r;
        }
        continue;
      }
      final d = Offset(n.tx - n.x, n.ty - n.y);
      if (d.distance < 1) {
        n.wait = 1.5 + n.rnd.nextDouble() * 2.5;
        continue;
      }
      final step = d / d.distance * _mobSpeed * dt;
      final nx = n.x + step.dx, ny = n.y + step.dy;
      if (_solid(nx, ny - 3) || (Offset(nx, ny) - Offset(s.x, s.y)).distance < 10) {
        n.wait = 1;
        continue;
      }
      n.x = nx;
      n.y = ny;
      n.moving = true;
      n.facing = _faceTowards(0, 0, step.dx, step.dy);
    }
  }

  void _updateCritters(double dt) {
    for (final c in _critters) {
      c.loveT = math.max(0, c.loveT - dt);
      if (c.wait > 0) {
        c.wait -= dt;
        c.moving = false;
        if (c.wait <= 0) {
          final r = 2.5 * tileSize;
          c.tx = c.hx + (c.rnd.nextDouble() * 2 - 1) * r;
          c.ty = c.hy + (c.rnd.nextDouble() * 2 - 1) * r;
        }
        continue;
      }
      final d = Offset(c.tx - c.x, c.ty - c.y);
      if (d.distance < 1) {
        c.wait = 1 + c.rnd.nextDouble() * 4;
        continue;
      }
      final step = d / d.distance * 14 * dt;
      if (_solid(c.x + step.dx, c.y + step.dy - 3)) {
        c.wait = 0.6;
        c.tx = c.hx;
        c.ty = c.hy;
        continue;
      }
      c.x += step.dx;
      c.y += step.dy;
      c.moving = true;
      c.facing = _faceTowards(0, 0, step.dx, step.dy);
    }
  }

  void _updateMobs(double dt, bool exploring) {
    final s = ctrl.state;
    final me = Offset(s.x, s.y);
    final grace = DateTime.now().isBefore(ctrl.graceUntil);
    for (final m in _mobList) {
      final toMe = me - Offset(m.x, m.y);
      final dist = toMe.distance;
      final big = m.def.sprite.startsWith('boss:');
      if (exploring && !grace && dist < (big ? 18 : 10)) {
        ctrl.encounter(m.def);
        return;
      }
      final homeDist = (Offset(m.x, m.y) - Offset(m.hx, m.hy)).distance;
      final chase = exploring && !grace && dist < m.def.aggro * tileSize && homeDist < (m.def.wander + 5) * tileSize;
      Offset target;
      double speed;
      if (chase) {
        target = me;
        speed = _chaseSpeed;
      } else {
        if (m.wait > 0) {
          m.wait -= dt;
          if (m.wait <= 0) {
            final r = m.def.wander * tileSize.toDouble();
            m.tx = m.hx + (m.rnd.nextDouble() * 2 - 1) * r;
            m.ty = m.hy + (m.rnd.nextDouble() * 2 - 1) * r;
          }
          continue;
        }
        target = Offset(m.tx, m.ty);
        speed = _mobSpeed;
      }
      final d = target - Offset(m.x, m.y);
      if (d.distance < 1) {
        m.wait = 1 + m.rnd.nextDouble() * 2;
        continue;
      }
      final step = d / d.distance * speed * dt;
      final nx = m.x + step.dx, ny = m.y + step.dy;
      if (_solid(nx, ny - 3)) {
        m.wait = 0.8;
        m.tx = m.hx;
        m.ty = m.hy;
        continue;
      }
      m.x = nx;
      m.y = ny;
      m.facing = _faceTowards(0, 0, step.dx, step.dy);
    }
  }

  /// Крупный план в разговоре: 0 — обычный вид, 1 — камера у собеседников.
  double _talk = 0;
  Offset _talkAt = Offset.zero;
  double _z = 2;

  /// Куда смотреть в разговоре: между героем и тем, кто говорит (если он рядом).
  Offset _talkFocus() {
    final s = ctrl.state;
    final hero = Offset(s.x, s.y - 8);
    final who = ctrl.dialogue?.sprite;
    if (who == null || who == 'hero') return hero;
    _Npc? best;
    var bd = 9 * tileSize.toDouble();
    for (final n in _npcs) {
      if (n.def.sprite != who) continue;
      final d = (Offset(n.x, n.y) - hero).distance;
      if (d < bd) (best, bd) = (n, d);
    }
    return best == null ? hero : Offset.lerp(hero, Offset(best.x, best.y - 8), 0.6)!;
  }

  String? _hint;

  /// Куда встают спутники в разговоре: полукругом за плечами героя, лицом к собеседнику.
  final Map<String, Offset> _fan = {};
  Offset _fanLook = Offset.zero, _fanAt = Offset.zero;
  double _fanT = 0;

  void _planFan() {
    _fan.clear();
    final s = ctrl.state;
    final hero = Offset(s.x, s.y);
    _fanAt = hero;
    _Npc? with_;
    var bd = 3.2 * tileSize;
    for (final n in _npcs) {
      final d = (Offset(n.x, n.y) - hero).distance;
      if (d < bd) (with_, bd) = (n, d);
    }
    final front = with_ != null && bd > 1
        ? (Offset(with_.x, with_.y) - hero).direction
        : switch (s.facing) { 'left' => math.pi, 'right' => 0.0, 'up' => -math.pi / 2, _ => math.pi / 2 };
    _fanLook = with_ != null ? Offset(with_.x, with_.y) : hero + Offset(math.cos(front), math.sin(front)) * 24;
    final taken = <Offset>[hero];
    final spots = [
      for (final r in const [17.0, 29.0])
        for (final a in const [0.5, -0.5, 0.78, -0.78, 1.0]) hero + Offset(math.cos(front + a * math.pi) * r, math.sin(front + a * math.pi) * r * 0.86),
    ];
    for (final id in s.party) {
      if (id == 'hero') continue;
      for (final at in spots) {
        if (_solid(at.dx - 5, at.dy - 3) || _solid(at.dx + 5, at.dy - 3)) continue;
        if (taken.any((t) => (t - at).distance < 13)) continue;
        if (_npcs.any((n) => (Offset(n.x, n.y) - at).distance < 13)) continue;
        _fan[id] = at;
        taken.add(at);
        break;
      }
    }
  }

  /// Говорящий чуть подпрыгивает, пока звучит его реплика.
  double _talkBob(String sprite) {
    if (_talk < 0.5 || ctrl.dialogue?.sprite != sprite) return 0;
    return -(math.sin(_anim * 9).abs() * 1.6).roundToDouble();
  }

  // ------------------------------------------------------------------ реплики прохожих

  Offset Function()? _barkAt;
  TextPainter? _barkText;
  double _barkT = 0, _barkWait = 2.5;
  final List<String> _barkSaid = [];

  /// Сказанное о вещах — чтобы не повторяться подряд.
  final List<String> _touchSaid = [];
  double _touchTalk = -99;

  /// Ответ спутника: прозвучит, когда договорит герой.
  (String, String)? _reply;

  /// Где идёт спутник (по следу героя).
  Offset _followerAt(String id) {
    final s = ctrl.state;
    final i = s.party.where((p) => p != 'hero').toList().indexOf(id);
    final idx = _trail.length - 1 - (i + 1) * 8;
    return i >= 0 && idx >= 0 ? _trail[idx] : Offset(s.x - (i + 1) * 3, s.y - 1);
  }

  void _updateBarks(double dt) {
    if (ctrl.mode != Mode.explore) {
      _barkAt = null;
      _reply = null;
      return;
    }
    if (_barkAt != null) {
      _barkT += dt;
      if (_barkT > 3.4) {
        _barkAt = null;
        _barkWait = 2.0 + _rnd.nextDouble() * 4;
        if (_reply case (final text, final who) when ctrl.state.party.contains(who)) _say(text, () => _followerAt(who));
        _reply = null;
      }
      return;
    }
    _barkWait -= dt;
    if (_barkWait > 0) return;
    _barkWait = 1;
    final me = Offset(ctrl.state.x, ctrl.state.y);
    final near = [
      for (final n in _npcs)
        if (!ctrl.npcMarked(n.def) && (Offset(n.x, n.y) - me).distance < 84 && (Offset(n.x, n.y) - me).distance > 20) n,
    ];
    // болтающие прохожие тоже подают голос
    final talkers = [
      for (final a in _crowd?.walkers ?? const <Walker>[])
        if (a.chat != null && (Offset(a.x, a.y) - me).distance < 90) a,
    ];
    if (talkers.isNotEmpty && (near.isEmpty || _rnd.nextBool())) {
      final a = talkers[_rnd.nextInt(talkers.length)];
      _bark('walker', 'Горожанин', () => Offset(a.x, a.y));
      return;
    }
    if (near.isEmpty) return;
    final n = near[_rnd.nextInt(near.length)];
    _bark(n.def.id, n.def.name, () => Offset(n.x, n.y));
  }

  void _bark(String id, String name, Offset Function() at) {
    var lines = barksFor(ctrl.state, id, name).where((t) => !_barkSaid.contains(t)).toList();
    if (lines.isEmpty && id.startsWith('walker')) lines = barksFor(ctrl.state, id, name);
    if (lines.isEmpty) return;
    final text = lines[_rnd.nextInt(lines.length)];
    _barkSaid.add(text);
    if (_barkSaid.length > 14) _barkSaid.removeAt(0);
    _reply = null;
    _say(text, at);
  }

  /// Пузырь с репликой над головой.
  void _say(String text, Offset Function() at) {
    _barkAt = at;
    _barkT = 0;
    _barkText = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: 13.5 / zoom, height: 1.15, color: const Color(0xFF2A2230), fontWeight: FontWeight.w600)),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      maxLines: 3,
    )..layout(maxWidth: 190 / zoom);
  }

  void _drawBark(Canvas c, Rect view) {
    final n = _barkAt?.call(), tp = _barkText;
    if (n == null || tp == null) return;
    final k = math.min(1.0, math.min(_barkT / 0.18, (3.4 - _barkT) / 0.3)).clamp(0.0, 1.0);
    if (k <= 0) return;
    final pad = 6 / zoom;
    final w = tp.width + pad * 2, h = tp.height + pad * 1.4;
    // у верхнего края облачко — под ногами: наверху его закрыли бы отряд и цель
    final below = n.dy - 21 - h < view.top + 54 / zoom;
    final top = below ? n.dy + 9 / zoom : n.dy - 21 - h - 4 / zoom;
    final x = n.dx.clamp(view.left + w / 2 + 3, math.max(view.left + w / 2 + 3, view.right - w / 2 - 3)).toDouble();
    c.save();
    // выскакивает из головы говорящего
    final from = below ? n.dy : n.dy - 20;
    c.translate(n.dx, from);
    c.scale(0.7 + 0.3 * k);
    c.translate(-n.dx, -from);
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(x - w / 2, top, w, h), Radius.circular(5 / zoom));
    final root = below ? r.top + 0.5 : r.bottom - 0.5, tip = below ? r.top - 6 / zoom : r.bottom + 6 / zoom;
    final tail = Path()
      ..moveTo(n.dx - 5 / zoom, root)
      ..lineTo(n.dx, tip)
      ..lineTo(n.dx + 5 / zoom, root)
      ..close();
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 / zoom
      ..color = Color.fromRGBO(42, 34, 48, k);
    final fill = Paint()..color = Color.fromRGBO(255, 250, 236, k);
    c.drawRRect(r, edge);
    c.drawPath(tail, edge);
    c.drawRRect(r, fill);
    c.drawPath(tail, fill);
    if (k > 0.6) tp.paint(c, Offset(x - tp.width / 2, top + pad * 0.7));
    c.restore();
  }

  void _updateCamera([double dt = 0]) {
    if (size.x <= 0 || size.y <= 0) return;
    zoom = _baseZoom * _camera;
    final s = ctrl.state;
    final close = ctrl.mode == Mode.dialogue && ctrl.dialogue?.bg == 'map';
    if (close) {
      final f = _talkFocus();
      _talkAt = _talk < 0.02 ? f : Offset.lerp(_talkAt, f, 1 - math.exp(-dt * 4))!;
    }
    _talk = close ? math.min(1, _talk + dt * 2.4) : math.max(0, _talk - dt * 3.2);
    // спутники расходятся полукругом; если герой по сцене пошёл дальше — идут следом и встают заново
    final here = Offset(s.x, s.y);
    if (close && _fanT == 0) _planFan();
    _fanT = close && (_fanAt - here).distance < 6 ? math.min(1, _fanT + dt * 2.2) : math.max(0, _fanT - dt * 3);
    final k = Curves.easeInOut.transform(_talk);
    _z = zoom * (1 + 0.55 * k);
    final vw = size.x / _z, vh = size.y / _z;
    final mw = _data.w * tileSize.toDouble(), mh = _data.h * tileSize.toDouble();
    double clampX(double x) => mw <= vw ? mw / 2 : x.clamp(vw / 2, mw - vw / 2).toDouble();
    // окно реплики закрывает низ экрана — в разговоре лица держим выше середины
    final low = vh * 0.24 * k;
    // в комнатах оставляем сверху место под отряд и цель, чтобы они не закрывали верхнюю стену и героя у неё
    final head = _indoor ? 44 / zoom : 0.0;
    double clampY(double y) => mh + low + head <= vh ? (mh - head) / 2 : y.clamp(vh / 2 - head, mh - vh / 2 + low).toDouble();
    final free = Offset(clampX(s.x), clampY(s.y - 6));
    final talk = Offset(clampX(_talkAt.dx), clampY(_talkAt.dy + vh * 0.15));
    final at = Offset.lerp(free, talk, k)!;
    camera.viewfinder.zoom = _z;
    camera.viewfinder.position = Vector2(at.dx, at.dy);
  }

  Rect get _view {
    final p = camera.viewfinder.position;
    final vw = size.x / _z, vh = size.y / _z;
    return Rect.fromCenter(center: Offset(p.x, p.y), width: vw, height: vh);
  }

  // ------------------------------------------------------------------ погода и частицы

  void _updateParticles(double dt) {
    final v = _view;
    final rate = switch (_weather) {
      _Weather.rain => 90.0,
      _Weather.snow => _north ? 60.0 : 22.0,
      _Weather.leaves => 2.5,
      _Weather.dust => 5.0,
      _Weather.clear => 0.0,
      _Weather.petals => 3.0,
      _Weather.storm => 140.0,
      _Weather.fog => 1.2,
    };
    var n = rate * dt;
    while (n > 0) {
      if (_rnd.nextDouble() < n) {
        final x = v.left + _rnd.nextDouble() * (v.width + 40) - 20;
        final y = v.top - 10 + _rnd.nextDouble() * (_weather == _Weather.dust ? v.height : 20);
        switch (_weather) {
          case _Weather.rain:
            _particles.add(_Particle(0, x, y, -40, 280, 0.5 + _rnd.nextDouble() * 0.5));
          case _Weather.snow:
            _particles.add(_north
                ? _Particle(2, x + 40, y, -38 - _rnd.nextDouble() * 20, 34 + _rnd.nextDouble() * 18, 5)
                : _Particle(2, x, y, -6, 22 + _rnd.nextDouble() * 14, 6));
          case _Weather.leaves:
            _particles.add(_Particle(1, x, y, 8, 16 + _rnd.nextDouble() * 8, 9));
          case _Weather.dust:
            _particles.add(_Particle(3, x, y, (_rnd.nextDouble() - 0.5) * 4, -2 - _rnd.nextDouble() * 3, 4));
          case _Weather.petals:
            _particles.add(_Particle(7, x, y, 10, 12 + _rnd.nextDouble() * 8, 10));
          case _Weather.storm:
            _particles.add(_Particle(0, x, y, -90, 340, 0.4 + _rnd.nextDouble() * 0.4));
          case _Weather.fog:
            _particles.add(_Particle(8, v.left - 40, v.top + _rnd.nextDouble() * v.height, 8 + _rnd.nextDouble() * 6, 0,
                16 + _rnd.nextDouble() * 8));
          case _Weather.clear:
            break;
        }
      }
      n -= 1;
    }
    // светлячки — тёплыми ночами на природе
    if (!_indoor && !_dark && ctrl.settings.weather && ctrl.isNight && _weather == _Weather.clear) {
      final fire = _particles.where((p) => p.kind == 4).length;
      if (fire < 14 && _rnd.nextDouble() < dt * 3) {
        _particles.add(_Particle(4, v.left + _rnd.nextDouble() * v.width, v.top + _rnd.nextDouble() * v.height,
            (_rnd.nextDouble() - 0.5) * 8, (_rnd.nextDouble() - 0.5) * 8, 5 + _rnd.nextDouble() * 4));
      }
    }
    // гроза: вспышка молнии и гром с задержкой
    if (_weather == _Weather.storm && !_indoor) {
      _flashT = math.max(0, _flashT - dt * 2.5);
      _thunderIn -= dt;
      if (_thunderIn <= 0) {
        _thunderIn = 7 + _rnd.nextDouble() * 9;
        _flashT = 1;
        Future.delayed(Duration(milliseconds: 300 + _rnd.nextInt(900)), () => ctrl.sound.sfx('thunder', volume: 0.6));
      }
    } else {
      _flashT = 0;
    }
    final splashes = <_Particle>[];
    for (final p in _particles) {
      p.life -= dt;
      p.phase += dt;
      switch (p.kind) {
        case 1:
          p.x += (p.vx + math.sin(p.phase * 2.2) * 14) * dt;
          p.y += p.vy * dt;
        case 2:
          p.x += (p.vx + math.sin(p.phase * 1.7) * 6) * dt;
          p.y += p.vy * dt;
        case 7:
          p.x += (p.vx + math.sin(p.phase * 2.6) * 18) * dt;
          p.y += (p.vy + math.cos(p.phase * 1.9) * 6) * dt;
        case 8:
          p.x += p.vx * dt;
          p.y += math.sin(p.phase * 0.7) * 3 * dt;
        case 4:
          p.vx += (_rnd.nextDouble() - 0.5) * 30 * dt;
          p.vy += (_rnd.nextDouble() - 0.5) * 30 * dt;
          p.x += p.vx * dt;
          p.y += p.vy * dt;
        default:
          p.x += p.vx * dt;
          p.y += p.vy * dt;
      }
      if (p.kind == 0 && p.life <= 0 && _rnd.nextDouble() < 0.3) {
        splashes.add(_Particle(6, p.x, p.y, 0, 0, 0.25));
      }
    }
    _particles.addAll(splashes);
    _particles.removeWhere((p) => p.life <= 0 || p.y > v.bottom + 30);
    if (_particles.length > 400) _particles.removeRange(0, _particles.length - 400);
  }

  // ------------------------------------------------------------------ свет

  /// Насколько темно (0 — светлый день) и каким цветом.
  (double, Color) _ambient() {
    // во льду и у грибов светлее: стены сами отдают свет
    if (_dark) {
      return switch (_data.id) {
        'ice_cave' => (0.62, const Color(0xFF081430)),
        'sokas_cave' => (0.74, const Color(0xFF04100E)),
        'lab_hydra' => (0.70, const Color(0xFF060C20)),
        _ => (0.82, const Color(0xFF05040A)),
      };
    }
    final t = ctrl.timeOfDay;
    double night;
    if (t >= 7 && t < 18) {
      night = 0;
    } else if (t >= 18 && t < 21) {
      night = (t - 18) / 3;
    } else if (t >= 5 && t < 7) {
      night = 1 - (t - 5) / 2;
    } else {
      night = 1;
    }
    final dusk = (t >= 17 && t < 21) ? (1 - (t - 19).abs() / 2).clamp(0.0, 1.0) : 0.0;
    var a = night * 0.62;
    if (_weather == _Weather.rain || _weather == _Weather.storm) a = math.max(a, 0.22);
    if (_indoor) a *= 0.45;
    final color = Color.lerp(const Color(0xFF0A1238), const Color(0xFF4A2040), dusk)!;
    return (a, color);
  }

  void _drawLighting(Canvas c, Rect view) {
    final (a, color) = _ambient();
    if (a <= 0.01) return;
    // пасмурный день: фонари почти не видны — хватит лёгкой тени на весь экран
    if (!_dark && a < 0.3) {
      c.drawRect(view, Paint()..color = color.withValues(alpha: a));
      return;
    }
    final lights = <_Light>[
      for (final l in _staticLights)
        if (view.inflate(l.r).contains(Offset(l.x, l.y))) l,
      _Light(ctrl.state.x, ctrl.state.y - 8, _dark ? 76 : 46, const Color(0x33FFD9A0)),
      for (final o in _yolkas) _Light(o.tx * tileSize + 8.0, o.ty * tileSize - 18.0, 50, const Color(0x66FFD27A)),
      for (final a in _crowd?.walkers ?? const <Walker>[])
        if (a.watch && a.alpha > 0 && view.inflate(40).contains(Offset(a.x, a.y))) _Light(a.x, a.y - 6, 40 * a.alpha, const Color(0x55FFC46A)),
      for (final p in _particles)
        if (p.kind == 4) _Light(p.x, p.y, 10, const Color(0x66D8FF70)),
    ];
    // все огни — одной готовой «таблеткой света»: сначала вырезаем их из темноты, потом подкрашиваем
    final glow = _glow ??= _makeGlow();
    const g = 64.0;
    final n = lights.length;
    final rst = Float32List(n * 4), warm = Float32List(n * 4), src = Float32List(n * 4), tint = Int32List(n);
    for (var i = 0; i < n; i++) {
      final l = lights[i], r = l.r * (1 + math.sin(_anim * 9 + l.x) * 0.03), r2 = l.r * 0.8;
      rst[i * 4] = r * 2 / g;
      rst[i * 4 + 2] = l.x - r;
      rst[i * 4 + 3] = l.y - r;
      warm[i * 4] = r2 * 2 / g;
      warm[i * 4 + 2] = l.x - r2;
      warm[i * 4 + 3] = l.y - r2;
      src[i * 4 + 2] = g;
      src[i * 4 + 3] = g;
      tint[i] = l.color.withValues(alpha: l.color.a * a).toARGB32();
    }
    c.saveLayer(view, Paint());
    c.drawRect(view, Paint()..color = color.withValues(alpha: a));
    c.drawRawAtlas(glow, rst, src, null, null, null, Paint()
      ..filterQuality = FilterQuality.low
      ..blendMode = BlendMode.dstOut);
    c.restore();
    c.drawRawAtlas(glow, warm, src, tint, BlendMode.modulate, null, Paint()
      ..filterQuality = FilterQuality.low
      ..blendMode = BlendMode.plus);
  }

  ui.Image? _glow;

  /// Мягкий белый круг: в середине непрозрачный, к краю сходит на нет.
  static ui.Image _makeGlow() {
    final rec = ui.PictureRecorder();
    const mid = Offset(32, 32);
    Canvas(rec).drawCircle(mid, 32, Paint()..shader = ui.Gradient.radial(mid, 32, const [Color(0xFFFFFFFF), Color(0x00FFFFFF)]));
    final pic = rec.endRecording();
    final img = pic.toImageSync(64, 64);
    pic.dispose();
    return img;
  }

  // ------------------------------------------------------------------ рисование

  void renderWorld(Canvas c) {
    if (!ctrl.inGame || _groundImage == null || _loadedMap != ctrl.mapVersion || (_coverT > 0.5 && _covered)) return;
    try {
      _renderWorld(c);
    } catch (e, st) {
      if (!_reported) {
        _reported = true;
        debugPrint('WORLD: ошибка рисования: $e\n$st');
      }
    }
  }

  void _renderWorld(Canvas c) {
    final view = _view;
    c.drawImage(_groundImage!, Offset.zero, atlas.px);
    _drawWaterShimmer(c, view);
    _drawRoomLight(c, view);

    // предметы на земле (травы)
    for (final o in _objs) {
      if (o.def.kind == ObjKind.herb && ctrl.objectAvailable(o.def)) {
        final x = o.tx * tileSize + 8.0, y = o.ty * tileSize + 14.0;
        final bob = math.sin(_anim * 3 + x) * 0.8;
        c.drawCircle(Offset(x, y - 2), 6, Paint()..color = const Color(0x33FFF6A0));
        atlas.draw(c, 'icon:herb', Rect.fromLTWH(x - 8, y - 15 + bob, 16, 16));
      }
    }

    _drawLabFloor(c, view);
    if (ctrl.mode == Mode.explore) _drawWalkMark(c);

    // всё, что стоит, — по глубине
    final draws = <(double, void Function())>[];
    final cull = view.inflate(8);
    final dimChest = Paint()
      ..filterQuality = FilterQuality.none
      ..colorFilter = const ColorFilter.mode(Color(0x77000000), BlendMode.srcATop);
    final objectSheet = atlas.objectsFor(_season);
    var stand = 0; // сколько предметов в кадре
    for (final o in _things) {
      if (!cull.overlaps(o.dst) || _hiddenTiles.contains(o.key)) continue;
      if (o.chest && _openChests.contains(o.key)) {
        draws.add((o.depth, () => c.drawImageRect(objectSheet, o.src, o.dst, dimChest)));
        continue;
      }
      final i = stand * 4;
      _rst[i] = 1;
      _rst[i + 1] = 0;
      _rst[i + 2] = o.dst.left;
      _rst[i + 3] = o.dst.top;
      _rects[i] = o.src.left;
      _rects[i + 1] = o.src.top;
      _rects[i + 2] = o.src.right;
      _rects[i + 3] = o.src.bottom;
      _depths[stand++] = o.depth;
    }
    final s = ctrl.state;
    // за ночь могло смениться время года — перерисовать землю
    if (_season != ctrl.sceneSeason && !_loading) _reloadMap();
    final step = _moving ? (_anim * (_running ? 11 : 8)).floor() % 4 : 0;
    final heroSprite = s.characters['hero']?.sprite ?? 'hero';
    draws.add((s.y, () => _drawChar(c, heroSprite, s.x, s.y + _talkBob(heroSprite), s.facing, step)));
    final followers = s.party.where((id) => id != 'hero').toList();
    final fanK = Curves.easeInOut.transform(_fanT);
    for (var i = 0; i < followers.length; i++) {
      final idx = _trail.length - 1 - (i + 1) * 8;
      final pos = idx >= 0 ? _trail[idx] : Offset(s.x - (i + 1) * 3, s.y - 1);
      final next = idx + 1 < _trail.length && idx >= 0 ? _trail[idx + 1] : pos;
      final dir = _faceTowards(pos.dx, pos.dy, next.dx, next.dy);
      final sprite = s.characters[followers[i]]?.sprite ?? 'rudeus';
      final spot = _fan[followers[i]];
      if (fanK > 0 && spot != null) {
        final at = Offset.lerp(pos, spot, fanK)!;
        final walking = _fanT < 1 && (spot - pos).distance > 4;
        final look = walking ? _faceTowards(pos.dx, pos.dy, spot.dx, spot.dy) : _faceTowards(at.dx, at.dy, _fanLook.dx, _fanLook.dy);
        draws.add((at.dy - 0.1, () => _drawChar(c, sprite, at.dx, at.dy + _talkBob(sprite), look, walking ? (_anim * (_running ? 11 : 8)).floor() % 4 : 0)));
        continue;
      }
      draws.add((pos.dy - 0.1, () => _drawChar(c, sprite, pos.dx, pos.dy, idx >= 0 ? dir : s.facing, step)));
    }
    final pet = s.pet;
    if (pet != null) {
      final idx = _trail.length - 1 - (followers.length + 1) * 8 - 2;
      final pos = idx >= 0 ? _trail[idx] : Offset(s.x - (followers.length + 1) * 3 - 4, s.y + 1);
      final next = idx + 1 < _trail.length && idx >= 0 ? _trail[idx + 1] : pos;
      final dir = idx >= 0 ? _faceTowards(pos.dx, pos.dy, next.dx, next.dy) : s.facing;
      final petSprite = petById[pet]?.sprite ?? 'mob:$pet';
      draws.add((pos.dy - 0.2, () => _drawMob(c, petSprite, pos.dx, pos.dy, dir, _moving)));
    }
    for (final n in _npcs) {
      if (!cull.contains(Offset(n.x, n.y))) continue;
      final st = n.moving ? (_anim * 6).floor() % 4 : 0;
      draws.add((n.y, () {
        if (n.def.sprite.startsWith('mob:')) {
          _drawMob(c, n.def.sprite, n.x, n.y, n.facing, n.moving);
        } else {
          final hit = n.worker && n.work < 0.22;
          _drawChar(c, n.def.sprite, n.x, n.y + _talkBob(n.def.sprite), n.facing, st, frame: hit ? 16 + dirIndex(n.facing) : null);
          if (n.worker && n.work < 0.12) _drawSparks(c, n);
        }
        if (ctrl.npcMarked(n.def)) {
          _drawMark(c, n.x, n.y - 20);
        } else if (n.emote != null) {
          _drawEmote(c, n.emote, n.x, n.y, n.emoteT);
        }
      }));
    }
    for (final m in _mobList) {
      if (!cull.inflate(24).contains(Offset(m.x, m.y))) continue;
      final elite = ctrl.isElite(m.def);
      draws.add((
        m.y,
        () {
          if (elite) {
            // элитный монстр: золотое сияние под ногами
            final pulse = 0.6 + 0.4 * math.sin(_anim * 4);
            final at = Offset(m.x, m.y + 4);
            c.drawCircle(at, 14,
                Paint()..shader = ui.Gradient.radial(at, 14, [Color.fromRGBO(255, 210, 90, 0.55 * pulse), const Color(0x00FFD25A)]));
          }
          _drawMob(c, m.def.sprite, m.x, m.y, m.facing, true);
          if (elite) {
            c.drawCircle(Offset(m.x, m.y - 14), 2.2, Paint()..color = const Color(0xFFFFE080));
          }
        }
      ));
    }
    for (final cr in _critters) {
      if (!cull.contains(Offset(cr.x, cr.y))) continue;
      draws.add((cr.y, () {
        _drawMob(c, cr.sprite, cr.x, cr.y, cr.facing, cr.moving);
        if (cr.loveT > 0) _drawEmote(c, 'love', cr.x, cr.y + 4, cr.loveT);
      }));
    }
    for (final o in _yolkas) {
      final src = atlas.bossSrc('yolka', 0)!;
      final x = o.tx * tileSize + 8.0, y = o.ty * tileSize + 15.0;
      final dst = Rect.fromLTWH((x - src.width / 2).roundToDouble(), (y - src.height + 2).roundToDouble(), src.width, src.height);
      if (!cull.overlaps(dst)) continue;
      draws.add((y, () {
        c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 30, height: 8), _shadow);
        atlas.draw(c, 'boss:yolka', dst, frame: (_anim * 2).floor(), paint: atlas.px);
      }));
    }
    for (final a in _crowd?.walkers ?? const <Walker>[]) {
      if (a.alpha <= 0 || !cull.contains(Offset(a.x, a.y))) continue;
      final st = a.moving ? (_anim * (a.kid ? 10 : 6)).floor() % 4 : 0;
      draws.add((a.y, () {
        _drawChar(c, a.sprite, a.x, a.y - (a.chat != null ? (math.sin(_anim * 7 + a.off).abs() * 1.2).roundToDouble() : 0), a.facing, st, alpha: a.alpha);
        if (a.watch) {
          // фонарь в руке
          final hx = a.x + (a.facing == 'left' ? -6 : 6), hy = a.y - 5;
          c.drawRect(Rect.fromLTWH(hx - 1.5, hy - 3, 3, 4), Paint()..color = Color.fromRGBO(255, 214, 120, a.alpha));
          c.drawRect(Rect.fromLTWH(hx - 1.5, hy - 4, 3, 1), Paint()..color = Color.fromRGBO(70, 52, 40, a.alpha));
        }
      }));
    }
    draws.sort((a, b) => a.$1.compareTo(b.$1));
    // предметы между двумя фигурами уходят одной командой
    var from = 0;
    void flush(int to) {
      if (to <= from) return;
      c.drawRawAtlas(objectSheet, Float32List.sublistView(_rst, from * 4, to * 4), Float32List.sublistView(_rects, from * 4, to * 4), null, null, null, atlas.px);
      from = to;
    }

    for (final d in draws) {
      var to = from;
      while (to < stand && _depths[to] <= d.$1) {
        to++;
      }
      flush(to);
      d.$2();
    }
    flush(stand);

    _drawSecrets(c);
    _drawCloudShadows(c, view);
    _drawSunShafts(c, view);
    _drawParticles(c, view);
    _drawSeason(c, view);
    _drawLighting(c, view);
    _drawAurora(c, view);
    _drawFinds(c, view);
    _drawLabels(c, view);
    _drawBark(c, view);
    _drawGoal(c, view);
    _drawBanner(c, view);
    if (_fade > 0) c.drawRect(view.inflate(2), Paint()..color = Color.fromRGBO(0, 0, 0, _fade.clamp(0.0, 1.0)));
  }

  /// Блёстки на земле и крестик клада.
  void _drawFinds(Canvas c, Rect view) {
    if (ctrl.cinematic) return;
    const t = 16.0;
    if (ctrl.treasureSpot case final p?) {
      final o = Offset(p[0] * t + 8, p[1] * t + 9);
      if (view.inflate(16).contains(o)) {
        for (final (w, col) in const [(4.6, Color(0xFF3A1410)), (2.6, Color(0xFFD8362C))]) {
          final pen = Paint()
            ..color = col
            ..strokeWidth = w
            ..strokeCap = StrokeCap.square;
          c.drawLine(o + const Offset(-4.5, -4), o + const Offset(4.5, 4), pen);
          c.drawLine(o + const Offset(4.5, -4), o + const Offset(-4.5, 4), pen);
        }
      }
    }
    for (final (i, p) in ctrl.finds.indexed) {
      if (p == null) continue;
      final o = Offset(p[0] * t + 8, p[1] * t + 9);
      if (!view.inflate(16).contains(o)) continue;
      // две звёздочки вспыхивают по очереди
      for (var k = 0; k < 3; k++) {
        final ph = (_anim * 0.75 + i * 0.37 + k * 0.33) % 1;
        final a = math.sin(ph * math.pi);
        final q = o + Offset(const [0.0, -4.0, 4.5][k], const [-1.0, 3.0, 2.0][k]);
        final r = (k == 0 ? 4.6 : 2.8) * a;
        final star = Path()
          ..moveTo(q.dx, q.dy - r)
          ..quadraticBezierTo(q.dx, q.dy, q.dx + r, q.dy)
          ..quadraticBezierTo(q.dx, q.dy, q.dx, q.dy + r)
          ..quadraticBezierTo(q.dx, q.dy, q.dx - r, q.dy)
          ..quadraticBezierTo(q.dx, q.dy, q.dx, q.dy - r);
        // тёмный контур — чтобы блестело и на снегу, и на песке
        c.drawPath(
            star,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.5
              ..color = Color.fromRGBO(150, 88, 10, a * 0.85));
        c.drawPath(star, Paint()..color = Color.fromRGBO(255, 236, 140, a));
        if (k == 0) c.drawCircle(q, r * 0.9, Paint()..color = Color.fromRGBO(255, 224, 120, 0.22 * a));
      }
    }
  }

  /// Стрелка к цели: над целью — золотой ромб, а если она далеко — стрелка у ног героя и у края экрана.
  void _drawGoal(Canvas c, Rect view) {
    if (ctrl.mode != Mode.explore || ctrl.cinematic) return;
    final g = ctrl.goalView;
    final at = g?.at;
    if (g == null || at == null) return;
    final s = ctrl.state;
    final me = Offset(s.x, s.y - 7);
    final d = at - me;
    const gold = Color(0xFFFFD24A);
    final visible = view.deflate(10).contains(at);
    if (visible) {
      final bob = math.sin(_anim * 4) * 2;
      final p = at + Offset(0, (g.here ? -26 : -14) + bob);
      final path = Path()
        ..moveTo(p.dx, p.dy + 6)
        ..lineTo(p.dx + 4.5, p.dy)
        ..lineTo(p.dx, p.dy - 6)
        ..lineTo(p.dx - 4.5, p.dy)
        ..close();
      c.drawPath(path.shift(const Offset(0, 1)), Paint()..color = const Color(0x88201000));
      c.drawPath(path, Paint()..color = gold);
      c.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.8
            ..color = const Color(0xFF6A4A10));
      final k = (_anim * 0.9) % 1;
      c.drawOval(
          Rect.fromCenter(center: at + const Offset(0, 4), width: 10 + k * 16, height: 4 + k * 6),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1
            ..color = gold.withValues(alpha: 0.8 * (1 - k)));
    }
    if (d.distance < 40) return;
    // стрелка-компас вокруг героя
    final dir = d / d.distance;
    final a = 0.75 + 0.25 * math.sin(_anim * 5);
    void arrow(Offset o, double size) {
      c.save();
      c.translate(o.dx, o.dy);
      c.rotate(dir.direction);
      final p = Path()
        ..moveTo(size, 0)
        ..lineTo(-size * 0.6, size * 0.75)
        ..lineTo(-size * 0.2, 0)
        ..lineTo(-size * 0.6, -size * 0.75)
        ..close();
      c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = const Color(0xAA201000));
      c.drawPath(p, Paint()..color = gold.withValues(alpha: a));
      c.restore();
    }

    arrow(me + dir * (19 + math.sin(_anim * 5) * 1.5), 5);
    if (!visible) {
      // и у края экрана — в сторону цели
      final r = view.deflate(14);
      final tx = dir.dx == 0 ? double.infinity : ((dir.dx > 0 ? r.right : r.left) - me.dx) / dir.dx;
      final ty = dir.dy == 0 ? double.infinity : ((dir.dy > 0 ? r.bottom : r.top) - me.dy) / dir.dy;
      final t = math.min(tx, ty);
      if (t.isFinite && t > 40) arrow(me + dir * t, 7);
    }
  }

  /// Тайники: искорки, когда герой рядом (с «Чутьём на клады» — издалека).
  void _drawSecrets(Canvas c) {
    final s = ctrl.state;
    final radius = (s.hero.hasPerk('treasure_sense') ? 7 : 2.5) * tileSize;
    for (final o in _objs) {
      if (!o.def.secret || ctrl.chestOpened(o.def)) continue;
      final at = Offset(o.tx * tileSize + tileSize / 2, o.ty * tileSize + tileSize / 2);
      final d = (at - Offset(s.x, s.y)).distance;
      if (d > radius) continue;
      final k = (1 - d / radius).clamp(0.2, 1.0);
      for (var i = 0; i < 3; i++) {
        final ph = _anim * 2.2 + i * 2.1;
        final p = at + Offset(math.cos(ph) * 6, math.sin(ph * 1.3) * 5 - 4);
        final a = (0.5 + 0.5 * math.sin(ph * 2)) * k;
        c.drawCircle(p, 1.6, Paint()..color = Color.fromRGBO(255, 240, 150, a));
      }
    }
  }

  /// В домах: мягкая тень у подножия стен — комнаты кажутся объёмнее.
  /// Свет из окон: днём — тёплые пятна на полу, ночью — бледные лунные. Лампы на стенах чуть мерцают.
  void _drawRoomLight(Canvas c, Rect view) {
    if (!_indoor) return;
    final t = ctrl.timeOfDay;
    final day = t >= 6 && t < 20;
    final wet = ctrl.weatherHere() != 'clear';
    // утром солнце светит вправо, вечером — влево
    final lean = day ? ((13 - t) * 2.2).clamp(-13.0, 13.0) : 5.0;
    final k = day ? (1 - ((t - 13).abs() / 8)).clamp(0.25, 1.0) * (wet ? 0.35 : 1) : 0.5;
    final col = !day
        ? const Color(0xFF8FB4FF)
        : (t < 8.5 ? const Color(0xFFFFE2A0) : t > 17 ? const Color(0xFFFFB46A) : const Color(0xFFFFF4CC));
    for (final o in _data.objects) {
      final x = o.x.toDouble(), y = o.y.toDouble();
      if (!view.inflate(40).contains(Offset(x, y))) continue;
      if (o.name == 'window' || o.name == 'window_tall') {
        final len = o.name == 'window_tall' ? 44.0 : 32.0;
        final top = y + 1;
        final path = Path()
          ..moveTo(x - 6, top)
          ..lineTo(x + 6, top)
          ..lineTo(x + 9 + lean, top + len)
          ..lineTo(x - 9 + lean, top + len)
          ..close();
        c.drawPath(
          path,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.linear(Offset(x, top), Offset(x + lean, top + len), [col.withValues(alpha: 0.26 * k), col.withValues(alpha: 0.02 * k)]),
        );
        // переплёт рамы — тень посередине пятна
        c.drawLine(Offset(x, top), Offset(x + lean, top + len), Paint()
          ..strokeWidth = 1.4
          ..color = const Color(0xFF2A1A20).withValues(alpha: 0.10 * k));
      } else if (o.name == 'wall_lamp') {
        final f = 0.85 + 0.15 * math.sin(_anim * 8 + x);
        final at = Offset(x, y - 9);
        c.drawCircle(at, 17, Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.radial(at, 17, [Color.fromRGBO(255, 180, 90, 0.24 * f), const Color(0x00000000)]));
      }
    }
  }

  void _drawWallShade(Canvas c, Rect view) {
    if (!_indoor) return;
    final x0 = math.max(0, (view.left / tileSize).floor()), x1 = math.min(_data.w - 1, (view.right / tileSize).ceil());
    final y0 = math.max(1, (view.top / tileSize).floor()), y1 = math.min(_data.h - 1, (view.bottom / tileSize).ceil());
    final p = Paint();
    for (var y = y0; y <= y1; y++) {
      final row = _data.rows[y], up = _data.rows[y - 1];
      for (var x = x0; x <= x1; x++) {
        if (row[x] == '#' || up[x] != '#') continue;
        final top = y * tileSize.toDouble();
        p.shader = ui.Gradient.linear(Offset(0, top), Offset(0, top + 7), const [Color(0x33000000), Color(0x00000000)]);
        c.drawRect(Rect.fromLTWH(x * tileSize.toDouble(), top, tileSize.toDouble(), 7), p);
      }
    }
  }

  /// Днём по улицам медленно плывут тени облаков.
  void _drawCloudShadows(Canvas c, Rect view) {
    if (_indoor || _dark || !ctrl.settings.weather || ctrl.isNight) return;
    if (_weather != _Weather.clear && _weather != _Weather.petals) return;
    final mw = _data.w * tileSize + 360.0, mh = _data.h * tileSize.toDouble();
    for (var i = 0; i < 5; i++) {
      final x = (i * 317.0 + _anim * (6 + i)) % mw - 180;
      final y = (i * 191.0 + _data.id.length * 37) % math.max(1.0, mh);
      final r = 70.0 + (i * 23) % 50;
      final at = Offset(x, y);
      if (!view.inflate(r * 1.6).contains(at)) continue;
      c.save();
      c.translate(at.dx, at.dy);
      c.scale(1.6, 1);
      c.drawCircle(Offset.zero, r,
          Paint()..shader = ui.Gradient.radial(Offset.zero, r, const [Color(0x1C0A1830), Color(0x000A1830)]));
      c.restore();
    }
  }

  /// Утром и на закате в лесах — косые тёплые лучи сквозь кроны.
  void _drawSunShafts(Canvas c, Rect view) {
    if (_indoor || _dark || !ctrl.settings.weather || _weather != _Weather.clear) return;
    final t = ctrl.timeOfDay;
    final morning = t >= 6 && t < 9.5, evening = t >= 16.5 && t < 19;
    if (!morning && !evening) return;
    final forest = _data.rows.take(6).join().contains('Y') || _data.id.contains('forest') || _data.id.contains('woods');
    if (!forest) return;
    final k = morning ? (1 - ((t - 7.5).abs() / 1.6)).clamp(0.0, 1.0) : (1 - ((t - 17.8).abs() / 1.3)).clamp(0.0, 1.0);
    if (k <= 0) return;
    final color = morning ? const Color(0xFFFFF2C0) : const Color(0xFFFFC27A);
    final slope = morning ? 0.55 : -0.55;
    for (var i = 0; i < 4; i++) {
      final w = 18.0 + (i * 13) % 22;
      final x = view.left + view.width * (0.15 + i * 0.24) + math.sin(_anim * 0.3 + i) * 6;
      final a = (0.07 + 0.03 * math.sin(_anim * 0.8 + i * 1.7)) * k;
      final path = Path()
        ..moveTo(x, view.top)
        ..lineTo(x + w, view.top)
        ..lineTo(x + w + view.height * slope, view.bottom)
        ..lineTo(x + view.height * slope, view.bottom)
        ..close();
      c.drawPath(
          path,
          Paint()
            ..blendMode = BlendMode.plus
            ..shader = ui.Gradient.linear(Offset(x, view.top), Offset(x + view.height * slope, view.bottom),
                [color.withValues(alpha: a), color.withValues(alpha: 0)]));
    }
  }

  /// Северное сияние — ясной ночью на севере.
  void _drawAurora(Canvas c, Rect view) {
    if (!_north || !ctrl.isNight || _weather != _Weather.clear || !ctrl.settings.weather) return;
    const colors = [Color(0x5530FFA0), Color(0x4440C0FF), Color(0x44B060FF)];
    for (var band = 0; band < 3; band++) {
      final path = Path();
      final baseY = view.top + view.height * (0.12 + band * 0.07);
      path.moveTo(view.left, baseY);
      for (var x = 0.0; x <= view.width + 8; x += 8) {
        final y = baseY + math.sin(x / 38 + _anim * 0.6 + band * 1.7) * 10 + math.sin(x / 17 - _anim * 0.9) * 4;
        path.lineTo(view.left + x, y);
      }
      path.lineTo(view.right + 8, baseY + 46);
      for (var x = view.width + 8; x >= 0; x -= 8) {
        final y = baseY + 46 + math.sin(x / 41 + _anim * 0.5 + band) * 8;
        path.lineTo(view.left + x, y);
      }
      path.close();
      c.drawPath(
        path,
        Paint()
          ..blendMode = BlendMode.plus
          ..shader = ui.Gradient.linear(Offset(view.left, baseY), Offset(view.left, baseY + 50),
              [colors[band], const Color(0x00000000)]),
      );
    }
  }

  static final Paint _objShadow = Paint()..color = const Color(0x2E000000);
  static const _shadowed = ['tree', 'pine', 'house', 'hall', 'inn', 'shop', 'statue', 'fountain', 'boulder', 'forge',
      'stall', 'cart', 'well', 'lamp_post', 'bigshelf'];

  /// Мягкие тени у подножия деревьев, домов и статуй.
  void _drawShadows(Canvas c, Rect view) {
    final cull = view.inflate(24);
    for (final o in _data.objects) {
      if (!_shadowed.any(o.name.contains)) continue;
      final src = atlas.objectSrc(o.name);
      if (src == null) continue;
      final at = Offset(o.x.toDouble(), o.y - 2.0);
      if (!cull.contains(at)) continue;
      final w = src.width * (o.name.contains('lamp') ? 0.5 : 0.85);
      c.drawOval(Rect.fromCenter(center: at + const Offset(2, 0), width: w, height: math.min(10.0, 4 + w / 8)), _objShadow);
    }
  }

  /// Блики на воде: короткие светлые штрихи, которые медленно бегут.
  void _drawWaterShimmer(Canvas c, Rect view) {
    if (!ctrl.settings.weather) return;
    final x0 = math.max(0, (view.left / tileSize).floor()), x1 = math.min(_data.w - 1, (view.right / tileSize).ceil());
    final y0 = math.max(0, (view.top / tileSize).floor()), y1 = math.min(_data.h - 1, (view.bottom / tileSize).ceil());
    final phase = (_anim * 1.5).floor();
    final p = Paint();
    for (var y = y0; y <= y1; y++) {
      final row = _data.rows[y];
      for (var x = x0; x <= x1; x++) {
        if (row[x] != '~') continue;
        final h = (x * 73 + y * 151 + phase * 37) % 11;
        if (h > 1) continue;
        final k = (_anim * 1.5) % 1;
        final a = (math.sin(k * math.pi) * 0.55).clamp(0.0, 1.0);
        p.color = Color.fromRGBO(230, 246, 255, a);
        final ox = 3 + (x * 5 + y * 3) % 8 + k * 3;
        final oy = 4 + (x * 7 + y) % 9;
        c.drawRect(Rect.fromLTWH(x * tileSize + ox, (y * tileSize + oy).toDouble(), h == 0 ? 4.0 : 3.0, 1), p);
      }
    }
  }

  /// Пузырь с эмоцией над головой: всплывает и чуть покачивается.
  void _drawEmote(Canvas c, String? emote, double x, double y, double left) {
    final img = _emotes[emote];
    if (img == null) return;
    final life = 1.8 - left;
    final pop = (life / 0.18).clamp(0.0, 1.0);
    final fade = math.min(1.0, left / 0.3);
    final bob = math.sin(life * 6) * 1.2;
    final w = img.width * pop, h = img.height * pop;
    c.drawImageRect(img, Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
        Rect.fromLTWH((x - w / 2).roundToDouble(), (y - 22 - h + bob).roundToDouble(), w, h),
        Paint()
          ..filterQuality = FilterQuality.none
          ..color = Color.fromRGBO(255, 255, 255, fade));
  }

  /// Искры от молота кузнеца.
  void _drawSparks(Canvas c, _Npc n) {
    final side = n.facing == 'left' ? -1.0 : 1.0;
    final p = Paint()..color = const Color(0xFFFFD27A);
    for (var i = 0; i < 4; i++) {
      final a = i * 1.3 + n.work * 30;
      c.drawRect(Rect.fromLTWH(n.x + side * (7 + math.cos(a) * 4), n.y - 8 - math.sin(a).abs() * 5, 1, 1), p);
    }
  }

  void _drawChar(Canvas c, String sprite, double x, double y, String facing, int step, {int? frame, double alpha = 1}) {
    final name = sprite.startsWith('char:') ? sprite.substring(5) : sprite;
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 11, height: 4), _shadow);
    frame ??= dirIndex(facing) * 4 + step;
    c.drawImageRect(
      atlas.chars,
      atlas.charSrc(name, frame),
      Rect.fromLTWH((x - 8).roundToDouble(), (y - 16).roundToDouble(), 16, 16),
      alpha >= 1
          ? atlas.px
          : (Paint()
            ..filterQuality = FilterQuality.none
            ..color = Color.fromRGBO(255, 255, 255, alpha)),
    );
  }

  void _drawMob(Canvas c, String sprite, double x, double y, String facing, bool animate) {
    if (sprite.startsWith('char:')) {
      _drawChar(c, sprite, x, y, facing, animate ? (_anim * 6).floor() % 4 : 0);
      return;
    }
    if (sprite.startsWith('boss:')) {
      final name = sprite.substring(5);
      final src = atlas.bossSrc(name, (_anim * 6).floor());
      if (src == null) return;
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: src.width * 0.7, height: 6), _shadow);
      final flip = facing == 'left' && !name.startsWith('boss_'); // нарисованные звери смотрят вправо
      atlas.draw(c, sprite, Rect.fromLTWH((x - src.width / 2).roundToDouble(), (y - src.height + 2).roundToDouble(), src.width, src.height),
          frame: (_anim * 6).floor(), flip: flip, paint: atlas.px);
      return;
    }
    final name = sprite.replaceFirst('mob:', '');
    final f = animate ? (_anim * 6).floor() % 4 : 0;
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 12, height: 4), _shadow);
    c.drawImageRect(atlas.mobs, atlas.mobSrc(name, dirIndex(facing) * 4 + f),
        Rect.fromLTWH((x - 16).roundToDouble(), (y - 30).roundToDouble(), 32, 32), atlas.px);
  }

  void _drawParticles(Canvas c, Rect view) {
    // дождь, снег и пыль — одной командой на весь слой, а не по капле
    final drops = <double>[];
    final flakes = [<double>[], <double>[], <double>[]], motes = [<double>[], <double>[], <double>[]];
    for (final p in _particles) {
      final k = (p.life / p.max).clamp(0.0, 1.0);
      switch (p.kind) {
        case 0:
          drops.addAll([p.x, p.y, p.x - 1.2, p.y + 6]);
        case 2:
          flakes[(math.min(1.0, k * 3) * 2.99).floor()].addAll([p.x, p.y]);
        case 3:
          motes[(math.sin(k * math.pi).clamp(0.0, 1.0) * 2.99).floor()].addAll([p.x, p.y]);
      }
    }
    if (drops.isNotEmpty) {
      c.drawRawPoints(ui.PointMode.lines, Float32List.fromList(drops), Paint()
        ..color = const Color(0x99B4D0F0)
        ..strokeWidth = 1);
    }
    for (var i = 0; i < 3; i++) {
      if (flakes[i].isNotEmpty) {
        c.drawRawPoints(ui.PointMode.points, Float32List.fromList(flakes[i]), Paint()
          ..color = Color.fromRGBO(255, 255, 255, 0.28 * (i + 1))
          ..strokeCap = StrokeCap.square
          ..strokeWidth = 1.9);
      }
      if (motes[i].isNotEmpty) {
        c.drawRawPoints(ui.PointMode.points, Float32List.fromList(motes[i]), Paint()
          ..color = Color.fromRGBO(255, 230, 180, 0.17 * (i + 1))
          ..strokeCap = StrokeCap.square
          ..strokeWidth = 1.4);
      }
    }
    for (final p in _particles) {
      final k = (p.life / p.max).clamp(0.0, 1.0);
      switch (p.kind) {
        case 1:
          final src = atlas.fxSrc('leaf', (p.phase * 6).floor());
          if (src != null) c.drawImageRect(atlas.fx, src, Rect.fromCenter(center: Offset(p.x, p.y), width: src.width, height: src.height), atlas.px);
        case 4:
          final a = (0.5 + 0.5 * math.sin(p.phase * 4)) * math.sin(k * math.pi);
          c.drawCircle(Offset(p.x, p.y), 2.5, Paint()..color = Color.fromRGBO(200, 255, 120, 0.25 * a));
          c.drawCircle(Offset(p.x, p.y), 0.9, Paint()..color = Color.fromRGBO(230, 255, 160, a));
        case 5:
          c.drawCircle(Offset(p.x, p.y), 1.5 + (1 - k) * 2.5, Paint()..color = Color.fromRGBO(220, 210, 190, 0.35 * k));
        case 6:
          c.drawCircle(Offset(p.x, p.y), 1 + (1 - k) * 2,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 0.6
                ..color = Color.fromRGBO(200, 220, 255, 0.6 * k));
        case 7:
          final r = Rect.fromCenter(center: Offset(p.x, p.y), width: 2.4, height: 1.6);
          c.save();
          c.translate(p.x, p.y);
          c.rotate(p.phase * 3);
          c.translate(-p.x, -p.y);
          c.drawOval(r, Paint()..color = Color.fromRGBO(255, 190, 215, 0.9 * math.min(1, k * 4)));
          c.restore();
        case 8:
          c.drawCircle(Offset(p.x, p.y), 34, Paint()..color = Color.fromRGBO(220, 225, 235, 0.07 * math.sin(k * math.pi)));
      }
    }
  }

  double _flashT = 0;
  double _thunderIn = 4;

  /// Оттенок времени года поверх мира (снаружи) и вспышка молнии.
  void _drawSeason(Canvas c, Rect view) {
    if (_indoor || _dark || !ctrl.settings.weather) return;
    final tint = switch (_season) {
      0 => const Color(0x0CFF9AC8),
      1 => const Color(0x0AFFD070),
      2 => const Color(0x12FF8A30),
      _ => const Color(0x0CA0C8FF),
    };
    if (GameController.seasonalMaps.contains(_data.id)) c.drawRect(view, Paint()..color = tint);
    if (_weather == _Weather.storm) c.drawRect(view, Paint()..color = const Color(0x22101830));
    if (_flashT > 0) c.drawRect(view, Paint()..color = Color.fromRGBO(235, 240, 255, 0.45 * _flashT));
  }

  void _drawBanner(Canvas c, Rect view) {
    if (_banner <= 0 || _bannerText.isEmpty || ctrl.mode != Mode.explore) return;
    final a = (_banner > 2.2 ? (2.6 - _banner) / 0.4 : math.min(1.0, _banner / 0.6)).clamp(0.0, 1.0);
    final tp = TextPainter(
      text: TextSpan(
        text: _bannerText,
        style: TextStyle(
          fontFamily: 'Twin Pixel',
          fontSize: 21 / _z,
          color: Color.fromRGBO(240, 226, 190, a),
          fontWeight: FontWeight.bold,
          letterSpacing: 1 / _z,
          shadows: [Shadow(color: Color.fromRGBO(0, 0, 0, a), blurRadius: 3 / _z, offset: Offset(0, 1 / _z))],
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    // ниже героя: сверху — цель и сообщения
    final top = view.top + view.height * 0.64;
    final r = Rect.fromCenter(center: Offset(view.center.dx, top + tp.height / 2), width: tp.width + 40 / _z, height: tp.height + 10 / _z);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(4 / _z)), Paint()..color = Color.fromRGBO(14, 18, 32, 0.7 * a));
    final line = Paint()
      ..color = Color.fromRGBO(216, 178, 90, a)
      ..strokeWidth = 1 / _z;
    c.drawLine(Offset(r.left + 6 / _z, r.bottom), Offset(r.right - 6 / _z, r.bottom), line);
    tp.paint(c, Offset(view.center.dx - tp.width / 2, top));
  }

  void _drawMark(Canvas c, double x, double y) {
    final bob = math.sin(_anim * 5) * 1.2;
    final r = Rect.fromCenter(center: Offset(x, y + bob), width: 7, height: 9);
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = const Color(0xFFF2C94C));
    final ink = Paint()..color = const Color(0xFF2A1E08);
    c.drawRect(Rect.fromLTWH(x - 0.75, y + bob - 3, 1.5, 4), ink);
    c.drawRect(Rect.fromLTWH(x - 0.75, y + bob + 2, 1.5, 1.5), ink);
  }
}

class _WorldRenderer extends Component {
  _WorldRenderer(this.owner);
  final TwinGame owner;

  @override
  void render(Canvas canvas) => owner.renderWorld(canvas);
}
