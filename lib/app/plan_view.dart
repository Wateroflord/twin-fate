/// План места: город нарисован целиком, рядом — список, где что. Нажал «Идти» — герой пошёл.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../content/world.dart';
import '../core/world.dart';
import '../services/game_controller.dart';
import 'theme.dart';

/// Место на плане: человек, дверь или дорога.
class PlanSpot {
  const PlanSpot(this.name, this.at, this.group, {this.icon, this.glyph = Icons.place, this.face, this.npc, this.warp, this.goal = false, this.note = ''});
  final String name;

  /// Где на карте, в пикселях.
  final Offset at;

  /// 0 — важное сейчас, 1 — лавки и дела, 2 — дороги, 3 — дома.
  final int group;
  final String? icon;
  final IconData glyph;
  final String? face;
  final String? npc;
  final String? warp;

  /// Цель задания, к которой ведёт стрелка.
  final bool goal;
  final String note;
}

const planGroups = ['Важно сейчас', 'Лавки и дела', 'Дороги', 'Дома'];

/// Чем занят человек — по его имени в данных карты.
const _trades = [
  ('smith', 'icon:hammer', 'кузница'),
  ('alchemist', 'icon:i_potion', 'зелья'),
  ('herbalist', 'icon:i_herb', 'травы и зелья'),
  ('weapons', 'icon:i_iron_sword', 'оружие'),
  ('magic', 'icon:i_mage_staff', 'посохи и книги'),
  ('market', 'icon:bag', 'лавка'),
  ('trader', 'icon:bag', 'лавка'),
  ('arena', 'icon:i_champion_belt', 'арена'),
  ('fair', 'icon:i_golden_fish', 'ярмарка'),
  ('winter_master', 'icon:i_snow_scarf', 'зимние забавы'),
  ('realtor', 'icon:key', 'дома на продажу'),
  ('chronicler', 'icon:book', 'легенды'),
];

const _doors = [
  ('guild', 'icon:scroll', 'задания'),
  ('inn', 'icon:i_hot_soup', 'еда и ночлег'),
  ('tavern', 'icon:i_hot_soup', 'еда и ночлег'),
  ('store', 'icon:bag', 'лавка'),
  ('customs', 'icon:letter', ''),
  ('library', 'icon:book', 'книги'),
  ('dorm', 'icon:moon', ''),
  ('uni_hall', 'icon:i_uni_crest', 'уроки'),
  ('palace', 'icon:i_ariel_seal', ''),
  ('manor', 'icon:i_manor_pass', ''),
  ('office', 'icon:i_orsted_letter', ''),
];

const _own = {'greyrat_house', 'family_home', 'house_roa', 'house_millis'};

/// Все места на карте, где сейчас герой.
List<PlanSpot> planSpots(GameController c) {
  final d = c.mapData;
  final def = c.mapDef;
  final out = <PlanSpot>[];
  Offset? place(String name) {
    if (d.points[name] case final p?) return Offset(p[0] * 16 + 8.0, p[1] * 16 + 8.0);
    if (d.rects[name] case final r?) return Offset((r[0] + r[2] / 2) * 16, (r[1] + r[3] / 2) * 16);
    return null;
  }

  if (c.goalView case GoalView(:final at?, :final text, :final where)) {
    out.add(PlanSpot(text, at, 0, glyph: Icons.star, goal: true, note: where.isEmpty ? 'цель' : 'цель: $where'));
  }
  for (final n in def.npcs) {
    if (!c.npcVisible(n)) continue;
    final at = place(n.point);
    if (at == null) continue;
    final trade = _trades.where((t) => n.id.contains(t.$1)).firstOrNull;
    if (c.npcMarked(n)) {
      out.add(PlanSpot(n.name, at, 0, face: n.sprite, npc: n.id, note: trade?.$3 ?? 'хочет поговорить'));
    } else if (trade != null) {
      out.add(PlanSpot(n.name, at, 1, icon: trade.$2, npc: n.id, note: trade.$3));
    }
  }
  for (final w in def.warps) {
    if (w.toMap.isEmpty || w.toMap.startsWith('@')) continue;
    final to = mapDefs[w.toMap];
    final at = place(w.at);
    if (to == null || at == null) continue;
    if (!to.indoor) {
      out.add(PlanSpot(to.name, at, 2, glyph: Icons.signpost, warp: w.at));
    } else if (_own.contains(w.toMap)) {
      out.add(PlanSpot(to.name, at, 1, glyph: Icons.home, warp: w.at, note: 'твой дом'));
    } else if (_doors.where((t) => w.toMap.contains(t.$1)).firstOrNull case final k?) {
      out.add(PlanSpot(to.name, at, 1, icon: k.$2, warp: w.at, note: k.$3));
    } else {
      out.add(PlanSpot(to.name, at, 3, glyph: Icons.cottage, warp: w.at));
    }
  }
  out.sort((a, b) => a.group.compareTo(b.group));
  return out;
}

class PlanView extends StatefulWidget {
  const PlanView({super.key, required this.ctrl, required this.sheets, required this.toggle});
  final GameController ctrl;
  final SpriteSheets sheets;

  /// Переключатель «Здесь / Мир» — рисуется над списком.
  final Widget toggle;

  @override
  State<PlanView> createState() => _PlanViewState();
}

class _PlanViewState extends State<PlanView> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..repeat();
  late final List<PlanSpot> _spots = planSpots(ctrl);
  late final ui.Image _pic = _paint();
  PlanSpot? _sel;

  /// Просто место на земле, куда ткнули пальцем.
  Offset? _pin;

  GameController get ctrl => widget.ctrl;

  @override
  void dispose() {
    _pulse.dispose();
    _pic.dispose();
    super.dispose();
  }

  /// Весь город одной картинкой — тем же атласом, что и в игре.
  ui.Image _paint() {
    final d = ctrl.mapData;
    final a = widget.sheets;
    final season = ctrl.sceneSeason;
    final ground = a.groundFor(season), objects = a.objectsFor(season);
    final rec = ui.PictureRecorder();
    final c = Canvas(rec);
    final src = <Rect>[], at = <RSTransform>[];
    void put(int x, int y, int tile) {
      src.add(a.groundSrc(tile));
      at.add(RSTransform(1, 0, x * 16.0, y * 16.0));
    }

    for (var y = 0; y < d.h && y < d.ground.length; y++) {
      for (var x = 0; x < d.w && x < d.ground[y].length; x++) {
        put(x, y, d.ground[y][x]);
      }
    }
    for (final o in d.overlay) {
      put(o[0], o[1], o[2]);
    }
    c.drawAtlas(ground, at, src, null, null, null, a.px);
    final things = [...d.objects]..sort((p, q) => p.y.compareTo(q.y));
    src.clear();
    at.clear();
    for (final o in things) {
      final r = a.objectSrc(o.name);
      if (r == null) continue;
      src.add(r);
      at.add(RSTransform(1, 0, o.x - r.width / 2, o.y - r.height));
    }
    if (src.isNotEmpty) c.drawAtlas(objects, at, src, null, null, null, a.px);
    final pic = rec.endRecording();
    final img = pic.toImageSync(d.w * 16, d.h * 16);
    pic.dispose();
    return img;
  }

  void _go() {
    final s = _sel, p = _pin;
    if (s == null && p == null) return;
    if (s != null && s.goal) {
      ctrl.autoGoal.value = true;
    } else {
      ctrl.walkWish = WalkWish(npc: s?.npc, warp: s?.warp, spot: p);
    }
    ctrl.closeMenu();
  }

  void _pick(PlanSpot s) => setState(() {
        ctrl.sound.sfx('move', volume: 0.3);
        _sel = s;
        _pin = null;
      });

  Widget _icon(PlanSpot s, double size) => s.face != null
      ? SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(s.face!), size: size)
      : s.icon != null
          ? SpriteView(sheets: widget.sheets, sprite: s.icon!, size: size)
          : Icon(s.glyph, size: size * 0.8, color: s.goal ? const Color(0xFFFFD24A) : s.group == 2 ? const Color(0xFF9AD8FF) : Pal.goldDim);

  Widget _row(PlanSpot s) {
    final on = _sel == s;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _pick(s),
      child: Container(
        margin: const EdgeInsets.only(bottom: 3),
        padding: const EdgeInsets.fromLTRB(5, 4, 5, 4),
        constraints: const BoxConstraints(minHeight: 34),
        decoration: BoxDecoration(
          color: on ? const Color(0xFF2E3A64) : const Color(0x33202A48),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? Pal.gold : const Color(0x22D8B25A)),
        ),
        child: Row(children: [
          SizedBox(width: 24, height: 24, child: Center(child: _icon(s, 22))),
          const SizedBox(width: 6),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(s.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, height: 1.1)),
              if (s.note.isNotEmpty) Text(s.note, style: const TextStyle(fontSize: 10.5, height: 1.15, color: Pal.dim)),
            ]),
          ),
          if (on)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _go,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                decoration: panelBox(color: const Color(0xFF4A3A14), radius: 5, border: Pal.gold),
                child: const Text('Идти', style: TextStyle(fontSize: 12, color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
              ),
            ),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final d = ctrl.mapData;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: LayoutBuilder(builder: (context, box) {
          final k = math.min(box.maxWidth / (d.w * 16), box.maxHeight / (d.h * 16));
          final size = Size(d.w * 16 * k, d.h * 16 * k);
          return Center(
            child: GestureDetector(
              onTapUp: (e) {
                final p = e.localPosition / k;
                PlanSpot? best;
                var bd = 20 / k;
                for (final s in _spots) {
                  final q = (s.at - p).distance;
                  if (q < bd) (best, bd) = (s, q);
                }
                if (best != null) return _pick(best);
                setState(() {
                  ctrl.sound.sfx('move', volume: 0.3);
                  _sel = null;
                  _pin = p;
                });
              },
              child: Container(
                width: size.width,
                height: size.height,
                foregroundDecoration: BoxDecoration(border: Border.all(color: Pal.goldDim, width: 1.5)),
                child: Stack(clipBehavior: Clip.none, children: [
                  Positioned.fill(child: RepaintBoundary(child: RawImage(image: _pic, fit: BoxFit.fill, filterQuality: FilterQuality.medium))),
                  for (final s in _spots.reversed) _mark(s, k, size),
                  if (_pin != null) _pinFlag(_pin! * k, size),
                  _hero(k),
                ]),
              ),
            ),
          );
        }),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 216,
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          widget.toggle,
          const SizedBox(height: 4),
          Text(ctrl.mapDef.name, maxLines: 1, overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
          const SizedBox(height: 4),
          Expanded(
            child: ListView(padding: EdgeInsets.zero, children: [
              for (var g = 0; g < planGroups.length; g++)
                if (_spots.any((s) => s.group == g)) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 3, bottom: 3),
                    child: Text(planGroups[g], style: const TextStyle(fontSize: 11, color: Pal.goldDim, fontFamily: pixelFont)),
                  ),
                  for (final s in _spots)
                    if (s.group == g) _row(s),
                ],
            ]),
          ),
        ]),
      ),
    ]);
  }

  Widget _mark(PlanSpot s, double k, Size size) {
    final on = _sel == s;
    final r = on ? 13.0 : s.group == 3 ? 5.0 : 10.0;
    final o = s.at * k;
    // у самого края значок не вылезает за рамку
    final x = o.dx.clamp(r, math.max(r, size.width - r)).toDouble(), y = o.dy.clamp(r, math.max(r, size.height - r)).toDouble();
    return Positioned(
      left: x - r,
      top: y - r,
      child: IgnorePointer(
        child: Container(
          width: r * 2,
          height: r * 2,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: s.group == 0 ? const Color(0xF07A2E1E) : const Color(0xE6202A48),
            border: Border.all(color: on ? Colors.white : s.group == 0 ? const Color(0xFFFFD070) : Pal.gold, width: on ? 2 : 1.2),
          ),
          child: s.group == 3 && !on
              ? null
              : Center(
                  child: s.group == 0
                      ? Icon(s.goal ? Icons.star : Icons.priority_high, size: r * 1.3, color: const Color(0xFFFFE08A))
                      : _icon(s, r * 1.55),
                ),
        ),
      ),
    );
  }

  Widget _pinFlag(Offset at, Size size) => Positioned(
        left: (at.dx - 30).clamp(0, math.max(0, size.width - 60)).toDouble(),
        top: (at.dy - 34).clamp(0, math.max(0, size.height - 40)).toDouble(),
        width: 60,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _go,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: panelBox(color: const Color(0xFF4A3A14), radius: 5, border: Pal.gold),
              child: const Text('Идти', style: TextStyle(fontSize: 12, height: 1.1, color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
            ),
            const Icon(Icons.arrow_drop_down, size: 16, color: Pal.gold),
          ]),
        ),
      );

  Widget _hero(double k) {
    final o = Offset(ctrl.state.x, ctrl.state.y - 8) * k;
    return Positioned(
      left: o.dx - 12,
      top: o.dy - 12,
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _pulse,
          builder: (_, child) => Transform.translate(offset: Offset(0, -2 * math.sin(_pulse.value * math.pi * 2).abs()), child: child),
          child: Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xE6202A48),
              border: Border.all(color: Colors.white, width: 1.6),
            ),
            child: ClipOval(child: SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(ctrl.state.hero.sprite), size: 22)),
          ),
        ),
      ),
    );
  }
}
