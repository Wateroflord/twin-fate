/// Кузница Роа: ковка по рецептам и улучшение оружия и брони до +3.
library;

import 'package:flutter/material.dart';

import '../content/forge.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'keeper_frame.dart';
import 'needs.dart';
import 'shop_view.dart';
import 'theme.dart';

class ForgeView extends StatefulWidget {
  const ForgeView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<ForgeView> createState() => _ForgeViewState();
}

class _ForgeViewState extends State<ForgeView> with SeekState {
  int _tab = 0; // 0 ковка, 1 улучшение, 2 зачарование, 3 руны

  GameController get ctrl => widget.ctrl;
  @override
  GameController get seekCtrl => widget.ctrl;

  String _mats(Map<String, int> mats) => mats.entries
      .map((e) => '${itemById[e.key]?.name ?? e.key} ${ctrl.state.count(e.key)}/${e.value}')
      .join(', ');

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    return KeeperFrame(
      ctrl: ctrl,
      sheets: widget.sheets,
      kind: KeeperKind.forge,
      title: 'Кузница · у тебя ${s.moneyText}',
      onClose: ctrl.closePanel,
      tabs: Row(
        children: [
          ChoiceChip(label: const Text('Ковать'), selected: _tab == 0, onSelected: (_) => setState(() => _tab = 0)),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Улучшить'), selected: _tab == 1, onSelected: (_) => setState(() => _tab = 1)),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Зачаровать'), selected: _tab == 2, onSelected: (_) => setState(() => _tab = 2)),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Руны'), selected: _tab == 3, onSelected: (_) => setState(() => _tab = 3)),
        ],
      ),
      children: [
        ...seekBar,
        if (_tab == 0)
          for (final r in recipes)
            if (itemById[r.result] != null)
              ItemRow(
                sheets: widget.sheets,
                item: itemById[r.result]!,
                below: needLine(r.mats, note: r.note),
                right: formatMoney(ctrl.forgePrice(r.money)),
                action: 'Ковать',
                enabled: ctrl.canCraft(r),
                onTap: () => setState(() => ctrl.craft(r)),
              ),
        if (_tab == 1) ...[
          if (ctrl.ownedGear.isEmpty) const Text('Нечего улучшать: нет оружия или брони.', style: TextStyle(color: Pal.dim)),
          for (final id in ctrl.ownedGear)
            Builder(builder: (context) {
              final d = itemById[id]!;
              final to = plusOf(id) + 1;
              final maxed = to > maxPlus;
              final blocker = ctrl.upgradeBlocker(id);
              final step = to > 3 ? 1 : 0;
              final gain = d.kind == ItemKind.weapon
                  ? (d.magic > 0 ? 'сила магии +${2 + step}' : 'атака +${2 + step}')
                  : 'защита +${1 + step}';
              return ItemRow(
                sheets: widget.sheets,
                item: d,
                subtitle: maxed ? 'Лучше уже не сделать.' : null,
                below: maxed ? null : needLine(upgradeMats(to), lead: '→ +$to ($gain):'),
                right: maxed ? '' : formatMoney(ctrl.forgePrice(upgradeMoney(to))),
                action: maxed ? 'Готово' : 'Улучшить',
                enabled: blocker == null,
                onTap: () => setState(() => ctrl.upgrade(id)),
              );
            }),
        ],
        if (_tab == 2) ...[
          Text('Стихия в клинке добавляет урон, а по слабым к ней врагам — вдвое больше, и накладывает эффект: '
              'вода — мокрый, огонь — горит, ветер по мокрому — лёд, земля — увяз. Цена: ${_mats(enchantMats)}, '
              '${formatMoney(ctrl.forgePrice(enchantMoney))}.',
              style: const TextStyle(color: Pal.dim, fontSize: 12)),
          const SizedBox(height: 6),
          for (final id in ctrl.ownedGear.where((i) => itemById[i]?.kind == ItemKind.weapon))
            Container(
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: panelBox(color: Pal.panel2, radius: 6),
              child: Row(
                children: [
                  ItemIcon(sheets: widget.sheets, item: itemById[id]!),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(itemTitle(id), style: TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, color: Color(itemById[id]!.rarity.color))),
                  ),
                  for (final e in const ['fire', 'water', 'wind', 'earth'])
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: GoldButton(elementTitles[e]!, dense: true,
                          onTap: ctrl.enchantBlocker(id) == null ? () => setState(() => ctrl.enchant(id, e)) : null),
                    ),
                ],
              ),
            ),
        ],
        if (_tab == 3) ...[
          Text('Руна вырезается из ядра элиты и вставляется в оружие или броню — по одной на предмет. Новая руна '
              'заменяет старую. Цена: ядро элиты (у тебя ${s.count('elite_core')}), ${formatMoney(ctrl.forgePrice(runeMoney))}.',
              style: const TextStyle(color: Pal.dim, fontSize: 12)),
          const SizedBox(height: 6),
          for (final id in ctrl.ownedGear)
            Container(
              margin: const EdgeInsets.only(bottom: 5),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: panelBox(color: Pal.panel2, radius: 6),
              child: Row(
                children: [
                  ItemIcon(sheets: widget.sheets, item: itemById[id]!),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(itemTitle(id), style: TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, color: Color(itemById[id]!.rarity.color))),
                        Text(runeOf(id) == 0 ? 'без руны' : '${runes[runeOf(id) - 1].name}: ${runes[runeOf(id) - 1].effect}',
                            style: const TextStyle(fontSize: 11.5, color: Pal.dim)),
                      ],
                    ),
                  ),
                  for (final r in runes.where((r) => runeFits(r, itemById[id]!)))
                    Padding(
                      padding: const EdgeInsets.only(left: 4),
                      child: GoldButton(r.name.replaceFirst('Руна ', ''), dense: true,
                          onTap: ctrl.runeBlocker(id, r) == null ? () => setState(() => ctrl.carveRune(id, r)) : null),
                    ),
                ],
              ),
            ),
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
