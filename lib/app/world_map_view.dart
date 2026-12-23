import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../content/world_map.dart';
import '../core/items.dart' show formatMoney;
import '../game/atlas.dart';
import '../services/game_controller.dart';
import 'theme.dart';

/// Карта мира: рисунок, туман на неизвестных землях, путь героев, города и поездки.
class WorldMapView extends StatefulWidget {
  const WorldMapView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<WorldMapView> createState() => _WorldMapViewState();
}

class _WorldMapViewState extends State<WorldMapView> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();
  Offset? _center;
  double _zoom = 2.1, _zoom0 = 2.1;
  String? _sel;
  final _MapLayer _layer = _MapLayer();

  GameController get ctrl => widget.ctrl;

  @override
  void dispose() {
    _pulse.dispose();
    _layer.dispose();
    super.dispose();
  }

  static IconData _icon(PlaceKind k) => switch (k) {
        PlaceKind.village => Icons.cottage,
        PlaceKind.town => Icons.location_city,
        PlaceKind.capital => Icons.castle,
        PlaceKind.port => Icons.anchor,
        PlaceKind.fort => Icons.fort,
        PlaceKind.camp => Icons.holiday_village,
        PlaceKind.ruin => Icons.account_balance,
        PlaceKind.forest => Icons.forest,
        PlaceKind.cave => Icons.terrain,
        PlaceKind.tower => Icons.cell_tower,
        PlaceKind.sky => Icons.cloud,
        PlaceKind.road => Icons.signpost,
      };

  static bool _big(PlaceKind k) => switch (k) {
        PlaceKind.town || PlaceKind.capital || PlaceKind.port || PlaceKind.fort || PlaceKind.village || PlaceKind.camp || PlaceKind.sky => true,
        _ => false,
      };

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    final dpr = MediaQuery.devicePixelRatioOf(context);
    final here = placeOfMap(s.mapId, s);
    final goalMap = ctrl.goalView?.mapId;
    final goal = goalMap == null ? null : placeOfMap(goalMap, s);
    final shown = shownPlaces(s, goal: goalMap);
    final spots = ctrl.travelSpots;
    final sel = placeById(_sel ?? '') ?? here ?? shown.firstOrNull;
    _center ??= Offset(here?.x ?? 250, here?.y ?? 170);

    return LayoutBuilder(builder: (context, box) {
      final size = Size(box.maxWidth, box.maxHeight);
      final minZoom = math.max(size.width / worldMapW, size.height / worldMapH);
      _zoom = _zoom.clamp(minZoom, 4.2);
      final half = Offset(size.width / 2 / _zoom, size.height / 2 / _zoom);
      final c = Offset(
        _center!.dx.clamp(half.dx, math.max(half.dx, worldMapW - half.dx)),
        _center!.dy.clamp(half.dy, math.max(half.dy, worldMapH - half.dy)),
      );
      _center = c;
      Offset at(double x, double y) => Offset((x - c.dx) * _zoom + size.width / 2, (y - c.dy) * _zoom + size.height / 2);
      final origin = at(0, 0);

      Widget marker(MapPlace p) {
        final o = at(p.x, p.y);
        final isHere = p == here, isGoal = p == goal, isSel = p == sel, big = _big(p.kind), known = placeVisited(p, s);
        final r = big ? 11.0 : 8.0;
        final label = big || isSel || isGoal || _zoom > 2.7;
        return Positioned(
          left: o.dx - 60,
          top: o.dy - r - (isHere ? 22 : 0),
          width: 120,
          child: IgnorePointer(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (isHere)
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, child) => Transform.translate(offset: Offset(0, -2 * math.sin(_pulse.value * math.pi * 2).abs()), child: child),
                  child: SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(s.hero.sprite), size: 22),
                ),
              Container(
                width: r * 2,
                height: r * 2,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isGoal ? const Color(0xFF7A2E1E) : (known ? const Color(0xE6202A48) : const Color(0xE63A3A44)),
                  border: Border.all(color: isSel ? Colors.white : (isGoal ? const Color(0xFFFFD070) : Pal.gold), width: isSel ? 2 : 1.2),
                ),
                child: Icon(isGoal && !isHere ? Icons.priority_high : _icon(p.kind),
                    size: big ? 13 : 9.5, color: isGoal ? const Color(0xFFFFE08A) : Colors.white),
              ),
              if (label)
                Text(p.name,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    style: TextStyle(
                      fontSize: big ? 11.5 : 10.5,
                      height: 1.05,
                      fontWeight: FontWeight.bold, fontFamily: pixelFont,
                      color: isGoal ? const Color(0xFFFFE08A) : Colors.white,
                      shadows: const [Shadow(blurRadius: 3), Shadow(blurRadius: 3), Shadow(offset: Offset(0, 1))],
                    )),
            ]),
          ),
        );
      }

      // выбранное и текущее место — поверх остальных
      final order = [...shown]..sort((a, b) {
          int w(MapPlace p) => p == sel ? 3 : p == here ? 2 : p == goal ? 2 : (_big(p.kind) ? 1 : 0);
          return w(a) - w(b);
        });

      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: (_) => _zoom0 = _zoom,
              onScaleUpdate: (d) => setState(() {
                _zoom = (_zoom0 * d.scale).clamp(minZoom, 4.2);
                _center = _center! - d.focalPointDelta / _zoom;
              }),
              onTapUp: (d) {
                MapPlace? best;
                var bd = 30.0;
                for (final p in shown) {
                  final dist = (at(p.x, p.y) - d.localPosition).distance;
                  if (dist < bd) (best, bd) = (p, dist);
                }
                if (best != null) {
                  ctrl.sound.sfx('menu', volume: 0.5);
                  setState(() => _sel = best!.id);
                }
              },
              child: Stack(clipBehavior: Clip.hardEdge, children: [
                Positioned(
                  left: origin.dx,
                  top: origin.dy,
                  width: worldMapW * _zoom,
                  height: worldMapH * _zoom,
                  child: Image.asset('assets/images/worldmap.png', fit: BoxFit.fill, filterQuality: FilterQuality.none),
                ),
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _pulse,
                    builder: (_, _) => CustomPaint(
                      painter: _RoutePainter(
                        zoom: _zoom,
                        origin: origin,
                        reveal: [for (final p in mapPlaces) if (placeVisited(p, s)) Offset(p.x, p.y)],
                        goal: goal == null ? null : Offset(goal.x, goal.y),
                        here: here == null ? null : Offset(here.x, here.y),
                        legs: [
                          for (final (a, b, how) in mapRoute)
                            if (placeById(a) case final pa? when placeVisited(pa, s))
                              if (placeById(b) case final pb? when placeVisited(pb, s)) (Offset(pa.x, pa.y), Offset(pb.x, pb.y), how),
                        ],
                        t: _pulse.value,
                        layer: _layer,
                        dpr: dpr,
                      ),
                    ),
                  ),
                ),
                for (final (name, x, y, need) in mapRegions)
                  if (s.flag('visited_$need') || s.mapId == need)
                    Positioned(
                      left: at(x, y).dx - 110,
                      top: at(x, y).dy - 9,
                      width: 220,
                      child: IgnorePointer(
                        child: Text(name.toUpperCase(),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                                fontSize: 12, letterSpacing: 2.4, color: Color(0xCCF8EBC8), fontWeight: FontWeight.bold, fontFamily: pixelFont, shadows: [Shadow(blurRadius: 4)])),
                      ),
                    ),
                for (final p in order) marker(p),
              ]),
            ),
          ),
          Positioned(
            right: 6,
            top: 6,
            child: Column(children: [
              _round(Icons.add, () => _zoom = (_zoom * 1.3).clamp(minZoom, 4.2)),
              _round(Icons.remove, () => _zoom = (_zoom / 1.3).clamp(minZoom, 4.2)),
              if (here != null) _round(Icons.my_location, () {
                _center = Offset(here.x, here.y);
                _sel = here.id;
              }),
              if (goal != null && goal != here) _round(Icons.flag, () {
                _center = Offset(goal.x, goal.y);
                _sel = goal.id;
              }),
            ]),
          ),
          if (sel != null) Positioned(left: 6, right: 52, bottom: 6, child: _card(sel, sel == here, sel == goal, spots)),
        ]),
      );
    });
  }

  Widget _round(IconData icon, VoidCallback act) => Padding(
        padding: const EdgeInsets.only(bottom: 5),
        child: Material(
          color: const Color(0xD0141A2C),
          shape: const CircleBorder(side: BorderSide(color: Pal.gold, width: 1)),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: () => setState(act),
            child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 20, color: Pal.gold)),
          ),
        ),
      );

  Widget _card(MapPlace p, bool here, bool goal, List<({String id, String name, String map, String point})> spots) {
    final spot = spots.where((t) => p.maps.contains(t.map)).firstOrNull;
    final block = spot == null ? null : ctrl.travelBlocker(spot.map);
    final goalText = goal ? ctrl.goalView?.text : null;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 7, 8, 7),
      decoration: panelBox(color: const Color(0xEC141A2C), radius: 6),
      child: Row(children: [
        Icon(_icon(p.kind), color: Pal.gold, size: 24),
        const SizedBox(width: 9),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(here ? '${p.name} — ты здесь' : p.name, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 14)),
            Text(goalText != null ? 'Цель: $goalText' : p.note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, height: 1.15, color: goalText != null ? const Color(0xFFFFE08A) : Pal.dim)),
          ]),
        ),
        const SizedBox(width: 8),
        if (!here && spot != null && block == null)
          GoldButton('Ехать · ${formatMoney(GameController.travelCost)}', dense: true, icon: Icons.directions, onTap: () => ctrl.travel(spot.map, spot.point))
        else if (!here)
          SizedBox(
            width: 120,
            child: Text(block ?? 'повозки сюда не ходят', textAlign: TextAlign.right, style: const TextStyle(color: Pal.dim, fontSize: 11.5)),
          ),
      ]),
    );
  }
}

/// Кусочек карты мира вокруг места — картинка для энциклопедии.
class MapThumb extends StatelessWidget {
  const MapThumb({super.key, required this.place, this.width = 76, this.height = 48, this.zoom = 1.5});
  final String place;
  final double width, height, zoom;

  @override
  Widget build(BuildContext context) {
    final p = placeById(place);
    if (p == null) return SizedBox(width: width, height: height);
    final x = (p.x * zoom - width / 2).clamp(0.0, worldMapW * zoom - width), y = (p.y * zoom - height / 2).clamp(0.0, worldMapH * zoom - height);
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(4), border: Border.all(color: Pal.goldDim)),
      child: Stack(clipBehavior: Clip.hardEdge, children: [
        Positioned(
          left: -x,
          top: -y,
          width: worldMapW * zoom,
          height: worldMapH * zoom,
          child: Image.asset('assets/images/worldmap.png', fit: BoxFit.fill, filterQuality: FilterQuality.none),
        ),
        Positioned(
          left: p.x * zoom - x - 6,
          top: p.y * zoom - y - 6,
          child: Container(
            width: 11,
            height: 11,
            decoration: BoxDecoration(shape: BoxShape.circle, color: const Color(0xFFD84030), border: Border.all(color: Colors.white, width: 1.5)),
          ),
        ),
      ]),
    );
  }
}

/// Туман над неизвестным, пройденный путь и кольца вокруг героя и цели.
class _RoutePainter extends CustomPainter {
  _RoutePainter({required this.zoom, required this.origin, required this.reveal, required this.legs, required this.goal, required this.here, required this.t, required this.layer, required this.dpr});

  final double zoom, t, dpr;
  final _MapLayer layer;
  final Offset origin;
  final List<Offset> reveal;
  final List<(Offset, Offset, String)> legs;
  final Offset? goal, here;

  Offset _p(Offset m) => origin + m * zoom;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.clipRect(area);
    layer.paint(canvas, size, dpr, '$zoom|$origin|${reveal.length}|$goal|${legs.length}', (c) => _still(c, area));
    void ring(Offset? m, Color color) {
      if (m == null) return;
      canvas.drawCircle(
          _p(m),
          12 + 14 * t,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = color.withValues(alpha: (1 - t) * 0.8));
    }

    ring(here, Colors.white);
    if (goal != here) ring(goal, const Color(0xFFFFD070));
  }

  /// Неподвижное: туман и пройденный путь.
  void _still(Canvas canvas, Rect area) {
    canvas.saveLayer(area, Paint());
    canvas.drawRect(area, Paint()..color = const Color(0xD20E1424));
    for (final m in [...reveal, ?goal]) {
      final c = _p(m), r = 92.0 * zoom;
      canvas.drawCircle(
        c,
        r,
        Paint()
          ..blendMode = BlendMode.dstOut
          ..shader = ui.Gradient.radial(c, r, const [Color(0xFF000000), Color(0xF0000000), Color(0x00000000)], const [0, 0.5, 1]),
      );
    }
    canvas.restore();

    for (final (a, b, how) in legs) {
      final p = _p(a), q = _p(b);
      final d = q - p;
      final len = d.distance;
      if (len < 2) continue;
      final n = Offset(-d.dy, d.dx) / len;
      final bend = switch (how) { 'magic' => 0.22, 'sea' => 0.14, _ => 0.07 } * len;
      final mid = Offset.lerp(p, q, 0.5)! + n * (d.dx >= 0 ? -bend : bend);
      final path = Path()
        ..moveTo(p.dx, p.dy)
        ..quadraticBezierTo(mid.dx, mid.dy, q.dx, q.dy);
      final color = switch (how) { 'magic' => const Color(0xFFC79BFF), 'sea' => const Color(0xFFBFE6FF), _ => const Color(0xFFFFE9B0) };
      final (dash, gap) = switch (how) { 'magic' => (2.0, 6.0), 'sea' => (9.0, 6.0), _ => (5.0, 4.0) };
      final dashes = Path();
      for (final m in path.computeMetrics()) {
        for (var x = 0.0; x < m.length; x += dash + gap) {
          dashes.addPath(m.extractPath(x, math.min(m.length, x + dash)), Offset.zero);
        }
      }
      for (final (w, col) in [(4.0, const Color(0x90000000)), (2.2, color)]) {
        canvas.drawPath(
            dashes,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = w
              ..strokeCap = StrokeCap.round
              ..color = col);
      }
    }
  }

  @override
  bool shouldRepaint(_RoutePainter old) => true;
}

/// Слой, который рисуется один раз и потом показывается готовой картинкой.
class _MapLayer {
  ui.Image? _img;
  String _key = '';

  void paint(Canvas c, Size size, double dpr, String key, void Function(Canvas) draw) {
    final w = (size.width * dpr).ceil(), h = (size.height * dpr).ceil();
    if (w < 1 || h < 1) return;
    final k = '$key|$w|$h';
    if (k != _key || _img == null) {
      final rec = ui.PictureRecorder();
      final cc = Canvas(rec)..scale(dpr);
      draw(cc);
      final pic = rec.endRecording();
      final old = _img;
      _img = pic.toImageSync(w, h);
      pic.dispose();
      old?.dispose();
      _key = k;
    }
    c.drawImageRect(_img!, Rect.fromLTWH(0, 0, w.toDouble(), h.toDouble()), Rect.fromLTWH(0, 0, w / dpr, h / dpr), Paint());
  }

  void dispose() {
    _img?.dispose();
    _img = null;
  }
}
