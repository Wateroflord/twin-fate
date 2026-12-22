/// Рыбалка: поплавок бегает по шкале — подсекай, когда он в зелёной зоне. Три заброса.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/atlas.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

class FishingView extends StatefulWidget {
  const FishingView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<FishingView> createState() => _FishingViewState();
}

class _FishingViewState extends State<FishingView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final math.Random _rnd = math.Random();
  double _t = 0;
  double _pos = 0; // 0..1
  double _zone = 0.5; // центр зелёной зоны
  int _round = 0;
  int _hits = 0;
  int _perfect = 0;
  String _msg = 'Поплавок тянет туда-сюда. Подсекай, когда он прямо над косяком рыбы!';
  double _cooldown = 0;
  bool _done = false;

  /// Последняя подсечка: место всплеска, время и удача.
  double _splashAt = 0, _splashT = -9;
  int _luck = 0;

  double get _width => 0.26 - _round * 0.05;
  double get _speed => 0.9 + _round * 0.35;

  @override
  void initState() {
    super.initState();
    _zone = 0.25 + _rnd.nextDouble() * 0.5;
    _ticker = createTicker((d) {
      final now = d.inMicroseconds / 1e6;
      final dt = (now - _t).clamp(0.0, 0.05);
      _t = now;
      if (_done) return;
      if (_cooldown > 0) {
        _cooldown -= dt;
        if (_cooldown <= 0 && _round >= 3) {
          _done = true;
          widget.ctrl.finishFishing(_hits, _perfect);
          return;
        }
      } else {
        // поплавок «ныряет» туда-сюда, как рыба тянет
        _pos = 0.5 + 0.5 * math.sin(now * _speed * math.pi + math.sin(now * 1.7) * 0.8);
      }
      setState(() {});
    })
      ..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _strike() {
    if (_cooldown > 0 || _done) return;
    final d = (_pos - _zone).abs();
    _splashAt = _pos;
    _splashT = _t;
    _luck = d <= _width * 0.15 ? 2 : (d <= _width / 2 ? 1 : 0);
    if (d <= _width / 2) {
      _hits++;
      final perfect = d <= _width * 0.15;
      if (perfect) _perfect++;
      _msg = perfect ? 'Идеально! Рыба на крючке.' : 'Есть! Тянем…';
      widget.ctrl.sound.sfx(perfect ? 'bonus' : 'splash');
    } else {
      _msg = 'Мимо — рыба ушла глубже.';
      widget.ctrl.sound.sfx('cancel', volume: 0.6);
    }
    _round++;
    _cooldown = 0.9;
    _zone = 0.2 + _rnd.nextDouble() * 0.6;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    return MiniStage(
      ctrl: ctrl,
      kind: 'field',
      dim: 0,
      horizon: 0.40,
      child: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _strike(),
            child: CustomPaint(painter: _FishingPainter(this)),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: MiniTop(
            title: 'Рыбалка',
            score: 'Заброс ${math.min(_round + 1, 3)} из 3 · поймано $_hits',
            msg: _msg,
            done: false,
            onClose: () => ctrl.finishFishing(_hits, _perfect),
          ),
        ),
        Positioned(
          right: 22,
          bottom: 18,
          child: SafeArea(child: RoundAction(icon: Icons.phishing, label: 'Подсечь', on: _cooldown <= 0, onTap: _strike)),
        ),
      ]),
    );
  }
}

/// Причал, рыбак, леска, косяк рыбы под водой и поплавок.
class _FishingPainter extends CustomPainter {
  _FishingPainter(this.st);
  final _FishingViewState st;

  Atlas get a => st.widget.sheets;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = st._t;
    c.clipRect(Offset.zero & z);
    // вода поверх пейзажа — ближе и темнее
    final water = Rect.fromLTRB(0, h * 0.45, w, h);
    c.drawRect(Rect.fromLTRB(0, h * 0.435, w, h * 0.46), Paint()..color = const Color(0xFF8A7048));
    c.drawRect(
        water,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5AA0CC), Color(0xFF2C6A9C), Color(0xFF16406A)], stops: [0, 0.3, 1])
              .createShader(water));
    for (var i = 0; i < 40; i++) {
      final y = h * (0.47 + (i * 37 % 97) / 97 * 0.51);
      final k = (y / h - 0.45) * 1.8;
      final x = (i * 131.0 + t * (10 + 22 * k)) % (w + 80) - 40;
      c.drawLine(Offset(x, y), Offset(x + 14 + 26 * k, y), Paint()
        ..color = const Color(0x408CC8F0)
        ..strokeWidth = 2);
    }
    final x0 = w * 0.30, x1 = w * 0.84, wy = h * 0.66;
    double px(double p) => x0 + (x1 - x0) * p;
    // косяк: тени рыб кружат в зоне удачи
    if (st._cooldown <= 0) {
      final cx = px(st._zone), rw = st._width * (x1 - x0) / 2;
      c.drawOval(Rect.fromCenter(center: Offset(cx, wy + 34), width: rw * 2, height: 58), Paint()..color = const Color(0x5048D890));
      c.drawOval(Rect.fromCenter(center: Offset(cx, wy + 34), width: rw * 0.6, height: 34), Paint()..color = const Color(0x60A8FFC0));
      for (var i = 0; i < 6; i++) {
        final ang = t * (1.1 + i * 0.13) * (i.isEven ? 1 : -1) + i * 1.05;
        final f = Offset(cx + math.cos(ang) * rw * 0.72, wy + 34 + math.sin(ang) * 18);
        final dir = -math.sin(ang) * (i.isEven ? 1 : -1) >= 0 ? 1.0 : -1.0;
        final body = Paint()..color = const Color(0xC00A1E34);
        c.drawOval(Rect.fromCenter(center: f, width: 24, height: 10), body);
        c.drawPath(
            Path()
              ..moveTo(f.dx - dir * 9, f.dy)
              ..lineTo(f.dx - dir * 18, f.dy - 6)
              ..lineTo(f.dx - dir * 18, f.dy + 6)
              ..close(),
            body);
      }
    }
    // причал
    final wood = Paint()..color = const Color(0xFF7A5230), dark = Paint()..color = const Color(0xFF4A301C), light = Paint()..color = const Color(0xFF9A6C42);
    for (final x in [w * 0.03, w * 0.20]) {
      c.drawRect(Rect.fromLTWH(x, h * 0.70, 12, h * 0.3), dark);
    }
    c.drawRect(Rect.fromLTWH(0, h * 0.66, w * 0.235, h * 0.085), dark);
    for (var i = 0; i < 7; i++) {
      c.drawRect(Rect.fromLTWH(w * 0.0335 * i, h * 0.66, w * 0.0335 - 2, h * 0.055), i.isEven ? wood : light);
    }
    // рыбак
    final hh = h * 0.30;
    a.draw(c, 'char:${st.widget.ctrl.state.hero.sprite}', Rect.fromLTWH(w * 0.09, h * 0.675 - hh, hh, hh), frame: 8);
    final barrel = a.objectSrc('bucket');
    if (barrel != null) c.drawImageRect(a.objects, barrel, Rect.fromLTWH(w * 0.03, h * 0.675 - barrel.height * 2.6, barrel.width * 2.6, barrel.height * 2.6), a.px);
    // удочка и леска
    final since = t - st._splashT;
    final pull = since < 0.5 ? math.sin(since / 0.5 * math.pi) : 0.0;
    final hand = Offset(w * 0.09 + hh * 0.82, h * 0.675 - hh * 0.34), tip = Offset(w * 0.275, h * (0.33 - 0.07 * pull));
    c.drawLine(hand, tip, Paint()
      ..color = const Color(0xFF3A2414)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round);
    c.drawLine(hand, tip, Paint()
      ..color = const Color(0xFFB07C44)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round);
    final idle = st._cooldown > 0;
    final b = Offset(px(idle ? st._splashAt : st._pos), wy + math.sin(t * 5) * 2 - pull * 26);
    c.drawPath(
        Path()
          ..moveTo(tip.dx, tip.dy)
          ..quadraticBezierTo((tip.dx + b.dx) / 2, (tip.dy + b.dy) / 2 + 26 * (1 - pull), b.dx, b.dy),
        Paint()
          ..color = const Color(0xC0F0F4FF)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.3);
    // круги на воде и поплавок
    for (var k = 0; k < 2; k++) {
      final r = (t * 0.9 + k * 0.5) % 1;
      c.drawOval(
          Rect.fromCenter(center: Offset(b.dx, wy + 7), width: 16 + 40 * r, height: 5 + 12 * r),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.6
            ..color = Color.fromRGBO(200, 230, 255, (1 - r) * 0.7));
    }
    c.drawCircle(b, 9, Paint()..color = const Color(0xFFF4F4F4));
    c.drawArc(Rect.fromCircle(center: b, radius: 9), math.pi, math.pi, true, Paint()..color = const Color(0xFFE0483A));
    c.drawCircle(b, 9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = const Color(0xFF20242E));
    // всплеск и рыба в воздухе
    if (since >= 0 && since < 0.9) {
      final s = since / 0.9, o = Offset(px(st._splashAt), wy);
      for (var k = 0; k < 11; k++) {
        final ang = -math.pi * (0.12 + 0.76 * k / 10);
        final v = 40 + (k * 29 % 40);
        final p = o + Offset(math.cos(ang) * v * s * 1.5, math.sin(ang) * v * 2.2 * s + 150 * s * s);
        c.drawCircle(p, 4.5 * (1 - s) + 1, Paint()..color = Color.fromRGBO(200, 232, 255, 1 - s));
      }
      if (st._luck > 0) {
        final sz = st._luck == 2 ? 66.0 : 52.0;
        final f = Offset.lerp(o, Offset(w * 0.20, h * 0.52), s)! - Offset(0, math.sin(s * math.pi) * h * 0.30);
        c.save();
        c.translate(f.dx, f.dy);
        c.rotate(s * 5);
        a.draw(c, 'icon:fish', Rect.fromCenter(center: Offset.zero, width: sz, height: sz));
        c.restore();
      }
    }
  }

  @override
  bool shouldRepaint(covariant _FishingPainter old) => true;
}
