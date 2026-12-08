/// Кузница Роа: ковка по рецептам и улучшение оружия и брони до +3.
library;

import 'package:flutter/material.dart';

import '../content/forge.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'shop_view.dart';
import 'theme.dart';

class ForgeView extends StatefulWidget {
  const ForgeView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<ForgeView> createState() => _ForgeViewState();
}

class _ForgeViewState extends State<ForgeView> {
  bool _upgrade = false;

  GameController get ctrl => widget.ctrl;

  String _mats(Map<String, int> mats) => mats.entries
      .map((e) => '${itemById[e.key]?.name ?? e.key} ${ctrl.state.count(e.key)}/${e.value}')
      .join(', ');

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    return PanelFrame(
      title: 'Кузница Роа · у тебя ${s.moneyText}',
      onClose: ctrl.closePanel,
      tabs: Row(
        children: [
          ChoiceChip(label: const Text('Ковать'), selected: !_upgrade, onSelected: (_) => setState(() => _upgrade = false)),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Улучшить'), selected: _upgrade, onSelected: (_) => setState(() => _upgrade = true)),
        ],
      ),
      children: [
        if (!_upgrade)
          for (final r in recipes)
            if (itemById[r.result] != null)
              ItemRow(
                sheets: widget.sheets,
                item: itemById[r.result]!,
                subtitle: '${_mats(r.mats)}${r.note.isEmpty ? '' : ' · ${r.note}'}',
                right: formatMoney(ctrl.discounted(r.money)),
                action: 'Ковать',
                enabled: ctrl.canCraft(r),
                onTap: () => setState(() => ctrl.craft(r)),
              ),
        if (_upgrade) ...[
          if (ctrl.ownedGear.isEmpty) const Text('Нечего улучшать: нет оружия или брони.', style: TextStyle(color: Pal.dim)),
          for (final id in ctrl.ownedGear)
            Builder(builder: (context) {
              final d = itemById[id]!;
              final to = plusOf(id) + 1;
              final maxed = to > maxPlus;
              final blocker = ctrl.upgradeBlocker(id);
              final gain = d.kind == ItemKind.weapon ? (d.magic > 0 ? 'сила магии +2' : 'атака +2') : 'защита +1';
              return ItemRow(
                sheets: widget.sheets,
                item: d,
                subtitle: maxed ? 'Лучше уже не сделать.' : '→ +$to ($gain): ${_mats(upgradeMats(to))}',
                right: maxed ? '' : formatMoney(ctrl.discounted(upgradeMoney(to))),
                action: maxed ? 'Готово' : 'Улучшить',
                enabled: blocker == null,
                onTap: () => setState(() => ctrl.upgrade(id)),
              );
            }),
        ],
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Руду добывают киркой в старой шахте к северу от дороги. Улучшение действует на все такие предметы.',
              style: TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
}
