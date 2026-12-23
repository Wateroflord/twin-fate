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
  const ArmorView({super.key, required this.ctrl});
  final GameController ctrl;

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
  double _flash = 0;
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
    if (_done) return;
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
      Future.delayed(const Duration(milliseconds: 1800), () {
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
      ctrl: widget.ctrl,
      kind: 'academy',
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 620),
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              decoration: panelBox(),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: 120,
                  height: 170,
                  child: CustomPaint(painter: _ArmorPainter(_scores, _done ? _parts.length : _part, _flash, _flashColor)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    Row(children: [
                      const Expanded(
                          child: Text('Магический доспех',
                              style: TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 17))),
                      Text('деталь ${math.min(_part + 1, _parts.length)} из ${_parts.length}',
                          style: const TextStyle(color: Pal.dim, fontSize: 12)),
                    ]),
                    const SizedBox(height: 4),
                    Text('${p.$1}: ${p.$2}', style: const TextStyle(fontSize: 14, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                    const SizedBox(height: 10),
                    SizedBox(height: 34, child: CustomPaint(painter: _GaugePainter(_pos, _center, _good, _perfect, _done))),
                    const SizedBox(height: 8),
                    Text(_msg, style: const TextStyle(fontSize: 13, height: 1.3)),
                    const SizedBox(height: 10),
                    if (!_done)
                      Row(children: [
                        GoldButton('Закрепить!', icon: Icons.build, onTap: _lock),
                        const Spacer(),
                        Text(_retry ? 'последняя попытка' : '', style: const TextStyle(color: Pal.danger, fontSize: 12)),
                      ]),
                  ]),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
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

/// Силуэт доспеха: собранные детали — сталь (золото, если идеально), текущая — мигает.
class _ArmorPainter extends CustomPainter {
  _ArmorPainter(this.scores, this.current, this.flash, this.flashColor);
  final List<int> scores;
  final int current;
  final double flash;
  final Color flashColor;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width, h = size.height;
    final parts = <Rect>[
      Rect.fromLTWH(w * 0.30, h * 0.62, w * 0.40, h * 0.36), // ноги
      Rect.fromLTWH(w * 0.26, h * 0.26, w * 0.48, h * 0.38), // корпус
      Rect.fromLTWH(w * 0.06, h * 0.28, w * 0.18, h * 0.40), // левая рука
      Rect.fromLTWH(w * 0.76, h * 0.28, w * 0.18, h * 0.40), // правая рука
      Rect.fromLTWH(w * 0.34, h * 0.02, w * 0.32, h * 0.22), // шлем
      Rect.fromCircle(center: Offset(w * 0.5, h * 0.44), radius: w * 0.09), // ядро
    ];
    for (var i = 0; i < parts.length; i++) {
      final r = parts[i];
      final built = i < scores.length;
      final isCore = i == parts.length - 1;
      final Color fill;
      if (built) {
        fill = switch (scores[i]) {
          2 => const Color(0xFFD8B25A),
          1 => const Color(0xFF8A96AA),
          _ => const Color(0xFF6A4A4A),
        };
      } else {
        fill = const Color(0xFF22202E);
      }
      final paint = Paint()..color = isCore && built ? const Color(0xFF7AD8FF) : fill;
      if (isCore) {
        c.drawOval(r, paint);
      } else {
        c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(5)), paint);
      }
      final blink = i == current && !built;
      c.drawRRect(
          RRect.fromRectAndRadius(r, const Radius.circular(5)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = blink ? 2.5 : 1.2
            ..color = blink ? Pal.gold : const Color(0xFF4A4660));
    }
    if (flash > 0) {
      c.drawRect(Offset.zero & size, Paint()..color = flashColor.withValues(alpha: 0.25 * flash));
    }
  }

  @override
  bool shouldRepaint(_ArmorPainter old) => true;
}
