/// Строй отряда: передний ряд ближе к врагу, задний — под защитой. Нажми на героя, чтобы переставить.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/items.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'text_cache.dart';
import 'theme.dart';

class FormationView extends StatefulWidget {
  const FormationView({super.key, required this.ctrl, required this.sheets, required this.onChanged, this.height = 132});
  final GameController ctrl;
  final SpriteSheets sheets;
  final VoidCallback onChanged;
  final double height;

  @override
  State<FormationView> createState() => _FormationViewState();
}

class _FormationViewState extends State<FormationView> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker(_tick);
  final Scenery _scenery = Scenery();
  final Map<String, double> _x = {}, _hop = {};
  double _last = 0;

  GameController get ctrl => widget.ctrl;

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

  double _want(String id) => ctrl.isBack(id) ? 0.80 : 0.54;

  void _tick(Duration d) {
    final now = d.inMicroseconds / 1e6, dt = (now - _last).clamp(0.0, 0.05);
    _last = now;
    for (final id in ctrl.state.party) {
      final x = _x.putIfAbsent(id, () => _want(id));
      _x[id] = x + (_want(id) - x) * (1 - math.exp(-dt * 7));
    }
    _t.value = now;
  }

  /// Где стоит i-й боец (ноги).
  Offset _foot(int i, int n, Size z) {
    final id = ctrl.state.party[i];
    final y = n == 1 ? 0.84 : 0.55 + 0.32 * i / (n - 1);
    // соседи в одном ряду стоят «ёлочкой», чтобы не закрывать друг друга
    var run = 0;
    for (var j = i - 1; j >= 0 && ctrl.isBack(ctrl.state.party[j]) == ctrl.isBack(id); j--) {
      run++;
    }
    return Offset((_x[id] ?? _want(id)) * z.width + (run.isOdd ? 26 : -30), y * z.height);
  }

  void _tap(Offset at, Size z) {
    final n = ctrl.state.party.length;
    String? best;
    var far = 44.0;
    for (var i = 0; i < n; i++) {
      final d = (_foot(i, n, z).translate(0, -22) - at).distance;
      if (d < far) {
        far = d;
        best = ctrl.state.party[i];
      }
    }
    if (best == null) return;
    ctrl.setRow(best, !ctrl.isBack(best));
    ctrl.sound.sfx('jump', volume: 0.5);
    _hop[best] = _last;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final z = Size(box.maxWidth, widget.height);
        return ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: GestureDetector(
            onTapDown: (d) => _tap(d.localPosition, z),
            child: CustomPaint(size: z, painter: _FormationPainter(this)),
          ),
        );
      });
}

class _FormationPainter extends CustomPainter {
  _FormationPainter(this.st) : super(repaint: st._t);
  final _FormationViewState st;

  void _label(Canvas c, String text, Offset at, {double size = 11, Color color = const Color(0xFFF4ECD8), bool pill = true}) {
    final tp = TextCache.get('form|$text|$size|${color.toARGB32()}', () => TextPainter(
          text: TextSpan(text: text, style: TextStyle(fontSize: size, color: color, fontFamily: pixelFont, fontWeight: FontWeight.bold, height: 1.1)),
          textDirection: TextDirection.ltr,
        )..layout());
    final o = at.translate(-tp.width / 2, 0);
    if (pill) c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTWH(o.dx - 5, o.dy - 2, tp.width + 10, tp.height + 4), const Radius.circular(3)), Paint()..color = const Color(0xB0101628));
    tp.paint(c, o);
  }

  @override
  void paint(Canvas c, Size z) {
    final ctrl = st.ctrl, a = st.widget.sheets, t = st._t.value;
    st._scenery.paint(c, z, GameController.backdropOf(ctrl.state.mapId, ctrl.mapDef), hour: ctrl.state.clock / 60, season: ctrl.sceneSeason, horizon: 0.42, t: t);
    // полосы рядов на земле
    for (final (x, w, col) in [(0.54, 0.21, const Color(0x38FF9A60)), (0.80, 0.22, const Color(0x3870B0FF))]) {
      c.drawRRect(RRect.fromRectAndRadius(Rect.fromLTRB(z.width * (x - w / 2), z.height * 0.50, z.width * (x + w / 2), z.height * 0.985), const Radius.circular(6)), Paint()..color = col);
    }
    _label(c, 'передний ряд', Offset(z.width * 0.54, 5));
    _label(c, 'задний ряд', Offset(z.width * 0.80, 5));
    // враг — тёмными силуэтами слева
    final dark = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false
      ..colorFilter = const ColorFilter.mode(Color(0xD0181420), BlendMode.srcATop);
    for (final (x, y) in const [(0.10, 0.74), (0.21, 0.96), (0.29, 0.70)]) {
      final f = Offset(z.width * x, z.height * y);
      c.drawOval(Rect.fromCenter(center: f, width: 40, height: 9), Paint()..color = const Color(0x55000000));
      a.draw(c, 'mob:wolf', Rect.fromLTWH(f.dx - 32, f.dy - 58, 64, 64), frame: 8 + (t * 3 + x * 9).floor() % 4, paint: dark);
    }
    final party = ctrl.state.party, n = party.length;
    for (var i = 0; i < n; i++) {
      final id = party[i], s = ctrl.state.characters[id];
      if (s == null) continue;
      final f = st._foot(i, n, z);
      final j = t - (st._hop[id] ?? -9);
      final hop = j < 0.4 ? math.sin(j / 0.4 * math.pi) * 14 : 0.0;
      const k = 3.0;
      c.drawOval(Rect.fromCenter(center: f, width: k * 12, height: k * 3), Paint()..color = const Color(0x55000000));
      final r = Rect.fromLTWH((f.dx - 8 * k).roundToDouble(), (f.dy - 16 * k - hop + math.sin(t * 2 + i) * 0.7).roundToDouble(), 16 * k, 16 * k);
      a.draw(c, s.sprite, r, frame: 4);
      final w = s.weapon, src = w == null || w.endsWith('fists') || w.endsWith('gloves') ? null : a.iconSrc('i_$w');
      if (src != null) {
        final d = itemById[w];
        final staff = (d?.magic ?? 0) > (d?.atk ?? 0);
        final size = 24 * k * (staff ? 0.66 : 0.6);
        c.save();
        c.translate(r.center.dx - 3.8 * k, r.top + 12.6 * k);
        c.scale(-1, 1);
        c.rotate(staff ? -0.42 : -0.1);
        c.drawImageRect(a.icons, src, Rect.fromLTWH(-size * 4 / 24, -size * 20 / 24, size, size), Paint()..filterQuality = FilterQuality.none);
        c.restore();
      }
      _label(c, s.name, f.translate(0, 2), size: 10);
    }
  }

  @override
  bool shouldRepaint(_FormationPainter old) => true;
}
