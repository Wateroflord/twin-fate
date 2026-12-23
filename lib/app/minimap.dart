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
  static final Map<String, ui.Image> _cache = {};
  static ui.Image? _fogImg;
  static String _fogKey = '';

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

  /// Местность: точка на клетку, рисуется один раз.
  ui.Image _picture(MapData d, bool desert, int season) {
    final key = '${d.id}:$desert:$season';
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
        // осень и зима видны и на мини-карте
        final green = col.toARGB32() == 0xFF5E9A48, wood = col.toARGB32() == 0xFF2E5A2E;
        if (season == 3 && green) col = const Color(0xFFDCE6F2);
        if (season == 3 && wood) col = const Color(0xFF8AA4B8);
        if (season == 2 && green) col = const Color(0xFFA8923E);
        if (season == 2 && wood) col = const Color(0xFF9A5A28);
        p.color = col;
        c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), p);
      }
    }
    final pic = rec.endRecording();
    final img = pic.toImageSync(d.w, d.h);
    pic.dispose();
    if (_cache.length > 24) _cache.remove(_cache.keys.first)?.dispose();
    return _cache[key] = img;
  }

  /// Туман лабиринта: точка на 2×2 клетки; пересчитывается, когда открылось новое.
  ui.Image _fog(MapData d, List<int> bits, bool Function(int, int) open) {
    final key = '${d.id}:${Object.hashAll(bits)}';
    if (key == _fogKey && _fogImg != null) return _fogImg!;
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final dark = Paint()..color = const Color(0xFF0A0C14);
    final w = (d.w + 1) ~/ 2, h = (d.h + 1) ~/ 2;
    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        if (!open(x * 2, y * 2)) c.drawRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1), dark);
      }
    }
    final pic = rec.endRecording();
    final old = _fogImg;
    _fogImg = pic.toImageSync(w, h);
    pic.dispose();
    old?.dispose();
    _fogKey = key;
    return _fogImg!;
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    if (!ctrl.inGame) return const SizedBox.shrink();
    final d = ctrl.mapData;
    const maxW = 110.0, maxH = 80.0;
    final cell = (maxW / d.w < maxH / d.h ? maxW / d.w : maxH / d.h).clamp(1.0, 4.0);
    final size = Size(d.w * cell, d.h * cell);
    final desert = const {'desert', 'wasteland', 'ruins', 'rikarisu', 'wind_port', 'rapan', 'begaritt_dunes'}.contains(d.id);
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
    final fog = ctrl.mapDef.fog ? _fog(d, s.fog[d.id] ?? const [], (x, y) => s.explored(d.id, x, y, d.w)) : null;
    if (fog != null) {
      bool seen(Offset o) => s.explored(d.id, o.dx.floor(), o.dy.floor(), d.w);
      marks.removeWhere((m) => !seen(m));
      exits.removeWhere((e) => !seen(e));
    }
    final gv = ctrl.goalView;
    Offset? goal = gv?.at == null ? null : gv!.at! / tileSize.toDouble();
    if (goal != null && fog != null && !s.explored(d.id, goal.dx.floor(), goal.dy.floor(), d.w)) goal = null;
    final pulse = (DateTime.now().millisecondsSinceEpoch % 1000) / 1000;
    _MiniPainter painter(double cell) => _MiniPainter(
          goal: goal,
          pulse: pulse,
          pic: _picture(d, desert, ctrl.sceneSeason),
          cell: cell,
          hero: Offset(s.x / tileSize, (s.y - 4) / tileSize),
          marks: marks,
          exits: exits,
          fog: fog,
        );
    return GestureDetector(
      onTap: () {
        if (!ctrl.mapDef.fog) {
          ctrl.mapHere = ctrl.hasPlan;
          ctrl.openMenu('map');
          return;
        }
        // в лабиринте — крупная карта этажа (что уже исследовано)
        final big = (MediaQuery.of(context).size.height * 0.75 / d.h).clamp(2.0, 9.0);
        showDialog<void>(
          context: context,
          builder: (_) => Dialog(
            backgroundColor: const Color(0xEE0E1220),
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(ctrl.mapDef.name, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                const SizedBox(height: 6),
                CustomPaint(size: Size(d.w * big, d.h * big), painter: painter(big)),
                const SizedBox(height: 4),
                const Text('Карта рисуется по мере исследования. Голубые точки — круги и выходы.',
                    style: TextStyle(color: Pal.dim, fontSize: 12)),
              ]),
            ),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: panelBox(color: const Color(0xCC141A2E), radius: 4, border: const Color(0x66D8B25A)),
        child: CustomPaint(size: size, painter: painter(cell)),
      ),
    );
  }
}

class _MiniPainter extends CustomPainter {
  _MiniPainter(
      {required this.pic, required this.cell, required this.hero, required this.marks, required this.exits, this.fog, this.goal, this.pulse = 0});

  /// Куда ведёт стрелка.
  final Offset? goal;
  final double pulse;
  final ui.Image pic;
  final double cell;
  final Offset hero;
  final List<Offset> marks;
  final List<Offset> exits;

  /// Туман: точка на 2×2 клетки.
  final ui.Image? fog;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.scale(cell);
    final px = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    canvas.drawImage(pic, Offset.zero, px);
    final f = fog;
    if (f != null) {
      canvas.scale(2);
      canvas.drawImage(f, Offset.zero, px);
    }
    canvas.restore();
    final exitPaint = Paint()..color = const Color(0xFF7FD0FF);
    for (final e in exits) {
      canvas.drawRect(Rect.fromCenter(center: e * cell, width: 3, height: 3), exitPaint);
    }
    final markPaint = Paint()..color = const Color(0xFFFFD040);
    for (final m in marks) {
      canvas.drawCircle(m * cell, 2.5, markPaint);
    }
    if (goal != null) {
      final g = goal! * cell;
      canvas.drawCircle(g, 3 + pulse * 5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.2
            ..color = Color.fromRGBO(255, 220, 110, 1 - pulse));
      final d = Path()
        ..moveTo(g.dx, g.dy - 4)
        ..lineTo(g.dx + 3.4, g.dy)
        ..lineTo(g.dx, g.dy + 4)
        ..lineTo(g.dx - 3.4, g.dy)
        ..close();
      canvas.drawPath(d, Paint()..color = const Color(0xFFFF9A3A));
    }
    final h = hero * cell;
    canvas.drawCircle(h, 3.2, Paint()..color = Colors.white);
    canvas.drawCircle(h, 2.2, Paint()..color = const Color(0xFFE03030));
  }

  @override
  bool shouldRepaint(_MiniPainter old) => true;
}
