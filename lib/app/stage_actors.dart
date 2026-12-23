/// Герои на нарисованном фоне: выходят на сцену, говорящий подпрыгивает, остальные в тени.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/atlas.dart';

class StageActors extends StatefulWidget {
  const StageActors({super.key, required this.sheets, required this.cast, required this.speaker, required this.narrow, required this.night, this.childish = false});
  final Atlas sheets;

  /// Спрайты слева направо. 'baby_r' — второй близнец.
  final List<String> cast;
  final String? speaker;

  /// Справа открыт список ответов — сцена сдвигается влево.
  final bool narrow;
  final bool night;

  /// Близнецы ещё дети — рисуем их меньше взрослых.
  final bool childish;

  @override
  State<StageActors> createState() => _StageActorsState();
}

class _Actor {
  _Actor(this.x);
  double x, show = 0, lit = 1;
}

class _StageActorsState extends State<StageActors> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final Map<String, _Actor> _on = {};
  Duration _last = Duration.zero;
  double _t = 0, _talkT = 0;
  String? _who;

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

  double _target(int i, int n) {
    final mid = widget.narrow ? 0.24 : 0.5, step = widget.narrow ? math.min(0.13, 0.42 / n) : math.min(0.16, 0.8 / n);
    return mid + (i - (n - 1) / 2) * step;
  }

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.05);
    _last = now;
    setState(() {
      _t += dt;
      _talkT += dt;
      if (_who != widget.speaker) {
        _who = widget.speaker;
        _talkT = 0;
      }
      final n = widget.cast.length;
      for (var i = 0; i < n; i++) {
        final id = widget.cast[i], to = _target(i, n);
        final a = _on.putIfAbsent(id, () => _Actor(to + (to < 0.5 ? -0.10 : 0.10)));
        a.x += (to - a.x) * (1 - math.exp(-dt * 5));
        a.show = math.min(1, a.show + dt * 3);
        final on = widget.speaker == null || !(widget.cast.contains(widget.speaker) || widget.cast.contains('lie:${widget.speaker}')) || widget.speaker == id || 'lie:${widget.speaker}' == id;
        a.lit += ((on ? 1 : 0) - a.lit) * (1 - math.exp(-dt * 8));
      }
      _on.removeWhere((k, a) {
        if (widget.cast.contains(k)) return false;
        a.show -= dt * 4;
        return a.show <= 0;
      });
    });
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: CustomPaint(size: Size.infinite, painter: _ActorsPainter(this)),
      );
}

class _ActorsPainter extends CustomPainter {
  _ActorsPainter(this.st);
  final _StageActorsState st;

  static const _kids = {'kid_quiet', 'kid_bully', 'kid_b', 'norn', 'aisha', 'julie'};

  @override
  void paint(Canvas c, Size z) {
    final w = st.widget;
    final base = z.height * (w.narrow && w.cast.length > 3 ? 0.27 : 0.34);
    for (final e in st._on.entries) {
      final id = e.key, a = e.value;
      final lying = id.startsWith('lie:');
      final sprite = id == 'baby_r' ? 'baby' : (lying ? id.substring(4) : id);
      final child = _kids.contains(sprite) || (w.childish && (sprite == 'hero' || sprite == 'rudeus'));
      final nat = w.sheets.naturalSize(sprite);
      // целое число экранных точек на пиксель — без ряби
      var k = math.max(1.0, (base * (sprite == 'baby' ? 0.66 : child ? 0.8 : 1.0) / (nat.height > 40 ? nat.height * 0.6 : nat.height > 20 ? 24 : 16)).roundToDouble());
      if (sprite.startsWith('boss:')) k = math.max(1, math.min(k, (z.height * 0.66 / nat.height).floorToDouble()));
      final h = nat.height * k, ww = nat.width * k;
      final talk = w.speaker == id && !lying;
      final hop = talk && st._talkT < 0.32 ? math.sin(st._talkT / 0.32 * math.pi) * z.height * 0.028 : 0.0;
      final breath = math.sin(st._t * 2 + a.x * 9) * 0.6;
      final foot = z.height * (sprite == 'baby' ? 0.655 : 0.69) + (talk ? z.height * 0.012 : 0);
      final x = a.x * z.width;
      final fade = a.show.clamp(0.0, 1.0);
      c.drawOval(Rect.fromCenter(center: Offset(x, foot), width: (lying ? h * 1.05 : ww) * 0.74, height: ww * 0.16), Paint()..color = Color.fromRGBO(0, 0, 0, 0.32 * fade));
      final shade = (w.night ? 0.22 : 0.0) + 0.24 * (1 - a.lit);
      final paint = Paint()
        ..filterQuality = FilterQuality.none
        ..isAntiAlias = false
        ..color = Color.fromRGBO(255, 255, 255, fade)
        ..colorFilter = ColorFilter.mode((w.night ? const Color(0xFF10183A) : const Color(0xFF181020)).withValues(alpha: shade), BlendMode.srcATop);
      if (lying) {
        // лежит на боку, еле дышит
        c.save();
        c.translate(x.roundToDouble(), (foot - ww * 0.36 + breath * 0.4).roundToDouble());
        c.rotate(-math.pi / 2);
        w.sheets.draw(c, sprite, Rect.fromCenter(center: Offset.zero, width: ww, height: h), frame: 0, paint: paint);
        c.restore();
        continue;
      }
      if (sprite.startsWith('boss:')) {
        w.sheets.draw(c, sprite, Rect.fromLTWH((x - ww / 2).roundToDouble(), (foot - h).roundToDouble(), ww, h), frame: (st._t * 6).floor(), paint: paint);
        continue;
      }
      final dir = sprite.startsWith('mob:') || sprite == 'baby' ? 0 : (talk ? 0 : (a.x < (w.narrow ? 0.24 : 0.5) - 0.02 ? 8 : (a.x > (w.narrow ? 0.24 : 0.5) + 0.02 ? 4 : 0)));
      w.sheets.draw(c, sprite, Rect.fromLTWH((x - ww / 2).roundToDouble(), (foot - h - hop + breath).roundToDouble(), ww, h), frame: dir, paint: paint);
    }
  }

  @override
  bool shouldRepaint(_ActorsPainter old) => true;
}
