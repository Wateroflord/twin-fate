/// Живая картинка к справке: маленькая пиксельная сценка показывает, о чём речь.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'text_cache.dart';
import 'theme.dart';

/// Сценка 60×50 пикселей, растянутая до [size].
class HintArt extends StatefulWidget {
  const HintArt({super.key, required this.id, required this.sheets, this.scale = 2, this.hero = 'hero'});
  final String id;
  final SpriteSheets sheets;
  final double scale;
  final String hero;

  @override
  State<HintArt> createState() => _HintArtState();
}

class _HintArtState extends State<HintArt> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600))..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(border: Border.all(color: Pal.goldDim, width: 1.5)),
        child: RepaintBoundary(
          child: CustomPaint(size: Size(60 * widget.scale, 50 * widget.scale), painter: _ArtPainter(widget.id, widget.sheets, _t, widget.scale, widget.hero)),
        ),
      );
}

class _ArtPainter extends CustomPainter {
  _ArtPainter(this.id, this.atlas, this.time, this.k, this.hero) : super(repaint: time);
  final String id;
  final SpriteSheets atlas;
  final Animation<double> time;
  final double k;
  final String hero;

  late Canvas c;
  double get t => time.value;

  static const _gold = Color(0xFFFFD24A), _blue = Color(0xFF7AD0FF);

  /// Доля от [a] до [b] внутри круга анимации.
  double _part(double a, double b) => ((t - a) / (b - a)).clamp(0.0, 1.0);
  double get _sec => t * 3.6;

  void _spr(String s, double x, double y, double size, {int frame = 0, bool flip = false, double a = 1}) {
    final (img, src) = atlas.source(s, frame);
    if (src == null || a <= 0) return;
    final h = size * src.height / src.width;
    final p = Paint()
      ..filterQuality = FilterQuality.none
      ..color = Color.fromRGBO(255, 255, 255, a);
    final dst = Rect.fromLTWH(x - size / 2, y - h, size, h);
    if (flip) {
      c.save();
      c.translate(x, 0);
      c.scale(-1, 1);
      c.drawImageRect(img, src, Rect.fromLTWH(-size / 2, y - h, size, h), p);
      c.restore();
    } else {
      c.drawImageRect(img, src, dst, p);
    }
  }

  void _text(String s, double x, double y, Color col, {double size = 6}) {
    final tp = TextCache.get(
        'art|$s|$size|${col.toARGB32()}|$k',
        () => TextPainter(
              text: TextSpan(
                  text: s,
                  style: TextStyle(
                      fontFamily: pixelFont,
                      fontWeight: FontWeight.bold,
                      fontSize: size,
                      height: 1,
                      color: col,
                      shadows: const [Shadow(offset: Offset(0.5, 0.5)), Shadow(offset: Offset(-0.5, 0.5)), Shadow(offset: Offset(0.5, -0.5)), Shadow(offset: Offset(-0.5, -0.5))])),
              textDirection: TextDirection.ltr,
            )..layout());
    tp.paint(c, Offset(x - tp.width / 2, y - tp.height / 2));
  }

  void _fill(Color a, [Color? low]) {
    c.drawRect(const Rect.fromLTWH(0, 0, 60, 50), Paint()..color = a);
    if (low != null) c.drawRect(const Rect.fromLTWH(0, 22, 60, 28), Paint()..color = low);
  }

  void _grass() {
    _fill(const Color(0xFF8DB544));
    final p = Paint()..color = const Color(0xFF6F9A34);
    for (var i = 0; i < 16; i++) {
      final x = (i * 37 % 58).toDouble(), y = (i * 23 % 47).toDouble();
      c.drawRect(Rect.fromLTWH(x, y, 2, 1), p);
      c.drawRect(Rect.fromLTWH(x + 1, y - 1, 1, 1), p);
    }
  }

  void _stage() => _fill(const Color(0xFF2A3560), const Color(0xFF6B5A44));

  void _ring(double x, double y, double r, Color col, [double w = 1.2]) => c.drawCircle(
      Offset(x, y),
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = w
        ..color = col);

  void _star(double x, double y, double r, Color col) {
    final p = Path()
      ..moveTo(x, y - r)
      ..quadraticBezierTo(x, y, x + r, y)
      ..quadraticBezierTo(x, y, x, y + r)
      ..quadraticBezierTo(x, y, x - r, y)
      ..quadraticBezierTo(x, y, x, y - r);
    c.drawPath(p, Paint()..color = col);
  }

  void _diamonds(double x, double y, int on, int all) {
    for (var i = 0; i < all; i++) {
      final cx = x + (i - (all - 1) / 2) * 6;
      final p = Path()
        ..moveTo(cx, y - 2.4)
        ..lineTo(cx + 2.4, y)
        ..lineTo(cx, y + 2.4)
        ..lineTo(cx - 2.4, y)
        ..close();
      c.drawPath(p, Paint()..color = i < on ? _gold : const Color(0xFF30303C));
    }
  }

  void _bar(double x, double y, double w, double v, Color col) {
    c.drawRect(Rect.fromLTWH(x, y, w, 4), Paint()..color = const Color(0xFF10141F));
    c.drawRect(Rect.fromLTWH(x + 0.7, y + 0.7, (w - 1.4) * v, 2.6), Paint()..color = col);
  }

  /// Шаг героя: 4 кадра.
  int _step(double perSec) => (_sec * perSec).floor() % 4;

  void _finger(double x, double y, double press) {
    final r = 3.4 - press;
    c.drawCircle(Offset(x, y), r, Paint()..color = const Color(0xCCFFFFFF));
    _ring(x, y, r + 1 + press * 3, Color.fromRGBO(255, 255, 255, 0.8 * (1 - press)), 0.8);
  }

  @override
  void paint(Canvas canvas, Size size) {
    c = canvas;
    c.save();
    c.scale(k);
    c.clipRect(const Rect.fromLTWH(0, 0, 60, 50));
    _scene();
    c.restore();
  }

  void _scene() {
    switch (id) {
      case 'walk':
        _grass();
        final go = _part(0.18, 0.72);
        final x = 12 + 34 * go, y = 24 + 16 * go;
        if (t > 0.1 && go < 1) c.drawOval(Rect.fromCenter(center: const Offset(46, 40), width: 12, height: 6), Paint()..style = PaintingStyle.stroke..strokeWidth = 1.1..color = _gold);
        _spr(hero, x, y, 16, frame: go > 0 && go < 1 ? 8 + _step(8) : 0);
        if (t < 0.2) _finger(46, 40, _part(0.06, 0.14));
      case 'plan':
        _fill(const Color(0xFFB89A60));
        final road = Paint()..color = const Color(0xFFE0CC98);
        c.drawRect(const Rect.fromLTWH(0, 24, 60, 5), road);
        c.drawRect(const Rect.fromLTWH(28, 0, 5, 50), road);
        for (final (i, h) in const ['house_red', 'house_orange', 'house_wood', 'house_beige'].indexed) {
          _spr('obj:$h', i.isEven ? 14 : 46, i < 2 ? 21 : 46, 19);
        }
        final n = (t * 4).floor() % 4;
        final px = n.isEven ? 14.0 : 46.0, py = n < 2 ? 12.0 : 37.0;
        c.drawCircle(Offset(px, py), 5.5, Paint()..color = const Color(0xF0202A48));
        _ring(px, py, 5.5, _gold);
        _spr('icon:${const ['bag', 'hammer', 'scroll', 'i_potion'][n]}', px, py + 4, 8);
      case 'combo':
        _stage();
        final v = _part(0, 0.6), hit = _part(0.66, 0.8);
        _spr(hero, 18 + 8 * hit, 38, 16, frame: hit > 0 && hit < 1 ? 18 : 8);
        _spr('rudeus', 14 + 8 * hit, 44, 16, frame: hit > 0 && hit < 1 ? 18 : 8);
        _spr('mob:boar', 46 + (hit > 0 && t < 0.8 ? math.sin(_sec * 60) : 0), 44, 22, frame: 4);
        _bar(8, 4, 44, v, v >= 1 ? _gold : _blue);
        if (hit > 0) {
          _text('КОМБО!', 30, 15, _gold, size: 8);
          for (var i = 0; i < 5; i++) {
            _star(46 + 10 * math.cos(i * 1.26 + t * 9), 36 + 8 * math.sin(i * 1.26 + t * 9), 3 * (1 - _part(0.8, 1)), _gold);
          }
        }
      case 'break':
        _stage();
        final left = 4 - (t * 6).floor().clamp(0, 4);
        final broken = left == 0;
        _spr('mob:cyclops', 30 + (broken ? math.sin(_sec * 30) * 0.8 : 0), 42, 28, a: broken && t < 0.72 ? 0.6 : 1);
        _diamonds(30, 46, left, 4);
        if (broken) _text('ПРОБОЙ!', 30, 9, const Color(0xFFFF8A5A), size: 8);
      case 'weak':
        _stage();
        final fly = _part(0.1, 0.4);
        _spr('mob:treant', 43, 44, 26, frame: 4);
        if (fly < 1) {
          _spr('icon:sp_fire', 10 + 30 * fly, 36, 13);
        } else {
          _text('×1.5', 42, 12, const Color(0xFFFFB04A), size: 9);
          _star(43, 32, 9 * (1 - _part(0.4, 0.6)), const Color(0xFFFFE08A));
        }
      case 'rows':
        _stage();
        c.drawRect(const Rect.fromLTWH(24, 22, 14, 28), Paint()..color = const Color(0x44FF9A5A));
        c.drawRect(const Rect.fromLTWH(42, 22, 14, 28), Paint()..color = const Color(0x447AD0FF));
        final sw = _part(0.45, 0.6);
        final x = 31 + 18 * sw;
        _spr(hero, 31, 34, 14, frame: 4);
        _spr('rudeus', x, 47, 14, frame: sw > 0 && sw < 1 ? 8 + _step(8) : 4);
        _spr('tutor', 49, 34, 14, frame: 4);
        _spr('mob:wolf', 11, 44, 20, frame: 8 + _step(4));
        _text('перед', 31, 18, const Color(0xFFFFB98A), size: 5);
        _text('зад', 49, 18, _blue, size: 5);
      case 'signature':
        _fill(const Color(0xFF6A1E2A));
        for (var i = 0; i < 7; i++) {
          c.drawRect(Rect.fromLTWH((i * 19 + _sec * 60) % 80 - 20, 4.0 + i * 7, 18, 1), Paint()..color = const Color(0x66FFFFFF));
        }
        _spr('face:noble_girl', 22, 44, 36);
        _text('Умение', 46, 12, _gold, size: 5);
        _text('${3 - (t * 3).floor()}', 46, 30, Colors.white, size: 14);
      case 'elite':
        _grass();
        final g = 0.5 + 0.5 * math.sin(_sec * 4);
        c.drawCircle(const Offset(30, 28), 17 + g * 2, Paint()..color = Color.fromRGBO(255, 210, 74, 0.25 + 0.2 * g));
        _spr('mob:wolf', 30, 42, 30, frame: _step(4));
        for (var i = 0; i < 4; i++) {
          _star(14 + i * 11, 12 + (i.isEven ? 5 : 26), 3.4 * math.sin((_sec * 1.2 + i * 0.7) % math.pi), _gold);
        }
      case 'speed':
        _stage();
        final n = (t * 3).floor();
        final sp = const [3.0, 6.0, 12.0][n];
        final at = (_sec * sp / 3) % 1;
        _spr('mob:slime', 44, 42, 20, frame: 4);
        _spr(hero, 14 + 18 * math.sin(at * math.pi), 42, 16, frame: at > 0.35 && at < 0.65 ? 18 : 8 + _step(sp));
        _text('×${n + 1}', 30, 11, _gold, size: 11);
      case 'weather':
        _fill(const Color(0xFF3A4A68), const Color(0xFF4E7040));
        for (var i = 0; i < 22; i++) {
          final y = (i * 17 + _sec * 90) % 60 - 5, x = (i * 29 % 66) - y * 0.15;
          c.drawRect(Rect.fromLTWH(x, y, 0.8, 5), Paint()..color = const Color(0xAABFE0FF));
        }
        _spr('icon:sp_water', 18, 40, 16);
        _spr('icon:sp_fire', 42, 40, 16);
        _text('+20%', 18, 44, const Color(0xFF9AE08A), size: 6);
        _text('−20%', 42, 44, const Color(0xFFFF8A7A), size: 6);
      case 'timing':
        _stage();
        final s = _part(0.05, 0.55);
        final hit = t > 0.55 && t < 0.9;
        _spr('mob:boar', 30 + (hit ? math.sin(_sec * 40) * 0.8 : 0), 44, 24, frame: 4);
        _ring(30, 32, 9, const Color(0x99FFFFFF), 1);
        if (!hit) _ring(30, 32, 24 - 15 * s, _gold, 1.6);
        if (hit) {
          _ring(30, 32, 9 + 16 * _part(0.55, 0.8), Color.fromRGBO(255, 224, 120, 1 - _part(0.55, 0.85)), 2);
          _text('ИДЕАЛЬНО!', 30, 9, _gold, size: 7);
          _finger(50, 44, _part(0.55, 0.65));
        }
      case 'medals':
        _fill(const Color(0xFF1C2440));
        for (final (i, col) in const [Color(0xFFD88A4A), Color(0xFFD0D8E0), _gold].indexed) {
          final p = _part(0.1 + i * 0.18, 0.2 + i * 0.18);
          if (p <= 0) continue;
          final x = 14.0 + i * 16, r = 6.5 * (p < 1 ? 0.4 + p * 0.8 : 1);
          c.drawRect(Rect.fromLTWH(x - 2, 8, 4, 12), Paint()..color = const Color(0xFFB03A3A));
          c.drawCircle(Offset(x, 26), r + 1, Paint()..color = const Color(0xFF20160A));
          c.drawCircle(Offset(x, 26), r, Paint()..color = col);
          _star(x, 26, 3.6, Colors.white);
        }
        if (t > 0.65) _text('3 из 3!', 30, 42, _gold, size: 7);
      case 'runes':
        _fill(const Color(0xFF2A2438));
        final n = (t * 4).floor();
        for (final (i, s) in const ['sp_fire', 'sp_water', 'sp_wind'].indexed) {
          final x = 12.0 + i * 18, on = i < n;
          c.drawRect(Rect.fromLTWH(x - 7, 14, 14, 20), Paint()..color = on ? const Color(0xFF6A5AA0) : const Color(0xFF454058));
          _spr('icon:$s', x, 30, 12, a: on ? 1 : 0.35);
          _text('${i + 1}', x, 41, on ? _gold : const Color(0xFF6A6480), size: 6);
        }
      case 'secrets':
        _grass();
        final open = t > 0.5;
        if (open) _spr('obj:chest', 40, 38, 16);
        for (var i = 0; i < 4; i++) {
          _star(40 + 7 * math.cos(i * 1.6 + _sec), 30 + 6 * math.sin(i * 1.6 + _sec), 3.2 * math.sin((_sec * 1.5 + i) % math.pi), _gold);
        }
        _spr(hero, 8 + 14 * _part(0.05, 0.45), 38, 16, frame: t < 0.45 ? 8 + _step(8) : 8);
      case 'class' || 'master':
        _fill(const Color(0xFF241E3A));
        final n = (t * 4).floor();
        for (final (i, s) in const ['i_iron_sword', 'i_mage_staff', 'i_guardian_armor', 'i_swift_boots'].indexed) {
          final x = i.isEven ? 17.0 : 43.0, y = i < 2 ? 14.0 : 36.0;
          final on = i == n;
          c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 19, height: 18), Paint()..color = on ? const Color(0xFF5A4A1A) : const Color(0xFF302A4A));
          _spr('icon:$s', x, y + 7, 14, a: on ? 1 : 0.55);
          if (on && id == 'master') _star(x + 8, y - 7, 5, _gold);
        }
      case 'sets':
        _fill(const Color(0xFF1E2A3A));
        final n = (t * 4).floor().clamp(0, 3);
        final line = Paint()..strokeWidth = 1.4;
        for (var i = 0; i < 2; i++) {
          c.drawLine(Offset(12.0 + i * 18, 22), Offset(30.0 + i * 18, 22), line..color = i + 1 < n ? _gold : const Color(0xFF3A4660));
        }
        for (final (i, s) in const ['i_guardian_armor', 'i_guardian_steel', 'ring'].indexed) {
          final x = 12.0 + i * 18;
          c.drawCircle(Offset(x, 22), 8, Paint()..color = i < n ? const Color(0xFF4A3E1A) : const Color(0xFF2A3448));
          _spr('icon:$s', x, 28, 12, a: i < n ? 1 : 0.5);
        }
        if (n >= 2) _text(n == 2 ? '+ статы' : '+ свойство!', 30, 41, _gold, size: 6);
      case 'runes_gear':
        _fill(const Color(0xFF3A241A));
        final p = _part(0.1, 0.5);
        _spr('icon:i_iron_sword', 30, 40, 28);
        _spr('icon:gem_purple', 30, 10 + 18 * p, 11, a: p < 1 ? 1 : 0.0);
        if (p >= 1) {
          c.drawCircle(const Offset(30, 26), 16, Paint()..color = Color.fromRGBO(190, 120, 255, 0.35 * (1 - _part(0.5, 1))));
          _star(36, 18, 5 * (1 - _part(0.6, 0.9)), Colors.white);
        }
      case 'choices':
        _fill(const Color(0xFF2A3048));
        final n = (t * 2).floor();
        _spr('face:hero', 14, 34, 22);
        for (var i = 0; i < 2; i++) {
          final r = RRect.fromRectAndRadius(Rect.fromLTWH(29, 10.0 + i * 17, 27, 12), const Radius.circular(2));
          c.drawRRect(r, Paint()..color = i == n ? const Color(0xFF5A4A1A) : const Color(0xFF1A2036));
          c.drawRRect(r, Paint()..style = PaintingStyle.stroke..color = i == n ? _gold : const Color(0xFF4A5270));
          _text(i == 0 ? 'Да' : 'Нет', 42.5, 16.2 + i * 17, i == n ? _gold : const Color(0xFF8A92B0), size: 6);
        }
      case 'legend':
        _fill(const Color(0xFF2A2230), const Color(0xFF4A3A40));
        final p = _part(0, 0.5);
        _spr('boss:stone_tyrant', 32, 48, 44, frame: (_sec * 5).floor(), a: 0.25 + 0.75 * p);
        _spr(hero, 8, 48, 12, frame: 8);
      case 'finds':
        _grass();
        final x = 6 + 26 * _part(0.05, 0.5);
        if (t < 0.5) {
          _star(38, 34, 5 * (0.6 + 0.4 * math.sin(_sec * 6)), _gold);
          _star(43, 30, 3 * (0.6 + 0.4 * math.cos(_sec * 6)), Colors.white);
        } else {
          _spr('icon:coin', 38, 26 - 8 * _part(0.5, 0.7), 12, a: 1 - _part(0.8, 1));
        }
        _spr(hero, x, 42, 16, frame: t < 0.5 ? 8 + _step(8) : 8);
      case 'treasure':
        _fill(const Color(0xFF3A3020));
        final p = _part(0.1, 0.45);
        for (var i = 0; i < 3; i++) {
          final from = Offset(const [8.0, 52.0, 30.0][i], const [12.0, 12.0, 48.0][i]);
          final to = Offset(24.0 + i * 6, 26);
          final o = Offset.lerp(from, to, p)!;
          _spr('icon:i_map_scrap', o.dx, o.dy + 7, 15);
        }
        if (p >= 1) {
          c.drawRect(const Rect.fromLTWH(12, 10, 36, 30), Paint()..color = const Color(0xFFD8B878));
          final pen = Paint()..color = const Color(0xFFC83028)..strokeWidth = 2;
          final q = _part(0.5, 0.65);
          c.drawLine(const Offset(33, 22), Offset(33 + 8 * q, 22 + 8 * q), pen);
          if (q >= 1) c.drawLine(const Offset(41, 22), const Offset(33, 30), pen);
          for (var i = 0; i < 4; i++) {
            c.drawRect(Rect.fromLTWH(16.0 + i * 4, 34 - i * 2.0, 2, 1), Paint()..color = const Color(0xFF6A4A20));
          }
        }
      case 'home':
        _grass();
        _spr('obj:house_orange', 30, 46, 44);
        final n = (t * 5).floor();
        for (var i = 0; i < n.clamp(0, 5); i++) {
          _star(10.0 + i * 10, 6, 3.4, _gold);
        }
      case 'revive':
        _fill(const Color(0xFF2A1830), const Color(0xFF3E2A3E));
        final fall = _part(0.2, 0.32), up = _part(0.5, 0.62);
        final a = (fall - up) * 1.5;
        c.save();
        c.translate(30, 45);
        c.rotate(a);
        _spr('mob:skull', 0, 0, 28, frame: 0);
        c.restore();
        _bar(14, 5, 32, t < 0.2 ? 1 - t * 5 : t < 0.5 ? 0 : 0.35, const Color(0xFFE05040));
        if (t > 0.62) _text('35%', 30, 14, const Color(0xFFFF9A8A), size: 6);
      case 'ngplus':
        _fill(const Color(0xFF1E2440));
        c.drawArc(Rect.fromCircle(center: const Offset(30, 25), radius: 16), _sec * 1.7, 4.6, false,
            Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = _gold);
        _spr(hero, 30, 34, 18, frame: _step(5));
        _text('+1', 48, 42, _gold, size: 8);
      case 'gauntlet':
        _stage();
        final n = (t * 3).floor();
        for (final (i, s) in const ['boss_slime', 'boss_cyclops', 'fire_dragon'].indexed) {
          final x = 20.0 + i * 16 - 3;
          _spr('boss:$s', x, 44 - i * 2.0, 18, a: i < n ? 0.25 : 1, frame: (_sec * 5).floor());
          if (i < n) {
            final pen = Paint()
              ..color = const Color(0xFFFF6A5A)
              ..strokeWidth = 2;
            c.drawLine(Offset(x - 4, 31), Offset(x + 4, 39), pen);
            c.drawLine(Offset(x + 4, 31), Offset(x - 4, 39), pen);
          }
        }
        _spr(hero, 6, 46, 13, frame: 8);
      case 'abyss':
        _fill(const Color(0xFF0E0A1E));
        final f = (t * 5).floor();
        for (var i = 0; i < 6; i++) {
          final y = 6.0 + i * 8;
          c.drawRect(Rect.fromLTWH(6.0 + i * 5, y, 48.0 - i * 5, 7), Paint()..color = Color.lerp(const Color(0xFF4A3A70), const Color(0xFF181028), i / 5)!);
        }
        _spr(hero, 12.0 + f * 6, 13.0 + f * 8, 12, frame: 8 + _step(6));
        _text('${f * 5 + 5}', 48, 10, _gold, size: 9);
      case 'fastforward':
        _fill(const Color(0xFF1A2036));
        for (var i = 0; i < 6; i++) {
          final y = (i * 9 - _sec * 26) % 54 - 4;
          c.drawRect(Rect.fromLTWH(6, y, 30.0 + (i * 13) % 18, 3), Paint()..color = const Color(0xFF55608A));
        }
        c.drawRect(const Rect.fromLTWH(14, 15, 32, 20), Paint()..color = const Color(0xE6141A2E));
        for (var i = 0; i < 2; i++) {
          final x = 22.0 + i * 9 + math.sin(_sec * 8) * 1.2;
          c.drawPath(
              Path()
                ..moveTo(x, 19)
                ..lineTo(x + 8, 25)
                ..lineTo(x, 31)
                ..close(),
              Paint()..color = _gold);
        }
      case 'gallery':
        _fill(const Color(0xFF3A2A20));
        for (var i = 0; i < 2; i++) {
          final x = 5.0 + i * 27;
          c.drawRect(Rect.fromLTWH(x, 9, 23, 30), Paint()..color = _gold);
          c.drawRect(Rect.fromLTWH(x + 2, 11, 19, 26), Paint()..color = i == 0 ? const Color(0xFF6A9AC8) : const Color(0xFF2A2A50));
          _spr(i == 0 ? 'rudeus' : 'tutor', x + 11.5, 37, 16, frame: (_sec * 2).floor() % 2);
        }
      default:
        _fill(const Color(0xFF1E2440));
        _spr('icon:book', 30, 38, 26);
    }
  }

  @override
  bool shouldRepaint(_ArtPainter old) => old.id != id;
}
