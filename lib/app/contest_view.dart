/// Состязания на ярмарке: стрельба из лука и скачки.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
import 'theme.dart';

class ContestView extends StatefulWidget {
  const ContestView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<ContestView> createState() => _ContestViewState();
}

class _ContestViewState extends State<ContestView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final math.Random _rnd = math.Random();
  Duration _last = Duration.zero;
  double _t = 0;
  bool _done = false;
  String _msg = '';

  // лук
  int _arrow = 0;
  final List<int> _hits = [];
  double _flash = 0;

  // скачки
  double _me = 0;
  final List<double> _rivals = [0, 0, 0];
  late final List<double> _rivalSpeed = [0.085 + _rnd.nextDouble() * 0.02, 0.09 + _rnd.nextDouble() * 0.02, 0.095 + _rnd.nextDouble() * 0.015];
  double _speed = 0.06;
  double _beat = 0;
  int _place = 0;

  bool get _archery => widget.ctrl.contestKind == 'archery';

  @override
  void initState() {
    super.initState();
    _msg = _archery
        ? 'Мишень качается. Стреляй, когда она ровно в прицеле! 5 стрел.'
        : 'Жми «Хлыст», когда метка в зелёной зоне, — лошадь ускорится. Промах — устанет.';
    _ticker = createTicker(_tick)..start();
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
      _t += dt;
      _flash = math.max(0, _flash - dt * 3);
      if (!_archery) {
        _beat = (_beat + dt * 1.3) % 1;
        _speed = math.max(0.045, _speed - dt * 0.012);
        _me += _speed * dt;
        for (var i = 0; i < 3; i++) {
          _rivals[i] += _rivalSpeed[i] * dt * (0.9 + 0.2 * math.sin(_t * (1.3 + i * 0.4) + i));
        }
        if (_me >= 1 || _rivals.any((r) => r >= 1)) _finishRace();
      }
    });
  }

  /// Положение мишени: -1..1 (0 — в прицеле). С каждой стрелой качается быстрее.
  double get _target => math.sin(_t * (1.6 + _arrow * 0.35)) * math.cos(_t * 0.7 + _arrow);

  void _shoot() {
    if (_done || _arrow >= 5) return;
    final d = _target.abs();
    final pts = math.max(0, (10 - d * 14).round());
    _hits.add(pts);
    _arrow++;
    _flash = 1;
    widget.ctrl.sound.sfx(pts >= 9 ? 'hit2' : 'whoosh', volume: 0.7);
    _msg = pts >= 10 ? 'В яблочко! 10!' : pts >= 7 ? 'Хорошо: $pts' : pts > 0 ? 'Задело: $pts' : 'Мимо!';
    if (_arrow >= 5) {
      _done = true;
      final total = _hits.fold<int>(0, (a, b) => a + b);
      _msg = 'Итог: $total из 50.';
      Future.delayed(const Duration(milliseconds: 1400), () {
        if (mounted) widget.ctrl.finishContest(total);
      });
    }
  }

  bool get _inZone => _beat > 0.42 && _beat < 0.62;

  void _whip() {
    if (_done) return;
    if (_inZone) {
      _speed = math.min(0.16, _speed + 0.028);
      _msg = 'Отлично! Быстрее!';
      widget.ctrl.sound.sfx('slash', volume: 0.4, rate: 1.3);
    } else {
      _speed = math.max(0.04, _speed - 0.015);
      _msg = 'Не в такт — лошадь сбилась!';
      widget.ctrl.sound.sfx('cancel', volume: 0.4);
    }
  }

  void _finishRace() {
    _done = true;
    final ahead = _rivals.where((r) => r > _me).length;
    _place = ahead + 1;
    _msg = _place == 1 ? 'ПЕРВОЕ МЕСТО!' : '$_place-е место.';
    Future.delayed(const Duration(milliseconds: 1600), () {
      if (mounted) widget.ctrl.finishContest(_place);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xDD000000),
      child: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          // на телефоне в альбомной ориентации высоты мало — поле сжимается
          final field = (box.maxHeight - 190).clamp(80.0, 150.0);
          return Center(
          child: SingleChildScrollView(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 640),
            margin: const EdgeInsets.all(8),
            padding: const EdgeInsets.fromLTRB(14, 6, 14, 10),
            decoration: panelBox(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(_archery ? 'Стрельба из лука' : 'Скачки',
                          style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontSize: 17)),
                    ),
                    if (!_done)
                      IconButton(
                          onPressed: widget.ctrl.closeContest,
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.close, color: Pal.gold)),
                  ],
                ),
                const SizedBox(height: 4),
                SizedBox(height: field, child: _archery ? _archeryField() : _raceField()),
                const SizedBox(height: 6),
                Text(_msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 6),
                if (!_done)
                  Center(
                    child: GoldButton(_archery ? 'Выстрел (${5 - _arrow})' : 'Хлыст!',
                        icon: _archery ? Icons.gps_fixed : Icons.bolt, onTap: _archery ? _shoot : _whip),
                  ),
              ],
            ),
          ),
          ),
          );
        }),
      ),
    );
  }

  Widget _archeryField() {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final x = w / 2 + _target * w * 0.38;
      return Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7AAAE0), Color(0xFF6A9A4A)]),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          // мишень
          Positioned(
            left: x - c.maxHeight * 0.23,
            top: c.maxHeight * 0.27,
            child: Container(
              width: c.maxHeight * 0.46,
              height: c.maxHeight * 0.46,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(colors: [
                  Color(0xFFE03030), Color(0xFFE03030), Color(0xFFFFFFFF), Color(0xFFFFFFFF), Color(0xFFE03030),
                  Color(0xFFE03030), Color(0xFFFFFFFF),
                ], stops: [0, 0.2, 0.2, 0.45, 0.45, 0.7, 0.7]),
              ),
            ),
          ),
          // прицел
          Positioned(
            left: w / 2 - 1,
            top: 8,
            bottom: 8,
            child: Container(width: 2, color: Color.fromRGBO(255, 230, 120, 0.6 + _flash * 0.4)),
          ),
          Positioned(
            left: 8,
            top: 6,
            child: Text('Стрелы: ${_hits.join(' · ')}', style: const TextStyle(fontSize: 12, color: Colors.white)),
          ),
        ],
      );
    });
  }

  Widget _raceField() {
    final lanes = [(_me, 'Ты', const Color(0xFFFFD040)), for (var i = 0; i < 3; i++) (_rivals[i], 'Соперник ${i + 1}', const Color(0xFFB0B4C0))];
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth - 70;
      return Column(
        children: [
          for (final l in lanes)
            Expanded(
              child: Row(
                children: [
                  SizedBox(width: 70, child: Text(l.$2, style: TextStyle(fontSize: 12, color: l.$3))),
                  Expanded(
                    child: Stack(
                      children: [
                        Positioned.fill(child: Container(margin: const EdgeInsets.symmetric(vertical: 10), color: const Color(0xFF4A3A28))),
                        Positioned(left: w - 4, top: 0, bottom: 0, child: Container(width: 3, color: Colors.white)),
                        Positioned(
                          left: (l.$1.clamp(0.0, 1.0)) * (w - 24),
                          top: 0,
                          child: SpriteView(sheets: widget.sheets, sprite: 'mob:horse', size: 26, frame: 8),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          // ритм-метка для хлыста
          SizedBox(
            height: 14,
            child: Stack(
              children: [
                Positioned.fill(child: Container(color: const Color(0xFF2A2A3A))),
                Positioned(
                  left: c.maxWidth * 0.42,
                  width: c.maxWidth * 0.2,
                  top: 0,
                  bottom: 0,
                  child: Container(color: const Color(0xFF3A8A3A)),
                ),
                Positioned(
                  left: _beat * (c.maxWidth - 6),
                  top: 0,
                  bottom: 0,
                  child: Container(width: 6, color: _inZone ? const Color(0xFFFFFFFF) : const Color(0xFFFFD040)),
                ),
              ],
            ),
          ),
        ],
      );
    });
  }
}
