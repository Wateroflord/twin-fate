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
  bool get _snowball => widget.ctrl.contestKind == 'snowball';
  bool get _sled => widget.ctrl.contestKind == 'sled';

  // снежки: в одном из 6 окошек выглядывает мальчишка
  int _pop = -1;
  double _popT = 0;
  int _throws = 0;
  int _hitsN = 0;

  // санки: препятствия едут навстречу, прыгать — когда кочка в зоне
  double _bump = 1.2;
  int _bumps = 0;
  int _clean = 0;
  double _air = 0;

  @override
  void initState() {
    super.initState();
    _msg = switch (widget.ctrl.contestKind) {
      'archery' => 'Мишень качается. Стреляй, когда она ровно в прицеле! 5 стрел.',
      'snowball' => 'Мальчишки выглядывают из-за сугробов. Жми на того, кто высунулся! 10 снежков.',
      'sled' => 'Летишь с горки! Жми «Прыжок», когда кочка в синей зоне. 10 кочек.',
      _ => 'Жми «Хлыст», когда метка в зелёной зоне, — лошадь ускорится. Промах — устанет.',
    };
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
      if (_snowball) {
        _popT -= dt;
        if (_popT <= 0) {
          _pop = _pop < 0 ? _rnd.nextInt(6) : -1;
          _popT = _pop < 0 ? 0.35 + _rnd.nextDouble() * 0.5 : 0.85 - _throws * 0.03;
        }
      } else if (_sled) {
        _air = math.max(0, _air - dt);
        _bump -= dt * (0.55 + _bumps * 0.04);
        if (_bump < -0.05) {
          if (_air <= 0) _msg = 'Бум! Санки подбросило.';
          _nextBump();
        }
      } else if (!_archery) {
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

  void _throw(int i) {
    if (_done || !_snowball) return;
    _throws++;
    if (i == _pop) {
      _hitsN++;
      _pop = -1;
      _popT = 0.3;
      _msg = 'Попал! ($_hitsN)';
      widget.ctrl.sound.sfx('hit', volume: 0.5, rate: 1.4);
    } else {
      _msg = 'Мимо!';
      widget.ctrl.sound.sfx('whoosh', volume: 0.4);
    }
    if (_throws >= 10) _finishScore(_hitsN);
  }

  void _jump() {
    if (_done || !_sled || _air > 0) return;
    final ok = _bump > 0.08 && _bump < 0.26;
    _air = 0.45;
    if (ok) {
      _clean++;
      _msg = 'Чистый прыжок! ($_clean)';
      widget.ctrl.sound.sfx('jump', volume: 0.5);
      _nextBump();
    } else {
      _msg = 'Рано или поздно!';
    }
  }

  void _nextBump() {
    _bumps++;
    _bump = 1.0 + _rnd.nextDouble() * 0.4;
    if (_bumps >= 10) _finishScore(_clean);
  }

  void _finishScore(int score) {
    _done = true;
    _msg = 'Итог: $score из 10.';
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) widget.ctrl.finishContest(score);
    });
  }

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
                      child: Text(
                          switch (widget.ctrl.contestKind) {
                            'archery' => 'Стрельба из лука',
                            'snowball' => 'Снежная битва',
                            'sled' => 'Санки с Ледяной горки',
                            _ => 'Скачки',
                          },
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
                SizedBox(
                    height: field,
                    child: _archery
                        ? _archeryField()
                        : _snowball
                            ? _snowField()
                            : _sled
                                ? _sledField()
                                : _raceField()),
                const SizedBox(height: 6),
                Text(_msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 6),
                if (!_done && !_snowball)
                  Center(
                    child: _sled
                        ? GoldButton('Прыжок!', icon: Icons.keyboard_double_arrow_up, onTap: _jump)
                        : GoldButton(_archery ? 'Выстрел (${5 - _arrow})' : 'Хлыст!',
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

  Widget _snowField() {
    return Column(
      children: [
        for (var row = 0; row < 2; row++)
          Expanded(
            child: Row(
              children: [
                for (var col = 0; col < 3; col++)
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() => _throw(row * 3 + col)),
                      child: Container(
                        margin: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F0FA),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0xFFB0C4DC), width: 2),
                        ),
                        alignment: Alignment.center,
                        child: _pop == row * 3 + col
                            ? SpriteView(sheets: widget.sheets, sprite: 'char:kid_b', size: 34)
                            : const Icon(Icons.ac_unit, color: Color(0xFFB0C4DC), size: 18),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        Text('Снежков: ${10 - _throws} · попаданий: $_hitsN', style: const TextStyle(fontSize: 12)),
      ],
    );
  }

  Widget _sledField() {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final zoneL = w * 0.18, zoneW = w * 0.14;
      return Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                    begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9AB8E0), Color(0xFFF2F6FC)]),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(left: zoneL, width: zoneW, top: 0, bottom: 0, child: Container(color: const Color(0x334A90E0))),
          // кочка
          Positioned(
            left: w * 0.12 + _bump * w * 0.8,
            bottom: 14,
            child: Container(width: 26, height: 14, decoration: const BoxDecoration(
                color: Color(0xFFCCD8E8), borderRadius: BorderRadius.vertical(top: Radius.circular(14)))),
          ),
          // санки с героем
          Positioned(
            left: w * 0.18,
            bottom: 14 + math.sin((_air / 0.45) * math.pi) * 40,
            child: Container(
              width: 40,
              height: 24,
              alignment: Alignment.topCenter,
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: Color(0xFF8A5A2A), width: 4)),
              ),
              child: const Icon(Icons.sledding, color: Color(0xFFD04040), size: 22),
            ),
          ),
          Positioned(left: 8, top: 6, child: Text('Кочек: $_bumps/10 · чистых: $_clean', style: const TextStyle(fontSize: 12))),
        ],
      );
    });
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
