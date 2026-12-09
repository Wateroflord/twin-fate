/// Мини-карта в углу экрана: местность, герой, люди с «!» и выходы.
library;

import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../core/world.dart';
import '../services/game_controller.dart';
import 'theme.dart';

class MiniMap extends StatefulWidget {
  const MiniMap({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  State<MiniMap> createState() => _MiniMapState();
}

class _MiniMapState extends State<MiniMap> {
  Timer? _timer;
  static final Map<String, ui.Picture> _cache = {};

  @override
  void initState() {
    super.initState();
    // Герой двигается в Flame — обновляем точку несколько раз в секунду.
    _timer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  static Color _tileColor(String ch) {
    switch (ch) {
      case '~':
        return const Color(0xFF2F6FB0);
      case 'B':
        return const Color(0xFF9A7040);
      case ':':
      case '=':
      case '_':
      case ';':
      case 'g':
      case 'D':
      case 'E':
        return const Color(0xFFC8A870);
      case 'T':
      case 'Y':
      case 'L':
      case 'G':
        return const Color(0xFF2E5A2E);
      case 'X':
      case 'S':
      case '#':
      case 'V':
        return const Color(0xFF5A4A44);
      case 'o':
      case '%':
      case '+':
      case 'v':
        return const Color(0xFF7A7A7A);
      case 'w':
        return const Color(0xFFD8C060);
      case '-':
      case 'm':
      case 'K':
        return const Color(0xFF8A6A48);
      case ' ':
        return const Color(0x00000000);
      default:
        return const Color(0xFF5E9A48);
    }
  }

  ui.Picture _picture(MapData d, bool desert) {
    final key = '${d.id}:$desert';
    final cached = _cache[key];
    if (cached != null) return cached;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final p = Paint();
    for (var y = 0; y < d.h; y++) {
      final row = d.rows[y];
      for (var x = 0; x < d.w && x < row.length; x++) {
        var col = _tileColor(row[x]);
        // пустыня и пустоши — песок вместо травы
        if (desert && col.toARGB32() == 0xFF5E9A48) col = const Color(0xFFB89A60);
        p.color = col;
        c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), p);
      }
    }
    final pic = rec.endRecording();
    _cache[key] = pic;
    return pic;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    if (!ctrl.inGame) return const SizedBox.shrink();
    final d = ctrl.mapData;
    const maxW = 110.0, maxH = 80.0;
    final cell = (maxW / d.w < maxH / d.h ? maxW / d.w : maxH / d.h).clamp(1.0, 4.0);
    final size = Size(d.w * cell, d.h * cell);
    final desert = const {'desert', 'wasteland', 'ruins', 'rikarisu', 'wind_port'}.contains(d.id);
    final marks = <Offset>[];
    for (final n in ctrl.mapDef.npcs) {
      if (!d.hasPoint(n.point)) continue;
      if (n.when != null && !n.when!(ctrl.state)) continue;
      if (!ctrl.npcMarked(n)) continue;
      final pt = d.point(n.point);
      marks.add(Offset(pt[0] + 0.5, pt[1] + 0.5));
    }
    final exits = <Offset>[];
    for (final w in ctrl.mapDef.warps) {
      if (w.toMap.isEmpty) continue;
      if (w.when != null && !w.when!(ctrl.state)) continue;
      if (d.hasPoint(w.at)) {
        final pt = d.point(w.at);
        exits.add(Offset(pt[0] + 0.5, pt[1] + 0.5));
      } else if (d.rects.containsKey(w.at)) {
        final r = d.rects[w.at]!;
        exits.add(Offset(r[0] + r[2] / 2, r[1] + r[3] / 2));
      }
    }
    final s = ctrl.state;
    return GestureDetector(
      onTap: () => ctrl.openMenu('map'),
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: panelBox(color: const Color(0xCC141A2E), radius: 4, border: const Color(0x66D8B25A)),
        child: CustomPaint(
          size: size,
          painter: _MiniPainter(
            pic: _picture(d, desert),
            cell: cell,
            hero: Offset(s.x / tileSize, (s.y - 4) / tileSize),
            marks: marks,
            exits: exits,
          ),
        ),
      ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter({required this.pic, required this.cell, required this.hero, required this.marks, required this.exits});
  final ui.Picture pic;
  final double cell;
  final Offset hero;
  final List<Offset> marks;
  final List<Offset> exits;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(cell);
    canvas.drawPicture(pic);
    canvas.restore();
    final exitPaint = Paint()..color = const Color(0xFF7FD0FF);
    for (final e in exits) {
      canvas.drawRect(Rect.fromCenter(center: e * cell, width: 3, height: 3), exitPaint);
    }
    final markPaint = Paint()..color = const Color(0xFFFFD040);
    for (final m in marks) {
      canvas.drawCircle(m * cell, 2.5, markPaint);
    }
    final h = hero * cell;
    canvas.drawCircle(h, 3.2, Paint()..color = Colors.white);
    canvas.drawCircle(h, 2.2, Paint()..color = const Color(0xFFE03030));
  }

  @override
  bool shouldRepaint(_MiniPainter old) => true;
}
