// Снимки экранов без эмулятора: рисует настоящие виджеты игры и кладёт PNG в ci-out/shots.
// Запускается в check.yml; можно выбрать экраны: --dart-define=ONLY=battle,hud
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/app/battle_stage.dart';
import 'package:twin_fate/app/chapter_card.dart';
import 'package:twin_fate/app/game_screen.dart';
import 'package:twin_fate/app/checkers_view.dart';
import 'package:twin_fate/app/formation_view.dart';
import 'package:twin_fate/app/hero_doll.dart';
import 'package:twin_fate/app/hint_art.dart';
import 'package:twin_fate/content/help.dart';
import 'package:twin_fate/app/loading_screen.dart';
import 'package:twin_fate/app/pet_yard.dart';
import 'package:twin_fate/content/finds.dart';
import 'package:twin_fate/content/goals.dart';
import 'package:twin_fate/content/world.dart';
import 'package:twin_fate/core/save_codec.dart';
import 'package:twin_fate/core/world.dart';
import '../test/bot.dart';
import 'package:twin_fate/app/theme.dart';
import 'package:twin_fate/app/title_screen.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/battle_ai.dart';
import 'package:twin_fate/core/items.dart';
import 'package:twin_fate/core/quests.dart';
import 'package:twin_fate/services/game_controller.dart';
import 'package:twin_fate/services/save_service.dart';
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/app/spell_fx.dart';
import 'package:twin_fate/core/magic.dart';
import 'package:twin_fate/services/world_assets.dart';

class _NoSaves extends SaveService {
  final Map<String, String> mem = {};
  @override
  Future<void> write(String slot, String json) async => mem[slot] = json;
  @override
  Future<String?> read(String slot) async => mem[slot];
  @override
  Future<void> delete(String slot) async {}
  @override
  Future<List<SlotInfo>> list() async => !showSlots
      ? const []
      : [
          for (final s in ['auto', 'slot1', 'slot2', 'slot3'])
            SlotInfo(s, mem[s] == null ? null : SaveSummary.fromJson((jsonDecode(mem[s]!) as Map)['summary'] as Map<String, dynamic>)),
        ];
  bool showSlots = false;
  @override
  Future<Settings> loadSettings() async => Settings(tips: false);
  @override
  Future<void> saveSettings(Settings s) async {}
}

const _only = String.fromEnvironment('ONLY');
const _size = Size(853, 394); // телефон 20:9 в горизонтальном положении

Future<ui.Image> _image(String path) async {
  final codec = await ui.instantiateImageCodec(await File(path).readAsBytes());
  return (await codec.getNextFrame()).image;
}

Future<void> _fonts() async {
  final root = Platform.environment['FLUTTER_ROOT'] ?? '';
  final dir = Directory('$root/bin/cache/artifacts/material_fonts');
  final roboto = FontLoader('Roboto');
  if (dir.existsSync()) {
    for (final f in dir.listSync().whereType<File>()) {
      final name = f.path.split('/').last;
      if (name.startsWith('Roboto-') && name.endsWith('.ttf')) {
        roboto.addFont(f.readAsBytes().then((b) => ByteData.view(b.buffer)));
      }
      if (name.startsWith('MaterialIcons')) {
        final icons = FontLoader('MaterialIcons')..addFont(f.readAsBytes().then((b) => ByteData.view(b.buffer)));
        await icons.load();
      }
    }
  }
  await roboto.load();
  final pixel = FontLoader('Twin Pixel');
  for (final f in ['TwinPixel', 'TwinPixel-Bold']) {
    pixel.addFont(File('assets/fonts/$f.ttf').readAsBytes().then((b) => ByteData.view(b.buffer)));
  }
  await pixel.load();
  for (final p in ['/usr/share/fonts/truetype/noto/NotoColorEmoji.ttf', '/usr/share/fonts/noto/NotoColorEmoji.ttf']) {
    final f = File(p);
    if (f.existsSync()) {
      final e = FontLoader('Noto Color Emoji')..addFont(f.readAsBytes().then((b) => ByteData.view(b.buffer)));
      await e.load();
      break;
    }
  }
}

void main() {
  final key = GlobalKey();
  late GameController c;
  late _NoSaves saves;
  late Atlas atlas;

  Future<void> pump(WidgetTester t, {int frames = 20, int ms = 50}) async {
    for (var i = 0; i < frames; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 4)));
      await t.pump(Duration(milliseconds: ms));
    }
  }

  Future<void> shot(WidgetTester t, String name) async {
    await t.runAsync(() async {
      final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final img = await b.toImage(pixelRatio: 1.5);
      final data = await img.toByteData(format: ui.ImageByteFormat.png);
      final f = File('ci-out/shots/$name.png')..createSync(recursive: true);
      f.writeAsBytesSync(data!.buffer.asUint8List());
    });
  }

  Future<void> boot(WidgetTester t, {bool title = false}) async {
    t.view.physicalSize = _size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.runAsync(() async {
      await _fonts();
      final assets = await WorldAssets.load();
      c = GameController(assets, saves = _NoSaves());
      await c.init();
      atlas = await Atlas.load(assets.manifest, _image);
    });
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme().copyWith(
            textTheme: buildTheme().textTheme.apply(fontFamily: 'Roboto', fontFamilyFallback: const ['Noto Color Emoji'])),
        home: ListenableBuilder(
          listenable: c,
          builder: (context, _) => DefaultTextStyle.merge(
            style: const TextStyle(fontFamilyFallback: ['Noto Color Emoji']),
            child: title || !c.inGame ? TitleScreen(ctrl: c, sheets: atlas) : GameScreen(ctrl: c, sheets: atlas),
          ),
        ),
      ),
    ));
    // картинки интерфейса из ассетов
    await t.runAsync(() async {
      final ctx = key.currentContext!;
      for (final a in ['assets/images/ui_frame.png', 'assets/images/ui/faceset_box.png', 'assets/images/worldmap.png']) {
        await precacheImage(AssetImage(a), ctx);
      }
    });
    await pump(t, frames: 4);
  }

  void screen(String name, Future<void> Function(WidgetTester t) body) {
    if (_only.isNotEmpty && !_only.split(',').any(name.startsWith)) return;
    testWidgets(name, (t) async {
      await boot(t);
      await body(t);
      // разобрать дерево до конца теста, чтобы таймеры не жаловались
      await t.pumpWidget(const SizedBox());
      await t.pump(const Duration(seconds: 1));
    });
  }

  /// Герой нужной главы на карте.
  Future<void> at(WidgetTester t, int chapter, String map, String point, {int hour = 12, List<String> party = const []}) async {
    c.newGame('Рейн', skipPrologue: true);
    for (var i = 0; i < 80 && c.mode == Mode.dialogue; i++) {
      final d = c.dialogue!;
      d.choices.isEmpty ? c.advance() : c.choose(d.choices.firstWhere((x) => x.enabled).index);
    }
    c.devSetChapter(chapter);
    while (c.state.hero.level < GameController.expectedLevel(chapter)) {
      c.devLevelUp();
    }
    for (final p in party) {
      c.joinParty(p);
    }
    if (party.isNotEmpty) c.setActiveParty(['hero', 'rudeus', ...party].take(4).toList());
    c.healParty();
    c.state.clock = hour * 60;
    c.teleport(map, point);
    c.closeChapterCard();
    c.toasts.value = const [];
    await pump(t, frames: 60);
  }

  Future<void> fightRound(WidgetTester t, {int frames = 14}) async {
    final b = c.battle!;
    for (var i = 0; i < 6 && c.battlePhase == BattlePhase.choosing; i++) {
      c.command(const AutoBattle().choose(b, c.currentMember!));
    }
    await pump(t, frames: frames);
  }

  screen('holiday', (t) async {
    c.holiday = true;
    c.refresh();
    await pump(t, frames: 30);
    await shot(t, 'holiday_0');
    await t.pump(const Duration(seconds: 11));
    await pump(t, frames: 30);
    await shot(t, 'holiday_1');
    c.holiday = false;
  });

  screen('news', (t) async {
    await pump(t, frames: 10);
    await t.runAsync(() => rootBundle.loadString('docs/whats_new.md'));
    await t.tap(find.text('Что нового'));
    await pump(t, frames: 20);
    await shot(t, 'news_0');
    await t.drag(find.byType(ListView).last, const Offset(0, -900));
    await pump(t, frames: 10);
    await shot(t, 'news_1');
  });

  screen('title', (t) async {
    for (var i = 0; i < 6; i++) {
      await pump(t, frames: 40);
      await shot(t, 'title_$i');
      await pump(t, frames: 60, ms: 133);
    }
    await t.tap(find.text('Новая игра'));
    await pump(t);
    await shot(t, 'title_new');
  });

  screen('hud_buena', (t) async {
    await at(t, 2, 'buena', 'greyrat_front');
    await shot(t, 'hud_buena');
  });

  screen('hud_party', (t) async {
    await at(t, 10, 'sharia', 'entry', party: ['fitz', 'zanoba']);
    await shot(t, 'hud_party');
  });

  screen('dialogue', (t) async {
    c.newGame('Рейн');
    await pump(t, frames: 60);
    await shot(t, 'dialogue_prologue');
  });

  screen('battle_two', (t) async {
    await at(t, 3, 'forest', 'entry');
    c.startBattleDev('wolves3');
    await pump(t);
    await shot(t, 'battle_two');
    await fightRound(t);
    await shot(t, 'battle_two_hit');
  });

  screen('battle_boss', (t) async {
    await at(t, 11, 'lab_f1', 'entry', party: ['roxy', 'paul']);
    c.startBattleDev('manatite_hydra');
    await pump(t);
    await shot(t, 'battle_boss');
    await fightRound(t);
    await shot(t, 'battle_boss_hit');
  });

  // Пейзажи: сверху — как в сценах, снизу — как в бою.
  screen('views', (t) async {
    const kinds = ['tower', 'crypt', 'mushroom', 'blackhall', 'snowtown', 'port', 'bazaar', 'demoncity', 'whitecity', 'tavern', 'guild', 'warehouse', 'palace', 'labyrinth', 'mine', 'city', 'crystal_broken'];
    for (final k in kinds) {
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: Directionality(
          textDirection: TextDirection.ltr,
          child: Column(children: [
            Expanded(child: SceneryBackdrop(key: ValueKey('a$k'), kind: k, season: k == 'city' ? 3 : 1)),
            Expanded(child: SceneryBackdrop(key: ValueKey('b$k'), kind: k, horizon: 0.34, hour: k == 'palace' ? 12 : 22)),
          ]),
        ),
      ));
      for (var i = 0; i < 20; i++) {
        await t.pump(const Duration(milliseconds: 50));
      }
      await shot(t, 'view_$k');
    }
  });

  // каждое заклинание: полёт и удар на одном листе
  screen('spellfx', (t) async {
    final list = [for (final s in spells) if (s.power > 0 || s.id == 'quagmire') s];
    for (var page = 0; page < 3; page++) {
      final part = list.skip(page * 10).take(10).toList();
      if (part.isEmpty) break;
      await t.pumpWidget(RepaintBoundary(
        key: key,
        child: CustomPaint(size: Size.infinite, painter: _FxSheet([for (final s in part) (s.name, SpellFx.of(s.id, s.element.name == 'heal' ? 'heal' : 'fire'))])),
      ));
      await t.pump();
      await shot(t, 'spellfx_$page');
    }
    await t.pumpWidget(RepaintBoundary(key: key, child: CustomPaint(size: Size.infinite, painter: _SlashSheet())));
    await t.pump();
    await shot(t, 'spellfx_slash');
  });

  screen('foes', (t) async {
    for (final (ch, map, point, group) in const [
      (3, 'road', 'entry', 'bandits'),
      (7, 'slaver_den', 'entry', 'slaver_boss'),
      (10, 'uni_hall', 'entry', 'cliff_duel'),
      (7, 'millis_tavern', 'entry', 'paul_fight'),
      (14, 'ars', 'entry', 'knights_open'),
      (15, 'necross', 'entry', 'black_knights'),
      (15, 'necross_hall', 'entry', 'atofe'),
      (14, 'ars', 'entry', 'reida'),
      (16, 'superd_forest', 'entry', 'alexander'),
    ]) {
      if (!groupById.containsKey(group)) continue;
      await at(t, ch, map, point, party: const ['eris', 'roxy']);
      c.startBattleDev(group);
      await pump(t, frames: 130);
      await shot(t, 'foe_$group');
    }
  });

  screen('monsters', (t) async {
    for (final (ch, map, point, group) in const [
      (11, 'lab_hydra', 'entry', 'manatite_hydra'),
      (11, 'lab_f1', 'entry', 'lab_guardian'),
      (10, 'uni_hall', 'entry', 'exam_golem'),
      (13, 'sharia_woods', 'entry', 'orsted_golem'),
      (11, 'begaritt_dunes', 'entry', 'legend_worm'),
      (10, 'sharia_woods', 'entry', 'legend_stag'),
      (16, 'superd_forest', 'entry', 'legend_deer'),
      (8, 'red_jaw', 'entry', 'elite_drake'),
      (15, 'stone_forest', 'entry', 'legend_rex'),
      (14, 'asura_road', 'entry', 'legend_knight'),
      (14, 'catacombs_f2', 'entry', 'legend_lich'),
      (10, 'north_road', 'entry', 'legend_yeti'),
      (12, 'family_home', 'entry', 'house_dolls'),
      (10, 'uni_hall', 'entry', 'summon_beast'),
    ]) {
      await at(t, ch, map, point, party: const ['eris', 'roxy']);
      c.startBattleDev(group);
      await pump(t, frames: 28);
      await shot(t, 'mon_intro_$group');
      await pump(t, frames: 120);
      await shot(t, 'mon_$group');
    }
    for (final (ch, map) in const [(10, 'sharia_woods'), (10, 'north_road'), (11, 'begaritt_dunes'), (14, 'asura_road')]) {
      await at(t, ch, map, 'entry');
      final sp = c.mapDef.spawns.firstWhere((x) => x.id.startsWith('legend'));
      final p = c.mapData.points[sp.point]!;
      c.graceUntil = DateTime.now().add(const Duration(minutes: 5));
      c.state.x = p[0] * 16.0 + 8;
      c.state.y = p[1] * 16.0 + 70;
      await pump(t, frames: 30);
      await shot(t, 'mon_map_$map');
    }
  });

  // Точное нажатие: кольцо сжимается, пора жать, результат.
  screen('timing', (t) async {
    await at(t, 5, 'wasteland', 'entry', party: ['eris', 'ruijerd']);
    c.state.bestiary['wolf'] = 1;
    c.startBattleDev('lizards');
    await pump(t, frames: 60);
    await shot(t, 'timing_hint');
    while (c.hint != null) {
      c.closeHint();
    }
    for (var i = 0; i < 6 && c.battlePhase == BattlePhase.choosing; i++) {
      c.command(const AutoBattle().choose(c.battle!, c.currentMember!));
    }
    final stage = t.state<BattleStageState>(find.byType(BattleStage));
    var shots = 0;
    for (var i = 0; i < 900 && c.battlePhase == BattlePhase.log && shots < 12; i++) {
      await t.pump(const Duration(milliseconds: 16));
      final (left, graded) = stage.ringLeft;
      if (left == null) continue;
      if (!graded && left < 0.34 && left > 0.32) await shot(t, 'timing_${shots++}_wait');
      if (!graded && left <= 0.03) {
        stage.press();
        for (var k = 0; k < 6; k++) {
          await t.pump(const Duration(milliseconds: 16));
        }
        await shot(t, 'timing_${shots++}_hit');
      }
    }
  });

  screen('beasts', (t) async {
    for (final (ch, map, group) in const [
      (3, 'forest', 'pack_leader'), (3, 'forest', 'boar_wolf'), (3, 'forest', 'rabbits'), (3, 'forest', 'treant'), (3, 'forest', 'snake'),
      (4, 'mine', 'bats'), (4, 'mine', 'spider2'), (5, 'wasteland', 'lizards'), (5, 'wasteland', 'hyenas'), (5, 'wasteland', 'trex'),
      (7, 'great_forest', 'forest_mix'), (9, 'north_road', 'snow_wolves_den'), (9, 'north_road', 'frost_bears'), (9, 'ice_cave', 'wisps'),
      (11, 'begaritt_dunes', 'scorpions3'),
    ]) {
      await at(t, ch, map, 'entry');
      c.abortScene();
      c.startBattleDev(group);
      await pump(t, frames: 66);
      await shot(t, 'beast_$group');
    }
    for (final (ch, map) in const [(3, 'forest'), (5, 'wasteland'), (9, 'north_road')]) {
      await at(t, ch, map, 'entry');
      final sp = c.mapDef.spawns[1];
      final p = c.mapData.points[sp.point]!;
      c.graceUntil = DateTime.now().add(const Duration(minutes: 5));
      c.state.x = p[0] * 16.0 + 8;
      c.state.y = p[1] * 16.0 + 50;
      await pump(t, frames: 30);
      await shot(t, 'beast_map_$map');
    }
  });

  screen('battle_army', (t) async {
    await at(t, 16, 'superd_forest', 'entry', party: ['eris', 'roxy']);
    c.startBattleDev('biheiril_army_big');
    await pump(t);
    await shot(t, 'battle_army');
  });

  screen('battle_menus', (t) async {
    await at(t, 14, 'ars', 'entry', party: ['eris', 'roxy']);
    c.startBattleDev('auber');
    await pump(t, frames: 60);
    await shot(t, 'battle_main');
    await t.tap(find.text('Магия'));
    await pump(t);
    await shot(t, 'battle_magic');
    await t.tap(find.text('← Назад'));
    await pump(t);
    await t.tap(find.text('Меч'));
    await pump(t);
    await shot(t, 'battle_sword');
  });

  // мир в разные времена года: карта, точка, месяц
  for (final (map, point, month, hour, ch) in const [
    ('buena', 'square', 10, 12, 2),
    ('buena', 'square', 1, 12, 2),
    ('roa', 'plaza', 6, 13, 3),
    ('roa', 'plaza', 12, 20, 3),
    ('rosenberg', 'market', 6, 12, 9),
    ('sharia', 'market', 10, 17, 10),
    ('red_jaw', 'entry', 6, 12, 8),
    ('rikarisu', 'market', 6, 12, 5),
    ('wind_port', 'entry', 6, 18, 6),
    ('forest', 'clearing', 1, 8, 3),
    ('zant', 'market', 6, 12, 7),
    ('millishion', 'entry', 6, 12, 7),
    ('doldia', 'entry', 6, 12, 7),
    ('rapan', 'entry', 6, 12, 11),
    ('ars', 'entry', 6, 12, 14),
    ('irel', 'entry', 6, 12, 16),
    ('stone_forest', 'entry', 6, 12, 15),
    ('buena', 'square', 6, 12, 2),
  ]) {
    screen('world_${map}_$month', (t) async {
      await at(t, ch, map, point, hour: hour);
      while (c.state.monthOfYear != month) {
        c.state.day++;
      }
      c.teleport(map, point);
      await pump(t, frames: 60);
      await shot(t, 'world_${map}_$month');
    });
  }

  screen('chapter_card', (t) async {
    await at(t, 5, 'wasteland', 'arrival');
    c.chapterCard = 5;
    c.refresh();
    await pump(t, frames: 50);
    await shot(t, 'chapter_card');
  });

  screen('toasts', (t) async {
    await at(t, 6, 'desert', 'caravan', party: ['eris', 'ruijerd']);
    for (final p in c.state.partySheets) {
      p.hp = p.maxHp ~/ 2;
    }
    c.toast('🏆 Достижение: Проверка (+2 серебра)');
    c.giveItem('potion', 2);
    c.addMoney(120);
    c.refresh();
    await pump(t, frames: 20);
    await shot(t, 'toasts');
  });

  screen('doll', (t) async {
    await at(t, 12, 'sharia', 'entry', party: ['roxy', 'eris']);
    for (final id in ['katana', 'wood_sword', 'iron_sword', 'mage_staff', 'iron_armor', 'leather_armor']) {
      if (itemById.containsKey(id)) c.giveItem(id);
    }
    c.openMenu('hero');
    await pump(t);
    await shot(t, 'doll_0');
    await t.tapAt(t.getTopRight(find.byType(HeroDoll)) + const Offset(-28, 28));
    await pump(t, frames: 20);
    await shot(t, 'doll_pick');
    await t.tap(find.text('Надеть').first);
    await pump(t, frames: 40);
    await shot(t, 'doll_1');
    await t.tap(find.text('Рудеус •').first, warnIfMissed: false);
    await pump(t, frames: 20);
    await shot(t, 'doll_2');
  });

  screen('menu', (t) async {
    await at(t, 10, 'sharia', 'entry', party: ['fitz', 'zanoba']);
    c.openMenu('hero');
    await pump(t);
    await shot(t, 'menu_hero');
    c.menuTab = 'quests';
    c.refresh();
    await pump(t);
    await shot(t, 'menu_quests');
    for (final tab in ['story', 'codex', 'gallery', 'team']) {
      c.menuTab = tab;
      c.refresh();
      await pump(t);
      await shot(t, 'menu_$tab');
    }
  });

  screen('tabs', (t) async {
    await at(t, 10, 'sharia', 'entry', party: ['fitz', 'zanoba']);
    for (final (id, n) in const [('potion', 5), ('katana', 1), ('robe', 1), ('flame_blade', 1), ('archmage_robe', 1), ('roxy_hat', 1), ('herb', 4), ('crystal_shard', 3), ('fish', 2), ('ghost_dust', 1)]) {
      c.giveItem(id, n);
    }
    for (final e in ['wolf', 'goblin', 'slime', 'treant', 'boar']) {
      c.state.bestiary[e] = 4;
    }
    for (final tab in ['items', 'magic', 'sword', 'perks', 'pet', 'map', 'rel', 'beasts', 'races', 'langs', 'ach', 'col', 'save']) {
      if (c.mode != Mode.menu) c.openMenu(tab);
      c.toasts.value = const [];
      c.menuTab = tab;
      c.refresh();
      await pump(t);
      await shot(t, 'tab_$tab');
    }
  });

  screen('beastbook', (t) async {
    await at(t, 12, 'sharia', 'entry', party: ['roxy', 'eris']);
    var i = 0;
    for (final e in enemies) {
      if (i++ % 5 < 3) c.state.bestiary[e.id] = 1 + i % 4;
    }
    c.openMenu('beasts');
    c.toasts.value = const [];
    await pump(t, frames: 20);
    await shot(t, 'beastbook_0');
    await t.tap(find.text('Великаны'));
    await pump(t, frames: 10);
    await shot(t, 'beastbook_1');
    final o = t.getTopLeft(find.byType(GridView));
    await t.tapAt(o + const Offset(34, 34));
    await pump(t, frames: 10);
    await shot(t, 'beastbook_2');
    await t.tap(find.text('Люди'));
    await pump(t, frames: 10);
    await t.tapAt(o + const Offset(180, 110));
    await pump(t, frames: 10);
    await shot(t, 'beastbook_3');
    await t.tapAt(o + const Offset(250, 110));
    await pump(t, frames: 10);
    await shot(t, 'beastbook_4');
  });

  screen('petyard', (t) async {
    await at(t, 12, 'sharia', 'entry', party: ['roxy', 'eris']);
    c.openMenu('pet');
    c.toasts.value = const [];
    await pump(t, frames: 20);
    await shot(t, 'petyard_0');
    c.state.pets.addAll(['dog', 'cat', 'snow_wolf']);
    c.choosePet('dog');
    c.toasts.value = const [];
    c.refresh();
    await pump(t, frames: 90);
    await shot(t, 'petyard_1');
    final o = t.getTopLeft(find.byType(PetYard)), z = t.getSize(find.byType(PetYard));
    for (var x = 20.0; x < z.width; x += 60) {
      await t.tapAt(o + Offset(x, z.height * 0.65));
    }
    await pump(t, frames: 12);
    await shot(t, 'petyard_2');
  });

  screen('formation', (t) async {
    await at(t, 12, 'sharia', 'entry', party: ['roxy', 'eris']);
    c.openMenu('team');
    c.toasts.value = const [];
    await pump(t, frames: 20);
    await shot(t, 'formation_0');
    final o = t.getTopLeft(find.byType(FormationView)), z = t.getSize(find.byType(FormationView));
    await t.tapAt(o + Offset(z.width * 0.54 - 30, z.height * 0.55 - 22));
    await pump(t, frames: 60);
    await shot(t, 'formation_1');
  });

  screen('journal', (t) async {
    await at(t, 3, 'roa', 'square');
    for (final q in ['early_lullaby', 'herbs_healer', 'rabbits_pelt']) {
      if (questById.containsKey(q)) c.startQuest(q);
    }
    for (final q in questById.values.where((q) => !q.guild).take(3)) {
      c.startQuest(q.id);
    }
    for (final q in questById.values.where((q) => q.guild).take(2)) {
      c.startQuest(q.id);
      c.state.quests[q.id]!.progress = q.count;
      if (q.type == QuestType.collect) c.giveItem(q.target, q.count);
    }
    c.openMenu('quests');
    c.toasts.value = const [];
    await pump(t, frames: 20);
    await shot(t, 'journal_0');
    await t.drag(find.byType(SingleChildScrollView).last, const Offset(0, -260));
    await pump(t, frames: 20);
    await shot(t, 'journal_1');
  });

  screen('loading', (t) async {
    final progress = ValueNotifier<double>(0.1);
    final chars = ValueNotifier<ui.Image?>(null);
    await t.runAsync(() async => chars.value = await _image('assets/images/chars.png'));
    await t.pumpWidget(RepaintBoundary(key: key, child: LoadingApp(progress: progress, chars: chars)));
    await pump(t, frames: 10);
    await shot(t, 'loading_0');
    progress.value = 0.7;
    await pump(t, frames: 40);
    await shot(t, 'loading_1');
  });

  screen('action', (t) async {
    await at(t, 3, 'roa', 'square');
    c.toasts.value = const [];
    var i = 0;
    for (final map in ['buena', 'greyrat_house', 'forest', 'mine', 'roa']) {
      for (final o in mapDefs[map]!.objects.where((o) => c.objectAvailable(o)).take(4)) {
        if (!const {ObjKind.chest, ObjKind.herb, ObjKind.ore, ObjKind.bed, ObjKind.sign, ObjKind.shelf, ObjKind.well, ObjKind.board, ObjKind.fishing}.contains(o.kind)) continue;
        c.teleport(map, o.point);
        c.closeChapterCard();
        c.toasts.value = const [];
        await pump(t, frames: 45);
        if (c.actionHint.value == null) {
          c.state.y += 14;
          await pump(t, frames: 10);
        }
        await pump(t, frames: 10);
        await shot(t, 'action_${i++}');
      }
    }
    c.teleport('buena', 'square');
    final n = c.mapDef.npcs.firstWhere((n) => n.id == 'hans', orElse: () => c.mapDef.npcs.first);
    c.teleport('buena', n.point);
    await pump(t, frames: 60);
    await shot(t, 'action_npc');
  });

  // Все экраны подряд на другом телефоне или с крупным текстом: ничего не должно вылезать за края.
  Future<void> everyScreen(WidgetTester t, String as, {Size? size, double text = 1}) async {
    if (text != 1) {
      t.platformDispatcher.textScaleFactorTestValue = text;
      addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    }
    if (size != null) t.view.physicalSize = size;
    await pump(t, frames: 4);
    final bad = <String>[];
    Future<void> look(String name) async {
      await pump(t, frames: 8);
      Object? e;
      while ((e = t.takeException()) != null) {
        bad.add('$name: ${'$e'.split('\n').first}');
      }
      await shot(t, '${as}_$name');
    }

    await at(t, 12, 'sharia', 'entry', party: ['roxy', 'eris']);
    for (final (id, n) in const [('potion', 5), ('katana', 1), ('iron_sword', 1), ('herb', 4), ('fish', 2), ('mage_staff', 1)]) {
      c.giveItem(id, n);
    }
    c.state.pets.addAll(['dog', 'cat']);
    for (final e in enemies.take(40)) {
      c.state.bestiary[e.id] = 3;
    }
    for (final q in questById.values.take(4)) {
      c.startQuest(q.id);
    }
    c.toasts.value = const [];
    await look('hud');
    for (final tab in ['hero', 'team', 'items', 'magic', 'sword', 'perks', 'pet', 'quests', 'map', 'rel', 'story', 'codex', 'beasts', 'races', 'langs', 'ach', 'col', 'gallery', 'save']) {
      c.openMenu(tab);
      c.menuTab = tab;
      c.toasts.value = const [];
      c.refresh();
      await look('tab_$tab');
    }
    c.closeMenu();
    for (final (name, md, open) in <(String, Mode, void Function())>[
      ('shop', Mode.shop, () => c.openShop('sharia_market')),
      ('board', Mode.board, c.openGuildBoard),
      ('forge', Mode.forge, c.openForge),
      ('cooking', Mode.cooking, c.openCooking),
      ('alchemy', Mode.alchemy, c.openAlchemy),
      ('cards', Mode.cards, c.openCards),
      ('checkers', Mode.checkers, () => c.openFamilyGame('checkers', 'zanoba')),
      ('armor', Mode.armor, c.openArmor),
      ('archery', Mode.contest, () => c.openContest('archery')),
      ('spar', Mode.spar, () => c.openFamilyGame('spar', 'paul')),
      ('fishing', Mode.fishing, () {}),
    ]) {
      open();
      c.mode = md;
      c.toasts.value = const [];
      c.refresh();
      await look(name);
      c.closePanel();
      await pump(t, frames: 3);
    }
    c.startBattleDev('auber');
    await pump(t, frames: 90);
    await look('battle');
    File('ci-out/shots/$as.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(bad.join('\n'));
  }

  screen('bigtext', (t) => everyScreen(t, 'bigtext', text: 1.4));
  screen('small', (t) => everyScreen(t, 'small', size: const Size(640, 360)));
  screen('tablet', (t) => everyScreen(t, 'tablet', size: const Size(1180, 820)));
  screen('longphone', (t) => everyScreen(t, 'longphone', size: const Size(960, 400)));

  screen('tapwalk', (t) async {
    // нажатие на землю: герой доходит сам
    await at(t, 2, 'buena', 'spawn', party: ['rudeus']);
    c.state.flags['tip_move'] = 1;
    c.toasts.value = const [];
    await pump(t, frames: 20);
    final size = t.view.physicalSize / t.view.devicePixelRatio;
    final from = Offset(c.state.x, c.state.y);
    await t.tapAt(Offset(size.width * 0.66, size.height * 0.62));
    await pump(t, frames: 6);
    await shot(t, 'tapwalk_1');
    await pump(t, frames: 200);
    final to = Offset(c.state.x, c.state.y);
    expect((to - from).distance, greaterThan(24), reason: 'герой не пошёл: $from → $to');
    await shot(t, 'tapwalk_2');
    // поход к цели задания
    c.autoGoal.value = true;
    await pump(t, frames: 120);
    await shot(t, 'tapwalk_3');
    final log = StringBuffer('нажатие: $from → $to\n');
    for (var i = 0; i < 40 && c.autoGoal.value && c.mode == Mode.explore; i++) {
      await pump(t, frames: 60);
      log.writeln('${c.state.mapId} ${c.state.x.round()},${c.state.y.round()} цель ${c.goalView?.text} ${c.goalView?.at}');
    }
    log.writeln('итог: ${c.mode.name} ${c.state.mapId} авто=${c.autoGoal.value}');
    await shot(t, 'tapwalk_4');
    // джойстик под пальцем
    c.autoGoal.value = false;
    if (c.mode == Mode.explore) {
      final g = await t.startGesture(Offset(size.width * 0.4, size.height * 0.6));
      await g.moveBy(const Offset(20, 0));
      await g.moveBy(const Offset(20, -10));
      await pump(t, frames: 6);
      expect(c.joystick.dx, greaterThan(0.3));
      await shot(t, 'tapwalk_5');
      await g.up();
      await pump(t, frames: 3);
      expect(c.joystick, Offset.zero);
    }
    File('ci-out/shots/tapwalk.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync('$log');
  });

  screen('plan', (t) async {
    // план города: картинка, места, поход к выбранному
    for (final (ch, map) in const [(2, 'buena'), (4, 'roa'), (6, 'rikarisu'), (14, 'ars'), (12, 'sharia')]) {
      await at(t, ch, map, 'entry', party: ['rudeus']);
      c.mapHere = true;
      c.openMenu('map');
      c.toasts.value = const [];
      await pump(t, frames: 12);
      await shot(t, 'plan_$map');
      if (map == 'sharia') {
        await t.tap(find.text('Летописец Ольгерд'));
        await pump(t, frames: 4);
        await shot(t, 'plan_pick');
        await t.tap(find.text('Идти').last);
        await pump(t, frames: 60);
        await shot(t, 'plan_go');
        for (var i = 0; i < 30 && c.state.mapId == 'sharia' && c.mode == Mode.explore; i++) {
          await pump(t, frames: 40);
        }
        expect(c.mode, Mode.dialogue, reason: 'не дошёл: ${c.state.x},${c.state.y} ${c.mode}');
        await pump(t, frames: 10);
        await shot(t, 'plan_talk');
      }
      if (c.mode == Mode.menu) c.closeMenu();
    }
  });

  // То же для побочных заданий: каждое взять, выбрать в журнале и дойти. Только по просьбе (ONLY=errand).
  if (_only.contains('errand')) {
    screen('errand', (t) async {
      final log = StringBuffer();
      await at(t, 14, 'sharia', 'entry');
      c.godMode = true;
      var good = 0, bad = 0;
      for (final q in questById.values) {
        for (var i = 0; i < 300 && c.mode != Mode.explore; i++) {
          if (c.mode == Mode.dialogue) {
            final d = c.dialogue!;
            d.choices.isEmpty ? c.advance() : c.choose(d.choices.lastWhere((x) => x.enabled).index);
          } else if (c.mode == Mode.battle) {
            for (final e in c.battle!.enemies) {
              e.hp = math.min(e.hp, 1);
            }
            c.battlePhase == BattlePhase.choosing ? c.command(const AutoBattle().choose(c.battle!, c.currentMember!)) : c.battleContinue();
          } else {
            c.closePanel();
            c.closeMenu();
            c.mode = Mode.explore;
            c.refresh();
          }
        }
        c.closeChapterCard();
        c.closeHint();
        c.healParty();
        c.startQuest(q.id);
        c.track('q:${q.id}');
        final g = questGoal(c.state, q);
        if (g == null) {
          log.writeln('  ${q.id} «${q.title}»: цели нет');
          continue;
        }
        final m = mapDefs[g.map]!;
        final from = mapDefs.values.expand((d) => d.warps).where((w) => w.toMap == g.map).map((w) => w.toPoint).firstOrNull;
        if (from == null) {
          log.writeln('  ${q.id}: на карту ${g.map} нет входа');
          continue;
        }
        c.teleport(m.id, from);
        c.toasts.value = const [];
        await pump(t, frames: 14);
        c.staleGoal();
        c.autoGoal.value = true;
        var frames = 0;
        while (c.autoGoal.value && c.mode == Mode.explore && frames < 1600) {
          await pump(t, frames: 20);
          frames += 20;
        }
        c.staleGoal();
        final d = c.goalView?.at == null ? 0.0 : (c.goalView!.at! - Offset(c.state.x, c.state.y)).distance;
        final ok = c.mode != Mode.explore || d < 42;
        ok ? good++ : bad++;
        log.writeln('${ok ? 'ок' : 'НЕ ДОШЁЛ'}: ${q.id} «${q.title}» ${g.map} от $from: ${c.state.mapId} ${c.state.x ~/ 16},${c.state.y ~/ 16} ${c.mode.name} '
            '$frames к., осталось ${d.round()} ${c.goalView?.key} ${c.toasts.value.map((x) => x.text).join(' | ')}');
        c.autoGoal.value = false;
        await pump(t, frames: 2);
      }
      log.writeln('дошёл $good, нет $bad');
      File('ci-out/shots/errand.txt')
        ..createSync(recursive: true)
        ..writeAsStringSync('$log');
    });
  }

  // Долгая проверка кнопки «Идти»: герой сам ходит по целям сюжета всех глав. Только по просьбе (ONLY=march).
  if (_only.contains('march')) {
    for (var ch = 1; ch <= 16; ch++) {
      screen('march${ch}_', (t) async {
        final log = StringBuffer();
        await at(t, ch, 'buena', 'spawn');
        c.teleport(c.state.homeMap, c.state.homePoint);
        final start = c.state.chapter;
        c.godMode = true;
        await pump(t, frames: 10);
        var good = 0, bad = 0;
        final sw = Stopwatch()..start();
        for (var n = 0; n < 60 && sw.elapsed.inSeconds < 90 && c.state.chapter == start; n++) {
          final bot = Bot(c);
          // разобрать всё, что открылось: разговоры, бои, уроки
          for (var i = 0; i < 900 && c.mode != Mode.explore; i++) {
            switch (c.mode) {
              case Mode.dialogue:
                final d = c.dialogue!;
                d.choices.isEmpty ? c.advance() : c.choose(d.choices.firstWhere((x) => x.enabled).index);
              case Mode.battle:
                for (final e in c.battle!.enemies) {
                  e.hp = math.min(e.hp, 1);
                }
                if (c.battlePhase == BattlePhase.choosing) {
                  c.command(const AutoBattle().choose(c.battle!, c.currentMember!));
                } else {
                  c.battleContinue();
                }
              case Mode.lesson:
                c.finishLesson(8);
              case Mode.board:
                bot.board(c.state.mapId);
                c.closePanel();
              case Mode.spar:
                c.finishSpar(7);
              default:
                c.closePanel();
                c.closeMenu();
                c.mode = Mode.explore;
                c.refresh();
            }
          }
          c.checkBeats();
          if (c.mode != Mode.explore) continue;
          c.closeChapterCard();
          c.closeHint();
          bot.grow();
          c.healParty();
          await pump(t, frames: 12);
          c.staleGoal();
          final g = c.goalView;
          final goals = storyGoals(c.state);
          if (g == null || goals.isEmpty) break;
          final from = '${c.state.mapId} ${c.state.x ~/ 16},${c.state.y ~/ 16}';
          final before = bot.mark();
          if (g.at == null) {
            log.writeln('  без стрелки: $from → ${g.text} (${g.where})');
          } else {
            c.toasts.value = const [];
            c.autoGoal.value = true;
            var frames = 0;
            while (c.autoGoal.value && c.mode == Mode.explore && frames < 2400) {
              await pump(t, frames: 20);
              frames += 20;
            }
            c.staleGoal();
            final d = c.goalView?.at == null ? 0.0 : (c.goalView!.at! - Offset(c.state.x, c.state.y)).distance;
            final ok = c.mode != Mode.explore || d < 42;
            ok ? good++ : bad++;
            log.writeln('${ok ? 'ок' : 'НЕ ДОШЁЛ'}: $from → ${g.text} [${g.where}] : ${c.state.mapId} ${c.state.x ~/ 16},${c.state.y ~/ 16} '
                '${c.mode.name} $frames к., осталось ${d.round()} ${c.toasts.value.map((x) => x.text).join(' | ')}');
          }
          if (c.mode == Mode.explore && bot.mark() == before) {
            // дальше — как в тесте прохождения
            c.autoGoal.value = false;
            for (final x in goals) {
              bot.act(x);
              if (bot.mark() != before) break;
            }
            if (bot.mark() == before) c.sleep();
          }
        }
        log.writeln('глава $start: дошёл $good, нет $bad');
        File('ci-out/shots/march$ch.txt')
          ..createSync(recursive: true)
          ..writeAsStringSync('$log');
      });
    }
  }

  screen('settings', (t) async {
    await at(t, 3, 'roa', 'entry');
    c.openMenu('hero');
    await pump(t, frames: 10);
    await t.tap(find.byKey(const ValueKey('gear')));
    await pump(t, frames: 12);
    for (final (i, name) in const ['Управление', 'Бой', 'Разговоры', 'Звук', 'Картинка', 'Для тестов'].indexed) {
      await t.tap(find.text(name).last);
      await pump(t, frames: 6);
      await shot(t, 'settings_$i');
    }
    await t.tap(find.text('Бой').last);
    await pump(t, frames: 4);
    await t.tap(find.text('Сложная'));
    await pump(t, frames: 4);
    expect(c.settings.difficulty, 2);
    await t.tap(find.text('Картинка').last);
    await pump(t, frames: 4);
    await t.tap(find.text('Дальше').last);
    await pump(t, frames: 4);
    await t.tap(find.text('Готово'));
    await pump(t, frames: 10);
    c.closeMenu();
    await pump(t, frames: 10);
    await shot(t, 'settings_far');
    c.settings.cameraZoom = 2;
    await pump(t, frames: 10);
    await shot(t, 'settings_near');
    c.settings.cameraZoom = 1;
  });

  screen('trade', (t) async {
    await at(t, 8, 'millishion', 'entry', party: ['eris']);
    c.state.money = 90000;
    for (final (id, n) in const [('iron_sword', 1), ('short_sword', 2), ('rapier', 1), ('wood_sword', 1), ('cloth', 2), ('leather', 1), ('wolf_pelt', 7), ('slime_gel', 4), ('herb', 9), ('potion', 3)]) {
      c.giveItem(id, n);
    }
    c.equipBest();
    c.openShop('millis_market');
    c.mode = Mode.shop;
    c.toasts.value = const [];
    c.refresh();
    await pump(t, frames: 14);
    await shot(t, 'trade_buy');
    await t.tap(find.text('Купить').at(1));
    await pump(t, frames: 6);
    await shot(t, 'trade_new');
    await t.tap(find.text('Продать'));
    await pump(t, frames: 6);
    await shot(t, 'trade_sell');
    await t.tap(find.text('Материалы'));
    await pump(t, frames: 6);
    await shot(t, 'trade_mats');
    c.closePanel();
  });

  screen('names', (t) async {
    await at(t, 12, 'sharia', 'entry');
    c.toasts.value = const [];
    await pump(t, frames: 30);
    await shot(t, 'names_exit');
    final m = c.mapData;
    Future<void> near(String point, String name, {double dy = 14, String look = 'up'}) async {
      final p = m.points[point]!;
      c.state
        ..x = p[0] * 16 + 8
        ..y = p[1] * 16 + 13 + dy
        ..facing = look;
      await pump(t, frames: 14);
      await shot(t, 'names_$name');
    }

    await near('library_door', 'door');
    await near(c.mapDef.npcs.firstWhere((n) => n.id == 'sharia_smith').point, 'npc', dy: 16);
    await near(c.mapDef.npcs.firstWhere((n) => n.id == 'chronicler').point, 'mark', dy: 16);
    await at(t, 2, 'buena', 'spawn');
    final cow = c.mapData.points.entries.firstWhere((e) => e.key.startsWith('cow') || e.key.startsWith('chicken')).value;
    c.state
      ..x = cow[0] * 16 + 8
      ..y = cow[1] * 16 + 27
      ..facing = 'up';
    await pump(t, frames: 18);
    // коровы бродят у забора: нажать на одну из них — герой подойдёт и погладит
    for (final p in const [Offset(620, 141), Offset(592, 124), Offset(610, 135)]) {
      await t.tapAt(p);
      for (var i = 0; i < 12 && c.state.flagValue('petted') == 0; i++) {
        await pump(t, frames: 5);
      }
      if (c.state.flagValue('petted') > 0) break;
    }
    await pump(t, frames: 8);
    await shot(t, 'names_pet');
    expect(c.state.flagValue('petted'), 1);
  });

  screen('hints', (t) async {
    await at(t, 3, 'roa', 'entry');
    c.settings.tips = true;
    c.refresh();
    await pump(t, frames: 20);
    await shot(t, 'hints_card');
    c.closeHint();
    await pump(t, frames: 16);
    await shot(t, 'hints_card2');
    c.settings.tips = false;
    c.hintQueue.clear();
    // все картинки справки в четырёх моментах
    await t.pumpWidget(RepaintBoundary(
      key: key,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Material(
          color: const Color(0xFF0E1220),
          child: Wrap(spacing: 4, runSpacing: 4, children: [
            for (final h in helpTopics) HintArt(id: h.id, sheets: atlas, scale: 1.65),
          ]),
        ),
      ),
    ));
    for (final (i, ms) in const [400, 900, 800, 900].indexed) {
      await t.pump(Duration(milliseconds: ms));
      await shot(t, 'hints_$i');
    }
  });

  screen('touch', (t) async {
    // потрогать вещи: нажать на них с трёх клеток
    for (final (ch, map, what, name) in const [
      (2, 'buena', 'tree', 'tree'), (3, 'roa', 'fountain', 'fountain'), (2, 'greyrat_house', 'shelf', 'shelf'), (9, 'rosenberg', 'pine', 'snow'), (3, 'roa', 'lamp_post', 'lamp'),
    ]) {
      await at(t, ch, map, c.assets.maps[map]!.hasPoint('entry') ? 'entry' : 'spawn', party: ['rudeus']);
      final m = c.mapData;
      final size = t.view.physicalSize / t.view.devicePixelRatio;
      var done = false;
      for (final o in m.objects.where((o) => o.name.startsWith(what))) {
        final tx = o.x ~/ 16, ty = (o.y - 1) ~/ 16;
        if (tx < 14 && !c.mapDef.indoor || ty < 7 && !c.mapDef.indoor || tx > m.w - 14 && !c.mapDef.indoor || ty > m.h - 9 && !c.mapDef.indoor) continue;
        if (ty + 3 >= m.h || [1, 2, 3].any((d) => c.assets.solidAt(m, tx, ty + d))) continue;
        c.state
          ..x = tx * 16 + 8
          ..y = (ty + 3) * 16 + 13;
        await pump(t, frames: 16);
        c.toasts.value = const [];
        final vw = size.width / 2, vh = size.height / 2;
        final mw = m.w * 16.0, mh = m.h * 16.0;
        final cx = mw <= vw ? mw / 2 : c.state.x.clamp(vw / 2, mw - vw / 2), cy = mh <= vh ? mh / 2 : (c.state.y - 6).clamp(vh / 2, mh - vh / 2);
        c.tapWorld = Offset(size.width / 2 + (o.x - cx) * 2, size.height / 2 + (o.y - 6 - cy) * 2);
        await pump(t, frames: 26);
        await shot(t, 'touch_$name');
        done = true;
        break;
      }
      expect(done, isTrue, reason: 'на $map не нашлось $what');
    }
  });

  screen('seek', (t) async {
    // чего не хватает для рецепта: нажать — и герой идёт за этим
    await at(t, 12, 'sharia', 'entry', party: ['eris']);
    for (final m in ['forest', 'buena', 'mine', 'sharia_woods', 'rosenberg', 'north_road']) {
      c.state.setFlag('visited_$m');
    }
    c.state.items.clear();
    c.giveItem('ore_iron', 1);
    c.giveItem('herb', 1);
    for (final (name, open, mode) in [('forge', c.openForge, Mode.forge), ('cooking', c.openCooking, Mode.cooking), ('alchemy', c.openAlchemy, Mode.alchemy)]) {
      open();
      c.mode = mode;
      c.toasts.value = const [];
      c.refresh();
      await pump(t, frames: 12);
      await t.tap(find.byIcon(Icons.search).first);
      await pump(t, frames: 8);
      await shot(t, 'seek_$name');
      if (name != 'alchemy') c.closePanel();
      await pump(t, frames: 4);
    }
    await t.tap(find.text('Идти').first);
    await pump(t, frames: 30);
    await shot(t, 'seek_go');
    expect(c.mode, Mode.explore);
    c.openMenu('quests');
    await pump(t, frames: 10);
    await shot(t, 'seek_journal');
    c.closeMenu();
  });

  screen('hunt', (t) async {
    await at(t, 9, 'rosenberg', 'entry');
    c.state.setFlag('visited_north_road');
    c.state.setFlag('visited_forest');
    for (final e in enemies.take(60)) {
      c.state.bestiary[e.id] = 2;
    }
    c.openMenu('beasts');
    c.toasts.value = const [];
    await pump(t, frames: 14);
    await t.tap(find.text('Звери'));
    await pump(t, frames: 6);
    final o = t.getTopLeft(find.byType(GridView));
    // первый, кого можно найти отсюда
    for (var i = 0; i < 30 && find.text('Найти').evaluate().isEmpty; i++) {
      await t.tapAt(o + Offset(24.0 + (i % 6) * 48, 24.0 + (i ~/ 6) * 48));
      await pump(t, frames: 4);
      if (i == 0) await shot(t, 'hunt_0');
    }
    await shot(t, 'hunt_1');
    if (find.text('Найти').evaluate().isNotEmpty) {
      await t.ensureVisible(find.text('Найти'));
      await pump(t, frames: 4);
      await t.tap(find.text('Найти'));
      await pump(t, frames: 40);
      await shot(t, 'hunt_2');
      expect(c.hunting, isNotNull);
    }
  });

  screen('people', (t) async {
    await at(t, 12, 'sharia', 'entry', party: ['eris']);
    for (final m in ['uni_hall', 'uni_library', 'dorm', 'family_home', 'roa', 'orsted_office']) {
      c.state.setFlag('visited_$m');
    }
    for (final (id, v) in const [('eris', 45), ('norn', 20), ('nanahoshi', 12), ('linia', 25), ('cliff', 8), ('ariel', 10), ('ghislaine', 30), ('zanoba', 40)]) {
      c.state.affinity[id] = v;
    }
    c.openMenu('rel');
    c.toasts.value = const [];
    await pump(t, frames: 12);
    await shot(t, 'people_0');
    final go = find.text('Идти');
    expect(go, findsWidgets);
    await t.ensureVisible(go.first);
    await pump(t, frames: 4);
    await t.tap(go.first);
    await pump(t, frames: 40);
    await shot(t, 'people_1');
    expect(c.meeting, isNotNull);
  });

  screen('perks', (t) async {
    await at(t, 12, 'sharia', 'entry', party: ['roxy', 'eris']);
    for (final p in ['mana_well', 'focus', 'thrift', 'silent_mind', 'grip', 'stance', 'tough', 'frontliner', 'backline']) {
      c.learnPerk('hero', p);
    }
    c.openMenu('perks');
    c.toasts.value = const [];
    await pump(t, frames: 20);
    await shot(t, 'perks_0');
    await t.tap(find.text('Взять'));
    await pump(t, frames: 5);
    await shot(t, 'perks_1');
    await pump(t, frames: 20);
    c.toasts.value = const [];
    await shot(t, 'perks_2');
    c.menuTab = 'magic';
    c.refresh();
    await pump(t, frames: 10);
    await shot(t, 'perks_magic');
    c.menuTab = 'sword';
    c.refresh();
    await pump(t, frames: 10);
    await shot(t, 'perks_sword');
  });

  screen('slots', (t) async {
    saves.showSlots = true;
    await at(t, 3, 'forest', 'entry');
    await c.saveTo('slot2');
    await at(t, 7, 'zant', 'entry', party: ['eris', 'ruijerd'], hour: 18);
    await c.saveTo('slot1');
    await at(t, 11, 'lab_f1', 'entry', party: ['fitz', 'zanoba']);
    await c.saveTo('auto');
    c.openMenu('save');
    await pump(t, frames: 20);
    await shot(t, 'slots_menu');
    c.closeMenu();
    c.toTitle();
    await pump(t, frames: 30);
    await shot(t, 'slots_title');
    await t.tap(find.text('Загрузить'));
    await pump(t, frames: 20);
    await shot(t, 'slots_load');
    saves.showSlots = false;
  });

  screen('keepers', (t) async {
    await at(t, 5, 'rikarisu', 'square', party: ['eris', 'ruijerd']);
    c.addMoney(3000);
    for (final (id, n) in const [('potion', 5), ('iron_sword', 1), ('herb', 6), ('ore_iron', 9), ('ore_copper', 4), ('fish', 4), ('wolf_pelt', 3)]) {
      c.giveItem(id, n);
    }
    for (final npc in ['rik_trader', 'rik_smith']) {
      final n = c.mapDef.npcs.where((x) => x.id == npc);
      if (n.isEmpty) continue;
      c.interactNpc(n.first);
      for (var i = 0; i < 30 && c.mode == Mode.dialogue; i++) {
        final d = c.dialogue!;
        d.choices.isEmpty ? c.advance() : c.choose(d.choices.firstWhere((x) => x.enabled).index);
      }
      await pump(t, frames: 20);
      await shot(t, 'keepers_$npc');
      c.closePanel();
      await pump(t, frames: 4);
    }
    for (final (name, md, open, act) in <(String, Mode, void Function(), String)>[
      ('shop', Mode.shop, () => c.openShop('rik_market'), 'Купить'),
      ('forge', Mode.forge, c.openForge, 'Ковать'),
      ('stove', Mode.cooking, c.openCooking, 'Готовить'),
      ('cauldron', Mode.alchemy, c.openAlchemy, 'Варить'),
      ('board', Mode.board, c.openGuildBoard, 'Взять'),
    ]) {
      open();
      c.mode = md;
      c.toasts.value = const [];
      c.refresh();
      await pump(t, frames: 25);
      await shot(t, 'keepers_${name}_0');
      final b = find.widgetWithText(GoldButton, act);
      if (b.evaluate().isNotEmpty) {
        await t.tap(b.first, warnIfMissed: false);
        await pump(t, frames: 8);
        await shot(t, 'keepers_${name}_1');
      }
      c.closePanel();
      await pump(t, frames: 4);
    }
  });

  screen('minis', (t) async {
    await at(t, 10, 'sharia', 'entry', party: ['fitz', 'zanoba']);
    for (final (id, n) in const [('potion', 5), ('katana', 1), ('iron_sword', 1), ('herb', 4), ('crystal_shard', 3), ('fish', 2)]) {
      c.giveItem(id, n);
    }
    for (final (name, md, open) in <(String, Mode, void Function())>[
      ('shop', Mode.shop, () => c.openShop('roa_market')),
      ('board', Mode.board, c.openGuildBoard),
      ('forge', Mode.forge, c.openForge),
      ('cooking', Mode.cooking, c.openCooking),
      ('alchemy', Mode.alchemy, c.openAlchemy),
      ('cards', Mode.cards, c.openCards),
      ('archery', Mode.contest, () => c.openContest('archery')),
      ('race', Mode.contest, () => c.openContest('race')),
      ('snowball', Mode.contest, () => c.openContest('snowball')),
      ('sled', Mode.contest, () => c.openContest('sled')),
      ('lesson_mana', Mode.lesson, () => c.openLesson('mana', 'barrier')),
      ('lesson_runes', Mode.lesson, () => c.openLesson('runes', 'lang')),
      ('lesson_stone', Mode.lesson, () => c.openLesson('needle', 'ch1_4')),
      ('lesson_heal', Mode.lesson, () => c.openLesson('rhythm', 'ch1_5')),
      ('lesson_catch', Mode.lesson, () => c.openLesson('catch', 'wind')),
      ('lesson_water', Mode.lesson, () => c.openLesson('mana', 'ch1_1')),
      ('spar', Mode.spar, () => c.openFamilyGame('spar', 'paul')),
      ('checkers', Mode.checkers, () => c.openFamilyGame('checkers', 'aisha')),
      ('armor', Mode.armor, c.openArmor),
      ('fishing', Mode.fishing, () {}),
    ]) {
      open();
      c.mode = md;
      c.toasts.value = const [];
      c.refresh();
      await pump(t, frames: 30);
      await shot(t, 'mini_$name');
      c.closePanel();
      await pump(t, frames: 4);
    }
  });

  screen('tables', (t) async {
    await at(t, 5, 'rik_inn', 'entry', party: ['eris', 'ruijerd']);
    c.addMoney(5000);
    c.openCards();
    c.mode = Mode.cards;
    c.toasts.value = const [];
    c.refresh();
    await pump(t, frames: 20);
    await shot(t, 'tables_cards_0');
    await t.tap(find.text('Раздать'));
    await pump(t, frames: 14);
    await shot(t, 'tables_cards_1');
    await pump(t, frames: 40);
    await shot(t, 'tables_cards_2');
    if (find.text('Ещё').evaluate().isNotEmpty) {
      await t.tap(find.text('Ещё'));
      await pump(t, frames: 40);
      await shot(t, 'tables_cards_3');
    }
    if (find.text('Хватит').evaluate().isNotEmpty) await t.tap(find.text('Хватит'), warnIfMissed: false);
    for (var i = 0; i < 20 && find.text('Раздать').evaluate().isEmpty; i++) {
      await pump(t, frames: 10);
    }
    await pump(t, frames: 12);
    await shot(t, 'tables_cards_4');
    c.closePanel();
    await pump(t, frames: 4);

    await at(t, 13, 'family_home', 'entry', party: ['roxy', 'zanoba']);
    for (final who in ['aisha', 'roxy']) {
      c.openFamilyGame('checkers', who);
      c.mode = Mode.checkers;
      c.toasts.value = const [];
      c.refresh();
      await pump(t, frames: 20);
      final z = t.getSize(find.byType(CheckersView));
      final side = (math.min(z.height - 18, z.width * 0.5) / 8).floorToDouble() * 8;
      final o = Offset((z.width - side) / 2, (z.height - side) / 2);
      Future<void> tapCell(int x, int y) => t.tapAt(o + Offset((x + 0.5) * side / 8, (y + 0.5) * side / 8));
      await tapCell(2, 5);
      await pump(t, frames: 6);
      await shot(t, 'tables_checkers_${who}_0');
      await tapCell(3, 4);
      await pump(t, frames: 6);
      await shot(t, 'tables_checkers_${who}_1');
      await pump(t, frames: 60);
      await shot(t, 'tables_checkers_${who}_2');
      c.closePanel();
      await pump(t, frames: 4);
    }
    c.openArmor();
    c.mode = Mode.armor;
    c.toasts.value = const [];
    c.refresh();
    await pump(t, frames: 20);
    await shot(t, 'tables_armor_0');
    for (var i = 0; i < 14 && find.text('Закрепить').evaluate().isNotEmpty; i++) {
      await t.tap(find.text('Закрепить'));
      await pump(t, frames: 6);
      if (i.isEven) await shot(t, 'tables_armor_${i + 1}');
      await pump(t, frames: 14);
    }
    await pump(t, frames: 30);
    await shot(t, 'tables_armor_z');
    await pump(t, frames: 90);
    c.state.setFlag('armor_q', 3);
    for (var i = 0; i < 90 && c.mode == Mode.dialogue; i++) {
      final d = c.dialogue!;
      d.choices.isEmpty ? c.advance() : c.choose(d.choices.firstWhere((x) => x.enabled).index);
    }
    c.state.setFlag('armor_done');
    if (!c.state.has('magic_armor')) c.giveItem('magic_armor');
    c.healParty();
    c.startBattleDev('orsted_golem');
    c.toasts.value = const [];
    await pump(t, frames: 150);
    if (c.battle!.canArmor(c.currentMember!)) c.command(const ArmorCmd());
    for (var i = 0; i < 6 && c.battlePhase == BattlePhase.choosing; i++) {
      c.command(const AutoBattle().choose(c.battle!, c.currentMember!));
    }
    await pump(t, frames: 60);
    await shot(t, 'tables_armor_fight');
  });

  screen('map', (t) async {
    for (final (ch, map, point) in const [(2, 'buena', 'square'), (6, 'wind_port', 'entry'), (10, 'sharia', 'entry'), (16, 'irel', 'entry')]) {
      await at(t, ch, map, point);
      final path = ['buena', 'road', 'roa', 'mine', 'wasteland', 'rikarisu', 'desert', 'wind_port', 'zant', 'great_forest', 'doldia', 'millishion',
        'red_jaw', 'fittoa_ruins', 'north_road', 'rosenberg', 'sharia', 'rapan', 'begaritt_dunes', 'lab_f1', 'sky_fortress', 'asura_road', 'ars', 'necross', 'irel'];
      for (final m in path.take(path.indexOf(map) + 1)) {
        c.state.setFlag('visited_$m');
      }
      c.openMenu('map');
      c.toasts.value = const [];
      await pump(t, frames: 12);
      await shot(t, 'map_ch$ch');
      c.closeMenu();
      await pump(t, frames: 2);
    }
  });

  screen('victory', (t) async {
    await at(t, 10, 'sharia', 'entry', party: ['fitz', 'zanoba']);
    c.startBattleDev('auber');
    await pump(t, frames: 6);
    for (final (name, boss) in const [('win', false), ('boss', true)]) {
      final rep = BattleReport(outcome: BattleOutcome.won, nonLethal: false, boss: boss)
        ..xp = 640
        ..xpNote = boss ? '' : 'отряд отдохнул'
        ..money = 260
        ..loot.addAll({'crystal_shard': 2, 'potion': 1, 'mana_ring': 1, if (boss) 'elite_core': 1, if (boss) 'flame_blade': 1})
        ..rounds = 7
        ..par = 9
        ..medals = boss ? const [true, true, false] : const []
        ..notes.addAll(['Рудеус: «Каменное ядро» теперь без слов!', 'Големы в подвале: 2/3', 'Новое в бестиарии: Каменный голем']);
      for (final (i, sh) in c.state.partySheets.indexed) {
        rep.rows.add(ReportRow(sh.name, sh.sprite, sh.level, 0.3 + i * 0.15, sh.level + (i.isEven ? 1 : 0), i.isEven ? 0.4 : 0.8, i != 3));
      }
      c.report = rep;
      c.battlePhase = BattlePhase.result;
      c.toasts.value = const [];
      c.refresh();
      await pump(t, frames: 60);
      await shot(t, 'victory_$name');
    }
  });

  // Плёнка первых минут новой игры: каждый новый экран — снимок.
  Future<void> film(WidgetTester t, int part) async {
    if (part == 1) {
      c.newGame('Рейн');
    } else {
      // начало пропускает бот
      c.newGame('Рейн');
      Bot(c).run(untilChapter: part);
    }
    c.toasts.value = const [];
    _film = _mark = '';
    _stuck = 0;
    await pump(t, frames: 10);
    var n = 0;
    final log = StringBuffer();
    var last = '';
    Future<void> snap(String what) async {
      if (what == last || n >= _filmMax || (_filmShort && what.startsWith('диалог') && what.contains('/false:') && n.isOdd && _skip++ % 3 != 0)) return;
      last = what;
      log.writeln('$n: $what');
      await shot(t, 'film${part}_${n.toString().padLeft(2, '0')}');
      n++;
    }

    final ai = AutoBattle(useItems: true, thriftyMana: false);
    for (var i = 0; i < 1400 && n < _filmMax; i++) {
      final s = c.state;
      switch (c.mode) {
        case Mode.dialogue:
          final d = c.dialogue!;
          await pump(t, frames: 2);
          // не каждую реплику: снимок, когда сменилась сцена, говорящий или есть выбор
          final key = 'диалог ${d.bg}/${d.speaker}/${d.choices.isNotEmpty}: ${d.text}';
          if (d.choices.isNotEmpty || '${d.bg}/${d.speaker}' != _film) {
            _film = '${d.bg}/${d.speaker}';
            await pump(t, frames: 30);
            await snap(key);
          }
          if (d.choices.isEmpty) {
            c.advance();
          } else {
            c.choose(d.choices.firstWhere((x) => x.enabled).index);
          }
        case Mode.battle:
          final b = c.battle!;
          if (c.battlePhase == BattlePhase.choosing) {
            if (b.round <= 1) {
              await pump(t, frames: 20);
              await snap('бой ${b.group.id} р.${b.round} ${c.currentMember?.name} ${c.hint?.title}');
            }
            c.closeHint();
            c.command(ai.choose(b, c.currentMember!));
          } else {
            if (c.battlePhase == BattlePhase.result) {
              await pump(t, frames: 60);
              await snap('итог ${b.group.id}');
            }
            c.battleContinue();
          }
        case Mode.explore:
          c.checkBeats();
          if (c.mode != Mode.explore) continue;
          await pump(t, frames: 26);
          if (c.chapterCard != null) {
            await pump(t, frames: 30);
            await snap('заставка ${c.chapterCard}');
            c.closeChapterCard();
            continue;
          }
          if (c.hint != null) {
            await snap('подсказка ${c.hint?.title}');
            c.closeHint();
            continue;
          }
          await snap('мир ${s.mapId}: ${s.objective} д.${s.day}');
          final bot = Bot(c)
            ..grow()
            ..gear();
          c.healParty();
          final goals = storyGoals(s);
          if (goals.isEmpty) break;
          final mark = bot.mark();
          if (mark == _mark) {
            // простым способом не вышло — дальше ведёт бот из теста прохождения
            for (final g in goals) {
              bot.act(g);
              if (bot.mark() != mark) break;
            }
            if (bot.mark() == mark) c.sleep();
            if (++_stuck > 30) break;
            _mark = bot.mark();
            continue;
          }
          _mark = mark;
          final g = goals.first;
          if (g.map != s.mapId) {
            bot.walkTo(g.map);
          } else {
            switch (g.kind) {
              case GoalKind.npc:
                c.interactNpc(mapDefs[g.map]!.npcs.firstWhere((x) => x.id == g.id));
              case GoalKind.object:
                c.interactObject(mapDefs[g.map]!.objects.firstWhere((x) => x.id == g.id));
              case GoalKind.trigger:
                c.onTrigger(mapDefs[g.map]!.triggers.firstWhere((x) => x.scene == g.id));
              case GoalKind.spawn:
                c.encounter(mapDefs[g.map]!.spawns.firstWhere((x) => x.id == g.id));
              case GoalKind.sleep:
                c.sleep();
                c.checkBeats(wake: true);
              case GoalKind.visit:
                break;
            }
          }
        case Mode.lesson:
          await pump(t, frames: 10);
          await snap('урок ${c.lessonKind}');
          c.finishLesson(8);
        case Mode.board:
          await pump(t, frames: 10);
          await snap('экран доски');
          Bot(c).board(s.mapId);
          c.closePanel();
        case Mode.spar:
          await pump(t, frames: 10);
          await snap('спарринг');
          c.finishSpar(7);
        default:
          await pump(t, frames: 10);
          await snap('экран ${c.mode.name}');
          c.closePanel();
          c.closeMenu();
          c.mode = Mode.explore;
          c.refresh();
      }
    }
    File('ci-out/shots/film$part.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(log.toString());
  }

  for (final part in const [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 16]) {
    screen('film${part}_', (t) => film(t, part));
  }

  // Постановка сцен по всей игре: бот проходит сюжет, сцены на нарисованном фоне — снимаются.
  screen('stages', (t) async {
    c.newGame('Рейн');
    final found = <(String, String, String)>[]; // сцена, сейв, описание
    final seen = <String>{};
    final log = StringBuffer();
    final bot = Bot(c, fightShare: 0.3)
      ..onScene = (c, id) {
        if (!seen.add(id)) return;
        final d = c.dialogue!;
        if (d.bg == 'map') return;
        found.add((id, encodeSave(c.state, place: ''), 'гл.${c.state.chapter} $id: ${d.bg} ${c.stage}'));
      };
    bot.run();
    final step = math.max(1, found.length ~/ 40);
    for (var i = 0; i < found.length; i++) {
      log.writeln('${i % step == 0 ? '*' : ' '} ${found[i].$3}');
      if (i % step != 0) continue;
      saves.mem['x'] = found[i].$2;
      await t.runAsync(() => c.loadSlot('x'));
      c.closeChapterCard();
      c.playScene(found[i].$1);
      for (var k = 0; k < 2 && (c.dialogue?.choices.isEmpty ?? false); k++) {
        c.advance();
      }
      c.toasts.value = const [];
      if (c.mode != Mode.dialogue) continue;
      await pump(t, frames: 36);
      await shot(t, 'stage_${(i ~/ step).toString().padLeft(2, '0')}');
    }
    File('ci-out/shots/stages.txt')
      ..createSync(recursive: true)
      ..writeAsStringSync(log.toString());
  });

  // Ключевые сцены: каждый узел из списка — отдельный кадр.
  screen('drama', (t) async {
    const list = [
      (8, 'red_jaw', 'ruijerd_farewell', ['eris', 'ruijerd'], 'ruijerd_farewell', ['r0', 'gift']),
      (8, 'fittoa_ruins', 'from_north', ['eris'], 'fittoa_arrival', ['f0']),
      (8, 'refugee_hq', 'entry', ['eris'], 'alphonse_news', ['a0', 'night', 'dawn']),
      (11, 'lab_hydra', 'entry', ['roxy', 'paul'], 'hydra_fight', ['h0', 'after', 'fall', 'zenith']),
      (12, 'family_yard', 'entry', ['roxy', 'fitz'], 'paul_grave', ['p0', 'quiet']),
      (13, 'family_home', 'entry', ['eris'], 'interlude_eris', ['e0', 'e2', 'e5']),
      (12, 'family_home', 'entry', ['paul'], 'interlude_paul', ['p0', 'p1', 'p2']),
      (12, 'sharia', 'hall_front', ['roxy'], 'realtor', ['*']),
    ];
    for (final (ch, map, point, party, scene, nodes) in list) {
      await at(t, ch, map, point, party: party);
      for (final n in nodes) {
        c.abortScene();
        c.playScene(scene, node: n == '*' ? null : n);
        if (c.mode != Mode.dialogue) continue;
        c.toasts.value = const [];
        await pump(t, frames: 40);
        await shot(t, 'drama_${scene}_${n == '*' ? 'a' : n}');
      }
      c.abortScene();
    }
    // разговор на карте: спутники встают вокруг
    for (final (ch, map, point, party, scene) in const [
      (5, 'rikarisu', 'inn_front', ['eris', 'ruijerd'], 'rik_arrival'),
      (13, 'orsted_office', 'entry', ['eris', 'roxy'], 'orsted_mentor'),
    ]) {
      await at(t, ch, map, point, party: party);
      c.state.languages['demon'] = 30;
      c.abortScene();
      c.playScene(scene);
      await pump(t, frames: 70);
      await shot(t, 'drama_map_${scene}_0');
      c.advance();
      c.advance();
      await pump(t, frames: 50);
      await shot(t, 'drama_map_${scene}_1');
    }
  });

  screen('yolka', (t) async {
    const list = [
      (2, 'greyrat_house', 'hero_wake', <String>[], 'yolka_first', ['y0', 'tree', 'ice', 'guest', 'top', 'gifts', 'end']),
      (5, 'rik_inn', 'beds', ['eris', 'ruijerd'], 'yolka_waste', ['w1', 'w2']),
      (9, 'rosen_inn', 'beds', ['sara', 'suzanne'], 'yolka_north', ['n0', 'tree', 'look', 'up']),
      (10, 'dorm', 'beds', ['fitz', 'zanoba'], 'yolka_dorm', ['d0', 'julie', 'fitz', 'nana', 'end']),
      (11, 'lab_hydra', 'entry', ['roxy', 'paul'], 'yolka_star11', ['s0']),
      (12, 'family_home', 'entry', ['roxy', 'fitz'], 'yolka_home', ['a0', 'mine', 'hang', 'zen', 'end']),
    ];
    for (final (ch, map, point, party, scene, nodes) in list) {
      await at(t, ch, map, point, party: party);
      for (final n in nodes) {
        c.abortScene();
        c.playScene(scene, node: n);
        c.toasts.value = const [];
        await pump(t, frames: 40);
        await shot(t, 'yolka_${scene.substring(6)}_$n');
      }
      c.abortScene();
    }
    // ёлки на картах
    for (final (ch, map, point) in const [(2, 'greyrat_house', 'entry'), (2, 'buena', 'square'), (12, 'family_home', 'entry'), (12, 'sharia', 'market')]) {
      await at(t, ch, map, point, hour: map == 'sharia' ? 20 : 17);
      c.state.setFlag('yolka_first');
      c.state.setFlag('house_cleared');
      c.state.setFlag('beat_yolka_home');
      while (c.state.season != 3) {
        c.state.day++;
      }
      c.state.setFlag('yolka_home', c.state.day);
      c.teleport(map, point);
      await pump(t, frames: 60);
      await shot(t, 'yolka_map_$map');
    }
  });

  screen('saidlog', (t) async {
    await at(t, 8, 'red_jaw', 'ruijerd_farewell', party: ['eris', 'ruijerd']);
    c.playScene('ruijerd_farewell');
    for (var i = 0; i < 40 && c.mode == Mode.dialogue && c.said.length < 9; i++) {
      final d = c.dialogue!;
      d.choices.isEmpty ? c.advance() : c.choose(0);
    }
    await pump(t);
    await t.tap(find.byIcon(Icons.history));
    await pump(t);
    await shot(t, 'saidlog');
  });

  screen('looks', (t) async {
    await at(t, 5, 'wasteland', 'entry', party: ['eris', 'ruijerd']);
    c.setLook(4);
    c.openMenu('hero');
    await pump(t);
    await shot(t, 'look_menu');
    await t.tap(find.byKey(const ValueKey('hair')));
    await pump(t);
    await shot(t, 'look_pick');
    await t.tap(find.text('Готово'));
    await pump(t);
    c.closeMenu();
    c.setLook(2);
    c.startBattleDev('lizards');
    await pump(t, frames: 40);
    await shot(t, 'look_battle');
    c.setLook(0);
  });

  screen('rooms', (t) async {
    for (final (ch, map, point, hour) in const [
      (2, 'greyrat_house', 'entry', 9),
      (2, 'greyrat_house', 'paul', 22),
      (3, 'guild', 'entry', 14),
      (4, 'manor', 'entry', 11),
      (5, 'rik_inn', 'entry', 18),
      (7, 'millis_tavern', 'entry', 21),
      (9, 'rosen_inn', 'entry', 10),
      (10, 'uni_hall', 'entry', 10),
      (10, 'dorm', 'entry', 8),
      (10, 'uni_library', 'entry', 15),
      (12, 'family_home', 'entry', 9),
      (14, 'ars_palace', 'entry', 12),
      (15, 'necross_hall', 'entry', 20),
      (13, 'orsted_office', 'entry', 16),
      (3, 'buena_store', 'entry', 10),
    ]) {
      await at(t, ch, map, point, hour: hour);
      c.toasts.value = const [];
      await pump(t, frames: 50);
      await shot(t, 'room_${map}_$hour');
    }
  });

  screen('caves', (t) async {
    for (final (ch, map, point) in const [
      (3, 'mine', 'goblins'),
      (5, 'ruins', 'entry'),
      (7, 'slaver_den', 'entry'),
      (9, 'ice_cave', 'entry'),
      (11, 'lab_f1', 'entry'),
      (11, 'lab_f2', 'entry'),
      (11, 'lab_hydra', 'hydra_front'),
      (13, 'tower_f1', 'entry'),
      (13, 'tower_top', 'entry'),
      (14, 'catacombs_f1', 'entry'),
      (14, 'catacombs_f2', 'entry'),
      (16, 'sokas_cave', 'entry'),
    ]) {
      await at(t, ch, map, point);
      c.toasts.value = const [];
      for (var i = 0; i < 12; i++) {
        final d = 6 * 16.0 / 12;
        if (!c.assets.solidAt(c.mapData, (c.state.x / 16).floor(), ((c.state.y - d - 4) / 16).floor())) c.state.y -= d;
      }
      await pump(t, frames: 50);
      await shot(t, 'cave_$map');
    }
  });

  screen('homes', (t) async {
    for (final (ch, id) in const [(3, 'home_buena_house6'), (3, 'home_roa_house1'), (5, 'home_rikarisu_house1'), (7, 'home_millishion_house1'), (9, 'home_rosenberg_house6'), (11, 'home_rapan_house4')]) {
      await at(t, ch, id, 'entry');
      await shot(t, 'home_${id}_a');
      c.interactNpc(c.mapDef.npcs.first);
      await pump(t, frames: 60);
      await shot(t, 'home_${id}_b');
      c.abortScene();
    }
  });

  screen('finds', (t) async {
    for (final (ch, map, point) in const [(2, 'buena', 'square'), (6, 'desert', 'caravan'), (10, 'sharia', 'market')]) {
      await at(t, ch, map, point);
      final p = c.finds.whereType<List<int>>().first;
      c.state.x = p[0] * 16 - 24;
      c.state.y = p[1] * 16 + 24;
      await pump(t, frames: 18);
      await shot(t, 'finds_${map}_a');
      c.state.setFlag('treasure_at', treasurePlaces.indexOf(map) + 1);
      final q = c.treasureSpot!;
      c.state.x = q[0] * 16 - 20;
      c.state.y = q[1] * 16 + 10;
      c.track('t:treasure');
      await pump(t, frames: 18);
      await shot(t, 'finds_${map}_x');
    }
  });

  screen('barks', (t) async {
    for (final (ch, map, point) in const [(2, 'greyrat_house', 'entry'), (3, 'roa', 'market'), (10, 'uni_hall', 'entry')]) {
      await at(t, ch, map, point);
      for (var k = 0; k < 4; k++) {
        await pump(t, frames: 45);
        await shot(t, 'bark_${map}_$k');
      }
    }
  });
}

String _film = '', _mark = '';
int _stuck = 0;
int _skip = 0;
int get _filmMax => _filmShort ? 36 : 70;
const _filmShort = bool.fromEnvironment('SHORT', defaultValue: true);

/// Раскадровка магии: строка — заклинание, столбцы — время.
class _FxSheet extends CustomPainter {
  _FxSheet(this.list);
  final List<(String, String)> list;

  @override
  void paint(Canvas c, Size z) {
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF3A4A3A));
    final rows = (list.length / 2).ceil(), h = z.height / rows, w = z.width / 2;
    for (var i = 0; i < list.length; i++) {
      final ox = (i % 2) * w, oy = (i ~/ 2) * h;
      c.save();
      c.clipRect(Rect.fromLTWH(ox, oy, w - 2, h - 2));
      c.drawRect(Rect.fromLTWH(ox, oy, w - 2, h - 2), Paint()..color = i.isEven ? const Color(0xFF44563F) : const Color(0xFF3C4C44));
      final s = h / 190;
      c.translate(ox, oy);
      c.scale(s);
      final fx = SpellFx(c);
      final ww = w / s;
      for (var k = 0; k < 6; k++) {
        final x = ww * (0.10 + 0.165 * k);
        c.drawRect(Rect.fromLTWH(x - 14, 128, 28, 44), Paint()..color = const Color(0x55202030));
        if (k < 2) {
          fx.flight(list[i].$2, Offset(x + 60, 150), Offset(x, 150), 172, const [0.45, 0.9][k]);
        } else {
          fx.burst(list[i].$2, Offset(x, 150), 172, SpellFx.life(list[i].$2) * const [0.12, 0.35, 0.6, 0.85][k - 2]);
        }
      }
      c.restore();
    }
  }

  @override
  bool shouldRepaint(_FxSheet old) => true;
}

class _SlashSheet extends CustomPainter {
  @override
  void paint(Canvas c, Size z) {
    c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF3A4A3A));
    final fx = SpellFx(c);
    const kinds = ['', 'tech:swordGod', 'tech:waterGod', 'tech:northGod', 'claw'];
    for (var j = 0; j < kinds.length; j++) {
      for (var i = 0; i < 7; i++) {
        final at = Offset(z.width * (0.07 + 0.14 * i), z.height * (0.1 + 0.2 * j));
        c.drawRect(Rect.fromCenter(center: at, width: 30, height: 44), Paint()..color = const Color(0x55202030));
        fx.slash(at, j == 4 ? 0 : 3.14, 0.08 + 0.14 * i, kinds[j]);
      }
    }
  }

  @override
  bool shouldRepaint(_SlashSheet old) => true;
}
