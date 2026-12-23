/// Сборка магического доспеха (глава 13): шесть деталей, каждую нужно закрепить в нужный момент.
/// Бегунок ходит по шкале — жми «Закрепить», когда он в зелёной зоне (в золотой — идеально).
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

class ArmorView extends StatefulWidget {
  const ArmorView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<ArmorView> createState() => _ArmorViewState();
}

/// Деталь: название, кто комментирует и что говорит при удаче.
const _parts = [
  ('Ноги', 'Каменные опоры', 'Заноба', 'Стоят как скала! Ваш брат будет ходить, как статуя бога!'),
  ('Корпус', 'Каркас из манатита', 'Клифф', 'Каркас держит. Я же говорил — я гений.'),
  ('Левая рука', 'Шарниры и пластины', 'Заноба', 'Пальцы гнутся! Можно даже держать чашку. Наверное.'),
  ('Правая рука', 'Ударная перчатка', 'Клифф', 'Руна усиления встала ровно. Без моей помощи было бы криво.'),
  ('Шлем', 'Смотровая щель и руны', 'Заноба', 'Красота… Шлем, достойный витрины моей коллекции!'),
  ('Ядро маны', 'Сердце доспеха', 'Клифф', 'Ядро светится. Ровно. Не взорвётся. Почти точно не взорвётся.'),
];

class _ArmorViewState extends State<ArmorView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  Duration _last = Duration.zero;

  int _part = 0;
  double _pos = 0; // 0..1
  double _dir = 1;
  final List<int> _scores = [];
  bool _retry = false; // деталь уже перекалибровывали
  double _flash = 0, _time = 0;
  Color _flashColor = Pal.good;
  bool _done = false;
  String _msg = 'Бегунок ходит по шкале. Жми «Закрепить», когда он в зелёной зоне. Золотая середина — идеально.';

  GameController get ctrl => widget.ctrl;

  /// Скорость бегунка и ширина зон растут к ядру.
  double get _speed => 0.55 + _part * 0.12;
  double get _good => 0.22 - _part * 0.02;
  double get _perfect => 0.06 - _part * 0.004;

  /// Центр зоны: у каждой детали — своё место.
  double get _center => const [0.5, 0.62, 0.38, 0.7, 0.3, 0.5][_part];

  @override
  void initState() {
    super.initState();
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
    _time += dt;
    if (_done) {
      setState(() => _flash = math.max(0, _flash - dt * 2.5));
      return;
    }
    setState(() {
      _pos += _dir * _speed * dt;
      if (_pos >= 1) {
        _pos = 1;
        _dir = -1;
      } else if (_pos <= 0) {
        _pos = 0;
        _dir = 1;
      }
      _flash = math.max(0, _flash - dt * 2.5);
    });
  }

  void _lock() {
    if (_done) return;
    final d = (_pos - _center).abs();
    final p = _parts[_part];
    setState(() {
      if (d <= _perfect) {
        _scores.add(_retry ? 1 : 2);
        _flashColor = Pal.gold;
        _msg = '${p.$3}: «${p.$4}» — идеально!';
        ctrl.sound.sfx('clank', volume: 0.8);
        ctrl.sound.sfx('bonus', volume: 0.5);
        _nextPart();
      } else if (d <= _good / 2) {
        _scores.add(1);
        _flashColor = Pal.good;
        _msg = '${p.$3}: «${p.$4}»';
        ctrl.sound.sfx('clank', volume: 0.7);
        _nextPart();
      } else if (!_retry) {
        _retry = true;
        _flashColor = Pal.danger;
        _msg = 'Перекос! ${p.$3 == 'Клифф' ? 'Клифф' : 'Заноба'}: «Стой-стой! Отпускай, давай ещё раз».';
        ctrl.sound.sfx('cancel', volume: 0.6);
      } else {
        _scores.add(0);
        _flashColor = Pal.danger;
        _msg = 'Деталь села криво. Держится — но доспех будет слабее.';
        ctrl.sound.sfx('hit', volume: 0.5);
        _nextPart();
      }
      _flash = 1;
    });
  }

  void _nextPart() {
    _retry = false;
    if (_part + 1 >= _parts.length) {
      _done = true;
      final score = _scores.fold(0, (a, b) => a + b);
      final q = score >= 10 ? 3 : score >= 6 ? 2 : 1;
      _msg = 'Доспех собран! Очки: $score из 12. Качество: ${'★' * q}${'☆' * (3 - q)}.';
      ctrl.sound.sfx('powerup', volume: 0.8);
      Future.delayed(const Duration(milliseconds: 2600), () {
        if (mounted) ctrl.finishArmor(score);
      });
      return;
    }
    _part++;
    _pos = _part.isEven ? 0 : 1;
    _dir = _part.isEven ? 1 : -1;
  }

  @override
  Widget build(BuildContext context) {
    final p = _parts[math.min(_part, _parts.length - 1)];
    return MiniStage(
      ctrl: ctrl,
      kind: 'academy',
      dim: 0.35,
      horizon: 0.55,
      child: Stack(children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _lock(),
            child: CustomPaint(painter: _WorkshopPainter(this)),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: MiniTop(
            title: 'Магический доспех',
            score: _done ? 'Собран!' : 'Деталь ${_part + 1} из ${_parts.length} · ${p.$1}',
            msg: _msg,
            done: false,
          ),
        ),
        if (!_done) ...[
          Positioned(
            right: 130,
            bottom: 26,
            width: 330,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                decoration: panelBox(color: const Color(0xD8141A2C)),
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  Row(children: [
                    Expanded(child: Text(p.$2, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, fontFamily: pixelFont))),
                    if (_retry) const Text('последняя попытка', style: TextStyle(color: Pal.danger, fontSize: 12)),
                  ]),
                  const SizedBox(height: 6),
                  SizedBox(height: 34, child: CustomPaint(painter: _GaugePainter(_pos, _center, _good, _perfect, _done))),
                ]),
              ),
            ),
          ),
          Positioned(right: 20, bottom: 18, child: SafeArea(child: RoundAction(icon: Icons.build, label: 'Закрепить', onTap: _lock))),
        ],
      ]),
    );
  }
}

/// Мастерская: доспех на козлах, вокруг — Заноба, Клифф и близнецы. Следующая деталь мерцает на своём месте.
class _WorkshopPainter extends CustomPainter {
  _WorkshopPainter(this.st);
  final _ArmorViewState st;

  /// Куда летят искры: середины деталей на рисунке 76×86.
  static const _spots = [Offset(38, 66), Offset(38, 38), Offset(12, 42), Offset(64, 42), Offset(38, 18), Offset(38, 36)];

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = st._time, a = st.widget.sheets;
    final nat = a.naturalSize('boss:armor_build');
    final k = math.max(1.0, (h * 0.80 / nat.height * 2).floorToDouble() / 2);
    final foot = h * 0.96, mid = w * 0.30;
    final shake = st._flash > 0.6 ? math.sin(t * 90) * 2.5 * st._flash : 0.0;
    final r = Rect.fromLTWH((mid - nat.width * k / 2 + shake).roundToDouble(), (foot - nat.height * k).roundToDouble(), nat.width * k, nat.height * k);
    final built = st._scores.length;

    // круг света от ламп мастерской
    c.drawOval(Rect.fromCenter(center: Offset(mid, foot - 4), width: r.width * 1.7, height: h * 0.16), Paint()..color = const Color(0x40FFD890));

    void actor(String sprite, double x, double y, double size, int frame, String name) {
      final kk = math.max(1.0, (size / 16).floorToDouble());
      final talk = st._msg.startsWith(name) || st._msg.contains('$name:');
      final hop = talk && st._flash > 0 ? math.sin(st._flash * math.pi).abs() * kk * 2 : 0.0;
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: kk * 12, height: kk * 3), Paint()..color = const Color(0x55000000));
      a.draw(c, sprite, Rect.fromLTWH((x - 8 * kk).roundToDouble(), (y - 16 * kk - hop + math.sin(t * 2 + x) * 0.8).roundToDouble(), 16 * kk, 16 * kk), frame: frame);
    }

    actor('rudeus', w * 0.055, h * 0.82, h * 0.22, 8, 'Рудеус');
    if (st._done) {
      final g = 0.5 + 0.5 * math.sin(t * 4), rad = r.width * 0.95;
      c.drawCircle(r.center, rad, Paint()..shader = RadialGradient(colors: [Color.fromRGBO(130, 215, 255, 0.35 + 0.15 * g), const Color(0x0082D7FF)]).createShader(Rect.fromCircle(center: r.center, radius: rad)));
    }
    a.draw(c, 'boss:armor_build', r, frame: math.min(built, 6));
    if (!st._done && built < 6) {
      final blink = 0.28 + 0.22 * math.sin(t * 5);
      a.draw(c, 'boss:armor_build', r, frame: built + 1, paint: Paint()
        ..filterQuality = FilterQuality.none
        ..color = Color.fromRGBO(0, 0, 0, blink));
    }
    actor('zanoba', w * 0.125, h * 0.965, h * 0.30, 8, 'Заноба');
    actor('cliff', w * 0.475, h * 0.94, h * 0.26, 4, 'Клифф');

    // искры и вспышка на закреплённой детали
    if (st._flash > 0 && built > 0) {
      final spot = r.topLeft + _spots[(st._retry ? built : built - 1).clamp(0, 5)] * k;
      final p = 1 - st._flash;
      c.drawCircle(spot, k * (6 + 16 * p), Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..color = st._flashColor.withValues(alpha: st._flash * 0.8));
      final rnd = math.Random(built * 7);
      for (var i = 0; i < 22; i++) {
        final ang = rnd.nextDouble() * math.pi * 2, v = (0.4 + rnd.nextDouble()) * k * 34;
        final o = spot + Offset(math.cos(ang) * v * p, math.sin(ang) * v * p + 120 * p * p);
        c.drawRect(Rect.fromCenter(center: o, width: 4, height: 4), Paint()..color = Color.lerp(const Color(0xFFFFF6C8), st._flashColor, p)!.withValues(alpha: st._flash));
      }
    }
  }

  @override
  bool shouldRepaint(_WorkshopPainter old) => true;
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.pos, this.center, this.good, this.perfect, this.done);
  final double pos, center, good, perfect;
  final bool done;

  @override
  void paint(Canvas c, Size size) {
    final bar = Rect.fromLTWH(0, 8, size.width, size.height - 16);
    c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(4)), Paint()..color = const Color(0xFF1A1828));
    final gx = (center - good / 2) * size.width;
    c.drawRect(Rect.fromLTWH(gx, bar.top, good * size.width, bar.height), Paint()..color = const Color(0xAA3A8A4A));
    final px = (center - perfect) * size.width;
    c.drawRect(Rect.fromLTWH(px, bar.top, perfect * 2 * size.width, bar.height), Paint()..color = const Color(0xDDD8B25A));
    c.drawRRect(
        RRect.fromRectAndRadius(bar, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = Pal.goldDim);
    if (done) return;
    final x = pos * size.width;
    c.drawRect(Rect.fromLTWH(x - 2, 0, 4, size.height), Paint()..color = Colors.white);
    final tri = Path()
      ..moveTo(x - 6, 0)
      ..lineTo(x + 6, 0)
      ..lineTo(x, 7)
      ..close();
    c.drawPath(tri, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => true;
}
