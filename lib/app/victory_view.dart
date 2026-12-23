/// Экран итогов боя: полоски опыта, новые уровни, добыча иконками, медали за босса.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/battle.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'theme.dart';

class VictoryView extends StatefulWidget {
  const VictoryView({super.key, required this.ctrl, required this.sheets, required this.report, required this.onDone});
  final GameController ctrl;
  final SpriteSheets sheets;
  final BattleReport report;
  final VoidCallback onDone;

  @override
  State<VictoryView> createState() => _VictoryViewState();
}

class _VictoryViewState extends State<VictoryView> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 1900))..forward();

  BattleReport get r => widget.report;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  /// Первый тап докручивает анимацию, второй — закрывает экран.
  void _tap() {
    if (_c.value < 0.98) {
      _c.value = 1;
    } else {
      widget.onDone();
    }
  }

  double _seg(double a, double b) => Curves.easeOutCubic.transform(((_c.value - a) / (b - a)).clamp(0.0, 1.0));

  @override
  Widget build(BuildContext context) {
    final won = r.outcome == BattleOutcome.won;
    final (title, color) = switch (r.outcome) {
      BattleOutcome.won => (r.boss ? 'БОСС ПОВЕРЖЕН' : 'ПОБЕДА', Pal.gold),
      BattleOutcome.fled => ('ПОБЕГ', const Color(0xFFB8BCC8)),
      _ => (r.nonLethal ? 'ПОРАЖЕНИЕ' : 'ТЕМНОТА…', const Color(0xFFE07060)),
    };
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _tap,
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) {
          final show = _seg(0, 0.16);
          return ColoredBox(
            color: Color.fromRGBO(8, 10, 20, 0.66 * show),
            child: SafeArea(
              child: Center(
                child: Opacity(
                  opacity: show,
                  child: Transform.translate(
                    offset: Offset(0, 24 * (1 - show)),
                    child: Container(
                      constraints: const BoxConstraints(maxWidth: 720),
                      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                      decoration: panelBox(color: const Color(0xF2121828)),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        _header(title, color, won),
                        const SizedBox(height: 8),
                        Flexible(
                          child: SingleChildScrollView(
                            child: won
                                ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                    Expanded(flex: 10, child: _party()),
                                    const SizedBox(width: 16),
                                    Expanded(flex: 9, child: _gains()),
                                  ])
                                : _notes(),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(children: [
                          Expanded(
                            child: Text(won ? '' : (r.outcome == BattleOutcome.lost && !r.nonLethal ? 'Ничего. Подготовься получше и возвращайся.' : ''),
                                style: const TextStyle(fontSize: 12, color: Pal.dim)),
                          ),
                          GoldButton('Продолжить', dense: true, icon: Icons.arrow_forward, onTap: _tap),
                        ]),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _header(String title, Color color, bool won) => SizedBox(
        height: 34,
        child: Stack(alignment: Alignment.center, children: [
          Positioned.fill(child: CustomPaint(painter: _RaysPainter(won ? _c.value : 0, color))),
          Transform.scale(
            scale: 1.35 - 0.35 * _seg(0.02, 0.22),
            child: Text(title,
                style: TextStyle(
                    fontSize: 24, letterSpacing: 5, fontWeight: FontWeight.bold, fontFamily: pixelFont, color: color, shadows: const [Shadow(blurRadius: 8), Shadow(offset: Offset(0, 2))])),
          ),
        ]),
      );

  Widget _party() {
    final k = _seg(0.2, 0.8);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('Опыт +${(r.xp * k).round()}${r.xpNote.isEmpty ? '' : ' · ${r.xpNote}'}',
          style: const TextStyle(color: Pal.xp, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
      const SizedBox(height: 5),
      for (final m in r.rows) _row(m, k),
    ]);
  }

  Widget _row(ReportRow m, double k) {
    // полоска проходит через все полученные уровни
    final from = m.levelBefore + m.xpBefore, to = m.levelAfter + m.xpAfter;
    final now = from + (to - from) * k;
    final lv = math.min(now.floor(), m.levelAfter), part = (now - lv).clamp(0.0, 1.0);
    final up = lv > m.levelBefore;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(children: [
        Container(
          decoration: BoxDecoration(border: Border.all(color: up ? Pal.gold : const Color(0xFF3A4060), width: 1.5), borderRadius: BorderRadius.circular(4)),
          child: SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(m.sprite), size: 34, dim: !m.alive),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Flexible(child: Text(m.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, fontFamily: pixelFont))),
              Text('  ур. $lv', style: TextStyle(fontSize: 12, color: up ? Pal.gold : Pal.dim)),
              if (up) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(color: const Color(0xFF6A4E18), borderRadius: BorderRadius.circular(3)),
                  child: const Text('УРОВЕНЬ!', style: TextStyle(fontSize: 9.5, color: Color(0xFFFFE8A0), fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                ),
              ],
            ]),
            const SizedBox(height: 3),
            SizedBox(
              height: 7,
              child: CustomPaint(size: const Size(double.infinity, 7), painter: _XpPainter(up ? 0 : m.xpBefore, part, up)),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _gains() {
    var i = 0;
    Widget pop(Widget child) {
      final k = _seg(0.34 + 0.07 * math.min(i, 6), 0.5 + 0.07 * math.min(i, 6));
      i++;
      return Opacity(opacity: k, child: Transform.scale(scale: 0.6 + 0.4 * k, child: child));
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (r.money > 0 || r.loot.isNotEmpty) ...[
        const Text('Добыча', style: TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
        const SizedBox(height: 5),
        Wrap(spacing: 8, runSpacing: 6, children: [
          if (r.money > 0) pop(_loot(const SizedBox(width: 30, height: 30, child: Icon(Icons.paid, color: Pal.gold, size: 26)), '+${formatMoney(r.money)}', Pal.gold)),
          for (final e in r.loot.entries)
            if (itemById[e.key] case final d?)
              pop(_loot(ItemIcon(sheets: widget.sheets, item: d, size: 30), '${d.name}${e.value > 1 ? ' ×${e.value}' : ''}', Color(d.rarity.color))),
        ]),
        const SizedBox(height: 7),
      ],
      if (r.medals.isNotEmpty) ...[
        pop(Row(children: [
          for (var m = 0; m < 3; m++)
            Expanded(
              child: Column(children: [
                Icon(Icons.military_tech, size: 26, color: r.medals[m] ? Pal.gold : const Color(0xFF3A4058)),
                Text(m == 1 ? 'быстро ${r.rounds}/${r.par}' : GameController.medalNames[m],
                    style: TextStyle(fontSize: 10.5, color: r.medals[m] ? Pal.text : Pal.dim)),
              ]),
            ),
        ])),
        const SizedBox(height: 6),
      ],
      _notes(),
    ]);
  }

  Widget _loot(Widget icon, String text, Color color) => Container(
        padding: const EdgeInsets.fromLTRB(3, 3, 9, 3),
        decoration: BoxDecoration(color: const Color(0xFF1C2338), borderRadius: BorderRadius.circular(5)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          icon,
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 170),
            child: Text(text, style: TextStyle(fontSize: 12, color: color, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
          ),
        ]),
      );

  Widget _notes() {
    final k = _seg(0.6, 0.85);
    return Opacity(
      opacity: k,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final n in r.notes)
          Padding(
            padding: const EdgeInsets.only(bottom: 3),
            child: Text(n.runes.isNotEmpty && n.runes.first > 0x2190 ? n : '• $n', style: const TextStyle(fontSize: 12, height: 1.2)),
          ),
      ]),
    );
  }
}

/// Лучи за словом «Победа».
class _RaysPainter extends CustomPainter {
  _RaysPainter(this.t, this.color);
  final double t;
  final Color color;

  @override
  void paint(Canvas c, Size z) {
    if (t <= 0) return;
    final o = z.center(Offset.zero);
    final k = Curves.easeOut.transform((t * 3).clamp(0.0, 1.0));
    c.save();
    c.clipRect(Rect.fromLTRB(0, -4, z.width, z.height + 2));
    for (var i = 0; i < 18; i++) {
      final a = i * math.pi / 9 + t * 0.35;
      final len = 260 * k;
      c.drawPath(
          Path()
            ..moveTo(o.dx, o.dy)
            ..lineTo(o.dx + math.cos(a - 0.05) * len, o.dy + math.sin(a - 0.05) * len)
            ..lineTo(o.dx + math.cos(a + 0.05) * len, o.dy + math.sin(a + 0.05) * len)
            ..close(),
          Paint()..color = color.withValues(alpha: 0.13));
    }
    c.restore();
  }

  @override
  bool shouldRepaint(_RaysPainter old) => old.t != t;
}

class _XpPainter extends CustomPainter {
  _XpPainter(this.base, this.now, this.up);
  final double base, now;
  final bool up;

  @override
  void paint(Canvas c, Size z) {
    RRect bar(double w) => RRect.fromRectAndRadius(Rect.fromLTWH(0, 0, z.width * w, z.height), const Radius.circular(3));
    c.drawRRect(bar(1), Paint()..color = const Color(0xFF0A0D18));
    c.drawRRect(bar(now), Paint()..color = up ? const Color(0xFFFFD648) : const Color(0xFFE8F0A0));
    if (base > 0) c.drawRRect(bar(math.min(base, now)), Paint()..color = Pal.xp);
  }

  @override
  bool shouldRepaint(_XpPainter old) => old.now != now || old.base != base;
}
