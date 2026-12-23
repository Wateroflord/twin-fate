/// Окно сейвов: загрузить, сохранить, перенести.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../content/chapters.dart';
import '../core/save_codec.dart';
import '../services/game_controller.dart';
import '../services/save_service.dart';
import 'scenery.dart';
import 'theme.dart';

String formatPlayTime(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  return h > 0 ? '$h ч $m мин' : '$m мин';
}

String formatDate(DateTime d) {
  String two(int v) => v.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)} ${two(d.hour)}:${two(d.minute)}';
}

class SaveSlotsPanel extends StatefulWidget {
  const SaveSlotsPanel({super.key, required this.ctrl, required this.sheets, required this.saving, this.onLoaded});
  final SpriteSheets sheets;
  final GameController ctrl;
  final bool saving;
  final VoidCallback? onLoaded;

  @override
  State<SaveSlotsPanel> createState() => _SaveSlotsPanelState();
}

class _SaveSlotsPanelState extends State<SaveSlotsPanel> {
  List<SlotInfo>? _slots;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    final s = await widget.ctrl.saves.list();
    if (mounted) setState(() => _slots = s);
  }

  Future<void> _tap(SlotInfo s) async {
    if (widget.saving) {
      if (s.slot == 'auto') {
        setState(() => _message = 'Автосейв пишется сам. Выбери слот 1–3.');
        return;
      }
      if (!s.empty) {
        final ok = await showDialog<bool>(
          context: context,
          builder: (c) => AlertDialog(
            backgroundColor: Pal.panel2,
            title: Text('Перезаписать ${slotTitle(s.slot)}?'),
            content: Text('Там сейчас: ${s.summary?.name ?? '?'}, ${s.summary?.age ?? ''}.'),
            actions: [
              TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
              TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Перезаписать')),
            ],
          ),
        );
        if (ok != true) return;
      }
      await widget.ctrl.saveTo(s.slot);
      setState(() => _message = 'Сохранено: ${slotTitle(s.slot)}');
      await _refresh();
    } else {
      if (s.empty) return;
      final err = await widget.ctrl.loadSlot(s.slot);
      if (err != null) {
        setState(() => _message = err);
      } else {
        widget.onLoaded?.call();
      }
    }
  }

  Future<void> _delete(SlotInfo s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pal.panel2,
        title: Text('Удалить ${slotTitle(s.slot)}?'),
        content: const Text('Сейв пропадёт насовсем.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
          TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Удалить')),
        ],
      ),
    );
    if (ok != true) return;
    await widget.ctrl.saves.delete(s.slot);
    await _refresh();
  }

  Future<void> _export() async {
    final text = await widget.ctrl.exportCurrent();
    await Clipboard.setData(ClipboardData(text: text));
    setState(() => _message = 'Сейв скопирован в буфер обмена. Вставь его на другом телефоне: «Перенести сейв».');
  }

  Widget _card(SlotInfo s) {
    final sum = s.summary;
    Widget tag(String t, {Color color = Pal.gold}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(color: const Color(0xC0101628), borderRadius: BorderRadius.circular(3)),
          child: Text(t, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.bold, fontFamily: pixelFont, height: 1.15)),
        );
    return Material(
      color: Pal.panel2,
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _tap(s),
        onLongPress: s.empty ? null : () => _delete(s),
        child: Container(
          foregroundDecoration: BoxDecoration(border: Border.all(color: s.empty ? const Color(0xFF3A4060) : Pal.goldDim, width: 1.5), borderRadius: BorderRadius.circular(4)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            SizedBox(
              height: 84,
              child: Stack(children: [
                Positioned.fill(child: CustomPaint(painter: _SlotPainter(s.slot, sum, widget.sheets))),
                Positioned(left: 5, top: 5, child: tag(slotTitle(s.slot))),
                if (sum != null) Positioned(right: 5, top: 5, child: tag('Глава ${sum.chapter}', color: Pal.text)),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(9, 5, 2, 6),
              child: Row(children: [
                Expanded(
                  child: s.empty
                      ? const Text('— пусто —\n ', style: TextStyle(color: Pal.dim, fontSize: 12.5, height: 1.3))
                      : sum == null || s.broken
                          ? const Text('повреждён\n ', style: TextStyle(color: Pal.danger, fontSize: 12.5, height: 1.3))
                          : Text.rich(
                              TextSpan(children: [
                                TextSpan(text: '${sum.name}, ${sum.age} · ур. ${sum.level}\n', style: const TextStyle(fontWeight: FontWeight.w600)),
                                TextSpan(text: '${sum.place} · ${formatPlayTime(sum.playSeconds)} · ${formatDate(sum.savedAt)}', style: const TextStyle(color: Pal.dim, fontSize: 11.5)),
                              ]),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13, height: 1.3),
                            ),
                ),
                if (!s.empty)
                  InkWell(
                    onTap: () => _delete(s),
                    child: const Padding(padding: EdgeInsets.all(7), child: Icon(Icons.delete_outline, size: 18, color: Pal.dim)),
                  ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final slots = _slots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (slots == null) const Center(child: CircularProgressIndicator()),
        if (slots != null)
          LayoutBuilder(builder: (context, box) {
            final w = ((box.maxWidth - 8) / 2).floorToDouble();
            return Wrap(spacing: 8, runSpacing: 8, children: [for (final s in slots) SizedBox(width: w, child: _card(s))]);
          }),
        const SizedBox(height: 6),
        if (widget.saving && widget.ctrl.inGame)
          Align(
            alignment: Alignment.centerLeft,
            child: GoldButton('Скопировать сейв (для другого телефона)', icon: Icons.copy, dense: true, onTap: _export),
          ),
        if (_message != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_message!, style: const TextStyle(color: Pal.gold)),
          ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Сейвы не стираются при обновлении игры.',
              style: TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
}

/// Картинка сейва: место, где остановились, и весь отряд.
class _SlotPainter extends CustomPainter {
  _SlotPainter(this.slot, this.sum, this.atlas);
  final String slot;
  final SaveSummary? sum;
  final SpriteSheets atlas;
  static final Map<String, Scenery> _cache = {};

  @override
  void paint(Canvas c, Size z) {
    final s = sum;
    if (s == null) {
      c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF12141E));
      return;
    }
    // в старых сейвах места на картинке нет — берём пейзаж главы
    final kind = s.scene.isNotEmpty ? s.scene : (chapterInfo(s.chapter)?.scenery ?? 'field');
    (_cache[slot] ??= Scenery()).paint(c, z, kind, hour: s.hour.toDouble(), season: s.season, horizon: 0.5, animate: false);
    final team = s.party.isEmpty ? const ['hero_0', 'rudeus'] : s.party;
    final k = math.max(2.0, (z.height * 0.58 / 16).floorToDouble());
    for (final (i, sp) in team.indexed) {
      final x = z.width / 2 + (i - (team.length - 1) / 2) * k * 15, foot = z.height * 0.92 - (i.isOdd ? k * 1.2 : 0);
      c.drawOval(Rect.fromCenter(center: Offset(x, foot), width: k * 12, height: k * 3), Paint()..color = const Color(0x55000000));
      atlas.draw(c, sp, Rect.fromLTWH((x - 8 * k).roundToDouble(), (foot - 16 * k).roundToDouble(), 16 * k, 16 * k), frame: 0);
    }
    if (s.hour < 6 || s.hour >= 21) c.drawRect(Offset.zero & z, Paint()..color = const Color(0x44101840));
  }

  @override
  bool shouldRepaint(_SlotPainter old) => old.sum?.savedAt != sum?.savedAt || old.slot != slot;
}

Future<void> showImportDialog(BuildContext context, GameController ctrl) async {
  final textCtrl = TextEditingController();
  var slot = 'slot1';
  String? msg;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        backgroundColor: Pal.panel2,
        title: const Text('Перенести сейв'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Вставь текст сейва (кнопка «Скопировать сейв» в меню на другом телефоне).',
                    style: TextStyle(fontSize: 13)),
                const SizedBox(height: 8),
                TextField(
                  controller: textCtrl,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: 'TWINFATE1:…',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.paste),
                      onPressed: () async {
                        final d = await Clipboard.getData('text/plain');
                        if (d?.text != null) textCtrl.text = d!.text!;
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  children: [
                    for (final s in ['slot1', 'slot2', 'slot3'])
                      ChoiceChip(label: Text(slotTitle(s)), selected: slot == s, onSelected: (_) => set(() => slot = s)),
                  ],
                ),
                if (msg != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(msg!, style: const TextStyle(color: Pal.gold))),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c), child: const Text('Закрыть')),
          TextButton(
            onPressed: () async {
              final err = await ctrl.importToSlot(textCtrl.text, slot);
              set(() => msg = err ?? 'Готово! Сейв лежит в «${slotTitle(slot)}».');
            },
            child: const Text('Вставить в слот'),
          ),
        ],
      ),
    ),
  );
}
