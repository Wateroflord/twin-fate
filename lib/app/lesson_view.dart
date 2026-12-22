/// Уроки в университете Раноа: «Контроль маны» (удержи метку в зоне) и «Руны» (повтори последовательность).
/// Те же мини-игры — для экзаменов, лепки фигурок и исследований.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

class LessonView extends StatefulWidget {
  const LessonView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<LessonView> createState() => _LessonViewState();
}

class _LessonViewState extends State<LessonView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  final math.Random _rnd = math.Random();
  Duration _last = Duration.zero;
  bool _done = false;
  String _msg = '';

  String get _kind => widget.ctrl.lessonKind;
  bool get _mana => _kind == 'mana';
  bool get _runes => _kind == 'runes';
  bool get _exam => widget.ctrl.lessonExam;

  // контроль маны
  static const _length = 10.0;
  double _t = 0;
  double _pos = 0.2;
  double _vel = 0;
  bool _hold = false;
  double _inZone = 0;
  late final double _phase = _rnd.nextDouble() * 6;

  // руны
  static const _symbols = ['✦', '◆', '●', '▲', '■', '★'];
  int _round = 0;
  final List<int> _seq = [];
  final List<int> _input = [];
  double _show = 0;
  int _score = 0;

  @override
  void initState() {
    super.initState();
    _msg = switch (_kind) {
      'mana' => 'Зажми «Держать ману» — метка ползёт вправо, отпусти — уходит влево. Держи её в золотой зоне.',
      'needle' => 'Стрелка качается. Жми «Стоп», когда она в золотой зоне. 10 попыток.',
      'catch' => 'Лови голубые сферы маны, уворачивайся от тёмных. Зажимай ◀ и ▶.',
      'rhythm' => 'Волна исцеления расходится по кругу. Жми «Сейчас!», когда она касается золотого кольца.',
      _ => 'Запомни руны, которые вспыхнут, и повтори их по порядку. 5 раундов.',
    };
    if (_exam) _msg = 'Экзамен! Сложнее обычного урока, нужно 7 из 10. $_msg';
    if (_runes) _nextRound();
    _ticker = createTicker(_tick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  double get _zoneWidth => _exam ? 0.15 : 0.22;

  /// Центр зоны: плавно гуляет, к концу — быстрее.
  double get _zone {
    final speed = (_exam ? 1.25 : 0.9) + _t * 0.04;
    final v = math.sin(_t * speed + _phase) * 0.6 + math.sin(_t * speed * 2.3 + _phase * 2) * 0.4;
    return 0.5 + v * 0.36;
  }

  bool get _inside => (_pos - _zone).abs() <= _zoneWidth / 2;

  // стрелка (огонь)
  double _needle = 0;
  int _tries = 0;
  int _hits = 0;
  double _flash = 0;
  late double _needleZone = 0.25 + _rnd.nextDouble() * 0.5;
  double get _needleWidth => _exam ? 0.1 : 0.15;

  void _stopNeedle() {
    if (_done) return;
    final x = (math.sin(_needle) + 1) / 2;
    final ok = (x - _needleZone).abs() <= _needleWidth / 2;
    _tries++;
    if (ok) _hits++;
    _flash = ok ? 0.5 : -0.5;
    widget.ctrl.sound.sfx(ok ? 'bonus' : 'cancel', volume: 0.45, rate: ok ? 1 + _hits * 0.04 : 1);
    _msg = ok ? 'Пламя ровное! ($_hits из $_tries)' : 'Мимо… ($_hits из $_tries)';
    _needleZone = 0.15 + _rnd.nextDouble() * 0.7;
    if (_tries >= 10) _finish(_hits);
  }

  // ловля сфер (ветер)
  double _catcher = 0.5;
  int _dir = 0;
  final List<(double, double, bool)> _orbs = [];
  double _spawn = 0;
  int _spawned = 0;
  int _caught = 0;
  int _bad = 0;
  static const _orbTotal = 16;

  // ритм (исцеление)
  double _beat = 0;
  int _beats = 0;
  int _good = 0;
  bool _tapped = false;
  double get _beatLen => _exam ? 1.05 : 1.3;

  void _tapRhythm() {
    if (_done || _tapped) return;
    _tapped = true;
    final p = _beat / _beatLen;
    final ok = (p - 0.8).abs() < (_exam ? 0.07 : 0.1);
    if (ok) _good++;
    _flash = ok ? 0.5 : -0.5;
    widget.ctrl.sound.sfx(ok ? 'heal' : 'cancel', volume: 0.45);
    _msg = ok ? 'Точно в такт! ($_good)' : 'Не в такт…';
  }

  void _tick(Duration now) {
    var dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > 0.1) dt = 0.016;
    if (_done) return;
    setState(() {
      if (_flash > 0) {
        _flash = math.max(0, _flash - dt);
      } else if (_flash < 0) {
        _flash = math.min(0, _flash + dt);
      }
      if (_kind == 'needle') {
        _needle += dt * (_exam ? 3.6 : 2.7) * (1 + _tries * 0.03);
      } else if (_kind == 'catch') {
        _catcher = (_catcher + _dir * dt * 0.9).clamp(0.06, 0.94);
        _spawn -= dt;
        if (_spawn <= 0 && _spawned < _orbTotal) {
          _spawned++;
          _spawn = (_exam ? 0.6 : 0.8) + _rnd.nextDouble() * 0.3;
          _orbs.add((0.08 + _rnd.nextDouble() * 0.84, 0.0, _rnd.nextDouble() < (_exam ? 0.32 : 0.25)));
        }
        final speed = _exam ? 0.62 : 0.48;
        for (var i = _orbs.length - 1; i >= 0; i--) {
          final (x, y, dark) = _orbs[i];
          final ny = y + dt * speed;
          if (ny >= 0.86 && (x - _catcher).abs() < 0.09) {
            _orbs.removeAt(i);
            if (dark) {
              _bad++;
              widget.ctrl.sound.sfx('cancel', volume: 0.4);
            } else {
              _caught++;
              widget.ctrl.sound.sfx('coin', volume: 0.35, rate: 1 + _caught * 0.03);
            }
          } else if (ny > 1.05) {
            _orbs.removeAt(i);
          } else {
            _orbs[i] = (x, ny, dark);
          }
        }
        if (_spawned >= _orbTotal && _orbs.isEmpty) {
          final light = _orbTotal - (_orbTotal * 0.27).round();
          _finish(((_caught - _bad) / light * 10).round().clamp(0, 10));
        }
      } else if (_kind == 'rhythm') {
        _beat += dt;
        if (_beat >= _beatLen) {
          _beat -= _beatLen;
          _beats++;
          _tapped = false;
          if (_beats >= 10) _finish(_good);
        }
      } else if (_mana) {
        _t += dt;
        _vel += (_hold ? 1.7 : -1.5) * dt;
        _vel = _vel.clamp(-0.65, 0.65);
        _pos += _vel * dt;
        if (_pos <= 0 || _pos >= 1) {
          _pos = _pos.clamp(0.0, 1.0);
          _vel = 0;
        }
        if (_inside) _inZone += dt;
        if (_t >= _length) _finish((_inZone / _length * 10 * 1.12).round().clamp(0, 10));
      } else if (_show > 0) {
        _show -= dt;
      }
    });
  }

  // ---- руны
  void _nextRound() {
    _round++;
    _seq
      ..clear()
      ..addAll(List.generate(2 + _round, (_) => _rnd.nextInt(_symbols.length)));
    _input.clear();
    _show = _seq.length * 0.7 + 0.3;
  }

  int get _shown {
    if (_show <= 0) return -1;
    final elapsed = _seq.length * 0.7 + 0.3 - _show;
    final i = (elapsed / 0.7).floor();
    final within = elapsed - i * 0.7;
    return i < _seq.length && within < 0.5 ? _seq[i] : -2;
  }

  void _tapRune(int i) {
    if (_done || _show > 0) return;
    _input.add(i);
    final k = _input.length - 1;
    if (_input[k] != _seq[k]) {
      widget.ctrl.sound.sfx('cancel', volume: 0.5);
      _msg = 'Ошибка! Раунд $_round не засчитан.';
      _afterRound();
      return;
    }
    widget.ctrl.sound.sfx('menu', volume: 0.4, rate: 1 + k * 0.08);
    if (_input.length == _seq.length) {
      _score += 2;
      _msg = 'Верно! Раунд $_round.';
      _afterRound();
    }
  }

  void _afterRound() {
    if (_round >= 5) {
      _finish(_score);
    } else {
      _nextRound();
    }
  }

  void _finish(int score) {
    _done = true;
    _msg = 'Итог: $score из 10.';
    Future.delayed(const Duration(milliseconds: 1300), () {
      if (mounted) widget.ctrl.finishLesson(score);
    });
  }

  @override
  Widget build(BuildContext context) {
    final title = '${GameController.subjectTitle(widget.ctrl.lessonSubject)}${_exam ? ' — экзамен' : ''}';
    return MiniStage(
      ctrl: widget.ctrl,
      kind: 'academy',
      child: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final field = (box.maxHeight - 200).clamp(70.0, 140.0);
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
                    Row(children: [
                      Expanded(
                          child: Text(title, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontSize: 17))),
                      if (!_done)
                        IconButton(
                            onPressed: widget.ctrl.closeLesson,
                            visualDensity: VisualDensity.compact,
                            icon: const Icon(Icons.close, color: Pal.gold)),
                    ]),
                    const SizedBox(height: 4),
                    SizedBox(
                        height: field,
                        child: switch (_kind) {
                          'mana' => _manaField(),
                          'needle' => _needleField(),
                          'catch' => _catchField(),
                          'rhythm' => _rhythmField(),
                          _ => _runeField(),
                        }),
                    const SizedBox(height: 6),
                    Text(_msg, textAlign: TextAlign.center, style: const TextStyle(fontSize: 14)),
                    const SizedBox(height: 6),
                    if (!_done && _mana)
                      Center(
                        child: GestureDetector(
                          onTapDown: (_) => _hold = true,
                          onTapUp: (_) => _hold = false,
                          onTapCancel: () => _hold = false,
                          onPanEnd: (_) => _hold = false,
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 12),
                            decoration: BoxDecoration(
                              color: _hold ? Pal.gold : const Color(0xFF2A2440),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Pal.gold, width: 2),
                            ),
                            child: Text('Держать ману',
                                style: TextStyle(color: _hold ? Colors.black : Pal.gold, fontWeight: FontWeight.bold)),
                          ),
                        ),
                      ),
                    if (!_done && _kind == 'needle')
                      Center(child: GoldButton('Стоп!', icon: Icons.local_fire_department, onTap: () => setState(_stopNeedle))),
                    if (!_done && _kind == 'rhythm')
                      Center(child: GoldButton('Сейчас!', icon: Icons.favorite, onTap: () => setState(_tapRhythm))),
                    if (!_done && _kind == 'catch')
                      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        _holdButton('◀', -1),
                        const SizedBox(width: 30),
                        _holdButton('▶', 1),
                      ]),
                    if (!_done && _runes)
                      Wrap(
                        alignment: WrapAlignment.center,
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          for (var i = 0; i < _symbols.length; i++)
                            GestureDetector(
                              onTap: () => setState(() => _tapRune(i)),
                              child: Container(
                                width: 52,
                                height: 44,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: _show > 0 ? const Color(0xFF1A1828) : const Color(0xFF2A2440),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Pal.goldDim),
                                ),
                                child: Text(_symbols[i], style: const TextStyle(fontSize: 22, color: Color(0xFFB8D8FF))),
                              ),
                            ),
                        ],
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

  Widget _holdButton(String label, int dir) => GestureDetector(
        onTapDown: (_) => _dir = dir,
        onTapUp: (_) => _dir = 0,
        onTapCancel: () => _dir = 0,
        onPanEnd: (_) => _dir = 0,
        child: Container(
          width: 76,
          height: 46,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _dir == dir ? Pal.gold : const Color(0xFF2A2440),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: Pal.gold, width: 2),
          ),
          child: Text(label, style: TextStyle(fontSize: 22, color: _dir == dir ? Colors.black : Pal.gold)),
        ),
      );

  BoxDecoration get _fieldBox => BoxDecoration(
        gradient: LinearGradient(colors: [
          Color.lerp(const Color(0xFF14203A), _flash > 0 ? const Color(0xFF3A5A2A) : const Color(0xFF5A2020), _flash.abs())!,
          const Color(0xFF2A1E44),
        ]),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF4A5A88)),
      );

  Widget _needleField() => LayoutBuilder(builder: (context, b) {
        final w = b.maxWidth;
        final x = (math.sin(_needle) + 1) / 2;
        return Stack(children: [
          Positioned.fill(child: Container(decoration: _fieldBox)),
          Positioned(
            left: (_needleZone - _needleWidth / 2) * w,
            width: _needleWidth * w,
            top: 12,
            bottom: 12,
            child: Container(
              decoration: BoxDecoration(
                color: Pal.gold.withValues(alpha: 0.35),
                border: Border.all(color: Pal.gold),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
          ),
          Positioned(
            left: x * w - 3,
            width: 6,
            top: 4,
            bottom: 4,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFF8A3A),
                borderRadius: BorderRadius.circular(3),
                boxShadow: const [BoxShadow(color: Color(0xFFFF6A1A), blurRadius: 10)],
              ),
            ),
          ),
          Positioned(right: 10, top: 6, child: Text('попытка ${_tries + 1 > 10 ? 10 : _tries + 1} из 10 · $_hits',
              style: const TextStyle(fontSize: 11, color: Pal.dim))),
        ]);
      });

  Widget _catchField() => LayoutBuilder(builder: (context, b) {
        final w = b.maxWidth, h = b.maxHeight;
        return Stack(children: [
          Positioned.fill(child: Container(decoration: _fieldBox)),
          for (final (x, y, dark) in _orbs)
            Positioned(
              left: x * w - 7,
              top: y * h - 7,
              width: 14,
              height: 14,
              child: Container(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dark ? const Color(0xFF3A1A4A) : const Color(0xFF8AD0FF),
                  boxShadow: [BoxShadow(color: dark ? const Color(0xFF8A2AAA) : const Color(0xFF8AD0FF), blurRadius: 8)],
                ),
              ),
            ),
          Positioned(
            left: _catcher * w - 0.09 * w,
            width: 0.18 * w,
            top: h * 0.86,
            height: 8,
            child: Container(
              decoration: BoxDecoration(color: Pal.gold, borderRadius: BorderRadius.circular(4)),
            ),
          ),
          Positioned(right: 10, top: 6, child: Text('поймано $_caught · тёмных $_bad',
              style: const TextStyle(fontSize: 11, color: Pal.dim))),
        ]);
      });

  Widget _rhythmField() => LayoutBuilder(builder: (context, b) {
        final size = math.min(b.maxWidth, b.maxHeight) - 8;
        final p = _beat / _beatLen;
        return Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: Container(decoration: _fieldBox)),
          Container(
            width: size * 0.8,
            height: size * 0.8,
            decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: Pal.gold, width: 3)),
          ),
          Container(
            width: size * p,
            height: size * p,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFF6AE08A).withValues(alpha: 0.18 * (1 - p) + 0.05),
              border: Border.all(color: const Color(0xFF6AE08A), width: 2),
            ),
          ),
          Positioned(right: 10, top: 6, child: Text('удар ${math.min(_beats + 1, 10)} из 10 · в такт $_good',
              style: const TextStyle(fontSize: 11, color: Pal.dim))),
        ]);
      });

  Widget _manaField() {
    return LayoutBuilder(builder: (context, b) {
      final w = b.maxWidth;
      final zw = _zoneWidth * w;
      final zx = _zone * w - zw / 2;
      final mx = _pos * w;
      final progress = (_t / _length).clamp(0.0, 1.0);
      return Stack(
        children: [
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                gradient: const LinearGradient(colors: [Color(0xFF14203A), Color(0xFF2A1E44)]),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF4A5A88)),
              ),
            ),
          ),
          Positioned(
            left: zx,
            top: 10,
            bottom: 18,
            width: zw,
            child: Container(
              decoration: BoxDecoration(
                color: (_inside ? Pal.gold : Pal.goldDim).withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Pal.gold),
              ),
            ),
          ),
          Positioned(
            left: mx - 7,
            top: 4,
            bottom: 12,
            width: 14,
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFF8AD0FF),
                borderRadius: BorderRadius.circular(7),
                boxShadow: [BoxShadow(color: const Color(0xFF8AD0FF).withValues(alpha: 0.8), blurRadius: _inside ? 14 : 4)],
              ),
            ),
          ),
          Positioned(
            left: 8,
            right: 8,
            bottom: 4,
            height: 5,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(3),
              child: LinearProgressIndicator(value: progress, color: Pal.gold, backgroundColor: const Color(0x33FFFFFF)),
            ),
          ),
          Positioned(
            right: 10,
            top: 6,
            child: Text('в зоне: ${(_inZone / _length * 100).round()}%', style: const TextStyle(fontSize: 11, color: Pal.dim)),
          ),
        ],
      );
    });
  }

  Widget _runeField() {
    final shown = _shown;
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF14203A), Color(0xFF2A1E44)]),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF4A5A88)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            shown >= 0 ? _symbols[shown] : (_show > 0 ? '' : '?'),
            style: TextStyle(fontSize: 46, color: shown >= 0 ? const Color(0xFFB8D8FF) : Pal.dim),
          ),
          const SizedBox(height: 4),
          Text(
            _show > 0
                ? 'Смотри… (раунд $_round из 5)'
                : 'Повтори: ${_input.length} из ${_seq.length} · очков: $_score',
            style: const TextStyle(fontSize: 12, color: Pal.dim),
          ),
        ],
      ),
    );
  }
}
