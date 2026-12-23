/// Ходьба по нажатию: герой сам обходит стены и людей, подходит к тому, на кого нажали, и заговаривает.
/// Дорогу ищет lib/core/pathing.dart, здесь — кого выбрали, шаги и метка на земле.
part of 'twin_game.dart';

/// К чему идём.
sealed class _Aim {
  const _Aim();
}

class _ToGround extends _Aim {
  const _ToGround();
}

class _ToWarp extends _Aim {
  const _ToWarp(this.warp);
  final WarpDef warp;
}

class _ToNpc extends _Aim {
  const _ToNpc(this.npc);
  final _Npc npc;
}

class _ToObj extends _Aim {
  const _ToObj(this.obj);
  final _Obj obj;
}

class _ToWalker extends _Aim {
  const _ToWalker(this.walker);
  final Walker walker;
}

class _ToMob extends _Aim {
  const _ToMob(this.mob);
  final _Mob mob;
}

class _ToCritter extends _Aim {
  const _ToCritter(this.beast);
  final _Critter beast;
}

/// Вещь на карте: дерево, бочка, фонтан…
class _ToThing extends _Aim {
  const _ToThing(this.thing, this.kind);
  final MapObject thing;
  final String kind;
}

/// Текущая прогулка.
class _Walk {
  _Aim? aim;
  List<Offset> steps = const [];
  int at = 0;

  /// Где искали цель, когда строили дорогу: ушла далеко — строим заново.
  Offset aimed = Offset.zero;
  double stuck = 0, age = 0;
  int tries = 0;

  /// Метка на земле: где, сколько ещё светится, «сюда не дойти».
  Offset mark = Offset.zero;
  double markT = 0;
  bool bad = false;

  bool get on => aim != null;

  void stop() {
    aim = null;
    steps = const [];
    at = 0;
    stuck = 0;
    tries = 0;
  }
}

extension _AutoWalk on TwinGame {
  (int, int) get _heroTile => ((ctrl.state.x / tileSize).floor(), ((ctrl.state.y - 3) / tileSize).floor());

  /// Прервать прогулку (джойстик, разговор, бой). [goal] — и поход к цели тоже.
  void _walkStop({bool goal = true}) {
    _walk.stop();
    if (goal && ctrl.autoGoal.value) scheduleMicrotask(() => ctrl.autoGoal.value = false);
  }

  /// Каждый кадр на карте: новые нажатия, поход к цели, обновление дороги за тем, кто движется.
  void _walkUpdate(double dt) {
    _walk.markT = math.max(0, _walk.markT - dt);
    final tap = ctrl.tapWorld;
    ctrl.tapWorld = null;
    final wish = ctrl.walkWish;
    ctrl.walkWish = null;
    if (ctrl.cineWalks.isNotEmpty) return _walkStop();
    if (ctrl.joystick.distance >= 0.2) {
      if (_walk.on || ctrl.autoGoal.value) _walkStop();
      return;
    }
    if (wish != null) {
      _walkStop();
      _walkWish(wish);
    } else if (tap != null) {
      if (ctrl.autoGoal.value) _walkStop();
      final v = _view;
      _walkTap(Offset(v.left + tap.dx / _z, v.top + tap.dy / _z));
    } else if (ctrl.autoGoal.value && !_walk.on) {
      _walkGoal();
    }
    final aim = _walk.aim;
    if (aim == null) return;
    _walk.age += dt;
    // цель ходит — раз в полсекунды проверяем, не ушла ли
    if (_walk.age > 0.5) {
      _walk.age = 0;
      final now = switch (aim) {
        _ToNpc(:final npc) => Offset(npc.x, npc.y),
        _ToMob(:final mob) => Offset(mob.x, mob.y),
        _ => _walk.aimed,
      };
      if ((now - _walk.aimed).distance > 10 && !_walkTo(aim)) _walkStop();
    }
  }

  /// Нажали на место [p] (в пикселях карты): человек, предмет, монстр, дверь или просто земля.
  void _walkTap(Offset p) {
    T? near<T>(Iterable<T> all, Offset Function(T) at, double r) {
      T? best;
      for (final a in all) {
        final d = (at(a) - p).distance;
        if (d < r) (best, r) = (a, d);
      }
      return best;
    }

    final npc = near(_npcs, (n) => Offset(n.x, n.y - 7), 15);
    final obj = npc != null
        ? null
        : near(
            _objs.where((o) =>
                ctrl.objectAvailable(o.def) &&
                !o.def.secret &&
                o.def.kind != ObjKind.plate &&
                o.def.kind != ObjKind.trap &&
                o.def.kind != ObjKind.barrier),
            (o) => Offset(o.tx * tileSize + 8.0, o.ty * tileSize + 6.0),
            13);
    final mob = npc != null || obj != null ? null : near(_mobList, (m) => Offset(m.x, m.y - 7), 14);
    final passer = npc != null || obj != null || mob != null
        ? null
        : near((_crowd?.walkers ?? const <Walker>[]).where((a) => a.alpha >= 1 && !a.leaving), (a) => Offset(a.x, a.y - 7), 11);
    final beast = npc != null || obj != null || mob != null || passer != null ? null : near(_critters, (a) => Offset(a.x, a.y - 7), 13);
    final _Aim aim;
    if (npc != null) {
      aim = _ToNpc(npc);
    } else if (obj != null) {
      aim = _ToObj(obj);
    } else if (beast != null) {
      // зверёк ждёт, пока подойдут
      beast
        ..wait = 7
        ..moving = false;
      aim = _ToCritter(beast);
    } else if (mob != null) {
      aim = _ToMob(mob);
    } else if (passer != null) {
      // прохожий замечает и ждёт
      passer
        ..wait = 7
        ..moving = false
        ..chat = null;
      aim = _ToWalker(passer);
    } else {
      final thing = _thingUnder(p);
      final kind = thing == null ? null : touchKind(thing.name);
      final door = kind == null ? _walkDoor(p) : null;
      if (thing != null && kind != null) {
        aim = _ToThing(thing, kind);
      } else if (door != null) {
        aim = _ToWarp(door.$2);
        _walk.aimed = door.$1;
      } else {
        aim = const _ToGround();
        _walk.aimed = p;
      }
    }
    _walk.tries = 0;
    if (_walkTo(aim)) {
      _walk
        ..mark = _walk.aimed
        ..markT = 0.7
        ..bad = false;
      ctrl.sound.sfx('move', volume: 0.3);
    } else {
      _walk
        ..stop()
        ..mark = p
        ..markT = 0.45
        ..bad = true;
    }
  }

  /// Вещь под пальцем: из перекрывающихся — та, что ближе к зрителю.
  MapObject? _thingUnder(Offset p) {
    MapObject? best;
    for (final o in _data.objects) {
      if (best != null && o.y <= best.y) continue;
      final src = atlas.objectSrc(o.name);
      if (src == null || _hiddenTiles.contains('${(o.x / tileSize).floor()},${((o.y - 1) / tileSize).floor()}')) continue;
      // у высоких деревьев считается ствол и низ кроны: под макушкой чаще хотят просто пройти
      final h = src.height > 26 ? src.height * 0.62 : src.height;
      if (Rect.fromLTWH(o.x - src.width / 2, o.y - h, src.width, h).contains(p)) best = o;
    }
    return best;
  }

  /// Дверь или выход под пальцем: сама клетка перехода, а если нажали на дом — его дверь.
  (Offset, WarpDef)? _walkDoor(Offset p) {
    final tx = (p.dx / tileSize).floor(), ty = (p.dy / tileSize).floor();
    final here = _warpTiles['$tx,$ty'];
    if (here != null && !_openGate(here) && !ctrl.assets.solidAt(_data, tx, ty)) return (Offset(tx * tileSize + 8.0, ty * tileSize + 8.0), here);
    if (!ctrl.assets.solidAt(_data, tx, ty)) return null;
    (Offset, WarpDef)? best;
    var bd = 3.3 * tileSize;
    for (final e in _warpTiles.entries) {
      final k = e.key.split(',');
      final x = int.parse(k[0]), y = int.parse(k[1]);
      if (ctrl.assets.solidAt(_data, x, y)) continue;
      final at = Offset(x * tileSize + 8.0, y * tileSize + 8.0);
      final d = at - p;
      if (d.dy < -tileSize || _openGate(e.value)) continue; // дверь всегда внизу дома
      final dist = math.sqrt(d.dx * d.dx * 1.4 + d.dy * d.dy * 0.6);
      if (dist < bd) (best, bd) = ((at, e.value), dist);
    }
    return best;
  }

  /// Выбрали место на плане города.
  void _walkWish(WalkWish w) {
    _Aim? aim;
    if (w.npc != null) {
      final n = _npcs.where((n) => n.def.id == w.npc).firstOrNull;
      if (n != null) aim = _ToNpc(n);
    } else if (w.warp != null) {
      // у широкого выхода берём проходимую клетку ближе к середине
      final tiles = <(Offset, WarpDef)>[];
      for (final e in _warpTiles.entries) {
        if (e.value.at != w.warp) continue;
        final k = e.key.split(',');
        final x = int.parse(k[0]), y = int.parse(k[1]);
        if (!ctrl.assets.solidAt(_data, x, y)) tiles.add((Offset(x * tileSize + 8.0, y * tileSize + 8.0), e.value));
      }
      if (tiles.isNotEmpty) {
        final mid = tiles.fold(Offset.zero, (a, t) => a + t.$1) / tiles.length.toDouble();
        tiles.sort((a, b) => (a.$1 - mid).distance.compareTo((b.$1 - mid).distance));
        _walk.aimed = tiles.first.$1;
        aim = _ToWarp(tiles.first.$2);
      }
    } else if (w.spot != null) {
      _walk.aimed = w.spot!;
      aim = const _ToGround();
    }
    _walk.tries = 0;
    if (aim == null || !_walkTo(aim)) {
      _walkStop();
      ctrl.toast(ctrl.mapDef.fog ? 'В подземелье дорогу ищи сам: плиты, круги и рычаги.' : 'Туда сейчас не пройти.');
    }
  }

  /// Поход к цели задания: стрелка знает место на этой карте, дальше — через дверь, и снова.
  void _walkGoal() {
    ctrl.staleGoal();
    final g = ctrl.goalView;
    final at = g?.at;
    if (g == null || at == null) {
      ctrl.toast('Сюда дороги пешком не видно — загляни в карту мира (☰).');
      return _walkStop();
    }
    final _Aim aim;
    var door = _warpTiles['${(at.dx / tileSize).floor()},${(at.dy / tileSize).floor()}'];
    if (door != null && _openGate(door)) door = null;
    _Npc? npc;
    _Obj? obj;
    if (g.here && door == null) {
      var bd = 22.0;
      for (final n in _npcs) {
        final d = (Offset(n.hx, n.hy - 5) - at).distance;
        if (d < bd) (npc, bd) = (n, d);
      }
      // цель — вещь: кровать, сундук, доска
      for (final o in _objs) {
        if (o.def.kind == ObjKind.plate || o.def.kind == ObjKind.trap || o.def.kind == ObjKind.barrier || !ctrl.objectAvailable(o.def)) continue;
        if ((Offset(o.tx * tileSize + 8.0, o.ty * tileSize + 8.0) - at).distance < 12) obj = o;
      }
    }
    if (npc != null) {
      aim = _ToNpc(npc);
    } else if (obj != null) {
      aim = _ToObj(obj);
    } else if (door != null) {
      return _walkWish(WalkWish(warp: door.at));
    } else {
      // цель — монстр: идём за ним самим, а не к месту, где он обычно бродит
      _Mob? foe;
      for (final m in _mobList) {
        if (g.here && (Offset(m.hx, m.hy - 5) - at).distance < 14) foe = m;
      }
      aim = foe == null ? const _ToGround() : _ToMob(foe);
    }
    _walk
      ..tries = 0
      ..aimed = at;
    if (!_walkTo(aim)) {
      ctrl.toast(ctrl.mapDef.fog ? 'В подземелье дорогу ищи сам: плиты, круги и рычаги.' : 'Прямо отсюда к цели не пройти.');
      _walkStop();
    }
  }

  bool _openGate(WarpDef w) => w.toMap.isEmpty && (w.when == null || w.when!(ctrl.state));

  /// Построить дорогу. false — дойти нельзя.
  bool _walkTo(_Aim aim) {
    final w = _data.w, h = _data.h;
    final cost = Int32List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (ctrl.assets.solidAt(_data, x, y)) cost[y * w + x] = -1;
      }
    }
    void set(int x, int y, int v) {
      if (x < 0 || y < 0 || x >= w || y >= h) return;
      final i = y * w + x;
      if (cost[i] >= 0) cost[i] = v < 0 ? -1 : math.max(cost[i], v);
    }

    void setKey(String k, int v) {
      final p = k.split(',');
      set(int.parse(p[0]), int.parse(p[1]), v);
    }

    // мимо монстров — стороной
    for (final m in _mobList) {
      if (aim is _ToMob && aim.mob == m) continue;
      final mx = (m.x / tileSize).floor(), my = ((m.y - 3) / tileSize).floor();
      for (var dy = -2; dy <= 2; dy++) {
        for (var dx = -2; dx <= 2; dx++) {
          set(mx + dx, my + dy, 40);
        }
      }
    }
    for (final t in _traps) {
      set(t.tx, t.ty, 300);
    }
    for (final p in _plates) {
      set(p.tx, p.ty, 120);
    }
    for (final k in _barriers) {
      setKey(k, -1);
    }
    for (final n in _npcs) {
      final nx = (n.x / tileSize).floor(), ny = ((n.y - 3) / tileSize).floor();
      final target = aim is _ToNpc && aim.npc == n;
      for (var dy = -1; dy <= 1; dy++) {
        for (var dx = -1; dx <= 1; dx++) {
          final d = (Offset((nx + dx) * tileSize + 8.0, (ny + dy) * tileSize + 13.0) - Offset(n.x, n.y)).distance;
          // людей обходим; если человек стоит в дверях — герой протиснется
          if (dx == 0 && dy == 0) {
            set(nx, ny, target ? -1 : 220);
          } else if (d < 12) {
            set(nx + dx, ny + dy, 60);
          }
        }
      }
    }
    // чужие двери по пути не открываем
    for (final e in _warpTiles.entries) {
      if (aim is _ToWarp && e.value == aim.warp) continue;
      // калитка на той же карте — просто проход, если открыта
      if (_openGate(e.value)) continue;
      setKey(e.key, -1);
    }
    final (hx, hy) = _heroTile;
    final (Offset at, double reach) = switch (aim) {
      _ToNpc(:final npc) => (Offset(npc.x, npc.y - 5), 2.2),
      _ToObj(:final obj) => (Offset(obj.tx * tileSize + 8.0, obj.ty * tileSize + 8.0), 1.6),
      _ToWalker(:final walker) => (Offset(walker.x, walker.y - 5), 1.6),
      _ToCritter(:final beast) => (Offset(beast.x, beast.y - 5), 1.6),
      _ToThing(:final thing) => (Offset(thing.x.toDouble(), thing.y - 7.0), 2.7),
      _ToMob(:final mob) => (Offset(mob.x, mob.y - 5), 1.6),
      _ToWarp() => (_walk.aimed, 0.4),
      _ToGround() => (_walk.aimed, 2.6),
    };
    final path = findWalk(w: w, h: h, cost: cost, from: (hx, hy), gx: at.dx / tileSize, gy: at.dy / tileSize, reach: reach);
    if (path == null) return false;
    _walk
      ..aim = aim
      ..aimed = switch (aim) {
        _ToNpc(:final npc) => Offset(npc.x, npc.y),
        _ToMob(:final mob) => Offset(mob.x, mob.y),
        _ToWalker(:final walker) => Offset(walker.x, walker.y),
        _ToCritter(:final beast) => Offset(beast.x, beast.y),
        _ => at,
      }
      ..steps = [for (final (x, y) in path.tiles) Offset(x * tileSize + 8.0, y * tileSize + 13.0)]
      ..at = 0
      ..stuck = 0
      ..age = 0;
    return true;
  }

  /// Куда шагать сейчас (как наклон джойстика). null — пришли или некуда.
  Offset? _walkDir(double dt) {
    if (!_walk.on) return null;
    final me = Offset(ctrl.state.x, ctrl.state.y);
    final stride = _walkSpeed * dt;
    while (_walk.at < _walk.steps.length && (_walk.steps[_walk.at] - me).distance < math.max(1.0, stride * 0.25)) {
      _walk.at++;
    }
    if (_walk.at >= _walk.steps.length) {
      _walkArrive();
      return null;
    }
    final d = _walk.steps[_walk.at] - me;
    // последний шажок короче — чтобы не проскочить клетку
    return d / d.distance * math.min(1, d.distance / stride);
  }

  /// Упёрлись (человек вышел навстречу): ищем обход, на третий раз бросаем.
  void _walkBump(double dt, bool moved) {
    if (!_walk.on) return;
    _walk.stuck = moved ? math.max(0, _walk.stuck - dt) : _walk.stuck + dt;
    if (_walk.stuck < 0.7) return;
    final aim = _walk.aim!;
    if (++_walk.tries > 3 || !_walkTo(aim)) _walkStop();
  }

  void _walkArrive() {
    final aim = _walk.aim!;
    final s = ctrl.state;
    final me = Offset(s.x, s.y);
    final tries = _walk.tries;
    // собираем по заданию: после одной травы, руды или сундука идём к следующему
    final gather = aim is _ToObj && ctrl.autoGoal.value && const {ObjKind.herb, ObjKind.ore, ObjKind.chest}.contains(aim.obj.def.kind);
    _walkStop(goal: !gather);
    switch (aim) {
      case _ToNpc(:final npc):
        if (!_npcs.contains(npc)) return;
        final at = Offset(npc.x, npc.y);
        if ((at - me).distance > 38) {
          // успел отойти — догоняем
          if (tries < 3 && _walkTo(aim)) _walk.tries = tries + 1;
          return;
        }
        // через прилавок — можно, сквозь стену — нет
        final mid = Offset.lerp(at, me, 0.5)!;
        if ((at - me).distance > 25 && _data.tileAt((mid.dx / tileSize).floor(), ((mid.dy - 3) / tileSize).floor()) == '#') return;
        s.facing = _faceTowards(me.dx, me.dy, at.dx, at.dy);
        npc.facing = _faceTowards(at.dx, at.dy, me.dx, me.dy);
        ctrl.interactNpc(npc.def);
      case _ToObj(:final obj):
        final at = Offset(obj.tx * tileSize + 8.0, obj.ty * tileSize + 13.0);
        if ((at - me).distance > 25 || !ctrl.objectAvailable(obj.def)) return _walkStop();
        if ((at - me).distance > 6) s.facing = _faceTowards(me.dx, me.dy, at.dx, at.dy);
        ctrl.interactObject(obj.def);
        // не взялось (нет кирки) — не топчемся на месте
        if (gather && (obj.def.kind == ObjKind.chest ? !ctrl.chestOpened(obj.def) : ctrl.objectAvailable(obj.def))) _walkStop();
      case _ToWalker(:final walker):
        final at = Offset(walker.x, walker.y);
        if ((at - me).distance > 34) return;
        s.facing = _faceTowards(me.dx, me.dy, at.dx, at.dy);
        _hail(walker);
      case _ToCritter(:final beast):
        final at = Offset(beast.x, beast.y);
        if ((at - me).distance > 34) return;
        s.facing = _faceTowards(me.dx, me.dy, at.dx, at.dy);
        _petCritter(beast);
      case _ToThing(:final thing, :final kind):
        final at = Offset(thing.x.toDouble(), thing.y - 3.0);
        if ((at - me).distance > 48) return;
        s.facing = _faceTowards(me.dx, me.dy, at.dx, at.dy);
        _touchThing(thing, kind);
      case _ToMob():
        if (tries < 6 && _walkTo(aim)) _walk.tries = tries + 1;
      case _ToWarp() || _ToGround():
        break;
    }
  }

  /// Коснулись вещи: слово героя, звук, листья или искры — и, может быть, находка.
  void _touchThing(MapObject o, String kind) {
    final t = touches[kind];
    if (t == null) return;
    // пока Рудеуса нет рядом, про него не шутим
    final alone = ctrl.state.party.contains('rudeus') ? const <String>[] : t.lines.where((l) => l.contains('Рудеус')).toList();
    final line = touchLine(ctrl.state, kind, o.x * 7 + o.y * 13 + (_anim * 10).floor(), skip: [..._touchSaid, ...alone]);
    // подряд не болтаем: второе дерево за минуту просто зашуршит
    if (line != null && (_anim - _touchTalk > 9 || !{'pine', 'tree', 'bush', 'rock', 'dead'}.contains(kind))) {
      _touchTalk = _anim;
      _touchSaid.add(line);
      if (_touchSaid.length > 16) _touchSaid.removeAt(0);
      _say(line, () => Offset(ctrl.state.x, ctrl.state.y));
      // иногда кто-нибудь из спутников отвечает
      final mates = ctrl.state.party.where(touchReplies.containsKey).toList();
      _reply = null;
      if (mates.isNotEmpty && _rnd.nextInt(5) < 2) {
        final who = mates[_rnd.nextInt(mates.length)];
        final r = touchReply(who, touchTheme(kind), _rnd.nextInt(999), skip: _touchSaid);
        if (r != null) {
          _reply = (r, who);
          _touchSaid.add(r);
        }
      }
    }
    ctrl.sound.sfx(t.sound, volume: 0.45);
    final src = atlas.objectSrc(o.name);
    final h = src?.height ?? 16, w = src?.width ?? 16;
    double rx(double k) => o.x + (_rnd.nextDouble() - 0.5) * w * k;
    double ry() => o.y - h * (0.35 + _rnd.nextDouble() * 0.5);
    switch (t.fx) {
      case TouchFx.leaves:
        for (var i = 0; i < 6; i++) {
          _particles.add(_Particle(_season == 3 ? 2 : 1, rx(0.8), ry(), (_rnd.nextDouble() - 0.5) * 14, 16 + _rnd.nextDouble() * 10, 1.1 + _rnd.nextDouble() * 0.6));
        }
      case TouchFx.petals:
        for (var i = 0; i < 9; i++) {
          _particles.add(_Particle(1, rx(0.9), ry(), 6 + _rnd.nextDouble() * 10, 12 + _rnd.nextDouble() * 8, 1.6));
        }
      case TouchFx.dust:
        for (var i = 0; i < 4; i++) {
          _particles.add(_Particle(5, rx(0.7), o.y - 3 - _rnd.nextDouble() * 5, 0, -5, 0.55));
        }
      case TouchFx.splash:
        for (var i = 0; i < 5; i++) {
          _particles.add(_Particle(6, rx(0.5), o.y - h * 0.4, 0, 0, 0.3 + _rnd.nextDouble() * 0.25));
        }
      case TouchFx.spark:
        for (var i = 0; i < 6; i++) {
          _particles.add(_Particle(4, rx(0.7), ry(), (_rnd.nextDouble() - 0.5) * 8, -6 - _rnd.nextDouble() * 6, 0.9 + _rnd.nextDouble() * 0.5));
        }
      case TouchFx.none:
        break;
    }
    ctrl.touchLoot(kind, o.x, o.y);
  }

  /// Метка: золотое колечко там, куда идём; красный крестик — сюда не дойти.
  void _drawWalkMark(Canvas c) {
    final t = _walk.markT;
    if (_walk.bad) {
      if (t <= 0) return;
      final p = Paint()
        ..color = Color.fromRGBO(255, 110, 90, math.min(1, t * 4))
        ..strokeWidth = 1.6;
      c.drawLine(_walk.mark + const Offset(-4, -3), _walk.mark + const Offset(4, 3), p);
      c.drawLine(_walk.mark + const Offset(-4, 3), _walk.mark + const Offset(4, -3), p);
      return;
    }
    if (!_walk.on && t <= 0) return;
    final aim = _walk.aim;
    final at = switch (aim) {
      _ToNpc(:final npc) => Offset(npc.x, npc.y),
      _ToMob(:final mob) => Offset(mob.x, mob.y),
      _ToWalker(:final walker) => Offset(walker.x, walker.y),
      _ToCritter(:final beast) => Offset(beast.x, beast.y),
      _ToObj() => _walk.aimed + const Offset(0, 4),
      _ToGround() || _ToThing() when _walk.steps.isNotEmpty => _walk.steps.last,
      _ToGround() || _ToThing() || _ToWarp() => _walk.aimed,
      null => _walk.mark,
    };
    final k = 1 - t / 0.7; // 0 → 1: колечко сжимается к месту
    final pulse = _walk.on ? 0.55 + 0.2 * math.sin(_anim * 6) : t;
    final foe = aim is _ToMob;
    final col = foe ? const Color(0xFFFF8A5A) : const Color(0xFFFFE08A);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = col.withValues(alpha: pulse.clamp(0.0, 1.0));
    c.drawOval(Rect.fromCenter(center: at, width: 13, height: 7.5), ring);
    if (t > 0) {
      c.drawOval(Rect.fromCenter(center: at, width: 13 + 16 * (1 - k), height: 7.5 + 9 * (1 - k)), ring..strokeWidth = 0.8);
    }
  }
}
