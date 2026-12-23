/// Экран пошагового боя.
library;

import 'dart:math' as math;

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
import 'skill_icons.dart';
import 'theme.dart';
import 'victory_view.dart';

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
    if (b == null || ctrl.battlePhase != BattlePhase.log || ctrl.hint != null) return;
    if (ctrl.settings.battleSpeed < 3 && !ctrl.autoBattle) return;
    if (b.outcome != BattleOutcome.ongoing) return;
    final round = b.round;
    Future.delayed(Duration(milliseconds: ctrl.autoBattle ? 350 : 650), () {
      if (!mounted) return;
      final now = ctrl.battle;
      if (now == b && now!.round == round && ctrl.battlePhase == BattlePhase.log && !_playing) ctrl.battleContinue();
    });
  }

  int _autoRound = -1;

  /// Авто-бой: дать взглянуть на поле и сходить за отряд.
  void _autoPlay(Battle b) {
    if (!ctrl.autoBattle || ctrl.battlePhase != BattlePhase.choosing || ctrl.hint != null || _autoRound == b.round) return;
    _autoRound = b.round;
    Future.delayed(const Duration(milliseconds: 450), () {
      if (!mounted || ctrl.battle != b || !ctrl.autoBattle) {
        _autoRound = -1;
        return;
      }
      setState(() {
        _menu = _Menu.main;
        _pending = null;
      });
      ctrl.autoStep();
    });
  }

  void _toggleAuto() {
    _autoRound = -1;
    ctrl.toggleAuto();
    if (ctrl.autoBattle && ctrl.battlePhase == BattlePhase.log && !_playing) _autoContinue();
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
    _autoPlay(b);
    final report = ctrl.report;
    return Stack(children: [
      Positioned.fill(child: _field(b, member, pending)),
      if (ctrl.battlePhase == BattlePhase.result && report != null)
        Positioned.fill(
          child: VictoryView(key: ObjectKey(report), ctrl: ctrl, sheets: widget.sheets, report: report, onDone: ctrl.battleContinue),
        ),
    ]);
  }

  Widget _field(Battle b, Combatant? member, _Pending? pending) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _stage.currentState?.press(),
      child: ColoredBox(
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
                if (ctrl.hint != null) Positioned(left: 0, right: 0, top: 4, child: HintCard(ctrl: ctrl, sheets: widget.sheets)),
              ]),
            ),
            _orderStrip(b),
            Container(
              height: 100,
              margin: const EdgeInsets.fromLTRB(6, 0, 6, 5),
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              decoration: panelBox(),
              child: _bottom(b, member),
            ),
          ],
        ),
      ),
      ),
    );
  }

  Widget _bottom(Battle b, Combatant? member) {
    switch (ctrl.battlePhase) {
      case BattlePhase.log:
        if (_playing) {
          return _logView(ctrl.roundLog.take(_lines).toList(), 'Быстрее ▸▸', () => _stage.currentState?.skip(), tapAll: !ctrl.timingOn);
        }
        return _logView(ctrl.roundLog, 'Дальше', ctrl.battleContinue);
      case BattlePhase.result:
        return const SizedBox.shrink(); // итоги — поверх всего экрана (VictoryView)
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
                  '${member.name}: $what\nВыбери цель: ${_pending!.targetsAllies ? 'нажми на бойца отряда справа' : 'нажми на врага'}',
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

  Widget _chip(String text, {bool on = false, VoidCallback? onTap, IconData? icon}) => Padding(
        padding: const EdgeInsets.only(left: 5),
        child: Material(
          color: on ? const Color(0xE05A4620) : const Color(0xCC22263A),
          borderRadius: BorderRadius.circular(5),
          child: InkWell(
            borderRadius: BorderRadius.circular(5),
            onTap: onTap,
            child: Container(
              height: 26,
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: on ? Pal.gold : const Color(0xFF3A4060)),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                if (icon != null) Icon(icon, size: 14, color: on ? Pal.gold : Pal.dim),
                if (icon != null) const SizedBox(width: 3),
                Text(text, style: TextStyle(fontSize: 11.5, color: on ? Pal.gold : Pal.text)),
              ]),
            ),
          ),
        ),
      );

  /// Порядок ходов лицами, погода, шкала связи близнецов, повтор, авто-бой и скорость.
  Widget _orderStrip(Battle b) {
    final order = b.turnOrder();
    final twins = b.party.any((p) => p.id == 'hero') && b.party.any((p) => p.id == 'rudeus');
    final full = b.twinLink >= Battle.linkMax;
    return Container(
      height: 28,
      margin: const EdgeInsets.fromLTRB(6, 0, 6, 3),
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
          const Text('Ходят: ', style: TextStyle(fontSize: 11, color: Pal.dim)),
          Expanded(
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                for (final c in order)
                  Tooltip(
                    message: c.name,
                    child: Container(
                      width: 28,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: c.isEnemy ? const Color(0xCC5A1E22) : const Color(0xCC1E3A5A),
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(
                            color: c == ctrl.currentMember ? Pal.gold : (c.isEnemy ? const Color(0xFF8A3A3A) : const Color(0xFF3A6A9A)),
                            width: c == ctrl.currentMember ? 1.6 : 1),
                      ),
                      child: Opacity(
                        opacity: c.has(Status.broken) || c.has(Status.delayed) || c.has(Status.stunned) || c.has(Status.frozen) ? 0.4 : 1,
                        child: SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(c.sprite), size: 26),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (twins) ...[
            Icon(Icons.people, size: 15, color: full ? Pal.gold : Pal.dim),
            const SizedBox(width: 4),
            SizedBox(
              width: 64,
              height: 8,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(
                  value: b.twinLink / Battle.linkMax,
                  backgroundColor: const Color(0xFF22263A),
                  color: full ? Pal.gold : const Color(0xFF7AB8F0),
                ),
              ),
            ),
          ],
          if (ctrl.battlePhase == BattlePhase.choosing && ctrl.canRepeat && !ctrl.autoBattle)
            _chip('Повтор', icon: Icons.replay, onTap: () {
              setState(() {
                _menu = _Menu.main;
                _pending = null;
              });
              ctrl.repeatLast();
            }),
          _chip(ctrl.autoBattle ? 'Авто ✓' : 'Авто', on: ctrl.autoBattle, icon: Icons.smart_toy_outlined, onTap: _toggleAuto),
          _chip('×${ctrl.settings.battleSpeed}', on: ctrl.settings.battleSpeed > 1, icon: Icons.speed, onTap: _cycleSpeed),
        ],
      ),
    );
  }

  Widget _logView(List<String> lines, String button, VoidCallback onTap, {bool tapAll = true}) {
    return GestureDetector(
      onTap: tapAll ? onTap : null,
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

  /// Какой школой магии ограничен список (null — все).
  MagicElement? _school;

  /// Левая колонка панели: чей ход и кнопка «назад».
  Widget _who(Battle b, Combatant m) {
    final back = _menu != _Menu.main
        ? () => setState(() => _menu = _Menu.main)
        : b.party.indexOf(m) > 0
            ? () {
                ctrl.commandBack();
                setState(() {});
              }
            : null;
    final face = m.sheet == null ? null : widget.sheets.faceFor(m.sheet!.sprite);
    return SizedBox(
      width: 104,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (face != null)
              Container(
                margin: const EdgeInsets.only(right: 6, top: 1),
                decoration: BoxDecoration(border: Border.all(color: Pal.goldDim), color: const Color(0xFF10141F)),
                child: SpriteView(sheets: widget.sheets, sprite: face, size: 38),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(m.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 12.5, height: 1.15)),
                Text('❤ ${m.hp}\n✦ ${m.mp}', maxLines: 2, style: const TextStyle(fontSize: 11, color: Pal.dim, height: 1.2)),
              ]),
            ),
          ]),
          if (b.group.survive > 0)
            Text('Продержись: ${b.round}/${b.group.survive}', maxLines: 1, style: const TextStyle(fontSize: 11, color: Color(0xFFFFB070), height: 1.3)),
          const Spacer(),
          if (back != null) GoldButton(_menu != _Menu.main ? '← Назад' : '← Пред.', dense: true, onTap: back),
        ],
      ),
    );
  }

  /// Кнопки в два ряда: всё видно сразу, без прокрутки (главное меню).
  Widget _grid(List<Widget> items) {
    final per = math.max(4, (items.length / 2).ceil());
    Widget row(Iterable<Widget> r) => Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final w in r) Expanded(child: Padding(padding: const EdgeInsets.all(2), child: w)),
              for (var k = r.length; k < per; k++) const Expanded(child: SizedBox()),
            ],
          ),
        );
    return Expanded(child: Column(children: [row(items.take(per)), row(items.skip(per))]));
  }

  /// Длинный список (заклинания, приёмы, предметы): два ряда, прокрутка вбок.
  Widget _list(List<Widget> items, {double width = 172}) => Expanded(
        child: Scrollbar(
          controller: _cmdScroll,
          thumbVisibility: true,
          thickness: 3,
          child: GridView.count(
            controller: _cmdScroll,
            scrollDirection: Axis.horizontal,
            crossAxisCount: 2,
            mainAxisSpacing: 4,
            crossAxisSpacing: 4,
            childAspectRatio: 40 / width,
            padding: const EdgeInsets.only(bottom: 5),
            children: items,
          ),
        ),
      );

  /// На кнопке «Атака» — то, что в руках.
  static String _weaponIcon(Combatant m) {
    final w = m.sheet?.weapon;
    return w == null ? 'act_punch' : 'i_$w';
  }

  Widget _commandMenu(Battle b, Combatant m) {
    final sheet = m.sheet;
    late Widget body;
    switch (_menu) {
      case _Menu.main:
        final spells = sheet?.knownSpells ?? const <Spell>[];
        final techs = sheet?.knownTechniques ?? const <Technique>[];
        final sig = signatures[m.id];
        body = _grid([
          _Cmd('Атака', _weaponIcon(m), () => _pick(_Pending.attack())),
          _Cmd('Магия', 'sp_fire2', spells.isEmpty ? null : () => setState(() => _menu = _Menu.magic)),
          _Cmd('Меч', 'guard', techs.isEmpty ? null : () => setState(() => _menu = _Menu.sword)),
          if (m.isTwin && b.partnerOf(m) != null)
            _Cmd(b.canCombo(m) ? 'Комбо!' : 'Комбо ${b.twinLink}%', 'sp_light2',
                b.canCombo(m) ? () => setState(() => _menu = _Menu.combo) : null,
                hot: b.canCombo(m)),
          if (sig != null)
            _Cmd(b.canSignature(m) ? sig.name : '${sig.name} (${b.signatureWait(m)})', 'sp_luck',
                b.canSignature(m) ? () => _pickSig(sig) : null,
                hot: b.canSignature(m)),
          if (b.armorTurns > 0 && (m.sheet?.id == 'hero' || m.sheet?.id == 'rudeus'))
            _Cmd(m.cooldowns.containsKey('armor') ? 'Доспех ✓' : 'Доспех (${Battle.armorDrain}✦)', 'helmet',
                b.canArmor(m) ? () => _send(const ArmorCmd()) : null),
          _Cmd('Защита', 'sp_shield', () => _send(const DefendCmd())),
          _Cmd('Предметы', 'bag', b.battleItems.isEmpty ? null : () => setState(() => _menu = _Menu.items)),
          _Cmd(m.back ? 'Вперёд' : 'В тыл', m.back ? 'sp_upgrade' : 'sp_downgrade', () => _send(const RowCmd())),
          _Cmd('Бежать', 'boot', b.group.canFlee ? () => _send(const FleeCmd()) : null),
        ]);
      case _Menu.combo:
        body = _list([
          for (final cmb in twinCombos)
            _Tile(
              title: cmb.name,
              sub: cmb.allEnemies ? 'по всем врагам' : cmb.onAllies ? 'на весь отряд' : 'по одному врагу',
              color: Pal.gold,
              onTap: () => _pickCombo(cmb),
            ),
        ], width: 190);
      case _Menu.magic:
        // слабости, которые отряд уже знает, — такие заклинания подсвечены и стоят первыми
        final weak = {
          for (final e in b.enemies.where((e) => e.alive && e.enemy != null))
            ...b.visibleWeak(e, known: ctrl.state.bestiary.containsKey(e.enemy!.id)),
        };
        final all = sheet!.knownSpells;
        final schools = [for (final e in MagicElement.values) if (all.any((s) => s.element == e)) e];
        final list = all.where((s) => _school == null || s.element == _school).toList()
          ..sort((x, y) {
            int w(Spell s) => (weak.contains(s.element) && !s.onAllies ? 0 : 1);
            if (w(x) != w(y)) return w(x) - w(y);
            if (x.element != y.element) return x.element.index - y.element.index;
            return y.rank != x.rank ? y.rank - x.rank : y.power - x.power;
          });
        body = Expanded(
          child: Row(children: [
            SizedBox(
              width: 76,
              child: Wrap(spacing: 3, runSpacing: 3, children: [
                _schoolChip(null, 'Все'),
                for (final e in schools) _schoolChip(e, e.icon),
              ]),
            ),
            const SizedBox(width: 4),
            _list([
              for (final s in list)
                _Tile(
                  title: s.name,
                  icon: IconView(sheets: widget.sheets, icon: spellIcon(s.id), size: 26),
                  cost: '${b.costOf(m, s)}✦',
                  sub: '${_targetText(s)} · ${sheet.canSilent(s) ? '⚡ сразу' : 'в конце хода · ${silentProgress(sheet, s)}'}',
                  color: _elementColor(s.element),
                  hot: weak.contains(s.element) && !s.onAllies,
                  onTap: m.mp >= b.costOf(m, s) ? () => _pick(_Pending.spell(s)) : null,
                ),
            ], width: 214),
          ]),
        );
      case _Menu.sword:
        body = _list([
          for (final t in sheet!.knownTechniques)
            _Tile(
              title: t.name,
              icon: IconView(sheets: widget.sheets, icon: techIcon(t.id), size: 26),
              cost: (m.cooldowns[t.id] ?? 0) > 0 ? 'ждать ${m.cooldowns[t.id]! - 1}' : '',
              sub: '${t.styleTitle} · ${t.desc}',
              color: const Color(0xFFE0E4F0),
              onTap: (m.cooldowns[t.id] ?? 0) > 0 ? null : () => _pick(_Pending.tech(t)),
            ),
        ], width: 230);
      case _Menu.items:
        body = _list([
          for (final id in b.battleItems)
            _Tile(
              title: itemById[id]!.name,
              cost: '×${b.itemsLeft(id)}',
              sub: [
                if (itemById[id]!.hp > 0) '+${itemById[id]!.hp} ❤',
                if (itemById[id]!.mp > 0) '+${itemById[id]!.mp} ✦',
                if (itemById[id]!.hp <= 0 && itemById[id]!.mp <= 0) itemById[id]!.desc,
              ].join('  '),
              color: const Color(0xFF8AD07A),
              icon: ItemIcon(sheets: widget.sheets, item: itemById[id]!, size: 28),
              onTap: () => _pick(_Pending.item(id)),
            ),
        ]);
    }
    return _BattleSheets(
      sheets: widget.sheets,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [_who(b, m), const SizedBox(width: 6), body],
      ),
    );
  }

  Widget _schoolChip(MagicElement? e, String text) {
    final on = _school == e;
    return GestureDetector(
      onTap: () {
        if (_cmdScroll.hasClients) _cmdScroll.jumpTo(0);
        setState(() => _school = e);
      },
      child: Container(
        width: 36,
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? const Color(0xFF3A4470) : const Color(0xFF161C2E),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? Pal.gold : const Color(0xFF3A4060)),
        ),
        child: Text(text, style: const TextStyle(fontSize: 12)),
      ),
    );
  }

  static String _targetText(Spell s) => switch (s.target) {
        SpellTarget.allEnemies => 'по всем',
        SpellTarget.allAllies => 'весь отряд',
        SpellTarget.ally => 'один свой',
        SpellTarget.enemy => 'один',
      };

  static Color _elementColor(MagicElement e) => switch (e) {
        MagicElement.fire => const Color(0xFFFF8A4A),
        MagicElement.water => const Color(0xFF6AB0FF),
        MagicElement.wind => const Color(0xFF8AF0A8),
        MagicElement.earth => const Color(0xFFD0A870),
        MagicElement.heal => const Color(0xFFB8F07A),
      };
}

/// Кнопка главного меню боя: значок и подпись, на всю ячейку.
class _Cmd extends StatelessWidget {
  const _Cmd(this.text, this.icon, this.onTap, {this.hot = false});
  final String text;
  final String icon;
  final VoidCallback? onTap;

  /// Готовое комбо или умение — подсвечено.
  final bool hot;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Material(
      color: hot ? const Color(0xFF4A3A18) : (on ? Pal.panel2 : const Color(0xFF141826)),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: hot ? Pal.gold : (on ? Pal.goldDim : const Color(0xFF2A3048)), width: hot ? 1.6 : 1),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Opacity(opacity: on ? 1 : 0.4, child: IconView(sheets: _BattleSheets.of(context), icon: icon, size: 26)),
              const SizedBox(width: 6),
              Flexible(
                child: Text(text,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, height: 1.1, color: on ? Pal.text : Pal.dim)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Плитка заклинания, приёма или предмета: цветная полоска слева, название, цена, пояснение.
class _Tile extends StatelessWidget {
  const _Tile({required this.title, required this.sub, required this.color, required this.onTap, this.cost = '', this.hot = false, this.icon});
  final String title;
  final String sub;
  final String cost;
  final Color color;
  final bool hot;
  final Widget? icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final on = onTap != null;
    return Opacity(
      opacity: on ? 1 : 0.5,
      child: Material(
        color: hot ? const Color(0xFF2E3A28) : Pal.panel2,
        borderRadius: BorderRadius.circular(5),
        child: InkWell(
          borderRadius: BorderRadius.circular(5),
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(5),
              border: Border.all(color: hot ? const Color(0xFF9AE07A) : const Color(0xFF3A4468)),
            ),
            child: Row(children: [
              Container(width: 4, margin: const EdgeInsets.symmetric(vertical: 5, horizontal: 4), color: color),
              if (icon != null) Padding(padding: const EdgeInsets.only(right: 5), child: icon),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                        child: Text(title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12.5, height: 1.15, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                      ),
                      if (cost.isNotEmpty) Text(cost, style: const TextStyle(fontSize: 11, color: Pal.gold)),
                      const SizedBox(width: 5),
                    ]),
                    Text(hot ? 'слабость! $sub' : sub,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 10, height: 1.15, color: hot ? const Color(0xFFB8F0A0) : Pal.dim)),
                  ],
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

/// Атлас для кнопок команд — чтобы не передавать его в каждую.
class _BattleSheets extends InheritedWidget {
  const _BattleSheets({required this.sheets, required super.child});
  final SpriteSheets sheets;

  static SpriteSheets of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<_BattleSheets>()!.sheets;

  @override
  bool updateShouldNotify(_BattleSheets old) => old.sheets != sheets;
}
