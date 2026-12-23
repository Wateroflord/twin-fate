/// Котёл алхимика.
library;

import 'package:flutter/material.dart';

import '../content/alchemy.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'keeper_frame.dart';
import 'needs.dart';
import 'shop_view.dart';
import 'theme.dart';

class AlchemyView extends StatefulWidget {
  const AlchemyView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<AlchemyView> createState() => _AlchemyViewState();
}

class _AlchemyViewState extends State<AlchemyView> with SeekState {
  @override
  GameController get seekCtrl => widget.ctrl;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final s = ctrl.state;
    final lv = ctrl.alchemyLv;
    return KeeperFrame(
      ctrl: ctrl,
      sheets: widget.sheets,
      kind: KeeperKind.cauldron,
      title: 'Котёл алхимика · уровень $lv',
      onClose: ctrl.closePanel,
      children: [
        ...seekBar,
        for (final b in brews)
          if (itemById[b.result] != null)
            ItemRow(
              sheets: widget.sheets,
              item: itemById[b.result]!,
              subtitle: lv < b.level ? 'Откроется на уровне алхимии ${b.level}' : null,
              below: lv < b.level ? null : needLine(b.ingredients, note: itemById[b.result]!.desc),
              right: s.count(b.result) > 0 ? 'есть ${s.count(b.result)}' : '',
              action: 'Варить',
              enabled: ctrl.canBrew(b),
              onTap: () => setState(() => ctrl.brew(b)),
            ),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text('Каждые 4 варки — новый уровень (сварено: ${s.flagValue('brewed')}). '
              'Травы растут в лесах и на твоей грядке, кристаллы — в шахтах и пещерах.',
              style: const TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
}
