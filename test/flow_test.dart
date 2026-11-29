// Прохождение сюжета целиком через GameController: пролог → Рокси → экзамен → меч → Сильфи →
// Лилия → сёстры → Роа → гильдия → сейв/загрузка. Ловит «застревания» в сюжете.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/world.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/magic.dart';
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
        final spells = m.sheet!.knownSpells.where((s) => !s.onAllies && m.mp >= s.mp).toList();
        c.command(spells.isNotEmpty ? SpellCmd(spells.first.id, target, silent: m.sheet!.canSilent(spells.first)) : AttackCmd(target));
      case BattlePhase.log:
      case BattlePhase.result:
        c.battleContinue();
    }
  }
}

/// Проигрывает диалоги, выбирая первый доступный вариант (или по подсказке prefer).
List<String> play(GameController c, {List<String> prefer = const []}) {
  final seen = <String>[];
  for (var i = 0; i < 500; i++) {
    if (c.mode == Mode.battle) {
      fight(c);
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

NpcDef npc(String map, String id) => mapDefs[map]!.npcs.firstWhere((n) => n.id == id);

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
      sleepAtHome();
      c.trainMana();
      c.interactNpc(roxy);
      play(c, prefer: ['Показать Рокси', 'Практиковаться']);
      expect(c.state.flagValue('roxy_lessons'), k, reason: 'урок $k');
    }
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
    c.state.addItem('wolf_pelt', 3);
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
    for (final ch in [2, 3, 1]) {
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
}
