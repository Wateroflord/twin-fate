/// Магазин и доска заданий гильдии.
library;

import 'package:flutter/material.dart';

import '../content/bounties.dart';
import '../content/classes.dart';
import '../content/story.dart';
import '../core/character.dart';
import '../core/dialogue.dart' show isQuestReady;
import '../core/enemies.dart';
import '../core/items.dart';
import '../core/quests.dart';
import '../services/game_controller.dart';
import 'gear_compare.dart';
import 'theme.dart';

class ShopView extends StatefulWidget {
  const ShopView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<ShopView> createState() => _ShopViewState();
}

class _ShopViewState extends State<ShopView> {
  bool _selling = false;

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final shop = shops[ctrl.shopId];
    final s = ctrl.state;
    final sellable = s.items.entries
        .where((e) => e.value > 0 && (itemById[e.key]?.kind ?? ItemKind.key) != ItemKind.key && (itemById[e.key]?.price ?? 0) > 0)
        .toList();
    return PanelFrame(
      title: '${shop?.title ?? 'Магазин'} · у тебя ${s.moneyText}',
      onClose: ctrl.closePanel,
      tabs: Row(
        children: [
          ChoiceChip(label: const Text('Купить'), selected: !_selling, onSelected: (_) => setState(() => _selling = false)),
          const SizedBox(width: 6),
          ChoiceChip(label: const Text('Продать'), selected: _selling, onSelected: (_) => setState(() => _selling = true)),
        ],
      ),
      children: [
        if (!_selling && shop != null)
          for (final id in shop.items)
            if (itemById[id] != null)
              ItemRow(
                sheets: widget.sheets,
                item: itemById[id]!,
                right: '${formatMoney(ctrl.priceOf(id))}${s.count(id) > 0 ? '  (есть ${s.count(id)})' : ''}',
                action: 'Купить',
                enabled: s.money >= ctrl.priceOf(id),
                party: s.partySheets,
                onTap: () => setState(() => ctrl.buy(id)),
              ),
        if (_selling)
          for (final e in sellable)
            ItemRow(
              sheets: widget.sheets,
              item: itemById[e.key]!,
              right: '${formatMoney(ctrl.sellPrice(e.key))}${ctrl.demand(e.key) > 1.05 ? ' ▲спрос' : ''} · ×${e.value}',
              action: 'Продать',
              enabled: true,
              party: s.partySheets,
              onTap: () => setState(() => ctrl.sell(e.key)),
            ),
        if (_selling && sellable.isEmpty) const Text('Нечего продать.', style: TextStyle(color: Pal.dim)),
        const Padding(
          padding: EdgeInsets.only(top: 6),
          child: Text('Харизма снижает цены (до 20%), талант «Торг» — ещё на 10%. ▲спрос — здесь этот товар ценят дороже.',
              style: TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
}

class ItemRow extends StatelessWidget {
  const ItemRow({
    super.key,
    required this.sheets,
    required this.item,
    required this.right,
    required this.action,
    required this.enabled,
    required this.onTap,
    this.title,
    this.subtitle,
    this.party,
  });
  final SpriteSheets sheets;
  final ItemDef item;
  final String? title;
  final String? subtitle;

  /// Если задан — под описанием подсказка «лучше / хуже надетого».
  final List<CharacterSheet>? party;
  final String right;
  final String action;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 5),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: panelBox(color: Pal.panel2, radius: 6),
      child: Row(
        children: [
          ItemIcon(sheets: sheets, item: item),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title ?? itemTitle(item.id), style: TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, color: Color(item.rarity.color))),
                Text(subtitle ?? _withTrait(item), style: const TextStyle(fontSize: 12, color: Pal.dim)),
                if (party != null) gearHintText(item, party!),
              ],
            ),
          ),
          Text(right, style: const TextStyle(fontSize: 13)),
          const SizedBox(width: 8),
          GoldButton(action, dense: true, onTap: enabled ? onTap : null),
        ],
      ),
    );
  }
}

class GuildBoardView extends StatefulWidget {
  const GuildBoardView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<GuildBoardView> createState() => _GuildBoardViewState();
}

class _GuildBoardViewState extends State<GuildBoardView> {
  Widget _bounty(GameController ctrl, Bounty b) {
    final st = ctrl.bountyState(b);
    final enemy = enemyById[b.group];
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: panelBox(color: const Color(0xFF3A2418), radius: 4, border: const Color(0xFF8A4A30)),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            height: 40,
            child: st == 3
                ? const Icon(Icons.check_circle, color: Pal.dim)
                : SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(enemy?.sprite ?? b.sprite), size: 40),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(b.title, style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                Text('Где: ${b.where}', style: const TextStyle(fontSize: 11.5, color: Color(0xFFD8CDB0))),
                Text('Награда: ${formatMoney(b.money)}${b.item != null ? ' + ${itemById[b.item!]?.name ?? b.item}' : ''}',
                    style: const TextStyle(fontSize: 11, color: Pal.gold)),
              ],
            ),
          ),
          const SizedBox(width: 6),
          switch (st) {
            0 => GoldButton('Взять', dense: true, onTap: () => setState(() => ctrl.takeBounty(b))),
            1 => const Text('в розыске', style: TextStyle(color: Color(0xFFE07050), fontSize: 12)),
            2 => GoldButton('Награда', dense: true, onTap: () => setState(() => ctrl.claimBounty(b))),
            _ => const Text('выплачено', style: TextStyle(color: Pal.dim, fontSize: 12)),
          },
        ],
      ),
    );
  }

  Widget _daily(GameController ctrl) {
    final r = ctrl.boardRegion;
    final t = ctrl.dailyTask(r);
    final taken = ctrl.dailyTaken(r);
    final done = ctrl.dailyDone(r);
    final prog = ctrl.dailyProgress(r).clamp(0, t.count);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: panelBox(color: const Color(0xFF1E2A3A), radius: 4, border: Pal.gold),
      child: Row(
        children: [
          const SizedBox(width: 30, child: Icon(Icons.wb_sunny, color: Pal.gold)),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Заказ дня: ${t.title}${taken && !done ? ' — $prog/${t.count}' : ''}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                Text(
                  t.kill
                      ? 'Победить: ${enemyById[t.target]?.name ?? t.target} ×${t.count}. Обновляется каждое утро.'
                      : 'Принести: ${itemById[t.target]?.name ?? t.target} ×${t.count}. Обновляется каждое утро.',
                  style: const TextStyle(fontSize: 12, color: Color(0xFFD8CDB0)),
                ),
                Text('Награда: ${formatMoney(t.money)}, ${t.points} очков гильдии',
                    style: const TextStyle(fontSize: 11, color: Pal.gold)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (done)
            const Text('выполнено ✓', style: TextStyle(color: Pal.dim, fontSize: 12))
          else if (!taken)
            GoldButton('Взять', dense: true, onTap: () => setState(() => ctrl.acceptDaily(r)))
          else
            GoldButton('Сдать', dense: true, onTap: prog >= t.count ? () => setState(() => ctrl.completeDaily(r)) : null),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    final s = ctrl.state;
    final rank = s.guildRank;
    return PanelFrame(
      title: 'Доска заданий · ранг ${guildRanks[rank]} · очков ${s.guildPoints}',
      onClose: ctrl.closePanel,
      children: [
        if (s.hero.level >= 10)
          Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.all(10),
            decoration: panelBox(color: const Color(0xFF241E3A), radius: 4),
            child: Row(children: [
              const SizedBox(width: 30, child: Icon(Icons.alt_route, color: Pal.gold)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  s.hero.heroClass == null
                      ? 'Путь героя: не выбран. Выбор бесплатный.'
                      : 'Путь героя: ${classTitle(s.hero.heroClass!, s.hero.classTier2, s.hero.classTier3)}. Сменить — ${formatMoney(classChangePrice(s))}.',
                  style: const TextStyle(fontSize: 13),
                ),
              ),
              GoldButton(s.hero.heroClass == null ? 'Выбрать' : 'Сменить', dense: true, onTap: () {
                ctrl.closePanel();
                ctrl.playScene(s.hero.heroClass == null ? 'class_choice' : 'class_change');
              }),
            ]),
          ),
        _daily(ctrl),
        if (ctrl.openBounties.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.only(top: 2, bottom: 4),
            child: Text('РАЗЫСКИВАЮТСЯ', style: TextStyle(color: Color(0xFFE07050), fontWeight: FontWeight.bold, fontFamily: pixelFont, letterSpacing: 2)),
          ),
          for (final b in ctrl.openBounties) _bounty(ctrl, b),
          const SizedBox(height: 6),
        ],
        for (final q in ctrl.boardQuests)
          Builder(builder: (context) {
            final st = s.quests[q.id];
            final active = st?.status == 'active';
            final ready = isQuestReady(s, q.id);
            final locked = q.minRank > rank;
            final progress = switch (q.type) {
              QuestType.kill => '${st?.progress ?? 0}/${q.count}',
              QuestType.collect => '${s.count(q.target).clamp(0, q.count)}/${q.count}',
              QuestType.talk => s.flag('talked_${q.target}') ? 'готово' : '',
            };
            return Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.all(10),
              decoration: panelBox(color: const Color(0xFF2A2418), radius: 4, border: const Color(0xFF8A6A3A)),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    alignment: Alignment.center,
                    child: Text(guildRanks[q.minRank],
                        style: TextStyle(color: locked ? Pal.dim : Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 20)),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${q.title}${active ? ' — $progress' : ''}${q.repeatable ? '  ↻' : ''}',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                        Text(q.desc, style: const TextStyle(fontSize: 12, color: Color(0xFFD8CDB0))),
                        Text(
                          'Награда: ${formatMoney(q.money)}, ${q.xp} опыта, ${q.guildPoints} очков'
                          '${q.rewardItems.isEmpty ? '' : ', ${q.rewardItems.keys.map((k) => itemById[k]?.name ?? k).join(', ')}'}',
                          style: const TextStyle(fontSize: 11, color: Pal.gold),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (locked)
                    Text('нужен ранг ${guildRanks[q.minRank]}', style: const TextStyle(color: Pal.dim, fontSize: 12))
                  else if (!active)
                    GoldButton('Взять', dense: true, onTap: () => setState(() => ctrl.acceptQuest(q.id)))
                  else
                    GoldButton('Сдать', dense: true, onTap: ready ? () => setState(() => ctrl.completeQuest(q.id)) : null),
                ],
              ),
            );
          }),
        const Padding(
          padding: EdgeInsets.only(top: 4),
          child: Text('↻ — можно брать снова. Задания на сбор сдаются, когда нужные предметы в сумке.',
              style: TextStyle(color: Pal.dim, fontSize: 11)),
        ),
      ],
    );
  }
}

class PanelFrame extends StatelessWidget {
  const PanelFrame({required this.title, required this.onClose, required this.children, this.tabs});
  final String title;
  final VoidCallback onClose;
  final List<Widget> children;
  final Widget? tabs;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xCC000000),
      child: SafeArea(
        child: Center(
          child: Container(
            constraints: const BoxConstraints(maxWidth: 760),
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(12),
            decoration: panelBox(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(title, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 16))),
                    IconButton(onPressed: onClose, icon: const Icon(Icons.close, color: Pal.gold)),
                  ],
                ),
                if (tabs != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: tabs),
                Expanded(child: ListView(children: children)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Описание предмета со свойством оружия и сетом (если есть).
String _withTrait(ItemDef d) {
  final parts = [d.desc];
  final t = traitOf(d.id);
  if (t != null && !d.desc.contains(traitTitles[t]!.split(':').first)) parts.add(traitTitles[t]!);
  for (final g in gearSets.where((g) => g.pieces.contains(d.id))) {
    parts.add('сет «${g.name}»');
  }
  return parts.join(' · ');
}
