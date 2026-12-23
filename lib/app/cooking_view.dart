/// Готовка у печи.
library;

import 'package:flutter/material.dart';

import '../content/cooking.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'keeper_frame.dart';
import 'shop_view.dart';
import 'theme.dart';

class CookingView extends StatefulWidget {
  const CookingView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<CookingView> createState() => _CookingViewState();
}

class _CookingViewState extends State<CookingView> {
  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final s = ctrl.state;
    String need(Dish d) => d.ingredients.entries
        .map((e) => '${itemById[e.key]?.name ?? e.key} ${s.count(e.key)}/${e.value}')
        .join(' + ');
    return KeeperFrame(
      ctrl: ctrl,
      sheets: widget.sheets,
      kind: KeeperKind.stove,
      title: 'Готовка у печи',
      onClose: ctrl.closePanel,
      children: [
        for (final d in dishes)
          if (itemById[d.result] != null)
            ItemRow(
              sheets: widget.sheets,
              item: itemById[d.result]!,
              subtitle: '${need(d)} · ${itemById[d.result]!.desc}',
              right: s.count(d.result) > 0 ? 'есть ${s.count(d.result)}' : '',
              action: 'Готовить',
              enabled: ctrl.canCook(d),
              onTap: () => setState(() => ctrl.cook(d)),
            ),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Рыба — с удочкой у воды, травы — в лесу, мясо — с ящеров и на рынке, мёд и хлеб — в лавках.',
              style: TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
}
