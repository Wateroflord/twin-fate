/// Уроки в университете Раноа: «Контроль маны» (удержи метку в зоне) и «Руны» (повтори последовательность).
/// Те же мини-игры — для экзаменов, лепки фигурок и исследований.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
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

  bool get _mana => widget.ctrl.lessonKind == 'mana';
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
    _msg = _mana
        ? (_exam
            ? 'Экзамен! Держи метку маны в золотой зоне. Зона уже, движется быстрее. Нужно 7 из 10.'
            : 'Зажми «Держать ману» — метка ползёт вправо, отпусти — уходит влево. Держи её в золотой зоне.')
        : 'Запомни руны, которые вспыхнут, и повтори их по порядку. 5 раундов.';
    if (!_mana) _nextRound();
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

  void _tick(Duration now) {
    var dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > 0.1) dt = 0.016;
    if (_done) return;
    setState(() {
      if (_mana) {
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
    return Material(
      color: const Color(0xDD000000),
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
                    SizedBox(height: field, child: _mana ? _manaField() : _runeField()),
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
                    if (!_done && !_mana)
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
