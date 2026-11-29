/// Мир на Flame: карта, герой, спутники, NPC, монстры, двери.
/// Вся логика (что делать при разговоре, бое, переходе) — в GameController.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../content/world.dart';
import '../core/world.dart';
import '../services/game_controller.dart';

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
}

class _Mob {
  _Mob(this.def, this.x, this.y) : hx = x, hy = y, tx = x, ty = y;
  final SpawnDef def;
  double x, y;
  final double hx, hy;
  double tx, ty;
  double wait = 0.5;
  bool right = false;
  late final math.Random rnd = math.Random(def.id.hashCode);
}

class _Obj {
  _Obj(this.def, this.tx, this.ty);
  final ObjDef def;
  final int tx, ty;
}

class TwinGame extends FlameGame {
  TwinGame(this.ctrl);

  final GameController ctrl;

  late ui.Image _tiles;
  late ui.Image _chars;
  late ui.Image _mobs;
  late ui.Image _decor;
  ui.Image? _mapImage;
  int _loadedMap = -1;
  int _loadedWorld = -1;
  bool _loading = false;
  double zoom = 2;

  final List<_Npc> _npcs = [];
  final List<_Mob> _mobList = [];
  final List<_Obj> _objs = [];
  final Map<String, WarpDef> _warpTiles = {};
  final Map<String, TriggerDef> _triggerTiles = {};
  final List<Offset> _trail = [];

  double _anim = 0;
  bool _moving = false;
  int _lastTx = -999, _lastTy = -999;

  final Paint _px = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;
  final Paint _shadow = Paint()..color = const Color(0x55000000);

  @override
  Color backgroundColor() => const Color(0xFF0B0A10);

  @override
  Future<void> onLoad() async {
    _tiles = await images.load('tiles.png');
    _chars = await images.load('chars.png');
    _mobs = await images.load('mobs.png');
    _decor = await images.load('decor.png');
    camera.viewfinder.anchor = Anchor.center;
    world.add(_WorldRenderer(this));
    await _reloadMap();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    if (size.y > 0) zoom = math.max(2.0, (size.y / (11 * tileSize)).floorToDouble());
  }

  MapData get _data => ctrl.mapData;

  // ------------------------------------------------------------------ загрузка карты

  Future<void> _reloadMap() async {
    if (!ctrl.inGame) return;
    _loading = true;
    final version = ctrl.mapVersion;
    final data = _data;
    final m = ctrl.assets.manifest;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    for (var y = 0; y < data.h; y++) {
      for (var x = 0; x < data.w; x++) {
        final t = m.tiles[data.tileAt(x, y)];
        if (t == null) continue;
        final sx = (t.index % m.tilesPerRow) * tileSize.toDouble();
        final sy = (t.index ~/ m.tilesPerRow) * tileSize.toDouble();
        c.drawImageRect(
          _tiles,
          Rect.fromLTWH(sx, sy, tileSize.toDouble(), tileSize.toDouble()),
          Rect.fromLTWH(x * tileSize.toDouble(), y * tileSize.toDouble(), tileSize.toDouble(), tileSize.toDouble()),
          _px,
        );
      }
    }
    for (final d in data.decor) {
      final r = m.decor[d.kind];
      if (r == null) continue;
      c.drawImageRect(
        _decor,
        Rect.fromLTWH(r[0].toDouble(), r[1].toDouble(), r[2].toDouble(), r[3].toDouble()),
        Rect.fromLTWH(d.x * tileSize.toDouble(), d.y * tileSize.toDouble(), r[2].toDouble(), r[3].toDouble()),
        _px,
      );
    }
    final pic = rec.endRecording();
    final img = await pic.toImage(data.w * tileSize, data.h * tileSize);
    if (version != ctrl.mapVersion) {
      _loading = false;
      return;
    }
    _mapImage = img;
    _indexMap();
    _npcs.clear();
    _mobList.clear();
    _trail.clear();
    _rebuildActors();
    _loadedMap = version;
    _lastTx = (ctrl.state.x / tileSize).floor();
    _lastTy = ((ctrl.state.y - 3) / tileSize).floor();
    _loading = false;
  }

  void _indexMap() {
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
    for (final t in def.triggers) {
      mark(_triggerTiles, t.area, t);
    }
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
    _loadedWorld = ctrl.worldVersion;
  }

  // ------------------------------------------------------------------ кадр

  @override
  void update(double dt) {
    super.update(dt);
    if (!ctrl.inGame) return;
    if (ctrl.mapVersion != _loadedMap) {
      if (!_loading) _reloadMap();
      return;
    }
    if (ctrl.worldVersion != _loadedWorld) _rebuildActors();
    dt = math.min(dt, 0.05);
    _anim += dt;
    final exploring = ctrl.mode == Mode.explore;
    _movePlayer(exploring ? dt : 0);
    _updateNpcs(dt);
    _updateMobs(dt, exploring);
    if (exploring) {
      _checkTile();
      _interaction();
    } else {
      ctrl.actionRequested = false;
    }
    _updateCamera();
  }

  void _movePlayer(double dt) {
    final s = ctrl.state;
    final j = ctrl.joystick;
    final len = j.distance;
    if (dt == 0 || len < 0.2) {
      _moving = false;
      return;
    }
    final k = len.clamp(0.0, 1.0);
    final dx = j.dx / len * _speed * k * dt;
    final dy = j.dy / len * _speed * k * dt;
    s.facing = dx.abs() > dy.abs() ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
    final ox = s.x, oy = s.y;
    if (!_blocked(s.x + dx, s.y)) s.x += dx;
    if (!_blocked(s.x, s.y + dy)) s.y += dy;
    _moving = (s.x - ox).abs() + (s.y - oy).abs() > 0.01;
    if (_moving) {
      if (_trail.isEmpty || (_trail.last - Offset(s.x, s.y)).distance >= 2) {
        _trail.add(Offset(s.x, s.y));
        if (_trail.length > 80) _trail.removeAt(0);
      }
    }
  }

  bool _solid(double x, double y) {
    final tx = (x / tileSize).floor();
    final ty = (y / tileSize).floor();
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
      if (d < 9 && d < (Offset(n.x, n.y) - me).distance) return true;
    }
    return false;
  }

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
        // отступить назад, на прошлую клетку
        if (px > -999) {
          s.x = px * tileSize + tileSize / 2;
          s.y = py * tileSize + tileSize - 3.0;
        }
        return;
      }
      if (ctrl.mapVersion != _loadedMap) return;
    }
    _lastTx = tx;
    _lastTy = ty;
    final trig = _triggerTiles[key];
    if (trig != null) ctrl.onTrigger(trig);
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
        if ((o.tx == ftx && o.ty == fty) || (o.tx == mtx && o.ty == mty)) {
          obj = o;
          break;
        }
      }
    }
    String? hint;
    if (npc != null) {
      hint = 'Говорить';
    } else if (obj != null) {
      hint = switch (obj.def.kind) {
        ObjKind.chest => ctrl.chestOpened(obj.def) ? 'Пусто' : 'Открыть',
        ObjKind.herb => 'Собрать',
        ObjKind.board => 'Задания',
        ObjKind.sign => 'Читать',
        ObjKind.bed => 'Кровать',
        ObjKind.shelf => 'Книги',
        ObjKind.well => 'Колодец',
        ObjKind.dummy => 'Манекен',
        ObjKind.generic => 'Осмотреть',
      };
    }
    if (ctrl.actionHint.value != hint) ctrl.actionHint.value = hint;
    if (ctrl.actionRequested) {
      ctrl.actionRequested = false;
      if (npc != null) {
        npc.facing = _faceTowards(npc.x, npc.y, s.x, s.y);
        ctrl.interactNpc(npc.def);
      } else if (obj != null) {
        ctrl.interactObject(obj.def);
      }
    }
  }

  String _faceTowards(double fx, double fy, double tx, double ty) {
    final dx = tx - fx, dy = ty - fy;
    return dx.abs() > dy.abs() ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
  }

  void _updateNpcs(double dt) {
    final s = ctrl.state;
    for (final n in _npcs) {
      final near = (Offset(n.x, n.y) - Offset(s.x, s.y)).distance < 26;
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

  void _updateMobs(double dt, bool exploring) {
    final s = ctrl.state;
    final me = Offset(s.x, s.y);
    final grace = DateTime.now().isBefore(ctrl.graceUntil);
    for (final m in _mobList) {
      final toMe = me - Offset(m.x, m.y);
      final dist = toMe.distance;
      if (exploring && !grace && dist < 10) {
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
      if (step.dx.abs() > 0.01) m.right = step.dx > 0;
    }
  }

  void _updateCamera() {
    if (size.x <= 0 || size.y <= 0) return;
    final s = ctrl.state;
    final vw = size.x / zoom, vh = size.y / zoom;
    final mw = _data.w * tileSize.toDouble(), mh = _data.h * tileSize.toDouble();
    final cx = mw <= vw ? mw / 2 : s.x.clamp(vw / 2, mw - vw / 2).toDouble();
    final cy = mh <= vh ? mh / 2 : (s.y - 6).clamp(vh / 2, mh - vh / 2).toDouble();
    camera.viewfinder.zoom = zoom;
    camera.viewfinder.position = Vector2(cx, cy);
  }

  // ------------------------------------------------------------------ рисование

  void renderWorld(Canvas c) {
    if (!ctrl.inGame || _mapImage == null || _loadedMap != ctrl.mapVersion) return;
    c.drawImage(_mapImage!, Offset.zero, _px);
    // предметы на земле
    for (final o in _objs) {
      if (o.def.kind == ObjKind.herb && ctrl.objectAvailable(o.def)) {
        _drawHerb(c, o.tx * tileSize + 8.0, o.ty * tileSize + 10.0);
      } else if (o.def.kind == ObjKind.chest && ctrl.chestOpened(o.def)) {
        c.drawRect(Rect.fromLTWH(o.tx * tileSize + 3.0, o.ty * tileSize + 5.0, 10, 3), Paint()..color = const Color(0xFF1A1008));
      }
    }
    // всё, что стоит, — по глубине
    final draws = <(double, void Function())>[];
    final s = ctrl.state;
    final step = _moving ? [1, 0, 2, 0][(_anim * 8).floor() % 4] : 0;
    draws.add((s.y, () => _drawChar(c, 'hero', s.x, s.y, s.facing, step)));
    final followers = s.party.where((id) => id != 'hero').toList();
    for (var i = 0; i < followers.length; i++) {
      final idx = _trail.length - 1 - (i + 1) * 8;
      final pos = idx >= 0 ? _trail[idx] : Offset(s.x - (i + 1) * 3, s.y - 1);
      final next = idx + 1 < _trail.length && idx >= 0 ? _trail[idx + 1] : pos;
      final dir = _faceTowards(pos.dx, pos.dy, next.dx, next.dy);
      final sprite = s.characters[followers[i]]?.sprite ?? 'rudeus';
      draws.add((pos.dy - 0.1, () => _drawChar(c, sprite, pos.dx, pos.dy, idx >= 0 ? dir : s.facing, step)));
    }
    for (final n in _npcs) {
      final st = n.moving ? [1, 0, 2, 0][(_anim * 6).floor() % 4] : 0;
      draws.add((n.y, () {
        _drawChar(c, n.def.sprite, n.x, n.y, n.facing, st);
        if (ctrl.npcMarked(n.def)) _drawMark(c, n.x, n.y - 19);
      }));
    }
    for (final m in _mobList) {
      draws.add((m.y, () => _drawMob(c, m)));
    }
    draws.sort((a, b) => a.$1.compareTo(b.$1));
    for (final d in draws) {
      d.$2();
    }
  }

  void _drawChar(Canvas c, String sprite, double x, double y, String facing, int step) {
    final row = ctrl.assets.manifest.chars[sprite] ?? 0;
    final dir = switch (facing) { 'left' => 1, 'right' => 2, 'up' => 3, _ => 0 };
    final col = dir * 3 + step;
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: 11, height: 4), _shadow);
    c.drawImageRect(
      _chars,
      Rect.fromLTWH(col * 16.0, row * 16.0, 16, 16),
      Rect.fromLTWH((x - 8).roundToDouble(), (y - 16).roundToDouble(), 16, 16),
      _px,
    );
  }

  void _drawMob(Canvas c, _Mob m) {
    final sp = m.def.sprite;
    if (sp.startsWith('char:')) {
      _drawChar(c, sp.substring(5), m.x, m.y, m.right ? 'right' : 'left', ((_anim * 4).floor() % 2) + 1);
      return;
    }
    final row = ctrl.assets.manifest.mobs[sp.replaceFirst('mob:', '')] ?? 0;
    final frame = (_anim * 3).floor() % 2;
    c.drawOval(Rect.fromCenter(center: Offset(m.x, m.y), width: 12, height: 4), _shadow);
    final src = Rect.fromLTWH(frame * 16.0, row * 16.0, 16, 16);
    if (m.right) {
      c.save();
      c.translate(m.x.roundToDouble(), 0);
      c.scale(-1, 1);
      c.drawImageRect(_mobs, src, Rect.fromLTWH(-8, (m.y - 15).roundToDouble(), 16, 16), _px);
      c.restore();
    } else {
      c.drawImageRect(_mobs, src, Rect.fromLTWH((m.x - 8).roundToDouble(), (m.y - 15).roundToDouble(), 16, 16), _px);
    }
  }

  void _drawHerb(Canvas c, double x, double y) {
    final bob = math.sin(_anim * 3 + x) * 0.6;
    final leaf = Paint()..color = const Color(0xFF7CD65A);
    final dark = Paint()..color = const Color(0xFF2F7A2A);
    c.drawCircle(Offset(x, y + 2), 3.5, Paint()..color = const Color(0x55FFF6A0));
    c.drawRect(Rect.fromLTWH(x - 0.5, y - 3 + bob, 1, 5), dark);
    c.drawOval(Rect.fromLTWH(x - 4, y - 3 + bob, 4, 2.5), leaf);
    c.drawOval(Rect.fromLTWH(x, y - 4 + bob, 4, 2.5), leaf);
    c.drawCircle(Offset(x, y - 4.5 + bob), 1.2, Paint()..color = const Color(0xFFF2E14C));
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
