/// Чего не хватает для рецепта: нажми на красное — стрелка поведёт туда, где это берут.
library;

import 'package:flutter/material.dart';

import '../core/items.dart';
import '../content/goals.dart';
import '../content/world.dart';
import '../services/game_controller.dart';
import 'theme.dart';

/// Строчка «Железная руда 1/3, Уголь 0/2»: чего хватает — зелёным, чего нет — красным и нажимается.
class NeedLine extends StatelessWidget {
  const NeedLine({super.key, required this.ctrl, required this.needs, this.note = '', this.lead = '', required this.onSeek});
  final GameController ctrl;
  final Map<String, int> needs;
  final String lead, note;
  final void Function(String item, int need) onSeek;

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    return Wrap(spacing: 8, runSpacing: 1, crossAxisAlignment: WrapCrossAlignment.center, children: [
      if (lead.isNotEmpty) Text(lead, style: const TextStyle(fontSize: 12, color: Pal.dim)),
      for (final e in needs.entries)
        if (s.count(e.key) >= e.value)
          Text('${itemById[e.key]?.name ?? e.key} ${s.count(e.key)}/${e.value}', style: const TextStyle(fontSize: 12, color: Color(0xFF8AE08A)))
        else
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onSeek(e.key, e.value),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text('${itemById[e.key]?.name ?? e.key} ${s.count(e.key)}/${e.value}',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFFFF9A7A), decoration: TextDecoration.underline, decorationColor: Color(0x99FF9A7A))),
                const Icon(Icons.search, size: 12, color: Color(0xFFFF9A7A)),
              ]),
            ),
          ),
      if (note.isNotEmpty) Text(note, style: const TextStyle(fontSize: 12, color: Pal.dim)),
    ]);
  }
}

/// Плашка над рецептами: где взять то, на что нажали.
class SeekBar extends StatelessWidget {
  const SeekBar({super.key, required this.ctrl, required this.found, required this.item, required this.onClose});
  final GameController ctrl;
  final (Goal, bool)? found;
  final String item;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final d = itemById[item];
    final f = found;
    final String text;
    if (f == null) {
      text = sourceHints[item] ?? 'Где это берут, пока неизвестно. Спроси в лавках и поищи на новых землях.';
    } else {
      final (g, near) = f;
      final how = switch (g.kind) {
        GoalKind.npc => 'Продаёт ${mapDefs[g.map]?.npcs.where((n) => n.id == g.id).firstOrNull?.name ?? 'торговец'}',
        GoalKind.spawn => 'Падает с монстров',
        _ => g.text.endsWith('поймать')
            ? 'Ловится на удочку'
            : g.text.endsWith('с грядки')
                ? 'Растёт на твоей грядке'
                : 'Собирают на месте',
      };
      text = '$how — ${mapDefs[g.map]?.name ?? ''}.${near ? '' : ' Пешком отсюда не дойти: загляни в карту мира.'}';
    }
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.fromLTRB(10, 6, 8, 7),
      decoration: panelBox(color: const Color(0xFF1E2A3A), radius: 5, border: Pal.gold),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(d?.name ?? item, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, color: Pal.gold)),
            Text(text, style: const TextStyle(fontSize: 12, height: 1.2)),
          ]),
        ),
        if (f != null && f.$2) ...[
          const SizedBox(width: 8),
          GoldButton('Идти', dense: true, onTap: () {
            ctrl.closePanel();
            ctrl.autoGoal.value = true;
          }),
        ],
        const SizedBox(width: 6),
        GestureDetector(behavior: HitTestBehavior.opaque, onTap: onClose, child: const Padding(padding: EdgeInsets.all(6), child: Icon(Icons.close, size: 16, color: Pal.dim))),
      ]),
    );
  }
}

/// Общая часть для кузницы, котла и кухни: на что нажали и что нашлось.
mixin SeekState<T extends StatefulWidget> on State<T> {
  String? _seekItem;
  (Goal, bool)? _found;

  GameController get seekCtrl;

  void seekFor(String item, int need) => setState(() {
        seekCtrl.sound.sfx('page', volume: 0.4);
        _seekItem = item;
        _found = seekCtrl.seek(item, need);
      });

  Widget needLine(Map<String, int> needs, {String lead = '', String note = ''}) =>
      NeedLine(ctrl: seekCtrl, needs: needs, lead: lead, note: note, onSeek: seekFor);

  List<Widget> get seekBar => [
        if (_seekItem != null)
          SeekBar(ctrl: seekCtrl, found: _found, item: _seekItem!, onClose: () => setState(() => _seekItem = null)),
      ];
}
