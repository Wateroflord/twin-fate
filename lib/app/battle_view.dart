/// Экран пошагового боя.
library;

import 'package:flutter/material.dart';

import '../core/battle.dart';
import '../core/items.dart';
import '../core/magic.dart';
import '../core/progression.dart';
import '../core/sword.dart';
import '../services/game_controller.dart';
import 'theme.dart';

List<Color> _battleBg(String bg) => switch (bg) {
      'forest' => const [Color(0xFF1C3A26), Color(0xFF2E5A2A), Color(0xFF1A2E16)],
      'road' => const [Color(0xFF6A5A7A), Color(0xFFB88A5A), Color(0xFF6A5A3A)],
      'yard' => const [Color(0xFF7AA0C8), Color(0xFF8AB86A), Color(0xFF5A7A3A)],
      _ => const [Color(0xFF6A9AD0), Color(0xFF9AC87A), Color(0xFF5A8A3A)],
    };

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

  @override
  Widget build(BuildContext context) {
    final b = ctrl.battle;
    if (b == null) return const SizedBox.shrink();
    final member = ctrl.currentMember;
    final selecting = _pending != null;
    return Stack(
      fit: StackFit.expand,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: _battleBg(ctrl.battleBg),
              stops: const [0, 0.55, 1],
            ),
          ),
        ),
        SafeArea(
          child: Column(
            children: [
              Expanded(
                child: Row(
                  children: [
                    // враги
                    Expanded(
                      flex: 6,
                      child: Center(
                        child: Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.end,
                          spacing: 14,
                          runSpacing: 6,
                          children: [
                            for (final e in b.enemies)
                              _EnemyTile(
                                c: e,
                                sheets: widget.sheets,
                                targetable: selecting && !_pending!.targetsAllies && e.alive,
                                onTap: () => _target(e),
                              ),
                          ],
                        ),
                      ),
                    ),
                    // отряд
                    Expanded(
                      flex: 4,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (final p in b.party)
                            _PartyTile(
                              c: p,
                              sheets: widget.sheets,
                              active: member?.key == p.key,
                              targetable: selecting && _pending!.targetsAllies && p.alive,
                              onTap: () => _target(p),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                height: 132,
                margin: const EdgeInsets.fromLTRB(8, 0, 8, 6),
                padding: const EdgeInsets.all(8),
                decoration: panelBox(),
                child: _bottom(b, member),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _bottom(Battle b, Combatant? member) {
    switch (ctrl.battlePhase) {
      case BattlePhase.log:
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
          GoldButton('Атака', icon: Icons.sports_martial_arts, onTap: () => _pick(_Pending.attack())),
          GoldButton('Магия', icon: Icons.auto_fix_high, onTap: spells.isEmpty ? null : () => setState(() => _menu = _Menu.magic)),
          GoldButton('Меч', icon: Icons.content_cut, onTap: techs.isEmpty ? null : () => setState(() => _menu = _Menu.sword)),
          GoldButton('Предметы', icon: Icons.backpack,
              onTap: b.battleItems.isEmpty ? null : () => setState(() => _menu = _Menu.items)),
          GoldButton('Защита', icon: Icons.shield, onTap: () => _send(const DefendCmd())),
          GoldButton('Бежать', icon: Icons.directions_run, onTap: b.group.canFlee ? () => _send(const FleeCmd()) : null),
        ]);
      case _Menu.magic:
        body = list([
          for (final s in sheet!.knownSpells)
            _SpellButton(
              spell: s,
              silent: sheet!.canSilent(s),
              progress: silentProgress(sheet!, s),
              enabled: m.mp >= s.mp,
              onTap: () => _pick(_Pending.spell(s)),
            ),
        ]);
      case _Menu.sword:
        body = list([
          for (final t in sheet!.knownTechniques)
            GoldButton(
              '${t.name}${(m.cooldowns[t.id] ?? 0) > 0 ? ' (${m.cooldowns[t.id]! - 1})' : ''}\n${t.school.title}',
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
  });
  final Spell spell;
  final bool silent;
  final String progress;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GoldButton(
      '${spell.name}  ${spell.mp}✦\n${silent ? '⚡ без слов — сразу' : 'вслух, в конце раунда · $progress'}',
      dense: true,
      onTap: enabled ? onTap : null,
    );
  }
}

class _EnemyTile extends StatelessWidget {
  const _EnemyTile({required this.c, required this.sheets, required this.targetable, required this.onTap});
  final Combatant c;
  final SpriteSheets sheets;
  final bool targetable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final next = c.nextMove;
    final isChar = c.sprite.startsWith('char:');
    return GestureDetector(
      onTap: targetable ? onTap : null,
      child: AnimatedOpacity(
        duration: const Duration(milliseconds: 300),
        opacity: c.alive ? 1 : 0.25,
        child: Container(
          width: 112,
          padding: const EdgeInsets.all(4),
          decoration: targetable
              ? BoxDecoration(border: Border.all(color: Pal.gold, width: 2), borderRadius: BorderRadius.circular(8))
              : null,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (c.alive && next != null)
                Text('готовит: ${next.name}', style: const TextStyle(fontSize: 10, color: Color(0xFFFFE0A0))),
              SpriteView(sheets: sheets, sprite: c.sprite, size: 80, frame: isChar ? 6 : 0, flip: !isChar),
              Text(c.name, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
              Bar(value: c.hp, max: c.maxHp, color: Pal.hp, height: 5),
              _Statuses(c),
            ],
          ),
        ),
      ),
    );
  }
}

class _PartyTile extends StatelessWidget {
  const _PartyTile({
    required this.c,
    required this.sheets,
    required this.active,
    required this.targetable,
    required this.onTap,
  });
  final Combatant c;
  final SpriteSheets sheets;
  final bool active;
  final bool targetable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: targetable ? onTap : null,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: active ? const Color(0x66D8B25A) : const Color(0x66141A2E),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: targetable ? Pal.gold : const Color(0x00000000), width: 2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SpriteView(sheets: sheets, sprite: c.sprite, size: 52, frame: c.alive ? 3 : 9, dim: !c.alive),
            const SizedBox(width: 6),
            SizedBox(
              width: 120,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(c.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  Bar(value: c.hp, max: c.maxHp, color: Pal.hp, height: 6, label: '❤'),
                  Bar(value: c.mp, max: c.maxMp, color: Pal.mp, height: 6, label: '✦'),
                  _Statuses(c),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Statuses extends StatelessWidget {
  const _Statuses(this.c);
  final Combatant c;

  @override
  Widget build(BuildContext context) {
    if (c.statuses.isEmpty) return const SizedBox(height: 2);
    return Wrap(
      spacing: 3,
      children: [
        for (final s in c.statuses.keys)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            decoration: BoxDecoration(color: const Color(0xAA000000), borderRadius: BorderRadius.circular(3)),
            child: Text(s.title, style: const TextStyle(fontSize: 9)),
          ),
      ],
    );
  }
}
