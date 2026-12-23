/// Стол для карт и шашек: доски в перспективе, свеча, кружка, соперник по ту сторону.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/atlas.dart';
import 'text_cache.dart';

/// Дерево стола с дощатым узором. [top] — где начинается столешница (доля высоты).
void paintTable(Canvas c, Size z, double t, {double top = 0.5, Color wood = const Color(0xFF7A4E30)}) {
  final w = z.width, h = z.height, y0 = h * top;
  Color tone(double k) => Color.lerp(k < 0 ? const Color(0xFF1E100A) : const Color(0xFFE8B880), wood, 1 - k.abs())!;
  // тень под столом на заднем плане
  c.drawRect(Rect.fromLTRB(0, y0 - 10, w, y0), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Color(0x66000000)]).createShader(Rect.fromLTRB(0, y0 - 10, w, y0)));
  final far = (w * 0.10, w * 0.90), near = (-w * 0.06, w * 1.06);
  Path plank(double a, double b) => Path()
    ..moveTo(far.$1 + (far.$2 - far.$1) * a, y0)
    ..lineTo(far.$1 + (far.$2 - far.$1) * b, y0)
    ..lineTo(near.$1 + (near.$2 - near.$1) * b, h)
    ..lineTo(near.$1 + (near.$2 - near.$1) * a, h)
    ..close();
  const n = 7;
  for (var i = 0; i < n; i++) {
    c.drawPath(plank(i / n, (i + 1) / n), Paint()..color = tone(const [0.06, -0.06, 0.02, -0.02, 0.08, -0.08, 0.0][i]));
  }
  for (var i = 1; i < n; i++) {
    c.drawLine(Offset(far.$1 + (far.$2 - far.$1) * i / n, y0), Offset(near.$1 + (near.$2 - near.$1) * i / n, h), Paint()
      ..color = tone(-0.42)
      ..strokeWidth = 2);
  }
  // сучки и царапины
  final r = math.Random(5);
  for (var i = 0; i < 34; i++) {
    final v = r.nextDouble(), u = r.nextDouble();
    final y = y0 + (h - y0) * (0.06 + 0.92 * v), x = (far.$1 + (near.$1 - far.$1) * v) + ((far.$2 - far.$1) + ((near.$2 - near.$1) - (far.$2 - far.$1)) * v) * u;
    c.drawRect(Rect.fromLTWH(x, y, 6 + 22 * r.nextDouble() * (0.5 + v), 2), Paint()..color = tone(-0.20 - 0.12 * r.nextDouble()));
  }
  // дальняя кромка
  c.drawRect(Rect.fromLTRB(far.$1 - 3, y0 - 3, far.$2 + 3, y0 + 3), Paint()..color = tone(0.30));
  c.drawRect(Rect.fromLTRB(far.$1 - 3, y0 + 3, far.$2 + 3, y0 + 5), Paint()..color = tone(-0.35));
}

/// Свеча со светом, который чуть дрожит.
void paintCandle(Canvas c, Offset at, double t, {double k = 3}) {
  final fl = 1 + 0.05 * math.sin(t * 7.3) + 0.04 * math.sin(t * 12.1 + 1);
  final glow = at.translate(0, -k * 9), rad = k * 62 * fl;
  c.drawCircle(glow, rad, Paint()..shader = const RadialGradient(colors: [Color(0x66FFC870), Color(0x22FFA850), Color(0x00FFA850)], stops: [0, 0.45, 1]).createShader(Rect.fromCircle(center: glow, radius: rad)));
  void px(double x, double y, double w, double h, Color col) => c.drawRect(Rect.fromLTWH(at.dx + x * k, at.dy + y * k, w * k, h * k), Paint()..color = col);
  px(-5, -1, 10, 2, const Color(0xFF6A5030));
  px(-4, -2, 8, 1, const Color(0xFFC89A48));
  px(-2, -9, 4, 7, const Color(0xFFF0E4C8));
  px(1, -9, 1, 7, const Color(0xFFC8B490));
  px(-2, -6, 1, 3, const Color(0xFFFFFFF0));
  final up = (math.sin(t * 9) > 0 ? 1 : 0);
  px(-1, -12.0 - up, 2, 3.0 + up, const Color(0xFFFFB040));
  px(-0.5, -11, 1, 2, const Color(0xFFFFF2B0));
}

/// Глиняная кружка.
void paintMug(Canvas c, Offset at, {double k = 3}) {
  void px(double x, double y, double w, double h, Color col) => c.drawRect(Rect.fromLTWH(at.dx + x * k, at.dy + y * k, w * k, h * k), Paint()..color = col);
  c.drawOval(Rect.fromCenter(center: at.translate(k, 0), width: k * 15, height: k * 4), Paint()..color = const Color(0x55000000));
  px(4, -8, 4, 1, const Color(0xFF4A2A1A));
  px(7, -8, 1, 6, const Color(0xFF4A2A1A));
  px(4, -3, 4, 1, const Color(0xFF4A2A1A));
  px(-5, -10, 10, 10, const Color(0xFF20140E));
  px(-4, -9, 8, 9, const Color(0xFFB06A3C));
  px(-4, -9, 2, 9, const Color(0xFFD89058));
  px(2, -9, 2, 9, const Color(0xFF84482A));
  px(-4, -10, 8, 2, const Color(0xFFF4ECD8));
  px(-3, -11, 3, 1, const Color(0xFFFFFFFF));
  px(-4, -5, 8, 1, const Color(0xFF6A3A22));
}

/// Столбик монет.
void paintCoins(Canvas c, Offset at, int count, {double k = 3}) {
  for (var i = 0; i < count; i++) {
    final col = i ~/ 6, row = i % 6;
    final o = at.translate(col * k * 9.0 + (row.isOdd ? k * 0.6 : 0), -row * k * 2.2 + (col.isOdd ? k * 2 : 0));
    void px(double x, double y, double w, double h, Color cc) => c.drawRect(Rect.fromLTWH(o.dx + x * k, o.dy + y * k, w * k, h * k), Paint()..color = cc);
    px(-4, -2, 8, 3, const Color(0xFF3A2410));
    px(-4, -3, 8, 3, const Color(0xFFC88C2C));
    px(-3.5, -3, 7, 1.4, const Color(0xFFF8D468));
    px(-2, -3, 2, 0.8, const Color(0xFFFFF4B8));
  }
}

/// Соперник за столом: по пояс, дышит, подпрыгивает, когда рад.
void paintFoe(Canvas c, Atlas a, String sprite, Offset table, double height, double t, {double hop = 0, bool sad = false}) {
  final k = math.max(1.0, (height / 16).floorToDouble());
  final s = 16 * k;
  final y = table.dy - s * 0.80 + math.sin(t * 2) * k * 0.25 - hop * k * 2.6 + (sad ? k * 0.8 : 0);
  a.draw(c, sprite, Rect.fromLTWH((table.dx - s / 2).roundToDouble(), y.roundToDouble(), s, s), frame: 0);
}

/// Плашка с текстом на сцене.
void paintTag(Canvas c, String text, Offset at, {double size = 14, Color color = const Color(0xFFF4ECD8), String? font, bool center = false}) {
  final tp = TextCache.get('tag|$text|$size|${color.toARGB32()}|$font', () => TextPainter(
    text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontFamily: font, fontWeight: FontWeight.bold, height: 1.1)),
    textDirection: TextDirection.ltr,
  )..layout());
  final o = center ? at.translate(-tp.width / 2, 0) : at;
  c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 7, o.dy - 3, tp.width + 14, tp.height + 6), const Radius.circular(4)), Paint()..color = const Color(0xC0101628));
  tp.paint(c, o);
}
