/// Подписи в мире: имя того, с кем заговоришь, и чей это дом или куда ведёт дорога — когда подойдёшь.
part of 'twin_game.dart';

class _DoorSign {
  const _DoorSign(this.at, this.name, this.road);
  final Offset at;
  final String name;

  /// Дорога из города, а не дверь дома.
  final bool road;
}

extension _Labels on TwinGame {
  void _collectSigns() {
    _signs.clear();
    for (final p in _signText.values) {
      p.dispose();
    }
    _signText.clear();
    if (_indoor || ctrl.mapDef.fog) return;
    for (final w in ctrl.mapDef.warps) {
      if (w.toMap.isEmpty || w.toMap.startsWith('@')) continue;
      final to = mapDefs[w.toMap];
      if (to == null) continue;
      final p = _data.points[w.at], r = _data.rects[w.at];
      final at = p != null
          ? Offset(p[0] * tileSize + 8.0, p[1] * tileSize + 8.0)
          : r != null
              ? Offset((r[0] + r[2] / 2) * tileSize, (r[1] + r[3] / 2) * tileSize)
              : null;
      if (at != null) _signs.add(_DoorSign(at, to.name, !to.indoor));
    }
  }

  void _drawLabels(Canvas c, Rect view) {
    if (ctrl.mode != Mode.explore || ctrl.cinematic || _banner > 0 || _talk > 0) return;
    final me = Offset(ctrl.state.x, ctrl.state.y - 5);
    _DoorSign? sign;
    var best = 1.0;
    for (final s in _signs) {
      final d = (s.at - me).distance / (s.road ? 62 : 40);
      if (d < best) (sign, best) = (s, d);
    }
    if (sign != null) {
      final a = ((1 - best) * 4).clamp(0.0, 1.0);
      _label(c, view, sign.name, Offset(sign.at.dx, sign.at.dy - (sign.road ? 4 : 17)), a, sign.road ? const Color(0xFFBFE6FF) : const Color(0xFFFFE6B0));
    }
    final n = _focus;
    if (n != null && _barkAt == null) {
      final up = ctrl.npcMarked(n.def) || n.emote != null ? 31.0 : 20.0;
      _label(c, view, n.def.name, Offset(n.x, n.y - up), 1, const Color(0xFFF4F0E0));
    }
  }

  void _label(Canvas c, Rect view, String text, Offset at, double a, Color color) {
    if (a <= 0.02) return;
    final z = _z;
    final tp = _signText['$text$z'] ??= TextPainter(
      text: TextSpan(text: text, style: TextStyle(fontFamily: 'Twin Pixel', fontSize: 11 / z, height: 1.1, fontWeight: FontWeight.bold, color: color)),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final w = tp.width + 12 / z, h = tp.height + 6 / z;
    // у края экрана не обрезается
    final x = at.dx.clamp(view.left + w / 2 + 2, math.max(view.left + w / 2 + 2, view.right - w / 2 - 2)).toDouble();
    final r = Rect.fromCenter(center: Offset(x, at.dy - h / 2), width: w, height: h);
    c.drawRRect(RRect.fromRectAndRadius(r, Radius.circular(3 / z)), Paint()..color = Color.fromRGBO(14, 18, 32, 0.72 * a));
    if (a >= 0.99) {
      tp.paint(c, Offset(r.left + 6 / z, r.top + 3 / z));
    } else {
      c.saveLayer(r, Paint()..color = Color.fromRGBO(255, 255, 255, a));
      tp.paint(c, Offset(r.left + 6 / z, r.top + 3 / z));
      c.restore();
    }
  }
}
