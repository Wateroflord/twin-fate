/// Спарринг на мечах: соперник замахивается — отбей удар в нужную сторону, а после удачного парирования — контратакуй.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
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

  static const _dirs = ['←', '↑', '→'];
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
  String _msg = 'Соперник замахивается — жми стрелку той стороны, откуда идёт удар. После отбива — «Удар!».';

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
      if (_counterT > 0) _counterT = math.max(0, _counterT - dt);
      _t += dt;
      if (_t >= _wind && !_blocked && !_missed) {
        // удар достиг цели — не отбил
        _missed = true;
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
      _counterT = 0;
      _msg = 'Контратака!';
      ctrl.sound.sfx('slash', volume: 0.7);
    });
  }

  @override
  Widget build(BuildContext context) {
    final k = _t <= 0 ? 0.0 : (_t / _wind).clamp(0.0, 1.0);
    return Material(
      color: const Color(0xDD000000),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            child: Container(
              constraints: const BoxConstraints(maxWidth: 560),
              margin: const EdgeInsets.all(8),
              padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
              decoration: panelBox(),
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Row(children: [
                  Expanded(
                      child: Text('Спарринг: ${ctrl.sparName}',
                          style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontSize: 17))),
                  Text('удар ${math.min(_strike + 1, _total)} из $_total', style: const TextStyle(color: Pal.dim, fontSize: 12)),
                ]),
                const SizedBox(height: 8),
                SizedBox(
                  height: 110,
                  child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
                    for (var i = 0; i < 3; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 80),
                        width: 90,
                        decoration: BoxDecoration(
                          color: i == _dir && _t > 0 && !_blocked && !_missed
                              ? Color.lerp(const Color(0xFF2A2440), const Color(0xFFB83A2A), k)
                              : (i == _dir && _blocked ? const Color(0xFF3A6A3A) : const Color(0xFF1A1828)),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Pal.goldDim),
                        ),
                        alignment: Alignment.center,
                        child: Text(i == _dir && _t > 0 ? '⚔' : '', style: TextStyle(fontSize: 26 + k * 18)),
                      ),
                  ]),
                ),
                const SizedBox(height: 6),
                Text(_msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 8),
                if (!_done)
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    for (var i = 0; i < 3; i++) ...[
                      GoldButton(_dirs[i], onTap: () => _block(i)),
                      const SizedBox(width: 10),
                    ],
                    const SizedBox(width: 10),
                    GoldButton('Удар!', icon: Icons.flash_on, onTap: _counterT > 0 ? _counter : null),
                  ]),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
