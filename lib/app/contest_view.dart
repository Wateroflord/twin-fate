/// Состязания на ярмарке: стрельба из лука и скачки.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/atlas.dart';
import '../services/game_controller.dart';
import 'chapter_card.dart';
import 'mini_stage.dart';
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

  /// Стрелы, застрявшие в мишени: смещение от центра в долях ширины поля.
  final List<double> _stuck = [];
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
  double _popAge = 0;
  int _kid = 0;

  /// Летящие снежки и брызги: окошко, возраст, попал ли.
  final List<(int, double, bool)> _balls = [];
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
        _popAge += dt;
        for (var i = 0; i < _balls.length; i++) {
          final b = _balls[i];
          _balls[i] = (b.$1, b.$2 + dt, b.$3);
        }
        _balls.removeWhere((b) => b.$2 > 0.7);
        if (_popT <= 0) {
          _popAge = 0;
          _kid = _rnd.nextInt(3);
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
    _stuck.add(-_target);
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
    _balls.add((i, 0, i == _pop));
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

  String get _title => switch (widget.ctrl.contestKind) {
        'archery' => 'Стрельба из лука',
        'snowball' => 'Снежная битва',
        'sled' => 'Санки с Ледяной горки',
        _ => 'Скачки',
      };

  String get _score => switch (widget.ctrl.contestKind) {
        'archery' => 'Стрелы: ${5 - _arrow} · очки: ${_hits.fold<int>(0, (a, b) => a + b)}',
        'snowball' => 'Снежков: ${10 - _throws} · попаданий: $_hitsN',
        'sled' => 'Кочек: $_bumps/10 · чистых: $_clean',
        _ => 'Место: ${_rivals.where((r) => r > _me).length + 1} из 4',
      };

  void _act() {
    if (_archery) {
      _shoot();
    } else if (_sled) {
      _jump();
    } else if (!_snowball) {
      _whip();
    }
  }

  /// Центры сугробов: два ряда по три, дальний ряд меньше.
  static Offset _drift(int i, Size z) {
    final back = i < 3;
    return Offset(z.width * (back ? const [0.27, 0.5, 0.73] : const [0.18, 0.5, 0.82])[i % 3], z.height * (back ? 0.56 : 0.84));
  }

  static double _driftR(int i, Size z) => z.height * (i < 3 ? 0.15 : 0.21);

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final season = (_snowball || _sled) ? 3 : ctrl.sceneSeason;
    final (icon, label) = _archery
        ? (Icons.gps_fixed, 'Выстрел')
        : _sled
            ? (Icons.keyboard_double_arrow_up, 'Прыжок')
            : (Icons.bolt, 'Хлыст');
    return Material(
      color: const Color(0xFF0A0E1A),
      child: LayoutBuilder(builder: (context, box) {
        final size = Size(box.maxWidth, box.maxHeight);
        return Stack(children: [
          Positioned.fill(
            child: SceneryBackdrop(
              kind: _snowball || _sled ? 'snow' : (_archery ? 'yard' : 'field'),
              hour: ctrl.state.clock / 60,
              season: season,
              horizon: _sled ? 0.5 : 0.4,
            ),
          ),
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                if (_snowball) {
                  var best = -1;
                  var bd = size.height * 0.24;
                  for (var i = 0; i < 6; i++) {
                    final dist = (_drift(i, size) - Offset(0, _driftR(i, size) * 0.5) - d.localPosition).distance;
                    if (dist < bd) (best, bd) = (i, dist);
                  }
                  if (best >= 0) setState(() => _throw(best));
                } else {
                  setState(_act);
                }
              },
              child: CustomPaint(painter: _ContestPainter(this, season)),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: MiniTop(title: _title, score: _score, msg: _msg, done: _done, onClose: ctrl.closeContest),
          ),
          if (!_done && !_snowball)
            Positioned(
              right: 22,
              bottom: 18,
              child: SafeArea(child: RoundAction(icon: icon, label: label, onTap: () => setState(_act))),
            ),
        ]);
      }),
    );
  }
}

/// Рисует поле состязания спрайтами игры поверх пейзажа.
class _ContestPainter extends CustomPainter {
  _ContestPainter(this.st, this.season);
  final _ContestViewState st;
  final int season;

  Atlas get a => st.widget.sheets;
  static final Paint _shade = Paint()..color = const Color(0x55000000);

  /// Спрайт персонажа: x — центр, y — низ; [crop] — показать только верхнюю часть (доля).
  void _char(Canvas c, String sprite, double x, double y, double h, {int frame = 0, double crop = 1, bool flip = false}) {
    final (img, src) = a.source(sprite, frame);
    if (src == null) return;
    final s = Rect.fromLTWH(src.left, src.top, src.width, src.height * crop);
    final dst = Rect.fromLTWH(x - h / 2 * src.width / src.height, y - h * crop, h * src.width / src.height, h * crop);
    if (flip) {
      c.save();
      c.translate(dst.center.dx * 2, 0);
      c.scale(-1, 1);
      c.drawImageRect(img, s, dst, a.px);
      c.restore();
    } else {
      c.drawImageRect(img, s, dst, a.px);
    }
  }

  void _obj(Canvas c, String name, double x, double y, double k) {
    final src = a.objectSrc(name);
    if (src == null) return;
    c.drawImageRect(a.objectsFor(season), src, Rect.fromLTWH(x - src.width * k / 2, y - src.height * k, src.width * k, src.height * k), a.px);
  }

  void _label(Canvas c, String text, Offset at, {Color color = Colors.white, double size = 12}) {
    final tp = TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontWeight: FontWeight.bold, fontFamily: pixelFont, shadows: const [Shadow(blurRadius: 3), Shadow(offset: Offset(0, 1))])),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    if (st._archery) {
      _paintArchery(canvas, size);
    } else if (st._snowball) {
      _paintSnow(canvas, size);
    } else if (st._sled) {
      _paintSled(canvas, size);
    } else {
      _paintRace(canvas, size);
    }
  }

  // ---------------------------------------------------------------- лук

  void _paintArchery(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final ty = h * 0.50, r = h * 0.155;
    final x = w / 2 + st._target * w * 0.36;
    for (final (o, ox, oy, k) in const [('barrel_big', 0.10, 0.72, 2.6), ('barrel', 0.17, 0.74, 2.6), ('crate', 0.88, 0.70, 2.6), ('hay', 0.94, 0.62, 2.2)]) {
      _obj(c, o, w * ox, h * oy, k);
    }
    // стойка и щит
    final wood = Paint()
      ..color = const Color(0xFF6A4426)
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.square;
    c.drawOval(Rect.fromCenter(center: Offset(x, ty + r * 1.62), width: r * 2.2, height: r * 0.3), _shade);
    c.drawLine(Offset(x - r * 0.4, ty), Offset(x - r * 0.8, ty + r * 1.6), wood);
    c.drawLine(Offset(x + r * 0.4, ty), Offset(x + r * 0.8, ty + r * 1.6), wood);
    final o = Offset(x, ty);
    c.drawCircle(o, r + 5, Paint()..color = const Color(0xFF3A2414));
    for (final (k, col) in const [
      (1.0, Color(0xFFF0E8D0)), (0.8, Color(0xFF30363E)), (0.62, Color(0xFF3E78B8)), (0.42, Color(0xFFD0403A)), (0.2, Color(0xFFFFD648))
    ]) {
      c.drawCircle(o, r * k, Paint()..color = col);
    }
    // попавшие стрелы
    for (var i = 0; i < st._stuck.length; i++) {
      final fresh = i == st._stuck.length - 1 ? st._flash : 0.0;
      if (fresh > 0.45) continue;
      final dx = st._stuck[i] * w * 0.36;
      if (dx.abs() > r) continue;
      final p = o + Offset(dx, (i.isEven ? -1 : 1) * r * 0.07 * i);
      c.drawLine(p, p + Offset(4, 13), Paint()
        ..color = const Color(0xFF8A5A2A)
        ..strokeWidth = 3);
      c.drawLine(p + const Offset(4, 13), p + const Offset(9, 15), Paint()
        ..color = const Color(0xFFF4F4F4)
        ..strokeWidth = 4);
    }
    // прицел
    final hot = st._target.abs() < 0.07;
    final sight = Paint()
      ..color = (hot ? const Color(0xFFFFF0A0) : const Color(0xCCFFE07A))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final m = Offset(w / 2, ty);
    c.drawCircle(m, r * 0.34, sight);
    for (final d in const [Offset(1, 0), Offset(-1, 0), Offset(0, 1), Offset(0, -1)]) {
      c.drawLine(m + d * r * 0.24, m + d * r * 0.62, sight);
    }
    // стрелок со спины
    final by = h * 1.03;
    _char(c, st.widget.ctrl.state.hero.sprite, w / 2 - h * 0.17, by, h * 0.36, frame: 12);
    final bow = Path()
      ..moveTo(w / 2 - h * 0.055, h * 0.70)
      ..quadraticBezierTo(w / 2 + h * 0.03, h * 0.82, w / 2 - h * 0.055, h * 0.96);
    c.drawPath(bow, Paint()
      ..color = const Color(0xFF2A1A10)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8);
    c.drawPath(bow, Paint()
      ..color = const Color(0xFFA8713A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4);
    // летящая стрела
    if (st._flash > 0.45) {
      final t = 1 - (st._flash - 0.45) / 0.55;
      final p = Offset.lerp(Offset(w / 2 - h * 0.03, h * 0.82), m, t)!;
      final len = h * 0.12 * (1 - t * 0.7);
      c.drawLine(p, p + Offset(0, len), Paint()
        ..color = const Color(0xFFD8B070)
        ..strokeWidth = 5 * (1 - t * 0.5));
    }
    for (var i = 0; i < 5; i++) {
      final box = Rect.fromLTWH(18 + i * 34.0, h - 46, 30, 30);
      c.drawRRect(RRect.fromRectAndRadius(box, const Radius.circular(5)), Paint()..color = const Color(0xC0141A2C));
      if (i < st._hits.length) {
        final v = st._hits[i];
        _label(c, '$v', box.center, color: v >= 9 ? const Color(0xFFFFD648) : v >= 6 ? const Color(0xFF9AE09A) : const Color(0xFFB8BCC8), size: 14);
      }
    }
  }

  // ---------------------------------------------------------------- скачки

  void _paintRace(Canvas c, Size z) {
    final w = z.width, h = z.height;
    final top = h * 0.42, bottom = h * 0.86, lane = (bottom - top) / 4;
    final span = w * 3.4; // длина дорожки на экране
    double sx(double r) => w * 0.34 + (r - st._me) * span;
    // дальние кусты и забор бегут медленнее
    for (var i = 0; i < 26; i++) {
      final x = (i * 170.0 - st._me * span * 0.55) + 30;
      if (x > -60 && x < w + 60) _obj(c, i % 4 == 0 ? 'tree1' : (i.isEven ? 'bush' : 'bush2'), x, top - 2, 2.2);
    }
    c.drawRect(Rect.fromLTRB(0, top, w, bottom), Paint()..color = const Color(0xFFA9794A));
    c.drawRect(Rect.fromLTRB(0, top, w, top + 5), Paint()..color = const Color(0xFF7C5432));
    c.drawRect(Rect.fromLTRB(0, bottom - 4, w, bottom), Paint()..color = const Color(0xFF7C5432));
    final groove = Paint()..color = const Color(0x33502E14);
    for (var i = 0; i < 80; i++) {
      final x = (i * 53.0 - st._me * span) % (w + 80) - 40;
      final y = top + 10 + (i * 37 % 97) / 97 * (bottom - top - 20);
      c.drawRect(Rect.fromLTWH(x, y, 18, 3), groove);
    }
    for (var i = 1; i < 4; i++) {
      c.drawRect(Rect.fromLTWH(0, top + lane * i, w, 2), Paint()..color = const Color(0x40FFF0D0));
    }
    // старт и финиш
    for (final (r, fin) in const [(0.0, false), (1.0, true)]) {
      final x = sx(r) + 34;
      if (x < -30 || x > w + 30) continue;
      final cell = lane / 4;
      for (var i = 0; i < 16; i++) {
        for (var j = 0; j < (fin ? 2 : 1); j++) {
          c.drawRect(Rect.fromLTWH(x + j * cell, top + i * cell, cell, cell),
              Paint()..color = fin ? ((i + j).isEven ? Colors.white : const Color(0xFF20242E)) : const Color(0xB0FFFFFF));
        }
      }
      if (fin) _obj(c, 'banner_red', x + cell, top + 4, 2.4);
    }
    final racers = [
      (st._rivals[0], 'villager_m', false),
      (st._me, st.widget.ctrl.state.hero.sprite, true),
      (st._rivals[1], 'adv_m', false),
      (st._rivals[2], 'villager_f', false),
    ];
    for (var i = 0; i < 4; i++) {
      final (r, who, me) = racers[i];
      final x = sx(r.clamp(0, 1.06)), y = top + lane * (i + 1) - 4;
      if (x < -70) {
        _label(c, '◀', Offset(12, y - 20), color: const Color(0xFFD0D4E0));
        continue;
      }
      if (x > w + 60) {
        _label(c, '▶', Offset(w - 120, y - 20), color: const Color(0xFFFFB0A0));
        continue;
      }
      final step = (st._t * 11 + i * 1.7).floor();
      final hop = (step % 4 == 1 || step % 4 == 2) ? 3.0 : 0.0;
      final hs = lane * 1.5;
      c.drawOval(Rect.fromCenter(center: Offset(x, y), width: hs * 0.8, height: 9), _shade);
      // пыль из-под копыт
      for (var k = 0; k < 4; k++) {
        final age = (st._t * 2.6 + k * 0.25 + i * 0.13) % 1;
        c.drawCircle(Offset(x - hs * 0.4 - age * 34, y - 3 - age * 10), 3 + age * 6, Paint()..color = Color.fromRGBO(222, 190, 146, (1 - age) * 0.55));
      }
      final horse = _HorseArt.frame(i, step % 4);
      final hw = hs * 1.25, hh = hw * 30 / 42;
      _char(c, 'char:$who', x - hw * 0.05, y - hh * 0.50 - hop, hs * 0.56, frame: 8, crop: 0.84);
      c.drawImageRect(horse, const Rect.fromLTWH(0, 0, 42, 30), Rect.fromLTWH(x - hw / 2, y - hh - hop, hw, hh), a.px);
      if (me) _label(c, 'ты', Offset(x, y - hs * 1.12 - hop), color: const Color(0xFFFFE07A));
    }
    // общий ход скачки
    final bar = Rect.fromLTWH(w * 0.30, h * 0.225, w * 0.40, 6);
    c.drawRRect(RRect.fromRectAndRadius(bar, const Radius.circular(3)), Paint()..color = const Color(0xB0101628));
    for (final (r, _, me) in racers) {
      c.drawCircle(Offset(bar.left + bar.width * r.clamp(0.0, 1.0), bar.center.dy), me ? 6 : 4, Paint()..color = me ? const Color(0xFFFFD648) : const Color(0xFFB8BCC8));
    }
    // ритм
    final beat = Rect.fromLTWH(w * 0.16, h - 32, w * 0.62, 18);
    c.drawRRect(RRect.fromRectAndRadius(beat.inflate(4), const Radius.circular(8)), Paint()..color = const Color(0xD0141A2C));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(beat.left + beat.width * 0.42, beat.top, beat.width * 0.2, beat.height), const Radius.circular(4)),
        Paint()..color = st._inZone ? const Color(0xFF5CC85C) : const Color(0xFF3A8A3A));
    c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(beat.left + st._beat * (beat.width - 7), beat.top - 3, 7, beat.height + 6), const Radius.circular(3)),
        Paint()..color = st._inZone ? Colors.white : const Color(0xFFFFD040));
  }

  // ---------------------------------------------------------------- снежки

  void _paintSnow(Canvas c, Size z) {
    final w = z.width, h = z.height;
    for (final (o, ox, oy, k) in const [('pine', 0.06, 0.60, 3.2), ('pine', 0.94, 0.58, 3.2), ('pine', 0.38, 0.47, 2.2), ('pine', 0.62, 0.46, 2.2), ('pine', 0.02, 0.98, 4.2), ('pine', 0.98, 0.98, 4.2)]) {
      _obj(c, o, w * ox, h * oy, k);
    }
    for (var i = 0; i < 6; i++) {
      final o = _ContestViewState._drift(i, z), r = _ContestViewState._driftR(i, z);
      if (st._pop == i) {
        final up = (math.min(st._popAge / 0.14, 1.0) * math.min(math.max(st._popT, 0) / 0.12, 1.0)).clamp(0.0, 1.0);
        final kh = r * 1.25;
        _char(c, const ['char:kid_b', 'char:kid_bully', 'char:kid_quiet'][st._kid], o.dx, o.dy - r * 0.10 + kh * 0.45 * (1 - up), kh, crop: 0.4 + 0.6 * up);
      }
      // сугроб с бликом и тенью
      final rect = Rect.fromCenter(center: Offset(o.dx, o.dy + r * 0.25), width: r * 2.7, height: r * 1.35);
      c.drawOval(rect.translate(0, 5), Paint()..color = const Color(0x558098C0));
      c.drawOval(rect, Paint()..color = const Color(0xFFD4E2F2));
      c.drawOval(Rect.fromCenter(center: rect.center - Offset(r * 0.12, r * 0.12), width: r * 2.3, height: r * 1.0), Paint()..color = const Color(0xFFF2F7FD));
      c.drawOval(Rect.fromCenter(center: rect.center - Offset(r * 0.45, r * 0.32), width: r * 0.8, height: r * 0.26), Paint()..color = Colors.white);
    }
    for (final (i, age, hit) in st._balls) {
      final to = _ContestViewState._drift(i, z) - Offset(0, _ContestViewState._driftR(i, z) * 0.75);
      const fly = 0.16;
      if (age < fly) {
        final t = age / fly;
        final p = Offset.lerp(Offset(w / 2, h * 1.05), to, t)! - Offset(0, math.sin(t * math.pi) * h * 0.12);
        c.drawCircle(p, 13 - 6 * t, Paint()..color = const Color(0xFFB8CCE4));
        c.drawCircle(p - const Offset(2, 2), 10 - 5 * t, Paint()..color = Colors.white);
      } else {
        final t = (age - fly) / 0.54;
        for (var k = 0; k < 9; k++) {
          final ang = k * 0.698 + i;
          final d = (12 + 26 * t) * (hit ? 1.25 : 0.8);
          c.drawCircle(to + Offset(math.cos(ang) * d, math.sin(ang) * d + 30 * t * t), 4.5 * (1 - t), Paint()..color = Color.fromRGBO(255, 255, 255, 1 - t));
        }
        if (hit) _label(c, '+1', to - Offset(0, 22 + 24 * t), color: const Color(0xFFFFE07A), size: 18);
      }
    }
  }

  // ---------------------------------------------------------------- санки

  void _paintSled(Canvas c, Size z) {
    final w = z.width, h = z.height;
    double gy(double x) => h * 0.60 + h * 0.17 * (x / w);
    final run = st._t * w * 0.42;
    // ели позади
    for (var i = 0; i < 9; i++) {
      final x = (i * w / 7 - run * 0.45) % (w * 9 / 7) - w * 0.1;
      _obj(c, 'pine', x, gy(x) + 4, 2.4 + (i % 3) * 0.5);
    }
    // склон
    final slope = Path()
      ..moveTo(0, gy(0))
      ..lineTo(w, gy(w))
      ..lineTo(w, h)
      ..lineTo(0, h)
      ..close();
    c.drawPath(slope, Paint()..color = const Color(0xFFE8F0FA));
    c.drawLine(Offset(0, gy(0)), Offset(w, gy(w)), Paint()
      ..color = Colors.white
      ..strokeWidth = 5);
    for (var i = 0; i < 46; i++) {
      final x = (i * 97.0 - run) % (w + 120) - 60;
      final y = gy(x) + 14 + (i * 53 % 101) / 101 * h * 0.26;
      c.drawLine(Offset(x, y), Offset(x + 26, y + 4.5), Paint()
        ..color = const Color(0xFFC4D4E8)
        ..strokeWidth = 3);
    }
    double bx(double b) => w * 0.17 + b * w * 0.8;
    // зона прыжка
    final zl = bx(0.08), zr = bx(0.26);
    final hot = st._bump > 0.08 && st._bump < 0.26;
    c.drawPath(
        Path()
          ..moveTo(zl, gy(zl))
          ..lineTo(zr, gy(zr))
          ..lineTo(zr, gy(zr) + 24)
          ..lineTo(zl, gy(zl) + 24)
          ..close(),
        Paint()..color = hot ? const Color(0xCC58B0F8) : const Color(0x884A90E0));
    // кочка
    final b = bx(st._bump);
    c.drawPath(
        Path()
          ..moveTo(b - 26, gy(b) + 2)
          ..quadraticBezierTo(b, gy(b) - 38, b + 26, gy(b) + 5)
          ..close(),
        Paint()..color = const Color(0xFFB4C8E0));
    c.drawPath(
        Path()
          ..moveTo(b - 20, gy(b) - 2)
          ..quadraticBezierTo(b - 6, gy(b) - 32, b + 10, gy(b) - 14)
          ..quadraticBezierTo(b - 6, gy(b) - 14, b - 20, gy(b) - 2)
          ..close(),
        Paint()..color = Colors.white);
    // санки
    final x = bx(0) - 10;
    final air = math.sin((st._air / 0.45).clamp(0.0, 1.0) * math.pi) * h * 0.17;
    final y = gy(x) - air;
    c.drawOval(Rect.fromCenter(center: Offset(x, gy(x) + 4), width: 66 - air * 0.3, height: 9), Paint()..color = const Color(0x558098C0));
    for (var k = 0; k < 7 && air < 2; k++) {
      final age = (st._t * 3 + k / 7) % 1;
      c.drawCircle(Offset(x - 32 - age * 40, y - age * 16 + (k % 3) * 3), 4 * (1 - age) + 1, Paint()..color = Color.fromRGBO(255, 255, 255, 1 - age));
    }
    c.save();
    c.translate(x, y);
    c.rotate(air > 2 ? -0.10 : 0.11);
    final sp = Paint()
      ..color = const Color(0xFF7A4A22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    c.drawPath(
        Path()
          ..moveTo(-32, 0)
          ..lineTo(26, 0)
          ..quadraticBezierTo(40, -2, 36, -14),
        sp);
    c.drawLine(const Offset(-20, 0), const Offset(-20, -10), sp);
    c.drawLine(const Offset(14, 0), const Offset(14, -10), sp);
    c.drawRect(const Rect.fromLTWH(-30, -15, 54, 7), Paint()..color = const Color(0xFFC04038));
    _char(c, st.widget.ctrl.state.hero.sprite, -2, -8, 58, frame: 8, crop: 0.86);
    c.restore();
  }

  @override
  bool shouldRepaint(_ContestPainter old) => true;
}

/// Скачущая лошадь: рисуется один раз в маленькую картинку 42×30, поэтому выглядит как пиксельный спрайт.
class _HorseArt {
  static final Map<int, ui.Image> _cache = {};
  static const _coats = [
    (Color(0xFF4A4650), Color(0xFF24222A)),
    (Color(0xFFA8622E), Color(0xFF4A2A18)),
    (Color(0xFFE4DCCC), Color(0xFFA8A094)),
    (Color(0xFF7A4226), Color(0xFFE0C080)),
  ];

  static ui.Image frame(int coat, int f) => _cache.putIfAbsent(coat * 4 + f, () => _make(coat % 4, f));

  static ui.Image _make(int coat, int f) {
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final (body, mane) = _coats[coat];
    // выбросы ног по кадрам галопа: (задняя пара, передняя пара, подъём)
    final (back, front, lift) = const [(-7.0, 7.0, 3.0), (-3.0, 3.0, 1.0), (5.0, -4.0, 2.0), (1.0, 0.0, 0.0)][f];
    void pass(double grow, Color? flat) {
      Paint p(Color col, double w) => Paint()
        ..isAntiAlias = false
        ..color = flat ?? col
        ..strokeWidth = w + grow
        ..strokeCap = StrokeCap.square
        ..style = PaintingStyle.stroke;
      final dark = Color.lerp(body, Colors.black, 0.32)!;
      // дальние ноги темнее
      c.drawLine(const Offset(14, 18), Offset(14 + back * 0.6 + 3, 26 - lift), p(dark, 2));
      c.drawLine(const Offset(26, 18), Offset(26 + front * 0.6 - 3, 26 - lift), p(dark, 2));
      // хвост
      c.drawLine(const Offset(9, 13), Offset(4, 16.0 + f % 2), p(mane, 2));
      c.drawLine(Offset(4, 16.0 + f % 2), Offset(2, 20.0 - f % 2), p(mane, 2));
      // туловище, шея, голова
      final fill = Paint()
        ..isAntiAlias = false
        ..color = flat ?? body;
      c.drawOval(Rect.fromLTRB(8 - grow / 2, 10 - grow / 2, 30 + grow / 2, 20.5 + grow / 2), fill);
      c.drawLine(const Offset(27, 14), const Offset(32, 7), p(body, 6));
      c.drawLine(const Offset(33, 6.5), const Offset(38, 9), p(body, 4));
      c.drawLine(const Offset(32, 3), const Offset(32, 4), p(body, 1));
      c.drawLine(const Offset(30, 4), const Offset(24, 11), p(mane, 2));
      // ближние ноги
      c.drawLine(const Offset(12, 18), Offset(12 + back, 27 - lift * 0.5), p(body, 2));
      c.drawLine(const Offset(28, 18), Offset(28 + front, 27 - lift * 0.5), p(body, 2));
      if (flat == null) {
        c.drawRect(const Rect.fromLTWH(34, 6, 1, 1), Paint()..color = const Color(0xFF101418));
        c.drawRect(const Rect.fromLTWH(16, 10, 7, 4), Paint()..color = const Color(0xFFB03A30));
        c.drawRect(const Rect.fromLTWH(12, 11, 3, 1), Paint()..color = Color.lerp(body, Colors.white, 0.3)!);
      }
    }

    pass(2, const Color(0xFF14181E));
    pass(0, null);
    return rec.endRecording().toImageSync(42, 30);
  }
}
