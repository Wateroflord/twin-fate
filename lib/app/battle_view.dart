/// Экран пошагового боя.
library;

import 'package:flutter/material.dart';

import '../core/battle.dart';
import '../core/items.dart';
import '../core/magic.dart';
import '../core/progression.dart';
import '../core/signatures.dart';
import '../core/sword.dart';
import '../services/game_controller.dart';
import 'battle_stage.dart';
import 'hint_card.dart';
import 'theme.dart';

class BattleView extends StatefulWidget {
  const BattleView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<BattleView> createState() => _BattleViewState();
}

enum _Menu { main, magic, sword, items, combo }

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
  _Pending.combo(this.combo)
      : spell = null,
        tech = null,
        item = null;
  _Pending.sig(this.sig)
      : spell = null,
        tech = null,
        item = null;
  final Spell? spell;
  final Technique? tech;
  final String? item;
  TwinCombo? combo;
  Signature? sig;

  bool get targetsAllies => (spell?.onAllies ?? false) || item != null;
}

class _BattleViewState extends State<BattleView> {
  _Menu _menu = _Menu.main;
  _Pending? _pending;
  final _cmdScroll = ScrollController();

  @override
  void dispose() {
    _cmdScroll.dispose();
    super.dispose();
  }

  GameController get ctrl => widget.ctrl;

  void _send(BattleCommand cmd) {
    setState(() {
      _menu = _Menu.main;
      _pending = null;
    });
    if (_cmdScroll.hasClients) _cmdScroll.jumpTo(0);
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
    } else if (p.combo != null) {
      _send(ComboCmd(p.combo!.id, c.key));
    } else if (p.sig != null) {
      _send(SignatureCmd(c.key));
    } else {
      _send(AttackCmd(c.key));
    }
  }

  void _pickCombo(TwinCombo combo) {
    if (combo.onAllies || combo.allEnemies) {
      _send(ComboCmd(combo.id, ''));
    } else {
      setState(() => _pending = _Pending.combo(combo));
    }
  }

  void _pickSig(Signature sig) {
    if (sig.kind == SigKind.strike || sig.kind == SigKind.multi) {
      setState(() => _pending = _Pending.sig(sig));
    } else {
      _send(const SignatureCmd(''));
    }
  }

  /// На скорости ×3 раунд, который доиграл, сам переходит к следующему выбору.
  void _autoContinue() {
    final b = ctrl.battle;
    if (b == null || ctrl.settings.battleSpeed < 3 || ctrl.battlePhase != BattlePhase.log || ctrl.hint != null) return;
    if (b.outcome != BattleOutcome.ongoing) return;
    final round = b.round;
    Future.delayed(const Duration(milliseconds: 650), () {
      if (!mounted) return;
      final now = ctrl.battle;
      if (now == b && now!.round == round && ctrl.battlePhase == BattlePhase.log && !_playing) ctrl.battleContinue();
    });
  }

  void _cycleSpeed() {
    final s = ctrl.settings;
    s.battleSpeed = s.battleSpeed % 3 + 1;
    ctrl.applySettings();
    if (s.battleSpeed == 3 && ctrl.battlePhase == BattlePhase.log && !_playing) _autoContinue();
    setState(() {});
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
              child: Stack(children: [
                Positioned.fill(
                  child: BattleStage(
                key: _stage,
                ctrl: ctrl,
                atlas: widget.sheets,
                targetable: pending == null ? null : (c) => c.alive && (pending.targetsAllies == !c.isEnemy),
                onTarget: _target,
                onProgress: (lines, playing) {
                  final finished = _playing && !playing;
                  if (lines != _lines || playing != _playing) {
                    setState(() {
                      _lines = lines;
                      _playing = playing;
                    });
                  }
                  if (finished) _autoContinue();
                },
                  ),
                ),
                if (ctrl.hint != null) Positioned(left: 0, right: 0, top: 4, child: HintCard(ctrl: ctrl)),
              ]),
            ),
            _orderStrip(b),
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
          final what = _pending!.spell?.name ??
              _pending!.tech?.name ??
              _pending!.combo?.name ??
              _pending!.sig?.name ??
              (_pending!.item != null ? itemById[_pending!.item]!.name : 'Атака');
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

  /// Порядок ходов и шкала связи близнецов.
  Widget _orderStrip(Battle b) {
    final order = b.turnOrder();
    final twins = b.party.any((p) => p.id == 'hero') && b.party.any((p) => p.id == 'rudeus');
    String short(Combatant c) {
      final n = c.name.replaceFirst('Элитный: ', '★');
      return n.length > 9 ? '${n.substring(0, 8)}…' : n;
    }

    return Container(
      height: 24,
      margin: const EdgeInsets.fromLTRB(8, 0, 8, 4),
      child: Row(
        children: [
          if (b.weather != 'clear')
            GestureDetector(
              onTap: () => ctrl.toast('${Battle.weatherTitles[b.weather]}: ${Battle.weatherEffects[b.weather]}'),
              child: Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(Battle.weatherTitles[b.weather]!, style: const TextStyle(fontSize: 11, color: Color(0xFF9AD8FF))),
              ),
            ),
          const Text('Ход: ', style: TextStyle(fontSize: 11, color: Pal.dim)),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in order)
                  Container(
                    margin: const EdgeInsets.only(right: 3),
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.isEnemy ? const Color(0xCC5A1E22) : const Color(0xCC1E3A5A),
                      borderRadius: BorderRadius.circular(4),
                      border: c == ctrl.currentMember ? Border.all(color: Pal.gold) : null,
                    ),
                    child: Text(short(c),
                        style: TextStyle(
                            fontSize: 10.5,
                            color: c.has(Status.broken) || c.has(Status.delayed) ? Pal.dim : Colors.white)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          GestureDetector(
            onTap: _cycleSpeed,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xCC22263A),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: ctrl.settings.battleSpeed > 1 ? Pal.gold : const Color(0xFF3A4060)),
              ),
              child: Text('▸ ×${ctrl.settings.battleSpeed}',
                  style: TextStyle(fontSize: 11, color: ctrl.settings.battleSpeed > 1 ? Pal.gold : Pal.dim)),
            ),
          ),
          if (twins) ...[
            const SizedBox(width: 6),
            Text('Связь', style: TextStyle(fontSize: 11, color: b.twinLink >= Battle.linkMax ? Pal.gold : Pal.dim)),
            const SizedBox(width: 4),
            SizedBox(
              width: 70,
              height: 8,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: b.twinLink / Battle.linkMax,
                  backgroundColor: const Color(0xFF22263A),
                  color: b.twinLink >= Battle.linkMax ? Pal.gold : const Color(0xFF7AB8F0),
                ),
              ),
            ),
          ],
        ],
      ),
    );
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
    // кнопок много: тонкая полоса прокрутки снизу и затухание справа подсказывают, что можно листать
    Widget list(List<Widget> items) => Expanded(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (r) => const LinearGradient(
              colors: [Colors.white, Colors.white, Color(0x40FFFFFF)],
              stops: [0, 0.92, 1],
            ).createShader(r),
            child: Scrollbar(
              controller: _cmdScroll,
              thumbVisibility: true,
              thickness: 3,
              child: ListView(
                controller: _cmdScroll,
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 6, right: 24),
                children: [for (final w in items) Padding(padding: const EdgeInsets.only(right: 6), child: w)],
              ),
            ),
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
          if (_menu == _Menu.main && ctrl.canRepeat)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: GoldButton('↻ Повтор', dense: true, onTap: () {
                if (_cmdScroll.hasClients) _cmdScroll.jumpTo(0);
                ctrl.repeatLast();
                setState(() {});
              }),
            ),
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
          if (m.isTwin && b.partnerOf(m) != null)
            GoldButton(b.canCombo(m) ? 'Комбо!' : 'Комбо ${b.twinLink}%', dense: true, icon: Icons.people,
                onTap: b.canCombo(m) ? () => setState(() => _menu = _Menu.combo) : null),
          if (signatures[m.id] != null)
            GoldButton(
                b.canSignature(m) ? signatures[m.id]!.name : '${signatures[m.id]!.name} (${b.signatureWait(m)})', dense: true,
                icon: Icons.auto_awesome, onTap: b.canSignature(m) ? () => _pickSig(signatures[m.id]!) : null),
          if (b.armorTurns > 0 && (m.sheet?.id == 'hero' || m.sheet?.id == 'rudeus'))
            GoldButton(m.cooldowns.containsKey('armor') ? 'Доспех ✓' : 'Доспех (${Battle.armorDrain}✦)', dense: true,
                icon: Icons.precision_manufacturing, onTap: b.canArmor(m) ? () => _send(const ArmorCmd()) : null),
          GoldButton('Защита', dense: true, icon: Icons.shield, onTap: () => _send(const DefendCmd())),
          GoldButton('Предметы', dense: true, icon: Icons.backpack,
              onTap: b.battleItems.isEmpty ? null : () => setState(() => _menu = _Menu.items)),
          GoldButton(m.back ? 'Вперёд' : 'В тыл', dense: true, icon: Icons.swap_horiz, onTap: () => _send(const RowCmd())),
          GoldButton('Бежать', dense: true, icon: Icons.directions_run,
              onTap: b.group.canFlee ? () => _send(const FleeCmd()) : null),
        ]);
      case _Menu.combo:
        body = list([
          for (final cmb in twinCombos)
            GoldButton('${cmb.name}\n${cmb.allEnemies ? 'по всем' : cmb.onAllies ? 'на отряд' : 'по одному'}', dense: true,
                onTap: () => _pickCombo(cmb)),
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
