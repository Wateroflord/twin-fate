/// Экран пошагового боя.
library;

import 'package:flutter/material.dart';

import '../core/battle.dart';
import '../core/items.dart';
import '../core/magic.dart';
import '../core/progression.dart';
import '../core/sword.dart';
import '../services/game_controller.dart';
import 'battle_stage.dart';
import 'theme.dart';

class BattleView extends StatefulWidget {
  const BattleView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<BattleView> createState() => _BattleViewState();
}

enum _Menu { main, magic, sword, items }

class _Pending {
  _Pending.spell(this.spell)
      : tech = null,
        item = null;
  _Pending.tech(this.tech)
      : spell = null,
        item = null;
  _Pending.item(this.item)
      : spell = null,
        tech = null;
  _Pending.attack()
      : spell = null,
        tech = null,
        item = null;
  final Spell? spell;
  final Technique? tech;
  final String? item;

  bool get targetsAllies => (spell?.onAllies ?? false) || item != null;
}

class _BattleViewState extends State<BattleView> {
  _Menu _menu = _Menu.main;
  _Pending? _pending;

  GameController get ctrl => widget.ctrl;

  void _send(BattleCommand cmd) {
    setState(() {
      _menu = _Menu.main;
      _pending = null;
    });
    ctrl.command(cmd);
  }

  void _pick(_Pending p) {
    final s = p.spell;
    if (s != null && (s.target == SpellTarget.allEnemies || s.target == SpellTarget.allAllies)) {
      final m = ctrl.currentMember!;
      _send(SpellCmd(s.id, '', silent: m.sheet?.canSilent(s) ?? false));
      return;
    }
    final t = p.tech;
    if (t != null && (t.kind == TechKind.counter || t.kind == TechKind.sweep)) {
      _send(TechCmd(t.id, ''));
      return;
    }
    setState(() => _pending = p);
  }

  void _target(Combatant c) {
    final p = _pending;
    final m = ctrl.currentMember;
    if (p == null || m == null) return;
    if (p.targetsAllies == c.isEnemy) return;
    if (p.spell != null) {
      _send(SpellCmd(p.spell!.id, c.key, silent: m.sheet?.canSilent(p.spell!) ?? false));
    } else if (p.tech != null) {
      _send(TechCmd(p.tech!.id, c.key));
    } else if (p.item != null) {
      _send(ItemCmd(p.item!, c.key));
    } else {
      _send(AttackCmd(c.key));
    }
  }

  final GlobalKey<BattleStageState> _stage = GlobalKey();
  int _lines = 1;
  bool _playing = false;

  @override
  Widget build(BuildContext context) {
    final b = ctrl.battle;
    if (b == null) return const SizedBox.shrink();
    final member = ctrl.currentMember;
    final pending = _pending;
    return ColoredBox(
      color: const Color(0xFF0B0A10),
      child: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: BattleStage(
                key: _stage,
                ctrl: ctrl,
                atlas: widget.sheets,
                targetable: pending == null ? null : (c) => c.alive && (pending.targetsAllies == !c.isEnemy),
                onTarget: _target,
                onProgress: (lines, playing) {
                  if (lines != _lines || playing != _playing) {
                    setState(() {
                      _lines = lines;
                      _playing = playing;
                    });
                  }
                },
              ),
            ),
            Container(
              height: 104,
              margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
              padding: const EdgeInsets.all(8),
              decoration: panelBox(),
              child: _bottom(b, member),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bottom(Battle b, Combatant? member) {
    switch (ctrl.battlePhase) {
      case BattlePhase.log:
        if (_playing) {
          return _logView(ctrl.roundLog.take(_lines).toList(), 'Быстрее ▸▸', () => _stage.currentState?.skip());
        }
        return _logView(ctrl.roundLog, 'Дальше', ctrl.battleContinue);
      case BattlePhase.result:
        final title = switch (b.outcome) {
          BattleOutcome.won => 'Победа!',
          BattleOutcome.fled => 'Побег',
          BattleOutcome.lost => b.group.nonLethal ? 'Поражение' : 'Поражение…',
          BattleOutcome.ongoing => '',
        };
        return _logView([title, ...ctrl.resultLines], 'Продолжить', ctrl.battleContinue);
      case BattlePhase.choosing:
        if (member == null) return const SizedBox.shrink();
        if (_pending != null) {
          final what = _pending!.spell?.name ?? _pending!.tech?.name ?? (_pending!.item != null ? itemById[_pending!.item]!.name : 'Атака');
          return Row(
            children: [
              Expanded(
                child: Text(
                  '${member.name}: $what — выбери цель ${_pending!.targetsAllies ? 'в отряде (справа)' : 'среди врагов (слева)'}',
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              GoldButton('Назад', dense: true, onTap: () => setState(() => _pending = null)),
            ],
          );
        }
        return _commandMenu(b, member);
    }
  }

  Widget _logView(List<String> lines, String button, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ListView(
              reverse: true,
              children: [
                for (final l in lines.reversed)
                  Text(l, style: const TextStyle(fontSize: 13, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Align(alignment: Alignment.bottomRight, child: GoldButton(button, dense: true, onTap: onTap)),
        ],
      ),
    );
  }

  Widget _commandMenu(Battle b, Combatant m) {
    final sheet = m.sheet;
    Widget list(List<Widget> items) => Expanded(
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [for (final w in items) Padding(padding: const EdgeInsets.only(right: 6), child: w)],
          ),
        );
    final header = Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Text('Ход: ${m.name}', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold)),
          const SizedBox(width: 10),
          Text('❤ ${m.hp}/${m.maxHp}   ✦ ${m.mp}/${m.maxMp}', style: const TextStyle(fontSize: 12, color: Pal.dim)),
          if (b.group.survive > 0) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text('Продержись: раунд ${b.round} из ${b.group.survive}',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Color(0xFFFFB070), fontWeight: FontWeight.bold)),
            ),
          ],
          const Spacer(),
          if (_menu != _Menu.main) GoldButton('Назад', dense: true, onTap: () => setState(() => _menu = _Menu.main)),
          if (_menu == _Menu.main && b.party.indexOf(m) > 0)
            GoldButton('← Пред.', dense: true, onTap: () {
              ctrl.commandBack();
              setState(() {});
            }),
        ],
      ),
    );
    late Widget body;
    switch (_menu) {
      case _Menu.main:
        final spells = sheet?.knownSpells ?? const <Spell>[];
        final techs = sheet?.knownTechniques ?? const <Technique>[];
        body = list([
          GoldButton('Атака', dense: true, icon: Icons.sports_martial_arts, onTap: () => _pick(_Pending.attack())),
          GoldButton('Магия', dense: true, icon: Icons.auto_fix_high,
              onTap: spells.isEmpty ? null : () => setState(() => _menu = _Menu.magic)),
          GoldButton('Меч', dense: true, icon: Icons.content_cut,
              onTap: techs.isEmpty ? null : () => setState(() => _menu = _Menu.sword)),
          GoldButton('Предметы', dense: true, icon: Icons.backpack,
              onTap: b.battleItems.isEmpty ? null : () => setState(() => _menu = _Menu.items)),
          if (b.armorTurns > 0 && (m.sheet?.id == 'hero' || m.sheet?.id == 'rudeus'))
            GoldButton(m.cooldowns.containsKey('armor') ? 'Доспех ✓' : 'Доспех (${Battle.armorDrain}✦)', dense: true,
                icon: Icons.precision_manufacturing, onTap: b.canArmor(m) ? () => _send(const ArmorCmd()) : null),
          GoldButton('Защита', dense: true, icon: Icons.shield, onTap: () => _send(const DefendCmd())),
          GoldButton('Бежать', dense: true, icon: Icons.directions_run,
              onTap: b.group.canFlee ? () => _send(const FleeCmd()) : null),
        ]);
      case _Menu.magic:
        body = list([
          for (final s in sheet!.knownSpells)
            _SpellButton(
              spell: s,
              silent: sheet.canSilent(s),
              progress: silentProgress(sheet, s),
              enabled: m.mp >= b.costOf(m, s),
              cost: b.costOf(m, s),
              onTap: () => _pick(_Pending.spell(s)),
            ),
        ]);
      case _Menu.sword:
        body = list([
          for (final t in sheet!.knownTechniques)
            GoldButton(
              '${t.name}${(m.cooldowns[t.id] ?? 0) > 0 ? ' (${m.cooldowns[t.id]! - 1})' : ''}\n${t.styleTitle}',
              dense: true,
              onTap: (m.cooldowns[t.id] ?? 0) > 0 ? null : () => _pick(_Pending.tech(t)),
            ),
        ]);
      case _Menu.items:
        body = list([
          for (final id in b.battleItems)
            GoldButton('${itemById[id]!.name} ×${b.itemsLeft(id)}', dense: true, onTap: () => _pick(_Pending.item(id))),
        ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [header, body]);
  }
}

class _SpellButton extends StatelessWidget {
  const _SpellButton({
    required this.spell,
    required this.silent,
    required this.progress,
    required this.enabled,
    required this.onTap,
    required this.cost,
  });
  final Spell spell;
  final int cost;
  final bool silent;
  final String progress;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GoldButton(
      '${spell.name}  $cost✦\n${silent ? '⚡ без слов — сразу' : 'вслух, в конце раунда · $progress'}',
      dense: true,
      onTap: enabled ? onTap : null,
    );
  }
}
