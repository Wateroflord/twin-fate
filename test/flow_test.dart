// Прохождение сюжета целиком через GameController: пролог → Рокси → экзамен → меч → Сильфи →
// Лилия → сёстры → Роа → гильдия → сейв/загрузка. Ловит «застревания» в сюжете.
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/cooking.dart';
import 'package:twin_fate/content/finds.dart';
import 'package:twin_fate/content/abyss.dart';
import 'package:twin_fate/content/alchemy.dart';
import 'package:twin_fate/content/bounties.dart';
import 'package:twin_fate/content/collections.dart';
import 'package:twin_fate/content/daily.dart';
import 'package:twin_fate/content/forge.dart';
import 'package:twin_fate/content/pets.dart';
import 'package:twin_fate/content/scenes_home.dart' show guestToday, homeEventFor;
import 'package:twin_fate/content/gallery.dart';
import 'package:twin_fate/content/goals.dart';
import 'package:twin_fate/content/story.dart' show shops;
import 'package:twin_fate/core/quests.dart';
import 'package:twin_fate/content/help.dart';
import 'package:twin_fate/content/interludes.dart';
import 'package:twin_fate/content/legends.dart';
import 'package:twin_fate/content/scenes_ch14.dart' show arsTasksDone, noblesWon, perugiusFavor, supporters;
import 'package:twin_fate/content/scenes_ch15.dart' show allies15;
import 'package:twin_fate/content/scenes_ch6.dart' show hasPassage, kishirikaFood;
import 'package:twin_fate/content/world.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/character.dart';
import 'package:twin_fate/core/checkers.dart';
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/core/game_state.dart';
import 'package:twin_fate/core/items.dart';
import 'package:twin_fate/core/magic.dart';
import 'package:twin_fate/core/ranks.dart';
import 'package:twin_fate/core/save_codec.dart';
import 'package:twin_fate/core/world.dart';
import 'package:twin_fate/services/game_controller.dart';
import 'package:twin_fate/services/save_service.dart';
import 'package:twin_fate/services/world_assets.dart';

/// Сейвы в памяти — в тестах нет файловой системы телефона.
class MemorySaves extends SaveService {
  final Map<String, String> files = {};

  @override
  Future<void> write(String slot, String json) async {
    files[slot] = json;
  }

  @override
  Future<String?> read(String slot) async => files[slot];

  @override
  Future<void> delete(String slot) async {
    files.remove(slot);
  }

  @override
  Future<List<SlotInfo>> list() async => [
        for (final s in saveSlots) SlotInfo(s, files[s] == null ? null : decodeSummary(files[s]!)),
      ];

  @override
  Future<Settings> loadSettings() async => Settings();

  @override
  Future<void> saveSettings(Settings s) async {}
}

void fight(GameController c) {
  for (var i = 0; i < 200 && c.mode == Mode.battle; i++) {
    final b = c.battle!;
    switch (c.battlePhase) {
      case BattlePhase.choosing:
        final m = c.currentMember!;
        final target = b.enemies.firstWhere((e) => e.alive, orElse: () => b.enemies.first).key;
        // как играл бы человек: комбо и умения спутников — как только готовы
        if (b.canCombo(m)) {
          c.command(ComboCmd(b.enemies.where((e) => e.alive).length > 1 ? 'blade_storm' : 'stone_cannon', target));
          continue;
        }
        if (b.canSignature(m)) {
          c.command(SignatureCmd(target));
          continue;
        }
        final spells = m.sheet!.knownSpells.where((s) => !s.onAllies && m.mp >= b.costOf(m, s)).toList();
        // по слабости, если она известна (босс подсказывает её в диалоге), и не в сопротивление
        final foe = b.enemies.firstWhere((e) => e.key == target).enemy!;
        spells.sort((x, y) => _spellScore(foe, y) - _spellScore(foe, x));
        c.command(spells.isNotEmpty ? SpellCmd(spells.first.id, target, silent: m.sheet!.canSilent(spells.first)) : AttackCmd(target));
      case BattlePhase.log:
      case BattlePhase.result:
        c.battleContinue();
    }
  }
}

int _spellScore(EnemyDef e, Spell s) => e.weak.contains(s.element) ? 2 : (e.resist.contains(s.element) ? 0 : 1);

/// Бой «от обороны»: доспех, если можно, иначе защита (для боёв на выживание).
void defend(GameController c) {
  for (var i = 0; i < 300 && c.mode == Mode.battle; i++) {
    final b = c.battle!;
    switch (c.battlePhase) {
      case BattlePhase.choosing:
        final m = c.currentMember!;
        c.command(b.canArmor(m) ? const ArmorCmd() : const DefendCmd());
      case BattlePhase.log:
      case BattlePhase.result:
        c.battleContinue();
    }
  }
}

/// Проигрывает диалоги, выбирая первый доступный вариант (или по подсказке prefer).
List<String> play(GameController c, {List<String> prefer = const [], bool defensive = false}) {
  final seen = <String>[];
  for (var i = 0; i < 500; i++) {
    if (c.mode == Mode.battle) {
      defensive ? defend(c) : fight(c);
      continue;
    }
    // урок с Полом: мини-игра на парирование внутри сцены
    if (c.mode == Mode.spar && c.sparId == 'paul_kid') {
      c.finishSpar(prefer.contains('проиграть спарринг') ? 2 : 7);
      continue;
    }
    if (c.mode != Mode.dialogue) break;
    final d = c.dialogue!;
    if (d.choices.isEmpty) {
      seen.add(d.text);
      c.advance();
      continue;
    }
    var pick = d.choices.firstWhere((x) => x.enabled);
    for (final p in prefer) {
      final m = d.choices.where((x) => x.enabled && x.text.contains(p));
      if (m.isNotEmpty) {
        pick = m.first;
        break;
      }
    }
    seen.add('> ${pick.text}');
    c.choose(pick.index);
  }
  return seen;
}

/// Распределить очки характеристик, как сделал бы игрок: герой — сила и выносливость,
/// Рудеус — интеллект и контроль, остальные — сила и ловкость.
void spendPoints(GameController c) {
  for (final m in c.state.partySheets) {
    final plan = switch (m.id) {
      'hero' => const [Stat.str, Stat.vit, Stat.str, Stat.agi],
      'rudeus' => const [Stat.intel, Stat.ctrl, Stat.intel, Stat.vit],
      _ => const [Stat.str, Stat.agi, Stat.vit],
    };
    for (var i = 0; m.statPoints > 0; i++) {
      c.allocate(m.id, plan[i % plan.length]);
    }
  }
}

NpcDef npc(String map, String id) => mapDefs[map]!.npcs.firstWhere((n) => n.id == id);
ObjDef obj(String map, String id) => mapDefs[map]!.objects.firstWhere((o) => o.id == id);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameController c;

  setUp(() async {
    c = GameController(await WorldAssets.load(), MemorySaves());
  });

  void sleepAtHome() {
    c.sleep();
    c.checkBeats(wake: true);
  }

  test('сюжет проходится от рождения до гильдии в Роа', () async {
    c.newGame('Тест');
    expect(c.mode, Mode.dialogue);
    play(c, prefer: ['Каждый день', 'Попробовать повторить', 'Тянуть так', 'Читать вместе']);
    expect(c.mode, Mode.explore, reason: 'пролог закончился');
    expect(c.state.chapter, 1);
    expect(c.state.flag('roxy_here'), isTrue);
    expect(c.state.hero.silentTalent, isTrue, reason: 'тренировка маны с младенчества даёт чутьё');
    expect(c.state.lang('human'), greaterThanOrEqualTo(70));

    // шесть уроков Рокси, между ними — сон
    final roxy = npc('greyrat_house', 'roxy');
    for (var k = 1; k <= 6; k++) {
      if (!c.state.flag('lesson_ready')) sleepAtHome();
      if (k <= 2) c.trainMana();
      final was = c.state.hero.level;
      c.interactNpc(roxy);
      play(c, prefer: ['Показать Рокси', 'Практиковаться']);
      if (c.mode == Mode.lesson) {
        c.finishLesson(k.isEven ? 8 : 3);
        play(c);
      }
      expect(c.mode, Mode.explore, reason: 'урок $k закончился');
      if (k == 2 || k == 3) expect(c.state.hero.xp + c.state.hero.level * 100, greaterThan(was * 100), reason: 'учебный бой даёт опыт');
      expect(c.state.flagValue('roxy_lessons'), k, reason: 'урок $k');
    }
    // прилежному ученику хватает детства, чтобы сдать экзамен у Рокси
    expect(rawRankForXp(c.state.hero.magicXp[MagicElement.water]!), greaterThanOrEqualTo(2));
    expect(c.state.hero.maxMp, greaterThanOrEqualTo(30));
    // докачать воду до Высшего, чтобы сдать экзамен
    c.state.hero.magicXp[MagicElement.water] = 400;
    c.state.hero.manaBonus += 30;
    c.interactNpc(roxy);
    play(c, prefer: ['Взять брата', 'Вызвать грозовое']);
    expect(c.state.chapter, 2);
    expect(c.state.flag('water_saint'), isTrue);
    expect(c.state.mapId, 'buena');
    expect(c.state.party, contains('rudeus'));
    expect(c.state.age, 5);

    // меч у Пола
    final paul = npc('buena', 'paul_yard');
    for (var i = 0; i < 2; i++) {
      sleepAtHome();
      c.interactNpc(paul);
      play(c);
    }
    expect(c.state.flagValue('paul_lessons'), 2);
    expect(c.state.hero.weapon, 'wood_sword');

    // Сильфи: срабатывает зона у дерева
    final trig = mapDefs['buena']!.triggers.first;
    c.onTrigger(trig);
    play(c, prefer: ['Вступиться', 'девочка']);
    expect(c.state.flag('met_sylphie'), isTrue);

    // утром дома — история с Лилией, потом сёстры
    c.teleport('greyrat_house', 'hero_wake');
    sleepAtHome();
    play(c, prefer: ['Встать на сторону Лилии']);
    expect(c.state.flag('lilia_done'), isTrue);
    expect(c.state.flag('lilia_stays'), isTrue);
    sleepAtHome();
    play(c);
    expect(c.state.flag('sisters_born'), isTrue);

    // ещё два урока и две игры с Сильфи — и Пол объявляет про Роа
    final syl = npc('buena', 'sylphie');
    for (var i = 0; i < 2; i++) {
      sleepAtHome();
      c.interactNpc(paul);
      play(c);
      c.interactNpc(syl);
      play(c);
    }
    expect(c.state.flagValue('sylphie_plays'), 2);
    // без первой охоты Пол про Роа не заговорит
    c.teleport('greyrat_house', 'hero_wake');
    sleepAtHome();
    play(c);
    expect(c.state.chapter, 2, reason: 'сначала охота');
    while (!c.state.flag('first_hunt')) {
      c.healParty();
      c.interactNpc(paul);
      play(c, prefer: ['Мы готовы', 'Бежать на крик', 'Какая разница']);
    }
    expect(c.state.flag('forest_ok'), isTrue);
    expect(c.state.flag('saved_somal'), isTrue);
    while (c.state.flagValue('paul_lessons') < 4) {
      sleepAtHome();
      c.teleport('buena', 'greyrat_front');
      c.interactNpc(paul);
      play(c);
    }
    c.teleport('greyrat_house', 'hero_wake');
    sleepAtHome();
    play(c, prefer: ['Поехать с Рудеусом']);
    expect(c.state.chapter, 3);
    expect(c.state.age, 7);
    expect(c.state.mapId, 'roa');
    expect(c.state.homeMap, 'roa_inn');

    // гильдия
    c.teleport('guild', 'entry');
    c.interactNpc(npc('guild', 'clerk'));
    play(c, prefer: ['Хочу стать']);
    expect(c.state.flag('guild_member'), isTrue);
    c.acceptQuest('g_pelts');
    c.state.items['wolf_pelt'] = 3;
    final before = c.state.guildPoints;
    c.completeQuest('g_pelts');
    expect(c.state.guildPoints, greaterThan(before));
    expect(c.state.count('wolf_pelt'), 0);

    // сейв и загрузка
    await c.saveTo('slot1');
    final day = c.state.day;
    c.state.day = 1;
    expect(await c.loadSlot('slot1'), isNull);
    expect(c.state.day, day);
    expect(c.state.flag('guild_member'), isTrue);
  });

  test('проигрыш в обычном бою возвращает домой, без смерти', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.money = 100;
    c.state.hero.hp = 1;
    c.startBattleDev('pack_leader');
    for (var i = 0; i < 100 && c.mode == Mode.battle; i++) {
      switch (c.battlePhase) {
        case BattlePhase.choosing:
          c.command(const DefendCmd());
        default:
          c.battleContinue();
      }
    }
    expect(c.mode, Mode.explore);
    expect(c.state.mapId, c.state.homeMap);
    expect(c.state.money, 90);
    expect(c.state.hero.hp, c.state.hero.maxHp);
  });

  test('переходы: закрытая дверь не пускает, открытая — переносит', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.teleport('buena', 'greyrat_front');
    final gate = mapDefs['buena']!.warps.firstWhere((w) => w.at == 'yard_gate_zone');
    expect(c.onWarp(gate), isFalse, reason: 'в 3 года за ворота нельзя');
    play(c);
    final door = mapDefs['buena']!.warps.firstWhere((w) => w.at == 'greyrat_door');
    expect(c.onWarp(door), isTrue);
    expect(c.state.mapId, 'greyrat_house');
  });

  test('сундук открывается один раз, трава вырастает снова', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    final chest = mapDefs['greyrat_house']!.objects.firstWhere((o) => o.kind == ObjKind.chest);
    c.interactObject(chest);
    final bread = c.state.count('bread');
    expect(bread, greaterThan(0));
    c.interactObject(chest);
    expect(c.state.count('bread'), bread);
    final herb = mapDefs['forest']!.objects.firstWhere((o) => o.kind == ObjKind.herb);
    c.interactObject(herb);
    expect(c.objectAvailable(herb), isFalse);
    c.advanceDays(3);
    expect(c.objectAvailable(herb), isTrue);
  });

  test('меню разработчика: главы и бои не ломают игру', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    for (final ch in [2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 1]) {
      c.devSetChapter(ch);
    }
    for (final id in WorldAssets.mapIds) {
      c.devTeleport(id);
      expect(c.state.mapId, id);
    }
    c.devLearnAll();
    c.startBattleDev('bandits');
    fight(c);
    expect(c.mode, isNot(Mode.battle));
    expect(WidgetsBinding.instance, isNotNull);
  });
  test('глава 4: приглашение, поместье, похищение, уроки, бал', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(3);
    c.state.setFlag('guild_member');
    c.teleport('roa_inn', 'beds');
    sleepAtHome();
    play(c);
    expect(c.state.has('manor_pass'), isFalse, reason: 'сначала имя в гильдии');
    for (final (q, item, n) in const [('g_pelts', 'wolf_pelt', 3), ('g_herbs', 'herb', 5)]) {
      c.acceptQuest(q);
      c.state.addItem(item, n);
      c.completeQuest(q);
    }
    c.teleport('roa_inn', 'beds');
    sleepAtHome();
    play(c);
    expect(c.state.has('manor_pass'), isTrue, reason: 'Гислен приносит пропуск');

    c.teleport('roa', 'mansion_gate');
    final gate = mapDefs['roa']!.warps.firstWhere((w) => w.at == 'mansion_gate_zone');
    expect(c.onWarp(gate), isTrue);
    final door = mapDefs['roa']!.warps.firstWhere((w) => w.at == 'manor_door');
    expect(c.onWarp(door), isTrue);
    expect(c.state.mapId, 'manor');
    play(c, prefer: ['Принять удар']);
    expect(c.state.chapter, 4);
    expect(c.state.homeMap, 'manor');

    final ghis = npc('roa', 'ghislaine');
    c.teleport('roa', 'ghislaine_yard');
    c.interactNpc(ghis);
    play(c);
    c.interactNpc(ghis);
    play(c, prefer: ['Просто смотреть']);
    expect(c.state.flagValue('ghislaine_lessons'), 1);

    c.teleport('manor', 'hero_room');
    sleepAtHome();
    play(c, prefer: ['Сыграю', 'Готов']);
    expect(c.state.flag('plot_done'), isTrue, reason: 'похищение пройдено (победа или спасение Гислен)');
    expect(c.state.aff('eris'), greaterThan(0));

    final eris = npc('manor', 'eris');
    for (var i = 0; i < 3; i++) {
      sleepAtHome();
      c.teleport('roa', 'ghislaine_yard');
      c.interactNpc(ghis);
      play(c, prefer: ['Просто смотреть']);
      c.teleport('manor', 'hero_room');
      c.interactNpc(eris);
      play(c, prefer: ['Учиться танцевать', 'Погулять', 'Ты сильная']);
      c.checkBeats();
      play(c);
    }
    expect(c.state.flag('ball_soon'), isTrue);
    c.state.addItem('toy_sword');
    sleepAtHome();
    play(c, prefer: ['как учили', 'расписной', 'никуда не денусь']);
    expect(c.state.flag('ch4_done'), isTrue);
    expect(c.state.has('toy_sword'), isFalse, reason: 'подарок вручён');
  });

  test('кузница: ковка и улучшение меняют атаку', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.money = 2000;
    c.state.addItem('ore_iron', 6);
    c.state.addItem('ore_copper', 1);
    final r = recipes.firstWhere((r) => r.result == 'iron_sword');
    expect(c.canCraft(r), isTrue);
    c.craft(r);
    expect(c.state.count('iron_sword'), 1);
    c.equip('hero', 'iron_sword');
    final atk = c.state.hero.attack;
    expect(c.upgradeBlocker('iron_sword'), isNull);
    c.upgrade('iron_sword');
    expect(plusOf('iron_sword'), 1);
    expect(c.state.hero.attack, atk + 2);
    c.upgrade('iron_sword');
    expect(plusOf('iron_sword'), 2);
    // улучшения сохраняются
    await c.saveTo('slot2');
    c.state.upgrades.clear();
    expect(await c.loadSlot('slot2'), isNull);
    expect(plusOf('iron_sword'), 2);
  });

  test('таланты: очко за уровень, эффекты на статы и ману', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    final h = c.state.hero;
    expect(h.perkPoints, 0);
    c.addXp('hero', 2000);
    expect(h.perkPoints, greaterThan(0));
    final hp = h.maxHp;
    c.learnPerk('hero', 'tough');
    expect(h.hasPerk('tough'), isTrue);
    expect(h.maxHp, greaterThan(hp));
    c.learnPerk('hero', 'haggler');
    expect(h.hasPerk('haggler'), isFalse, reason: 'нельзя через ступень');
    // старый сейв без очков талантов: очки за набранные уровни
    final old = h.toJson()
      ..remove('perkPoints')
      ..remove('perks');
    old['level'] = 5;
    expect(CharacterSheet.fromJson(old).perkPoints, 4);
  });

  test('рыбалка и шахта: нужны удочка и кирка, добыча возвращается', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    final spot = mapDefs['buena']!.objects.firstWhere((o) => o.kind == ObjKind.fishing);
    c.interactObject(spot);
    expect(c.mode, Mode.explore, reason: 'без удочки не рыбачим');
    c.state.addItem('rod');
    c.interactObject(spot);
    expect(c.mode, Mode.fishing);
    c.finishFishing(3, 2);
    expect(c.mode, Mode.explore);
    expect(c.state.count('fish') + c.state.count('fish_big') + c.state.count('golden_fish'), greaterThan(0));

    final ore = mapDefs['mine']!.objects.firstWhere((o) => o.kind == ObjKind.ore);
    c.interactObject(ore);
    expect(c.state.count('ore_iron'), 0, reason: 'без кирки не добыть');
    c.state.addItem('pickaxe');
    c.interactObject(ore);
    expect(c.state.count('ore_iron'), greaterThan(0));
    expect(c.objectAvailable(ore), isFalse);
    c.advanceDays(4);
    expect(c.objectAvailable(ore), isTrue);
  });

  test('бестиарий пополняется после победы, бой с боссом шахты запускается', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(3);
    c.devLearnAll();
    c.startBattleDev('bats');
    fight(c);
    expect(c.mode, isNot(Mode.battle));
    if (c.state.bestiary.isNotEmpty) expect(c.state.bestiary.containsKey('bat'), isTrue);
    c.godMode = true;
    c.startBattleDev('cyclops');
    expect(c.battle!.group.boss, isTrue);
    expect(c.currentTrack, 'boss');
    fight(c);
    expect(c.state.bestiary['cyclops'], 1);
  });
  test('глава 5: катастрофа, Руйерд, Рикарис, задания, страж руин, конец главы', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(4);
    c.state.setFlag('ch4_done');
    c.state.setFlag('ball_day', c.state.day);
    c.teleport('manor', 'hero_room');
    sleepAtHome();
    play(c);
    expect(c.state.chapter, 4, reason: 'свет растёт ещё день');
    sleepAtHome();
    play(c, prefer: ['Схватить Эрис', 'Спасибо']);
    expect(c.state.chapter, 5);
    expect(c.state.mapId, 'wasteland');
    expect(c.state.party, containsAll(['hero', 'rudeus', 'eris']));

    final meet = mapDefs['wasteland']!.triggers.firstWhere((t) => t.scene == 'ruijerd_meet');
    c.onTrigger(meet);
    play(c, prefer: ['Пусть говорит']);
    expect(c.state.party, contains('ruijerd'));

    final east = mapDefs['wasteland']!.warps.firstWhere((w) => w.at == 'exit_east_zone');
    expect(c.onWarp(east), isTrue);
    play(c, prefer: ['Сбрить']);
    expect(c.state.flag('rik_ok'), isTrue);

    c.teleport('rik_guild', 'entry');
    c.interactNpc(npc('rik_guild', 'rik_clerk'));
    play(c, prefer: ['Мёртвый конец']);
    expect(c.state.flag('party_named'), isTrue);
    expect(c.boardQuests.every((q) => q.id.startsWith('d_')), isTrue, reason: 'в Рикарисе — свои задания');

    c.state.guildPoints = 500;
    for (final q in ['d_lizards', 'd_hyenas', 'd_scales', 'd_lost_kid']) {
      c.acceptQuest(q);
    }
    c.state.quests['d_lizards']!.progress = 3;
    c.state.quests['d_hyenas']!.progress = 4;
    c.state.addItem('lizard_scale', 4);
    c.completeQuest('d_lizards');
    c.completeQuest('d_hyenas');
    c.completeQuest('d_scales');
    c.teleport('rikarisu', 'entry');
    c.interactNpc(npc('rikarisu', 'pip'));
    play(c);
    c.interactNpc(npc('rikarisu', 'pip_mother'));
    play(c);
    c.completeQuest('d_lost_kid');
    expect(c.state.flag('talked_lost_kid'), isTrue);

    // страж руин: вторая фаза включается на половине здоровья
    c.godMode = true;
    c.startBattleDev('ruin_guardian');
    final boss = c.battle!.enemies.first;
    expect(boss.enemy!.phase2, isNotEmpty);
    fight(c);
    c.godMode = false;
    expect(boss.phased, isTrue, reason: 'босс перешёл во вторую фазу');
    c.state.defeated['r_guardian'] = -1;

    c.teleport('rik_inn', 'beds');
    sleepAtHome();
    play(c);
    expect(c.state.flag('ch5_done'), isTrue);
    expect(c.state.has('superd_pendant'), isTrue);
  });

  test('зачарование оружия, готовка и карты', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.money = 3000;
    c.state.addItem('iron_sword');
    c.equip('hero', 'iron_sword');
    c.state.addItem('crystal_shard', 2);
    c.state.addItem('ghost_dust', 1);
    expect(c.enchantBlocker('iron_sword'), isNull);
    c.enchant('iron_sword', 'water');
    expect(elementOf('iron_sword'), 'water');
    // удар зачарованным мечом делает врага мокрым
    c.startBattleDev('dummy');
    final target = c.battle!.enemies.first;
    c.command(AttackCmd(target.key));
    for (var i = 0; i < 4 && c.battlePhase == BattlePhase.choosing; i++) {
      c.command(const DefendCmd());
    }
    expect(target.has(Status.wet) || !target.alive, isTrue);
    fight(c);

    final stew = dishes.firstWhere((d) => d.result == 'fish_stew');
    expect(c.canCook(stew), isFalse);
    c.state.addItem('fish');
    c.state.addItem('herb');
    c.cook(stew);
    expect(c.state.count('fish_stew'), 1);

    final money = c.state.money;
    c.cardsResult(50);
    c.cardsResult(-20);
    expect(c.state.money, money + 30);
  });

  test('глава 6: пустыня, порт, контрабандисты, Кисирика, корабль и кракен', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(5);
    c.state.setFlag('ch5_done');
    c.state.setFlag('beat_ch5_end');
    c.teleport('rikarisu', 'entry');
    final east = mapDefs['rikarisu']!.warps.firstWhere((w) => w.toMap == 'desert');
    expect(c.onWarp(east), isTrue);
    play(c, prefer: ['Идёт']);
    expect(c.state.chapter, 6);
    expect(c.state.flag('caravan_guard'), isTrue);

    // гиенёнок у караванщика
    c.state.money += 500;
    c.interactNpc(npc('desert', 'caravan_master'));
    play(c, prefer: ['зверёк', 'Купить']);
    expect(c.state.pet, 'hyena');

    final toPort = mapDefs['desert']!.warps.firstWhere((w) => w.toMap == 'wind_port');
    expect(c.onWarp(toPort), isTrue);
    play(c);
    expect(c.state.flag('port_ok'), isTrue);
    expect(c.state.homeMap, 'port_inn');

    c.interactNpc(npc('wind_port', 'captain'));
    play(c, prefer: ['супердия']);
    expect(c.state.flag('smuggler_hint'), isTrue);
    expect(hasPassage(c.state), isFalse);
    final ship = mapDefs['wind_port']!.warps.firstWhere((w) => w.toMap == 'ship');
    expect(c.onWarp(ship), isFalse, reason: 'без печати на корабль не пускают');
    play(c);

    c.interactNpc(npc('wind_port', 'slum_contact'));
    play(c);
    expect(c.state.flag('smuggler_lead'), isTrue);
    c.teleport('warehouse', 'entry');
    c.godMode = true;
    c.interactNpc(npc('warehouse', 'smuggler_boss'));
    play(c, prefer: ['Доказать силу']);
    c.godMode = false;
    expect(hasPassage(c.state), isTrue);

    // Кисирика: глаз — герою
    c.teleport('wind_port', 'entry');
    c.state.addItem('sea_bread');
    c.interactNpc(npc('wind_port', 'kishirika'));
    play(c, prefer: ['Накормить', 'Мне']);
    expect(c.state.hero.perks, contains('demon_eye'));
    expect(c.state.flag('kishirika_done'), isTrue);

    c.interactNpc(npc('wind_port', 'captain'));
    play(c, prefer: ['готовы']);
    expect(c.state.has('ship_ticket'), isTrue);
    expect(c.onWarp(ship), isTrue);
    play(c);
    expect(c.state.mapId, 'ship');
    expect(c.state.flag('voyage'), isTrue);

    final kraken = mapDefs['ship']!.triggers.firstWhere((t) => t.scene == 'kraken_attack');
    c.godMode = true;
    c.onTrigger(kraken);
    play(c);
    c.godMode = false;
    expect(c.state.flag('ch6_done'), isTrue);
    expect(c.state.flag('ach_strait'), isTrue, reason: 'достижение за главу 6');

    c.interactNpc(npc('ship', 'ship_captain'));
    play(c, prefer: ['Вернуться']);
    expect(c.state.mapId, 'wind_port');
  });

  test('достижения, заказ дня, поездки и питомцы', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(3);
    c.state.setFlag('guild_member');

    // заказ дня в Роа
    c.teleport('guild', 'entry');
    expect(c.boardRegion, 'roa');
    final t = c.dailyTask('roa');
    c.acceptDaily('roa');
    expect(c.dailyTaken('roa'), isTrue);
    if (t.kill) {
      c.state.setFlag('daily_roa_prog', t.count);
    } else {
      c.state.addItem(t.target, t.count);
    }
    final money = c.state.money;
    c.completeDaily('roa');
    expect(c.dailyDone('roa'), isTrue);
    expect(c.state.money, greaterThanOrEqualTo(money + t.money));
    c.completeDaily('roa');
    expect(c.state.flagValue('daily_done'), 1, reason: 'второй раз за день не сдаётся');
    expect(dailyFor('roa', c.state.day + 1), isNotNull);

    // заказ дня на убийство считает победы
    for (var d = 0; d < 6; d++) {
      if (dailyFor('roa', c.state.day + d).kill) {
        c.state.day += d;
        break;
      }
    }
    final kt = c.dailyTask('roa');
    if (kt.kill) {
      c.acceptDaily('roa');
      final g = groupById.values.firstWhere((g) => g.enemies.contains(kt.target));
      c.godMode = true;
      c.startBattleDev(g.id);
      fight(c);
      c.godMode = false;
      expect(c.dailyProgress('roa'), greaterThan(0));
    }

    // достижение за первую победу
    expect(c.state.flag('ach_first_win'), isTrue);

    // поездки: только в знакомые города
    c.teleport('buena', 'greyrat_front');
    c.teleport('roa', 'entry');
    expect(c.travelSpots.map((t) => t.map), containsAll(['buena', 'roa']));
    c.state.money = 100;
    c.travel('buena', 'greyrat_front');
    expect(c.state.mapId, 'buena');
    expect(c.state.money, 100 - GameController.travelCost);

    // пёс: +1 к сбору
    c.interactNpc(npc('buena', 'pet_dog'));
    play(c, prefer: ['Позвать']);
    expect(c.state.pet, 'dog');
    expect(c.state.flag('ach_friend'), isTrue);
    final herb = mapDefs.values.expand((m) => m.objects).firstWhere((o) => o.kind == ObjKind.herb);
    final before = c.state.count(herb.loot.keys.first);
    c.interactObject(herb);
    expect(c.state.count(herb.loot.keys.first), before + herb.loot.values.first + 1);

    // в порту нет заданий гильдии Роа, только заказ дня
    c.devSetChapter(6);
    c.teleport('port_inn', 'entry');
    expect(c.boardRegion, 'port');
    expect(c.boardQuests, isEmpty);
  });

  test('глава 7: Зант, Великий лес, тюрьма Дольдиа, Святой Зверь, Миллишион и Пол', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(6);
    c.state.setFlag('ch6_done');
    c.teleport('ship', 'entry');
    c.interactNpc(npc('ship', 'ship_captain'));
    play(c, prefer: ['Зант']);
    expect(c.state.mapId, 'zant');
    c.checkBeats();
    play(c);
    expect(c.state.chapter, 7);
    expect(c.state.age, greaterThanOrEqualTo(10), reason: 'как в каноне');

    // торговец детьми: выведать путь к логову
    c.interactNpc(npc('zant', 'zant_trader'));
    play(c, prefer: ['выведать']);
    expect(c.state.flag('slaver_route'), isTrue);

    final north = mapDefs['zant']!.warps.firstWhere((w) => w.toMap == 'great_forest');
    expect(c.onWarp(north), isTrue);
    play(c);
    final toDoldia = mapDefs['great_forest']!.warps.firstWhere((w) => w.toMap == 'doldia');
    expect(c.onWarp(toDoldia), isFalse, reason: 'воины не пускают чужаков');
    play(c);

    final cage = mapDefs['great_forest']!.triggers.firstWhere((t) => t.scene == 'forest_cage');
    c.onTrigger(cage);
    play(c, prefer: ['Сломать замок', 'Поднять руки']);
    c.checkBeats();
    play(c, prefer: ['Учить язык']);
    expect(c.state.mapId, 'doldia');
    expect(c.state.party, containsAll(['hero', 'rudeus', 'eris', 'ruijerd']));
    expect(c.state.lang('beast'), greaterThanOrEqualTo(40));
    c.checkBeats();
    play(c);
    expect(c.state.flag('doldia_welcomed'), isTrue);

    // задания деревни
    c.interactNpc(npc('doldia', 'minitona'));
    play(c, prefer: ['помощь']);
    c.state.addItem('herb', 4);
    c.interactNpc(npc('doldia', 'minitona'));
    play(c, prefer: ['Вот травы']);
    expect(c.state.quests['b_herbs']?.status, 'done');

    final east = mapDefs['doldia']!.warps.firstWhere((w) => w.toMap == 'slaver_den');
    expect(c.onWarp(east), isFalse, reason: 'до похищения туда не ходят');
    play(c);

    // сезон дождей: через пару ночей крадут Святого Зверя
    for (var i = 0; i < 3 && !c.state.flag('beast_stolen'); i++) {
      sleepAtHome();
      play(c);
    }
    expect(c.state.flag('beast_stolen'), isTrue);
    expect(c.onWarp(east), isTrue);
    play(c);
    expect(c.state.mapId, 'slaver_den');
    final den = mapDefs['slaver_den']!;
    c.onTrigger(den.triggers.firstWhere((t) => t.scene == 'den_kids'));
    play(c);
    c.godMode = true;
    c.onTrigger(den.triggers.firstWhere((t) => t.scene == 'den_boss'));
    play(c, prefer: ['Отдать его']);
    c.godMode = false;
    expect(c.state.flag('den_boss_done'), isTrue);
    c.onTrigger(den.triggers.firstWhere((t) => t.scene == 'den_beast'));
    play(c);
    expect(c.state.flag('beast_saved'), isTrue);

    expect(c.onWarp(den.warps.first), isTrue);
    play(c);
    expect(c.state.flag('doldia_done'), isTrue);
    expect(c.state.has('beast_fang'), isTrue);

    final toMillis = mapDefs['doldia']!.warps.firstWhere((w) => w.toMap == 'millishion');
    expect(c.onWarp(toMillis), isTrue);
    play(c);
    expect(c.state.flag('millis_ok'), isTrue);
    c.interactObject(mapDefs['millishion']!.objects.firstWhere((o) => o.id == 'search_board'));
    play(c);
    expect(c.state.flag('paul_lead'), isTrue);

    c.teleport('millis_tavern', 'entry');
    c.interactNpc(npc('millis_tavern', 'paul_millis'));
    play(c, prefer: ['Встать рядом с братом', 'Расскажи про маму', 'Мы вернёмся']);
    expect(c.state.flag('ch7_done'), isTrue);
    expect(c.state.flag('paul_fought'), isTrue);
    expect(c.state.flag('ach_family'), isTrue);
  });

  test('баланс: отряд нужного уровня побеждает обычных врагов глав 5–9', () async {
    const byChapter = {
      5: ['skulls', 'ruin_ghosts', 'larvae'],
      6: ['monitors', 'moles', 'desert_bandits'],
      7: ['bears', 'spiders2', 'racoons', 'kappas', 'forest_mix', 'slavers', 'slavers2'],
      8: ['drakes', 'raptors', 'owls', 'jaw_mix'],
      9: ['snow_wolves', 'wisps', 'frost_slimes', 'snow_owls', 'frost_bears', 'snow_bandits'],
      11: ['scorpions3', 'sand_worm', 'mummies', 'raiders', 'lab_armors', 'lab_wraiths', 'lab_mix', 'lab_mimic', 'manatite_slimes'],
      12: ['tower_fire', 'tower_water', 'tower_wind', 'tower_mix'],
      13: ['asura_assassins'],
      14: ['manor_guards', 'manor_mages', 'manor_alert', 'knights_trapped'],
      15: ['black_knights', 'stone_lizards', 'demon_raiders'],
      16: ['forest_wolves', 'cave_spiders', 'biheiril_patrol'],
    };
    const gear = {
      5: ['katana', 'scale_armor'],
      6: ['katana', 'scale_armor'],
      7: ['katana', 'bear_coat'],
      8: ['katana', 'bear_coat'],
      9: ['katana', 'fur_cloak'],
      10: ['katana', 'fur_cloak'],
      11: ['katana', 'fur_cloak'],
      12: ['scorpion_blade', 'desert_cloak'],
      13: ['scorpion_blade', 'desert_cloak'],
      14: ['asura_guard_sword', 'asura_guard_mail'],
      15: ['asura_guard_sword', 'asura_guard_mail'],
      16: ['pine_blade', 'ranger_mail'],
    };
    final report = <String>[];
    final problems = <String>[];
    for (final ch in byChapter.keys) {
      for (final g in byChapter[ch]!) {
        c.newGame('Тест', skipPrologue: true);
        play(c);
        c.devSetChapter(ch);
        while (c.state.hero.level < GameController.expectedLevel(ch)) {
          c.devLevelUp();
        }
        spendPoints(c);
        for (final it in gear[ch]!) {
          c.state.addItem(it);
          c.equip('hero', it);
        }
        for (final m in c.state.partySheets) {
          m.restore();
        }
        c.startBattleDev(g);
        final b = c.battle!;
        fight(c);
        final hp = b.party.fold<int>(0, (a, m) => a + m.hp);
        final max = b.party.fold<int>(0, (a, m) => a + m.maxHp);
        report.add('гл.$ch $g: ${b.outcome.name}, раундов ${b.round}, здоровье отряда ${(100 * hp / max).round()}%');
        if (b.outcome != BattleOutcome.won) problems.add('глава $ch, группа $g слишком сильная');
      }
    }
    // боссы: должны быть испытанием — не меньше трёх раундов
    const bosses = {
      5: ['fire_spirit', 'ruin_guardian'],
      6: ['sand_giant', 'kraken'],
      7: ['frog_king', 'slaver_boss'],
      8: ['jaw_tengu'],
      9: ['ice_spirit'],
      10: ['linia_pursena', 'cliff_duel', 'duel_r3', 'duel_final', 'exam_golem', 'summon_beast', 'assassins'],
      11: ['lab_guardian', 'manatite_hydra'],
      13: ['apostle_den', 'orsted_golem', 'water_guardian', 'mad_archmage'],
      14: ['arumanfi', 'knights_open', 'auber', 'legend_stag', 'legend_yeti', 'legend_worm', 'legend_knight', 'legend_lich'],
      15: ['atofe', 'stone_raid', 'legend_rex'],
      16: ['spider_queen', 'biheiril_army', 'gal_farion', 'alexander', 'geese_final', 'legend_deer'],
    };
    for (final ch in bosses.keys) {
      for (final g in bosses[ch]!) {
        c.newGame('Тест', skipPrologue: true);
        play(c);
        c.devSetChapter(ch);
        while (c.state.hero.level < GameController.expectedLevel(ch)) {
          c.devLevelUp();
        }
        spendPoints(c);
        for (final it in gear[ch]!) {
          c.state.addItem(it);
          c.equip('hero', it);
        }
        for (final m in c.state.partySheets) {
          m.restore();
        }
        if (g == 'ice_spirit') {
          // у ледяного духа рядом «Ответная стрела»
          c.joinParty('sara');
          c.joinParty('suzanne');
        }
        if (ch == 10) {
          // в Раноа с братьями Фитц, а после фигурки — Заноба
          c.joinParty('fitz');
          if (g != 'linia_pursena' && g != 'cliff_duel') c.joinParty('zanoba');
        }
        if (ch == 13) {
          // в главе 13 с братьями Эрис и Рокси, у братьев — доспех
          c.state.setFlag('armor_done');
          c.state.setFlag('armor_q', 2);
          c.joinParty('eris');
          c.joinParty('roxy');
          c.setActiveParty(['hero', 'rudeus', 'eris', 'roxy']);
        }
        if (ch == 15) c.joinParty('badigadi');
        if (ch == 16) c.joinParty('sandor');
        if (g == 'gal_farion') c.setActiveParty(['hero', 'rudeus', 'eris']); // дуэль: Эрис и близнецы
        if (ch == 11) {
          c.joinParty('fitz');
          c.joinParty('zanoba');
          if (g == 'manatite_hydra') {
            c.joinParty('paul');
            c.joinParty('roxy');
            c.setActiveParty(['hero', 'rudeus', 'paul', 'roxy']);
          }
        }
        c.startBattleDev(g);
        final b = c.battle!;
        fight(c);
        final hp = b.party.fold<int>(0, (a, m) => a + m.hp);
        final max = b.party.fold<int>(0, (a, m) => a + m.maxHp);
        report.add('БОСС гл.$ch $g: ${b.outcome.name}, раундов ${b.round}, здоровье отряда ${(100 * hp / max).round()}%');
        if (b.round < 3) problems.add('босс $g падает слишком быстро');
      }
    }
    // Орстед: беспечный отряд может и не выстоять, но обороняющийся — обязан
    for (final careful in [false, true]) {
      c.newGame('Тест', skipPrologue: true);
      play(c);
      c.devSetChapter(13);
      while (c.state.hero.level < GameController.expectedLevel(13)) {
        c.devLevelUp();
      }
      spendPoints(c);
      for (final it in gear[13]!) {
        c.state.addItem(it);
        c.equip('hero', it);
      }
      c.state.setFlag('armor_done');
      c.state.setFlag('armor_q', 2);
      for (final m in c.state.partySheets) {
        m.restore();
      }
      c.startBattleDev('orsted13');
      final b = c.battle!;
      careful ? defend(c) : fight(c);
      final hp = b.party.fold<int>(0, (a, m) => a + m.hp);
      final max = b.party.fold<int>(0, (a, m) => a + m.maxHp);
      report.add('ОРСТЕД (${careful ? 'оборона' : 'атака'}): ${b.outcome.name}, раундов ${b.round - 1}, '
          'здоровье отряда ${(100 * hp / max).round()}%');
      if (careful && b.outcome != BattleOutcome.won) problems.add('Орстеда не выстоять даже в обороне');
      if (careful && hp * 10 > max * 9) problems.add('Орстед слишком слабый: отряд почти не ранен');
    }
    // ignore: avoid_print
    print(report.join('\n'));
    expect(problems, isEmpty);
  });

  test('глава 8: Красная Челюсть, Орстед, прощание с Руйердом, Фиттоа, уход Эрис', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(7);
    c.state.setFlag('ch7_done');
    c.teleport('millishion', 'entry');
    final north = mapDefs['millishion']!.warps.firstWhere((w) => w.toMap == 'red_jaw');
    expect(c.onWarp(north), isTrue);
    play(c);
    expect(c.state.chapter, 8);
    final jaw = mapDefs['red_jaw']!;
    final toFittoa = jaw.warps.firstWhere((w) => w.toMap == 'fittoa_ruins');
    expect(c.onWarp(toFittoa), isFalse, reason: 'сначала — ущелье');
    play(c);

    c.onTrigger(jaw.triggers.firstWhere((t) => t.scene == 'orsted_meet'));
    play(c, prefer: ['говорил с нами во сне', 'Закрыть брата']);
    expect(c.state.flag('orsted_met'), isTrue);
    expect(c.state.flag('took_blow'), isTrue);
    expect(c.state.party, contains('ruijerd'));

    c.onTrigger(jaw.triggers.firstWhere((t) => t.scene == 'ruijerd_farewell'));
    play(c, prefer: ['Обещаю']);
    expect(c.state.party, isNot(contains('ruijerd')));
    expect(c.state.has('superd_fang'), isTrue);

    expect(c.onWarp(toFittoa), isTrue);
    play(c);
    expect(c.state.flag('fittoa_ok'), isTrue);
    c.teleport('refugee_hq', 'entry');
    c.interactNpc(npc('refugee_hq', 'alphonse'));
    play(c, prefer: ['Обнять', 'Посидеть рядом', 'Она вернётся', 'В Широн']);
    expect(c.state.flag('eris_left'), isTrue);
    expect(c.state.party, isNot(contains('eris')));
    expect(c.state.has('eris_letter'), isTrue);
    expect(c.state.flag('path_shirone'), isTrue);
    expect(c.state.flag('ch8_done'), isTrue);
    expect(c.state.flag('ach_homecoming'), isTrue);
  });

  test('арена, свой дом, коллекции и состязания', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(3);
    c.teleport('roa', 'entry');

    // арена: первый ранг
    c.godMode = true;
    c.interactNpc(npc('roa', 'roa_arena'));
    play(c, prefer: ['Бой: Ранг E']);
    c.godMode = false;
    expect(c.state.flagValue('arena_rank'), 1);

    // дом: купить, мебель, сундук, грядка, кровать
    c.state.money = 6000;
    c.interactNpc(npc('roa', 'roa_realtor'));
    play(c, prefer: ['Купить дом']);
    expect(c.state.flag('house_owned'), isTrue);
    c.interactNpc(npc('roa', 'roa_realtor'));
    play(c, prefer: ['Грядка']);
    c.interactNpc(npc('roa', 'roa_realtor'));
    play(c, prefer: ['Большая кровать']);
    expect(c.state.flag('house_garden'), isTrue);
    expect(c.state.flag('house_bed'), isTrue);
    final door = mapDefs['roa']!.warps.firstWhere((w) => w.toMap == 'house_roa');
    expect(c.onWarp(door), isTrue);
    expect(c.state.mapId, 'house_roa');

    c.state.addItem('ore_iron', 5);
    final house = mapDefs['house_roa']!;
    c.interactObject(house.objects.firstWhere((o) => o.id == 'house_roa_storage'));
    play(c, prefer: ['Сложить']);
    expect(c.state.count('ore_iron'), 0);
    expect(c.state.storage['ore_iron'], 5);
    // тот же сундук — в доме Миллишиона
    c.teleport('house_millis', 'entry');
    c.interactObject(mapDefs['house_millis']!.objects.firstWhere((o) => o.id == 'house_millis_storage'));
    play(c, prefer: ['Забрать всё']);
    expect(c.state.count('ore_iron'), 5);

    final herbs = c.state.count('herb');
    c.interactObject(house.objects.firstWhere((o) => o.id == 'house_roa_garden'));
    play(c, prefer: ['Собрать']);
    expect(c.state.count('herb'), herbs + 3);
    c.interactObject(house.objects.firstWhere((o) => o.id == 'house_roa_bed'));
    play(c, prefer: ['Спать до утра']);
    expect(c.state.flagValue('rested_day'), c.state.day + 1);

    // коллекции: набор Буэны
    for (final e in cardSetById['buena']!.enemies) {
      c.state.bestiary[e] = 3;
    }
    final money = c.state.money;
    c.claimSet('buena');
    expect(c.state.flag('set_buena'), isTrue);
    expect(c.state.money, money + cardSetById['buena']!.money);
    c.state.addItem('golden_fish');
    expect(c.state.flag('treasure_golden_fish'), isTrue);

    // состязания
    c.openContest('archery');
    c.finishContest(46);
    expect(c.state.flagValue('best_archery'), 46);
    expect(c.state.flag('ach_archer'), isTrue);
    c.openContest('race');
    c.finishContest(1);
    expect(c.state.flagValue('best_race'), 1);
  });

  test('глава 9: север, «Ответная стрела», настрой Рудеуса, ледяной дух и письмо из Раноа', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(8);
    while (c.state.hero.level < GameController.expectedLevel(9)) {
      c.devLevelUp();
    }
    spendPoints(c);
    c.state.setFlag('ch8_done');
    c.state.setFlag('path_shirone');
    c.state.party.remove('ruijerd');
    c.state.party.remove('eris');
    c.teleport('fittoa_ruins', 'entry');
    final north = mapDefs['fittoa_ruins']!.warps.firstWhere((w) => w.toMap == 'north_road');
    expect(c.onWarp(north), isFalse, reason: 'выбран другой путь');
    play(c, prefer: ['Идти на север']);
    expect(c.state.flag('path_north'), isTrue);
    expect(c.onWarp(north), isTrue);
    play(c);
    expect(c.state.chapter, 9);
    expect(c.rudeusMood, 20);

    c.interactNpc(npc('north_road', 'wolf_cub'));
    play(c, prefer: ['Освободить']);
    expect(c.state.pet, 'snow_wolf');
    expect(c.rudeusMood, 28);

    final toRosen = mapDefs['north_road']!.warps.firstWhere((w) => w.toMap == 'rosenberg');
    expect(c.onWarp(toRosen), isTrue);
    play(c);
    expect(c.state.flag('rosen_ok'), isTrue);
    c.teleport('rosen_guild', 'entry');
    c.interactNpc(npc('rosen_guild', 'rosen_clerk'));
    play(c);
    c.interactNpc(npc('rosen_guild', 'suzanne'));
    play(c, prefer: ['Заступиться']);
    expect(c.state.flag('arrow_met'), isTrue);
    expect(c.boardRegion, 'north');

    c.teleport('north_road', 'entry');
    final cave = mapDefs['north_road']!.warps.firstWhere((w) => w.toMap == 'ice_cave');
    expect(c.onWarp(cave), isFalse, reason: 'сначала — испытание волками');
    play(c);
    c.godMode = true;
    c.onTrigger(mapDefs['north_road']!.triggers.firstWhere((t) => t.scene == 'wolf_den_fight'));
    play(c);
    expect(c.state.flag('arrow_joined'), isTrue);
    expect(c.onWarp(cave), isTrue);
    play(c);
    c.onTrigger(mapDefs['ice_cave']!.triggers.firstWhere((t) => t.scene == 'ice_boss'));
    final bossLog = play(c, prefer: ['Ты сможешь']);
    c.godMode = false;
    expect(c.state.flag('ice_spirit_done'), isTrue,
        reason: 'mode=${c.mode} map=${c.state.mapId} шагов=${bossLog.length} '
            'враг=${c.battle?.enemies.map((e) => '${e.name}:${e.hp}').join(',')} '
            'отряд=${c.battle?.party.map((p) => '${p.name}:${p.hp}/${p.baseAtk}/${p.magicPower}').join(',')} '
            'последнее=${bossLog.length > 3 ? bossLog.sublist(bossLog.length - 3) : bossLog}');
    expect(c.rudeusMood, greaterThanOrEqualTo(70), reason: 'брат в ударе после пещеры');
    expect(c.state.flag('ach_north'), isTrue);

    c.teleport('rosen_inn', 'entry');
    sleepAtHome();
    play(c, prefer: ['Поехать']);
    expect(c.state.flag('ch9_done'), isTrue);
    expect(c.state.has('ranoa_letter'), isTrue);
  });

  test('глава 10: Раноа — зачисление, Фитц, учёба, Заноба, дуэли, Нанахоси, экзамен, турнир и тайна Фитца', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(9);
    while (c.state.hero.level < GameController.expectedLevel(10)) {
      c.devLevelUp();
    }
    spendPoints(c);
    c.teleport('rosenberg', 'entry');
    final west = mapDefs['rosenberg']!.warps.firstWhere((w) => w.toMap == 'sharia');
    expect(c.onWarp(west), isFalse, reason: 'сначала — письмо из Раноа');
    play(c);
    c.state.setFlag('ch9_done');
    final age0 = c.state.age;
    expect(c.onWarp(west), isTrue);
    final arrival = play(c);
    expect(c.state.chapter, 10, reason: 'map=${c.state.mapId} mode=${c.mode} seen=${arrival.take(4).join(' | ')}');
    expect(c.state.age, age0 + 3, reason: 'прошло три года');

    final dormWarp = mapDefs['sharia']!.warps.firstWhere((w) => w.toMap == 'dorm');
    expect(c.onWarp(dormWarp), isFalse, reason: 'сначала зачисление');
    c.teleport('uni_hall', 'entry');
    c.interactNpc(npc('uni_hall', 'jinas'));
    play(c, prefer: ['Магия огня', 'Язык Бога Битвы']);
    expect(c.state.flag('enrolled'), isTrue);
    expect(c.mySubjects, ['fire', 'lang']);
    c.teleport('sharia', 'entry');
    expect(c.onWarp(dormWarp), isTrue);
    play(c);
    expect(c.state.party, contains('fitz'));

    for (var d = 0; d < 3; d++) {
      c.teleport('uni_hall', 'entry');
      c.interactNpc(npc('uni_hall', 'uni_teacher'));
      play(c, prefer: [d == 1 ? 'Урок: Язык' : 'Урок: Магия огня']);
      expect(c.mode, Mode.lesson);
      c.finishLesson(8);
      c.interactNpc(npc('uni_hall', 'uni_teacher'));
      expect(play(c).join(), contains('На сегодня всё'), reason: 'один урок в день');
      c.state.day++;
    }
    expect(c.state.flagValue('lessons'), 3);
    expect(c.state.lang('fight'), greaterThan(0));

    c.godMode = true;
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'linia'));
    play(c, prefer: ['Никакой дани']);
    expect(c.state.flag('linia_beaten'), isTrue);
    c.interactNpc(npc('sharia', 'ariel'));
    play(c, prefer: ['помощь']);
    expect(c.state.flag('ariel_met'), isTrue);
    c.interactNpc(npc('sharia', 'cliff'));
    play(c, prefer: ['Принять вызов']);
    expect(c.state.flag('cliff_beaten'), isTrue);

    c.teleport('dorm', 'entry');
    c.interactNpc(npc('dorm', 'zanoba'));
    play(c, prefer: ['Сделаем фигурку']);
    c.interactObject(mapDefs['dorm']!.objects.firstWhere((o) => o.id == 'workbench'));
    play(c, prefer: ['Лепить']);
    expect(c.mode, Mode.lesson);
    c.finishLesson(9);
    expect(c.state.has('figure_fine'), isTrue);
    c.interactNpc(npc('dorm', 'zanoba'));
    play(c, prefer: ['Фигурку мастера']);
    expect(c.state.flag('zanoba_joined'), isTrue);
    expect(c.state.party, containsAll(['hero', 'rudeus', 'fitz', 'zanoba']));

    c.teleport('uni_library', 'entry');
    c.interactNpc(npc('uni_library', 'nanahoshi_lib'));
    play(c, prefer: ['Японию']);
    expect(c.state.flag('nanahoshi_japan'), isTrue);
    c.state.addItem('frost_crystal');
    c.state.addItem('crystal_shard', 3);
    c.state.addItem('ghost_dust', 2);
    c.interactNpc(npc('uni_library', 'nanahoshi_lib'));
    play(c, prefer: ['Начать опыт']);
    expect(c.state.flag('nanahoshi_exp'), isTrue);
    expect(c.state.has('nanahoshi_charm'), isTrue);

    c.teleport('sharia', 'entry');
    c.interactObject(mapDefs['sharia']!.objects.firstWhere((o) => o.id == 'club_board'));
    play(c, prefer: ['исследовательский']);
    c.teleport('uni_library', 'entry');
    c.interactObject(mapDefs['uni_library']!.objects.firstWhere((o) => o.id == 'lab_desk'));
    play(c, prefer: ['Исследовать']);
    expect(c.mode, Mode.lesson);
    c.finishLesson(7);
    expect(c.state.flagValue('research_day'), c.state.day + 1);

    // экзамен: огонь после уроков — уже «Высший», можно подтвердить
    c.teleport('uni_hall', 'entry');
    c.interactNpc(npc('uni_hall', 'jinas'));
    play(c, prefer: ['Экзамен: Огонь']);
    expect(c.mode, Mode.lesson);
    expect(c.lessonExam, isTrue);
    c.finishLesson(8);
    play(c);
    expect(c.state.hero.certs['fire'], greaterThanOrEqualTo(2));
    expect(c.state.flag('ach_diploma'), isTrue);

    c.teleport('sharia', 'entry');
    for (var r = 0; r < 4; r++) {
      c.interactNpc(npc('sharia', 'duel_master'));
      play(c, prefer: ['Вступить', 'Круг 1', 'Круг 2', 'Полуфинал', 'Финал']);
    }
    expect(c.state.flagValue('tourney'), 4);
    expect(c.state.has('uni_crest'), isTrue);
    c.godMode = false;

    c.teleport('dorm', 'entry');
    sleepAtHome();
    play(c, prefer: ['Обнять']);
    expect(c.state.flag('fitz_revealed'), isTrue);
    expect(c.state.flag('ch10_done'), isTrue);
    expect(c.state.flag('ach_old_friend'), isTrue);
  });

  test('резерв отряда: пятый спутник ждёт в резерве, замена в меню, опыт резерву', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(10);
    for (final id in ['fitz', 'zanoba', 'sara']) {
      c.joinParty(id);
    }
    expect(c.state.party.length, 4);
    expect(c.state.reserve, ['sara']);
    c.swapMember('zanoba');
    expect(c.state.reserve, containsAll(['sara', 'zanoba']));
    c.swapMember('sara');
    expect(c.state.party, contains('sara'));
    c.swapMember('zanoba');
    expect(c.state.reserve, contains('zanoba'), reason: 'в бою уже четверо');
    final xp0 = c.state.characters['zanoba']!.xp;
    c.godMode = true;
    c.startBattleDev('wolves2');
    fight(c);
    c.godMode = false;
    expect(c.state.characters['zanoba']!.xp, greaterThan(xp0));
    c.setActiveParty(['hero', 'rudeus', 'zanoba']);
    expect(c.state.party, ['hero', 'rudeus', 'zanoba']);
    expect(c.state.reserve, containsAll(['fitz', 'sara']));
    final saved = GameState.fromJson(c.state.toJson());
    expect(saved.reserve, containsAll(['fitz', 'sara']));
  });

  test('год в Раноа и глава 11: письмо Пола, Лапан, лабиринт, Рокси, сферы, страж, глубины, гидра, Пол спасён', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(10);
    while (c.state.hero.level < GameController.expectedLevel(11)) {
      c.devLevelUp();
    }
    spendPoints(c);
    for (final f in ['ch10_done', 'enrolled', 'ariel_met', 'cliff_beaten', 'linia_beaten', 'nanahoshi_met', 'nanahoshi_exp',
        'fitz_revealed', 'zanoba_joined', 'fitz_met', 'beat_fitz_meet', 'beat_fitz_reveal']) {
      c.state.setFlag(f);
    }
    c.joinParty('fitz');
    c.joinParty('zanoba');
    c.godMode = true;
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'ariel'));
    play(c, prefer: ['Мы будем там']);
    expect(c.state.flag('assassins_done'), isTrue);
    expect(c.state.has('ariel_ring'), isTrue);
    c.interactNpc(npc('sharia', 'cliff'));
    play(c, prefer: ['Держать барьер']);
    expect(c.mode, Mode.lesson);
    c.finishLesson(8);
    play(c);
    expect(c.state.flag('cliff_barrier'), isTrue);
    c.interactNpc(npc('sharia', 'linia'));
    play(c, prefer: ['Отработаете']);
    expect(c.state.flag('linia_debt_done'), isTrue);
    c.godMode = false;

    final age0 = c.state.age;
    c.teleport('dorm', 'entry');
    sleepAtHome();
    play(c);
    expect(c.state.chapter, 11);
    expect(c.state.age, age0 + 1);

    c.teleport('uni_library', 'entry');
    c.interactObject(mapDefs['uni_library']!.objects.firstWhere((o) => o.id == 'summon_circle'));
    play(c, prefer: ['Встать в круг']);
    expect(c.state.mapId, 'rapan');
    c.checkBeats();
    play(c);
    c.teleport('rapan_tavern', 'entry');
    c.interactNpc(npc('rapan_tavern', 'paul_rapan'));
    play(c, prefer: ['Расскажи']);
    expect(c.state.flag('paul_joined'), isTrue);
    expect([...c.state.party, ...c.state.reserve], containsAll(['paul', 'talhand']));
    expect(c.state.party.length, 4);
    c.teleport('rapan', 'entry');
    c.interactNpc(npc('rapan', 'old_explorer'));
    play(c, prefer: ['Как её победить']);
    expect(c.state.flag('hydra_lore'), isTrue);
    c.state.addItem('manatite_shard', 3);
    c.interactObject(mapDefs['rapan']!.objects.firstWhere((o) => o.id == 'talhand_forge'));
    play(c, prefer: ['Молот']);
    expect(c.state.has('manatite_breaker'), isTrue);

    c.teleport('begaritt_dunes', 'entry');
    expect(c.onWarp(mapDefs['begaritt_dunes']!.warps.firstWhere((w) => w.toMap == 'lab_f1')), isTrue);
    play(c);
    expect(c.state.mapId, 'lab_f1');
    final seal = mapDefs['lab_f1']!.objects.firstWhere((o) => o.kind == ObjKind.barrier);
    expect(seal.when!(c.state), isTrue, reason: 'печать закрыта');
    for (final o in mapDefs['lab_f1']!.objects.where((o) => o.kind == ObjKind.plate)) {
      c.stepOnObject(o);
    }
    expect(seal.when!(c.state), isFalse, reason: 'все плиты опущены — печать открыта');
    c.onTrigger(mapDefs['lab_f1']!.triggers.first);
    play(c);
    expect(c.state.flag('roxy_found'), isTrue);
    expect([...c.state.party, ...c.state.reserve], contains('roxy'));
    c.trapHit();
    expect(c.state.partySheets.every((m) => m.hp >= 1), isTrue);

    expect(c.onWarp(mapDefs['lab_f1']!.warps.firstWhere((w) => w.at == 'down')), isTrue);
    c.orbPress('blue');
    expect(c.state.flagValue('orb_seq'), 0);
    for (final o in GameController.orbOrder) {
      c.orbPress(o);
    }
    expect(c.state.flag('lab_orbs_done'), isTrue);
    final down = mapDefs['lab_f2']!.warps.firstWhere((w) => w.at == 'down');
    expect(c.onWarp(down), isFalse, reason: 'сначала страж');
    play(c);
    c.godMode = true;
    c.onTrigger(mapDefs['lab_f2']!.triggers.first);
    play(c);
    expect(c.state.flag('guardian_done'), isTrue);
    c.godMode = false;

    expect(c.onWarp(down), isTrue);
    expect(GameController.deepFloors, contains(c.state.mapId));
    expect(c.state.flagValue('lab_depth'), 1);
    final deep1 = c.state.mapId;
    final pad = mapDefs[deep1]!.warps.firstWhere((w) => w.toMap == '@pad');
    expect(c.onWarp(pad), isTrue);
    expect(c.state.mapId, deep1);
    expect(c.onWarp(mapDefs[deep1]!.warps.firstWhere((w) => w.at == 'down')), isTrue);
    expect(c.state.mapId, isNot(deep1), reason: 'следующий зал — другой');
    expect(c.onWarp(mapDefs[c.state.mapId]!.warps.firstWhere((w) => w.at == 'down')), isTrue);
    expect(c.state.mapId, 'lab_hydra');
    c.state.reveal('lab_hydra', 18, 24, 36, 28, 5);
    expect(c.state.explored('lab_hydra', 18, 24, 36), isTrue);
    expect(c.state.explored('lab_hydra', 2, 2, 36), isFalse);
    expect(GameState.fromJson(c.state.toJson()).explored('lab_hydra', 18, 24, 36), isTrue);

    c.godMode = true;
    c.onTrigger(mapDefs['lab_hydra']!.triggers.first);
    play(c, prefer: ['молотом']);
    c.godMode = false;
    expect(c.state.flag('hydra_done'), isTrue);
    expect(c.state.flag('paul_saved'), isTrue);
    expect(c.state.flag('ch11_done'), isTrue);
    expect([...c.state.party, ...c.state.reserve], contains('paul'));
    expect(c.state.flag('ach_father'), isTrue);
  });

  test('гидра без подготовки — Пол погибает, как в каноне', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(11);
    for (final id in ['paul', 'roxy', 'talhand']) {
      c.joinParty(id);
    }
    c.teleport('lab_hydra', 'entry');
    c.godMode = true;
    c.onTrigger(mapDefs['lab_hydra']!.triggers.first);
    final seen = play(c);
    c.godMode = false;
    expect(seen.join(), isNot(contains('молотом')));
    expect(c.state.flag('paul_died'), isTrue);
    expect([...c.state.party, ...c.state.reserve], isNot(contains('paul')));
    expect(c.state.flag('ch11_done'), isTrue);
  });

  test('праздник из прошлой жизни: ёлка в Буэне, звезда у Пола и дома, бант Фитца', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    // глава 2: зимнее утро после рождения сестёр
    c.devSetChapter(2);
    c.state.setFlag('sisters_born');
    while (c.state.season != 3) {
      c.state.day++;
    }
    c.teleport('greyrat_house', 'hero_wake');
    c.sleep();
    c.checkBeats(wake: true);
    var seen = play(c, prefer: ['Мандарины', 'Огоньки', 'Ледяные', 'Покажи', 'Звезды', 'Где бы']);
    expect(c.state.flag('yolka_first'), isTrue);
    expect(c.state.flagValue('fest_name'), 2);
    expect(seen.any((l) => l.contains('«День Звезды»')), isTrue, reason: 'название праздника подставляется в реплики');
    expect(c.state.has('snow_scarf'), isTrue);
    final tree = mapDefs['greyrat_house']!.objects.firstWhere((o) => o.id == 'yolka_house');
    expect(c.objectAvailable(tree), isTrue);

    // глава 7: Пол показывает звезду
    c.playScene('paul_meet');
    seen = play(c, prefer: ['Встать между', 'Встать рядом', 'скучали', 'Обещаю']);
    expect(c.state.flag('star_shown'), isTrue);

    // глава 10: бант с тремя петлями — и развязка с ним
    c.playScene('yolka_dorm');
    play(c, prefer: ['Промолчать']);
    expect(c.state.flag('bow_noticed'), isTrue);
    c.playScene('fitz_reveal');
    seen = play(c, prefer: ['Бант с тремя']);
    expect(seen.any((l) => l.contains('И МОЛЧАЛ')), isTrue);

    // глава 11–12: звезда возвращается домой, с Полом и без
    c.playScene('yolka_star11');
    play(c, prefer: ['Взять']);
    expect(c.state.count('wooden_star'), 1);
    for (final alive in [true, false]) {
      c.state.flags.remove('paul_saved');
      if (alive) c.state.setFlag('paul_saved');
      c.playScene('yolka_home');
      seen = play(c, prefer: ['Правда', 'Обнять']);
      expect(seen.any((l) => l.contains('АВТОРСКАЯ')), alive);
      expect(seen.any((l) => l.contains('Он бы сказал, что криво')), !alive);
      expect(seen.any((l) => l.contains('Она поправляет звезду')), isTrue);
    }
    expect(c.state.count('wooden_star'), 1, reason: 'звезда одна');
    // старый сейв без первой ёлки: звезду находит Лилия
    c.state.flags.remove('star_given');
    c.state.items.remove('wooden_star');
    c.playScene('yolka_home');
    play(c);
    expect(c.state.count('wooden_star'), 1);
  });

  test('глава 12: возвращение, дом с привидениями, сёстры, Зенит, Пол, огород, ужины, спарринг, шашки и гость из будущего',
      () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(11);
    while (c.state.hero.level < GameController.expectedLevel(12)) {
      c.devLevelUp();
    }
    for (final id in ['paul', 'roxy', 'talhand']) {
      c.joinParty(id);
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    for (final f in ['ch11_done', 'hydra_done', 'paul_saved']) {
      c.state.setFlag(f);
    }
    c.teleport('uni_library', 'entry');
    expect(c.onWarp(mapDefs['uni_library']!.warps.first), isTrue);
    play(c);
    expect(c.state.chapter, 12);

    final door = mapDefs['sharia']!.warps.firstWhere((w) => w.toMap == 'family_home');
    expect(c.onWarp(door), isFalse, reason: 'сначала купить дом');
    play(c);
    c.state.money = 5000;
    c.interactNpc(npc('sharia', 'sharia_realtor'));
    play(c, prefer: ['Купить']);
    expect(c.state.flag('ghost_house_bought'), isTrue);
    expect(c.onWarp(door), isTrue);
    c.teleport('family_basement', 'entry');
    c.godMode = true;
    c.onTrigger(mapDefs['family_basement']!.triggers.first);
    play(c);
    c.godMode = false;
    expect(c.state.flag('house_cleared'), isTrue);
    expect(c.state.homeMap, 'family_home');

    c.teleport('family_home', 'entry');
    c.interactNpc(npc('family_home', 'norn_home'));
    play(c, prefer: ['не разговариваете', 'не обязана']);
    expect(c.state.flag('sisters_ok'), isTrue);
    c.interactNpc(npc('family_home', 'norn_home'));
    play(c, prefer: ['университет', 'позанимаемся']);
    expect(c.mode, Mode.lesson);
    c.finishLesson(7);
    play(c);
    expect(c.state.flag('norn_ok'), isTrue);
    c.interactNpc(npc('family_home', 'zenith_home'));
    play(c, prefer: ['колыбельную']);
    expect(c.state.flag('zenith_care'), isTrue);
    c.teleport('family_yard', 'entry');
    c.interactNpc(npc('family_yard', 'paul_yard'));
    play(c, prefer: ['Как ты']);
    expect(c.state.flag('paul_home_done'), isTrue);

    // огород
    c.state.addItem('seed_carrot');
    final plot = mapDefs['family_yard']!.objects.firstWhere((o) => o.id == 'plot_0');
    c.interactObject(plot);
    play(c, prefer: ['Морковь']);
    expect(c.state.flagValue('plot0_seed'), 2);
    c.state.day += 2;
    c.interactObject(plot);
    play(c, prefer: ['Собрать']);
    expect(c.state.count('carrot'), greaterThanOrEqualTo(3));

    // ужины и дела по дому
    c.teleport('family_home', 'entry');
    c.state.clock = 18 * 60;
    c.state.addItem('pumpkin_pie', 3);
    final table = mapDefs['family_home']!.objects.firstWhere((o) => o.id == 'family_table');
    for (var d = 0; d < 2; d++) {
      c.interactObject(table);
      play(c, prefer: ['Подать']);
      c.state.day++;
    }
    c.interactNpc(npc('family_home', 'aisha_home'));
    play(c, prefer: ['Помочь по дому', 'воды']);
    expect(c.state.flagValue('family_mood'), greaterThanOrEqualTo(40));

    // спарринг и шашки
    c.openFamilyGame('spar', 'paul');
    c.applyPending();
    expect(c.mode, Mode.spar);
    c.finishSpar(10);
    expect(c.state.flagValue('best_spar'), 10);
    c.state.money = 5000;
    c.interactNpc(npc('family_home', 'aisha_home'));
    play(c, prefer: ['Обустроить', 'Игровой']);
    expect(c.state.flag('fh_game_table'), isTrue);
    c.openFamilyGame('checkers', 'aisha');
    c.applyPending();
    expect(c.mode, Mode.checkers);
    expect(c.checkersLevel, 2);
    c.finishCheckers(true);
    expect(c.state.flag('ach_checkers_aisha'), isTrue);

    sleepAtHome();
    play(c);
    expect(c.state.flag('ch12_done'), isTrue);
    expect(c.state.has('future_diary'), isTrue);
  });

  test('доспех, «Нарушение магии» и бой на выживание', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.state.hero.level < GameController.expectedLevel(13)) {
      c.devLevelUp();
    }
    spendPoints(c);
    for (final it in ['scorpion_blade', 'desert_cloak']) {
      c.state.addItem(it);
      c.equip('hero', it);
    }
    // без доспеха кнопки нет
    c.startBattleDev('orsted13');
    expect(c.battle!.armorTurns, 0);
    expect(c.battle!.canArmor(c.battle!.party.first), isFalse);
    defend(c);
    c.state.setFlag('armor_done');
    c.state.setFlag('armor_q', 2);
    for (final m in c.state.partySheets) {
      m.restore();
    }
    c.startBattleDev('orsted13');
    final b = c.battle!;
    expect(b.armorTurns, 4);
    final hero = b.party.first;
    final mp = hero.mp;
    expect(b.canArmor(hero), isTrue);
    for (var i = 0; i < b.party.length; i++) {
      c.command(i == 0 ? const ArmorCmd() : const DefendCmd());
    }
    expect(hero.has(Status.armored), isTrue);
    expect(hero.mp, mp - Battle.armorDrain);
    expect(b.canArmor(hero), isFalse, reason: 'доспех — раз за бой');
    c.battleContinue();
    defend(c);
    expect(b.outcome, BattleOutcome.won);
    expect(b.survived, isTrue);
    expect(b.xpReward, greaterThan(0));
    // «Нарушение магии» Орстеда (третий раунд) погасило доспех
    expect(hero.has(Status.armored), isFalse);

    // приём Орстеда сбивает заклинание
    c.state.hero.perks.add('o_disturb');
    expect(c.state.hero.knownTechniques.any((t) => t.id == 'o_disturb'), isTrue);
    for (final m in c.state.partySheets) {
      m.restore();
    }
    c.startBattleDev('apostle_den');
    final b2 = c.battle!;
    final mage = b2.enemies.firstWhere((e) => e.enemy!.id == 'apostle_mage');
    for (var i = 0; i < b2.party.length; i++) {
      c.command(i == 0 ? TechCmd('o_disturb', mage.key) : const DefendCmd());
    }
    expect(c.roundLog.any((l) => l.contains('сорвано')), isTrue, reason: c.roundLog.join('\n'));
    c.battleContinue();
    fight(c);
  });

  test('глава 13: дневник, сон, доспех, Орстед, Эрис, задания Орстеда и жизнь дома', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.state.hero.level < GameController.expectedLevel(13)) {
      c.devLevelUp();
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    for (final it in ['scorpion_blade', 'desert_cloak']) {
      c.state.addItem(it);
      c.equip('hero', it);
    }
    expect(c.state.chapter, 13);
    expect(c.state.homeMap, 'family_home');
    c.teleport('family_home', 'entry');
    c.playScene('ch13_start');
    play(c, prefer: ['Хорошо. Я помогу', 'Промолчать']);
    expect(c.state.flag('hg13_trust'), isTrue);
    expect(c.state.has('hitogami_charm'), isTrue);
    expect(c.state.flag('ch13_started'), isTrue);

    // мастерская: манатита не хватает — Клифф докладывает камнями
    c.teleport('family_basement', 'entry');
    expect(c.npcVisible(npc('family_basement', 'zanoba_ws')), isTrue);
    c.state.items.remove('manatite_shard');
    c.state.addItem('manatite_shard');
    c.state.money = 5000;
    c.interactNpc(npc('family_basement', 'zanoba_ws'));
    play(c, prefer: ['Расскажи', 'заменить']);
    expect(c.mode, Mode.armor);
    expect(c.state.count('manatite_shard'), 0);
    expect(c.state.money, 5000 - 2 * 500);
    c.finishArmor(12);
    play(c);
    expect(c.state.flagValue('armor_q'), 3);
    expect(c.state.has('magic_armor'), isTrue);
    expect(c.state.flag('ach_armor_master'), isTrue);

    // Нанахоси советует говорить прямо
    c.teleport('uni_library', 'entry');
    c.interactNpc(npc('uni_library', 'nanahoshi_lib'));
    play(c);
    expect(c.state.flag('nana13'), isTrue);

    // восточные ворота — в лес
    final east = mapDefs['sharia']!.warps.firstWhere((w) => w.toMap == 'sharia_woods');
    c.teleport('sharia', 'from_woods');
    expect(c.onWarp(east), isTrue);
    expect(c.state.mapId, 'sharia_woods');
    final woods = mapDefs['sharia_woods']!;
    final fightTrig = woods.triggers.firstWhere((t) => t.scene == 'orsted13_fight');
    expect(c.triggerReady(woods.triggers.firstWhere((t) => t.scene == 'clearing_wait')), isFalse);
    expect(c.triggerReady(fightTrig), isTrue);
    final office = woods.warps.firstWhere((w) => w.toMap == 'orsted_office');
    expect(c.onWarp(office), isFalse, reason: 'контора Орстеда пока заперта');
    play(c);

    // бой на выживание; честный ответ по совету Нанахоси; признание и разбитый амулет
    for (final m in c.state.partySheets) {
      m.restore();
    }
    c.onTrigger(fightTrig);
    play(c, prefer: ['не верим', 'Признаться', 'Разбить'], defensive: true);
    expect(c.state.flag('orsted13_honest'), isTrue);
    expect(c.state.flag('orsted13_held'), isTrue);
    expect(c.state.flag('orsted13_done'), isTrue);
    expect(c.state.flag('charm_broken'), isTrue);
    expect(c.state.has('hitogami_charm'), isFalse);
    expect(c.state.count('orsted_bracelet'), 2);
    expect(c.state.party.contains('eris') || c.state.reserve.contains('eris'), isTrue);
    final eris = c.state.characters['eris']!;
    expect(eris.level, greaterThanOrEqualTo(c.state.hero.level - 2), reason: 'Эрис вернулась сильной');
    expect(eris.weapon, 'eris_blade');
    expect(c.state.flag('ach_dragon_endure'), isTrue);

    // задания Орстеда
    c.teleport('sharia_woods', 'office_front');
    expect(c.onWarp(office), isTrue);
    final mentor = npc('orsted_office', 'orsted_mentor');
    c.interactNpc(mentor);
    play(c, prefer: ['Какое задание']);
    expect(c.state.flag('o_task1'), isTrue);
    final trader = npc('sharia', 'apostle_trader');
    expect(c.npcVisible(trader), isTrue);
    c.godMode = true;
    c.state.clock = 12 * 60;
    c.interactNpc(trader);
    play(c, prefer: ['после заката']);
    expect(c.state.flag('o_task1_won'), isFalse, reason: 'днём апостол осторожен');
    c.state.clock = 21 * 60;
    c.interactNpc(trader);
    play(c, prefer: ['белое пространство']);
    expect(c.state.flag('o_task1_won'), isTrue);
    expect(c.npcVisible(trader), isFalse);
    c.interactNpc(mentor);
    play(c, prefer: ['Доложить']);
    expect(c.state.flag('o_task1_done'), isTrue);
    expect(c.state.hero.perks.contains('o_disturb'), isTrue);
    expect(c.state.characters['rudeus']!.perks.contains('o_disturb'), isTrue);
    c.interactNpc(mentor);
    play(c, prefer: ['Какое задание']);
    expect(c.state.flag('o_task2'), isTrue);
    final golem = woods.triggers.firstWhere((t) => t.scene == 'golem_test');
    expect(c.triggerReady(golem), isTrue);
    expect(c.triggerReady(fightTrig), isFalse, reason: 'с Орстедом уже не дерёмся');
    c.teleport('sharia_woods', 'entry');
    c.onTrigger(golem);
    play(c);
    expect(c.state.flag('o_task2_won'), isTrue);
    c.interactNpc(mentor);
    play(c, prefer: ['Доложить']);
    expect(c.state.hero.perks.contains('o_grab'), isTrue);
    c.interactNpc(mentor);
    play(c, prefer: ['Какое задание']);
    expect(c.state.has('orsted_letter'), isTrue);
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'ariel'));
    play(c);
    expect(c.state.flag('o_task3_done'), isTrue);
    expect(c.state.has('orsted_letter'), isFalse);
    c.godMode = false;
    c.interactNpc(mentor);
    play(c);
    expect(c.state.flag('ch13_done'), isTrue);
    expect(c.state.flag('ach_unseen_move'), isTrue);

    // спарринг с Орстедом
    c.openFamilyGame('spar', 'orsted');
    c.applyPending();
    expect(c.mode, Mode.spar);
    expect(c.sparWindup, lessThan(0.6));
    c.finishSpar(6);
    expect(c.state.flag('orsted_spar_good'), isTrue);

    // гости: в какой-то из ближайших дней заходит Орстед
    c.teleport('family_home', 'entry');
    var found = false;
    for (var d = 0; d < 30 && !found; d++) {
      if (guestToday(c.state) == 'orsted') {
        found = true;
      } else {
        c.state.day++;
      }
    }
    expect(found, isTrue);
    final guest = npc('family_home', 'guest_orsted');
    expect(c.npcVisible(guest), isTrue);
    expect(c.npcVisible(npc('family_home', 'guest_cliff')), isFalse, reason: 'гость в день — один');
    c.interactNpc(guest);
    play(c, prefer: ['Поговорить']);
    expect(c.state.flagValue('gv_orsted'), 1);

    // утренние события: за неделю что-нибудь да случится
    final before = c.state.flagValue('home_events');
    for (var d = 0; d < 7; d++) {
      sleepAtHome();
      play(c);
    }
    expect(c.state.flagValue('home_events'), greaterThan(before));
    expect(homeEventFor(c.state) == null || c.state.mapId == 'family_home', isTrue);

    // поручения семьи
    c.interactNpc(npc('family_home', 'aisha_home'));
    play(c, prefer: ['Чем тебе помочь']);
    expect(c.state.quests['fam_aisha_fish']?.status, 'active');
    c.state.addItem('fish', 3);
    c.interactNpc(npc('family_home', 'aisha_home'));
    play(c, prefer: ['Сдать поручение']);
    expect(c.state.quests['fam_aisha_fish']?.status, 'done');
    c.interactNpc(npc('family_home', 'norn_home'));
    play(c, prefer: ['Чем тебе помочь']);
    expect(c.state.quests['fam_norn_book']?.status, 'active');
    c.teleport('uni_library', 'entry');
    c.interactNpc(npc('uni_library', 'librarian'));
    play(c);
    expect(c.state.flag('talked_norn_book'), isTrue);

    // Зенит: по шагу в день
    c.teleport('family_home', 'entry');
    final zen = npc('family_home', 'zenith_home');
    for (var k = 0; k < 12; k++) {
      c.interactNpc(zen);
      play(c, prefer: ['Посидеть']);
      c.state.day++;
    }
    expect(c.state.flag('zen_stage4'), isTrue);
    expect(c.state.has('zenith_scarf'), isTrue);
    expect(c.state.flag('ach_mother_smile'), isTrue);

    // сейв сохраняет всё новое
    await c.saveTo('slot1');
    expect(await c.loadSlot('slot1'), isNull);
    expect(c.state.flag('ch13_done'), isTrue);
    expect(c.state.flagValue('armor_q'), 3);
  });

  test('шашки: обязательное взятие, цепочка, дамка и соперник', () {
    final g = Checkers();
    expect(g.count(1), 12);
    expect(g.count(-1), 12);
    expect(g.moves(1).length, 7);
    // белая шашка бьёт две чёрные цепочкой
    final b = List.filled(64, 0);
    b[5 * 8 + 0] = 1; // (0,5)
    b[4 * 8 + 1] = -1; // (1,4)
    b[2 * 8 + 3] = -1; // (3,2)
    b[7 * 8 + 7] = -1;
    final g2 = Checkers.from(b);
    final caps = g2.moves(1);
    expect(caps.length, 1);
    expect(caps.first.taken.length, 2);
    g2.apply(caps.first);
    expect(g2.count(-1), 1);
    // дамка на последней линии
    final b3 = List.filled(64, 0);
    b3[1 * 8 + 2] = 1;
    b3[7 * 8 + 7] = -1;
    final g3 = Checkers.from(b3);
    expect(g3.apply(g3.moves(1).firstWhere((m) => m.path.last ~/ 8 == 0)), isTrue);
    // все уровни соперника находят ход
    for (var lvl = 0; lvl < 3; lvl++) {
      expect(Checkers().aiMove(lvl, math.Random(lvl)), isNotNull);
    }
    // сильный соперник берёт шашку, если может
    final b4 = List.filled(64, 0);
    b4[2 * 8 + 1] = -1;
    b4[3 * 8 + 2] = 1;
    b4[7 * 8 + 0] = 1;
    final g4 = Checkers.from(b4);
    expect(g4.aiMove(2, math.Random(1))!.taken, isNotEmpty);
  });

  test('мини-игра урока зависит от предмета', () {
    expect(GameController.lessonKindFor('fire'), 'needle');
    expect(GameController.lessonKindFor('wind'), 'catch');
    expect(GameController.lessonKindFor('heal'), 'rhythm');
    expect(GameController.lessonKindFor('lang'), 'runes');
    expect(GameController.lessonKindFor('water'), 'mana');
  });

  test('авто-распределение очков по роли', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(5);
    c.devLevelUp();
    final r = c.state.characters['rudeus']!;
    final before = r.stat(Stat.intel);
    expect(r.statPoints, greaterThan(0));
    c.autoAllocate('rudeus');
    expect(r.statPoints, 0);
    expect(r.stat(Stat.intel), greaterThan(before));
    c.autoAllocate('hero');
    expect(c.state.hero.statPoints, 0);
  });

  test('алхимия, рост питомца, зимние забавы и розыск', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(3);
    c.teleport('roa', 'entry');
    c.interactNpc(npc('roa', 'roa_alchemist'));
    play(c, prefer: ['Научиться']);
    expect(c.state.flag('alchemy_learned'), isTrue);
    c.state.addItem('herb', 10);
    final potion = brews.firstWhere((b) => b.result == 'potion');
    final before = c.state.count('potion');
    for (var i = 0; i < 4; i++) {
      c.brew(potion);
    }
    expect(c.state.count('potion'), before + 4);
    expect(c.alchemyLv, 2);
    expect(c.canBrew(brews.firstWhere((b) => b.result == 'elixir')), isFalse);

    // питомец растёт и кусает в бою
    c.state.pets.add('dog');
    c.state.pet = 'dog';
    c.state.setFlag('petxp_dog', 45);
    expect(petLevel(c.state.flags, 'dog'), 3);
    c.godMode = true;
    c.startBattleDev('wolves2');
    expect(c.battle!.petPower, greaterThan(0));
    fight(c);
    c.godMode = false;
    expect(c.state.flagValue('petxp_dog'), greaterThan(45));

    // розыск: взять, победить, получить награду
    c.teleport('guild', 'entry');
    final b = bountyById['wolf']!;
    c.takeBounty(b);
    expect(c.bountyState(b), 1);
    c.teleport('forest', 'entry');
    expect(c.mapDef.spawns.any((sp) => sp.id == b.spawnId && sp.when!(c.state)), isTrue);
    c.state.defeated[b.spawnId] = -1;
    expect(c.bountyState(b), 2);
    final money = c.state.money;
    c.claimBounty(b);
    expect(c.bountyState(b), 3);
    expect(c.state.money, money + b.money);

    // зимние забавы
    c.openContest('snowball');
    c.finishContest(9);
    expect(c.state.flagValue('best_snowball'), 9);
    c.openContest('sled');
    c.finishContest(7);
    expect(c.state.flagValue('best_sled'), 7);
  });
  test('мир: путь героя, Забытая башня, руны, тайники, болтовня, события в дороге, элиты', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.state.hero.level < GameController.expectedLevel(13)) {
      c.devLevelUp();
    }
    spendPoints(c);
    while (c.mode == Mode.dialogue) {
      play(c);
    }

    // путь героя: выбор, усиление, смена в гильдии за деньги
    c.state.hero.perks.removeWhere((p) => p.startsWith('class'));
    c.playScene('class_choice');
    play(c, prefer: ['Страж']);
    expect(c.state.hero.heroClass, 'guard');
    c.playScene('class_up');
    play(c);
    expect(c.state.hero.classTier2, isTrue);
    c.state.money = 100000;
    c.playScene('class_change');
    play(c, prefer: ['Мечник']);
    expect(c.state.hero.heroClass, 'sword');
    expect(c.state.hero.classTier2, isTrue, reason: 'второй шаг пути сохраняется при смене');
    expect(c.state.money, lessThan(100000));

    // дорога к башне: восточные ворота Шарии и лес
    final east = mapDefs['sharia']!.warps.firstWhere((w) => w.at == 'exit_east_zone');
    expect(east.when!(c.state), isTrue);
    c.teleport('sharia_woods', 'entry');
    final path = c.mapDef.warps.firstWhere((w) => w.at == 'tower_path_zone');
    expect(c.onWarp(path), isFalse, reason: 'в первый раз — табличка у входа');
    play(c, prefer: ['Войти']);
    expect(c.state.mapId, 'tower_f1');

    // болтовня в пути: при переходе на карту отряд перебрасывается парой фраз
    c.banter.clear();
    final down = c.mapDef.warps.firstWhere((w) => w.at == 'down');
    expect(c.onWarp(down), isTrue);
    expect(c.state.mapId, 'sharia_woods');
    c.banter.clear();
    expect(c.onWarp(path), isTrue);
    expect(c.state.mapId, 'tower_f1');
    expect(c.banter, isNotEmpty, reason: 'в башне Рудеус говорит про руны');
    for (var i = 0; i < 10 && c.banter.isNotEmpty; i++) {
      c.nextBanter();
    }
    expect(c.banter, isEmpty);

    // руны: неверный порядок сбрасывает, верный — снимает печать
    final seal = c.mapDef.objects.firstWhere((o) => o.id == 'tower_seal_f1');
    expect(c.objectAvailable(seal), isTrue);
    c.runePress('f1', 'water');
    expect(c.state.flagValue('rune_f1_seq'), 0);
    c.runePress('f1', 'fire');
    c.runePress('f1', 'water');
    expect(c.state.flag('tower_f1_open'), isFalse);
    c.runePress('f1', 'wind');
    expect(c.state.flag('tower_f1_open'), isTrue);
    expect(c.objectAvailable(seal), isFalse, reason: 'печать снята');

    // тайник по подсказке из записки; «Чутьё на клады» удваивает добычу
    c.state.hero.perks.add('treasure_sense');
    final fangs = c.state.count('superd_fang');
    c.interactObject(c.mapDef.objects.firstWhere((o) => o.id == 'secret_t1'));
    expect(c.state.flagValue('secrets_found'), 1);
    expect(c.state.count('superd_fang'), fangs + 2);

    // второй этаж: вверх не пустит Водяной страж
    c.teleport('tower_f2', 'entry');
    final up2 = c.mapDef.warps.firstWhere((w) => w.at == 'up');
    expect(c.onWarp(up2), isFalse);
    c.state.setFlag('tower_f2_boss');
    expect(c.onWarp(up2), isTrue);
    expect(c.state.mapId, 'tower_f3');
    c.teleport('tower_top', 'entry');
    final chest = c.mapDef.objects.firstWhere((o) => o.id == 'chest_top0');
    expect(chest.when!(c.state), isFalse, reason: 'сундуки на вершине — после архимага');
    c.state.setFlag('archmage_done');
    expect(chest.when!(c.state), isTrue);

    // события в дороге: примерно каждая третья поездка
    c.state.money = 100000;
    c.mode = Mode.explore;
    var events = 0;
    for (var i = 0; i < 9; i++) {
      c.teleport(i.isEven ? 'sharia' : 'roa', 'entry');
      c.travel(i.isEven ? 'roa' : 'sharia', 'entry');
      if (c.mode == Mode.dialogue) {
        events++;
        play(c, prefer: ['Откупиться', 'Посадить', 'Проехать мимо', 'Ехать дальше']);
      }
      c.mode = Mode.explore;
    }
    expect(events, inInclusiveRange(1, 6));
    expect(c.state.flagValue('road_events'), events);

    // элитные монстры: детерминированно, иногда, но не всегда
    c.teleport('forest', 'entry');
    final sp = c.mapDef.spawns.firstWhere((s) => s.respawnDays > 0);
    var elites = 0;
    for (var d = 0; d < 36; d++) {
      c.state.day = d;
      if (c.isElite(sp)) elites++;
    }
    expect(elites, greaterThan(0));
    expect(elites, lessThan(36));

    // ряды отряда сохраняются
    c.setRow('rudeus', false);
    expect(c.isBack('rudeus'), isFalse);
    c.setRow('rudeus', true);
    expect(c.isBack('rudeus'), isTrue);
  });

  test('личное задание Эрис: элитный враг, спарринг, награда и усиленное умение', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.setFlag('orsted13_done');
    c.joinParty('eris');
    c.playScene('party_talk');
    play(c, prefer: ['Эрис (личное)']);
    expect(c.state.flagValue('pq_eris'), 1);
    c.state.setFlag('elite_kills', c.state.flagValue('elite_kills') + 1);
    c.playScene('party_talk');
    play(c, prefer: ['Эрис (личное)']);
    expect(c.state.flagValue('pq_eris'), 2);
    c.state.setFlag('eris_spar7');
    c.playScene('party_talk');
    play(c, prefer: ['Эрис (личное)']);
    expect(c.state.flagValue('pq_eris'), 3);
    expect(c.state.has('eris_ribbon'), isTrue);
    expect(c.state.flag('sig2_eris'), isTrue);
  });
  test('глава 14: Перугиус, засада, Арс, Люк, гроссбух, знать, ночь с Обером и Рейдой, банкет', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(14);
    while (c.state.hero.level < GameController.expectedLevel(14)) {
      c.devLevelUp();
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    for (final it in ['asura_guard_sword', 'asura_guard_mail']) {
      c.state.addItem(it);
      c.equip('hero', it);
    }
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.setActiveParty(['hero', 'rudeus', 'eris']);
    expect(c.state.chapter, 14);

    // утро: письмо Ариэль
    c.teleport('family_home', 'entry');
    c.playScene('ch14_start');
    play(c);
    expect(c.state.flag('ch14_started'), isTrue);

    // совет в университете
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'ariel'));
    play(c, prefer: ['Люк, ты какой-то']);
    expect(c.state.flag('ariel14_plan'), isTrue);
    expect(c.state.flag('luke_noticed'), isTrue);

    // круг Орстеда → Небесная крепость → Перугиус и испытание Арманфи
    c.teleport('sharia_woods', 'circle_front');
    c.interactObject(obj('sharia_woods', 'sky_circle'));
    play(c, prefer: ['В Небесную крепость']);
    expect(c.state.mapId, 'sky_fortress');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    final exitSky = mapDefs['sky_fortress']!.warps.first;
    expect(c.onWarp(exitSky), isFalse, reason: 'без слова Перугиуса двери закрыты');
    c.godMode = true;
    c.interactNpc(npc('sky_fortress', 'perugius'));
    play(c, prefer: ['Чтобы у Асуры', 'Принять испытание']);
    c.godMode = false;
    expect(c.state.flag('perugius14_done'), isTrue);
    expect(c.state.flag('arumanfi_won'), isTrue);
    expect(perugiusFavor(c.state), 2);
    expect(c.state.has('perugius_brooch'), isTrue);
    expect(c.state.mapId, 'sharia_woods');

    // отправление в Асуру
    c.interactObject(obj('sharia_woods', 'sky_circle'));
    play(c, prefer: ['Отправиться в Асуру', 'Готовы']);
    expect(c.state.mapId, 'asura_road');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    expect(c.state.flag('ghislaine14_met'), isTrue);
    final toArs = mapDefs['asura_road']!.warps.firstWhere((w) => w.toMap == 'ars');
    expect(c.onWarp(toArs), isFalse, reason: 'сначала засада');

    // засада: ловушка Рудеуса
    for (final m in c.state.partySheets) {
      m.restore();
    }
    final ambush = mapDefs['asura_road']!.triggers.firstWhere((t) => t.scene == 'road_ambush14');
    expect(c.triggerReady(ambush), isTrue);
    c.godMode = true;
    c.onTrigger(ambush);
    play(c, prefer: ['Ловушка Рудеуса']);
    c.godMode = false;
    expect(c.state.flag('ambush14_done'), isTrue);
    expect(c.state.flag('ambush_trap'), isTrue);

    // Арс
    expect(c.onWarp(toArs), isTrue);
    expect(c.state.mapId, 'ars');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    expect(c.state.flag('ars_arrived'), isTrue);
    expect(arsTasksDone(c.state), isFalse);

    // Люк: прощение
    c.interactNpc(npc('ars', 'luke14'));
    play(c, prefer: ['Ты сам сказал нам правду']);
    expect(c.state.flag('luke_forgiven'), isTrue);
    expect(c.state.has('notos_blade'), isTrue);

    // знать
    c.state.money = 10000;
    c.interactNpc(npc('ars', 'noble_a'));
    play(c, prefer: ['пожертвование']);
    c.state.setFlag('visited_fittoa_ruins');
    c.interactNpc(npc('ars', 'noble_b'));
    play(c, prefer: ['лагере беженцев']);
    c.interactNpc(npc('ars', 'noble_c'));
    play(c, prefer: ['Позвать Эрис']);
    expect(noblesWon(c.state), 3);
    expect(c.state.money, 8000);

    // гроссбух в подвале Дариуса
    c.interactObject(obj('ars', 'darius_door'));
    play(c, prefer: ['Спуститься']);
    expect(c.state.mapId, 'darius_manor');
    c.interactObject(obj('darius_manor', 'darius_ledger_chest'));
    play(c, prefer: ['Взять Эрис за руку']);
    expect(c.state.has('darius_ledger'), isTrue);
    expect(c.state.flag('eris_calm'), isTrue);
    expect(c.state.mapId, 'ars');
    expect(arsTasksDone(c.state), isTrue);
    expect(supporters(c.state), 5);

    // ночь: Обер и Рейда, Орстед; потом банкет и конец главы
    c.teleport('ars_palace', 'entry');
    c.godMode = true;
    c.interactNpc(npc('ars_palace', 'ariel_room14'));
    play(c, prefer: ['Всё готово', 'Держаться', 'Двери зала', 'Пилемон', 'Знать из салона', 'Отдать гроссбух Эрис', 'Выслушать',
        'Потому что нас двое', 'И нас двое']);
    c.godMode = false;
    expect(c.state.flag('night14_done'), isTrue);
    expect(c.state.has('isolde_charm'), isTrue);
    expect(c.state.flag('perugius_came'), isTrue);
    expect(c.state.flag('banquet14_done'), isTrue);
    expect(c.state.has('ariel_seal'), isTrue);
    expect(c.state.has('asura_guard_sword'), isTrue);
    expect(c.state.flag('ch14_done'), isTrue);
    expect(c.travelSpots.any((t) => t.map == 'ars'), isTrue, reason: 'Арс открыт для поездок');
    expect(c.state.bestiary.containsKey('auber'), isTrue);
  });

  test('глава 14, другие выборы: Перугиус обижен, Люк — двойной агент, Эрис в ярости', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(14);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.godMode = true;
    c.state.setFlag('ariel14_plan');
    c.teleport('sky_fortress', 'entry');
    c.interactNpc(npc('sky_fortress', 'perugius'));
    play(c, prefer: ['Так велел Бог Драконов', 'Принять испытание']);
    expect(c.state.flag('perugius_offended'), isTrue);
    expect(perugiusFavor(c.state), 1, reason: 'обида, но победа над Арманфи');
    expect(c.state.has('perugius_brooch'), isFalse);
    c.state.setFlag('asura_departed');
    c.state.setFlag('ambush14_done');
    c.teleport('ars', 'entry');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.interactNpc(npc('ars', 'luke14'));
    play(c, prefer: ['Подыграй ему']);
    expect(c.state.flag('luke_double'), isTrue);
    expect(c.state.has('notos_blade'), isFalse);
    c.interactObject(obj('ars', 'darius_door'));
    play(c, prefer: ['Спуститься']);
    c.interactObject(obj('darius_manor', 'darius_ledger_chest'));
    play(c, prefer: ['Отпустить её']);
    expect(c.state.flag('eris_rage'), isTrue);
    expect(c.state.flag('ledger_done'), isTrue);
    for (final id in ['noble14_a', 'noble14_b', 'noble14_c']) {
      c.playScene(id);
      play(c, prefer: ['законная', 'потом', 'не главное', 'Ариэль — законная', 'Она станет']);
    }
    expect(noblesWon(c.state), 0);
    expect(arsTasksDone(c.state), isTrue);
    expect(supporters(c.state), 1);
    c.teleport('ars_palace', 'entry');
    c.interactNpc(npc('ars_palace', 'ariel_room14'));
    final seen = play(c, prefer: ['Всё готово', 'Держаться', 'Двери зала', 'Продолжить', 'Никто', 'Самому', 'Выслушать']);
    c.godMode = false;
    expect(seen.any((l) => l.contains('Люк передал')), isTrue, reason: 'двойной агент — Рейда пришла раньше');
    expect(c.state.flag('ch14_done'), isTrue);
    expect(c.state.has('ariel_seal'), isFalse, reason: 'мало сторонников — без печати');
  });
  test('удобство: повтор хода, скорость боя из старых настроек, справка «как играть»', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(5);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.startBattleDev('wolves2');
    expect(c.canRepeat, isFalse, reason: 'в первом раунде повторять нечего');
    final b = c.battle!;
    while (c.battlePhase == BattlePhase.choosing) {
      c.command(AttackCmd(b.enemies.firstWhere((e) => e.alive).key));
    }
    c.battleContinue();
    if (b.outcome == BattleOutcome.ongoing) {
      expect(c.canRepeat, isTrue);
      final round = b.round;
      c.repeatLast();
      expect(b.round, greaterThan(round), reason: 'раунд сыгран теми же командами');
    }
    fight(c);
    expect(Settings.fromJson({'fastBattle': true}).battleSpeed, 2);
    expect(Settings.fromJson({}).battleSpeed, 1);
    expect(Settings.fromJson({'battleSpeed': 3}).battleSpeed, 3);
    c.showHint('combo');
    c.showHint('combo');
    expect(c.hintQueue.where((h) => h == 'combo').length, 1);
    c.closeHint();
    for (final h in helpTopics) {
      expect(h.text.length, greaterThan(40), reason: h.id);
    }
  });

  test('рассказы за Эрис и Пола, летописец и легенды, катакомбы, Зал воспоминаний', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(14);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.godMode = true;
    // рассказ Эрис: в бою только Эрис (и Гислен), после — отряд как был
    final partyBefore = [...c.state.party];
    c.state.setFlag('orsted13_done');
    expect(erisStoryReady(c.state), isTrue);
    c.playScene('interlude_eris');
    play(c);
    expect(c.state.bestiary.containsKey('nina'), isTrue, reason: 'Эрис победила Нину');
    expect(c.state.characters.containsKey('ghislaine'), isTrue, reason: 'Гислен дралась рядом');
    expect(c.state.party.contains('ghislaine'), isFalse, reason: 'но в отряд не вступила');
    expect(c.state.flag('interlude_eris_done'), isTrue);
    expect(c.partyOverride, isNull);
    expect(c.state.party, partyBefore);
    // рассказ Пола
    c.joinParty('paul');
    c.joinParty('talhand');
    c.playScene('interlude_paul');
    play(c);
    expect(c.state.flag('interlude_paul_done'), isTrue);
    expect(c.state.has('paul_letter'), isTrue);

    // летописец: слухи → легенда появляется на карте
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'chronicler'));
    play(c, prefer: ['лес за восточными']);
    expect(heardOf(c.state, 'legend_stag'), isTrue);
    final sp = mapDefs['sharia_woods']!.spawns.firstWhere((x) => x.id == 'legend_stag');
    c.teleport('sharia_woods', 'entry');
    expect(c.spawnActive(sp), isTrue);
    c.startBattleDev('legend_stag');
    fight(c);
    expect(legendBeaten(c.state, 'legend_stag'), isTrue);
    expect(c.state.has('stag_crown'), isTrue);

    // катакомбы: люк открыт после главы 14, рычаги снимают решётку
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.setFlag('ch14_done');
    c.state.setFlag('beat_ars_arrival');
    c.teleport('ars', 'entry');
    c.interactObject(obj('ars', 'catacomb_hatch'));
    play(c, prefer: ['Спуститься в катакомбы']);
    expect(c.state.mapId, 'catacombs_f1');
    final gate = obj('catacombs_f1', 'crypt_gate');
    expect(c.objectAvailable(gate), isTrue);
    c.interactObject(obj('catacombs_f1', 'crypt_lever_a'));
    play(c, prefer: ['Потянуть']);
    c.interactObject(obj('catacombs_f1', 'crypt_lever_b'));
    play(c, prefer: ['Потянуть']);
    expect(c.objectAvailable(gate), isFalse);

    // Зал воспоминаний: побеждённый босс — снова
    c.state.bestiary['slime_king'] = 1;
    c.playScene('arena');
    play(c, prefer: ['Зал воспоминаний', 'Король слизней']);
    expect(c.medalMask('slime_king'), greaterThan(0));
    c.godMode = false;
  });

  test('дом Грейратов: комнаты дают бонусы; руна вырезается из ядра', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.money = 50000;
    c.state.addItem('ore_iron', 10);
    c.state.addItem('herb', 10);
    c.upgradeHome('training');
    c.upgradeHome('pantry');
    expect(c.homeLevel('training'), 1);
    expect(c.homeLevel('pantry'), 1);
    final potions = c.state.count('potion');
    c.teleport('family_home', 'beds');
    c.sleep();
    expect(c.state.count('potion'), potions + 1, reason: 'кладовая дала зелье утром');
    final price = c.forgePrice(1000);
    c.state.addItem('ore_copper', 2);
    c.upgradeHome('workshop');
    expect(c.forgePrice(1000), lessThan(price));
    c.state.addItem('katana');
    c.state.addItem('elite_core');
    final atk = effAtk(itemById['katana']!);
    c.carveRune('katana', runes[0]);
    expect(effAtk(itemById['katana']!), atk + 4);
    expect(c.state.count('elite_core'), 0);
    for (final g in galleryShots) {
      expect(g.actors, isNotEmpty, reason: g.id);
    }
  });

  test('глава 15: Орстед, Кисирика и Бадигади, Некросс и Атофе, Каменный лес и Руйерд, Гиз', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    // глава 14 пройдена → через пару дней дома письмо Орстеда
    c.devSetChapter(14);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.setFlag('ch14_done');
    c.state.setFlag('ch14_done_day', c.state.day);
    c.teleport('family_home', 'beds');
    sleepAtHome();
    play(c);
    expect(c.state.chapter, 14, reason: 'на следующее утро ещё рано');
    sleepAtHome();
    play(c);
    expect(c.state.chapter, 15);
    expect(c.state.flag('ch15_started'), isTrue);

    c.devSetChapter(15);
    while (c.state.hero.level < GameController.expectedLevel(15)) {
      c.devLevelUp();
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.setActiveParty(['hero', 'rudeus', 'eris']);
    c.godMode = true;

    // Орстед: союзники
    c.teleport('orsted_office', 'entry');
    c.interactNpc(npc('orsted_office', 'orsted_mentor'));
    play(c, prefer: ['Атофе послушает']);
    expect(c.state.flag('orsted15_done'), isTrue);

    // круг → Рикарис
    c.teleport('sharia_woods', 'circle_front');
    c.interactObject(obj('sharia_woods', 'sky_circle'));
    play(c, prefer: ['На Демонический континент']);
    expect(c.state.mapId, 'rikarisu');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    expect(c.state.flag('beat_rikarisu15'), isTrue);

    // Кисирика и Бадигади
    c.state.addItem(kishirikaFood.first);
    c.interactNpc(npc('rikarisu', 'kishirika15'));
    play(c, prefer: ['Накормить', 'Идём вместе']);
    expect(c.state.flag('kishirika15_done'), isTrue);
    expect(c.state.flag('kishirika15_fed'), isTrue);
    expect(c.state.characters.containsKey('badigadi'), isTrue);
    expect([...c.state.party, ...c.state.reserve], contains('badigadi'));
    expect(c.travelSpots.any((t) => t.map == 'rikarisu'), isTrue);

    // Некросс: ворота, Мур, Атофе
    c.interactNpc(npc('rikarisu', 'caravan15'));
    play(c, prefer: ['В Некросс']);
    expect(c.state.mapId, 'necross');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    final hall = mapDefs['necross']!.warps.firstWhere((w) => w.toMap == 'necross_hall');
    expect(c.onWarp(hall), isFalse, reason: 'без победы над рыцарями двери заперты');
    c.playScene('necross_gate');
    play(c, prefer: ['Мы готовы']);
    expect(c.state.flag('necross_gate_done'), isTrue);
    c.interactNpc(npc('necross', 'moore15'));
    play(c);
    c.teleport('necross_hall', 'entry');
    c.interactNpc(npc('necross_hall', 'atofe15'));
    final seenA = play(c, prefer: ['Нашу', 'Сразиться с Атофе', 'Пойдём с нами']);
    expect(c.state.bestiary.containsKey('atofe'), isTrue);
    expect(c.state.flag('atofe_ally'), isTrue, reason: seenA.join('\n'));
    expect(c.state.has('atofe_gauntlet'), isTrue);
    expect(c.state.flag('atofe_joined'), isTrue);
    expect(c.state.characters.containsKey('atofe'), isTrue);

    // Каменный лес: налёт, Руйерд
    c.teleport('rikarisu', 'circle15_front');
    c.interactNpc(npc('rikarisu', 'caravan15'));
    play(c, prefer: ['В Каменный лес']);
    expect(c.state.mapId, 'stone_forest');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.setFlag('promise_superd');
    c.state.addItem('superd_fang');
    c.interactNpc(npc('stone_forest', 'stone_elder15'));
    play(c, prefer: ['Встать на защиту']);
    expect(c.state.flag('stone_raid_done'), isTrue);
    expect(c.state.has('stone_heart'), isTrue);
    c.interactNpc(npc('stone_forest', 'ruijerd15'));
    final seenR = play(c, prefer: ['Показать клык', 'Эрис рядом', 'Я обещал']);
    expect(seenR.any((l) => l.contains('Я ждал')), isTrue, reason: 'обещание из главы 8 помнят');
    expect(c.state.flag('ruijerd15_done'), isTrue);
    expect([...c.state.party, ...c.state.reserve], contains('ruijerd'));
    expect(allies15(c.state), isTrue);
    expect(c.state.objective, contains('таверну'));

    // таверна: Гиз → сон → конец главы
    c.teleport('rik_inn', 'entry');
    c.interactNpc(npc('rik_inn', 'geese15'));
    play(c, prefer: ['А тебе зачем', 'Гиз»']);
    expect(c.state.flag('hid_from_geese'), isTrue);
    expect(c.state.flag('told_geese'), isFalse);
    expect(c.state.flag('ch15_done'), isTrue);
    expect(c.state.flag('suspect_geese'), isTrue);

    // доклад Орстеду
    c.teleport('orsted_office', 'entry');
    c.interactNpc(npc('orsted_office', 'orsted_mentor'));
    play(c);
    expect(c.state.flag('orsted15_report'), isTrue);
    expect(c.state.objective, contains('Бихейрил'));
    c.godMode = false;
  });

  test('побочные задания после главы 14: выборы и награды', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(15);
    while (c.state.hero.level < GameController.expectedLevel(15)) {
      c.devLevelUp();
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.godMode = true;
    void fightGroup(String g) {
      c.startBattleDev(g);
      fight(c);
      while (c.mode == Mode.dialogue || c.mode == Mode.battle) {
        play(c);
      }
    }

    // наёмники Линии и Пурсены
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'linia'));
    play(c, prefer: ['Пойдём. Где обоз']);
    expect(c.state.quests['sq_merc']?.status, 'active');
    c.teleport('sharia_woods', 'entry');
    c.interactNpc(npc('sharia_woods', 'merc_wagon'));
    play(c, prefer: ['Драться', 'Всё — отряду']);
    expect(c.state.flag('merc_generous'), isTrue);
    c.teleport('sharia', 'entry');
    c.interactNpc(npc('sharia', 'linia'));
    play(c);
    expect(c.state.quests['sq_merc']?.status, 'done');
    expect(c.state.has('merc_badge'), isTrue);

    // беженцы Фиттоа: через Ариэль
    c.teleport('ars', 'entry');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.interactNpc(npc('ars', 'lenora_after'));
    play(c, prefer: ['О чём вы', 'Попросить Ариэль']);
    expect(c.state.flag('refugees_ask_ariel'), isTrue);
    c.teleport('ars_palace', 'entry');
    c.interactNpc(npc('ars_palace', 'ariel_throne'));
    play(c);
    expect(c.state.flag('talked_refugees_housed'), isTrue);
    c.teleport('ars', 'entry');
    c.interactNpc(npc('ars', 'lenora_after'));
    play(c, prefer: ['Беженцы устроены']);
    expect(c.state.quests['sq_refugees']?.status, 'done');

    // дезертиры на тракте: милосердие
    c.interactNpc(npc('ars', 'euclid_after'));
    play(c, prefer: ['Что случилось']);
    expect(c.state.quests['sq_bridge']?.status, 'active');
    fightGroup('darius_remnants');
    c.interactNpc(npc('ars', 'euclid_after'));
    play(c, prefer: ['Дезертиры разогнаны', 'Дать шанс']);
    expect(c.state.quests['sq_bridge']?.status, 'done');
    expect(c.state.has('euclid_ring'), isTrue);
    expect(c.state.flag('deserters_mercy'), isTrue);

    // пропавший студент: правда
    c.teleport('uni_hall', 'entry');
    c.state.setFlag('lesson_day', c.state.day + 1);
    c.interactNpc(npc('uni_hall', 'uni_teacher'));
    play(c, prefer: ['Найдём']);
    expect(c.state.quests['sq_student']?.status, 'active');
    c.teleport('tower_f1', 'entry');
    c.interactNpc(npc('tower_f1', 'lost_student'));
    play(c, prefer: ['Скажем правду']);
    c.teleport('uni_hall', 'entry');
    final rings = c.state.count('mana_ring');
    c.interactNpc(npc('uni_hall', 'uni_teacher'));
    play(c);
    expect(c.state.quests['sq_student']?.status, 'done');
    expect(c.state.count('mana_ring'), rings + 1);

    // каменные ящеры: отказ от платы
    c.state.setFlag('ruijerd15_done');
    c.state.setFlag('stone_raid_done');
    c.teleport('stone_forest', 'entry');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.interactNpc(npc('stone_forest', 'stone_elder15'));
    play(c, prefer: ['Прогоним']);
    fightGroup('stone_lizards');
    fightGroup('stone_lizards');
    final money = c.state.money;
    c.interactNpc(npc('stone_forest', 'stone_elder15'));
    play(c, prefer: ['Оставьте себе']);
    expect(c.state.quests['sq_stone']?.status, 'done');
    expect(c.state.flag('stone_refused_pay'), isTrue);
    expect(c.state.money, money);

    // казна Некросса: всё рыцарям
    for (final f in ['necross_gate_done', 'moore15_done', 'atofe_ally']) {
      c.state.setFlag(f);
    }
    c.teleport('necross', 'entry');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.interactNpc(npc('necross', 'moore15'));
    play(c, prefer: ['Вернём']);
    fightGroup('demon_raiders');
    fightGroup('demon_raiders');
    c.interactNpc(npc('necross', 'moore15'));
    play(c, prefer: ['Всё — рыцарям']);
    expect(c.state.quests['sq_moore']?.status, 'done');
    expect(c.state.has('necross_banner'), isTrue);
    c.godMode = false;
  });

  test('мастер пути на 30-м уровне: сцена после боя', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(14);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.hero.perks.addAll(['class_sword', 'class2_sword']);
    c.state.setFlag('class_prompted');
    c.state.setFlag('class2_prompted');
    while (c.state.hero.level < 30) {
      c.devLevelUp();
    }
    c.godMode = true;
    c.startBattleDev('wolves2');
    fight(c);
    final seen = play(c);
    expect(seen.join(' '), contains('Тридцатый уровень'));
    expect(c.state.hero.classTier3, isTrue);
    expect(c.state.flag('class3_prompted'), isTrue);
    c.godMode = false;
  });

  test('глава 16: Орстед, Ирель и Сандор, суперды и сокас, финальная битва, сон и эпилог', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    // глава 15 пройдена → наутро дома Орстед
    c.devSetChapter(15);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.setFlag('ch15_done');
    c.state.setFlag('ch15_done_day', c.state.day);
    c.teleport('family_home', 'beds');
    sleepAtHome();
    play(c);
    expect(c.state.chapter, 16);
    expect(c.state.flag('ch16_started'), isTrue);

    c.devSetChapter(16);
    while (c.state.hero.level < GameController.expectedLevel(16)) {
      c.devLevelUp();
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.godMode = true;

    // Орстед
    c.teleport('orsted_office', 'entry');
    c.interactNpc(npc('orsted_office', 'orsted_mentor'));
    play(c, prefer: ['А ты?']);
    expect(c.state.flag('orsted16_done'), isTrue);

    // круг → Ирель, без Сандора в лес не пускают
    c.teleport('sharia_woods', 'circle_front');
    c.interactObject(obj('sharia_woods', 'sky_circle'));
    play(c, prefer: ['В Бихейрил']);
    expect(c.state.mapId, 'irel');
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    final east = mapDefs['irel']!.warps.firstWhere((w) => w.toMap == 'superd_forest');
    expect(c.onWarp(east), isFalse);
    c.interactNpc(npc('irel', 'sandor16'));
    play(c, prefer: ['Кто сжёг']);
    expect(c.state.flag('sandor_joined'), isTrue);
    expect(c.state.characters.containsKey('sandor'), isTrue);

    // деревня супердов
    c.teleport('superd_forest', 'entry');
    c.playScene('superd_arrival');
    play(c, prefer: ['Руйерд выходит']);
    expect(c.state.flag('superd_met'), isTrue);
    c.interactNpc(npc('superd_forest', 'superd_elder'));
    play(c);
    expect(c.state.flag('sokas_quest'), isTrue);

    // пещера Сокаса: две травы, королева пауков, третья
    c.teleport('sokas_cave', 'entry');
    c.interactObject(obj('sokas_cave', 'sokas_1'));
    play(c);
    c.interactObject(obj('sokas_cave', 'sokas_2'));
    play(c);
    expect(c.objectAvailable(obj('sokas_cave', 'sokas_3')), isFalse, reason: 'третья — за королевой');
    c.playScene('spider_queen_fight');
    play(c);
    expect(c.state.flag('spider_queen_done'), isTrue);
    c.interactObject(obj('sokas_cave', 'sokas_3'));
    play(c);
    expect(c.state.count('sokas_grass'), 3);

    // лечение; Гиз не знал — есть ночь на ловушки
    c.state.setFlag('promise_superd');
    c.teleport('superd_forest', 'entry');
    c.interactNpc(npc('superd_forest', 'superd_elder'));
    play(c, prefer: ['Отдать траву', 'Твоё болото']);
    expect(c.state.flag('superd_cured'), isTrue);
    expect(c.state.flag('superd_fight'), isTrue);
    expect(c.state.flag('bh_trap'), isTrue);
    expect(c.state.has('superd_charm'), isTrue);

    // финальная битва
    c.interactNpc(npc('superd_forest', 'superd_sentinel'));
    final seen = play(c, prefer: ['Готов', 'Суперды не жгли', 'В бой', 'Бадигади выходит', 'Сразиться с Александром', 'Уходи, Гиз']);
    expect(c.state.flag('bh_army_done'), isTrue, reason: seen.take(40).join('\n'));
    expect(c.state.flag('gal_beaten'), isTrue);
    expect(c.state.has('gal_sword'), isTrue);
    expect(c.state.flag('ogre_peace'), isTrue);
    expect(c.state.flag('ogre_badigadi'), isTrue);
    expect(c.state.flag('atofe_came'), isTrue);
    expect(c.state.flag('alexander_beaten'), isTrue);
    expect(c.state.flag('geese_spared'), isTrue);
    expect(c.state.flag('ch16_done'), isTrue);
    expect(c.partyOverride, isNull);
    expect(seen.any((l) => l.contains('Отец')), isTrue);

    // эпилог
    c.teleport('family_home', 'beds');
    sleepAtHome();
    play(c);
    expect(c.state.flag('epilogue_done'), isTrue);
    expect(c.travelSpots.any((t) => t.map == 'irel'), isTrue);
    c.godMode = false;
  });

  test('финал: если Гиз знал — армия больше и готовиться некогда; потерянный бой продолжается с того же места', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(16);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.flags.remove('hid_from_geese');
    c.state.setFlag('told_geese');
    for (final f in ['orsted16_done', 'sandor_joined', 'superd_met', 'sokas_quest']) {
      c.state.setFlag(f);
    }
    c.joinParty('sandor');
    c.state.addItem('sokas_grass', 3);
    c.teleport('superd_forest', 'entry');
    c.interactNpc(npc('superd_forest', 'superd_elder'));
    final seen = play(c, prefer: ['Отдать траву']);
    expect(seen.any((l) => l.contains('Он знал всё')), isTrue);
    expect(c.state.flag('bh_ready'), isTrue);
    expect(c.state.flag('bh_trap'), isFalse);
    // армия уже разбита, Галл побеждён — бой продолжается с Бога Огров
    c.state.setFlag('bh_army_done');
    c.state.setFlag('gal_beaten');
    c.godMode = true;
    c.interactNpc(npc('superd_forest', 'superd_sentinel'));
    final seen2 = play(c, prefer: ['Готов', 'Гиз обманул', 'Сразиться с Александром', 'Отдадим тебя Орстеду']);
    expect(seen2.any((l) => l.contains('Бог Огров')), isTrue);
    expect(seen2.any((l) => l.contains('Ты пришла')), isFalse);
    expect(c.state.flag('geese_to_orsted'), isTrue);
    expect(c.state.flag('ch16_done'), isTrue);
    c.godMode = false;
  });

  test('личные задания Бадигади и Атофе, новые легенды на картах', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(16);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.joinParty('atofe');
    c.state.setFlag('atofe_joined');
    c.playScene('party_talk');
    play(c, prefer: ['Бадигади (личное)']);
    expect(c.state.flagValue('pq_badigadi'), 1);
    c.state.addItem('demon_meat', 5);
    c.playScene('party_talk');
    play(c, prefer: ['Бадигади (личное)']);
    expect(c.state.flagValue('pq_badigadi'), 2);
    c.teleport('rikarisu', 'circle15_front');
    c.checkBeats();
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    expect(c.state.flag('badi_feast_visit'), isTrue);
    c.playScene('party_talk');
    play(c, prefer: ['Бадигади (личное)']);
    expect(c.state.has('badigadi_crown'), isTrue);
    expect(c.state.flag('sig2_badigadi'), isTrue);

    c.playScene('party_talk');
    play(c, prefer: ['Атофе (личное)']);
    expect(c.state.flagValue('pq_atofe'), 1);
    c.state.bestiary['legend_rex'] = 1;
    c.playScene('party_talk');
    play(c, prefer: ['Атофе (личное)']);
    expect(c.state.flagValue('pq_atofe'), 2);
    c.teleport('necross', 'entry');
    c.checkBeats();
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    expect(c.state.flag('atofe_trophy_visit'), isTrue);
    c.playScene('party_talk');
    play(c, prefer: ['Атофе (личное)']);
    expect(c.state.has('immortal_plate'), isTrue);

    for (final id in const ['legend_rex', 'legend_deer']) {
      final l = legendById(id)!;
      expect(mapDefs[l.map]!.spawns.any((sp) => sp.id == l.id), isTrue, reason: l.id);
      expect(groupById[l.id], isNotNull, reason: l.id);
    }
  });

  test('Новая игра+: герой сохраняет силу и вещи, сюжет начинается заново, враги по силам', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    expect(c.canNewGamePlus, isFalse);
    c.devSetChapter(16);
    while (c.state.hero.level < 34) {
      c.devLevelUp();
    }
    for (final m in [...c.state.party, ...c.state.reserve]) {
      c.autoAllocate(m);
    }
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    for (final it in ['pine_blade', 'ranger_mail']) {
      c.state.addItem(it);
      c.equip('hero', it);
    }
    c.state.hero.perks.addAll(['class_sword', 'class2_sword', 'class3_sword']);
    c.state.addItem('elixir', 4);
    c.state.addItem('sokas_grass'); // сюжетная вещь — не переносится
    c.state.addItem('gal_sword');
    c.equip('eris', 'gal_sword'); // вещи спутников вернутся в сумку
    c.state.money = 77777;
    c.state.setFlag('medal_atofe', 7);
    c.state.setFlag('ach_the_end');
    c.state.setFlag('epilogue_done');
    final str = c.state.hero.stat(Stat.str);
    expect(c.canNewGamePlus, isTrue);

    c.newGamePlus();
    final s = c.state;
    expect(c.ngPlus, 1);
    expect(s.flagValue('ng_level'), 34);
    expect(s.chapter, 0);
    expect(s.hero.level, 34);
    expect(s.hero.stat(Stat.str), greaterThanOrEqualTo(str));
    expect(s.hero.weapon, 'pine_blade');
    expect(s.hero.classTier3, isTrue);
    expect(s.money, greaterThanOrEqualTo(77777));
    expect(s.count('elixir'), greaterThanOrEqualTo(4));
    expect(s.has('sokas_grass'), isFalse);
    expect(s.has('gal_sword'), isTrue);
    expect(s.flag('epilogue_done'), isFalse);
    expect(s.flag('ch16_done'), isFalse);
    expect(s.flagValue('medal_atofe'), 7);
    expect(s.flag('ach_the_end'), isTrue);
    expect(s.characters.containsKey('eris'), isFalse);
    expect(s.characters['rudeus']!.level, 33);
    expect(c.canNewGamePlus, isFalse);
    expect(c.enemyScale.hp, greaterThan(10));

    // бои по силам: начало, середина и конец истории
    play(c);
    final problems = <String>[];
    final report = <String>[];
    void tryGroups(List<String> groups, {required bool boss}) {
      // как в настоящем прохождении: к этой главе отряд дорос до ожидаемого уровня
      while (c.state.hero.level < c.targetLevel) {
        c.devLevelUp();
      }
      spendPoints(c);
      for (final g in groups) {
        for (final m in c.state.partySheets) {
          m.restore();
        }
        c.startBattleDev(g);
        final b = c.battle!;
        fight(c);
        final hp = b.party.fold<int>(0, (a, m) => a + m.hp);
        final max = b.party.fold<int>(0, (a, m) => a + m.maxHp);
        report.add('NG+ гл.${c.state.chapter} $g: ${b.outcome.name}, раундов ${b.round}, здоровье ${(100 * hp / max).round()}%');
        if (!boss && b.outcome != BattleOutcome.won) problems.add('NG+ глава ${c.state.chapter}: $g не победить');
        if (!boss && b.round < 2) problems.add('NG+ глава ${c.state.chapter}: $g слишком слабые');
        while (c.mode == Mode.dialogue || c.mode == Mode.battle) {
          play(c);
        }
      }
    }

    c.devSetChapter(2);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    tryGroups(['wolves2'], boss: false);
    tryGroups(['slime_king'], boss: true);
    c.devSetChapter(9);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    tryGroups(['snow_wolves', 'frost_bears'], boss: false);
    tryGroups(['ice_spirit'], boss: true);
    c.devSetChapter(16);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    tryGroups(['forest_wolves', 'biheiril_patrol'], boss: false);
    c.joinParty('sandor');
    tryGroups(['spider_queen', 'alexander'], boss: true);
    // ignore: avoid_print
    print(report.join('\n'));
    expect(problems, isEmpty);
  });

  test('арена: Череда боссов идёт подряд и даёт приз один раз; Зеркало — после эпилога', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(16);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.godMode = true;
    c.playScene('arena');
    final seen = play(c, prefer: ['Череда боссов', 'Малая череда', 'Забрать приз']);
    expect(seen.where((l) => l.contains('Бой ') && l.contains(' из 5')).length, 4);
    expect(c.state.flag('gauntlet_small'), isTrue);
    expect(c.state.has('gauntlet_ribbon'), isTrue);
    for (final b in ['slime_king', 'cyclops', 'fire_spirit', 'kraken', 'ice_spirit']) {
      expect(c.state.bestiary.containsKey(b), isTrue, reason: b);
    }
    c.playScene('arena');
    play(c, prefer: ['Череда боссов', 'Малая череда', 'Поклониться']);
    expect(c.state.count('gauntlet_ribbon'), 1);

    // Зеркало закрыто до эпилога
    c.playScene('arena');
    final before = play(c, prefer: ['Зеркало арены', 'Пока']);
    expect(before.any((l) => l.contains('Зеркало арены')), isFalse);
    expect(c.state.bestiary.containsKey('mirror_self'), isFalse);
    c.state.setFlag('epilogue_done');
    c.playScene('arena');
    play(c, prefer: ['Зеркало арены', 'Забрать осколок']);
    expect(c.state.flag('mirror_done'), isTrue);
    expect(c.state.has('mirror_shard'), isTrue);
    c.godMode = false;
  });

  test('Бездна: этажи подряд, страж и костёр на пятом, рекорд, возврат от костра; сила врагов растёт с этажом', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    expect(c.objectAvailable(obj('sharia_woods', 'abyss_crystal')), isTrue);
    // расписание этажей: каждый пятый — страж, остальные идут по кругу
    expect(abyssGroup(1).$1, abyssFloors[0].$1);
    expect(abyssGroup(4).$1, abyssFloors[3].$1);
    expect(abyssGroup(5).$1, abyssBosses[0].$1);
    expect(abyssGroup(6).$1, abyssFloors[4].$1);
    expect(abyssGroup(10).$1, abyssBosses[1].$1);
    expect(abyssLevel(10), 33);
    expect(EnemyScale.toLevel(from: 10, to: abyssLevel(2)).hp, greaterThan(1));
    expect(EnemyScale.toLevel(from: 33, to: abyssLevel(1)).hp, 1, reason: 'слабее родного уровня враги не становятся');

    // спуск: идём вниз, пока этаж не больше [until], потом — наверх
    void descend(int until, {String first = 'первого этажа'}) {
      for (var i = 0; i < 600 && (c.mode == Mode.dialogue || c.mode == Mode.battle); i++) {
        if (c.mode == Mode.battle) {
          fight(c);
          continue;
        }
        final d = c.dialogue!;
        if (d.choices.isEmpty) {
          c.advance();
          continue;
        }
        final order = abyssFloor(c.state) > until && !d.choices.any((x) => x.text.contains('первого этажа'))
            ? const ['Вернуться наверх']
            : [first, 'Спуститься на этаж', 'Спуститься к стражу', 'Дальше вниз'];
        var pick = d.choices.firstWhere((x) => x.enabled);
        for (final p in order) {
          final m = d.choices.where((x) => x.enabled && x.text.contains(p));
          if (m.isNotEmpty) {
            pick = m.first;
            break;
          }
        }
        c.choose(pick.index);
      }
    }

    while (c.state.hero.level < 34) {
      c.devLevelUp();
    }
    spendPoints(c);
    c.godMode = true;
    c.teleport('sharia_woods', 'clearing');
    c.interactObject(obj('sharia_woods', 'abyss_crystal'));
    descend(5);
    expect(abyssBest(c.state), 5);
    expect(abyssCamp(c.state), 5);
    expect(abyssFloor(c.state), 6);
    expect(c.state.flag('abyss_run'), isFalse);
    expect(c.enemyScale.hp, 1, reason: 'вне Бездны враги обычные');
    expect(c.state.bestiary.containsKey('slime_king'), isTrue, reason: 'страж пятого этажа');
    expect(c.mode, Mode.explore);

    // от костра — сразу шестой этаж и дальше до десятого: особая награда
    c.interactObject(obj('sharia_woods', 'abyss_crystal'));
    descend(10, first: 'от последнего костра');
    expect(abyssBest(c.state), 10);
    expect(abyssCamp(c.state), 10);
    expect(c.state.has('abyss_ring'), isTrue);

    // без бессмертия слабый отряд падает — и ничего не теряет
    c.godMode = false;
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(13);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.state.setFlag('abyss_camp', 10);
    c.state.setFlag('abyss_best', 10);
    c.teleport('sharia_woods', 'clearing');
    final money = c.state.money;
    c.interactObject(obj('sharia_woods', 'abyss_crystal'));
    descend(99, first: 'от последнего костра');
    expect(c.mode, Mode.explore);
    expect(c.state.flag('abyss_run'), isFalse);
    expect(c.state.money, greaterThanOrEqualTo(money));
    expect(c.state.mapId, 'sharia_woods');
    expect(abyssBest(c.state), greaterThanOrEqualTo(10));
  });

  test('Бездна по силам: отряд нужного уровня проходит этажи', () async {
    final report = <String>[];
    final problems = <String>[];
    for (final (ch, floors) in const [(9, [1, 2, 3, 4]), (13, [6, 7, 8]), (16, [9, 11, 12]), (16, [5, 10])]) {
      c.newGame('Тест', skipPrologue: true);
      play(c);
      c.devSetChapter(ch);
      while (c.mode == Mode.dialogue) {
        play(c);
      }
      for (final f in floors) {
        // к этажу отряд дорос до его уровня (но не ниже уровня главы)
        final want = math.max(GameController.expectedLevel(ch), abyssLevel(f));
        while (c.state.hero.level < want) {
          c.devLevelUp();
        }
        spendPoints(c);
        for (final m in c.state.partySheets) {
          m.restore();
        }
        c.state.setFlag('abyss_floor', f);
        c.state.setFlag('abyss_run');
        c.startBattleDev(abyssGroup(f).$1);
        final b = c.battle!;
        fight(c);
        c.state.flags.remove('abyss_run');
        final hp = b.party.fold<int>(0, (a, m) => a + m.hp);
        final max = b.party.fold<int>(0, (a, m) => a + m.maxHp);
        report.add('Бездна этаж $f (${abyssGroup(f).$1}, ур.${abyssLevel(f)}): ${b.outcome.name}, раундов ${b.round}, '
            'здоровье ${(100 * hp / max).round()}%');
        if (f % 5 != 0 && b.outcome != BattleOutcome.won) problems.add('этаж $f не пройти');
        while (c.mode == Mode.dialogue || c.mode == Mode.battle) {
          play(c);
        }
      }
    }
    // ignore: avoid_print
    print(report.join('\n'));
    expect(problems, isEmpty);
  });

  test('ранние истории: воришка, песня соседей, дитя-зверолюд, фонарь, призрак и их отголоски', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    NpcDef who(String map, String id) => mapDefs[map]!.npcs.firstWhere((n) => n.id == id);
    TriggerDef zone(String map, String scene) => mapDefs[map]!.triggers.firstWhere((t) => t.scene == scene);
    c.devSetChapter(3);
    c.state
      ..setFlag('guild_member')
      ..money = 500;
    c.teleport('roa', 'entry');
    c.onTrigger(zone('roa', 'thief_start'));
    play(c, prefer: ['Догнать', 'Отдать ему']);
    expect(c.state.flag('tim_helped'), isTrue);
    expect(c.state.quests['early_thief']!.status, 'done');
    expect(c.npcVisible(who('roa', 'tim')), isTrue);

    c.devSetChapter(5);
    c.state.setFlag('met_ruijerd');
    c.teleport('rikarisu', 'entry');
    c.interactNpc(who('rikarisu', 'oma'));
    play(c, prefer: ['Расскажите']);
    c.state.addItem('hyena_pelt', 3);
    c.interactNpc(who('rikarisu', 'oma'));
    play(c, prefer: ['Спойте']);
    expect(c.state.quests['early_lullaby']!.status, 'done');
    expect(c.state.has('superd_cap'), isTrue);

    c.devSetChapter(7);
    c.teleport('millishion', 'entry');
    c.interactNpc(who('millishion', 'mia'));
    play(c, prefer: ['Где твои', 'Спрятать']);
    expect(c.state.flag('mia_saved'), isTrue);

    c.devSetChapter(8);
    c.teleport('fittoa_ruins', 'entry');
    play(c);
    c.interactNpc(who('fittoa_ruins', 'tim_f'));
    play(c);
    expect(c.state.has('tim_charm'), isTrue);

    c.devSetChapter(9);
    c.teleport('rosenberg', 'entry');
    play(c);
    c.interactNpc(who('rosenberg', 'bernt'));
    play(c, prefer: ['Мы найдём']);
    while (c.state.hero.level < 17) {
      c.devLevelUp();
    }
    c.teleport('north_road', 'entry');
    for (var i = 0; i < 5 && c.state.quests['early_lantern']!.status != 'done'; i++) {
      c.healParty();
      c.onTrigger(zone('north_road', 'lantern_pine'));
      play(c, prefer: ['Сначала согреть']);
    }
    expect(c.state.has('storm_lantern'), isTrue);

    c.devSetChapter(10);
    c.state
      ..setFlag('enrolled')
      ..setFlag('fitz_met')
      ..setFlag('linia_beaten');
    c.teleport('sharia', 'entry');
    c.checkBeats();
    play(c);
    expect(c.state.flag('mia_letter'), isTrue, reason: 'письмо Мии приходит в Шарию');
    c.interactNpc(who('sharia', 'ghost_student'));
    play(c, prefer: ['Мы разберёмся']);
    c.teleport('dorm', 'entry');
    play(c);
    c.state.clock = 22 * 60;
    c.interactObject(mapDefs['dorm']!.objects.firstWhere((o) => o.id == 'dorm_stove'));
    play(c, prefer: ['Молча погладить', 'Расскажем всем']);
    expect(c.state.pets, contains('kitten'));
    expect(c.state.quests['early_ghost']!.status, 'done');
  });

  test('«надеть лучшее» одевает отряд, не теряет вещи и гаснет, когда нечего менять', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.hero
      ..weapon = null
      ..armor = null
      ..accessory = null;
    for (final id in ['iron_sword', 'katana', 'leather_armor']) {
      if (itemById[id] != null) c.state.addItem(id);
    }
    final before = c.state.items.values.fold(0, (a, b) => a + b);
    expect(c.hasBetterGear, isTrue);
    final done = c.equipBest(['hero']);
    expect(done, isNotEmpty);
    expect(c.state.hero.weapon, 'katana');
    final worn = [c.state.hero.weapon, c.state.hero.armor, c.state.hero.accessory].whereType<String>().length;
    expect(c.state.items.values.fold(0, (a, b) => a + b) + worn, before);
    c.equipBest();
    expect(c.hasBetterGear, isFalse);
    expect(c.equipBest(), isEmpty);
  });

  test('блёстки: подбираются раз в день, три обрывка складываются в карту, клад выкапывается', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.chapter = 3;
    c.state.setFlag('visited_roa');
    c.teleport('buena', 'greyrat_front');
    c.checkBeats();
    play(c);
    c.teleport('buena', 'greyrat_front');
    final spots = [...c.finds];
    expect(spots.length, greaterThanOrEqualTo(2));
    final before = c.state.flagValue('finds');
    for (final p in spots) {
      c.stepOnFind(p![0], p[1]);
      c.stepOnFind(p[0], p[1]);
    }
    expect(c.state.flagValue('finds'), before + spots.length, reason: 'каждая — один раз');
    expect(c.finds.whereType<List<int>>(), isEmpty);
    c.state.day++;
    expect(c.finds.whereType<List<int>>(), isNotEmpty, reason: 'утром загораются новые');

    // собираем обрывки по дням
    for (var d = 0; d < 200 && treasureMapOf(c.state) == null; d++) {
      c.state.day++;
      for (final p in [...c.finds]) {
        if (p != null) c.stepOnFind(p[0], p[1]);
      }
    }
    final where = treasureMapOf(c.state);
    expect(where, isNotNull);
    expect(c.state.count('map_scrap'), lessThan(3));
    expect(c.trackable.any((x) => x.$1 == 't:treasure'), isTrue);
    c.teleport(where!, mapDefs[where]!.npcs.isEmpty ? 'entry' : (c.assets.maps[where]!.hasPoint('entry') ? 'entry' : 'greyrat_front'));
    final money = c.state.money;
    final spot = c.treasureSpot!;
    c.track('t:treasure');
    expect(c.goalView!.at, isNotNull);
    c.stepOnFind(spot[0], spot[1]);
    expect(treasureMapOf(c.state), isNull);
    expect(c.state.flagValue('treasures'), 1);
    expect(c.state.money, greaterThan(money));
    expect(c.treasureSpot, isNull);
  });

  test('у каждого, с кем заговорили, есть портрет', () async {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.chapter = 10;
    final faceless = <String>{};
    for (final m in mapDefs.values) {
      for (final n in m.npcs) {
        if (n.sprite.startsWith('mob:') || !c.npcVisible(n)) continue;
        c.teleport(m.id, n.point);
        c.interactNpc(n);
        for (var i = 0; i < 12 && c.mode == Mode.dialogue; i++) {
          final d = c.dialogue!;
          if (d.speaker != null && d.sprite == null) faceless.add('${m.id}/${n.id}: ${d.speaker}');
          if (d.choices.isNotEmpty) break;
          c.advance();
        }
        c.abortScene();
      }
    }
    expect(faceless, isEmpty);
  });

  test('в гостях: войти в дом, познакомиться, выполнить просьбу и выйти', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(3);
    c.teleport('roa', 'entry');
    play(c);
    final door = c.mapDef.warps.firstWhere((w) => w.at == 'house1_door');
    c.onWarp(door);
    expect(c.state.mapId, 'home_roa_house1');
    play(c);
    final marta = c.mapDef.npcs.first;
    c.interactNpc(marta);
    expect(c.dialogue!.speaker, 'Ткачиха Гретта');
    play(c);
    expect(c.state.flag('hw_roa_house1_0'), isFalse, reason: 'шёлка нет — просьба ждёт');
    c.state.addItem('spider_silk', 3);
    final money = c.state.money;
    c.interactNpc(marta);
    for (var i = 0; i < 30 && c.mode == Mode.dialogue; i++) {
      final d = c.dialogue!;
      d.choices.isEmpty ? c.advance() : c.choose(d.choices.firstWhere((x) => x.enabled).index);
    }
    expect(c.state.flag('hw_roa_house1_0'), isTrue);
    expect(c.state.has('spider_silk'), isFalse);
    expect(c.state.money, money + 300);
    expect(c.state.flagValue('home_wishes'), 1);
    // дальше — обычные разговоры, по одному в день
    c.interactNpc(marta);
    expect(c.dialogue, isNotNull);
    play(c);
    c.onWarp(c.mapDef.warps.firstWhere((w) => w.at == 'exit_l'));
    expect(c.state.mapId, 'roa');
  });

  test('прошлые реплики: запоминаются и сказанное, и свой выбор', () {
    c.newGame('Тест');
    expect(c.said, isEmpty);
    final first = c.dialogue!.text;
    for (var i = 0; i < 40 && c.dialogue!.choices.isEmpty; i++) {
      c.advance();
    }
    expect(c.said.first.text, first);
    c.choose(0);
    expect(c.said.last.text, startsWith('→ '));
    play(c);
    expect(c.said.length, lessThanOrEqualTo(80));
  });

  test('музыка: у каждой карты есть своя запись, под ёлкой — праздничный вальс', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    for (final id in mapDefs.keys) {
      c.state.mapId = id;
      for (final hour in [12, 23]) {
        c.state.clock = hour * 60;
        final t = c.currentTrack;
        expect(File('assets/audio/music/$t.ogg').existsSync(), isTrue, reason: '$id → $t');
      }
    }
    c.playScene('yolka_first');
    expect(c.currentTrack, 'holiday');
  });

  test('лавка: пачками, лишнее снаряжение продаётся, нужное остаётся', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.items.clear();
    c.state.money = 10000;
    c.buy('herb', 5);
    expect(c.state.count('herb'), 5);
    expect(c.state.money, 10000 - c.priceOf('herb') * 5);
    // денег хватает только на часть — берём сколько выйдет
    c.state.money = c.priceOf('herb') * 2 + 1;
    c.buy('herb', 5);
    expect(c.state.count('herb'), 7);
    final before = c.state.money;
    c.sell('herb', 100);
    expect(c.state.count('herb'), 0);
    expect(c.state.money, before + c.sellPrice('herb') * 7);
    // железный меч надет, детский — лишний, рапира лучше — остаётся
    for (final m in [...c.state.party, ...c.state.reserve]) {
      final sh = c.state.characters[m]!;
      sh
        ..weapon = 'iron_sword'
        ..armor = 'leather'
        ..accessory = null;
    }
    c.giveItem('wood_sword', 2);
    c.giveItem('cloth', 1);
    c.giveItem('charm', 1);
    c.giveItem('potion', 3);
    expect({for (final (d, n) in c.spareGear) d.id: n}, {'wood_sword': 2, 'cloth': 1}, reason: 'оберег нужен: место пусто');
    final money = c.state.money, sum = c.spareGearMoney;
    c.sellSpareGear();
    expect(c.state.money, money + sum);
    expect(c.spareGear, isEmpty);
    expect(c.state.count('potion'), 3);
    expect(c.state.has('charm'), isTrue);
  });

  test('после поражения и сна герой стоит на свободной клетке, а не в кровати', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    final src = Directory('lib/content').listSync().whereType<File>().map((f) => f.readAsStringSync()).join();
    final homes = {
      for (final m in RegExp(r"(?:setHome|home)\('(\w+)', '(\w+)'\)").allMatches(src)) (m.group(1)!, m.group(2)!),
      for (final d in mapDefs.values)
        for (final w in d.warps)
          if (mapDefs.containsKey(w.toMap)) (w.toMap, w.toPoint),
    };
    expect(homes.length, greaterThan(60));
    for (final (map, point) in homes) {
      expect(c.assets.maps[map]!.hasPoint(point), isTrue, reason: 'нет точки $map/$point');
      c.teleport(map, point);
      final x = (c.state.x / 16).floor(), y = ((c.state.y - 3) / 16).floor();
      expect(c.state.mapId, map);
      expect(c.assets.solidAt(c.mapData, x, y), isFalse, reason: 'застрял: $map/$point');
    }
  });

  test('у каждого задания есть куда идти, и там есть к кому', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.chapter = 14;
    for (final q in questById.values) {
      c.startQuest(q.id);
      final g = questGoal(c.state, q);
      expect(g, isNotNull, reason: 'задание «${q.title}» (${q.id}) никуда не ведёт');
      final m = mapDefs[g!.map];
      expect(m, isNotNull, reason: '${q.id}: нет карты ${g.map}');
      switch (g.kind) {
        case GoalKind.npc:
          expect(m!.npcs.any((n) => n.id == g.id), isTrue, reason: '${q.id}: на ${g.map} нет ${g.id}');
        case GoalKind.object:
          expect(m!.objects.any((o) => o.id == g.id), isTrue, reason: '${q.id}: на ${g.map} нет вещи ${g.id}');
        case GoalKind.spawn:
          expect(m!.spawns.any((o) => o.id == g.id), isTrue, reason: '${q.id}: на ${g.map} нет монстра ${g.id}');
        default:
      }
    }
    c.state.setFlag('refugees_ask_ariel');
    c.state.setFlag('found_pip');
    for (final id in ['sq_refugees', 'd_lost_kid']) {
      final g = questGoal(c.state, questById[id]!)!;
      expect(mapDefs[g.map]!.npcs.any((n) => n.id == g.id), isTrue, reason: '$id: ${g.map}/${g.id}');
    }
  });

  test('«Где взять?»: у каждого материала есть место, стрелка туда ведёт и гаснет, когда хватает', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    final need = <String>{
      for (final r in recipes) ...r.mats.keys,
      for (final d in dishes) ...d.ingredients.keys,
      for (final b in brews) ...b.ingredients.keys,
      for (var i = 1; i <= maxPlus; i++) ...upgradeMats(i).keys,
      ...enchantMats.keys,
    };
    c.state.chapter = 15;
    for (final m in mapDefs.keys) {
      c.state.setFlag('visited_$m');
    }
    // то, что делают сами, выигрывают или получают по сюжету
    final made = {for (final r in recipes) r.result, for (final d in dishes) d.result, for (final b in brews) b.result};
    final none = [for (final id in need) if (itemSource(c.state, id, id) == null && !made.contains(id) && !sourceHints.containsKey(id)) id];
    expect(none, isEmpty, reason: 'неизвестно, где взять');
    for (final (shop, map, npc) in shopKeepers) {
      expect(shops.containsKey(shop), isTrue, reason: shop);
      expect(mapDefs[map]!.npcs.any((n) => n.id == npc), isTrue, reason: '$map/$npc');
    }
    // стрелка к траве
    c.state.items.remove('herb');
    c.teleport('buena', 'spawn');
    final src = c.seek('herb', 2);
    expect(src, isNotNull);
    expect(src!.$2, isTrue);
    expect(routeTo(c.state, 'buena', src.$1.map), isNotNull, reason: 'сказали «дойти можно», а дороги нет');
    expect(c.seeking, ('herb', 2));
    c.staleGoal();
    expect(c.goalView?.key, 'i:herb');
    c.giveItem('herb', 2);
    c.staleGoal();
    expect(c.goalView?.key, isNot('i:herb'), reason: 'хватает — снова ведём по сюжету');
    c.seek('herb', 9);
    c.stopSeeking();
    expect(c.seeking, isNull);
    c.staleGoal();
    expect(c.goalView?.key, isNot('i:herb'));
  });

  test('охота из бестиария: стрелка к монстру, после победы гаснет', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.state.chapter = 3;
    expect(enemyMaps('wolf'), contains('forest'));
    expect(enemySource(c.state, 'wolf', 'Волк'), isNull, reason: 'в лесу ещё не были');
    c.state.setFlag('visited_forest');
    c.teleport('buena', 'spawn');
    final src = c.hunt('wolf');
    expect(src, isNotNull);
    expect(src!.$1.map, 'forest');
    c.staleGoal();
    expect(c.goalView?.key, 'm:wolf');
    c.state.bestiary['wolf'] = (c.state.bestiary['wolf'] ?? 0) + 1;
    c.staleGoal();
    expect(c.goalView?.key, isNot('m:wolf'));
    // сейв хранит охоту и поиски
    c.seek('herb', 5);
    c.hunt('wolf');
    final back = GameState.fromJson(c.state.toJson());
    expect(back.flags.keys.where((k) => k.startsWith('hunt:') || k.startsWith('seek:')).length, 2);
  });

  test('личные задания Руйерда и Сандора', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(5);
    while (c.mode == Mode.dialogue) {
      play(c);
    }
    c.joinParty('ruijerd');
    void talk(String who) {
      c.playScene('party_talk');
      play(c, prefer: ['$who (личное)']);
    }

    talk('Руйерд');
    expect(c.state.flagValue('pq_ruijerd'), 1);
    c.state.addItem('old_bone', 2);
    c.state.addItem('nut', 3);
    talk('Руйерд');
    expect(c.state.flagValue('pq_ruijerd'), 2);
    expect(c.state.count('nut') + c.state.count('old_bone'), 0);
    talk('Руйерд');
    expect(c.state.flagValue('pq_ruijerd'), 2, reason: 'погремушка ещё не готова');
    c.state.day += 1;
    talk('Руйерд');
    expect(c.state.has('ruijerd_rattle'), isTrue);
    expect(c.state.flag('sig2_ruijerd'), isTrue);

    c.state.setFlag('ch16_done');
    c.joinParty('sandor');
    talk('Сандор');
    expect(c.state.flagValue('pq_sandor'), 1);
    c.state.setFlag('elite_kills', c.state.flagValue('elite_kills') + 3);
    talk('Сандор');
    expect(c.state.flagValue('pq_sandor'), 2);
    c.state.addItem('hot_soup');
    talk('Сандор');
    expect(c.state.has('kalman_belt'), isTrue);
    expect(c.state.has('hot_soup'), isFalse);
  });

  test('«Отношения»: где знакомый, стрелка к нему и конец поиска после разговора', () {
    c.newGame('Тест', skipPrologue: true);
    play(c);
    c.devSetChapter(12);
    while (c.mode == Mode.dialogue) {
      play(c, prefer: ['Пока']);
    }
    for (final m in mapDefs.keys) {
      c.state.setFlag('visited_$m');
    }
    c.teleport('sharia', 'entry');
    while (c.mode == Mode.dialogue) {
      play(c, prefer: ['Пока']);
    }
    final src = whereIs(c.state, 'Нанахоси');
    expect(src, isNotNull);
    expect(src!.$2, isTrue, reason: 'в университет можно дойти');
    c.meet('Нанахоси');
    c.staleGoal();
    expect(c.goalView?.key, 'p:Нанахоси');
    c.teleport(src.$1.map, src.$1.point!);
    while (c.mode == Mode.dialogue) {
      play(c, prefer: ['Пока']);
    }
    c.interactNpc(mapDefs[src.$1.map]!.npcs.firstWhere((n) => n.id == src.$1.id));
    expect(c.meeting, isNull);
    expect(whereIs(c.state, 'Никто такой'), isNull);
  });
}
