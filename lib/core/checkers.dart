/// Шашки 8×8 для семейных вечеров: обязательное взятие, цепочки взятий, дамки (ходят на одну клетку в любую сторону).
/// Игрок — белые (снизу), соперник — чёрные. Соперник-компьютер трёх уровней силы.
library;

import 'dart:math' as math;

/// Клетка: 0 — пусто, 1 — белая шашка, 2 — белая дамка, -1 — чёрная, -2 — чёрная дамка.
class Checkers {
  Checkers() {
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        if ((x + y).isOdd) {
          if (y < 3) board[y * 8 + x] = -1;
          if (y > 4) board[y * 8 + x] = 1;
        }
      }
    }
  }

  Checkers.from(List<int> cells) {
    for (var i = 0; i < 64; i++) {
      board[i] = cells[i];
    }
  }

  final List<int> board = List.filled(64, 0);

  int at(int x, int y) => board[y * 8 + x];
  static bool inside(int x, int y) => x >= 0 && y >= 0 && x < 8 && y < 8;

  int count(int side) => board.where((v) => v != 0 && v.sign == side).length;

  /// Все ходы стороны [side] (1 — белые, -1 — чёрные). Если есть взятия — только они.
  List<CheckersMove> moves(int side) {
    final caps = <CheckersMove>[];
    final steps = <CheckersMove>[];
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 8; x++) {
        final v = at(x, y);
        if (v == 0 || v.sign != side) continue;
        _captures(x, y, v, [y * 8 + x], [], List.of(board), caps);
        final king = v.abs() == 2;
        for (final (dx, dy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
          if (!king && dy != -side) continue; // простая шашка ходит только вперёд
          final nx = x + dx, ny = y + dy;
          if (inside(nx, ny) && at(nx, ny) == 0) steps.add(CheckersMove([y * 8 + x, ny * 8 + nx], const []));
        }
      }
    }
    return caps.isNotEmpty ? caps : steps;
  }

  void _captures(int x, int y, int v, List<int> path, List<int> taken, List<int> b, List<CheckersMove> out) {
    var found = false;
    for (final (dx, dy) in const [(-1, -1), (1, -1), (-1, 1), (1, 1)]) {
      final mx = x + dx, my = y + dy, tx = x + 2 * dx, ty = y + 2 * dy;
      if (!inside(tx, ty)) continue;
      final mid = b[my * 8 + mx];
      if (mid == 0 || mid.sign == v.sign || taken.contains(my * 8 + mx)) continue;
      if (b[ty * 8 + tx] != 0) continue;
      found = true;
      final nb = List.of(b)
        ..[y * 8 + x] = 0
        ..[ty * 8 + tx] = v;
      _captures(tx, ty, v, [...path, ty * 8 + tx], [...taken, my * 8 + mx], nb, out);
    }
    if (!found && taken.isNotEmpty) out.add(CheckersMove(path, taken));
  }

  /// Сделать ход. Возвращает true, если шашка стала дамкой.
  bool apply(CheckersMove m) {
    final from = m.path.first, to = m.path.last;
    var v = board[from];
    board[from] = 0;
    for (final t in m.taken) {
      board[t] = 0;
    }
    final y = to ~/ 8;
    var crowned = false;
    if (v == 1 && y == 0) {
      v = 2;
      crowned = true;
    } else if (v == -1 && y == 7) {
      v = -2;
      crowned = true;
    }
    board[to] = v;
    return crowned;
  }

  /// Итог: 1 — победили белые, -1 — чёрные, 0 — игра идёт.
  int winner(int toMove) {
    if (count(1) == 0) return -1;
    if (count(-1) == 0) return 1;
    if (moves(toMove).isEmpty) return -toMove;
    return 0;
  }

  /// Оценка позиции для чёрных: материал (дамка — 3) и продвижение.
  int _score() {
    var s = 0;
    for (var i = 0; i < 64; i++) {
      final v = board[i];
      if (v == 0) continue;
      final y = i ~/ 8;
      final val = v.abs() == 2 ? 30 : 10 + (v < 0 ? y : 7 - y);
      s += v < 0 ? val : -val;
    }
    return s;
  }

  /// Ход соперника: [level] 0 — случайно, 1 — жадно (больше взятий, не подставляться), 2 — на два хода вперёд.
  CheckersMove? aiMove(int level, math.Random rnd) {
    final list = moves(-1);
    if (list.isEmpty) return null;
    if (level <= 0) return list[rnd.nextInt(list.length)];
    CheckersMove? best;
    var bestScore = -1 << 30;
    for (final m in list) {
      final c = Checkers.from(board)..apply(m);
      int sc;
      if (level == 1) {
        sc = m.taken.length * 100;
        // не подставляться под взятие
        final replies = c.moves(1);
        final worst = replies.fold<int>(0, (a, r) => math.max(a, r.taken.length));
        sc -= worst * 90;
        sc += c._score();
      } else {
        final replies = c.moves(1);
        if (replies.isEmpty) {
          sc = 100000;
        } else {
          var worst = 1 << 30;
          for (final r in replies) {
            final c2 = Checkers.from(c.board)..apply(r);
            // и лучший ответ чёрных на этот ход
            final my = c2.moves(-1);
            var bestMine = c2._score();
            for (final m2 in my) {
              final c3 = Checkers.from(c2.board)..apply(m2);
              bestMine = math.max(bestMine, c3._score());
            }
            worst = math.min(worst, bestMine);
          }
          sc = worst;
        }
      }
      sc += rnd.nextInt(3);
      if (sc > bestScore) {
        bestScore = sc;
        best = m;
      }
    }
    return best;
  }
}

class CheckersMove {
  const CheckersMove(this.path, this.taken);

  /// Клетки пути (индексы y*8+x): откуда, промежуточные, куда.
  final List<int> path;

  /// Снятые шашки соперника.
  final List<int> taken;
}
