/// Прохожие в городах: выходят из домов, идут по улицам по делам, болтают и заходят в другие двери.
/// Чистый Dart: рисует их lib/game/twin_game.dart, а какие и сколько — lib/content/crowds.dart.
library;

import 'dart:math' as math;
import 'dart:typed_data';

const int _tile = 16;

/// Один прохожий.
class Walker {
  Walker(this.sprite, {this.kid = false, this.watch = false, required this.off});
  final String sprite;

  /// Ребёнок бегает, взрослые ходят.
  final bool kid;

  /// Ночной дозорный с фонарём.
  final bool watch;

  /// Сдвиг от середины клетки — чтобы встречные не сливались.
  final double off;

  double x = 0, y = 0;
  String facing = 'down';
  bool moving = false;

  /// Видимость 0..1: у двери прохожий проявляется и исчезает.
  double alpha = 0;
  List<int> path = const [];
  int step = 0;
  double wait = 0;

  /// Дошёл до двери и заходит внутрь.
  bool leaving = false;

  /// С кем и сколько ещё болтает.
  Walker? chat;
  double chatT = 0, chatCd = 6;
  double blocked = 0;

  bool get inside => path.isEmpty && !leaving && alpha <= 0;
}

class Crowd {
  Crowd({
    required this.w,
    required this.h,
    required bool Function(int x, int y) solid,
    required int Function(int x, int y) cost,
    required List<(int, int)> gates,
    required this.folk,
    this.kids = const [],
    this.guards = const [],
    int seed = 1,
  }) : rnd = math.Random(seed) {
    _cost = Uint8List(w * h);
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        // 0 — не пройти. Клетки у самого края стены дороже: прохожие держатся середины улицы
        _cost[y * w + x] = solid(x, y) ? 0 : cost(x, y).clamp(1, 40);
      }
    }
    _gates = [
      for (final g in {...gates})
        if (g.$1 >= 0 && g.$2 >= 0 && g.$1 < w && g.$2 < h && _cost[g.$2 * w + g.$1] > 0) g.$2 * w + g.$1,
    ];
    _roads = [
      for (var i = 0; i < _cost.length; i++)
        if (_cost[i] == 1) i,
    ];
  }

  final int w, h;
  final List<String> folk, kids, guards;
  final math.Random rnd;
  late final Uint8List _cost;
  late final List<int> _gates, _roads;
  final List<Walker> walkers = [];

  bool get ready => _gates.length >= 2;

  /// Клетка занята стоящим жителем — обходить.
  void avoid(int x, int y) {
    if (x < 0 || y < 0 || x >= w || y >= h) return;
    final i = y * w + x;
    if (_cost[i] > 0) _cost[i] = 40;
  }

  double _px(int i, Walker a) => (i % w) * _tile + _tile / 2 + a.off;
  double _py(int i, Walker a) => (i ~/ w) * _tile + _tile - 3.0 + a.off * 0.6;

  /// Первые прохожие — уже в пути, чтобы улица не была пустой при входе в город.
  void fill(int want, {int watch = 0}) {
    if (!ready) return;
    for (var i = 0; i < want + watch; i++) {
      final a = _make(watch: i >= want);
      _route(a, _pick(_gates));
      if (a.path.length < 3) continue;
      a.step = 1 + rnd.nextInt(a.path.length - 1);
      a.x = _px(a.path[a.step - 1], a);
      a.y = _py(a.path[a.step - 1], a);
      a.alpha = 1;
      walkers.add(a);
    }
  }

  Walker _make({bool watch = false}) {
    final off = rnd.nextDouble() * 6 - 3;
    if (watch && guards.isNotEmpty) return Walker(_pick(guards), watch: true, off: off);
    if (kids.isNotEmpty && rnd.nextInt(5) == 0) return Walker(_pick(kids), kid: true, off: off);
    // стараемся не повторять одного и того же прохожего подряд
    var s = _pick(folk);
    for (var t = 0; t < 4 && walkers.where((x) => x.sprite == s).length > walkers.length ~/ folk.length; t++) {
      s = _pick(folk);
    }
    return Walker(s, off: off);
  }

  T _pick<T>(List<T> l) => l[rnd.nextInt(l.length)];

  void _route(Walker a, int from) {
    final toRoad = _roads.isNotEmpty && rnd.nextInt(4) == 0;
    var to = toRoad ? _pick(_roads) : _pick(_gates);
    for (var t = 0; t < 4 && to == from; t++) {
      to = _pick(_gates);
    }
    a
      ..path = to == from ? const [] : pathBetween(from, to)
      ..step = 1
      ..leaving = false;
  }

  /// Дешёвый путь по улицам (Дейкстра). Пусто — дороги нет.
  List<int> pathBetween(int from, int to) {
    final dist = Int32List(w * h)..fillRange(0, w * h, 1 << 29);
    final prev = Int32List(w * h)..fillRange(0, w * h, -1);
    // цены маленькие, поэтому хватает корзин вместо кучи
    final buckets = <List<int>>[[from]];
    dist[from] = 0;
    for (var d = 0; d < buckets.length; d++) {
      final cells = buckets[d];
      for (var k = 0; k < cells.length; k++) {
        final i = cells[k];
        if (dist[i] != d) continue;
        if (i == to) {
          final out = <int>[to];
          while (out.last != from) {
            out.add(prev[out.last]);
          }
          return out.reversed.toList();
        }
        final x = i % w, y = i ~/ w;
        for (var n = 0; n < 4; n++) {
          final nx = x + const [1, -1, 0, 0][n], ny = y + const [0, 0, 1, -1][n];
          if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
          final j = ny * w + nx;
          if (_cost[j] == 0) continue;
          final nd = d + _cost[j];
          if (nd >= dist[j]) continue;
          dist[j] = nd;
          prev[j] = i;
          while (buckets.length <= nd) {
            buckets.add([]);
          }
          buckets[nd].add(j);
        }
      }
    }
    return const [];
  }

  /// Шаг мира. [want] — сколько прохожих сейчас нужно, [watch] — сколько дозорных, [hurry] — спешат (дождь).
  void update(double dt, {required int want, int watch = 0, double hurry = 1, required double heroX, required double heroY}) {
    if (!ready) return;
    var people = walkers.where((a) => !a.watch).length;
    var guard = walkers.length - people;
    if (people < want && rnd.nextDouble() < dt * 0.8) {
      final a = _make();
      if (_enter(a)) {
        walkers.add(a);
        people++;
      }
    }
    if (guard < watch && guards.isNotEmpty && rnd.nextDouble() < dt * 0.8) {
      final a = _make(watch: true);
      if (_enter(a)) {
        walkers.add(a);
        guard++;
      }
    }
    for (final a in [...walkers]) {
      a.chatCd -= dt;
      if (a.leaving) {
        a.moving = false;
        a.alpha -= dt * 3;
        if (a.alpha > 0) continue;
        a.alpha = 0;
        final extra = a.watch ? guard > watch : people > want;
        if (extra) {
          walkers.remove(a);
          a.watch ? guard-- : people--;
          continue;
        }
        a.leaving = false;
        a.path = const [];
        a.wait = 1 + rnd.nextDouble() * 6;
        continue;
      }
      if (a.path.isEmpty) {
        a.wait -= dt;
        if (a.wait <= 0 && !_enter(a)) a.wait = 2;
        continue;
      }
      if (a.alpha < 1) a.alpha = math.min(1, a.alpha + dt * 3);
      if (a.chat != null) {
        a.moving = false;
        a.chatT -= dt;
        if (a.chatT <= 0) {
          a.chat = null;
          a.chatCd = 14 + rnd.nextDouble() * 20;
        }
        continue;
      }
      if (a.wait > 0) {
        a.wait -= dt;
        a.moving = false;
        continue;
      }
      if (a.step >= a.path.length) {
        final here = a.path.last;
        if (_gates.contains(here)) {
          a.leaving = true;
        } else {
          // постоял на площади — пошёл дальше
          a.wait = 1.5 + rnd.nextDouble() * 4;
          a.facing = _pick(const ['down', 'left', 'right', 'up']);
          _route(a, here);
          if (a.path.isEmpty) a.leaving = true;
        }
        continue;
      }
      // не толкаем героя: пропускаем, а если он встал столбом — обходим
      final hx = heroX - a.x, hy = heroY - a.y;
      if (hx * hx + hy * hy < 13 * 13 && a.blocked < 0.9) {
        a.blocked += dt;
        a.moving = false;
        a.facing = _face(hx, hy);
        continue;
      }
      if (hx * hx + hy * hy > 20 * 20) a.blocked = 0;
      final tx = _px(a.path[a.step], a), ty = _py(a.path[a.step], a);
      final dx = tx - a.x, dy = ty - a.y;
      final d = math.sqrt(dx * dx + dy * dy);
      final go = (a.kid ? 44 : a.watch ? 20 : 26) * hurry * dt;
      if (d <= go) {
        a.x = tx;
        a.y = ty;
        a.step++;
        _maybeChat(a);
        continue;
      }
      a.x += dx / d * go;
      a.y += dy / d * go;
      a.moving = true;
      a.facing = _face(dx, dy);
    }
  }

  bool _enter(Walker a) {
    final from = _pick(_gates);
    _route(a, from);
    if (a.path.length < 3) {
      a.path = const [];
      return false;
    }
    a
      ..x = _px(from, a)
      ..y = _py(from, a)
      ..alpha = 0;
    return true;
  }

  void _maybeChat(Walker a) {
    if (a.kid || a.watch || a.chatCd > 0 || rnd.nextInt(3) != 0) return;
    for (final b in walkers) {
      if (identical(a, b) || b.kid || b.watch || b.chat != null || b.chatCd > 0 || b.path.isEmpty || b.leaving || b.alpha < 1) continue;
      final dx = b.x - a.x, dy = b.y - a.y;
      final d2 = dx * dx + dy * dy;
      if (d2 > 26 * 26 || d2 < 10 * 10) continue;
      final t = 3 + rnd.nextDouble() * 4;
      a
        ..chat = b
        ..chatT = t
        ..facing = _face(dx, dy);
      b
        ..chat = a
        ..chatT = t
        ..facing = _face(-dx, -dy);
      return;
    }
  }

  static String _face(double dx, double dy) =>
      dx.abs() > dy.abs() ? (dx > 0 ? 'right' : 'left') : (dy > 0 ? 'down' : 'up');
}
