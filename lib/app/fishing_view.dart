/// Рыбалка: поплавок бегает по шкале — подсекай, когда он в зелёной зоне. Три заброса.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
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
  String _msg = 'Жди поклёвки и подсекай, когда поплавок в зелёной зоне!';
  double _cooldown = 0;
  bool _done = false;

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
    return Material(
      color: const Color(0x99000000),
      child: SafeArea(
        child: Center(
          child: Container(
            width: 520,
            padding: const EdgeInsets.all(14),
            decoration: panelBox(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    SpriteView(sheets: widget.sheets, sprite: 'icon:rod', size: 28),
                    const SizedBox(width: 8),
                    const Expanded(child: Text('Рыбалка', style: TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontSize: 16))),
                    Text('Заброс ${math.min(_round + 1, 3)}/3 · поймано $_hits', style: const TextStyle(color: Pal.dim)),
                    IconButton(onPressed: () => widget.ctrl.finishFishing(_hits, _perfect), icon: const Icon(Icons.close, color: Pal.gold)),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  height: 46,
                  child: CustomPaint(
                    size: const Size(double.infinity, 46),
                    painter: _BarPainter(_pos, _zone, _width, _cooldown > 0),
                  ),
                ),
                const SizedBox(height: 10),
                Text(_msg, textAlign: TextAlign.center),
                const SizedBox(height: 10),
                GoldButton('Подсечь!', icon: Icons.phishing, onTap: _cooldown > 0 ? null : _strike),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.pos, this.zone, this.width, this.paused);
  final double pos, zone, width;
  final bool paused;

  @override
  void paint(Canvas c, Size size) {
    final r = RRect.fromRectAndRadius(Rect.fromLTWH(0, 10, size.width, 26), const Radius.circular(6));
    c.drawRRect(r, Paint()..color = const Color(0xFF16324A));
    // вода — волны
    final wave = Paint()
      ..color = const Color(0x334AA8E0)
      ..strokeWidth = 2;
    for (var x = 8.0; x < size.width; x += 22) {
      c.drawLine(Offset(x, 30), Offset(x + 8, 27), wave);
    }
    final zx = zone * size.width, zw = width * size.width;
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(zx - zw / 2, 12, zw, 22), const Radius.circular(4)),
        Paint()..color = const Color(0xAA4AC86A));
    c.drawRect(Rect.fromLTWH(zx - zw * 0.15, 12, zw * 0.3, 22), Paint()..color = const Color(0xCC9AF08A));
    // поплавок
    final px = pos * size.width;
    final p = Paint()..color = paused ? const Color(0xFF8A8A8A) : const Color(0xFFE85A4A);
    c.drawCircle(Offset(px, 23), 9, p);
    c.drawCircle(Offset(px, 23), 9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white);
    c.drawLine(Offset(px, 0), Offset(px, 14), Paint()
      ..color = Colors.white70
      ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(covariant _BarPainter old) => true;
}
