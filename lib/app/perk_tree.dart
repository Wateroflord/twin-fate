/// Древо талантов: четыре ветки слева направо, взятые ступени светятся, доступные — мерцают.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/character.dart';
import '../core/perks.dart';
import '../core/progression.dart';
import 'theme.dart';

const Map<String, String> _icons = {
  'mana_well': 'mana_water', 'focus': 'sp_vision', 'thrift': 'hourglass', 'silent_mind': 'sp_mist', 'mana_flow': 'sp_water2',
  'elemental_mastery': 'sp_explosion', 'arcane_shield': 'sp_shield', 'archmage': 'i_archmage_staff',
  'grip': 'iron_sword', 'stance': 'guard', 'riposte': 'sp_counter', 'executioner': 'sp_death', 'battle_aura': 'sp_attack_up',
  'breaker': 'hammer', 'second_wind': 'heart', 'sword_saint': 'sp_cut',
  'tough': 'armor', 'herbalist': 'herb', 'haggler': 'coin', 'scholar': 'book', 'lucky': 'sp_luck', 'scavenger': 'bag',
  'field_medic': 'act_potion', 'treasure_sense': 'gem_yellow',
  'frontliner': 'helmet', 'backline': 'sp_camo', 'link': 'sp_upgrade', 'opportunist': 'act_punch', 'commander': 'cup',
};

const Map<PerkBranch, Color> _colors = {
  PerkBranch.mage: Color(0xFF6AA8F0),
  PerkBranch.sword: Color(0xFFF08A5A),
  PerkBranch.adventurer: Color(0xFF8AD07A),
  PerkBranch.tactician: Color(0xFFC79BFF),
};

class PerkTree extends StatefulWidget {
  const PerkTree({super.key, required this.sheets, required this.sheet, required this.onTake});
  final SpriteSheets sheets;
  final CharacterSheet sheet;
  final void Function(PerkDef) onTake;

  @override
  State<PerkTree> createState() => _PerkTreeState();
}

class _PerkTreeState extends State<PerkTree> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 1500))..repeat(reverse: true);
  String? _sel, _burst;

  @override
  void didUpdateWidget(PerkTree old) {
    super.didUpdateWidget(old);
    if (old.sheet.id != widget.sheet.id) {
      _sel = null;
      _burst = null;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  /// Показать: выбранный, иначе первый, который можно взять, иначе последний взятый.
  PerkDef get _shown {
    final c = widget.sheet;
    if (_sel != null) return perkById[_sel]!;
    for (final p in perks) {
      if (perkBlocker(c, p) == null) return p;
    }
    return perks.lastWhere((p) => c.hasPerk(p.id), orElse: () => perks.first);
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.sheet, shown = _shown;
    final blocker = perkBlocker(c, shown), taken = c.hasPerk(shown.id);
    final col = _colors[shown.branch]!;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LayoutBuilder(builder: (context, box) {
        const head = 100.0, node = 40.0, row = 52.0;
        final step = (box.maxWidth - head - node - 6) / 7;
        Offset at(PerkDef p) => Offset(head + node / 2 + (p.tier - 1) * step, p.branch.index * row + row / 2);
        return SizedBox(
          height: row * PerkBranch.values.length,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(child: CustomPaint(painter: _LinksPainter(c, at))),
            for (final b in PerkBranch.values)
              Positioned(
                left: 0,
                top: b.index * row,
                width: head - 6,
                height: row,
                child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(b.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: _colors[b], fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 11.5)),
                  Text('${perks.where((p) => p.branch == b && c.hasPerk(p.id)).length} из ${perks.where((p) => p.branch == b).length}',
                      style: const TextStyle(color: Pal.dim, fontSize: 11)),
                ]),
              ),
            for (final p in perks)
              Positioned(
                left: at(p).dx - node / 2 - 4,
                top: at(p).dy - node / 2 - 4,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _sel = p.id),
                  child: Padding(padding: const EdgeInsets.all(4), child: _node(p, node, p.id == shown.id)),
                ),
              ),
          ]),
        );
      }),
      const SizedBox(height: 6),
      Container(
        constraints: const BoxConstraints(minHeight: 66),
        padding: const EdgeInsets.fromLTRB(12, 7, 10, 8),
        decoration: panelBox(color: Pal.panel2),
        child: Row(children: [
          IconView(sheets: widget.sheets, icon: _icons[shown.id] ?? 'gem_yellow', size: 48),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(shown.name, style: TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15, color: taken ? col : Pal.text)),
              Text(shown.desc, style: const TextStyle(fontSize: 13, height: 1.2)),
              Text(taken ? 'Взят' : '${shown.branch.title}, ступень ${shown.tier}${shown.minLevel > 1 ? ' · с ${shown.minLevel} уровня' : ''}',
                  style: TextStyle(fontSize: 11.5, color: taken ? Pal.good : Pal.dim)),
            ]),
          ),
          const SizedBox(width: 8),
          if (!taken && blocker == null)
            GoldButton('Взять', icon: Icons.star, dense: true, onTap: () {
              widget.onTake(shown);
              setState(() {
                _burst = shown.id;
                _sel = null;
              });
            })
          else if (!taken)
            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 150), child: Text(blocker!, textAlign: TextAlign.right, style: const TextStyle(fontSize: 12, color: Pal.dim))),
        ]),
      ),
    ]);
  }

  Widget _node(PerkDef p, double size, bool selected) {
    final c = widget.sheet, col = _colors[p.branch]!;
    final taken = c.hasPerk(p.id), can = !taken && perkBlocker(c, p) == null;
    final body = AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) => Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: taken ? Color.lerp(const Color(0xFF10141F), col, 0.34) : const Color(0xFF10141F),
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
              color: selected ? Colors.white : (taken ? col : (can ? Color.lerp(Pal.goldDim, const Color(0xFFFFE08A), _pulse.value)! : const Color(0xFF343A52))),
              width: selected || taken || can ? 2 : 1.5),
        ),
        child: child,
      ),
      child: IconView(sheets: widget.sheets, icon: _icons[p.id] ?? 'gem_yellow', size: 28, dim: !taken && !can),
    );
    if (_burst != p.id) return body;
    return TweenAnimationBuilder<double>(
      key: ValueKey('burst_${p.id}'),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 650),
      builder: (context, v, child) => CustomPaint(foregroundPainter: _BurstPainter(v, col), child: Transform.scale(scale: 1 + 0.25 * math.sin(v * math.pi), child: child)),
      child: body,
    );
  }
}

class _LinksPainter extends CustomPainter {
  _LinksPainter(this.c, this.at);
  final CharacterSheet c;
  final Offset Function(PerkDef) at;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in perks) {
      if (p.tier == 1) continue;
      final from = perks.firstWhere((q) => q.branch == p.branch && q.tier == p.tier - 1);
      final on = c.hasPerk(p.id), next = c.hasPerk(from.id);
      final a = at(from), b = at(p);
      canvas.drawRect(Rect.fromLTRB(a.dx, a.dy - 3, b.dx, a.dy + 3), Paint()..color = const Color(0xFF070910));
      canvas.drawRect(Rect.fromLTRB(a.dx, a.dy - 1.5, b.dx, a.dy + 1.5),
          Paint()..color = on ? _colors[p.branch]! : (next ? Pal.goldDim : const Color(0xFF2A3048)));
    }
  }

  @override
  bool shouldRepaint(_LinksPainter old) => true;
}

/// Искры, когда талант взят.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.v, this.color);
  final double v;
  final Color color;

  @override
  void paint(Canvas c, Size z) {
    if (v >= 1) return;
    final mid = z.center(Offset.zero);
    for (var i = 0; i < 12; i++) {
      final a = i * math.pi / 6 + 0.2, r = 16 + 30 * Curves.easeOut.transform(v);
      final s = 6 * (1 - v);
      c.drawRect(Rect.fromCenter(center: mid + Offset(math.cos(a) * r, math.sin(a) * r), width: s, height: s),
          Paint()..color = Color.lerp(const Color(0xFFFFF4C0), color, v)!.withValues(alpha: 1 - v));
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.v != v;
}
