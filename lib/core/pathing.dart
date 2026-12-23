/// Дорога по клеткам: «нажми на землю — герой дойдёт сам».
library;

import 'dart:math' as math;
import 'dart:typed_data';

/// Найденная дорога: клетки от первой после старта до последней.
class WalkPath {
  const WalkPath(this.tiles, this.left);
  final List<(int, int)> tiles;

  /// Сколько клеток не хватило до места, куда просили (0 — дошли точно).
  final double left;
}

/// Ищет дорогу из клетки [from] к месту ([gx], [gy]) — в клетках, середина клетки x+0.5.
///
/// [cost] — цена каждой клетки поля [w]×[h]: меньше нуля — не пройти, 0 — обычная, больше — обходить, если можно.
/// Если на само место встать нельзя, выбирает ближайшую к нему клетку, но не дальше [reach]. null — дойти нельзя.
WalkPath? findWalk({
  required int w,
  required int h,
  required Int32List cost,
  required (int, int) from,
  required double gx,
  required double gy,
  double reach = 2.6,
}) {
  final (sx, sy) = from;
  if (sx < 0 || sy < 0 || sx >= w || sy >= h) return null;
  const far = 0x3FFFFFFF;
  final dist = Int32List(w * h)..fillRange(0, w * h, far);
  final prev = Int32List(w * h)..fillRange(0, w * h, -1);
  final start = sy * w + sx;
  final tx = gx.floor(), ty = gy.floor();
  final exact = tx >= 0 && ty >= 0 && tx < w && ty < h && cost[ty * w + tx] >= 0 ? ty * w + tx : -1;
  dist[start] = 0;
  final heap = _Heap()..push(0, start);
  while (heap.isNotEmpty) {
    final (d, i) = heap.pop();
    if (d > dist[i]) continue;
    if (i == exact) break;
    final x = i % w, y = i ~/ w;
    for (var k = 0; k < 8; k++) {
      final dx = _dx[k], dy = _dy[k];
      final nx = x + dx, ny = y + dy;
      if (nx < 0 || ny < 0 || nx >= w || ny >= h) continue;
      final j = ny * w + nx;
      if (cost[j] < 0) continue;
      // углы не срезаем: наискосок — только если свободны обе соседние клетки
      if (dx != 0 && dy != 0 && (cost[y * w + nx] < 0 || cost[ny * w + x] < 0)) continue;
      final nd = d + (dx != 0 && dy != 0 ? 14 : 10) + cost[j];
      if (nd < dist[j]) {
        dist[j] = nd;
        prev[j] = i;
        heap.push(nd, j);
      }
    }
  }
  var goal = -1;
  var left = 0.0;
  if (exact >= 0 && dist[exact] < far) {
    goal = exact;
  } else {
    var best = double.infinity;
    final r = reach.ceil() + 1;
    for (var y = math.max(0, ty - r); y <= math.min(h - 1, ty + r); y++) {
      for (var x = math.max(0, tx - r); x <= math.min(w - 1, tx + r); x++) {
        final i = y * w + x;
        if (dist[i] >= far) continue;
        final dx = x + 0.5 - gx, dy = y + 0.5 - gy;
        final d = math.sqrt(dx * dx + dy * dy);
        if (d > reach) continue;
        // сначала — кто ближе к месту (с точностью до четверти клетки), потом — у кого короче дорога
        final score = (d * 4).round() * 1e6 + dist[i];
        if (score < best) {
          best = score;
          goal = i;
          left = d;
        }
      }
    }
  }
  if (goal < 0) return null;
  final tiles = <(int, int)>[];
  for (var i = goal; i != start && i >= 0; i = prev[i]) {
    tiles.add((i % w, i ~/ w));
  }
  return WalkPath(tiles.reversed.toList(), left);
}

const _dx = [1, -1, 0, 0, 1, 1, -1, -1];
const _dy = [0, 0, 1, -1, 1, -1, 1, -1];

/// Маленькая куча: достаёт клетку с самой короткой дорогой.
class _Heap {
  final List<int> _d = [], _i = [];
  bool get isNotEmpty => _d.isNotEmpty;

  void push(int d, int i) {
    _d.add(d);
    _i.add(i);
    var k = _d.length - 1;
    while (k > 0) {
      final p = (k - 1) >> 1;
      if (_d[p] <= _d[k]) break;
      _swap(p, k);
      k = p;
    }
  }

  (int, int) pop() {
    final out = (_d.first, _i.first);
    final d = _d.removeLast(), i = _i.removeLast();
    if (_d.isNotEmpty) {
      _d[0] = d;
      _i[0] = i;
      var k = 0;
      while (true) {
        var m = k;
        final l = 2 * k + 1, r = l + 1;
        if (l < _d.length && _d[l] < _d[m]) m = l;
        if (r < _d.length && _d[r] < _d[m]) m = r;
        if (m == k) break;
        _swap(m, k);
        k = m;
      }
    }
    return out;
  }

  void _swap(int a, int b) {
    final d = _d[a], i = _i[a];
    _d[a] = _d[b];
    _i[a] = _i[b];
    _d[b] = d;
    _i[b] = i;
  }
}
