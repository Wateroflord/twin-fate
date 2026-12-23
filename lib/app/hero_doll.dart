/// Кукла персонажа: герой в полный рост на фоне места, где он сейчас, оружие в руке и три слота снаряжения.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/character.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'theme.dart';

const gearSlots = [(ItemKind.weapon, 'Оружие'), (ItemKind.armor, 'Броня'), (ItemKind.accessory, 'Аксессуар')];

/// Короткие прибавки вещи: «атака +12, мана +4».
String gearStats(ItemDef d) => [
      if (effAtk(d) > 0) 'атака +${effAtk(d)}',
      if (effDef(d) > 0) 'защита +${effDef(d)}',
      if (effMres(d) > 0) 'от магии +${effMres(d)}',
      if (effMagic(d) > 0) 'сила магии +${effMagic(d)}',
      if (d.mp > 0) 'мана +${d.mp}',
      if (d.hp > 0) 'здоровье +${d.hp}',
    ].join(', ');

class HeroDoll extends StatefulWidget {
  const HeroDoll({super.key, required this.ctrl, required this.sheets, required this.sheet, required this.onChanged, this.onHair, this.height = 150});
  final GameController ctrl;
  final SpriteSheets sheets;
  final CharacterSheet sheet;
  final VoidCallback onChanged;

  /// Сменить цвет волос (только у героя).
  final VoidCallback? onHair;
  final double height;

  @override
  State<HeroDoll> createState() => _HeroDollState();
}

class _HeroDollState extends State<HeroDoll> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((now) => setState(() => _t = now.inMicroseconds / 1e6));
  final Scenery _scenery = Scenery();
  double _t = 0, _joy = -9;

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void didUpdateWidget(HeroDoll old) {
    super.didUpdateWidget(old);
    if (old.sheet.id != widget.sheet.id) _joy = -9;
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scenery.dispose();
    super.dispose();
  }

  Future<void> _pick(ItemKind slot, String title) async {
    final was = widget.sheet.wornIn(slot);
    await showGearPicker(context, widget.ctrl, widget.sheets, widget.sheet, slot, title);
    if (!mounted) return;
    if (widget.sheet.wornIn(slot) != was) _joy = _t;
    widget.onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.sheet;
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        height: widget.height,
        child: Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              onTap: () => _joy = _t,
              child: CustomPaint(painter: _DollPainter(this)),
            ),
          ),
          if (widget.onHair != null)
            Positioned(
              left: 5,
              bottom: 5,
              child: GestureDetector(
                key: const ValueKey('hair'),
                onTap: widget.onHair,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(6, 4, 8, 4),
                  decoration: BoxDecoration(color: const Color(0xB0101628), borderRadius: BorderRadius.circular(4), border: Border.all(color: Pal.goldDim)),
                  child: const Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.content_cut, size: 13, color: Pal.gold),
                    SizedBox(width: 4),
                    Text('волосы', style: TextStyle(fontSize: 11.5, height: 1.1)),
                  ]),
                ),
              ),
            ),
          Positioned(
            right: 8,
            top: 0,
            bottom: 0,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (final (slot, title) in gearSlots)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2.5),
                    child: _SlotButton(
                      sheets: widget.sheets,
                      item: itemById[c.wornIn(slot)],
                      hint: title,
                      better: _betterIn(widget.ctrl, c, slot),
                      onTap: () => _pick(slot, title),
                    ),
                  ),
              ],
            ),
          ),
        ]),
      ),
    );
  }
}

/// В сумке лежит вещь лучше надетой в этот слот.
bool _betterIn(GameController ctrl, CharacterSheet c, ItemKind slot) => ctrl.state.items.entries.any((e) {
      final d = itemById[e.key];
      return e.value > 0 && d != null && d.kind == slot && c.betterThanWorn(d);
    });

class _SlotButton extends StatelessWidget {
  const _SlotButton({required this.sheets, required this.item, required this.hint, required this.better, required this.onTap});
  final SpriteSheets sheets;
  final ItemDef? item;
  final String hint;
  final bool better;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final it = item;
    return Semantics(
      button: true,
      label: '$hint: ${it?.name ?? 'пусто'}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Stack(clipBehavior: Clip.none, children: [
          if (it != null)
            ItemIcon(sheets: sheets, item: it, size: 43)
          else
            Container(
              width: 43,
              height: 43,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: const Color(0xCC10141F),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: const Color(0xFF3A4058), width: 1.5),
              ),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(hint == 'Аксессуар' ? 'Аксесс.' : hint, maxLines: 1, style: const TextStyle(fontSize: 9.5, color: Pal.dim, height: 1)),
              ),
            ),
          if (better)
            Positioned(
              right: -3,
              top: -3,
              child: Container(
                width: 13,
                height: 13,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: Pal.good, shape: BoxShape.circle),
                child: const Icon(Icons.arrow_upward, size: 10, color: Color(0xFF10141F)),
              ),
            ),
        ]),
      ),
    );
  }
}

class _DollPainter extends CustomPainter {
  _DollPainter(this.st);
  final _HeroDollState st;

  @override
  void paint(Canvas c, Size z) {
    final w = st.widget, ctrl = w.ctrl, sheet = w.sheet, t = st._t;
    final kind = GameController.backdropOf(ctrl.state.mapId, ctrl.mapDef);
    st._scenery.paint(c, z, kind, hour: ctrl.state.clock / 60, season: ctrl.sceneSeason, horizon: 0.5, t: t);
    // к правому краю — темнее, чтобы слоты читались
    c.drawRect(
        Offset.zero & z,
        Paint()
          ..shader = const LinearGradient(colors: [Color(0x00000000), Color(0x00000000), Color(0xAA0A0E1A)], stops: [0, 0.55, 1])
              .createShader(Offset.zero & z));

    final nat = w.sheets.naturalSize(sheet.sprite);
    final k = math.max(1.0, (z.height * 0.68 / nat.height).floorToDouble());
    final joy = (t - st._joy).clamp(0.0, 9.0);
    final hop = joy < 0.7 ? (math.sin(joy / 0.35 * math.pi)).abs() * k * 2.4 : 0.0;
    final foot = z.height * 0.93, x = z.width * 0.36;
    final ww = nat.width * k, hh = nat.height * k;

    // круг под ногами и боевая аура
    c.drawOval(Rect.fromCenter(center: Offset(x, foot), width: ww * 0.8, height: k * 2.6), Paint()..color = const Color(0x55000000));
    if (sheet.aura > 0) {
      final r = ww * (0.62 + 0.03 * math.sin(t * 2.4));
      final at = Offset(x, foot - hh * 0.45);
      c.drawCircle(at, r, Paint()..shader = RadialGradient(colors: [Color.fromRGBO(255, 214, 120, 0.12 + 0.6 * sheet.aura.clamp(0.0, 0.4)), const Color(0x00FFD678)]).createShader(Rect.fromCircle(center: at, radius: r)));
      for (var i = 0; i < 7; i++) {
        final p = (t * 0.55 + i / 7) % 1;
        final px = x + math.sin(i * 2.4) * ww * 0.5;
        c.drawRect(Rect.fromLTWH((px / k).roundToDouble() * k, ((foot - p * hh * 1.05) / k).roundToDouble() * k, k * 0.5, k),
            Paint()..color = Color.fromRGBO(255, 224, 150, 0.75 * math.sin(p * math.pi)));
      }
    }

    // время от времени герой оглядывается; после обновки — подпрыгивает лицом к нам
    final phase = t % 11;
    final dir = joy < 2.5 ? 0 : (phase > 6 && phase < 7.2 ? 4 : (phase > 8.6 && phase < 9.8 ? 8 : 0));
    final breath = (math.sin(t * 2) * 0.35 * k).roundToDouble() / 2;
    final top = foot - hh - hop + breath;
    final body = Rect.fromLTWH((x - ww / 2).roundToDouble(), top.roundToDouble(), ww, hh);
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    final side = dir == 4 ? -1.0 : 1.0;
    if (dir == 8 || dir == 4) {
      w.sheets.draw(c, sheet.sprite, body, frame: dir, paint: paint);
      _weapon(c, body, k, side, joy);
    } else {
      w.sheets.draw(c, sheet.sprite, body, frame: 0, paint: paint);
      _weapon(c, body, k, 1, joy);
    }
  }

  /// Оружие в руке; после обновки герой поднимает его над головой.
  void _weapon(Canvas c, Rect r, double k, double side, double joy) {
    final id = st.widget.sheet.weapon;
    if (id == null || id.endsWith('fists') || id.endsWith('gloves')) return;
    final atlas = st.widget.sheets;
    final src = atlas.iconSrc('i_$id');
    if (src == null) return;
    final d = itemById[id];
    final staff = (d?.magic ?? 0) > (d?.atk ?? 0);
    final size = 24 * k * (staff ? 0.66 : 0.6);
    final up = joy < 1.4 ? math.sin((joy / 1.4).clamp(0.0, 1.0) * math.pi) : 0.0;
    c.save();
    c.translate(r.center.dx + side * 4.6 * k, r.bottom - 3.4 * k - up * 3.4 * k);
    c.scale(side, 1);
    c.rotate((staff ? -0.42 : -0.1) + math.sin(st._t * 2) * 0.03 - 0.5 * up);
    c.drawImageRect(atlas.icons, src, Rect.fromLTWH(-size * 4 / 24, -size * 20 / 24, size, size), Paint()..filterQuality = FilterQuality.none);
    c.restore();
    if (up > 0.2) {
      final tip = Offset(r.center.dx + side * 9 * k, r.top + 0.5 * k);
      final p = Paint()..color = Color.fromRGBO(255, 250, 210, up);
      c.drawRect(Rect.fromCenter(center: tip, width: k * 3 * up, height: k * 0.6), p);
      c.drawRect(Rect.fromCenter(center: tip, width: k * 0.6, height: k * 3 * up), p);
    }
  }

  @override
  bool shouldRepaint(_DollPainter old) => true;
}

/// Выбор вещи для слота: всё подходящее из сумки, лучшее сверху, с разницей к надетому.
Future<void> showGearPicker(
    BuildContext context, GameController ctrl, SpriteSheets sheets, CharacterSheet c, ItemKind slot, String title) async {
  await showDialog<void>(
    context: context,
    builder: (dlg) {
      final worn = itemById[c.wornIn(slot)];
      final bag = [
        for (final e in ctrl.state.items.entries)
          if (e.value > 0 && itemById[e.key]?.kind == slot) itemById[e.key]!,
      ]..sort((a, b) => c.fit(b).compareTo(c.fit(a)));
      Widget row(ItemDef d, {required bool on}) {
        final diff = on ? '' : compareGear(d, weapon: c.weapon, armor: c.armor, accessory: c.accessory);
        final trait = traitOf(d.id);
        final sets = [for (final g in gearSets) if (g.pieces.contains(d.id)) 'сет «${g.name}»'];
        final extra = [gearStats(d), if (trait != null) traitTitles[trait]!, ...sets].where((x) => x.isNotEmpty).join(' · ');
        return Container(
          margin: const EdgeInsets.only(bottom: 5),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: panelBox(color: on ? const Color(0xFF243058) : Pal.panel2, radius: 6),
          child: Row(children: [
            ItemIcon(sheets: sheets, item: d, size: 38),
            const SizedBox(width: 8),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(itemTitle(d.id), style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, fontFamily: pixelFont, color: Color(d.rarity.color))),
                if (extra.isNotEmpty) Text(extra, style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
                if (diff.isNotEmpty) Text(diff, style: TextStyle(fontSize: 12, color: c.betterThanWorn(d) ? Pal.good : const Color(0xFFB0A090))),
              ]),
            ),
            const SizedBox(width: 6),
            GoldButton(on ? 'Снять' : 'Надеть', dense: true, onTap: () {
              if (on) {
                ctrl.unequip(c.id, slot);
              } else {
                ctrl.equip(c.id, d.id);
                ctrl.sound.sfx('armor_on', volume: 0.6);
              }
              Navigator.pop(dlg);
            }),
          ]),
        );
      }

      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        child: Container(
          width: 500,
          constraints: BoxConstraints(maxHeight: MediaQuery.of(dlg).size.height - 28),
          padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
          decoration: panelBox(),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [
              Expanded(
                child: Text('$title — ${c.name}',
                    style: const TextStyle(color: Pal.gold, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
              ),
              IconButton(onPressed: () => Navigator.pop(dlg), icon: const Icon(Icons.close, color: Pal.gold)),
            ]),
            Flexible(
              child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
                if (worn != null) row(worn, on: true),
                for (final d in bag) row(d, on: false),
                if (bag.isEmpty)
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: Text(worn == null ? 'В сумке ничего подходящего. Загляни в лавку или в кузницу.' : 'Другого в сумке нет.',
                        style: const TextStyle(color: Pal.dim, fontSize: 13)),
                  ),
              ]),
            ),
          ]),
        ),
      );
    },
  );
}
