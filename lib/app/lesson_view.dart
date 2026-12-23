/// Уроки в университете Раноа: «Контроль маны» (удержи метку в зоне) и «Руны» (повтори последовательность).
/// Те же мини-игры — для экзаменов, лепки фигурок и исследований.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/atlas.dart';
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

  /// Общие часы сцены и когда была последняя удача или промах (для вспышек).
  double _clock = 0;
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
      'mana' => 'Зажми «Держать» — шар плывёт вправо, отпусти — влево. Держи его внутри золотого кольца.',
      'needle' => 'Искра бегает по дуге. Жми «Пуск», когда она на золотом. 10 попыток.',
      'catch' => 'Лови голубые сферы, уворачивайся от тёмных. Зажимай стрелки.',
      'rhythm' => 'Свет расходится волной. Жми «Сейчас!», когда она касается золотого кольца.',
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
    _msg = ok ? 'Точно! ($_hits из $_tries)' : 'Мимо… ($_hits из $_tries)';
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
    if (_done) {
      setState(() => _clock += dt);
      return;
    }
    setState(() {
      _clock += dt;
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

  /// Кто ведёт урок — стоит рядом с героем.
  String? get _teacher => switch (widget.ctrl.lessonSubject) {
        'ch1_5' => 'mother',
        final x when x.startsWith('ch1_') => 'tutor',
        'barrier' => 'cliff',
        'norn_study' => 'norn',
        'fitz_heal' => 'fitz',
        'carve' => 'zanoba',
        'research' => 'nanahoshi',
        _ => 'priest',
      };

  String get _backdrop => switch (widget.ctrl.lessonSubject) {
        'ch1_4' => 'yard',
        final x when x.startsWith('ch1_') || x == 'norn_study' => 'house',
        _ => 'academy',
      };

  String get _score10 => switch (_kind) {
        'mana' => 'В кольце: ${(_inZone / _length * 100).round()}% · осталось ${math.max(0, (_length - _t).ceil())} с',
        'needle' => 'Попытка ${math.min(_tries + 1, 10)} из 10 · точно $_hits',
        'catch' => 'Поймано $_caught · тёмных $_bad',
        'rhythm' => 'Волна ${math.min(_beats + 1, 10)} из 10 · в такт $_good',
        _ => 'Раунд $_round из 5 · очков $_score',
      };

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final title = '${GameController.subjectTitle(ctrl.lessonSubject)}${_exam ? ' — экзамен' : ''}';
    return MiniStage(
      ctrl: ctrl,
      kind: _backdrop,
      dim: 0.12,
      horizon: 0.5,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _LessonPainter(this))),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: MiniTop(title: title, score: _score10, msg: _msg, done: _done, onClose: ctrl.closeLesson),
        ),
        if (!_done) ..._controls(),
      ]),
    );
  }

  List<Widget> _controls() {
    Widget corner(Widget child) => Positioned(right: 22, bottom: 18, child: SafeArea(child: child));
    switch (_kind) {
      case 'mana':
        return [
          corner(Listener(
            onPointerDown: (_) => _hold = true,
            onPointerUp: (_) => _hold = false,
            onPointerCancel: (_) => _hold = false,
            child: RoundAction(icon: Icons.pan_tool, label: 'Держать', onTap: () {}, size: 104),
          )),
        ];
      case 'needle':
        return [corner(RoundAction(icon: Icons.bolt, label: 'Пуск!', onTap: () => setState(_stopNeedle), size: 104))];
      case 'rhythm':
        return [corner(RoundAction(icon: Icons.favorite, label: 'Сейчас!', onTap: () => setState(_tapRhythm), size: 104))];
      case 'catch':
        Widget hold(IconData icon, int dir) => Listener(
              onPointerDown: (_) => _dir = dir,
              onPointerUp: (_) => _dir = 0,
              onPointerCancel: (_) => _dir = 0,
              child: RoundAction(icon: icon, label: '', onTap: () {}, size: 88),
            );
        return [
          Positioned(left: 22, bottom: 18, child: SafeArea(child: hold(Icons.arrow_back, -1))),
          corner(hold(Icons.arrow_forward, 1)),
        ];
      default:
        return [
          Positioned(
            left: 0,
            right: 0,
            bottom: 14,
            child: SafeArea(
              child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                for (var i = 0; i < _symbols.length; i++)
                  GestureDetector(
                    onTapDown: (_) => setState(() => _tapRune(i)),
                    child: Container(
                      width: 70,
                      height: 66,
                      margin: const EdgeInsets.symmetric(horizontal: 5),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: _show > 0 ? const Color(0xE0303444) : const Color(0xF04A5068),
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(color: _show > 0 ? const Color(0xFF4A5068) : _runeColors[i], width: 2.5),
                        boxShadow: const [BoxShadow(color: Color(0x80000000), blurRadius: 6, offset: Offset(0, 3))],
                      ),
                      child: Text(_symbols[i], style: TextStyle(fontSize: 30, color: _show > 0 ? const Color(0xFF7A8098) : _runeColors[i])),
                    ),
                  ),
              ]),
            ),
          ),
        ];
    }
  }

  static const _runeColors = [
    Color(0xFFFFD86A), Color(0xFF7AC8FF), Color(0xFFFF9A7A), Color(0xFF9AE88A), Color(0xFFD0A0FF), Color(0xFFFFF0B0),
  ];
}

/// Рисует урок: герой, учитель и магия между ними.
class _LessonPainter extends CustomPainter {
  _LessonPainter(this.st);
  final _LessonViewState st;

  Atlas get a => st.widget.sheets;

  void _char(Canvas c, String sprite, double x, double foot, double h, {int frame = 0}) {
    c.drawOval(Rect.fromCenter(center: Offset(x, foot), width: h * 0.72, height: h * 0.15), Paint()..color = const Color(0x50000000));
    a.draw(c, 'char:$sprite', Rect.fromLTWH((x - h / 2).roundToDouble(), (foot - h).roundToDouble(), h, h), frame: frame);
  }

  /// Светящийся шар маны.
  void _orb(Canvas c, Offset o, double r, Color col, {double glow = 1}) {
    for (var i = 3; i >= 1; i--) {
      c.drawCircle(o, r * (1 + 0.32 * i), Paint()..color = col.withValues(alpha: 0.10 * glow));
    }
    c.drawCircle(o, r, Paint()..color = Color.lerp(col, Colors.black, 0.25)!);
    c.drawCircle(o - Offset(r * 0.08, r * 0.08), r * 0.86, Paint()..color = col);
    c.drawCircle(o - Offset(r * 0.32, r * 0.34), r * 0.28, Paint()..color = const Color(0xD0FFFFFF));
  }

  @override
  void paint(Canvas c, Size z) {
    c.clipRect(Offset.zero & z);
    final w = z.width, h = z.height;
    // пиксель спрайта — целое число точек
    final hh = (h * 0.27 / 16).floorToDouble() * 16;
    switch (st._kind) {
      case 'mana':
        _mana(c, w, h, hh);
      case 'needle':
        _needle(c, w, h, hh);
      case 'catch':
        _catch(c, w, h, hh);
      case 'rhythm':
        _rhythm(c, w, h, hh);
      default:
        _runes(c, w, h, hh);
    }
    if (st._flash != 0 && st._kind != 'runes') {
      final k = st._flash.abs().clamp(0.0, 0.5);
      c.drawRect(Offset.zero & z, Paint()..color = (st._flash > 0 ? const Color(0xFFFFE890) : const Color(0xFFC03020)).withValues(alpha: k * 0.28));
    }
  }

  void _mana(Canvas c, double w, double h, double hh) {
    final foot = h * 0.93, x0 = w * 0.12, x1 = w * 0.82, y = h * 0.42;
    double px(double p) => x0 + (x1 - x0) * p;
    if (st._teacher case final t?) _char(c, t, w * 0.13, foot, hh, frame: 8);
    // нить маны от ладоней к шару
    final hero = Offset(w * 0.47, foot - hh * 0.9), orb = Offset(px(st._pos), y + math.sin(st._clock * 3) * 3);
    final col = st._inside ? const Color(0xFF7AC8FF) : const Color(0xFF5A8AC0);
    for (var i = 0; i < 9; i++) {
      final k = ((st._clock * 1.1 + i / 9) % 1);
      final p = Offset.lerp(hero, orb, k)! + Offset(math.sin(k * 9 + st._clock * 5) * 7, 0);
      c.drawCircle(p, 2.6 * (1 - k * 0.4), Paint()..color = col.withValues(alpha: 0.75 * (1 - k * 0.5)));
    }
    _char(c, st.widget.ctrl.state.hero.sprite, w * 0.47, foot, hh, frame: 12);
    // золотое кольцо
    final zr = st._zoneWidth * (x1 - x0) / 2, zc = Offset(px(st._zone), y);
    final box = Rect.fromCenter(center: zc, width: zr * 2, height: h * 0.34);
    c.drawOval(box, Paint()..color = const Color(0xFFFFD86A).withValues(alpha: st._inside ? 0.26 : 0.12));
    c.drawOval(
        box,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = st._inside ? 5 : 3
          ..color = st._inside ? const Color(0xFFFFE890) : const Color(0xFFD0A850));
    for (var i = 0; i < 8; i++) {
      final ang = i * math.pi / 4 + st._clock * 0.8;
      c.drawCircle(zc + Offset(math.cos(ang) * zr, math.sin(ang) * h * 0.17), 3, Paint()..color = const Color(0xFFFFF4C0));
    }
    _orb(c, orb, h * 0.062, col, glow: st._inside ? 2 : 0.8);
    // не удержал — капает вода
    if (!st._inside && !st._done) {
      for (var i = 0; i < 4; i++) {
        final k = (st._clock * 1.6 + i * 0.25) % 1;
        c.drawCircle(orb + Offset((i - 1.5) * 7, h * 0.06 + k * h * 0.30), 3 * (1 - k * 0.6), Paint()..color = const Color(0xFF8AD0FF).withValues(alpha: 1 - k));
      }
    }
    final bar = Rect.fromLTWH(w * 0.25, h * 0.965, w * 0.45, 5);
    c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(3)), Paint()..color = const Color(0x80101420));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(bar.left, bar.top, bar.width * (st._t / _LessonViewState._length).clamp(0.0, 1.0), 5), const Radius.circular(3)),
        Paint()..color = const Color(0xFFFFD86A));
  }

  void _needle(Canvas c, double w, double h, double hh) {
    final foot = h * 0.93;
    final subj = st.widget.ctrl.lessonSubject;
    final stone = subj == 'ch1_4' || subj == 'earth';
    final col = stone ? const Color(0xFFC09868) : const Color(0xFFFF8A3A);
    if (st._teacher case final t?) _char(c, t, w * 0.10, foot, hh, frame: 8);
    final heroX = w * 0.27;
    _char(c, st.widget.ctrl.state.hero.sprite, heroX, foot, hh, frame: 8);
    // мишень
    final hit = st._flash > 0 ? st._flash / 0.5 : 0.0;
    final tx = w * 0.74 + math.sin(hit * 20) * hit * 9, th = hh * 1.05;
    c.drawOval(Rect.fromCenter(center: Offset(tx, foot), width: th * 0.7, height: th * 0.14), Paint()..color = const Color(0x50000000));
    a.draw(c, 'mob:dummy', Rect.fromLTWH(tx - th, foot - th * 1.86, th * 2, th * 2));
    // дуга с золотым отрезком
    final o = Offset(w * 0.47, h * 0.66), r = h * 0.36;
    double ang(double x) => math.pi + math.pi * x;
    final arc = Rect.fromCircle(center: o, radius: r);
    Paint pen(Color col, double sw) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = sw
      ..strokeCap = StrokeCap.round
      ..color = col;
    c.drawArc(arc, math.pi, math.pi, false, pen(const Color(0xD0141A2C), 22));
    c.drawArc(arc, math.pi, math.pi, false, pen(const Color(0xFF3A4568), 14));
    c.drawArc(arc, ang(st._needleZone - st._needleWidth / 2), math.pi * st._needleWidth, false, pen(const Color(0xFFFFD24A), 16));
    final x = (math.sin(st._needle) + 1) / 2, at = o + Offset(math.cos(ang(x)), math.sin(ang(x))) * r;
    _orb(c, at, h * 0.036, col, glow: 1.6);
    // снаряд: над ладонью крутится, при удаче летит в мишень
    final hand = Offset(heroX + hh * 0.42, foot - hh * 0.95);
    if (st._flash > 0.12) {
      final k = 1 - (st._flash - 0.12) / 0.38;
      _orb(c, Offset.lerp(hand, Offset(tx - th * 0.2, foot - th * 0.95), k)!, h * 0.034, col, glow: 2);
    } else {
      _orb(c, hand + Offset(math.cos(st._clock * 11) * 3, math.sin(st._clock * 11) * 3), h * 0.030, col);
    }
    if (hit > 0 && hit < 0.35) {
      for (var i = 0; i < 9; i++) {
        final d = Offset(math.cos(i * 0.7), math.sin(i * 0.7)) * (34 * (1 - hit) + 12);
        c.drawCircle(Offset(tx - th * 0.2, foot - th * 0.95) + d, 4, Paint()..color = col.withValues(alpha: hit * 2.6));
      }
    }
    for (var i = 0; i < 10; i++) {
      c.drawCircle(o + Offset((i - 4.5) * 17, -h * 0.07), 5, Paint()..color = i < st._tries ? (i < st._hits ? const Color(0xFFFFD24A) : const Color(0xFF8A3A30)) : const Color(0x90303850));
    }
  }

  void _catch(Canvas c, double w, double h, double hh) {
    final foot = h * 0.93;
    // ветер
    for (var i = 0; i < 16; i++) {
      final k = (st._clock * 0.5 + i / 16) % 1;
      final y = h * (0.2 + 0.6 * ((i * 37 % 16) / 16));
      final p = Path()
        ..moveTo(w * (k * 1.3 - 0.2), y)
        ..relativeQuadraticBezierTo(26, -9, 52, 0);
      c.drawPath(
          p,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = const Color(0x40E0F8FF));
    }
    for (final (x, y, dark) in st._orbs) {
      final o = Offset(x * w + math.sin(y * 8 + x * 20) * 6, h * (0.16 + 0.77 * y));
      _orb(c, o, h * 0.034, dark ? const Color(0xFF7A2AA8) : const Color(0xFF7AD0FF), glow: dark ? 1.4 : 1);
      if (dark) {
        for (var i = 0; i < 5; i++) {
          final ang = i * 1.257 + st._clock * 3;
          c.drawLine(o + Offset(math.cos(ang), math.sin(ang)) * h * 0.036, o + Offset(math.cos(ang), math.sin(ang)) * h * 0.056, Paint()
            ..color = const Color(0xFF3A1050)
            ..strokeWidth = 3);
        }
      }
    }
    final x = st._catcher * w;
    final step = st._dir == 0 ? 0 : (st._clock * 9).floor() % 4;
    _char(c, st.widget.ctrl.state.hero.sprite, x, foot, hh, frame: (st._dir < 0 ? 4 : st._dir > 0 ? 8 : 0) + step);
    // чаша маны над головой — её ширина и есть зона ловли
    final bowl = Rect.fromCenter(center: Offset(x, foot - hh * 1.02), width: w * 0.18, height: h * 0.10);
    c.drawArc(bowl, 0, math.pi, true, Paint()..color = const Color(0xB05AB0F0));
    c.drawArc(
        bowl,
        0,
        math.pi,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..color = const Color(0xFFFFE08A));
    c.drawLine(bowl.centerLeft, bowl.centerRight, Paint()
      ..color = const Color(0xFFBFE8FF)
      ..strokeWidth = 3);
  }

  void _rhythm(Canvas c, double w, double h, double hh) {
    final foot = h * 0.93;
    final o = Offset(w * 0.46, h * 0.55), ring = h * 0.31;
    final p = st._beat / st._beatLen;
    c.drawCircle(o, ring / 0.8, Paint()..color = const Color(0x30102018));
    // волна касается кольца, когда p = 0.8
    final r = ring * p / 0.8;
    c.drawCircle(o, r, Paint()..color = const Color(0xFF8AF0A8).withValues(alpha: 0.20 * (1 - p) + 0.05));
    c.drawCircle(
        o,
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..color = const Color(0xFF9AF8B8));
    final near = (p - 0.8).abs() < 0.1;
    c.drawCircle(
        o,
        ring,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = near ? 8 : 4
          ..color = near ? const Color(0xFFFFF0A0) : const Color(0xFFD8B050));
    // тот, кого лечат, — в центре
    final patient = switch (st.widget.ctrl.lessonSubject) { 'ch1_5' => 'maid', 'fitz_heal' => 'rudeus', _ => 'villager_m' };
    _char(c, patient, o.dx, o.dy + hh * 0.52, hh);
    _char(c, st.widget.ctrl.state.hero.sprite, w * 0.17, foot, hh, frame: 8);
    if (st._teacher case final t?) _char(c, t, w * 0.07, foot - h * 0.03, hh, frame: 8);
    // сердечки за каждый точный удар
    for (var i = 0; i < 10; i++) {
      final q = Offset(w * 0.46 + (i - 4.5) * 19, h * 0.955);
      final on = i < st._good;
      final heart = Path()
        ..moveTo(q.dx, q.dy + 6)
        ..cubicTo(q.dx - 13, q.dy - 3, q.dx - 6, q.dy - 11, q.dx, q.dy - 4)
        ..cubicTo(q.dx + 6, q.dy - 11, q.dx + 13, q.dy - 3, q.dx, q.dy + 6);
      c.drawPath(heart, Paint()..color = on ? const Color(0xFFFF6A7A) : const Color(0x80303850));
    }
    if (st._flash > 0) {
      final k = 1 - st._flash / 0.5;
      for (var i = 0; i < 12; i++) {
        final d = Offset(math.cos(i * 0.524), math.sin(i * 0.524)) * (ring * (0.4 + 0.7 * k));
        c.drawCircle(o + d, 5 * (1 - k) + 1, Paint()..color = const Color(0xFFD0FFD8).withValues(alpha: 1 - k));
      }
    }
  }

  void _runes(Canvas c, double w, double h, double hh) {
    final foot = h * 0.74;
    _char(c, st.widget.ctrl.state.hero.sprite, w * 0.20, foot, hh, frame: 8);
    if (st._teacher case final t?) _char(c, t, w * 0.80, foot, hh, frame: 4);
    // каменная плита с руной
    final o = Offset(w / 2, h * 0.45);
    final slab = RRect.fromRectAndRadius(Rect.fromCenter(center: o, width: h * 0.46, height: h * 0.46), const Radius.circular(12));
    c.drawRRect(slab.shift(const Offset(0, 7)), Paint()..color = const Color(0x80000000));
    c.drawRRect(slab, Paint()..color = const Color(0xFF4A4E62));
    c.drawRRect(slab.deflate(7), Paint()..color = const Color(0xFF30344A));
    final shown = st._shown;
    if (shown >= 0) {
      final col = _LessonViewState._runeColors[shown];
      for (var i = 4; i >= 1; i--) {
        c.drawCircle(o, h * 0.055 * i, Paint()..color = col.withValues(alpha: 0.08));
      }
      _glyph(c, _LessonViewState._symbols[shown], o, h * 0.24, col);
    } else if (st._show <= 0) {
      _glyph(c, '?', o, h * 0.18, const Color(0xFF7A80A0));
    }
    // введённые руны
    final n = st._seq.length;
    for (var i = 0; i < n; i++) {
      final q = Offset(w / 2 + (i - (n - 1) / 2) * 30, h * 0.745);
      c.drawCircle(q, 12, Paint()..color = const Color(0xC0141A2C));
      if (st._show <= 0 && i < st._input.length) {
        final s = st._input[i];
        _glyph(c, _LessonViewState._symbols[s], q, 17, _LessonViewState._runeColors[s]);
      } else {
        c.drawCircle(q, 3, Paint()..color = const Color(0xFF5A6080));
      }
    }
  }

  void _glyph(Canvas c, String text, Offset at, double size, Color color) {
    final tp = TextPainter(text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, height: 1)), textDirection: TextDirection.ltr)..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _LessonPainter old) => true;
}
