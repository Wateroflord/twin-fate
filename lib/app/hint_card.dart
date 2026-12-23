import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'hint_art.dart';
import 'theme.dart';

/// Карточка «как это работает» при первой встрече с механикой.
class HintCard extends StatelessWidget {
  const HintCard({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  Widget build(BuildContext context) {
    final h = ctrl.hint;
    if (h == null) return const SizedBox.shrink();
    final more = ctrl.hintQueue.length - 1;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 600),
        child: Container(
          margin: const EdgeInsets.all(10),
          padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
          decoration: panelBox(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Text('💡 ', style: TextStyle(fontSize: 15)),
                  Expanded(child: Text(h.title, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15))),
                ],
              ),
              const SizedBox(height: 6),
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                HintArt(id: h.id, sheets: sheets, scale: 2.2, hero: ctrl.state.hero.sprite),
                const SizedBox(width: 12),
                Expanded(child: Text(h.text, style: const TextStyle(fontSize: 13, height: 1.3))),
              ]),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Expanded(
                    child: Text('Перечитать: меню → Журнал → «Как играть»', style: TextStyle(fontSize: 11, color: Pal.dim)),
                  ),
                  GoldButton(more > 0 ? 'Дальше ($more)' : 'Понятно', dense: true, onTap: ctrl.closeHint),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
