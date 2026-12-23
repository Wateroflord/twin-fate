/// Дворик питомцев: все найденные гуляют вместе с героем. Нажми на зверя — погладить.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../content/pets.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'theme.dart';

class PetYard extends StatefulWidget {
  const PetYard({super.key, required this.ctrl, required this.sheets, this.height = 128});
  final GameController ctrl;
  final SpriteSheets sheets;
  final double height;

  @override
  State<PetYard> createState() => _PetYardState();
}

class _Walker {
  _Walker(this.def, this.x, this.y);
  final PetDef def;
  double x, y, to = 0.5, rest = 0;

  /// Когда погладили.
  double love = -9;
  bool left = false;
}

class _PetYardState extends State<PetYard> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);
  final Scenery _scenery = Scenery();
  final math.Random _rnd = math.Random();
  final Map<String, _Walker> _pets = {};
  double _last = 0;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    _scenery.dispose();
    super.dispose();
  }

  void _tick(Duration d) {
    final now = d.inMicroseconds / 1e6, dt = (now - _last).clamp(0.0, 0.05);
    _last = now;
    final own = pets.where((p) => widget.ctrl.state.pets.contains(p.id)).toList();
    for (final (i, p) in own.indexed) {
      final w = _pets.putIfAbsent(p.id, () => _Walker(p, 0.15 + 0.7 * _rnd.nextDouble(), 0.80 + 0.045 * (i % 4)));
      if (now - w.love < 1.6) continue; // стоит и радуется
      if (w.rest > 0) {
        w.rest -= dt;
        if (w.rest <= 0) w.to = 0.08 + 0.84 * _rnd.nextDouble();
        continue;
      }
      // свой питомец держится рядом с героем
      final goal = widget.ctrl.state.pet == p.id ? 0.42 + 0.06 * math.sin(now * 0.3) : w.to;
      final d = goal - w.x;
      if (d.abs() < 0.01) {
        w.rest = 1 + 3 * _rnd.nextDouble();
        continue;
      }
      w.left = d < 0;
      w.x += d.sign * math.min(d.abs(), dt * 0.07);
    }
    _t.value = now;
  }

  void _pet(Offset at, Size z) {
    _Walker? best;
    var far = 46.0;
    for (final w in _pets.values) {
      final d = (Offset(w.x * z.width, w.y * z.height - 26) - at).distance;
      if (d < far) {
        far = d;
        best = w;
      }
    }
    if (best == null) return;
    best.love = _last;
    widget.ctrl.sound.sfx(best.def.id == 'dog' ? 'dog' : 'bonus', volume: 0.5);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final z = Size(box.maxWidth, widget.height);
        return ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: GestureDetector(
            onTapDown: (d) => _pet(d.localPosition, z),
            child: CustomPaint(size: z, painter: _YardPainter(this)),
          ),
        );
      });
}

class _YardPainter extends CustomPainter {
  _YardPainter(this.st) : super(repaint: st._t);
  final _PetYardState st;

  @override
  void paint(Canvas c, Size z) {
    final ctrl = st.widget.ctrl, a = st.widget.sheets, t = st._t.value;
    st._scenery.paint(c, z, 'yard', hour: ctrl.state.clock / 60, season: ctrl.state.season, horizon: 0.5, t: t);
    final foot = z.height * 0.90;
    void shadow(double x, double y, double w) =>
        c.drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: w * 0.26), Paint()..color = const Color(0x55000000));
    final list = st._pets.values.toList()..sort((p, q) => p.y.compareTo(q.y));
    void hero() {
      shadow(z.width * 0.5, foot, 44);
      a.draw(c, ctrl.state.hero.sprite, Rect.fromLTWH((z.width * 0.5 - 32).roundToDouble(), (foot - 64 + math.sin(t * 2)).roundToDouble(), 64, 64), frame: 0);
    }

    hero();
    for (final w in list) {
      final x = w.x * z.width, y = w.y * z.height + 8;
      final joy = t - w.love;
      final moving = joy > 1.6 && (w.rest <= 0) && (ctrl.state.pet != w.def.id || (0.42 - w.x).abs() > 0.08);
      final hop = joy < 1.6 ? math.sin(joy * 11).abs() * 9 * (1 - joy / 1.6) : 0.0;
      shadow(x, y - 1, 34);
      final dir = joy < 1.6 ? 0 : (w.left ? 4 : 8);
      a.draw(c, w.def.sprite, Rect.fromLTWH((x - 40).roundToDouble(), (y - 72 - hop).roundToDouble(), 80, 80), frame: dir + (moving ? (t * 6).floor() % 4 : (joy < 1.6 ? (t * 6).floor() % 4 : 0)));
      if (joy < 1.6) {
        for (var i = 0; i < 4; i++) {
          final p = (joy / 1.6 - i * 0.12).clamp(0.0, 1.0);
          if (p <= 0 || p >= 1) continue;
          final o = Offset(x + (i - 1.5) * 13 + math.sin(p * 6 + i) * 4, y - 46 - p * 38);
          final col = Paint()..color = Color.fromRGBO(240, 90, 110, 1 - p);
          for (final (dx, dy, ww, hh) in const [(-3.0, -2.0, 2.0, 3.0), (1.0, -2.0, 2.0, 3.0), (-3.0, 0.0, 6.0, 2.0), (-2.0, 2.0, 4.0, 1.0), (-1.0, 3.0, 2.0, 1.0)]) {
            c.drawRect(Rect.fromLTWH(o.dx + dx * 1.8, o.dy + dy * 1.8, ww * 1.8, hh * 1.8), col);
          }
        }
      }
    }
  }

  @override
  bool shouldRepaint(_YardPainter old) => true;
}
