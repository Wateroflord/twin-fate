/// Замер скорости на эмуляторе (сборка --profile с --dart-define=PERF=true): обходит самые тяжёлые места
/// и пишет в лог, сколько миллисекунд уходит на кадр. В обычной игре выключен.
library;

import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../core/battle_ai.dart';
import '../services/game_controller.dart';

class PerfPilot {
  PerfPilot(this.ctrl);
  final GameController ctrl;

  static const bool enabled = bool.fromEnvironment('PERF');

  final List<double> _ui = [], _gpu = [];

  Future<void> _wait(double s) => Future.delayed(Duration(milliseconds: (s * 1000).round()));

  static String _sum(List<double> v) {
    if (v.isEmpty) return '—';
    final s = [...v]..sort();
    String f(double x) => x.toStringAsFixed(1);
    return 'ср ${f(s.reduce((a, b) => a + b) / s.length)} · 90% ${f(s[(s.length * 0.9).floor().clamp(0, s.length - 1)])} · макс ${f(s.last)}';
  }

  /// Дать месту успокоиться, потом измерить несколько секунд.
  Future<void> _measure(String what, {double settle = 1.2, double s = 5, Offset walk = Offset.zero}) async {
    _ui.clear();
    _gpu.clear();
    await _wait(settle);
    final first = _ui.isEmpty ? 0.0 : _ui.reduce((a, b) => a > b ? a : b);
    _ui.clear();
    _gpu.clear();
    ctrl.joystick = walk;
    await _wait(s);
    ctrl.joystick = Offset.zero;
    debugPrint('SMOKE PERF $what | кадров ${_ui.length} за $s с | логика ${_sum(_ui)} | картинка ${_sum(_gpu)} | вход ${first.toStringAsFixed(1)} | ${ctrl.inGame ? '${ctrl.mode.name} ${ctrl.weatherHere()} карта-главы:${ctrl.chapterCard} подсказка:${ctrl.hint?.id} сообщений:${ctrl.toasts.value.length} время:${ctrl.state.clock ~/ 60}' : ''}');
  }

  void _skipTalk() {
    for (var i = 0; i < 400 && ctrl.mode == Mode.dialogue; i++) {
      final d = ctrl.dialogue;
      if (d == null) break;
      d.choices.isEmpty ? ctrl.advance() : ctrl.choose(d.choices.firstWhere((x) => x.enabled, orElse: () => d.choices.first).index);
    }
  }

  void _at(int chapter, String map, String point, {int hour = 12, List<String> party = const []}) {
    ctrl.devSetChapter(chapter);
    while (ctrl.state.hero.level < GameController.expectedLevel(chapter)) {
      ctrl.devLevelUp();
    }
    for (final p in party) {
      ctrl.joinParty(p);
    }
    if (party.isNotEmpty) ctrl.setActiveParty(['hero', 'rudeus', ...party].take(4).toList());
    ctrl.healParty();
    ctrl.state.clock = hour * 60;
    ctrl.teleport(map, point);
    _skipTalk();
    ctrl.closeChapterCard();
    ctrl.closeHint();
  }

  Future<void> run() async {
    SchedulerBinding.instance.addTimingsCallback((list) {
      for (final f in list) {
        _ui.add(f.buildDuration.inMicroseconds / 1000);
        _gpu.add(f.rasterDuration.inMicroseconds / 1000);
      }
    });
    try {
      await _measure('титул', settle: 2);
      ctrl.newGame('Тест', skipPrologue: true);
      await _measure('пролог: сцена');
      _skipTalk();
      await _measure('Буэна, дом');
      _at(3, 'buena', 'square');
      await _measure('Буэна, площадь', walk: const Offset(1, 0.2));
      _at(3, 'roa', 'square');
      await _measure('Роа, полдень, толпа', walk: const Offset(-1, 0.1));
      _at(3, 'roa', 'square', hour: 22);
      await _measure('Роа, ночь, фонари', walk: const Offset(-1, 0.1));
      _at(6, 'rikarisu', 'square', party: const ['eris', 'ruijerd']);
      await _measure('Рикарис', walk: const Offset(1, 0));
      ctrl.startBattleDev('lizards');
      await _measure('бой: выбор', settle: 3);
      ctrl.toggleAuto();
      await _measure('бой: авто', settle: 0.5, s: 12);
      ctrl.autoBattle = false;
      for (var i = 0; i < 60 && ctrl.mode == Mode.battle; i++) {
        if (ctrl.battlePhase == BattlePhase.choosing) {
          final b = ctrl.battle!, m = ctrl.currentMember;
          if (m != null) ctrl.command(const AutoBattle().choose(b, m));
        } else {
          ctrl.battleContinue();
        }
        await _wait(0.1);
      }
      _skipTalk();
      _at(9, 'rosenberg', 'entry', party: const ['sara']);
      await _measure('Розенберг, снег', walk: const Offset(1, 0));
      _at(10, 'sharia', 'entry', party: const ['fitz', 'zanoba']);
      await _measure('Шария', walk: const Offset(0, -1));
      ctrl.openMenu('hero');
      await _measure('меню: персонаж');
      ctrl.menuTab = 'map';
      ctrl.refresh();
      await _measure('меню: карта мира');
      ctrl.closeMenu();
      _at(12, 'lab_f1', 'entry', party: const ['roxy', 'eris']);
      await _measure('лабиринт', walk: const Offset(0, -1));
      _at(14, 'ars', 'entry', party: const ['eris', 'sylphie']);
      await _measure('Арс', walk: const Offset(0, -1));
      ctrl.startBattleDev('manatite_hydra');
      await _measure('бой: гидра', settle: 4);
      debugPrint('SMOKE DONE');
    } catch (e, st) {
      debugPrint('SMOKE FAIL $e\n$st');
    }
  }
}
