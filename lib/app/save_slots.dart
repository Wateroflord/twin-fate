/// Окно сейвов: загрузить, сохранить, перенести.
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/game_controller.dart';
import '../services/save_service.dart';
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
  const SaveSlotsPanel({super.key, required this.ctrl, required this.saving, this.onLoaded});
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

  @override
  Widget build(BuildContext context) {
    final slots = _slots;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (slots == null) const Center(child: CircularProgressIndicator()),
        if (slots != null)
          for (final s in slots)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Material(
                color: Pal.panel2,
                borderRadius: BorderRadius.circular(6),
                child: InkWell(
                  borderRadius: BorderRadius.circular(6),
                  onTap: () => _tap(s),
                  onLongPress: s.empty ? null : () => _delete(s),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                        border: Border.all(color: Pal.goldDim.withValues(alpha: 0.6)),
                        borderRadius: BorderRadius.circular(6)),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 86,
                          child: Text(slotTitle(s.slot), style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                        ),
                        Expanded(
                          child: s.empty
                              ? const Text('— пусто —', style: TextStyle(color: Pal.dim))
                              : s.broken
                                  ? const Text('повреждён', style: TextStyle(color: Pal.danger))
                                  : Text(
                                      '${s.summary!.name}, ${s.summary!.age} · ур. ${s.summary!.level} · ${s.summary!.place}\n'
                                      'в игре ${formatPlayTime(s.summary!.playSeconds)} · ${formatDate(s.summary!.savedAt)}',
                                      style: const TextStyle(fontSize: 13, height: 1.3),
                                    ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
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
          child: Text('Удержи слот, чтобы удалить. Сейвы не стираются при обновлении игры.',
              style: TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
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
