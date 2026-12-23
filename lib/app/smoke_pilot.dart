/// Автопилот для проверки на эмуляторе (сборка с --dart-define=SMOKE=true).
/// Сам проходит пролог, открывает меню, дерётся, сохраняет и загружает.
/// В обычной игре выключен.
library;

import 'dart:async';
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../core/battle.dart';
import '../core/magic.dart';
import '../core/world.dart';
import '../services/game_controller.dart';

class SmokePilot {
  SmokePilot(this.ctrl);
  final GameController ctrl;

  static const bool enabled = bool.fromEnvironment('SMOKE');

  bool _closing = false;

  Future<void> _wait(double s) {
    // заставки глав и карточки-подсказки показываем пару секунд и закрываем — дальше сценарий идёт как обычно
    if (!_closing && ctrl.inGame && (ctrl.chapterCard != null || (ctrl.hint != null && ctrl.mode == Mode.explore))) {
      _closing = true;
      _log(ctrl.chapterCard != null ? 'заставка главы ${ctrl.chapterCard}' : 'подсказка ${ctrl.hint?.title}');
      Future.delayed(const Duration(milliseconds: 3200), () {
        _closing = false;
        ctrl.closeChapterCard();
        if (ctrl.mode == Mode.explore) ctrl.closeHint();
      });
    }
    return Future.delayed(Duration(milliseconds: (s * 1000).round()));
  }

  void _log(String s) => debugPrint('SMOKE: $s');

  Future<void> _playDialogues({int max = 200, double pace = 0.7, List<String> prefer = const []}) async {
    for (var i = 0; i < max; i++) {
      if (ctrl.mode == Mode.battle) {
        await _fight();
        continue;
      }
      if (ctrl.mode != Mode.dialogue) return;
      final d = ctrl.dialogue;
      if (d == null) return;
      if (d.choices.isNotEmpty) {
        var c = d.choices.firstWhere((c) => c.enabled, orElse: () => d.choices.first);
        for (final p in prefer) {
          final m = d.choices.where((x) => x.enabled && x.text.contains(p));
          if (m.isNotEmpty) {
            c = m.first;
            break;
          }
        }
        _log('выбор: ${c.text}');
        ctrl.choose(c.index);
      } else {
        _log('${d.speaker ?? '—'}: ${d.text}');
        ctrl.advance();
      }
      await _wait(pace);
    }
  }

  Future<void> _fight({double logWait = 2.2, int maxSteps = 30}) async {
    for (var round = 0; round < maxSteps && ctrl.mode == Mode.battle; round++) {
      final b = ctrl.battle;
      if (b == null) break;
      if (ctrl.hint != null && round.isOdd) ctrl.closeHint();
      switch (ctrl.battlePhase) {
        case BattlePhase.choosing:
          final m = ctrl.currentMember;
          if (m == null) break;
          final target = b.enemies.firstWhere((e) => e.alive, orElse: () => b.enemies.first);
          if (b.canArmor(m)) {
            ctrl.command(const ArmorCmd());
            break;
          }
          if (b.canCombo(m)) {
            ctrl.command(ComboCmd(b.enemies.where((e) => e.alive).length > 1 ? 'blade_storm' : 'stone_cannon', target.key));
            break;
          }
          if (b.canSignature(m)) {
            ctrl.command(SignatureCmd(target.key));
            break;
          }
          final spells = m.sheet?.knownSpells.where((s) => !s.onAllies && m.mp >= b.costOf(m, s)).toList() ?? const [];
          if (spells.isNotEmpty && round.isOdd) {
            final s = spells.first;
            ctrl.command(SpellCmd(s.id, target.key, silent: m.sheet!.canSilent(s)));
          } else {
            ctrl.command(AttackCmd(target.key));
          }
        case BattlePhase.log:
          _log('бой: ${ctrl.roundLog.join(' | ')}');
          await _wait(logWait); // дать анимации раунда проиграться для скриншотов
          ctrl.battleContinue();
        case BattlePhase.result:
          _log('итог: ${ctrl.resultLines.join(' | ')}');
          await _wait(1.5);
          ctrl.battleContinue();
      }
      await _wait(0.9);
    }
  }

  Future<void> _walk(Offset dir, double seconds) async {
    ctrl.joystick = dir;
    await _wait(seconds);
    ctrl.joystick = Offset.zero;
  }

  /// Поход к цели кнопкой «Идти»: сколько дошёл и чем кончилось.
  Future<void> _autoGoal(double seconds) async {
    _log('идти: ${ctrl.state.mapId} ${ctrl.state.x.round()},${ctrl.state.y.round()} → ${ctrl.goalView?.text}');
    ctrl.autoGoal.value = true;
    for (var t = 0.0; t < seconds && ctrl.autoGoal.value && ctrl.mode == Mode.explore; t += 1) {
      await _wait(1);
    }
    _log('пришёл: ${ctrl.state.mapId} ${ctrl.state.x.round()},${ctrl.state.y.round()} ${ctrl.mode.name} авто=${ctrl.autoGoal.value}');
    ctrl.autoGoal.value = false;
  }

  Future<void> run() async {
    try {
      _log('старт');
      await _wait(5);
      ctrl.newGame('Тест');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      _log('пролог пройден, карта ${ctrl.state.mapId}, глава ${ctrl.state.chapter}');
      await _wait(2);
      await _walk(const Offset(1, 0), 1.2);
      await _walk(const Offset(0, 1), 1.0);
      await _wait(1);
      ctrl.openMenu('hero');
      await _wait(2.5);
      ctrl.menuTab = 'magic';
      ctrl.refresh();
      await _wait(2.5);
      ctrl.closeMenu();

      ctrl.devSetChapter(2);
      ctrl.devTeleport('buena');
      await _wait(3);
      await _walk(const Offset(1, 0.3), 2);
      await _wait(1);
      ctrl.startBattleDev('wolves2');
      await _wait(2);
      await _fight();
      await _wait(2);
      // первая охота с Полом и авто-бой
      ctrl.playScene('first_hunt');
      await _wait(1);
      await _playDialogues(pace: 0.5, prefer: const ['Мы готовы', 'Бежать на крик', 'Какая разница']);
      await _wait(1);
      ctrl.healParty();
      ctrl.startBattleDev('boar_wolf');
      await _wait(1.5);
      ctrl.toggleAuto();
      for (var i = 0; i < 25 && ctrl.mode == Mode.battle && ctrl.battlePhase != BattlePhase.result; i++) {
        await _wait(1);
      }
      _log('авто-бой: ${ctrl.battlePhase.name}, раунд ${ctrl.battle?.round}');
      if (ctrl.battlePhase == BattlePhase.log) ctrl.battleContinue();
      await _wait(1);
      if (ctrl.mode == Mode.battle) await _fight();
      ctrl.autoBattle = false;
      ctrl.quickHeal();
      await _wait(1.5);
      // уроки детства, спарринг с Полом, блёстки и клад
      ctrl.openLesson('mana', 'ch1_1');
      ctrl.mode = Mode.lesson;
      ctrl.refresh();
      await _wait(3);
      ctrl.finishLesson(8);
      await _playDialogues(pace: 0.5);
      ctrl.openFamilyGame('spar', 'paul_kid');
      ctrl.mode = Mode.spar;
      ctrl.refresh();
      await _wait(3);
      ctrl.finishSpar(8);
      await _playDialogues(pace: 0.5);
      ctrl.teleport('buena', 'square');
      await _wait(1);
      for (final p in [...ctrl.finds]) {
        if (p == null) continue;
        ctrl.state.x = p[0] * 16.0 - 20;
        ctrl.state.y = p[1] * 16.0 + 12;
        await _wait(1.5);
        ctrl.stepOnFind(p[0], p[1]);
        await _wait(1);
      }
      _log('блёсток: ${ctrl.state.flagValue('finds')}');
      ctrl.equipBest();
      for (final tab in ['quests', 'story', 'codex', 'map', 'rel', 'magic', 'items']) {
        ctrl.openMenu(tab);
        await _wait(2.5);
      }
      ctrl.closeMenu();
      // времена года
      for (final m in [10, 1]) {
        while (ctrl.state.monthOfYear != m) {
          ctrl.state.day++;
        }
        ctrl.teleport('buena', 'square');
        await _wait(3.5);
      }

      ctrl.devSetChapter(3);
      ctrl.state.setFlag('guild_member');
      ctrl.devTeleport('guild');
      await _wait(3);
      ctrl.interactObject(ctrl.mapDef.objects.firstWhere((o) => o.kind == ObjKind.board));
      ctrl.refresh();
      await _wait(3);
      ctrl.closePanel();
      ctrl.devTeleport('roa');
      await _wait(3);
      ctrl.devTeleport('forest');
      await _wait(3);

      // глава 4: поместье, ночь в городе, шахта, кузница, рыбалка, босс
      ctrl.devSetChapter(4);
      ctrl.devTeleport('manor');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _wait(2);
      ctrl.state.clock = 22 * 60;
      ctrl.teleport('roa', 'manor_front');
      await _wait(5);
      ctrl.teleport('mine', 'entry');
      await _wait(1);
      await _walk(const Offset(0, -1), 1.5);
      await _wait(2);
      ctrl.state.money = 3000;
      ctrl.state.addItem('ore_iron', 6);
      ctrl.openForge();
      ctrl.mode = Mode.forge;
      ctrl.refresh();
      await _wait(3);
      ctrl.closePanel();
      ctrl.state.clock = 13 * 60;
      ctrl.state.addItem('rod');
      ctrl.teleport('buena', 'fish_river');
      await _wait(2);
      final spot = ctrl.mapDef.objects.firstWhere((o) => o.kind == ObjKind.fishing);
      ctrl.startFishing(spot);
      await _wait(3);
      ctrl.finishFishing(2, 1);
      await _wait(1);
      ctrl.openMenu('perks');
      await _wait(2.5);
      ctrl.closeMenu();
      ctrl.godMode = true;
      ctrl.devLearnAll();
      ctrl.startBattleDev('cyclops');
      await _wait(2);
      await _fight(logWait: 1.2, maxSteps: 200);
      ctrl.godMode = false;
      await _wait(1);
      ctrl.openMenu('beasts');
      await _wait(2.5);
      ctrl.closeMenu();
      ctrl.playScene('eris_birthday');
      await _wait(1);
      await _playDialogues(pace: 0.5);

      // глава 5: катастрофа, пустошь, Рикарис, карты, руины
      ctrl.playScene('calamity');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _wait(2);
      ctrl.devSetChapter(5);
      ctrl.teleport('rikarisu', 'entry');
      await _wait(1);
      await _walk(const Offset(1, 0), 2);
      await _wait(2);
      ctrl.teleport('rik_inn', 'entry');
      await _wait(1);
      ctrl.openCards();
      ctrl.mode = Mode.cards;
      ctrl.refresh();
      await _wait(3);
      ctrl.closePanel();
      ctrl.state.addItem('fish', 2);
      ctrl.state.addItem('herb', 2);
      ctrl.openCooking();
      ctrl.mode = Mode.cooking;
      ctrl.refresh();
      await _wait(3);
      ctrl.closePanel();
      ctrl.teleport('ruins', 'entry');
      await _wait(3);
      ctrl.godMode = true;
      ctrl.startBattleDev('ruin_guardian');
      await _wait(2);
      await _fight(logWait: 1.0, maxSteps: 250);
      ctrl.godMode = false;
      await _wait(1);
      ctrl.teleport('wasteland', 'arrival');
      await _wait(3);

      // глава 6: пустыня, порт, заказ дня, карта мира, достижения, питомец, корабль и кракен
      ctrl.devSetChapter(6);
      ctrl.adoptPet('hyena');
      ctrl.teleport('desert', 'caravan');
      await _wait(1);
      await _walk(const Offset(1, 0), 2);
      await _wait(2);
      ctrl.state.clock = 19 * 60;
      ctrl.teleport('wind_port', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(1, 0.2), 2.5);
      await _wait(2);
      ctrl.teleport('port_inn', 'entry');
      await _wait(1);
      ctrl.interactObject(ctrl.mapDef.objects.firstWhere((o) => o.kind == ObjKind.board));
      ctrl.refresh();
      await _wait(3);
      ctrl.closePanel();
      ctrl.openMenu('map');
      for (final tab in ['map', 'ach', 'pet', 'items']) {
        ctrl.menuTab = tab;
        ctrl.refresh();
        await _wait(2.5);
      }
      ctrl.closeMenu();
      ctrl.state.setFlag('customs_bribed');
      ctrl.state.clock = 12 * 60;
      ctrl.teleport('ship', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(1, 0), 1.5);
      await _wait(2);
      ctrl.godMode = true;
      ctrl.startBattleDev('kraken');
      await _wait(2);
      await _fight(logWait: 1.0, maxSteps: 250);
      ctrl.godMode = false;
      await _wait(1);
      await _playDialogues(pace: 0.4);

      // глава 7: Зант, Великий лес в дождь, Дольдиа, логово, Миллишион, Пол
      ctrl.devSetChapter(7);
      ctrl.state.clock = 11 * 60;
      ctrl.teleport('zant', 'dock');
      await _wait(1);
      await _walk(const Offset(0, -1), 2);
      await _wait(1.5);
      ctrl.teleport('great_forest', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(-0.3, -1), 2.5);
      await _wait(2);
      ctrl.state.setFlag('doldia_ok');
      ctrl.state.setFlag('doldia_welcomed');
      ctrl.state.setFlag('beat_doldia_welcome');
      ctrl.teleport('doldia', 'entry');
      await _wait(1);
      await _walk(const Offset(0, -1), 2.5);
      await _wait(2);
      ctrl.playScene('doldia_gyes');
      await _wait(1.5);
      await _playDialogues(pace: 0.5);
      ctrl.teleport('slaver_den', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _wait(2);
      ctrl.godMode = true;
      ctrl.startBattleDev('slaver_boss');
      await _wait(2.5);
      await _fight(logWait: 1.0, maxSteps: 250);
      ctrl.godMode = false;
      await _wait(1);
      ctrl.state.setFlag('doldia_done');
      ctrl.teleport('millishion', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(0, -1), 2.5);
      await _wait(2);
      ctrl.state.setFlag('paul_lead');
      ctrl.teleport('millis_tavern', 'entry');
      await _wait(1.5);
      ctrl.playScene('paul_meet');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      await _wait(1);
      ctrl.openMenu('rel');
      await _wait(2.5);
      ctrl.closeMenu();

      // глава 8 и новые системы: Красная Челюсть, Орстед, Фиттоа, коллекции, лук, дом
      ctrl.devSetChapter(8);
      ctrl.state.clock = 16 * 60;
      ctrl.teleport('red_jaw', 'entry');
      await _wait(1.5);
      await _walk(const Offset(0, -1), 2.5);
      await _wait(1.5);
      ctrl.onTrigger(ctrl.mapDef.triggers.firstWhere((t) => t.scene == 'orsted_meet'));
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _wait(1);
      ctrl.teleport('fittoa_ruins', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(0, -1), 2);
      await _wait(2);
      ctrl.openMenu('col');
      await _wait(2.5);
      ctrl.closeMenu();
      ctrl.openContest('archery');
      ctrl.mode = Mode.contest;
      ctrl.refresh();
      await _wait(2);
      ctrl.finishContest(40);
      ctrl.state.setFlag('house_owned');
      ctrl.state.setFlag('house_bed');
      ctrl.state.setFlag('house_garden');
      ctrl.teleport('house_millis', 'entry');
      await _wait(3);

      // глава 9: метель на северной дороге, бой со снежными волками, Розенберг ночью,
      // «Ответная стрела», доска розыска, алхимия, снежки и санки, ледяная пещера, письмо из Раноа
      ctrl.devSetChapter(9);
      for (var i = 0; i < 6; i++) {
        ctrl.devLevelUp();
      }
      for (final m in List.of(ctrl.state.party)) {
        ctrl.autoAllocate(m);
      }
      // день с метелью на северной дороге (погода зависит от дня)
      while ((ctrl.state.day * 7 + 'north_road'.length) % 3 == 0) {
        ctrl.state.day++;
      }
      ctrl.state.clock = 13 * 60;
      ctrl.teleport('north_road', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(0, -1), 3);
      await _wait(4);
      ctrl.godMode = true;
      ctrl.startBattleDev('snow_wolves');
      await _wait(2.5);
      await _fight(logWait: 1.2, maxSteps: 60);
      ctrl.godMode = false;
      await _wait(1);
      await _playDialogues(pace: 0.4);
      // ясная ночь в Розенберге — северное сияние
      while ((ctrl.state.day * 7 + 'rosenberg'.length) % 3 != 0) {
        ctrl.state.day++;
      }
      ctrl.state.clock = 22 * 60;
      ctrl.teleport('rosenberg', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(0, -1), 2.5);
      await _wait(2.5);
      ctrl.state.clock = 13 * 60;
      ctrl.teleport('rosen_guild', 'entry');
      await _wait(1);
      ctrl.playScene('counter_arrow_meet');
      await _wait(1.5);
      await _playDialogues(pace: 0.5);
      await _wait(1);
      ctrl.interactObject(ctrl.mapDef.objects.firstWhere((o) => o.kind == ObjKind.board));
      ctrl.refresh();
      await _wait(3);
      ctrl.closePanel();
      ctrl.state.setFlag('alchemy_learned');
      ctrl.state.addItem('herb', 8);
      ctrl.openAlchemy();
      ctrl.mode = Mode.alchemy;
      ctrl.refresh();
      await _wait(2.5);
      ctrl.closePanel();
      for (final kind in ['snowball', 'sled']) {
        ctrl.openContest(kind);
        ctrl.mode = Mode.contest;
        ctrl.refresh();
        await _wait(3);
        ctrl.finishContest(7);
        await _wait(1);
      }
      ctrl.teleport('ice_cave', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(0, -1), 2);
      await _wait(2);
      ctrl.joinParty('sara');
      ctrl.joinParty('suzanne');
      ctrl.godMode = true;
      // если бой затянется — добить духа, чтобы автопилот шёл дальше
      final hurry = Timer(const Duration(seconds: 45), () {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.hp = 1;
        }
      });
      ctrl.playScene('ice_boss');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      hurry.cancel();
      ctrl.godMode = false;
      await _wait(1);
      ctrl.teleport('rosen_inn', 'entry');
      await _wait(1);
      ctrl.playScene('ranoa_letter');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _wait(1);
      ctrl.openMenu('rel');
      await _wait(2.5);
      ctrl.menuTab = 'pet';
      ctrl.refresh();
      await _wait(2);
      ctrl.closeMenu();

      // глава 10: Раноа — город, университет, урок, экзамен, общежитие, библиотека, турнир, тайна Фитца
      ctrl.devSetChapter(10);
      for (var i = 0; i < 3; i++) {
        ctrl.devLevelUp();
      }
      for (final m in List.of(ctrl.state.party)) {
        ctrl.autoAllocate(m);
      }
      ctrl.state.clock = 10 * 60;
      ctrl.teleport('sharia', 'entry');
      await _wait(1);
      await _walk(const Offset(0, -1), 3);
      await _wait(2.5);
      ctrl.teleport('uni_hall', 'entry');
      await _wait(1);
      ctrl.playScene('jinas_enroll');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _wait(1);
      ctrl.playScene('uni_lesson');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      if (ctrl.mode == Mode.lesson) {
        await _wait(4);
        ctrl.finishLesson(8);
      }
      await _wait(1.5);
      ctrl.openLesson('runes', 'lang');
      ctrl.applyPending();
      await _wait(4);
      ctrl.finishLesson(6);
      await _wait(1);
      ctrl.teleport('dorm', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _walk(const Offset(0, -1), 1.5);
      await _wait(2);
      ctrl.playScene('zanoba_meet');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.teleport('uni_library', 'entry');
      await _wait(1);
      ctrl.playScene('nanahoshi_meet');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.state.clock = 15 * 60;
      ctrl.teleport('sharia', 'uni_gate');
      await _wait(1);
      await _walk(const Offset(0.4, -1), 2.5);
      await _wait(3);
      ctrl.godMode = true;
      ctrl.playScene('linia_bully');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.godMode = false;
      await _wait(1);
      ctrl.state.clock = 21 * 60;
      ctrl.playScene('fitz_reveal');
      await _wait(1);
      await _playDialogues(pace: 0.8);
      await _wait(1);
      ctrl.openMenu('rel');
      await _wait(2.5);
      ctrl.closeMenu();

      // глава 11: резерв, новые уроки, Лапан, лабиринт (круги, плиты, шипы, туман), гидра; погода
      ctrl.devSetChapter(11);
      for (final id in ['paul', 'roxy', 'talhand']) {
        ctrl.joinParty(id);
      }
      for (var i = 0; i < 3; i++) {
        ctrl.devLevelUp();
      }
      for (final m in [...ctrl.state.party, ...ctrl.state.reserve]) {
        ctrl.autoAllocate(m);
      }
      ctrl.openMenu('team');
      await _wait(2.5);
      ctrl.closeMenu();
      for (final (kind, subj, wait) in const [('needle', 'fire', 3.5), ('catch', 'wind', 4.0), ('rhythm', 'heal', 3.5)]) {
        ctrl.openLesson(kind, subj);
        ctrl.applyPending();
        await _wait(wait);
        ctrl.finishLesson(7);
        await _wait(0.8);
      }
      ctrl.forceWeather = 'storm';
      ctrl.state.clock = 16 * 60;
      ctrl.teleport('sharia', 'entry');
      await _wait(1);
      await _walk(const Offset(0, -1), 2);
      await _wait(3);
      ctrl.forceWeather = null;
      ctrl.state.clock = 12 * 60;
      ctrl.teleport('rapan', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(-1, 0), 2.5);
      await _wait(2);
      ctrl.teleport('rapan_tavern', 'entry');
      await _wait(1);
      ctrl.playScene('paul_reunion');
      await _wait(1);
      await _playDialogues(pace: 0.9);
      ctrl.forceWeather = 'fog';
      ctrl.state.clock = 7 * 60;
      ctrl.teleport('begaritt_dunes', 'entry');
      await _wait(1);
      await _walk(const Offset(1, 0), 2.5);
      await _wait(2);
      ctrl.forceWeather = null;
      ctrl.teleport('lab_f1', 'entry');
      await _wait(1);
      await _playDialogues(pace: 0.4);
      await _walk(const Offset(0, -1), 2);
      await _wait(2);
      ctrl.teleport('lab_f1', 'pad_c1_out');
      await _wait(1);
      await _walk(const Offset(-1, 0), 1.5);
      await _wait(2.5);
      ctrl.teleport('lab_f2', 'from_f1');
      await _wait(1);
      await _walk(const Offset(0, -1), 3);
      await _wait(2.5);
      ctrl.teleport(GameController.deepFloors.first, 'entry');
      await _wait(2.5);
      ctrl.state.setFlag('hydra_lore');
      ctrl.state.addItem('manatite_breaker');
      ctrl.teleport('lab_hydra', 'entry');
      await _wait(1.5);
      ctrl.godMode = true;
      final hurry2 = Timer(const Duration(seconds: 40), () {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.hp = 1;
        }
      });
      ctrl.playScene('hydra_fight');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      hurry2.cancel();
      ctrl.godMode = false;
      await _wait(2);

      // глава 12: дом, семья, огород, ужин, спарринг, шашки, гость из будущего
      ctrl.devSetChapter(12);
      ctrl.state.setFlag('ghost_house_bought');
      ctrl.state.setFlag('house_cleared');
      ctrl.state.homeMap = 'family_home';
      ctrl.state.homePoint = 'beds';
      ctrl.state.clock = 18 * 60;
      ctrl.teleport('sharia', 'ghost_front');
      await _wait(1);
      await _walk(const Offset(0, -1), 1);
      await _wait(1.5);
      ctrl.teleport('family_home', 'entry');
      await _wait(1);
      await _walk(const Offset(0, -1), 2);
      await _wait(2);
      ctrl.playScene('norn_home_talk');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.state.addItem('pumpkin_pie', 2);
      ctrl.playScene('family_dinner');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      await _wait(1);
      ctrl.state.addItem('seed_carrot', 3);
      ctrl.state.setFlag('plot0_seed', 2);
      ctrl.state.setFlag('plot0_day', ctrl.state.day - 2);
      ctrl.state.setFlag('plot1_seed', 3);
      ctrl.state.setFlag('plot1_day', ctrl.state.day - 1);
      ctrl.state.setFlag('paul_died');
      ctrl.state.clock = 11 * 60;
      ctrl.teleport('family_yard', 'entry');
      await _wait(1);
      await _walk(const Offset(-1, 0.4), 2);
      await _wait(2.5);
      ctrl.openFamilyGame('spar', 'paul');
      ctrl.applyPending();
      await _wait(4);
      ctrl.finishSpar(7);
      await _wait(1);
      ctrl.openFamilyGame('checkers', 'aisha');
      ctrl.applyPending();
      await _wait(3);
      ctrl.finishCheckers(true);
      await _wait(1);
      ctrl.playScene('paul_grave');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      ctrl.teleport('family_home', 'entry');
      await _wait(1);
      ctrl.playScene('ch12_end');
      await _wait(1);
      await _playDialogues(pace: 0.7);
      await _wait(1);

      // глава 13: дневник и сон, мастерская и доспех, Орстед, Эрис, задания; жизнь дома
      _log('глава 13');
      for (final f in ['sisters_ok', 'norn_ok', 'zenith_care', 'paul_farewell', 'ch12_done']) {
        ctrl.state.setFlag(f);
      }
      ctrl.state.setFlag('beat_ch12_end');
      ctrl.state.setFlag('beat_ch13_start');
      ctrl.teleport('family_home', 'entry');
      await _wait(1);
      ctrl.playScene('ch13_start');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.state.addItem('manatite_shard', 3);
      ctrl.teleport('family_basement', 'entry');
      await _wait(1.5);
      ctrl.playScene('workshop');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.applyPending();
      await _wait(3);
      ctrl.finishArmor(11);
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.teleport('sharia_woods', 'entry');
      await _wait(1);
      await _walk(const Offset(1, 0), 3);
      await _wait(1.5);
      ctrl.godMode = true;
      ctrl.playScene('orsted13_fight');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      ctrl.teleport('orsted_office', 'entry');
      await _wait(1.5);
      ctrl.playScene('orsted_mentor');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.state.clock = 21 * 60;
      ctrl.teleport('sharia', 'apostle_spot');
      await _wait(1.5);
      final hurry3 = Timer.periodic(const Duration(seconds: 12), (_) {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.hp = 1;
        }
      });
      ctrl.playScene('apostle_trader');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      for (var k = 0; k < 2; k++) {
        ctrl.playScene('orsted_mentor');
        await _wait(1);
        await _playDialogues(pace: 0.4);
      }
      ctrl.playScene('golem_test');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      for (var k = 0; k < 2; k++) {
        ctrl.playScene('orsted_mentor');
        await _wait(1);
        await _playDialogues(pace: 0.4);
      }
      ctrl.playScene('ariel13');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      hurry3.cancel();
      ctrl.godMode = false;
      ctrl.playScene('ch13_end');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      // дом: гость, утреннее событие, Зенит
      ctrl.state.clock = 12 * 60;
      ctrl.teleport('family_home', 'entry');
      await _wait(1.5);
      ctrl.playScene('guest_orsted');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.playScene('hev_kitten');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      ctrl.state.setFlag('zen_visits', 1);
      ctrl.playScene('zenith_home');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      _log('глава 13 ок: ${ctrl.state.flag('ch13_done')}');

      // новые механики: путь героя, комбо, умения, ряды, элиты, башня, тайники, дорога, болтовня
      _log('механики');
      ctrl.state.hero.perks.removeWhere((p) => p.startsWith('class'));
      ctrl.state.flags.remove('class_prompted');
      ctrl.playScene('class_choice');
      await _wait(1.5);
      await _playDialogues(pace: 0.8);
      _log('путь героя: ${ctrl.state.hero.heroClass}');
      for (final id in const ['eris', 'roxy']) {
        if (!ctrl.state.party.contains(id) && !ctrl.state.reserve.contains(id)) ctrl.joinParty(id);
      }
      ctrl.setActiveParty(['hero', 'rudeus', 'eris', 'roxy']);
      ctrl.setRow('roxy', true);
      ctrl.openMenu('team');
      await _wait(3);
      ctrl.menuTab = 'hero';
      ctrl.refresh();
      await _wait(2.5);
      ctrl.menuTab = 'quests';
      ctrl.refresh();
      await _wait(2.5);
      ctrl.closeMenu();
      ctrl.godMode = true;
      ctrl.startBattleDev('tower_mix', elite: true);
      ctrl.battle?.twinLink = 90;
      await _wait(2);
      await _fight(logWait: 2.6, maxSteps: 40);
      ctrl.godMode = false;
      await _playDialogues(pace: 0.5);
      // башня
      ctrl.state.setFlag('tower_seen');
      ctrl.teleport('sharia_woods', 'from_tower');
      await _wait(1.5);
      final towerWarp = ctrl.mapDef.warps.firstWhere((w) => w.at == 'tower_path_zone');
      ctrl.banter.clear();
      ctrl.onWarp(towerWarp);
      await _wait(5);
      _log('башня: ${ctrl.state.mapId}, болтовня: ${ctrl.banter.length}');
      for (final el in const ['fire', 'water', 'wind']) {
        ctrl.runePress('f1', el);
        await _wait(1.2);
      }
      _log('печать снята: ${ctrl.state.flag('tower_f1_open')}');
      await _walk(const Offset(0, -1), 2);
      await _wait(1);
      ctrl.interactObject(ctrl.mapDef.objects.firstWhere((o) => o.id == 'secret_t1'));
      await _wait(2);
      _log('тайников: ${ctrl.state.flagValue('secrets_found')}');
      ctrl.teleport('tower_top', 'entry');
      await _wait(1.5);
      await _walk(const Offset(0, -1), 2);
      await _wait(1);
      ctrl.godMode = true;
      final hurry4 = Timer.periodic(const Duration(seconds: 15), (_) {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.hp = 1;
        }
      });
      if (ctrl.mode != Mode.dialogue && ctrl.mode != Mode.battle) ctrl.playScene('archmage_fight');
      await _wait(1);
      await _playDialogues(pace: 0.5);
      hurry4.cancel();
      ctrl.godMode = false;
      _log('архимаг: ${ctrl.state.flag('archmage_done')}');
      await _wait(2);
      // дорога
      ctrl.playScene('wander_merchant');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      ctrl.applyPending();
      await _wait(3);
      ctrl.closePanel();
      ctrl.playScene('road_traveler');
      await _wait(1);
      await _playDialogues(pace: 0.6);
      _log('механики ок');

      // в гостях: дома разных городов, знакомство и книга на полке
      for (final id in const ['home_buena_house4', 'home_rikarisu_house1', 'home_rapan_house4', 'home_ars_notos']) {
        ctrl.teleport(id, 'entry');
        await _wait(1.5);
        await _playDialogues(pace: 0.4);
        ctrl.interactNpc(ctrl.mapDef.npcs.first);
        await _wait(1.5);
        await _playDialogues(pace: 0.5);
        await _walk(const Offset(0, -1), 1);
      }
      ctrl.setLook(2);
      ctrl.onWarp(ctrl.mapDef.warps.first);
      await _wait(2);
      _log('в гостях: ${ctrl.state.mapId}');
      ctrl.setLook(0);

      // глава 14: Асура
      _log('глава 14');
      ctrl.hintQueue.clear();
      ctrl.devSetChapter(14);
      ctrl.godMode = true;
      ctrl.state.money = 30000;
      final hurry5 = Timer.periodic(const Duration(seconds: 12), (_) {
        final b = ctrl.battle;
        if (b == null || b.group.survive > 0) return;
        for (final e in b.enemies) {
          e.hp = 1;
        }
      });
      ctrl.teleport('family_home', 'entry');
      await _wait(1.5);
      ctrl.playScene('ch14_start');
      await _playDialogues(pace: 0.6);
      ctrl.teleport('sharia', 'entry');
      await _wait(1);
      ctrl.playScene('ariel14_plan');
      await _playDialogues(pace: 0.5);
      ctrl.teleport('sharia_woods', 'circle_front');
      await _wait(2);
      ctrl.playScene('sky_circle');
      await _playDialogues(pace: 0.5);
      await _wait(2.5);
      await _playDialogues(pace: 0.6);
      _log('крепость: ${ctrl.state.mapId}');
      await _walk(const Offset(0, -1), 2);
      ctrl.playScene('perugius14');
      await _playDialogues(pace: 0.5);
      _log('Перугиус: ${ctrl.state.flagValue('perugius_favor')}');
      ctrl.playScene('sky_circle');
      await _playDialogues(pace: 0.5);
      await _wait(2);
      await _playDialogues(pace: 0.6);
      _log('тракт: ${ctrl.state.mapId}');
      await _walk(const Offset(1, 0), 2.5);
      ctrl.playScene('road_ambush14');
      await _playDialogues(pace: 0.5);
      _log('засада: ${ctrl.state.flag('ambush14_done')}');
      ctrl.playScene('ars_arrival');
      ctrl.teleport('ars', 'entry');
      await _wait(2);
      await _playDialogues(pace: 0.5);
      await _walk(const Offset(0, -1), 3);
      _log('Арс: ${ctrl.state.flag('ars_arrived')}');
      for (final id in const ['luke14', 'noble14_a', 'noble14_b', 'noble14_c']) {
        ctrl.playScene(id);
        await _playDialogues(pace: 0.45);
      }
      ctrl.playScene('darius_door');
      await _playDialogues(pace: 0.5);
      await _wait(2);
      ctrl.playScene('ledger14');
      await _playDialogues(pace: 0.5);
      _log('гроссбух: ${ctrl.state.flag('ledger_done')}, знать: ${ctrl.state.flagValue('nobles_tried')}');
      ctrl.teleport('ars_palace', 'entry');
      await _wait(2);
      ctrl.playScene('ariel14_room');
      await _playDialogues(max: 400, pace: 0.5);
      hurry5.cancel();
      _log('глава 14 ок: ${ctrl.state.flag('ch14_done')}');

      // новое в сборке 13: галерея, руны, дом, катакомбы, погода, скорость ×3, рассказ Эрис
      ctrl.openMenu('gallery');
      await _wait(3.5);
      ctrl.menuTab = 'quests';
      ctrl.refresh();
      await _wait(3);
      ctrl.closeMenu();
      ctrl.state.addItem('elite_core', 2);
      ctrl.openForge();
      await _wait(3);
      ctrl.closePanel();
      ctrl.teleport('family_home', 'entry');
      await _wait(1);
      ctrl.playScene('home_upgrades');
      await _wait(3);
      await _playDialogues(max: 4, pace: 0.6);
      // меню улучшений возвращается к себе — дочитать реплику и закрыть его «Не сейчас»
      for (var i = 0; i < 6 && ctrl.mode == Mode.dialogue; i++) {
        final dh = ctrl.dialogue;
        if (dh == null) break;
        if (dh.choices.isEmpty) {
          ctrl.advance();
        } else {
          final close = dh.choices.where((c) => c.text == 'Не сейчас').firstOrNull;
          ctrl.choose((close ?? dh.choices.last).index);
        }
        await _wait(0.4);
      }
      await _wait(1);
      ctrl.state.setFlag('beat_ars_arrival');
      ctrl.teleport('catacombs_f1', 'entry');
      await _wait(2.5);
      await _walk(const Offset(0, -1), 2);
      ctrl.forceWeather = 'rain';
      ctrl.settings.battleSpeed = 3;
      final hurry6 = Timer.periodic(const Duration(seconds: 14), (_) {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.hp = 1;
        }
      });
      ctrl.startBattleDev('legend_lich');
      await _wait(2);
      await _fight(logWait: 2.0, maxSteps: 40);
      ctrl.forceWeather = null;
      ctrl.settings.battleSpeed = 1;
      await _playDialogues(pace: 0.5);
      await _wait(2.5);
      ctrl.state.setFlag('orsted13_done');
      ctrl.playScene('interlude_eris');
      await _wait(1);
      _log('рассказ Эрис начат: ${ctrl.mode}');
      await _playDialogues(max: 300, pace: 0.5);
      hurry6.cancel();
      ctrl.godMode = false;
      _log('рассказ Эрис: ${ctrl.state.flag('interlude_eris_done')}');

      // глава 15: Демонический континент
      _log('глава 15');
      ctrl.hintQueue.clear();
      ctrl.devSetChapter(15);
      ctrl.godMode = true;
      final hurry7 = Timer.periodic(const Duration(seconds: 12), (_) {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.hp = 1;
        }
      });
      ctrl.teleport('orsted_office', 'entry');
      await _wait(1.5);
      ctrl.playScene('orsted15');
      await _playDialogues(pace: 0.5);
      ctrl.teleport('sharia_woods', 'circle_front');
      await _wait(1.5);
      ctrl.playScene('sky_circle');
      await _playDialogues(pace: 0.5, prefer: ['Демонический']);
      await _wait(2.5);
      await _playDialogues(pace: 0.5);
      _log('Рикарис: ${ctrl.state.mapId}');
      ctrl.state.addItem('meat');
      ctrl.playScene('kishirika15');
      await _playDialogues(pace: 0.45, prefer: ['Накормить', 'Идём вместе']);
      _log('Бадигади: ${ctrl.state.characters.containsKey('badigadi')}');
      ctrl.playScene('caravan15');
      await _playDialogues(pace: 0.5, prefer: ['В Некросс']);
      await _wait(2.5);
      await _playDialogues(pace: 0.5);
      await _walk(const Offset(0, -1), 2);
      ctrl.playScene('necross_gate');
      await _playDialogues(pace: 0.5, prefer: ['Мы готовы']);
      ctrl.teleport('necross_hall', 'entry');
      await _wait(2);
      ctrl.playScene('atofe15');
      await _playDialogues(max: 300, pace: 0.45, prefer: ['Нашу', 'Сразиться', 'Пойдём с нами']);
      _log('Атофе: ${ctrl.state.flag('atofe_ally')}');
      ctrl.teleport('stone_forest', 'entry');
      await _wait(2.5);
      await _playDialogues(pace: 0.5);
      ctrl.playScene('stone_elder15');
      await _playDialogues(max: 300, pace: 0.45);
      ctrl.playScene('ruijerd15');
      await _playDialogues(pace: 0.45);
      _log('Руйерд: ${ctrl.state.flag('ruijerd15_done')}');
      ctrl.teleport('rik_inn', 'entry');
      await _wait(2);
      ctrl.playScene('geese15');
      await _playDialogues(pace: 0.45);
      hurry7.cancel();
      ctrl.godMode = false;
      _log('глава 15 ок: ${ctrl.state.flag('ch15_done')}');

      // глава 16: Бихейрил (финал) и эпилог
      _log('глава 16');
      ctrl.hintQueue.clear();
      ctrl.devSetChapter(16);
      ctrl.godMode = true;
      final hurry8 = Timer.periodic(const Duration(seconds: 12), (_) {
        final b = ctrl.battle;
        if (b == null || b.group.survive > 0) return;
        for (final e in b.enemies) {
          e.hp = 1;
        }
      });
      ctrl.teleport('orsted_office', 'entry');
      await _wait(1.5);
      ctrl.playScene('orsted16');
      await _playDialogues(pace: 0.45);
      ctrl.teleport('sharia_woods', 'circle_front');
      await _wait(1.5);
      ctrl.playScene('sky_circle');
      await _playDialogues(pace: 0.5, prefer: ['Бихейрил']);
      await _wait(2.5);
      await _playDialogues(pace: 0.5);
      _log('Ирель: ${ctrl.state.mapId}');
      ctrl.playScene('sandor16');
      await _playDialogues(pace: 0.45);
      ctrl.teleport('superd_forest', 'entry');
      await _wait(2.5);
      await _walk(const Offset(1, 0), 2);
      ctrl.playScene('superd_arrival');
      await _playDialogues(pace: 0.45, prefer: ['Руйерд выходит']);
      ctrl.playScene('superd_elder16');
      await _playDialogues(pace: 0.45);
      ctrl.teleport('sokas_cave', 'entry');
      await _wait(2.5);
      await _walk(const Offset(0, -1), 2);
      ctrl.playScene('spider_queen_fight');
      await _playDialogues(max: 300, pace: 0.45);
      for (final i in const [1, 2, 3]) {
        ctrl.playScene('sokas_pick_$i');
        await _playDialogues(pace: 0.4);
      }
      _log('сокас: ${ctrl.state.count('sokas_grass')}');
      ctrl.teleport('superd_forest', 'entry');
      await _wait(2);
      ctrl.playScene('superd_elder_wait');
      await _playDialogues(pace: 0.45, prefer: ['Отдать траву', 'Твоё болото']);
      ctrl.playScene('bh_battle');
      await _playDialogues(max: 600, pace: 0.45, prefer: ['Готов', 'В бой', 'Бадигади выходит', 'Сразиться', 'Уходи, Гиз']);
      hurry8.cancel();
      _log('глава 16 ок: ${ctrl.state.flag('ch16_done')}');
      ctrl.teleport('family_home', 'entry');
      await _wait(1.5);
      ctrl.playScene('epilogue');
      await _playDialogues(max: 200, pace: 0.5);
      ctrl.godMode = false;
      _log('эпилог: ${ctrl.state.flag('epilogue_done')}');
      ctrl.openMenu('gallery');
      await _wait(3);
      ctrl.closeMenu();

      // сборка 16: Череда боссов (первый бой), Зеркало арены, Новая игра+
      ctrl.hintQueue.clear();
      ctrl.godMode = true;
      final hurry9 = Timer.periodic(const Duration(seconds: 10), (_) {
        for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
          e.statuses[Status.broken] = 2;
          e.hp = 1;
        }
      });
      ctrl.teleport('rikarisu', 'circle15_front');
      await _wait(2);
      ctrl.playScene('arena');
      await _playDialogues(max: 400, pace: 0.45, prefer: ['Череда боссов', 'Малая череда', 'Забрать приз', 'Поклониться']);
      _log('череда: ${ctrl.state.flag('gauntlet_small')}');
      ctrl.playScene('arena');
      await _playDialogues(max: 200, pace: 0.45, prefer: ['Зеркало арены', 'Забрать осколок']);
      _log('зеркало: ${ctrl.state.flag('mirror_done')}');
      // сборка 17: Бездна (один этаж) и перемотка диалогов
      ctrl.teleport('sharia_woods', 'clearing');
      await _wait(2.5);
      ctrl.playScene('abyss');
      await _playDialogues(max: 60, pace: 0.5, prefer: ['первого этажа', 'Спуститься на этаж', 'Вернуться наверх']);
      _log('Бездна: рекорд ${ctrl.state.flagValue('abyss_best')}');
      hurry9.cancel();
      ctrl.godMode = false;
      ctrl.openMenu('hero');
      await _wait(3);
      ctrl.closeHint();
      ctrl.closeMenu();
      final lv = ctrl.state.hero.level;
      ctrl.newGamePlus();
      await _wait(2);
      ctrl.setFastForward(true);
      await _wait(5);
      _log('перемотка: ${ctrl.fastForward}');
      ctrl.setFastForward(false);
      await _playDialogues(max: 150, pace: 0.35);
      _log('NG+: круг ${ctrl.ngPlus}, уровень ${ctrl.state.hero.level} (был $lv), глава ${ctrl.state.chapter}');
      ctrl.godMode = true;
      ctrl.startBattleDev('wolves2');
      await _wait(2);
      await _fight(logWait: 1.6, maxSteps: 14);
      for (final e in ctrl.battle?.enemies ?? const <Combatant>[]) {
        e.hp = 1;
      }
      await _fight(logWait: 1.6, maxSteps: 8);
      ctrl.godMode = false;
      await _playDialogues(max: 6, pace: 0.5);
      ctrl.openMenu('quests');
      await _wait(3);
      ctrl.closeMenu();

      await ctrl.saveTo('slot1');
      final err = await ctrl.loadSlot('slot1');
      _log(err == null ? 'сейв/загрузка ок' : 'ошибка загрузки: $err');
      await _wait(3);
      // герой сам идёт к цели: по деревне и через большой город
      for (final (ch, map, at) in const [(2, 'buena', 'spawn'), (3, 'roa', 'entry'), (12, 'sharia', 'entry')]) {
        ctrl.devSetChapter(ch);
        ctrl.teleport(map, at);
        await _wait(2.5);
        await _playDialogues(max: 40, pace: 0.4);
        // план города: открыть, посмотреть, пойти в первую лавку
        ctrl.mapHere = true;
        ctrl.openMenu('map');
        await _wait(3);
        final shop = ctrl.mapDef.npcs.where((n) => ctrl.npcVisible(n) && (n.id.contains('market') || n.id.contains('smith'))).firstOrNull;
        if (shop != null) ctrl.walkWish = WalkWish(npc: shop.id);
        ctrl.closeMenu();
        for (var i = 0; i < 25 && shop != null && ctrl.mode == Mode.explore; i++) {
          await _wait(1);
        }
        _log('план: ${shop?.name} → ${ctrl.mode.name} ${ctrl.state.x.round()},${ctrl.state.y.round()}');
        await _playDialogues(max: 6, pace: 0.5);
        if (ctrl.mode != Mode.explore) ctrl.closePanel();
        await _wait(1);
        await _autoGoal(30);
        await _playDialogues(max: 3, pace: 0.6);
      }
      ctrl.toTitle();
      await _wait(3);
      _log('SMOKE DONE');
    } catch (e, st) {
      _log('SMOKE FAIL $e\n$st');
    }
  }
}
