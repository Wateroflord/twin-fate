/// Нарисованные кодом пейзажи: фон боя, заставки глав, прологи и сны.
/// Картина рисуется в маленьком разрешении и растягивается без размытия — получается тот же пиксельный стиль, что у мира.
/// Всё детерминировано (никакой случайности): одно и то же место всегда выглядит одинаково.
library;

import 'dart:math' as math;
import 'dart:ui';

/// Время суток для неба: 0 — день, 1 — закат/рассвет, 2 — ночь.
int skyPhase(double hour) => hour >= 21 || hour < 5 ? 2 : (hour >= 18 || hour < 7 ? 1 : 0);

class SceneryPainter {
  SceneryPainter(this.c, this.size, this.kind, this.phase, {this.horizon = 0.5, this.season = 1});
  final Canvas c;
  final Size size;
  final String kind;

  /// 0 день, 1 сумерки, 2 ночь.
  final int phase;

  /// Где линия горизонта (доля высоты).
  final double horizon;

  /// 0 весна, 1 лето, 2 осень, 3 зима — меняет траву и листву.
  final int season;

  static const indoorKinds = {'manor', 'house', 'cave', 'academy', 'ice', 'ruins', 'birth', 'nursery', 'crystal', 'crystal_broken', 'tavern', 'guild', 'warehouse', 'palace', 'labyrinth', 'mine', 'tower', 'crypt', 'mushroom', 'blackhall'};
  bool get _in => indoorKinds.contains(kind);

  /// Трава и листва по времени года.
  Color leaf(Color green, {bool tree = false}) => switch (season) {
        0 => mix(green, const Color(0xFFA8E060), 0.16),
        2 => mix(green, tree ? const Color(0xFFE07828) : const Color(0xFFC8A048), tree ? 0.72 : 0.42),
        3 => mix(green, tree ? const Color(0xFFC4D4E8) : const Color(0xFFE8F0FA), tree ? 0.80 : 0.94),
        _ => green,
      };

  double get w => size.width;
  double get h => size.height;
  double get hy => h * horizon;

  /// Псевдослучайное число 0..1 по номеру.
  static double r(int n, [int salt = 0]) {
    var x = (n * 374761393 + salt * 668265263) & 0x7fffffff;
    x = ((x ^ (x >> 13)) * 1274126177) & 0x7fffffff;
    return ((x ^ (x >> 16)) & 0xffff) / 65535.0;
  }

  static Color mix(Color a, Color b, double t) => Color.lerp(a, b, t)!;

  /// Оттенок слоя по времени суток.
  Color tod(Color day) => switch (phase) {
        2 => mix(day, const Color(0xFF0A1030), _in ? 0.28 : 0.66),
        1 => mix(day, const Color(0xFF6A3048), _in ? 0.10 : 0.34),
        _ => day,
      };

  Paint fill(Color col) => Paint()
    ..color = col
    ..isAntiAlias = false;

  void rect(double x, double y, double ww, double hh, Color col) => c.drawRect(Rect.fromLTWH(x, y, ww, hh), fill(col));

  void vgrad(Rect rr, List<Color> cols, [List<double>? stops]) => c.drawRect(
      rr,
      Paint()
        ..isAntiAlias = false
        ..shader = Gradient.linear(rr.topCenter, rr.bottomCenter, cols, stops));

  /// Ступенчатый градиент — полосами, как в старых играх.
  void bands(double y0, double y1, List<Color> cols, {int steps = 14}) {
    for (var i = 0; i < steps; i++) {
      final t = i / (steps - 1) * (cols.length - 1);
      final k = math.min(t.floor(), cols.length - 2);
      final a = y0 + (y1 - y0) * i / steps, b = y0 + (y1 - y0) * (i + 1) / steps;
      rect(0, a.floorToDouble(), w, (b - a).ceilToDouble() + 1, mix(cols[k], cols[k + 1], t - k));
    }
  }

  // ------------------------------------------------------------------ небо

  void sky(List<Color> day, {bool sun = true, bool stars = true, double sunX = 0.72, double sunY = 0.3}) {
    final cols = switch (phase) {
      2 => const [Color(0xFF060A1E), Color(0xFF101A3E), Color(0xFF2A2A54)],
      1 => const [Color(0xFF3A3A78), Color(0xFFC8607A), Color(0xFFFFB878)],
      _ => day,
    };
    bands(0, hy + 2, cols);
    if (phase == 2 && stars) starField(60);
    if (sun) {
      final p = Offset((w * sunX).roundToDouble(), (hy * (phase == 1 ? 0.72 : sunY)).roundToDouble());
      final body = phase == 2 ? const Color(0xFFF0EAD0) : (phase == 1 ? const Color(0xFFFFE0A0) : const Color(0xFFFFF6D8));
      final rad = (h * (phase == 2 ? 0.045 : 0.055)).roundToDouble();
      for (var i = 3; i >= 1; i--) {
        c.drawCircle(p, rad + i * rad * 0.7, fill(body.withValues(alpha: 0.07)));
      }
      c.drawCircle(p, rad, fill(body));
      if (phase == 2) c.drawCircle(p + Offset(rad * 0.45, -rad * 0.25), rad * 0.82, fill(const Color(0xFF14204A)));
    }
  }

  void starField(int n, {double y0 = 0, double y1 = 1, int salt = 1}) {
    for (var i = 0; i < n; i++) {
      final x = (r(i, salt) * w).floorToDouble(), y = (y0 + r(i, salt + 1) * (y1 - y0)) * hy;
      final big = r(i, salt + 2) > 0.88;
      rect(x, y.floorToDouble(), big ? 2 : 1, big ? 2 : 1, Color.fromRGBO(255, 250, 230, 0.35 + 0.6 * r(i, salt + 3)));
    }
  }

  void cloud(double x, double y, double s, Color col) {
    for (final (dx, dy, k) in const [(0.0, 0.0, 1.0), (-1.1, 0.25, 0.7), (1.05, 0.2, 0.75), (0.45, -0.45, 0.7), (-0.5, -0.3, 0.6)]) {
      c.drawOval(Rect.fromCenter(center: Offset(x + dx * s, y + dy * s), width: s * 2 * k, height: s * 1.1 * k), fill(col));
    }
    rect(x - s * 1.7, y + s * 0.35, s * 3.5, s * 0.3, col);
  }

  void clouds(int n, {int salt = 11, double alpha = 0.75}) {
    final col = switch (phase) { 2 => const Color(0xFF2A3560), 1 => const Color(0xFFF0A0A0), _ => const Color(0xFFFFFFFF) };
    for (var i = 0; i < n; i++) {
      cloud(r(i, salt) * w, hy * (0.12 + 0.5 * r(i, salt + 1)), h * (0.022 + 0.03 * r(i, salt + 2)), col.withValues(alpha: alpha));
    }
  }

  // ------------------------------------------------------------------ дальний план

  /// Горы: ломаная линия; [snow] — снежные шапки.
  void ridge(double base, double amp, Color col, {int salt = 3, double step = 14, bool snow = false, double jag = 1}) {
    final top = <Offset>[];
    var i = 0;
    for (var x = -step; x <= w + step; x += step) {
      final v = (math.sin(x * 0.013 + salt) * 0.5 + math.sin(x * 0.031 + salt * 2.1) * 0.3 + (r(i, salt) - 0.5) * 0.9 * jag);
      top.add(Offset(x, base - amp * (0.55 + 0.45 * v)));
      i++;
    }
    final p = Path()..moveTo(-step, h);
    for (final o in top) {
      p.lineTo(o.dx, o.dy);
    }
    p
      ..lineTo(w + step, h)
      ..close();
    c.drawPath(p, fill(tod(col)));
    if (snow) {
      final cap = tod(const Color(0xFFF4F8FF));
      for (var k = 1; k < top.length - 1; k++) {
        if (top[k].dy < top[k - 1].dy && top[k].dy < top[k + 1].dy) {
          final o = top[k], l = Offset.lerp(o, top[k - 1], 0.42)!, rr = Offset.lerp(o, top[k + 1], 0.42)!;
          c.drawPath(
              Path()
                ..moveTo(o.dx, o.dy)
                ..lineTo(l.dx, l.dy)
                ..lineTo(o.dx - 2, o.dy + (l.dy - o.dy) * 0.6)
                ..lineTo(o.dx + 1, l.dy)
                ..lineTo(rr.dx, rr.dy)
                ..close(),
              fill(cap));
        }
      }
    }
  }

  /// Мягкие холмы.
  void hills(double base, double amp, Color col, {int salt = 5, double len = 60}) {
    final p = Path()..moveTo(0, h);
    for (var x = 0.0; x <= w + 4; x += 4) {
      p.lineTo(x, base - amp * (0.5 + 0.35 * math.sin(x / len + salt) + 0.15 * math.sin(x / (len * 0.37) + salt * 3)));
    }
    p
      ..lineTo(w + 4, h)
      ..close();
    c.drawPath(p, fill(tod(col)));
  }

  /// Ёлки силуэтом.
  void pines(double base, double hh, Color col, {int salt = 7, double gap = 0.55, bool snow = false}) {
    final dark = tod(col), cap = tod(const Color(0xFFE8F0FA));
    var x = -hh * 0.4;
    var i = 0;
    while (x < w + hh) {
      final k = 0.7 + 0.5 * r(i, salt);
      final th = hh * k, tw = th * 0.42;
      final by = base + 3 * r(i, salt + 1);
      for (var l = 0; l < 3; l++) {
        final ly = by - th * (0.12 + l * 0.27), lw = tw * (1 - l * 0.26), lh = th * 0.38;
        c.drawPath(
            Path()
              ..moveTo(x, ly - lh)
              ..lineTo(x + lw, ly)
              ..lineTo(x - lw, ly)
              ..close(),
            fill(dark));
        if (snow) {
          c.drawPath(
              Path()
                ..moveTo(x, ly - lh)
                ..lineTo(x + lw * 0.45, ly - lh * 0.5)
                ..lineTo(x - lw * 0.5, ly - lh * 0.45)
                ..close(),
              fill(cap));
        }
      }
      rect(x - 1, by - th * 0.14, 2, th * 0.16, tod(mix(col, const Color(0xFF3A2414), 0.7)));
      x += hh * gap * (0.7 + 0.7 * r(i, salt + 2));
      i++;
    }
  }

  /// Лиственные деревья: комья крон.
  void broad(double base, double hh, Color col, {int salt = 9, double gap = 0.9}) {
    final light = tod(mix(col, const Color(0xFFFFF0A0), 0.18)), dark = tod(col), trunk = tod(const Color(0xFF4A3220));
    var x = hh * 0.2;
    var i = 0;
    while (x < w + hh) {
      final k = 0.75 + 0.45 * r(i, salt), th = hh * k;
      rect(x - th * 0.05, base - th * 0.42, math.max(2, th * 0.1), th * 0.44, trunk);
      for (final (dx, dy, s) in const [(-0.22, -0.55, 0.26), (0.22, -0.55, 0.27), (0.0, -0.72, 0.3), (0.0, -0.5, 0.28)]) {
        c.drawCircle(Offset(x + dx * th, base + dy * th), s * th, fill(dark));
      }
      c.drawCircle(Offset(x - th * 0.1, base - th * 0.8), th * 0.16, fill(light));
      c.drawCircle(Offset(x - th * 0.28, base - th * 0.62), th * 0.11, fill(light));
      x += hh * gap * (0.6 + 0.8 * r(i, salt + 2));
      i++;
    }
  }

  /// Городская линия: дома, башни, окна светятся ночью.
  void town(double base, double hh, Color wall, Color roof, {int salt = 13, bool towers = true}) {
    var x = -4.0;
    var i = 0;
    while (x < w) {
      final ww = hh * (0.5 + 0.5 * r(i, salt)), th = hh * (0.45 + 0.4 * r(i, salt + 1));
      final tower = towers && i % 5 == 2;
      final bw = tower ? ww * 0.5 : ww, bh = tower ? hh * 1.35 : th;
      final wc = tod(mix(wall, const Color(0xFF000000), 0.12 * r(i, salt + 2)));
      rect(x, base - bh, bw, bh, wc);
      final rc = tod(mix(roof, const Color(0xFF402020), 0.4 * r(i, salt + 3)));
      c.drawPath(
          Path()
            ..moveTo(x - 2, base - bh)
            ..lineTo(x + bw / 2, base - bh - (tower ? hh * 0.4 : hh * 0.3))
            ..lineTo(x + bw + 2, base - bh)
            ..close(),
          fill(rc));
      if (season == 3) {
        final rh = tower ? hh * 0.4 : hh * 0.3;
        c.drawPath(
            Path()
              ..moveTo(x + bw * 0.12, base - bh - rh * 0.24)
              ..lineTo(x + bw / 2, base - bh - rh - 1)
              ..lineTo(x + bw * 0.88, base - bh - rh * 0.24)
              ..lineTo(x + bw * 0.70, base - bh - rh * 0.42)
              ..lineTo(x + bw * 0.52, base - bh - rh * 0.16)
              ..lineTo(x + bw * 0.34, base - bh - rh * 0.44)
              ..close(),
            fill(tod(const Color(0xFFEAF2FC))));
      }
      for (var wy = base - bh + 4; wy < base - 5; wy += 7) {
        for (var wx = x + 3; wx < x + bw - 3; wx += 6) {
          final on = r((wx * 7 + wy * 13).round(), salt) > (phase == 0 ? 0.9 : 0.45);
          rect(wx, wy, 2, 3, on ? const Color(0xFFFFD27A) : tod(const Color(0xFF3A3040)));
        }
      }
      x += bw + 1;
      i++;
    }
  }

  void castle(double cx, double base, double hh, Color stone, Color roof) {
    void tower(double x, double tw, double th) {
      rect(x - tw / 2, base - th, tw, th, tod(stone));
      rect(x + tw * 0.15, base - th, tw * 0.35, th, tod(mix(stone, const Color(0xFF000000), 0.18)));
      c.drawPath(
          Path()
            ..moveTo(x - tw * 0.7, base - th)
            ..lineTo(x, base - th - tw * 1.5)
            ..lineTo(x + tw * 0.7, base - th)
            ..close(),
          fill(tod(season == 3 ? mix(roof, const Color(0xFFEAF2FC), 0.55) : roof)));
      rect(x - 1, base - th + 5, 2, 4, phase == 0 ? tod(const Color(0xFF30283A)) : const Color(0xFFFFD27A));
    }

    rect(cx - hh * 0.5, base - hh * 0.45, hh, hh * 0.45, tod(stone));
    for (var i = 0; i < 9; i += 2) {
      rect(cx - hh * 0.5 + i * hh / 9, base - hh * 0.5, hh / 9, hh * 0.06, tod(stone));
    }
    tower(cx - hh * 0.5, hh * 0.16, hh * 0.7);
    tower(cx + hh * 0.5, hh * 0.16, hh * 0.66);
    tower(cx - hh * 0.18, hh * 0.18, hh * 0.95);
    tower(cx + hh * 0.2, hh * 0.2, hh * 1.1);
    rect(cx - hh * 0.05, base - hh * 0.2, hh * 0.12, hh * 0.2, tod(const Color(0xFF241C20)));
  }

  /// Дымка у горизонта.
  void mist(double y, double hh, Color col, double alpha) {
    for (var i = 0; i < 6; i++) {
      final k = 1 - (i - 2.5).abs() / 3;
      rect(0, y - hh / 2 + i * hh / 6, w, hh / 6 + 1, col.withValues(alpha: alpha * k));
    }
  }

  // ------------------------------------------------------------------ земля

  /// Площадка боя: полосы земли, которые к низу становятся ближе, и пучки травы/камни.
  void ground(Color far, Color near, {Color? tuft, int salt = 21, double density = 1, bool blades = true}) {
    bands(hy, h, [tod(far), tod(near)], steps: 8);
    final t = tuft ?? mix(near, const Color(0xFFFFFFFF), 0.18);
    final n = (70 * density).round();
    for (var i = 0; i < n; i++) {
      final k = r(i, salt);
      final y = hy + (h - hy) * (0.04 + 0.94 * k * k);
      final x = (r(i, salt + 1) * w).floorToDouble();
      final s = 1 + (y - hy) / (h - hy) * 2.2;
      final col = tod(r(i, salt + 2) > 0.5 ? t : mix(near, const Color(0xFF000000), 0.2));
      if (blades) {
        for (var b = -1; b <= 1; b++) {
          c.drawLine(Offset(x + b * s, y), Offset(x + b * s * 1.7, y - s * (b == 0 ? 2.4 : 1.7)), fill(col)..strokeWidth = 1);
        }
      } else {
        c.drawOval(Rect.fromCenter(center: Offset(x, y), width: s * 3, height: s * 1.3), fill(col));
      }
    }
  }

  /// Тропинка от горизонта к зрителю.
  void path(Color col, {double topX = 0.52, double topW = 0.03, double botX = 0.42, double botW = 0.42}) {
    c.drawPath(
        Path()
          ..moveTo(w * (topX - topW / 2), hy)
          ..lineTo(w * (topX + topW / 2), hy)
          ..lineTo(w * (botX + botW / 2), h)
          ..lineTo(w * (botX - botW / 2), h)
          ..close(),
        fill(tod(col)));
    for (var i = 0; i < 26; i++) {
      final k = r(i, 31), y = hy + (h - hy) * k;
      final cx = w * (topX + (botX - topX) * k), ww = w * (topW + (botW - topW) * k) * 0.9;
      c.drawOval(Rect.fromCenter(center: Offset(cx + (r(i, 32) - 0.5) * ww, y), width: 2 + 4 * k, height: 1 + 1.5 * k),
          fill(tod(mix(col, const Color(0xFF000000), 0.18))));
    }
  }

  /// Каменный или деревянный пол с перспективой.
  void floor(Color a, Color b, {bool planks = false}) {
    bands(hy, h, [tod(a), tod(mix(a, b, 0.5))], steps: 6);
    final line = fill(tod(mix(mix(a, b, 0.5), const Color(0xFF000000), 0.2)))..strokeWidth = 1;
    final vx = w * 0.5, vy = hy - h * 0.55;
    for (var i = -9; i <= 9; i++) {
      final bx = vx + i * w * 0.16;
      final k = (hy - vy) / (h - vy);
      c.drawLine(Offset(vx + (bx - vx) * k, hy), Offset(bx, h), line);
    }
    if (!planks) {
      var y = hy + 3.0, st = 5.0;
      while (y < h) {
        c.drawLine(Offset(0, y.floorToDouble()), Offset(w, y.floorToDouble()), line);
        y += st;
        st *= 1.6;
      }
    }
  }

  void vignette([double a = 0.35]) {
    vgrad(Rect.fromLTWH(0, h * 0.72, w, h * 0.28), [const Color(0x00000000), Color.fromRGBO(0, 0, 0, a)]);
  }

  // ------------------------------------------------------------------ отдельные предметы

  void pillar(double x, double ww, Color col, {double top = 0, double? base}) {
    final b = base ?? hy + (h - hy) * 0.08;
    rect(x - ww / 2, top, ww, b - top, tod(col));
    rect(x - ww / 2, top, ww * 0.25, b - top, tod(mix(col, const Color(0xFFFFFFFF), 0.18)));
    rect(x + ww * 0.22, top, ww * 0.28, b - top, tod(mix(col, const Color(0xFF000000), 0.25)));
    rect(x - ww * 0.75, b - 4, ww * 1.5, 5, tod(mix(col, const Color(0xFF000000), 0.12)));
    if (top > 2) rect(x - ww * 0.75, top, ww * 1.5, 4, tod(mix(col, const Color(0xFFFFFFFF), 0.1)));
  }

  void window(double x, double y, double ww, double hh, {Color? light}) {
    final l = light ?? (phase == 2 ? const Color(0xFF20306A) : phase == 1 ? const Color(0xFFFFB070) : const Color(0xFFBCE0FF));
    rect(x - 2, y - 2, ww + 4, hh + 4, const Color(0xFF2A1C18));
    c.drawOval(Rect.fromLTWH(x, y - ww * 0.35, ww, ww * 0.8), fill(l));
    rect(x, y, ww, hh, l);
    rect(x + ww / 2 - 0.5, y - ww * 0.3, 1, hh + ww * 0.3, const Color(0xFF2A1C18));
    rect(x, y + hh * 0.45, ww, 1, const Color(0xFF2A1C18));
    // свет на полу
    c.drawPath(
        Path()
          ..moveTo(x, hy + 2)
          ..lineTo(x + ww, hy + 2)
          ..lineTo(x + ww * 1.9, hy + (h - hy) * 0.5)
          ..lineTo(x + ww * 0.4, hy + (h - hy) * 0.5)
          ..close(),
        fill(l.withValues(alpha: 0.13)));
  }

  void torch(double x, double y) {
    rect(x - 1, y, 2, 7, const Color(0xFF5A3A20));
    for (final (rr, a) in const [(14.0, 0.07), (9.0, 0.12), (5.0, 0.25)]) {
      c.drawCircle(Offset(x, y - 2), rr, fill(Color.fromRGBO(255, 160, 60, a)));
    }
    c.drawOval(Rect.fromCenter(center: Offset(x, y - 2), width: 4, height: 7), fill(const Color(0xFFFFB040)));
    c.drawOval(Rect.fromCenter(center: Offset(x, y - 1), width: 2, height: 4), fill(const Color(0xFFFFF0B0)));
  }

  void banner(double x, double y, double ww, double hh, Color col) {
    rect(x, y, ww, hh, tod(col));
    c.drawPath(
        Path()
          ..moveTo(x, y + hh)
          ..lineTo(x + ww / 2, y + hh + ww * 0.6)
          ..lineTo(x + ww, y + hh)
          ..close(),
        fill(tod(col)));
    rect(x + ww * 0.42, y + hh * 0.2, ww * 0.16, hh * 0.6, tod(const Color(0xFFE8C870)));
    rect(x + ww * 0.25, y + hh * 0.4, ww * 0.5, hh * 0.12, tod(const Color(0xFFE8C870)));
  }

  /// Стена с кладкой до горизонта.
  void wall(Color col, {double brick = 9}) {
    bands(0, hy + 2, [tod(mix(col, const Color(0xFF000000), 0.35)), tod(col)], steps: 6);
    final line = fill(tod(mix(col, const Color(0xFF000000), 0.28)));
    var row = 0;
    for (var y = 0.0; y < hy; y += brick) {
      rect(0, y, w, 1, line.color);
      for (var x = (row.isEven ? 0.0 : brick); x < w; x += brick * 2) {
        rect(x, y, 1, brick, line.color);
      }
      row++;
    }
  }

  void stalactites(Color col, {int salt = 41, double len = 0.3, bool up = false}) {
    var x = -4.0;
    var i = 0;
    while (x < w) {
      final ww = 8 + 18 * r(i, salt), l = h * len * (0.25 + 0.75 * r(i, salt + 1));
      final p = Path();
      if (up) {
        p
          ..moveTo(x, hy + 4)
          ..lineTo(x + ww / 2, hy + 4 - l * 0.6)
          ..lineTo(x + ww, hy + 4);
      } else {
        p
          ..moveTo(x, 0)
          ..lineTo(x + ww / 2, l)
          ..lineTo(x + ww, 0);
      }
      p.close();
      c.drawPath(p, fill(col));
      x += ww * (0.6 + 0.7 * r(i, salt + 2));
      i++;
    }
  }

  void crystals(Color col, {int salt = 51, int n = 9}) {
    for (var i = 0; i < n; i++) {
      final x = r(i, salt) * w, y = hy + (h - hy) * 0.10 * r(i, salt + 1) + 2, hh = h * (0.05 + 0.09 * r(i, salt + 2)), ww = hh * 0.32;
      c.drawCircle(Offset(x, y - hh * 0.5), hh * 0.9, fill(col.withValues(alpha: 0.08)));
      c.drawPath(
          Path()
            ..moveTo(x, y - hh)
            ..lineTo(x + ww, y - hh * 0.3)
            ..lineTo(x + ww * 0.6, y)
            ..lineTo(x - ww * 0.6, y)
            ..lineTo(x - ww, y - hh * 0.35)
            ..close(),
          fill(col));
      c.drawPath(
          Path()
            ..moveTo(x, y - hh)
            ..lineTo(x - ww, y - hh * 0.35)
            ..lineTo(x - ww * 0.6, y)
            ..lineTo(x - ww * 0.1, y)
            ..close(),
          fill(mix(col, const Color(0xFFFFFFFF), 0.45)));
    }
  }

  void shelves(Color wood) {
    for (var x = 4.0; x < w; x += 46) {
      rect(x, hy * 0.12, 40, hy * 0.9, tod(wood));
      rect(x + 2, hy * 0.15, 36, hy * 0.84, tod(mix(wood, const Color(0xFF000000), 0.45)));
      for (var s = 0; s < 5; s++) {
        final sy = hy * (0.15 + 0.17 * s);
        var bx = x + 3;
        var i = 0;
        while (bx < x + 36) {
          final k = (x * 3 + s * 17 + i * 5).round();
          final bw = 2 + (r(k, 61) * 3).floorToDouble(), bh = hy * (0.09 + 0.055 * r(k, 62));
          const cols = [Color(0xFF8A2E2E), Color(0xFF2E5A8A), Color(0xFF3A7A4A), Color(0xFFB08A3A), Color(0xFF6A4A8A), Color(0xFFC8B890)];
          if (r(k, 63) > 0.12) rect(bx, sy + hy * 0.16 - bh, bw, bh, tod(cols[(r(k, 64) * 5.99).floor()]));
          bx += bw + 1;
          i++;
        }
        rect(x + 2, sy + hy * 0.16, 36, 2, tod(wood));
      }
    }
  }

  void ruinsColumns(Color col) {
    for (var i = 0; i < 7; i++) {
      final x = w * (0.06 + 0.15 * i) + r(i, 71) * 14;
      final broken = r(i, 72) > 0.45;
      pillar(x, 10 + 6 * r(i, 73), col, top: broken ? hy * (0.35 + 0.4 * r(i, 74)) : hy * 0.06);
    }
  }

  void deadTrees({int salt = 81, int n = 6, Color col = const Color(0xFF2A1A1E)}) {
    final p = fill(tod(col))..strokeWidth = 2;
    for (var i = 0; i < n; i++) {
      final x = r(i, salt) * w, b = hy + 4 + r(i, salt + 1) * (h - hy) * 0.06, hh = h * (0.12 + 0.12 * r(i, salt + 2));
      c.drawLine(Offset(x, b), Offset(x + 2, b - hh), p..strokeWidth = 3);
      for (var k = 0; k < 4; k++) {
        final y = b - hh * (0.4 + 0.18 * k), s = (k.isEven ? 1 : -1) * hh * (0.32 - 0.05 * k);
        c.drawLine(Offset(x + 1, y), Offset(x + 1 + s, y - hh * 0.2), p..strokeWidth = 1.5);
        c.drawLine(Offset(x + 1 + s * 0.6, y - hh * 0.12), Offset(x + 1 + s * 0.8, y - hh * 0.32), p..strokeWidth = 1);
      }
    }
  }

  void dunes() {
    for (var k = 0; k < 3; k++) {
      final base = hy + (k - 1) * h * 0.02, amp = h * (0.10 - 0.025 * k);
      hills(base, amp, [const Color(0xFFE8C080), const Color(0xFFDDA860), const Color(0xFFCB9450)][k], salt: 91 + k, len: 70 - 14.0 * k);
    }
  }

  void sea() {
    bands(hy, h, [tod(const Color(0xFF3A6AA8)), tod(const Color(0xFF16305A))], steps: 9);
    for (var i = 0; i < 80; i++) {
      final k = r(i, 101), y = hy + (h - hy) * k;
      rect(r(i, 102) * w, y.floorToDouble(), 4 + 18 * k * r(i, 103), 1, Color.fromRGBO(200, 230, 255, phase == 2 ? 0.16 : 0.34));
    }
  }

  void deck() {
    final y = h * 0.62;
    rect(0, y - h * 0.09, w, 3, tod(const Color(0xFF6A4428)));
    for (var x = 6.0; x < w; x += 26) {
      rect(x, y - h * 0.09, 4, h * 0.10, tod(const Color(0xFF5A3820)));
    }
    bands(y, h, [tod(const Color(0xFF9A6A3E)), tod(const Color(0xFF6E4626))], steps: 5);
    final line = fill(tod(const Color(0xFF4A2E18)))..strokeWidth = 1;
    for (var i = -12; i <= 12; i++) {
      c.drawLine(Offset(w * 0.5 + i * w * 0.07, y), Offset(w * 0.5 + i * w * 0.13, h), line);
    }
    // мачта с парусом
    rect(w * 0.86, 0, 6, y, tod(const Color(0xFF5A3A22)));
    c.drawPath(
        Path()
          ..moveTo(w * 0.86, h * 0.02)
          ..lineTo(w * 0.70, h * 0.40)
          ..lineTo(w * 0.86, h * 0.44)
          ..close(),
        fill(tod(const Color(0xFFE8DCC0))));
  }

  void clouds2(double y, Color col, {int salt = 111, double s = 0.09}) {
    for (var i = 0; i < 14; i++) {
      cloud(w * (i / 13), y + h * 0.05 * r(i, salt), h * s * (0.7 + 0.6 * r(i, salt + 1)), col);
    }
  }

  // ------------------------------------------------------------------ предметы для интерьеров и улиц

  void barrel(double x, double y, double s0, {Color col = const Color(0xFF8A5A34)}) {
    c.drawOval(Rect.fromCenter(center: Offset(x, y), width: s0 * 1.1, height: s0 * 0.24), fill(const Color(0x40100808)));
    c.drawOval(Rect.fromCenter(center: Offset(x, y - s0 * 0.5), width: s0 * 0.86, height: s0 * 1.02), fill(tod(col)));
    rect(x - s0 * 0.38, y - s0 * 0.92, s0 * 0.76, s0 * 0.88, tod(col));
    rect(x + s0 * 0.12, y - s0 * 0.92, s0 * 0.26, s0 * 0.9, tod(mix(col, const Color(0xFF000000), 0.25)));
    rect(x - s0 * 0.30, y - s0 * 0.88, s0 * 0.10, s0 * 0.82, tod(mix(col, const Color(0xFFFFE0A0), 0.25)));
    for (final k in const [0.80, 0.24]) {
      rect(x - s0 * 0.42, y - s0 * k, s0 * 0.84, math.max(1, s0 * 0.09), tod(const Color(0xFF4A4650)));
    }
  }

  void crate(double x, double y, double s0, {Color col = const Color(0xFFA87844)}) {
    rect(x - s0 / 2, y - s0, s0, s0, tod(col));
    final d = tod(mix(col, const Color(0xFF000000), 0.34));
    final l = tod(mix(col, const Color(0xFFFFE8B0), 0.3));
    rect(x - s0 / 2, y - s0, s0, 2, l);
    rect(x - s0 / 2, y - 2, s0, 2, d);
    rect(x - s0 / 2, y - s0, 2, s0, d);
    rect(x + s0 / 2 - 2, y - s0, 2, s0, d);
    c.drawLine(Offset(x - s0 / 2 + 2, y - 2), Offset(x + s0 / 2 - 2, y - s0 + 2), fill(d)..strokeWidth = 2);
    rect(x - s0 / 2, y - s0 * 0.52, s0, 1, d);
  }

  void lantern(double x, double y, double s0, {double rope = 0}) {
    if (rope > 0) rect(x, y - rope, 1, rope, const Color(0xFF2A2020));
    for (final (rr, a) in const [(5.0, 0.05), (3.4, 0.08), (2.0, 0.14)]) {
      c.drawCircle(Offset(x, y + s0 * 0.5), rr * s0, fill(Color.fromRGBO(255, 190, 90, a)));
    }
    rect(x - s0 * 0.4, y, s0 * 0.8, s0, const Color(0xFFFFD070));
    rect(x - s0 * 0.5, y - 1, s0, 2, const Color(0xFF4A3A2A));
    rect(x - s0 * 0.5, y + s0, s0, 1, const Color(0xFF4A3A2A));
  }

  /// Деревянная стена: брёвна и столбы.
  void logWall(Color col) {
    var y = 0.0;
    var i = 0;
    while (y < hy) {
      rect(0, y, w, 9, tod(mix(col, const Color(0xFF000000), 0.05 + 0.08 * r(i, 201))));
      rect(0, y + 8, w, 1, tod(mix(col, const Color(0xFF000000), 0.45)));
      rect(0, y, w, 1, tod(mix(col, const Color(0xFFFFE0B0), 0.16)));
      for (var k = 0; k < 3; k++) {
        rect((r(i * 3 + k, 202) * w).floorToDouble(), y + 3, 7, 1, tod(mix(col, const Color(0xFF000000), 0.3)));
      }
      y += 9;
      i++;
    }
  }

  /// Дом южного города: плоская крыша, арка, навес.
  void adobe(double x, double base, double ww, double hh, Color col, {bool dome = false, Color? awning}) {
    final body = tod(col), dark = tod(mix(col, const Color(0xFF503020), 0.32)), light = tod(mix(col, const Color(0xFFFFFFFF), 0.3));
    if (dome) {
      c.drawOval(Rect.fromCenter(center: Offset(x + ww / 2, base - hh), width: ww * 0.86, height: ww * 0.8), fill(tod(const Color(0xFF3A8A9A))));
      c.drawOval(Rect.fromCenter(center: Offset(x + ww * 0.40, base - hh - ww * 0.12), width: ww * 0.24, height: ww * 0.34), fill(tod(const Color(0xFF7AC4C8))));
      rect(x + ww / 2 - 1, base - hh - ww * 0.56, 2, ww * 0.18, tod(const Color(0xFFF0C860)));
    }
    rect(x, base - hh, ww, hh, body);
    rect(x + ww * 0.74, base - hh, ww * 0.26, hh, dark);
    rect(x - 1, base - hh - 2, ww + 2, 3, light);
    for (var k = 0.0; k < ww; k += 7) {
      rect(x + k, base - hh + 5, 3, 1, dark); // концы балок
    }
    final n = math.max(1, (ww / 16).floor());
    for (var i = 0; i < n; i++) {
      final wx = x + ww * (i + 0.5) / n;
      rect(wx - 2, base - hh * 0.72, 4, 6, phase == 0 ? tod(const Color(0xFF4A3028)) : const Color(0xFFFFD27A));
    }
    rect(x + ww * 0.36, base - hh * 0.34, ww * 0.2, hh * 0.34, tod(const Color(0xFF3A2420)));
    if (awning != null) {
      for (var i = 0; i < 6; i++) {
        rect(x + ww * (0.12 + 0.12 * i), base - hh * 0.44, ww * 0.12 + 1, hh * 0.13, tod(i.isEven ? awning : const Color(0xFFF4E8D0)));
      }
    }
  }

  void ship(double x, double y, double s0, Color sail) {
    final hull = tod(const Color(0xFF6A4028));
    for (final (mx, mh, sw) in const [(-0.30, 1.05, 0.40), (0.12, 1.30, 0.50)]) {
      rect(x + mx * s0, y - mh * s0, 2, mh * s0, tod(const Color(0xFF4A3020)));
      for (final (a, b2) in [(0.95, 0.62), (0.58, 0.24)]) {
        c.drawPath(
            Path()
              ..moveTo(x + (mx - sw * 0.5) * s0, y - mh * a * s0)
              ..lineTo(x + (mx + sw * 0.5) * s0, y - mh * a * s0)
              ..quadraticBezierTo(x + (mx + sw * 0.72) * s0, y - mh * (a + b2) / 2 * s0, x + (mx + sw * 0.5) * s0, y - mh * b2 * s0)
              ..lineTo(x + (mx - sw * 0.5) * s0, y - mh * b2 * s0)
              ..close(),
            fill(tod(sail)));
      }
      rect(x + mx * s0, y - mh * s0 - 4, 7, 3, tod(const Color(0xFFC83A3A)));
    }
    c.drawPath(
        Path()
          ..moveTo(x - s0 * 0.78, y - s0 * 0.22)
          ..lineTo(x + s0 * 0.86, y - s0 * 0.28)
          ..lineTo(x + s0 * 0.58, y + s0 * 0.10)
          ..lineTo(x - s0 * 0.56, y + s0 * 0.10)
          ..close(),
        fill(hull));
    rect(x - s0 * 0.70, y - s0 * 0.13, s0 * 1.42, 2, tod(const Color(0xFFD8A860)));
  }

  /// Свод на колоннах с факелами — коридоры лабиринта.
  void archway(Color stone) {
    wall(stone, brick: 8);
    final dark = mix(stone, const Color(0xFF000000), 0.72);
    for (var i = 0; i < 5; i++) {
      final x = w * (0.10 + 0.20 * i), aw = w * 0.10, top = hy * 0.30;
      c.drawPath(
          Path()
            ..moveTo(x - aw / 2, hy)
            ..lineTo(x - aw / 2, top + aw * 0.4)
            ..quadraticBezierTo(x, top - aw * 0.34, x + aw / 2, top + aw * 0.4)
            ..lineTo(x + aw / 2, hy)
            ..close(),
          fill(dark));
      rect(x - aw * 0.32, hy * 0.62, aw * 0.64, hy * 0.38, mix(dark, const Color(0xFF000000), 0.4));
    }
    for (var i = 0; i < 6; i++) {
      pillar(w * (0.20 * i), 9, stone);
    }
  }

  // ------------------------------------------------------------------ сцены

  void paint() {
    switch (kind) {
      case 'forest':
        sky(const [Color(0xFF6AA8D8), Color(0xFFA8D8D0), Color(0xFFE0F0C8)]);
        clouds(4);
        hills(hy - h * 0.10, h * 0.10, const Color(0xFF7AA890), salt: 2, len: 80);
        pines(hy - h * 0.02, h * 0.26, const Color(0xFF3E7A62), salt: 7, gap: 0.42);
        mist(hy - h * 0.08, h * 0.16, tod(const Color(0xFFD8F0E0)), 0.25);
        pines(hy + 3, h * 0.38, const Color(0xFF1F4A34), salt: 17, gap: 0.5, snow: season == 3);
        ground(leaf(const Color(0xFF3E7038)), leaf(const Color(0xFF2C5228)), tuft: leaf(const Color(0xFF6AA848)), density: 1.5);
      case 'deepforest':
        sky(const [Color(0xFF2A5A50), Color(0xFF4A8A68), Color(0xFF9AC88A)], sun: false);
        pines(hy - h * 0.02, h * 0.42, const Color(0xFF2E6A50), salt: 27, gap: 0.36);
        mist(hy - h * 0.1, h * 0.22, tod(const Color(0xFFB8E8C0)), 0.2);
        for (var i = 0; i < 7; i++) {
          final x = w * (0.04 + 0.155 * i) + 10 * r(i, 28), ww = 9 + 9 * r(i, 29);
          rect(x, 0, ww, hy + 6, tod(const Color(0xFF2A2018)));
          rect(x, 0, ww * 0.3, hy + 6, tod(const Color(0xFF4A3A28)));
          c.drawOval(Rect.fromLTWH(x - ww * 0.5, hy, ww * 2, 9), fill(tod(const Color(0xFF1E3A1E))));
        }
        broad(hy * 0.42, h * 0.3, const Color(0xFF16402A), salt: 30, gap: 0.45);
        ground(const Color(0xFF2E5A34), const Color(0xFF1C3A22), tuft: const Color(0xFF5A9A4A), density: 1.8);
      case 'field' || 'village':
        sky(const [Color(0xFF5AA0E8), Color(0xFF9AD0F0), Color(0xFFE8F4E0)]);
        clouds(6);
        ridge(hy - h * 0.05, h * 0.16, const Color(0xFF8AA8C8), salt: 4, step: 22, jag: 0.6);
        hills(hy, h * 0.10, leaf(const Color(0xFF7EB45E)), salt: 3, len: 90);
        if (kind == 'village') town(hy - h * 0.01, h * 0.10, const Color(0xFFE8D8B0), const Color(0xFFB0503A), salt: 14, towers: false);
        broad(hy + 2, h * 0.20, leaf(const Color(0xFF3F7A34), tree: true), salt: 9, gap: 1.5);
        ground(leaf(const Color(0xFF74B04E)), leaf(const Color(0xFF4E8A36)), tuft: leaf(const Color(0xFFA8D870)), density: 1.4);
      case 'yard':
        sky(const [Color(0xFF5AA0E8), Color(0xFF9AD0F0), Color(0xFFF0F4E0)]);
        clouds(5);
        hills(hy - h * 0.04, h * 0.10, leaf(const Color(0xFF8AB86A)), salt: 6, len: 100);
        broad(hy, h * 0.26, leaf(const Color(0xFF3F7A34), tree: true), salt: 19, gap: 1.1);
        for (var x = 0.0; x < w; x += 12) {
          rect(x, hy - h * 0.06, 5, h * 0.09, tod(const Color(0xFFB08A5A)));
          rect(x, hy - h * 0.06, 5, 2, tod(const Color(0xFFD8B482)));
        }
        rect(0, hy - h * 0.035, w, 3, tod(const Color(0xFF946C42)));
        ground(leaf(const Color(0xFF7AB452)), leaf(const Color(0xFF568E3A)), tuft: leaf(const Color(0xFFA8D870)));
      case 'road':
        sky(const [Color(0xFF6AA8E0), Color(0xFFB8D8E8), Color(0xFFF4E8C8)]);
        clouds(5);
        ridge(hy - h * 0.04, h * 0.18, const Color(0xFF8A9AB8), salt: 8, step: 18);
        hills(hy, h * 0.08, leaf(const Color(0xFF8AB062)), salt: 9, len: 70);
        broad(hy + 2, h * 0.16, leaf(const Color(0xFF4A8038), tree: true), salt: 29, gap: 2.0);
        ground(leaf(const Color(0xFF86B055)), leaf(const Color(0xFF5E8A3E)), tuft: leaf(const Color(0xFFB0D878)));
        path(const Color(0xFFC8A468));
      case 'city' || 'roa':
        sky(const [Color(0xFF6A9AD8), Color(0xFFB0CCE0), Color(0xFFF4E4C4)]);
        clouds(4);
        castle(w * 0.74, hy, h * 0.30, const Color(0xFF9AA0B4), const Color(0xFF4A5A8A));
        town(hy, h * 0.17, const Color(0xFFD8C4A0), const Color(0xFFA85038), salt: 15);
        town(hy + 4, h * 0.24, const Color(0xFFC4A882), const Color(0xFF8A3E30), salt: 25, towers: false);
        floor(season == 3 ? const Color(0xFFE2EAF4) : const Color(0xFFB0A088), season == 3 ? const Color(0xFFB4C2D8) : const Color(0xFF8A7A64));
      case 'manor':
        wall(const Color(0xFF6A4848), brick: 14);
        rect(0, hy * 0.72, w, hy * 0.3, tod(const Color(0xFF4A2C28)));
        for (var x = 0.0; x < w; x += 22) {
          rect(x + 2, hy * 0.76, 18, hy * 0.2, tod(const Color(0xFF5E3A32)));
        }
        for (var i = 0; i < 4; i++) {
          window(w * (0.10 + 0.25 * i), hy * 0.18, w * 0.05, hy * 0.42);
          banner(w * (0.215 + 0.25 * i), hy * 0.1, w * 0.035, hy * 0.42, const Color(0xFF8A2430));
        }
        floor(const Color(0xFF7A4A34), const Color(0xFF4A2A20), planks: true);
        path(const Color(0xFF8A2430), topX: 0.5, topW: 0.10, botX: 0.5, botW: 0.5);
      case 'house':
        wall(const Color(0xFF8A6A48), brick: 16);
        for (var x = 0.0; x < w; x += w / 5) {
          rect(x, 0, 6, hy, const Color(0xFF4A3018));
        }
        rect(0, 0, w, 6, const Color(0xFF4A3018));
        window(w * 0.24, hy * 0.25, w * 0.09, hy * 0.4);
        window(w * 0.64, hy * 0.25, w * 0.09, hy * 0.4);
        rect(w * 0.44, hy * 0.42, w * 0.12, hy * 0.6, const Color(0xFF5A4A44));
        rect(w * 0.46, hy * 0.62, w * 0.08, hy * 0.4, const Color(0xFF1A1010));
        for (final (rr, a) in const [(40.0, 0.06), (26.0, 0.1), (14.0, 0.18)]) {
          c.drawCircle(Offset(w * 0.5, hy * 0.92), rr, fill(Color.fromRGBO(255, 150, 60, a)));
        }
        c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, hy * 0.94), width: 12, height: 14), fill(const Color(0xFFFF9A30)));
        c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, hy * 0.97), width: 6, height: 8), fill(const Color(0xFFFFE890)));
        floor(const Color(0xFF8A5E3A), const Color(0xFF5A3A22), planks: true);
      case 'cave':
        bands(0, hy + 2, const [Color(0xFF0C0A14), Color(0xFF241E30), Color(0xFF3A3046)]);
        ridge(hy - h * 0.02, h * 0.24, const Color(0xFF1E1828), salt: 33, step: 12);
        crystals(const Color(0xFF6AB0E8), n: 7);
        stalactites(const Color(0xFF120E1A));
        torch(w * 0.18, hy * 0.62);
        torch(w * 0.80, hy * 0.58);
        ground(const Color(0xFF4A4054), const Color(0xFF2A2432), tuft: const Color(0xFF6A5E76), blades: false);
      case 'ruins':
        bands(0, hy + 2, const [Color(0xFF101820), Color(0xFF22343A), Color(0xFF3E5A54)]);
        starField(30);
        ridge(hy, h * 0.14, const Color(0xFF1C2C30), salt: 35, step: 16);
        ruinsColumns(const Color(0xFF6A7A74));
        mist(hy - h * 0.03, h * 0.14, const Color(0xFF9AD0C0), 0.16);
        floor(const Color(0xFF50605A), const Color(0xFF2E3A36));
      case 'waste':
        sky(const [Color(0xFF4A2040), Color(0xFFA04848), Color(0xFFF0A060)], sunX: 0.3, sunY: 0.55);
        ridge(hy - h * 0.02, h * 0.26, const Color(0xFF6A3A48), salt: 37, step: 15, jag: 1.4);
        ridge(hy + h * 0.01, h * 0.12, const Color(0xFF4A2838), salt: 38, step: 11, jag: 1.4);
        deadTrees();
        ground(const Color(0xFF8A5040), const Color(0xFF5A3230), tuft: const Color(0xFFB07050), blades: false);
      case 'demon':
        sky(const [Color(0xFF2A1840), Color(0xFF6A3068), Color(0xFFD87070)], sunX: 0.22);
        ridge(hy - h * 0.02, h * 0.28, const Color(0xFF3A2048), salt: 39, step: 13, jag: 1.6);
        castle(w * 0.62, hy, h * 0.34, const Color(0xFF3A3048), const Color(0xFF7A2A3A));
        deadTrees(salt: 85);
        ground(const Color(0xFF6A4050), const Color(0xFF3E2636), tuft: const Color(0xFF9A5A68), blades: false);
      case 'desert':
        sky(const [Color(0xFF4A98E8), Color(0xFF9AD0F0), Color(0xFFFFEAB8)], sunY: 0.25);
        ridge(hy - h * 0.05, h * 0.14, const Color(0xFFD0A070), salt: 45, step: 24, jag: 0.7);
        dunes();
        ground(const Color(0xFFDDB068), const Color(0xFFB88440), tuft: const Color(0xFFF0D090), blades: false, density: 0.8);
      case 'sea':
        sky(const [Color(0xFF4A8AD0), Color(0xFF9AC8E8), Color(0xFFE0F0F0)]);
        clouds(7);
        sea();
        deck();
      case 'snow':
        sky(const [Color(0xFF7AA0D0), Color(0xFFB8D0E8), Color(0xFFF0F4FA)]);
        clouds(4, alpha: 0.6);
        ridge(hy - h * 0.02, h * 0.30, const Color(0xFF7A90B8), salt: 47, step: 20, snow: true, jag: 1.2);
        pines(hy + 3, h * 0.30, const Color(0xFF2E5A5A), salt: 48, gap: 0.6, snow: true);
        ground(const Color(0xFFE4ECF8), const Color(0xFFB8C8E0), tuft: const Color(0xFFFFFFFF), blades: false, density: 0.8);
      case 'ice':
        bands(0, hy + 2, const [Color(0xFF081428), Color(0xFF1C3E6A), Color(0xFF4A8AC0)]);
        ridge(hy, h * 0.24, const Color(0xFF24508A), salt: 53, step: 13);
        stalactites(const Color(0xFF7AB8E8), salt: 54, len: 0.26);
        crystals(const Color(0xFF9AE0FF), n: 12, salt: 55);
        floor(const Color(0xFF8AC0E8), const Color(0xFF4A80B8));
      case 'academy':
        wall(const Color(0xFF4A3A60), brick: 12);
        shelves(const Color(0xFF6A4428));
        window(w * 0.47, hy * 0.18, w * 0.07, hy * 0.5);
        floor(const Color(0xFF7A5438), const Color(0xFF4A3020), planks: true);
      case 'canyon':
        sky(const [Color(0xFF6A3A50), Color(0xFFD0705A), Color(0xFFFFC890)], sunX: 0.5, sunY: 0.5);
        ridge(hy - h * 0.02, h * 0.42, const Color(0xFFA85A48), salt: 57, step: 26, jag: 1.8);
        ridge(hy + h * 0.02, h * 0.24, const Color(0xFF7A3A34), salt: 58, step: 18, jag: 1.8);
        for (final left in [true, false]) {
          final p = Path()..moveTo(left ? 0 : w, 0);
          for (var i = 0; i <= 8; i++) {
            final y = (hy + h * 0.06) * i / 8, d = w * (0.16 - 0.07 * i / 8 + 0.04 * r(i, left ? 59 : 60));
            p.lineTo(left ? d : w - d, y);
          }
          p
            ..lineTo(left ? 0 : w, hy + h * 0.06)
            ..close();
          c.drawPath(p, fill(tod(const Color(0xFF5A2A2A))));
        }
        ground(const Color(0xFFB06A4A), const Color(0xFF7A4434), tuft: const Color(0xFFD89068), blades: false);
      case 'sky':
        sky(const [Color(0xFF2A6AC8), Color(0xFF7AB8F0), Color(0xFFE8F4FF)]);
        clouds2(hy + h * 0.02, tod(const Color(0xFFE0ECF8)), s: 0.08);
        castle(w * 0.3, hy - h * 0.02, h * 0.3, const Color(0xFFE8E4F0), const Color(0xFF5A6AA8));
        clouds2(hy + h * 0.10, tod(const Color(0xFFFFFFFF)), salt: 115);
        floor(const Color(0xFFD8D8E8), const Color(0xFFA0A4C0));
      case 'night':
        bands(0, h, const [Color(0xFF04061A), Color(0xFF0E1638), Color(0xFF242A54)], steps: 18);
        for (var i = 0; i < 140; i++) {
          final x = (r(i, 121) * w).floorToDouble(), y = (r(i, 122) * h * 0.8).floorToDouble();
          rect(x, y, r(i, 123) > 0.9 ? 2 : 1, r(i, 123) > 0.9 ? 2 : 1, Color.fromRGBO(255, 250, 230, 0.3 + 0.7 * r(i, 124)));
        }
        // две луны-близнеца
        for (final (x, y, rr, col) in [(0.68, 0.22, 0.07, const Color(0xFFF0E8C8)), (0.79, 0.31, 0.045, const Color(0xFFA8C8F0))]) {
          final o = Offset(w * x, h * y);
          for (var i = 3; i >= 1; i--) {
            c.drawCircle(o, h * rr * (1 + i * 0.5), fill(col.withValues(alpha: 0.06)));
          }
          c.drawCircle(o, h * rr, fill(col));
          c.drawCircle(o + Offset(-h * rr * 0.3, h * rr * 0.2), h * rr * 0.22, fill(mix(col, const Color(0xFF000000), 0.12)));
        }
        hills(h * 0.86, h * 0.12, const Color(0xFF16203A), salt: 125, len: 90);
        hills(h * 0.95, h * 0.10, const Color(0xFF0C1226), salt: 126, len: 60);
      case 'void':
        // пустота между жизнями: тьма, далёкие огни и водоворот света
        bands(0, h, const [Color(0xFF020208), Color(0xFF0A0818), Color(0xFF14102A)], steps: 12);
        for (var i = 0; i < 90; i++) {
          final a = i * 0.42, rad = h * (0.04 + 0.0085 * i);
          final x = w * 0.5 + math.cos(a) * rad * 1.8, y = h * 0.42 + math.sin(a) * rad * 0.62;
          final k = 1 - i / 90;
          rect(x.floorToDouble(), y.floorToDouble(), k > 0.6 ? 2 : 1, k > 0.6 ? 2 : 1,
              Color.lerp(const Color(0xFF6A4AC8), const Color(0xFFFFF0D0), k)!.withValues(alpha: 0.25 + 0.7 * k));
        }
        for (var i = 5; i >= 1; i--) {
          c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.42), width: h * 0.13 * i, height: h * 0.06 * i),
              fill(Color.fromRGBO(190, 170, 255, 0.05 + 0.02 * (5 - i))));
        }
      case 'birth':
        // мир глазами новорождённого: тёплый свет и огромные размытые силуэты
        bands(0, h, const [Color(0xFFFFF2D0), Color(0xFFF6D8A4), Color(0xFFD8A878)], steps: 16);
        for (var i = 7; i >= 1; i--) {
          c.drawCircle(Offset(w * 0.5, h * 0.18), h * 0.09 * i, fill(Color.fromRGBO(255, 252, 232, 0.13)));
        }
        for (final (x, k, col, hair) in const [
          (0.20, 1.0, Color(0xFFB87850), Color(0xFF8A3A28)),
          (0.80, 0.92, Color(0xFFD09A68), Color(0xFFD8A850)),
        ]) {
          final o = Offset(w * x, h * 0.40);
          // несколько слоёв с прозрачностью — «размытый» край
          for (var i = 5; i >= 0; i--) {
            final g = i * h * 0.014;
            c.drawOval(Rect.fromCenter(center: o + Offset(0, h * 0.44), width: h * 0.86 * k + g * 2, height: h * 0.72 * k + g * 2), fill(col.withValues(alpha: 0.16)));
            c.drawOval(Rect.fromCenter(center: o + Offset(0, -h * 0.04), width: h * 0.42 * k + g * 2, height: h * 0.44 * k + g * 2), fill(hair.withValues(alpha: 0.17)));
            c.drawOval(Rect.fromCenter(center: o + Offset(0, h * 0.02), width: h * 0.31 * k + g, height: h * 0.33 * k + g), fill(const Color(0xFFF0C8A0).withValues(alpha: 0.15)));
          }
        }
        for (var i = 0; i < 26; i++) {
          rect((r(i, 151) * w).floorToDouble(), (r(i, 152) * h).floorToDouble(), 2, 2, const Color(0x60FFFFF0));
        }
      case 'nursery':
        // детская ночью: луна в окне и две кроватки
        bands(0, hy, const [Color(0xFF1A2040), Color(0xFF242A4E)], steps: 6);
        for (var x = 0.0; x < w; x += w / 9) {
          rect(x, 0, 2, hy, const Color(0xFF1C2244));
        }
        rect(0, 0, w, 5, const Color(0xFF12162C));
        final wx = w * 0.5 - h * 0.17, wy = hy * 0.12, ww = h * 0.34, wh = hy * 0.62;
        rect(wx - 3, wy - 3, ww + 6, wh + 6, const Color(0xFF4A3A3A));
        rect(wx, wy, ww, wh, const Color(0xFF0C1434));
        for (var i = 0; i < 22; i++) {
          rect((wx + r(i, 161) * ww).floorToDouble(), (wy + r(i, 162) * wh).floorToDouble(), 1, 1, const Color(0xC0FFFFF0));
        }
        final moon = Offset(wx + ww * 0.68, wy + wh * 0.34);
        c.drawCircle(moon, h * 0.075, fill(const Color(0x28FFF6D0)));
        c.drawCircle(moon, h * 0.05, fill(const Color(0xFFF6EED0)));
        c.drawCircle(moon + Offset(-h * 0.015, h * 0.008), h * 0.010, fill(const Color(0xFFDCD2B0)));
        rect(wx + ww / 2 - 1, wy, 2, wh, const Color(0xFF4A3A3A));
        rect(wx, wy + wh / 2 - 1, ww, 2, const Color(0xFF4A3A3A));
        floor(const Color(0xFF3A3448), const Color(0xFF282436), planks: true);
        // лунный свет на полу
        final beam = Path()
          ..moveTo(wx + 4, hy)
          ..lineTo(wx + ww - 4, hy)
          ..lineTo(wx + ww + h * 0.14, h)
          ..lineTo(wx - h * 0.14, h)
          ..close();
        c.drawPath(beam, fill(const Color(0x226A8AD8)));
        for (final x in [w * 0.27, w * 0.73]) {
          final bw = h * 0.46, by = h * 0.74;
          rect(x - bw / 2, by - h * 0.17, bw, h * 0.15, const Color(0xFF5A6AA0));
          rect(x - bw / 2, by - h * 0.17, bw, 3, const Color(0xFFB8C4E8));
          for (var b = 0; b <= 8; b++) {
            rect(x - bw / 2 + b * bw / 8 - 1, by - h * 0.20, 2, h * 0.20, const Color(0xFF6A4A38));
          }
          rect(x - bw / 2 - 2, by - h * 0.21, bw + 4, 3, const Color(0xFF7E5A44));
          rect(x - bw / 2 - 2, by - 3, bw + 4, 4, const Color(0xFF4A3228));
        }
      case 'crystal' || 'crystal_broken':
        // дно лабиринта: кристалл размером с дом, внутри — спящая
        bands(0, hy + 2, const [Color(0xFF060A1C), Color(0xFF0E1C40), Color(0xFF1C3A6A)]);
        ridge(hy, h * 0.30, const Color(0xFF0C1832), salt: 141, step: 13, jag: 1.4);
        stalactites(const Color(0xFF070C1E), salt: 142, len: 0.26);
        crystals(const Color(0xFF3A78C8), salt: 143, n: 16);
        final cx = w * 0.5, top = h * 0.03, bot = hy + h * 0.05, cw = h * 0.17;
        for (var i = 6; i >= 1; i--) {
          c.drawOval(Rect.fromCenter(center: Offset(cx, (top + bot) / 2), width: cw * (1.6 + i * 0.62), height: (bot - top) * (0.8 + i * 0.16)),
              fill(const Color(0xFF7AC8FF).withValues(alpha: 0.045)));
        }
        Path poly(List<(double, double)> pts) {
          final p = Path()..moveTo(cx + pts.first.$1 * cw, top + (bot - top) * pts.first.$2);
          for (final (x, y) in pts.skip(1)) {
            p.lineTo(cx + x * cw, top + (bot - top) * y);
          }
          return p..close();
        }
        if (kind == 'crystal') {
          c.drawPath(poly(const [(0, 0), (0.62, 0.2), (0.86, 0.62), (0.52, 1), (-0.52, 1), (-0.86, 0.62), (-0.62, 0.2)]), fill(const Color(0xFF4A9AE0)));
          c.drawPath(poly(const [(0, 0), (0.62, 0.2), (0.86, 0.62), (0.52, 1), (0.30, 1), (0.40, 0.55), (0.24, 0.2)]), fill(const Color(0xFF2E6CB4)));
          c.drawPath(poly(const [(0, 0), (-0.62, 0.2), (-0.86, 0.62), (-0.60, 0.9), (-0.46, 0.5), (-0.30, 0.2)]), fill(const Color(0xFFA8DCFF)));
          c.drawPath(poly(const [(0, 0.05), (0.22, 0.22), (0.38, 0.56), (0.26, 0.97), (-0.26, 0.97), (-0.42, 0.52), (-0.24, 0.22)]), fill(const Color(0xFF6CB8F0)));
          // спящая: золотые волосы, белое платье, сложенные руки
          final fx = cx, fy = top + (bot - top) * 0.34, k = h * 0.010;
          void dot(double x, double y, double ww, double hh, Color col) => rect((fx + x * k).roundToDouble(), (fy + y * k).roundToDouble(), (ww * k).ceilToDouble(), (hh * k).ceilToDouble(), col);
          dot(-3.4, -1, 6.8, 9, const Color(0xFFD8B860)); // волосы
          dot(-2.6, -2, 5.2, 2, const Color(0xFFE8CC78));
          dot(-1.9, 0.4, 3.8, 3.6, const Color(0xFFF0CFB4)); // лицо
          dot(-1.4, 2, 1, 0.5, const Color(0xFF7A6070));
          dot(0.5, 2, 1, 0.5, const Color(0xFF7A6070));
          dot(-2.8, 4.2, 5.6, 8, const Color(0xFFE8F2FF)); // платье
          dot(-3.4, 11, 6.8, 9, const Color(0xFFD4E6FA));
          dot(-2.6, 19, 5.2, 3, const Color(0xFFBCD6F2));
          dot(-1.8, 7.4, 3.6, 1.4, const Color(0xFFF0CFB4)); // руки
          // блики граней поверх
          c.drawPath(poly(const [(-0.20, 0.10), (-0.12, 0.10), (-0.34, 0.60), (-0.42, 0.60)]), fill(const Color(0x66FFFFFF)));
          c.drawPath(poly(const [(0.30, 0.30), (0.34, 0.30), (0.24, 0.80), (0.20, 0.80)]), fill(const Color(0x44FFFFFF)));
        } else {
          // расколот: зубчатое основание и осколки вокруг
          Path stump(List<(double, double)> pts) {
            final p = Path()..moveTo(cx + pts.first.$1 * h * 0.26, bot - pts.first.$2 * h * 0.30);
            for (final (x, y) in pts.skip(1)) {
              p.lineTo(cx + x * h * 0.26, bot - y * h * 0.30);
            }
            return p..close();
          }
          c.drawPath(stump(const [(-0.9, 0), (-0.8, 0.42), (-0.58, 0.86), (-0.42, 0.40), (-0.16, 0.62), (0.04, 0.26), (0.30, 0.50), (0.56, 1.0), (0.78, 0.44), (0.92, 0)]), fill(const Color(0xFF4A9AE0)));
          c.drawPath(stump(const [(-0.9, 0), (-0.8, 0.42), (-0.58, 0.86), (-0.60, 0)]), fill(const Color(0xFFA8DCFF)));
          c.drawPath(stump(const [(-0.42, 0.40), (-0.16, 0.62), (-0.14, 0), (-0.42, 0)]), fill(const Color(0xFF8CCBF8)));
          c.drawPath(stump(const [(0.56, 1.0), (0.78, 0.44), (0.92, 0), (0.58, 0)]), fill(const Color(0xFF2E6CB4)));
          for (var i = 0; i < 18; i++) {
            final x = cx + (r(i, 195) - 0.5) * cw * 5.4, y = bot + (r(i, 196) - 0.2) * h * 0.10, q = h * (0.012 + 0.03 * r(i, 197));
            c.drawPath(
                Path()
                  ..moveTo(x - q, y)
                  ..lineTo(x + q * (r(i, 198) - 0.5), y - q * 1.7)
                  ..lineTo(x + q, y)
                  ..close(),
                fill(i.isEven ? const Color(0xFF8CCBF8) : const Color(0xFFC8ECFF)));
          }
        }
        ground(const Color(0xFF2C5288), const Color(0xFF142448), tuft: const Color(0xFF6AA8E0), blades: false);
        c.drawOval(Rect.fromCenter(center: Offset(cx, hy + h * 0.10), width: cw * 5, height: h * 0.12), fill(const Color(0x2A9AD8FF)));
      case 'grave':
        // большое дерево во дворе и простой камень под ним
        sky(const [Color(0xFF7A9AD0), Color(0xFFC8C8D8), Color(0xFFF8E0B8)], sunX: 0.24, sunY: 0.6);
        clouds(5);
        hills(hy, h * 0.09, leaf(const Color(0xFF8AB06A)), salt: 146, len: 90);
        town(hy + 1, h * 0.09, const Color(0xFFD8C8A8), const Color(0xFF9A4A38), salt: 147, towers: false);
        ground(leaf(const Color(0xFF7CAE50)), leaf(const Color(0xFF527E38)), tuft: leaf(const Color(0xFFB0D878)));
        final tx = w * 0.84, ty = hy + h * 0.06, trunk = tod(const Color(0xFF5A3E28)), bark = tod(const Color(0xFF7A5638));
        c.drawPath(
            Path()
              ..moveTo(tx - h * 0.055, ty)
              ..lineTo(tx - h * 0.028, ty - h * 0.34)
              ..lineTo(tx + h * 0.028, ty - h * 0.34)
              ..lineTo(tx + h * 0.062, ty)
              ..close(),
            fill(trunk));
        rect(tx - h * 0.026, ty - h * 0.32, h * 0.014, h * 0.30, bark);
        final crown = leaf(const Color(0xFF4A8A3C), tree: true);
        for (final (dx, dy, s0) in const [(-0.26, -0.36, 0.15), (0.26, -0.36, 0.16), (-0.13, -0.47, 0.16), (0.14, -0.47, 0.17), (0.0, -0.38, 0.18), (0.0, -0.55, 0.13)]) {
          c.drawCircle(Offset(tx + dx * h, ty + dy * h), s0 * h, fill(tod(mix(crown, const Color(0xFF000000), 0.16))));
        }
        for (final (dx, dy, s0) in const [(-0.28, -0.40, 0.10), (0.22, -0.42, 0.10), (-0.10, -0.52, 0.11), (0.10, -0.53, 0.10), (-0.02, -0.41, 0.10)]) {
          c.drawCircle(Offset(tx + dx * h, ty + dy * h), s0 * h, fill(tod(crown)));
        }
        for (final (dx, dy, s0) in const [(-0.32, -0.45, 0.04), (0.18, -0.47, 0.045), (-0.13, -0.58, 0.05), (0.07, -0.58, 0.04)]) {
          c.drawCircle(Offset(tx + dx * h, ty + dy * h), s0 * h, fill(tod(mix(crown, const Color(0xFFFFF0A0), 0.3))));
        }
        c.drawOval(Rect.fromCenter(center: Offset(tx, ty + h * 0.03), width: h * 0.72, height: h * 0.10), fill(const Color(0x30102018)));
        // камень, цветы и меч рядом
        final gx = w * 0.70, gy = hy + h * 0.15, st = tod(const Color(0xFFA8A8B0)), sd = tod(const Color(0xFF7C7C88));
        c.drawOval(Rect.fromCenter(center: Offset(gx, gy), width: h * 0.20, height: h * 0.04), fill(const Color(0x40102018)));
        rect(gx - h * 0.055, gy - h * 0.13, h * 0.11, h * 0.13, st);
        c.drawCircle(Offset(gx, gy - h * 0.13), h * 0.055, fill(st));
        rect(gx + h * 0.03, gy - h * 0.15, h * 0.025, h * 0.15, sd);
        for (var i = 0; i < 3; i++) {
          rect(gx - h * 0.034, gy - h * (0.12 - 0.022 * i), h * (0.056 - 0.012 * (i % 2)), 1, sd);
        }
        rect(gx + h * 0.085, gy - h * 0.15, 2, h * 0.15, tod(const Color(0xFFD8E0EC)));
        rect(gx + h * 0.085 - 3, gy - h * 0.15, 8, 2, tod(const Color(0xFFC89A3C)));
        rect(gx + h * 0.085, gy - h * 0.185, 2, h * 0.035, tod(const Color(0xFF6A3A28)));
        for (var i = 0; i < 9; i++) {
          final x = gx - h * 0.09 + i * h * 0.018, y = gy - h * 0.012 * (i % 3) + 1;
          rect(x.floorToDouble(), y.floorToDouble() - 3, 1, 3, tod(const Color(0xFF3E7A34)));
          rect(x.floorToDouble() - 1, y.floorToDouble() - 5, 3, 2, tod(const [Color(0xFFFFF4F0), Color(0xFFF0A0B0), Color(0xFFF8D860)][i % 3]));
        }
      case 'border':
        // граница Асуры: пограничный камень, за ним — зелёные поля
        sky(const [Color(0xFF5A70B8), Color(0xFFE8A088), Color(0xFFFFDCA0)], sunX: 0.5, sunY: 0.74);
        clouds(7);
        ridge(hy - h * 0.02, h * 0.20, const Color(0xFF7A6A98), salt: 151, step: 20, snow: true);
        hills(hy, h * 0.07, leaf(const Color(0xFF9AB860)), salt: 152, len: 80);
        broad(hy + 1, h * 0.10, leaf(const Color(0xFF5E8A40), tree: true), salt: 153, gap: 2.4);
        ground(leaf(const Color(0xFF9CC060)), const Color(0xFFA88A58), tuft: leaf(const Color(0xFFD0E088)));
        path(const Color(0xFFD8B878), topX: 0.5, botX: 0.5, botW: 0.5);
        for (final (x, big) in [(0.33, false), (0.72, true)]) {
          final bx = w * x, by = hy + h * 0.10, bh = h * (big ? 0.30 : 0.24), bw = h * 0.085;
          c.drawOval(Rect.fromCenter(center: Offset(bx, by), width: bw * 2.2, height: h * 0.035), fill(const Color(0x40201810)));
          rect(bx - bw / 2, by - bh, bw, bh, tod(const Color(0xFFB0A898)));
          rect(bx + bw * 0.18, by - bh, bw * 0.32, bh, tod(const Color(0xFF8A8276)));
          c.drawPath(
              Path()
                ..moveTo(bx - bw * 0.62, by - bh)
                ..lineTo(bx, by - bh - bw * 0.6)
                ..lineTo(bx + bw * 0.62, by - bh)
                ..close(),
              fill(tod(const Color(0xFFC8C0B0))));
          // герб
          final e = Offset(bx - bw * 0.08, by - bh * 0.72);
          c.drawCircle(e, bw * 0.24, fill(tod(const Color(0xFF3A5A9A))));
          rect(e.dx - 1, e.dy - bw * 0.16, 2, bw * 0.32, tod(const Color(0xFFF0D070)));
          rect(e.dx - bw * 0.12, e.dy - 1, bw * 0.24, 2, tod(const Color(0xFFF0D070)));
        }
      case 'crater':
        // Фиттоа после катастрофы: ровная степь, остовы домов и палатки лагеря
        sky(const [Color(0xFF7A8CA8), Color(0xFFB8BCC4), Color(0xFFE0D4BC)], sun: false);
        clouds(9, alpha: 0.5);
        hills(hy, h * 0.05, leaf(const Color(0xFF9AA078)), salt: 156, len: 120);
        for (var i = 0; i < 7; i++) {
          // одинокие стены
          final x = w * (0.04 + 0.145 * i) + r(i, 157) * 12, hh = h * (0.03 + 0.05 * r(i, 158));
          rect(x, hy - hh, 5, hh + 2, tod(const Color(0xFF6A6660)));
          rect(x, hy - hh * 0.5, h * 0.05 * r(i, 159) + 6, hh * 0.5 + 2, tod(const Color(0xFF7C7870)));
        }
        ground(leaf(const Color(0xFFA0A070)), leaf(const Color(0xFF6E7450)), tuft: leaf(const Color(0xFFC4C08A)));
        for (final (x, y, k2) in [(0.10, 0.10, 0.9), (0.90, 0.12, 1.0), (0.76, 0.06, 0.7)]) {
          final bx = w * x, by = hy + h * y, s0 = h * 0.16 * k2;
          c.drawPath(
              Path()
                ..moveTo(bx - s0, by)
                ..lineTo(bx, by - s0 * 1.15)
                ..lineTo(bx + s0, by)
                ..close(),
              fill(tod(const Color(0xFFD0BC94))));
          c.drawPath(
              Path()
                ..moveTo(bx, by - s0 * 1.15)
                ..lineTo(bx + s0, by)
                ..lineTo(bx + s0 * 0.3, by)
                ..close(),
              fill(tod(const Color(0xFFAC946A))));
          c.drawPath(
              Path()
                ..moveTo(bx - s0 * 0.05, by - s0 * 0.7)
                ..lineTo(bx - s0 * 0.26, by)
                ..lineTo(bx + s0 * 0.16, by)
                ..close(),
              fill(tod(const Color(0xFF3A2E24))));
        }
      case 'camp':
        // привал: костёр, котелок, палатка, звёзды
        bands(0, hy + 2, const [Color(0xFF070A20), Color(0xFF141C42), Color(0xFF2E3260)]);
        starField(90);
        ridge(hy - h * 0.01, h * 0.12, const Color(0xFF161C38), salt: 161, step: 18);
        pines(hy + 2, h * 0.24, const Color(0xFF101A28), salt: 162, gap: 0.7);
        bands(hy, h, const [Color(0xFF2E3A34), Color(0xFF141C20)], steps: 9);
        final f = Offset(w * 0.5, hy + h * 0.14);
        for (var i = 7; i >= 1; i--) {
          c.drawOval(Rect.fromCenter(center: f, width: h * 0.24 * i, height: h * 0.085 * i), fill(const Color(0xFFFF9A40).withValues(alpha: 0.055)));
        }
        final bx = w * 0.17, by = hy + h * 0.13, s0 = h * 0.24;
        c.drawPath(
            Path()
              ..moveTo(bx - s0, by)
              ..lineTo(bx, by - s0)
              ..lineTo(bx + s0, by)
              ..close(),
            fill(const Color(0xFF6A5238)));
        c.drawPath(
            Path()
              ..moveTo(bx, by - s0)
              ..lineTo(bx + s0, by)
              ..lineTo(bx + s0 * 0.35, by)
              ..close(),
            fill(const Color(0xFF9A7446)));
        for (var i = 0; i < 9; i++) {
          final a = i / 9 * math.pi * 2;
          c.drawOval(Rect.fromCenter(center: f + Offset(math.cos(a) * h * 0.075, math.sin(a) * h * 0.024), width: h * 0.03, height: h * 0.02), fill(const Color(0xFF6A6470)));
        }
        rect(f.dx - h * 0.05, f.dy - 3, h * 0.10, 3, const Color(0xFF5A3820));
        c.drawPath(
            Path()
              ..moveTo(f.dx - h * 0.034, f.dy - 2)
              ..quadraticBezierTo(f.dx - h * 0.03, f.dy - h * 0.07, f.dx, f.dy - h * 0.12)
              ..quadraticBezierTo(f.dx + h * 0.03, f.dy - h * 0.07, f.dx + h * 0.034, f.dy - 2)
              ..close(),
            fill(const Color(0xFFFF8A2A)));
        c.drawPath(
            Path()
              ..moveTo(f.dx - h * 0.018, f.dy - 2)
              ..quadraticBezierTo(f.dx - h * 0.014, f.dy - h * 0.04, f.dx, f.dy - h * 0.07)
              ..quadraticBezierTo(f.dx + h * 0.014, f.dy - h * 0.04, f.dx + h * 0.018, f.dy - 2)
              ..close(),
            fill(const Color(0xFFFFE070)));
      case 'port':
        // пристань: море, корабли, доски причала
        sky(const [Color(0xFF5AA0E0), Color(0xFFA0D4F0), Color(0xFFF0F4E8)]);
        clouds(6);
        ridge(hy + 1, h * 0.07, const Color(0xFF86A4C0), salt: 211, step: 22);
        sea();
        ship(w * 0.30, hy + h * 0.055, h * 0.20, const Color(0xFFF4ECD8));
        ship(w * 0.64, hy + h * 0.02, h * 0.11, const Color(0xFFE8DCC0));
        for (var i = 0; i < 3; i++) {
          final hh = h * (0.16 + 0.05 * r(i, 212)), x = w - h * (0.16 + 0.15 * i), ww = h * 0.145;
          rect(x, hy + h * 0.05 - hh, ww, hh, tod(const [Color(0xFFD8C4A0), Color(0xFFC49A7A), Color(0xFFE0D0B0)][i]));
          c.drawPath(
              Path()
                ..moveTo(x - 3, hy + h * 0.05 - hh)
                ..lineTo(x + ww / 2, hy + h * 0.05 - hh - h * 0.065)
                ..lineTo(x + ww + 3, hy + h * 0.05 - hh)
                ..close(),
              fill(tod(const Color(0xFFB0503A))));
          for (var k = 0; k < 2; k++) {
            rect(x + ww * (0.2 + 0.42 * k), hy + h * 0.05 - hh * 0.72, 4, 6, phase == 0 ? tod(const Color(0xFF4A3A40)) : const Color(0xFFFFD27A));
          }
        }
        bands(hy + h * 0.15, h, [tod(const Color(0xFFA8784A)), tod(const Color(0xFF74502E))], steps: 7);
        rect(0, hy + h * 0.15, w, 2, tod(const Color(0xFFD0A070)));
        final plank = fill(tod(const Color(0xFF583A20)))..strokeWidth = 1;
        for (var y = hy + h * 0.19; y < h; y += h * 0.05) {
          c.drawLine(Offset(0, y.floorToDouble()), Offset(w, y.floorToDouble()), plank);
          for (var k = 0; k < 6; k++) {
            final x = (r(k + y.round(), 213) * w).floorToDouble();
            rect(x, y, 1, h * 0.05, tod(const Color(0xFF583A20)));
          }
        }
        for (final x in [w * 0.05, w * 0.46, w * 0.90]) {
          rect(x, hy + h * 0.08, 6, h * 0.12, tod(const Color(0xFF6A4A30)));
          rect(x - 1, hy + h * 0.08, 8, 2, tod(const Color(0xFFB08A5A)));
        }
        barrel(w * 0.09, hy + h * 0.24, h * 0.10);
        crate(w * 0.945, hy + h * 0.25, h * 0.10);
        crate(w * 0.90, hy + h * 0.27, h * 0.075);
      case 'bazaar':
        // южный город: глиняные дома, купола, навесы, пальмы
        sky(const [Color(0xFF58A8E0), Color(0xFFB8DCE8), Color(0xFFFCE8C0)]);
        clouds(2, alpha: 0.5);
        hills(hy, h * 0.08, const Color(0xFFE0B878), salt: 221, len: 90);
        var bx = -6.0;
        for (var i = 0; bx < w; i++) {
          final ww = h * (0.14 + 0.08 * r(i, 222)), hh = h * (0.13 + 0.10 * r(i, 223));
          adobe(bx, hy, ww, hh, mix(const Color(0xFFE4BC84), const Color(0xFFC89060), r(i, 224)), dome: i % 4 == 1);
          bx += ww + 1;
        }
        bx = -h * 0.05;
        for (var i = 0; bx < w; i++) {
          final ww = h * (0.22 + 0.08 * r(i, 225)), hh = h * (0.15 + 0.08 * r(i, 226));
          if (i % 3 != 1) {
            adobe(bx, hy + 5, ww, hh, mix(const Color(0xFFD8A870), const Color(0xFFB87C50), r(i, 227)), awning: const [Color(0xFFC84A3A), Color(0xFF3A7AA8), Color(0xFFD09A2A)][i % 3]);
          } else {
            // пальма
            final px2 = bx + ww * 0.5, th = h * 0.26;
            c.drawLine(Offset(px2, hy + 6), Offset(px2 + 4, hy + 6 - th), fill(tod(const Color(0xFF7A5434)))..strokeWidth = 3);
            for (var k = 0; k < 7; k++) {
              final a = -math.pi * (0.02 + 0.16 * k);
              c.drawPath(
                  Path()
                    ..moveTo(px2 + 4, hy + 6 - th)
                    ..quadraticBezierTo(px2 + 4 + math.cos(a) * h * 0.06, hy + 6 - th + math.sin(a) * h * 0.09, px2 + 4 + math.cos(a) * h * 0.12, hy + 6 - th + math.sin(a) * h * 0.05 + h * 0.035)
                    ..quadraticBezierTo(px2 + 4 + math.cos(a) * h * 0.05, hy + 6 - th + math.sin(a) * h * 0.05, px2 + 4, hy + 9 - th)
                    ..close(),
                  fill(tod(k.isEven ? const Color(0xFF4A8A3E) : const Color(0xFF346A34))));
            }
          }
          bx += ww + h * 0.03;
        }
        ground(const Color(0xFFE8C48A), const Color(0xFFC0905A), tuft: const Color(0xFFF4DCA8), blades: false);
      case 'demoncity':
        // Рикарис: город на дне кратера, чёрный камень и жаровни
        sky(const [Color(0xFF3A2050), Color(0xFF9A4468), Color(0xFFF09060)], sunX: 0.7, sunY: 0.66);
        ridge(hy - h * 0.04, h * 0.34, const Color(0xFF5A3050), salt: 231, step: 26, jag: 0.5);
        ridge(hy, h * 0.18, const Color(0xFF45264A), salt: 232, step: 30, jag: 0.4);
        town(hy, h * 0.13, const Color(0xFF4A4256), const Color(0xFF6A3048), salt: 233);
        town(hy + 4, h * 0.20, const Color(0xFF3A3446), const Color(0xFF8A3A40), salt: 234, towers: false);
        floor(const Color(0xFF6A5A68), const Color(0xFF3E3444));
        for (final x in [w * 0.10, w * 0.90]) {
          rect(x - 2, hy + h * 0.02, 4, h * 0.13, const Color(0xFF241C28));
          rect(x - h * 0.03, hy, h * 0.06, h * 0.025, const Color(0xFF3A3040));
          for (final (rr, a) in const [(0.16, 0.05), (0.10, 0.09), (0.05, 0.18)]) {
            c.drawCircle(Offset(x, hy - h * 0.02), h * rr, fill(Color.fromRGBO(255, 140, 60, a)));
          }
          c.drawOval(Rect.fromCenter(center: Offset(x, hy - h * 0.022), width: h * 0.045, height: h * 0.07), fill(const Color(0xFFFF8A30)));
          c.drawOval(Rect.fromCenter(center: Offset(x, hy - h * 0.012), width: h * 0.022, height: h * 0.04), fill(const Color(0xFFFFE080)));
        }
      case 'whitecity':
        // Миллишион: белый камень, золотые шпили, храм
        sky(const [Color(0xFF5A98E0), Color(0xFFB0D8F4), Color(0xFFFFF4DC)]);
        clouds(5);
        castle(w * 0.5, hy, h * 0.36, const Color(0xFFF0F0F4), const Color(0xFFE0B048));
        town(hy, h * 0.16, const Color(0xFFE8E8EC), const Color(0xFF5A7AB8), salt: 241);
        town(hy + 4, h * 0.21, const Color(0xFFD8DAE4), const Color(0xFFC89A40), salt: 242, towers: false);
        floor(season == 3 ? const Color(0xFFE6EEF8) : const Color(0xFFD8D4CC), season == 3 ? const Color(0xFFB8C6DC) : const Color(0xFFA8A4A0));
      case 'tavern' || 'guild':
        logWall(const Color(0xFF7A4E30));
        for (var x = w * 0.02; x < w; x += w * 0.24) {
          rect(x, 0, 7, hy, tod(const Color(0xFF4A2C1A)));
          rect(x + 1, 0, 2, hy, tod(const Color(0xFF6A4228)));
        }
        rect(0, 0, w, 6, tod(const Color(0xFF3A2214)));
        if (kind == 'tavern') {
          // стойка, бочки, полки с бутылками
          for (var row = 0; row < 2; row++) {
            final y = hy * (0.36 + 0.26 * row);
            rect(w * 0.30, y, w * 0.40, 3, tod(const Color(0xFF4A2C1A)));
            for (var i = 0; i < 17; i++) {
              final hh = hy * (0.09 + 0.06 * r(i + row * 20, 251));
              rect((w * (0.31 + 0.0225 * i)).floorToDouble(), y - hh, 4, hh,
                  tod(const [Color(0xFF5A9A5A), Color(0xFFB04A40), Color(0xFF4A7AB0), Color(0xFFD0A040), Color(0xFF8A5AA0)][(r(i + row * 20, 252) * 4.99).floor()]));
              rect((w * (0.31 + 0.0225 * i)).floorToDouble() + 1, y - hh - 2, 2, 2, tod(const Color(0xFFD8C8A8)));
            }
          }
          window(w * 0.08, hy * 0.24, w * 0.09, hy * 0.38);
          window(w * 0.83, hy * 0.24, w * 0.09, hy * 0.38);
        } else {
          // доска заданий, знамёна, щит с мечами
          rect(w * 0.33, hy * 0.20, w * 0.34, hy * 0.56, tod(const Color(0xFF4A2C1A)));
          rect(w * 0.33 + 3, hy * 0.20 + 3, w * 0.34 - 6, hy * 0.56 - 6, tod(const Color(0xFFA87C50)));
          for (var i = 0; i < 14; i++) {
            final x = w * (0.345 + 0.042 * (i % 7)) + 3 * r(i, 253), y = hy * (0.27 + 0.23 * (i ~/ 7)) + 3 * r(i, 254);
            rect(x.floorToDouble(), y.floorToDouble(), w * 0.030, hy * 0.17, tod(const [Color(0xFFF4ECD0), Color(0xFFE8DCB8), Color(0xFFF0E0D0)][i % 3]));
            for (var k = 0; k < math.min(3, (hy * 0.17 - 4) ~/ 3); k++) {
              rect(x.floorToDouble() + 2, y.floorToDouble() + 4 + k * 3, w * 0.030 - 5, 1, tod(const Color(0xFF9A8A70)));
            }
            rect((x + w * 0.014).floorToDouble(), y.floorToDouble() - 1, 2, 2, const Color(0xFFC83A3A));
          }
          banner(w * 0.16, hy * 0.10, w * 0.06, hy * 0.56, const Color(0xFF2A4A8A));
          banner(w * 0.78, hy * 0.10, w * 0.06, hy * 0.56, const Color(0xFF8A2A30));
        }
        floor(const Color(0xFF8A5C38), const Color(0xFF56361E), planks: true);
        if (kind == 'tavern') {
          rect(w * 0.27, hy * 0.80, w * 0.46, hy * 0.20 + h * 0.03, tod(const Color(0xFF6A4024)));
          rect(w * 0.26, hy * 0.78, w * 0.48, 5, tod(const Color(0xFFB07A48)));
          for (var i = 0; i < 9; i++) {
            rect(w * (0.275 + 0.0512 * i), hy * 0.84, 2, hy * 0.16 + h * 0.03, tod(const Color(0xFF4A2A18)));
          }
        }
        barrel(w * 0.06, hy + h * 0.07, h * 0.12);
        barrel(w * 0.125, hy + h * 0.09, h * 0.10);
        crate(w * 0.945, hy + h * 0.08, h * 0.10);
        lantern(w * 0.26, hy * 0.12, h * 0.022, rope: hy * 0.12);
        lantern(w * 0.74, hy * 0.12, h * 0.022, rope: hy * 0.12);
      case 'warehouse':
        logWall(const Color(0xFF5A4030));
        for (var x = w * 0.05; x < w; x += w * 0.225) {
          rect(x, 0, 8, hy, tod(const Color(0xFF38241A)));
          c.drawLine(Offset(x + 4, hy * 0.34), Offset(x + w * 0.06, 4), fill(tod(const Color(0xFF38241A)))..strokeWidth = 4);
        }
        rect(0, 0, w, 7, tod(const Color(0xFF2A1A12)));
        window(w * 0.47, hy * 0.10, w * 0.06, hy * 0.24);
        floor(const Color(0xFF6A4E38), const Color(0xFF3E2C20), planks: true);
        c.drawPath(
            Path()
              ..moveTo(w * 0.47, hy * 0.34)
              ..lineTo(w * 0.53, hy * 0.34)
              ..lineTo(w * 0.66, h)
              ..lineTo(w * 0.38, h)
              ..close(),
            fill(const Color(0x14FFF0C0)));
        for (final (x, y, s0) in const [(0.07, 0.02, 0.15), (0.15, 0.03, 0.13), (0.10, -0.128, 0.13), (0.24, 0.02, 0.11), (0.80, 0.02, 0.14), (0.885, 0.035, 0.15), (0.86, -0.115, 0.13), (0.96, 0.02, 0.13), (0.70, 0.01, 0.10)]) {
          crate(w * x, hy + h * y, h * s0, col: mix(const Color(0xFFA87844), const Color(0xFF7A5434), r((x * 100).round(), 261)));
        }
        barrel(w * 0.31, hy + h * 0.045, h * 0.11);
        barrel(w * 0.655, hy + h * 0.03, h * 0.10, col: const Color(0xFF6E5038));
      case 'palace':
        // дворец Арса: белые колонны, золото, витражи, люстры
        wall(const Color(0xFFB8A890), brick: 18);
        rect(0, hy * 0.86, w, hy * 0.16, tod(const Color(0xFF7A3040)));
        rect(0, hy * 0.85, w, 2, tod(const Color(0xFFE8C060)));
        for (var i = 0; i < 4; i++) {
          window(w * const [0.1, 0.3, 0.7, 0.9][i] - h * 0.05, hy * 0.16, h * 0.10, hy * 0.58,
              light: const [Color(0xFF8AB8F0), Color(0xFFF0C878), Color(0xFFE08A9A), Color(0xFF90D0A8)][i]);
        }
        banner(w * 0.5 - h * 0.09, hy * 0.06, h * 0.18, hy * 0.66, const Color(0xFF9A2438));
        for (var i = 0; i < 6; i++) {
          pillar(w * 0.2 * i - 7, 15, const Color(0xFFF0E8DC), top: 0);
          rect(w * 0.2 * i - 11, hy * 0.05, 22, 4, tod(const Color(0xFFE8C060)));
        }
        floor(const Color(0xFFC8B8B0), const Color(0xFF8A7478));
        path(const Color(0xFF9A2438), topX: 0.5, topW: 0.12, botX: 0.5, botW: 0.52);
        for (final x in [w * 0.3, w * 0.7]) {
          rect(x, 0, 1, hy * 0.16, const Color(0xFF8A6A30));
          for (final (rr, a) in const [(0.20, 0.05), (0.13, 0.08), (0.07, 0.12)]) {
            c.drawCircle(Offset(x, hy * 0.20), h * rr, fill(Color.fromRGBO(255, 230, 150, a)));
          }
          rect(x - h * 0.06, hy * 0.18, h * 0.12, 3, const Color(0xFFE8C060));
          for (var k = -2; k <= 2; k++) {
            rect(x + k * h * 0.028 - 1, hy * 0.18 - 5, 3, 5, const Color(0xFFFFF0B0));
          }
        }
      case 'labyrinth':
        archway(const Color(0xFF4E5A78));
        torch(w * 0.20, hy * 0.46);
        torch(w * 0.60, hy * 0.46);
        torch(w * 0.80, hy * 0.46);
        crystals(const Color(0xFF5AA8E8), salt: 271, n: 6);
        floor(const Color(0xFF55607C), const Color(0xFF2C3448));
      case 'tower':
        // Забытая башня магов: круглая зала, книги до потолка, окна в звёздное небо, золотой круг на полу
        wall(const Color(0xFF4A3A6E), brick: 10);
        shelves(const Color(0xFF5A3A30));
        for (final x in [w * 0.24, w * 0.50, w * 0.76]) {
          final ww = h * 0.16, top = hy * 0.10;
          rect(x - ww / 2 - 3, top - 3, ww + 6, hy * 0.74 + 3, const Color(0xFFB8924E));
          rect(x - ww / 2, top, ww, hy * 0.74, const Color(0xFF0E1236));
          for (var i = 0; i < 9; i++) {
            rect((x - ww / 2 + 2 + r(i, 401 + x.round()) * (ww - 5)).floorToDouble(), (top + 2 + r(i, 402 + x.round()) * hy * 0.66).floorToDouble(), r(i, 403) > 0.7 ? 2 : 1, 1, const Color(0xFFE8E4FF));
          }
          rect(x - 1, top, 2, hy * 0.74, const Color(0xFF8A6A3A));
          rect(x - ww / 2, top + hy * 0.34, ww, 2, const Color(0xFF8A6A3A));
        }
        for (var i = 0; i < 5; i++) {
          pillar(w * (0.12 + 0.19 * i) - 5, 10, const Color(0xFF6A5692));
          rect(w * (0.12 + 0.19 * i) - 8, hy * 0.05, 16, 3, const Color(0xFFD8AE60));
        }
        floor(const Color(0xFF6E5A98), const Color(0xFF3A2C5E));
        // круг призыва в перспективе
        for (final (k, a) in const [(1.0, 0.75), (0.95, 0.4), (0.70, 0.7), (0.34, 0.7)]) {
          c.drawOval(
              Rect.fromCenter(center: Offset(w * 0.5, hy + (h - hy) * 0.52), width: h * 1.25 * k, height: h * 0.40 * k),
              Paint()
                ..isAntiAlias = false
                ..style = PaintingStyle.stroke
                ..strokeWidth = 1
                ..color = const Color(0xFFE8C46E).withValues(alpha: a));
        }
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3 - math.pi / 2, b = a + math.pi * 2 / 3;
          final o = Offset(w * 0.5, hy + (h - hy) * 0.52);
          c.drawLine(o + Offset(math.cos(a) * h * 0.4375, math.sin(a) * h * 0.14), o + Offset(math.cos(b) * h * 0.4375, math.sin(b) * h * 0.14),
              fill(const Color(0xB0E8C46E))..strokeWidth = 1);
        }
      case 'crypt':
        // катакомбы Арса: ниши с черепами, саркофаги, свечи
        wall(const Color(0xFF4E4658), brick: 9);
        for (var row = 0; row < 2; row++) {
          for (var i = 0; i < 12; i++) {
            final x = w * (0.045 + 0.083 * i), y = hy * (0.14 + 0.34 * row), ww = w * 0.045, hh = hy * 0.24;
            rect(x - ww / 2, y, ww, hh, const Color(0xFF1C1622));
            rect(x - ww / 2, y - 2, ww, 2, const Color(0xFF6E6478));
            if (r(i + row * 12, 411) < 0.72) {
              final sx = x.floorToDouble(), sy = (y + hh - 8).floorToDouble();
              rect(sx - 3, sy, 7, 5, const Color(0xFFD8CEB8));
              rect(sx - 2, sy + 5, 5, 2, const Color(0xFFC0B49C));
              rect(sx - 2, sy + 2, 2, 2, const Color(0xFF241C2A));
              rect(sx + 1, sy + 2, 2, 2, const Color(0xFF241C2A));
            }
          }
        }
        for (final x in [w * 0.0, w * 0.335, w * 0.665, w * 1.0]) {
          pillar(x - 6, 12, const Color(0xFF6A6076));
        }
        floor(const Color(0xFF544C5A), const Color(0xFF2A2432));
        for (final (x, y, s0) in const [(0.12, 0.05, 1.0), (0.86, 0.05, 1.0), (0.50, 0.015, 0.8)]) {
          final cx = w * x, cy = hy + h * y, ww = h * 0.26 * s0, hh = h * 0.09 * s0;
          rect(cx - ww / 2, cy, ww, hh, const Color(0xFF7A7084));
          rect(cx - ww / 2 - 3, cy - 4, ww + 6, 5, const Color(0xFF9A90A4));
          rect(cx - ww * 0.06, cy + 3, ww * 0.12, hh - 6, const Color(0xFF5A5066));
          rect(cx - ww * 0.18, cy + hh * 0.30, ww * 0.36, 3, const Color(0xFF5A5066));
          for (final k in const [-0.42, 0.42]) {
            rect((cx + ww * k).floorToDouble(), cy - 11, 3, 7, const Color(0xFFF0E6CC));
            rect((cx + ww * k).floorToDouble(), cy - 14, 2, 3, const Color(0xFFFFC860));
            c.drawCircle(Offset(cx + ww * k + 1, cy - 13), h * 0.045, fill(const Color(0x20FFB050)));
          }
        }
        mist(hy + h * 0.02, h * 0.10, const Color(0xFF9A8AB8), 0.10);
      case 'mushroom':
        // Пещера Сокаса: светящиеся грибы и мох
        bands(0, hy + 2, const [Color(0xFF060E12), Color(0xFF0E2426), Color(0xFF1C3E3A)]);
        stalactites(const Color(0xFF12262A), salt: 421, len: 0.34);
        ridge(hy, h * 0.20, const Color(0xFF16302E), salt: 422, step: 14);
        ground(const Color(0xFF3A5E4C), const Color(0xFF1A322E), tuft: const Color(0xFF5E9470));
        for (var i = 0; i < 15; i++) {
          final x = w * (0.03 + 0.068 * i) + 5 * r(i, 423), back = r(i, 424) < 0.62;
          final y = hy + h * (back ? 0.005 + 0.03 * r(i, 425) : 0.05 + 0.03 * r(i, 425)), s0 = h * (back ? 0.05 + 0.06 * r(i, 426) : 0.10 + 0.09 * r(i, 426));
          final col = const [Color(0xFF6AE8E0), Color(0xFF8AF0B0), Color(0xFFB0A0FF)][i % 3];
          for (final (k, a) in const [(1.5, 0.05), (1.0, 0.08)]) {
            c.drawCircle(Offset(x, y - s0), s0 * k, fill(col.withValues(alpha: a)));
          }
          rect((x - s0 * 0.10).floorToDouble(), y - s0, math.max(2, s0 * 0.20), s0, mix(col, const Color(0xFFE8F0E0), 0.6));
          c.drawArc(Rect.fromCenter(center: Offset(x, y - s0 * 0.92), width: s0 * 1.25, height: s0 * 1.0), math.pi, math.pi, true, fill(mix(col, const Color(0xFF103030), 0.18)));
          c.drawArc(Rect.fromCenter(center: Offset(x, y - s0 * 0.98), width: s0 * 0.95, height: s0 * 0.66), math.pi, math.pi, true, fill(col));
          rect(x - s0 * 0.24, y - s0 * 1.18, 2, 2, const Color(0xFFF4FFFF));
          rect(x + s0 * 0.14, y - s0 * 1.10, 2, 2, const Color(0xFFF4FFFF));
        }
        mist(hy - h * 0.03, h * 0.10, const Color(0xFF7AE0D0), 0.07);
      case 'blackhall':
        // тронный зал Некросса: чёрный мрамор, лиловый огонь, трон
        wall(const Color(0xFF2C2440), brick: 14);
        for (var i = 0; i < 6; i++) {
          pillar(w * 0.2 * i - 8, 16, const Color(0xFF453A60));
          rect(w * 0.2 * i - 11, hy * 0.06, 22, 4, const Color(0xFF8A2A48));
        }
        for (final x in [w * 0.22, w * 0.70]) {
          banner(x, hy * 0.08, w * 0.08, hy * 0.66, const Color(0xFF6A1A34));
        }
        floor(const Color(0xFF3E3458), const Color(0xFF1A142C));
        path(const Color(0xFF6A1A34), topX: 0.5, topW: 0.10, botX: 0.5, botW: 0.46);
        rect(w * 0.5 - h * 0.15, hy - h * 0.035, h * 0.30, h * 0.05, const Color(0xFF1C162C));
        rect(w * 0.5 - h * 0.11, hy - h * 0.065, h * 0.22, h * 0.035, const Color(0xFF2A2240));
        rect(w * 0.5 - h * 0.055, hy - h * 0.30, h * 0.11, h * 0.24, const Color(0xFF14101E));
        rect(w * 0.5 - h * 0.040, hy - h * 0.27, h * 0.08, h * 0.17, const Color(0xFF8A2A48));
        for (final k in const [-1, 1]) {
          c.drawPath(
              Path()
                ..moveTo(w * 0.5 + k * h * 0.055, hy - h * 0.30)
                ..lineTo(w * 0.5 + k * h * 0.085, hy - h * 0.40)
                ..lineTo(w * 0.5 + k * h * 0.020, hy - h * 0.30)
                ..close(),
              fill(const Color(0xFFC8BCA8)));
        }
        for (final x in [w * 0.36, w * 0.64]) {
          rect(x - 2, hy - h * 0.10, 4, h * 0.12, const Color(0xFF100C1A));
          rect(x - h * 0.028, hy - h * 0.115, h * 0.056, h * 0.02, const Color(0xFF241C38));
          for (final (rr, a) in const [(0.13, 0.05), (0.08, 0.10)]) {
            c.drawCircle(Offset(x, hy - h * 0.14), h * rr, fill(Color.fromRGBO(190, 90, 255, a)));
          }
          c.drawOval(Rect.fromCenter(center: Offset(x, hy - h * 0.14), width: h * 0.04, height: h * 0.065), fill(const Color(0xFFB060FF)));
          c.drawOval(Rect.fromCenter(center: Offset(x, hy - h * 0.13), width: h * 0.02, height: h * 0.035), fill(const Color(0xFFF0D8FF)));
        }
      case 'snowtown':
        // Розенберг: бревенчатый городок под снегом
        sky(const [Color(0xFF6A94C8), Color(0xFFB0CCE4), Color(0xFFF0F0F4)], sunY: 0.5);
        clouds(5, alpha: 0.6);
        ridge(hy - h * 0.05, h * 0.26, const Color(0xFF8AA4C8), salt: 431, step: 22, snow: true);
        pines(hy - h * 0.02, h * 0.18, const Color(0xFF3E6672), salt: 432, gap: 0.45, snow: true);
        town(hy + 2, h * 0.15, const Color(0xFF9A6E4A), const Color(0xFFE8F0FA), salt: 433, towers: false);
        ground(const Color(0xFFE6EEF8), const Color(0xFFB4C4DC), tuft: const Color(0xFFFFFFFF), blades: false);
        for (final x in [w * 0.08, w * 0.93]) {
          rect(x - 2, hy - h * 0.06, 4, h * 0.14, const Color(0xFF4A3020));
          lantern(x, hy - h * 0.07, h * 0.024);
        }
      case 'mine':
        bands(0, hy + 2, const [Color(0xFF14100E), Color(0xFF2E241E), Color(0xFF4A3A2E)]);
        ridge(hy, h * 0.22, const Color(0xFF241C18), salt: 281, step: 12);
        crystals(const Color(0xFFE0A040), salt: 282, n: 4);
        ground(const Color(0xFF5E4C3E), const Color(0xFF342A24), tuft: const Color(0xFF7A6654), blades: false);
        for (final x in [w * 0.12, w * 0.50, w * 0.88]) {
          final ww = h * 0.30;
          rect(x - ww / 2, hy * 0.18, 7, hy * 0.86, const Color(0xFF6A4A2E));
          rect(x + ww / 2 - 7, hy * 0.18, 7, hy * 0.86, const Color(0xFF5A3C24));
          rect(x - ww * 0.62, hy * 0.12, ww * 1.24, 8, const Color(0xFF7E5A38));
          rect(x - ww * 0.62, hy * 0.12, ww * 1.24, 2, const Color(0xFFA47C50));
          lantern(x, hy * 0.24, h * 0.022, rope: hy * 0.08);
        }
        // рельсы
        final rail = fill(const Color(0xFF8A8A98))..strokeWidth = 2;
        for (var i = 0; i < 9; i++) {
          final k = i / 8, y = hy + 3 + (h - hy) * k * k;
          final x = w * (0.52 - 0.10 * k * k), ww = w * (0.022 + 0.15 * k * k);
          rect(x - ww, y, ww * 2, 2 + 3 * k, const Color(0xFF5A3E28));
        }
        c.drawLine(Offset(w * 0.505, hy + 2), Offset(w * 0.32, h), rail);
        c.drawLine(Offset(w * 0.535, hy + 2), Offset(w * 0.54, h), rail);
      case 'white':
        // пустое белое пространство Человека-Бога
        bands(0, h, const [Color(0xFFF8F4EA), Color(0xFFE8E2D4), Color(0xFFCFC8BA)], steps: 14);
        for (var i = 0; i < 9; i++) {
          final y = h * (0.52 + 0.052 * i);
          rect(0, y, w, 1, Color.fromRGBO(120, 110, 100, 0.05 + 0.012 * i));
        }
        for (var i = 4; i >= 1; i--) {
          c.drawOval(Rect.fromCenter(center: Offset(w * 0.5, h * 0.4), width: h * 0.32 * i, height: h * 0.2 * i),
              fill(Color.fromRGBO(255, 255, 255, 0.16)));
        }
      default:
        sky(const [Color(0xFF5AA0E8), Color(0xFF9AD0F0), Color(0xFFE8F4E0)]);
        clouds(6);
        hills(hy, h * 0.10, const Color(0xFF7EB45E), salt: 3, len: 90);
        broad(hy + 2, h * 0.18, const Color(0xFF3F7A34), salt: 9, gap: 1.3);
        ground(const Color(0xFF74B04E), const Color(0xFF4E8A36), tuft: const Color(0xFFA8D870));
    }
  }

  /// Живые детали поверх картинки: облака плывут, искры кружат, огонь дрожит. [t] — секунды.
  void overlay(double t) {
    switch (kind) {
      case 'port':
        // блики на воде и чайки
        for (var i = 0; i < 26; i++) {
          final a = 0.5 + 0.5 * math.sin(t * (1.4 + r(i, 301)) + i * 1.9);
          rect((r(i, 302) * w).floorToDouble(), (hy + 2 + r(i, 303) * h * 0.12).floorToDouble(), 3 + 4 * r(i, 304), 1, Color.fromRGBO(255, 255, 255, 0.5 * a));
        }
        for (var i = 0; i < 4; i++) {
          final x = (t * (9 + i * 3) + i * w * 0.31) % (w + 30) - 15, y = hy * (0.24 + 0.13 * i) + 4 * math.sin(t * 0.9 + i);
          final f = math.sin(t * 6 + i * 2) > 0 ? -2.0 : 1.0;
          final p = fill(const Color(0xFFFFFFFF))..strokeWidth = 1;
          c.drawLine(Offset(x - 4, y + f), Offset(x, y), p);
          c.drawLine(Offset(x, y), Offset(x + 4, y + f), p);
        }
      case 'tavern' || 'guild' || 'warehouse' || 'palace':
        for (var i = 0; i < 16; i++) {
          final k = (t * 0.035 + r(i, 305)) % 1;
          rect(((r(i, 306) + 0.02 * math.sin(t * 0.6 + i)) * w).floorToDouble(), (h * (0.9 - 0.7 * k)).floorToDouble(), 1, 1, Color.fromRGBO(255, 230, 170, 0.5 * math.sin(k * math.pi)));
        }
      case 'demoncity':
        for (final x in [w * 0.10, w * 0.90]) {
          c.drawCircle(Offset(x, hy - h * 0.02), h * (0.10 + 0.012 * math.sin(t * 9 + x)), fill(const Color(0x18FFA040)));
          for (var i = 0; i < 6; i++) {
            final k = (t * 0.5 + i * 0.19) % 1;
            rect((x + math.sin(k * 7 + i) * 6).floorToDouble(), (hy - h * 0.03 - k * h * 0.2).floorToDouble(), 1, 1, Color.fromRGBO(255, 170, 80, 0.9 * (1 - k)));
          }
        }
      case 'labyrinth':
        for (final x in [w * 0.20, w * 0.60, w * 0.80]) {
          c.drawCircle(Offset(x, hy * 0.46), h * (0.09 + 0.012 * math.sin(t * 9 + x)), fill(const Color(0x16FFA040)));
          for (var i = 0; i < 4; i++) {
            final k = (t * 0.5 + i * 0.27) % 1;
            rect((x + math.sin(k * 7 + i) * 4).floorToDouble(), (hy * 0.46 - k * h * 0.14).floorToDouble(), 1, 1, Color.fromRGBO(255, 190, 90, 0.8 * (1 - k)));
          }
        }
      case 'tower':
        for (var i = 0; i < 22; i++) {
          final a = i * 0.72 + t * (0.18 + 0.02 * (i % 4)), k = 0.5 + 0.5 * math.sin(t * 0.8 + i * 1.7);
          rect((w * 0.5 + math.cos(a) * h * 0.60).floorToDouble(), (hy + (h - hy) * 0.52 + math.sin(a) * h * 0.19 - k * h * 0.10).floorToDouble(), 1, 1,
              Color.fromRGBO(255, 224, 140, 0.25 + 0.6 * k));
        }
      case 'crypt':
        for (var i = 0; i < 9; i++) {
          final k = (t * 0.06 + r(i, 441)) % 1;
          final x = (r(i, 442) * w + 8 * math.sin(t * 0.7 + i * 2)).floorToDouble(), y = (hy + (h - hy) * 0.5 - k * h * 0.5).floorToDouble();
          c.drawCircle(Offset(x, y), 3, fill(Color.fromRGBO(150, 220, 255, 0.10 * math.sin(k * math.pi))));
          rect(x, y, 1, 1, Color.fromRGBO(200, 240, 255, 0.8 * math.sin(k * math.pi)));
        }
      case 'mushroom':
        for (var i = 0; i < 26; i++) {
          final k = (t * 0.045 + r(i, 443)) % 1;
          rect(((r(i, 444) + 0.03 * math.sin(t * 0.7 + i)) * w).floorToDouble(), (h * (0.96 - 0.7 * k)).floorToDouble(), 1, 1,
              const [Color(0xFF9AF4EC), Color(0xFFB0F8C8), Color(0xFFD0C4FF)][i % 3].withValues(alpha: 0.85 * math.sin(k * math.pi)));
        }
      case 'blackhall':
        for (final x in [w * 0.36, w * 0.64]) {
          c.drawCircle(Offset(x, hy - h * 0.14), h * (0.09 + 0.012 * math.sin(t * 9 + x)), fill(const Color(0x18B060FF)));
          for (var i = 0; i < 5; i++) {
            final k = (t * 0.45 + i * 0.21) % 1;
            rect((x + math.sin(k * 7 + i) * 4).floorToDouble(), (hy - h * 0.16 - k * h * 0.14).floorToDouble(), 1, 1, Color.fromRGBO(210, 150, 255, 0.85 * (1 - k)));
          }
        }
      case 'snowtown':
        for (var i = 0; i < 48; i++) {
          final k = (t * (0.06 + 0.05 * r(i, 445)) + r(i, 446)) % 1;
          rect(((r(i, 447) * w * 1.1 + w * 0.02 * math.sin(t * 0.9 + i) - k * w * 0.1) % w).floorToDouble(), (k * h).floorToDouble(), r(i, 448) > 0.7 ? 2 : 1, r(i, 448) > 0.7 ? 2 : 1,
              const Color(0xE0FFFFFF));
        }
      case 'mine':
        for (var i = 0; i < 14; i++) {
          final k = (t * 0.05 + r(i, 307)) % 1;
          rect((r(i, 308) * w).floorToDouble(), (h * k).floorToDouble(), 1, 1, Color.fromRGBO(230, 200, 150, 0.4 * math.sin(k * math.pi)));
        }
      case 'cave' || 'house' || 'manor':
        final pts = kind == 'house' ? [Offset(w * 0.5, hy * 0.92)] : (kind == 'cave' ? [Offset(w * 0.18, hy * 0.62), Offset(w * 0.80, hy * 0.58)] : const <Offset>[]);
        for (final p in pts) {
          c.drawCircle(p, h * (0.10 + 0.012 * math.sin(t * 9 + p.dx) + 0.008 * math.sin(t * 23)), fill(const Color(0x14FFA040)));
          for (var i = 0; i < 4; i++) {
            final k = (t * 0.5 + i * 0.27) % 1;
            rect((p.dx + math.sin(k * 7 + i) * 5).floorToDouble(), (p.dy - k * h * 0.16).floorToDouble(), 1, 1,
                Color.fromRGBO(255, 190, 90, 0.8 * (1 - k)));
          }
        }
      case 'crystal' || 'crystal_broken':
        final cx = w * 0.5, glow = 0.5 + 0.5 * math.sin(t * 1.3);
        c.drawOval(Rect.fromCenter(center: Offset(cx, hy * 0.55), width: h * (0.46 + 0.05 * glow), height: h * (0.62 + 0.05 * glow)), fill(Color.fromRGBO(140, 210, 255, 0.05 + 0.05 * glow)));
        for (var i = 0; i < 28; i++) {
          final k = (t * 0.07 + r(i, 181)) % 1;
          rect((cx + (r(i, 182) - 0.5) * h * 0.9 + 5 * math.sin(t * 0.8 + i)).floorToDouble(), (hy + h * 0.1 - k * h * 0.5).floorToDouble(), r(i, 183) > 0.8 ? 2 : 1, 1,
              Color.fromRGBO(200, 235, 255, 0.8 * math.sin(k * math.pi)));
        }
      case 'camp':
        final f = Offset(w * 0.5, hy + h * 0.14);
        c.drawOval(Rect.fromCenter(center: f, width: h * (0.62 + 0.03 * math.sin(t * 9)), height: h * 0.22), fill(const Color(0x14FFA040)));
        for (var i = 0; i < 10; i++) {
          final k = (t * 0.42 + r(i, 184)) % 1;
          rect((f.dx + math.sin(k * 6 + i * 2) * h * 0.05).floorToDouble(), (f.dy - h * 0.05 - k * h * 0.36).floorToDouble(), 1, 1, Color.fromRGBO(255, 190, 90, 0.9 * (1 - k)));
        }
        for (var i = 0; i < 12; i++) {
          rect((r(i, 185) * w).floorToDouble(), (r(i, 186) * hy * 0.7).floorToDouble(), 1, 1, Color.fromRGBO(255, 255, 240, 0.5 + 0.5 * math.sin(t * (1 + r(i, 187)) + i * 2)));
        }
      case 'grave':
        for (var i = 0; i < 14; i++) {
          final k = (t * 0.09 + r(i, 188)) % 1;
          final x = w * 0.84 + (r(i, 189) - 0.5) * h * 0.8 - k * h * 0.35 + 6 * math.sin(t * 1.4 + i);
          rect(x.floorToDouble(), (hy - h * 0.32 + k * h * 0.62).floorToDouble(), 2, 1, tod(leaf(const Color(0xFF8AC060), tree: true)).withValues(alpha: math.min(1, 3 * (1 - k))));
        }
      case 'void':
        for (var i = 0; i < 26; i++) {
          final a = i * 0.9 + t * (0.25 + 0.02 * (i % 5)), rad = h * (0.08 + 0.018 * i);
          rect((w * 0.5 + math.cos(a) * rad * 1.8).floorToDouble(), (h * 0.42 + math.sin(a) * rad * 0.62).floorToDouble(), 1, 1,
              Color.fromRGBO(230, 215, 255, 0.35 + 0.3 * math.sin(t * 2 + i)));
        }
      case 'birth':
        for (var i = 0; i < 24; i++) {
          final k = (t * 0.05 + r(i, 171)) % 1;
          rect(((r(i, 172) + 0.03 * math.sin(t * 0.6 + i)) * w).floorToDouble(), (h * (1 - k)).floorToDouble(), 2, 2,
              Color.fromRGBO(255, 255, 240, 0.55 * math.sin(k * math.pi)));
        }
      case 'nursery':
        for (var i = 0; i < 10; i++) {
          final k = (t * 0.04 + r(i, 173)) % 1;
          rect((w * (0.36 + 0.28 * r(i, 174)) + 4 * math.sin(t * 0.5 + i)).floorToDouble(), (h * (0.95 - 0.6 * k)).floorToDouble(), 1, 1,
              Color.fromRGBO(190, 210, 255, 0.6 * math.sin(k * math.pi)));
        }
      case 'white':
        for (var i = 0; i < 14; i++) {
          final k = (t * 0.06 + r(i, 131)) % 1;
          rect((r(i, 132) * w).floorToDouble(), (h * (1 - k)).floorToDouble(), 1, 1, Color.fromRGBO(150, 140, 130, 0.35 * math.sin(k * math.pi)));
        }
      case 'night':
        for (var i = 0; i < 18; i++) {
          final a = 0.5 + 0.5 * math.sin(t * (1.2 + r(i, 133)) + i * 2.3);
          rect((r(i, 134) * w).floorToDouble(), (r(i, 135) * h * 0.7).floorToDouble(), 1, 1, Color.fromRGBO(255, 255, 240, a));
        }
      case 'ice' || 'academy' || 'ruins':
        for (var i = 0; i < 12; i++) {
          final k = (t * 0.05 + r(i, 136)) % 1;
          rect(((r(i, 137) + 0.03 * math.sin(t * 0.7 + i)) * w).floorToDouble(), (h * (1 - k * 0.8)).floorToDouble(), 1, 1,
              Color.fromRGBO(255, 245, 210, 0.4 * math.sin(k * math.pi)));
        }
      case 'deepforest':
        for (var i = 0; i < 10; i++) {
          final k = (t * 0.07 + r(i, 138)) % 1;
          rect(((r(i, 139) + 0.04 * math.sin(t + i)) * w).floorToDouble(), (hy + (h - hy) * 0.6 * (1 - k)).floorToDouble(), 1, 1,
              Color.fromRGBO(220, 255, 140, 0.7 * math.sin(k * math.pi)));
        }
      default:
        // облака медленно плывут
        final col = switch (phase) { 2 => const Color(0xFF2A3560), 1 => const Color(0xFFF0A8A8), _ => const Color(0xFFFFFFFF) };
        for (var i = 0; i < 3; i++) {
          final s = h * (0.028 + 0.012 * i);
          final x = ((t * (1.6 + i * 0.9) + i * w * 0.41) % (w + s * 6)) - s * 3;
          cloud(x.floorToDouble(), (hy * (0.16 + 0.15 * i)).floorToDouble(), s, col.withValues(alpha: 0.55));
        }
        // зимой падает снег, осенью — листья, весной — лепестки
        if (season != 1 && const {'city', 'roa', 'whitecity', 'field', 'village', 'yard', 'road', 'forest', 'crater', 'border'}.contains(kind)) {
          final n = season == 3 ? 46 : 16;
          for (var i = 0; i < n; i++) {
            final sp = season == 3 ? 0.07 + 0.05 * r(i, 191) : 0.05 + 0.03 * r(i, 191);
            final k = (t * sp + r(i, 192)) % 1;
            final x = (r(i, 193) * w * 1.1 + w * 0.02 * math.sin(t * 0.9 + i) - k * w * 0.08) % w;
            final fl = season == 3 ? const Color(0xFFFFFFFF) : (season == 2 ? const [Color(0xFFE07828), Color(0xFFD8A030)][i % 2] : const Color(0xFFF8C0D0));
            rect(x.floorToDouble(), (k * h).floorToDouble(), r(i, 194) > 0.7 ? 2 : 1, season == 3 && r(i, 194) > 0.7 ? 2 : 1, fl.withValues(alpha: 0.85));
          }
        }
    }
  }
}

/// Готовый пейзаж: картинка в низком разрешении считается один раз, дальше только растягивается.
class Scenery {
  Image? _img;
  String _key = '';

  /// Сколько экранных точек в одном «пикселе» пейзажа.
  static const double px = 2;

  void paint(Canvas c, Size size, String kind, {double hour = 12, int season = 1, double horizon = 0.42, double t = 0, bool animate = true}) {
    if (size.width < 4 || size.height < 4) return;
    final low = Size((size.width / px).ceilToDouble(), (size.height / px).ceilToDouble());
    final phase = skyPhase(hour);
    final key = '$kind|$phase|$season|$horizon|${low.width}x${low.height}';
    if (key != _key || _img == null) {
      final rec = PictureRecorder();
      final cc = Canvas(rec);
      cc.clipRect(Offset.zero & low);
      SceneryPainter(cc, low, kind, phase, horizon: horizon, season: season).paint();
      final pic = rec.endRecording();
      _img?.dispose();
      _img = pic.toImageSync(low.width.toInt(), low.height.toInt());
      pic.dispose();
      _key = key;
    }
    c.drawImageRect(_img!, Offset.zero & low, Rect.fromLTWH(0, 0, low.width * px, low.height * px),
        Paint()..filterQuality = FilterQuality.none);
    if (animate) {
      c.save();
      c.clipRect(Offset.zero & size);
      c.scale(px);
      SceneryPainter(c, low, kind, phase, horizon: horizon, season: season).overlay(t);
      c.restore();
    }
  }

  void dispose() {
    _img?.dispose();
    _img = null;
    _key = '';
  }
}
