/// Спарринг на мечах: соперник замахивается — отбей удар в нужную сторону, а после удачного парирования — контратакуй.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/atlas.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

class SparView extends StatefulWidget {
  const SparView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<SparView> createState() => _SparViewState();
}

class _SparViewState extends State<SparView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final math.Random _rnd = math.Random();
  Duration _last = Duration.zero;

  static const _total = 10;

  int _strike = 0;
  int _dir = 0;
  double _t = -0.8; // < 0 — пауза перед замахом
  bool _blocked = false;
  bool _missed = false;
  double _counterT = 0;
  int _blocks = 0;
  int _counters = 0;
  bool _done = false;
  double _clock = 0, _sparkT = -9, _hurtT = -9, _hitT = -9;
  String _msg = 'Жми стрелку той стороны, откуда идёт удар. Отбил — сразу «Удар!».';

  GameController get ctrl => widget.ctrl;
  double get _wind => ctrl.sparWindup;

  @override
  void initState() {
    super.initState();
    _dir = _rnd.nextInt(3);
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tick(Duration now) {
    var dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > 0.1) dt = 0.016;
    if (_done) return;
    setState(() {
      _clock += dt;
      if (_counterT > 0) _counterT = math.max(0, _counterT - dt);
      _t += dt;
      if (_t >= _wind && !_blocked && !_missed) {
        // удар достиг цели — не отбил
        _missed = true;
        _hurtT = _clock;
        _msg = 'Пропустил удар!';
        ctrl.sound.sfx('hit', volume: 0.6);
      }
      if (_t >= _wind + 0.55) _next();
    });
  }

  void _next() {
    _strike++;
    if (_strike >= _total) {
      _done = true;
      final score = (_blocks * 0.75 + _counters * 0.5).round().clamp(0, 10);
      _msg = 'Отбито $_blocks из $_total, контратак $_counters. Итог: $score из 10.';
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted) ctrl.finishSpar(score);
      });
      return;
    }
    _dir = _rnd.nextInt(3);
    _t = -0.35 - _rnd.nextDouble() * 0.5;
    _blocked = false;
    _missed = false;
  }

  void _block(int d) {
    if (_done || _blocked || _missed || _t < 0) return;
    setState(() {
      if (d == _dir && _t > _wind * 0.35) {
        _blocked = true;
        _blocks++;
        _counterT = 0.6;
        _sparkT = _clock;
        _msg = 'Отбил! Быстро — «Удар!»';
        ctrl.sound.sfx('slash2', volume: 0.6);
      } else {
        _missed = true;
        _msg = d == _dir ? 'Слишком рано!' : 'Не та сторона!';
        ctrl.sound.sfx('cancel', volume: 0.5);
      }
    });
  }

  void _counter() {
    if (_counterT <= 0 || _done) return;
    setState(() {
      _counters++;
      _hitT = _clock;
      _counterT = 0;
      _msg = 'Контратака!';
      ctrl.sound.sfx('slash', volume: 0.7);
    });
  }

  /// Спрайт соперника.
  String get _foe => switch (ctrl.sparId) {
        'paul' || 'paul_kid' => 'char:father',
        'eris' => 'char:noble_girl',
        'dummy' => 'obj:scarecrow',
        final id => 'char:$id',
      };

  @override
  Widget build(BuildContext context) {
    return MiniStage(
      ctrl: ctrl,
      kind: 'yard',
      dim: 0,
      horizon: 0.42,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _SparPainter(this))),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: MiniTop(
            title: 'Спарринг: ${ctrl.sparName}',
            score: 'Удар ${math.min(_strike + 1, _total)} из $_total · отбито $_blocks',
            msg: _msg,
            done: _done,
          ),
        ),
        if (!_done) ...[
          for (final (i, icon, x, y) in const [(0, Icons.arrow_back, 18.0, 22.0), (1, Icons.arrow_upward, 88.0, 92.0), (2, Icons.arrow_forward, 158.0, 22.0)])
            Positioned(
              left: x,
              bottom: y,
              child: SafeArea(child: RoundAction(icon: icon, label: '', size: 78, onTap: () => _block(i))),
            ),
          Positioned(
            right: 22,
            bottom: 22,
            child: SafeArea(child: RoundAction(icon: Icons.flash_on, label: 'Удар!', on: _counterT > 0, onTap: _counter)),
          ),
        ],
      ]),
    );
  }
}

class _SparPainter extends CustomPainter {
  _SparPainter(this.st);
  final _SparViewState st;

  Atlas get a => st.widget.sheets;

  void _blade(Canvas c, Offset from, double ang, double len, Color color) {
    final d = Offset(math.cos(ang), math.sin(ang));
    c.drawLine(from - d * len * 0.14, from + d * len * 0.06, Paint()
      ..color = const Color(0xFF6A4426)
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round);
    c.drawLine(from + d * len * 0.05, from + d * len, Paint()
      ..color = const Color(0xFF20242E)
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round);
    c.drawLine(from + d * len * 0.05, from + d * len, Paint()
      ..color = color
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round);
  }

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height;
    c.clipRect(Offset.zero & z);
    final now = st._clock;
    final k = st._t <= 0 ? 0.0 : (st._t / st._wind).clamp(0.0, 1.0);
    final swing = st._t > 0 && !st._blocked && !st._missed;
    final hitAge = now - st._hitT, hurtAge = now - st._hurtT, sparkAge = now - st._sparkT;
    final fh = h * 0.46;
    final shake = hitAge < 0.3 ? math.sin(hitAge * 70) * 7 * (1 - hitAge / 0.3) : 0.0;
    // к концу замаха соперник подаётся вперёд
    final foot = Offset(w / 2 + shake, h * 0.70 + (st._blocked || st._missed ? 0 : k * k * 12));
    c.drawOval(Rect.fromCenter(center: foot, width: fh * 0.7, height: fh * 0.13), Paint()..color = const Color(0x55000000));
    final nat = a.naturalSize(st._foe);
    final fw = fh * nat.width / nat.height;
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    if (hitAge < 0.12) paint.colorFilter = const ColorFilter.mode(Color(0xC0FFFFFF), BlendMode.srcATop);
    a.draw(c, st._foe, Rect.fromLTWH(foot.dx - fw / 2, foot.dy - fh, fw, fh), frame: st._foe.startsWith('obj') ? 0 : (swing && k > 0.8 ? 16 : 0), paint: paint);
    // откуда удар: слева, сверху, справа (со стороны игрока)
    final body = foot - Offset(0, fh * 0.45);
    if (swing) {
      final (from, a0, a1) = switch (st._dir) {
        0 => (body + Offset(-fh * 0.36, 0), math.pi * 1.15, math.pi * 0.70),
        1 => (body + Offset(0, -fh * 0.40), -math.pi * 0.62, -math.pi * 0.40),
        _ => (body + Offset(fh * 0.36, 0), -math.pi * 0.15, math.pi * 0.30),
      };
      final heat = Color.lerp(const Color(0xFFD8DEE8), const Color(0xFFFF5A3A), k)!;
      _blade(c, from, a0 + (a1 - a0) * k * k, fh * 0.52, heat);
      final o = body + switch (st._dir) { 0 => Offset(-w * 0.20, 0), 1 => Offset(0, -h * 0.30), _ => Offset(w * 0.20, 0) };
      final r = 34 * (1.5 - 0.5 * k);
      c.drawCircle(o, 30, Paint()..color = Color.lerp(const Color(0x40FFFFFF), const Color(0x90E03A20), k)!);
      c.drawArc(Rect.fromCircle(center: o, radius: r), -math.pi / 2, math.pi * 2 * k, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..color = k > 0.35 ? const Color(0xFFFFD648) : const Color(0xFFB8BCC8));
      final d = switch (st._dir) { 0 => const Offset(1, 0), 1 => const Offset(0, 1), _ => const Offset(-1, 0) };
      final n = Offset(-d.dy, d.dx);
      c.drawPath(
          Path()
            ..moveTo((o + d * 16).dx, (o + d * 16).dy)
            ..lineTo((o - d * 10 + n * 14).dx, (o - d * 10 + n * 14).dy)
            ..lineTo((o - d * 10 - n * 14).dx, (o - d * 10 - n * 14).dy)
            ..close(),
          Paint()..color = Colors.white);
    } else if (!st._foe.startsWith('obj')) {
      _blade(c, body + Offset(fh * 0.24, fh * 0.12), -math.pi * 0.32, fh * 0.46, const Color(0xFFD8DEE8));
    }
    // искры парирования
    if (sparkAge < 0.45) {
      final s = sparkAge / 0.45, o = body + switch (st._dir) { 0 => Offset(-fh * 0.34, 0), 1 => Offset(0, -fh * 0.36), _ => Offset(fh * 0.34, 0) };
      for (var i = 0; i < 12; i++) {
        final ang = i * math.pi / 6 + 0.2;
        final d = Offset(math.cos(ang), math.sin(ang));
        c.drawLine(o + d * (14 + 60 * s), o + d * (24 + 78 * s), Paint()
          ..color = Color.fromRGBO(255, 226, 120, 1 - s)
          ..strokeWidth = 4 * (1 - s) + 1);
      }
    }
    // герой со спины
    final hh = h * 0.40;
    final lunge = hitAge < 0.3 ? math.sin(hitAge / 0.3 * math.pi) * h * 0.10 : 0.0;
    final jolt = hurtAge < 0.3 ? math.sin(hurtAge * 60) * 9 * (1 - hurtAge / 0.3) : 0.0;
    a.draw(c, 'char:${st.ctrl.state.hero.sprite}', Rect.fromLTWH(w / 2 - hh * 1.02 + jolt + lunge * 0.8, h * 1.08 - hh - lunge, hh, hh), frame: hitAge < 0.3 ? 17 : 12);
    if (hitAge < 0.3) {
      final s = hitAge / 0.3;
      c.drawArc(Rect.fromCircle(center: body, radius: fh * 0.42), math.pi * (0.95 - s), math.pi * 0.7, false, Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12 * (1 - s) + 2
        ..strokeCap = StrokeCap.round
        ..color = Color.fromRGBO(255, 255, 255, 1 - s * 0.7));
    }
    if (hurtAge < 0.35) {
      c.drawRect(Offset.zero & z, Paint()..color = Color.fromRGBO(200, 30, 20, 0.35 * (1 - hurtAge / 0.35)));
    }
    // счёт контратак — мечи внизу
    for (var i = 0; i < st._counters; i++) {
      a.draw(c, 'icon:iron_sword', Rect.fromLTWH(w / 2 - st._counters * 11 + i * 22, h * 0.20, 26, 26));
    }
  }

  @override
  bool shouldRepaint(covariant _SparPainter old) => true;
}
