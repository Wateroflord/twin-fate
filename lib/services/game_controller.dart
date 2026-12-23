/// Главный «мозг» игры: состояние, диалоги, бои, сейвы. Интерфейс и Flame только показывают.
library;

import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import '../content/abyss.dart';
import '../content/achievements.dart';
import '../content/alchemy.dart';
import '../content/bounties.dart';
import '../content/collections.dart';
import '../content/cast.dart';
import '../content/pets.dart';
import '../content/daily.dart';
import '../content/scenes_ch12.dart' show seeds, dinnerDishes;
import '../content/scenes_home.dart' show homeEventFor;
import '../content/banter.dart';
import '../content/homes.dart';
import '../content/scenes_tower.dart' show roadEventFor, roadAmbushGroup, runeOrders;
import '../content/cooking.dart';
import '../content/forge.dart';
import '../content/help.dart';
import '../content/home_rooms.dart';
import '../content/goals.dart';
import '../content/scenes_yolka.dart' show festName, yolkaBuena, yolkaHome;
import '../content/stagecraft.dart';
import '../content/story.dart';
import '../content/touch.dart';
import '../content/finds.dart';
import '../content/world.dart';
import '../core/battle.dart';
import '../core/battle_ai.dart';
import '../core/boss_tips.dart';
import '../core/boss_tune.dart';
import '../core/character.dart';
import '../core/dialogue.dart';
import '../core/enemies.dart';
import '../core/game_state.dart';
import '../core/items.dart';
import '../core/looks.dart';
import '../core/languages.dart';
import '../core/magic.dart';
import '../core/perks.dart';
import '../core/progression.dart';
import '../core/quests.dart';
import '../core/races.dart';
import '../core/ranks.dart';
import '../core/save_codec.dart';
import '../core/sword.dart';
import '../core/world.dart';
import 'save_service.dart';
import 'sound.dart';
import 'world_assets.dart';

const int buildNumber = int.fromEnvironment('BUILD', defaultValue: 0);

enum Mode { title, explore, dialogue, battle, menu, shop, board, forge, fishing, cooking, cards, contest, alchemy, lesson, spar, checkers, armor }

enum BattlePhase { choosing, log, result }

class ChoiceView {
  ChoiceView(this.index, this.text, this.enabled, this.need);
  final int index;
  final String text;
  final bool enabled;
  final String? need;
}

class DialogueView {
  DialogueView({
    required this.speaker,
    required this.text,
    required this.sprite,
    required this.choices,
    required this.bg,
    required this.foreign,
    this.emo,
    this.original,
    this.translator,
  });

  /// Что было сказано на самом деле (только для чужой речи) — чтобы подсветить знакомые слова.
  final String? original;

  /// Кто из отряда переводит чужую речь (null — некому).
  final String? translator;

  /// Эмоция портрета, заданная сценой (null — угадывается по тексту).
  final String? emo;
  final String? speaker;
  final String text;
  final String? sprite;
  final List<ChoiceView> choices;
  final String bg;

  /// Речь на плохо знакомом языке.
  final bool foreign;
}

/// Куда сейчас ведёт стрелка: текст цели, место на этой карте (в пикселях мира), сама ли это цель или дорога к ней.
/// Просьба дойти: до человека, до двери или просто до места (в пикселях карты).
class WalkWish {
  const WalkWish({this.npc, this.warp, this.spot});
  final String? npc;
  final String? warp;
  final Offset? spot;
}

class GoalView {
  const GoalView({required this.key, required this.text, required this.at, required this.here, required this.where, this.mapId});
  final String key;
  final String text;
  final Offset? at;
  final bool here;

  /// Название карты, где цель (пусто — здесь).
  final String where;

  /// Карта, где цель на самом деле.
  final String? mapId;
}

/// Боец в отчёте о бое: уровень и доля опыта до и после.
class ReportRow {
  const ReportRow(this.name, this.sprite, this.levelBefore, this.xpBefore, this.levelAfter, this.xpAfter, this.alive);
  final String name, sprite;
  final int levelBefore, levelAfter;
  final double xpBefore, xpAfter;
  final bool alive;
}

/// Итоги боя для экрана победы.
class BattleReport {
  BattleReport({required this.outcome, required this.nonLethal, required this.boss});
  final BattleOutcome outcome;
  final bool nonLethal, boss;
  int xp = 0;
  String xpNote = '';
  int money = 0;
  final List<ReportRow> rows = [];
  final Map<String, int> loot = {};

  /// Испытания босса: взято ли каждое (пусто — не босс).
  List<bool> medals = const [];
  int rounds = 0, par = 0;

  /// Остальное: выученное, задания, бестиарий, советы.
  final List<String> notes = [];
}

class Toast {
  Toast(this.text, {this.item}) : at = DateTime.now();
  final String text;

  /// Предмет, чью иконку показать.
  final String? item;
  final DateTime at;
}

class GameController extends ChangeNotifier implements EffectHost {
  GameController(this.assets, this.saves, {Sound? sound}) : sound = sound ?? Sound();

  final WorldAssets assets;
  final SaveService saves;
  final Sound sound;

  /// Музыка, которую поставила сцена (до её конца).
  String? musicOverride;
  Settings settings = Settings();

  GameState? _state;
  @override
  GameState get state => _state!;
  bool get inGame => _state != null;

  Mode mode = Mode.title;
  Mode? _pendingMode;

  /// Растёт при смене карты — Flame перезагружает карту.
  int mapVersion = 0;

  /// Растёт, когда меняются NPC/монстры/предметы на карте.
  int worldVersion = 0;

  Offset joystick = Offset.zero;
  bool actionRequested = false;

  /// Нажатие на карту (в точках экрана): герой пойдёт туда. Забирает lib/game/auto_walk.dart.
  Offset? tapWorld;

  /// Куда идти по плану города (закрыли меню — пошёл).
  WalkWish? walkWish;

  /// Вкладка «Карта»: показать план этого места, а не весь мир.
  bool mapHere = false;

  /// Есть ли у этого места план: улицы — да, комнаты и лабиринты — нет.
  bool get hasPlan => inGame && !mapDef.indoor && !mapDef.fog;

  /// Герой сам идёт к цели задания (кнопка у плашки цели).
  final ValueNotifier<bool> autoGoal = ValueNotifier(false);
  final ValueNotifier<String?> actionHint = ValueNotifier(null);
  final ValueNotifier<List<Toast>> toasts = ValueNotifier(const []);

  /// Счётчик новых целей: плашка цели вспыхивает, когда он вырос. [goalSeen] — что игрок уже видел.
  int goalNews = 0, goalSeen = 0;

  /// После побега монстры не нападают несколько секунд.
  DateTime graceUntil = DateTime.fromMillisecondsSinceEpoch(0);
  bool noClip = false;
  bool godMode = false;

  MapDef get mapDef => mapDefs[state.mapId]!;
  MapData get mapData => assets.maps[state.mapId]!;

  // ------------------------------------------------------------------ запуск

  Future<void> init() async {
    settings = await saves.loadSettings();
    sound.setVolumes(settings.musicVolume, settings.sfxVolume);
    sound.haptics = settings.vibration;
  }

  void applySettings() {
    saves.saveSettings(settings);
    sound.setVolumes(settings.musicVolume, settings.sfxVolume);
    sound.haptics = settings.vibration;
    notifyListeners();
  }

  // ------------------------------------------------------------------ музыка

  static const Map<String, String> _mapMusic = {
    'buena': 'childhood',
    'greyrat_house': 'home',
    'buena_store': 'home',
    'buena_elder': 'home',
    'forest': 'forest',
    'road': 'journey',
    'roa': 'city_dance',
    'guild': 'tavern',
    'roa_inn': 'tavern',
    'manor': 'manor',
    'mine': 'cave',
    'wasteland': 'wastes',
    'rikarisu': 'city',
    'rik_guild': 'tavern',
    'rik_inn': 'tavern',
    'ruins': 'dungeon',
    'desert': 'adventure',
    'wind_port': 'sunny',
    'port_inn': 'tavern',
    'zant': 'city',
    'zant_inn': 'tavern',
    'great_forest': 'rainwood',
    'doldia': 'rainwood',
    'doldia_jail': 'sad',
    'slaver_den': 'dungeon',
    'millishion': 'temple',
    'millis_tavern': 'tavern',
    'red_jaw': 'dragon',
    'north_road': 'north',
    'rosenberg': 'north',
    'rosen_inn': 'tavern',
    'rosen_guild': 'home',
    'ice_cave': 'ice',
    'sharia': 'academy',
    'rapan': 'bazaar',
    'rapan_tavern': 'tavern',
    'begaritt_dunes': 'desert',
    'lab_f1': 'dungeon',
    'lab_f2': 'dungeon',
    'lab_deep_a': 'crypt',
    'lab_deep_b': 'crypt',
    'lab_deep_c': 'crypt',
    'lab_hydra': 'lair',
    'family_home': 'family',
    'sharia_woods': 'mystic',
    'tower_f1': 'lair',
    'tower_f2': 'lair',
    'tower_f3': 'lair',
    'tower_top': 'mystic',
    'sky_fortress': 'sky',
    'asura_road': 'journey',
    'ars': 'asura',
    'ars_palace': 'asura',
    'darius_manor': 'crypt',
    'necross': 'demon_land',
    'necross_hall': 'manor',
    'stone_forest': 'wastes',
    'irel': 'village',
    'irel_inn': 'tavern',
    'superd_forest': 'lost_village',
    'sokas_cave': 'cave',
    'catacombs_f1': 'crypt',
    'catacombs_f2': 'dungeon',
    'orsted_office': 'mentor',
    'family_yard': 'village',
    'family_basement': 'cave',
    'uni_hall': 'academy',
    'uni_library': 'study',
    'dorm': 'dorm',
    'fittoa_ruins': 'lament',
    'refugee_hq': 'sad',
    'customs': 'home',
    'warehouse': 'night',
    'ship': 'boat',
  };

  static const _wildMaps = {
    'wasteland', 'desert', 'ruins', 'red_jaw', 'great_forest', 'slaver_den', 'begaritt_dunes', 'stone_forest', 'necross', 'superd_forest',
  };

  String? get currentTrack {
    if (!inGame || mode == Mode.title) return holiday ? 'holiday' : 'title';
    if (mode == Mode.battle) {
      final b = battle;
      if (b == null) return 'battle';
      if (battlePhase == BattlePhase.result) return b.outcome == BattleOutcome.lost ? 'sad' : null;
      if (b.group.id.startsWith('arena')) return 'arena';
      if (b.group.music != null) return b.group.music;
      // в поздних главах и на диких землях — своя музыка боя
      if (b.group.boss) return state.chapter >= 8 ? 'boss_dread' : 'boss';
      if (_wildMaps.contains(state.mapId)) return 'battle_wild';
      return state.chapter >= 9 ? 'battle_steel' : 'battle';
    }
    if (musicOverride != null) return musicOverride;
    final sc = _scene?.id;
    if (sc != null && (sc.startsWith('yolka_') || sc == 'hev_yolka' || sc == 'holiday_gift')) return 'holiday';
    final id = state.mapId;
    // дома, пока стоит ёлка, играет праздничный вальс
    if ((id == 'greyrat_house' && yolkaBuena(state)) || (id == 'family_home' && yolkaHome(state))) return 'holiday';
    if (isNight && const {'greyrat_house', 'family_home'}.contains(id)) return 'home_night';
    if (isNight && const {'buena', 'roa', 'road', 'rosenberg', 'sharia'}.contains(id)) return 'night';
    return _mapMusic[id] ?? (homeById.containsKey(id) ? 'home' : 'village');
  }

  /// Заставка новой главы (номер) — показывается один раз, когда глава началась и герой снова на карте.
  int? chapterCard;
  int _cardChapter = 0;

  void closeChapterCard() {
    if (chapterCard == null) return;
    chapterCard = null;
    notifyListeners();
  }

  void _checkChapterCard() {
    if (mode != Mode.explore || state.chapter <= _cardChapter) return;
    _cardChapter = state.chapter;
    chapterCard = state.chapter;
    sound.sfx('chapter_sting', volume: 0.8);
  }

  @override
  void notifyListeners() {
    if (inGame) {
      _checkChapterCard();
      _checkAchievements();
      if (mode == Mode.explore) _contextTips();
    }
    sound.music(currentTrack);
    super.notifyListeners();
  }

  // ------------------------------------------------------------------ достижения

  bool _checkingAch = false;

  void _checkAchievements() {
    if (_checkingAch) return;
    _checkingAch = true;
    try {
      final got = <Achievement>[];
      for (final a in achievements) {
        final key = 'ach_${a.id}';
        if (state.flag(key) || !a.done(state)) continue;
        state.setFlag(key);
        state.money += a.money;
        got.add(a);
      }
      if (got.isEmpty) return;
      final cash = got.fold<int>(0, (sum, a) => sum + a.money);
      if (got.length <= 2) {
        for (final a in got) {
          toast('🏆 Достижение: ${a.title}${a.money > 0 ? ' (+${formatMoney(a.money)})' : ''}');
        }
      } else {
        // например, при загрузке старого сейва — одним сообщением
        toast('🏆 Открыто достижений: ${got.length} (+${formatMoney(cash)}). Список — в меню.');
      }
      sound.sfx('secret', volume: 0.8);
    } finally {
      _checkingAch = false;
    }
  }

  int get achievementsDone => achievements.where((a) => state.flag('ach_${a.id}')).length;

  // ------------------------------------------------------------------ подсказки новичку

  /// Показать подсказку один раз за игру.
  void tip(String id, String text) {
    if (!inGame || !settings.tips || state.flag('tip_$id')) return;
    state.setFlag('tip_$id');
    toast('💡 $text');
  }

  /// Карточки справки «впервые встретил механику» — по одной, по очереди.
  final List<String> hintQueue = [];
  HelpTopic? get hint => hintQueue.isEmpty ? null : helpById(hintQueue.first);

  /// Показать справку по механике один раз за игру (если подсказки включены).
  void showHint(String id) {
    if (!inGame || !settings.tips || state.flag('hint_$id') || hintQueue.contains(id) || helpById(id) == null) return;
    state.setFlag('hint_$id');
    hintQueue.add(id);
    notifyListeners();
  }

  void closeHint() {
    if (hintQueue.isNotEmpty) hintQueue.removeAt(0);
    notifyListeners();
  }

  // ------------------------------------------------------------------ стрелка к цели

  // ------------------------------------------------------------------ находки

  String _findsKey = '';
  List<List<int>> _finds = const [];
  List<int>? _treasure;

  /// Клетки с блёстками на этой карте сегодня (подобранные — null).
  List<List<int>?> get finds {
    if (!inGame || !hasFinds(state.mapId)) return const [];
    final key = '${state.mapId}/${state.day}/${state.flagValue('treasure_at')}/${state.flagValue('treasures')}';
    if (key != _findsKey) {
      _findsKey = key;
      final d = mapData;
      final free = walkable(d, _nearestFree(d), (x, y) => assets.solidAt(d, x, y));
      _finds = free.length < 80 ? const [] : findSpots(d, free, state.day, count: 2 + (free.length > 700 ? 2 : 1));
      _treasure = treasureMapOf(state) == state.mapId ? (findSpots(d, free, 5000 + state.flagValue('treasures'), count: 1).firstOrNull) : null;
    }
    final v = state.flagValue('spk_${state.mapId}');
    final mask = v ~/ 16 == state.day ? v % 16 : 0;
    return [for (var i = 0; i < _finds.length; i++) (mask >> i) & 1 == 1 ? null : _finds[i]];
  }

  /// Где зарыт клад на этой карте (если карта клада ведёт сюда).
  List<int>? get treasureSpot {
    finds;
    return hasFinds(state.mapId) && treasureMapOf(state) == state.mapId ? _treasure : null;
  }

  List<int> _nearestFree(MapData d) {
    final x = (state.x / tileSize).floor(), y = ((state.y - 3) / tileSize).floor();
    if (!assets.solidAt(d, x, y)) return [x, y];
    for (final (dx, dy) in const [(0, 1), (0, -1), (1, 0), (-1, 0)]) {
      if (!assets.solidAt(d, x + dx, y + dy)) return [x + dx, y + dy];
    }
    return [x, y];
  }

  /// Герой наступил на клетку: подобрать блёстку или копать клад.
  void stepOnFind(int tx, int ty) {
    if (mode != Mode.explore) return;
    final list = finds;
    for (var i = 0; i < list.length; i++) {
      final p = list[i];
      if (p == null || p[0] != tx || p[1] != ty) continue;
      final v = state.flagValue('spk_${state.mapId}');
      state.setFlag('spk_${state.mapId}', state.day * 16 + ((v ~/ 16 == state.day ? v % 16 : 0) | (1 << i)));
      state.setFlag('finds', state.flagValue('finds') + 1);
      final got = rollFind(state, i);
      sound.sfx('bonus', volume: 0.55);
      if (got.item case final id?) {
        giveItem(id);
      } else {
        addMoney(got.money);
      }
      showHint('finds');
      if (state.count('map_scrap') >= 3) _assembleMap();
      notifyListeners();
      return;
    }
    if (treasureSpot case final t? when t[0] == tx && t[1] == ty) _digTreasure();
  }

  /// Три обрывка сложились: выбрать место среди тех, куда герои сейчас могут дойти.
  void _assembleMap() {
    final s = state;
    final open = [
      for (final (i, m) in treasurePlaces.indexed)
        if (s.flag('visited_$m') && m != s.mapId && hasFinds(m) && routeTo(s, s.mapId, m) != null) i,
    ];
    final i = open.isEmpty ? treasurePlaces.indexOf(s.mapId) : open[(s.day * 7 + s.flagValue('treasures') * 3) % open.length];
    if (i < 0) return;
    s.addItem('map_scrap', -3);
    s.setFlag('treasure_at', i + 1);
    sound.sfx('secret');
    toast('Три обрывка сложились в карту! Клад — ${mapDefs[treasurePlaces[i]]?.name ?? ''}. Веди стрелку из журнала.', item: 'map_scrap');
    showHint('treasure');
  }

  void _digTreasure() {
    final loot = treasureLoot(state);
    state.flags.remove('treasure_at');
    state.setFlag('treasures', state.flagValue('treasures') + 1);
    if (tracked == 't:treasure') track(null);
    sound.sfx('secret');
    toast('Земля рыхлая… Под крестиком — окованный сундучок!');
    addMoney(loot.money);
    if (loot.gear case final g?) giveItem(g);
    loot.extra.forEach(giveItem);
    notifyListeners();
  }

  /// Всё, к чему можно вести стрелку: цели сюжета, потом взятые задания.
  List<(String, Goal)> get trackable {
    if (!inGame) return const [];
    final s = state;
    return [
      for (final g in storyGoals(s)) ('g:${g.map}/${g.id}', g),
      for (final e in s.quests.entries)
        if (e.value.status == 'active')
          if (questById[e.key] case final q?)
            if (questGoal(s, q) case final g?) ('q:${q.id}', g),
      if (treasureMapOf(s) case final m?) ('t:treasure', Goal.visit(m, 'Клад по карте')),
      if (seeking case (final id, final need)?)
        if (s.count(id) < need)
          if (itemSource(s, id, '${itemById[id]?.name ?? id} ${s.count(id)}/$need') case (final g, _)?) ('i:$id', g),
      if (hunting case (final id, final was)?)
        if ((s.bestiary[id] ?? 0) <= was)
          if (enemySource(s, id, s.bestiary.containsKey(id) ? enemyById[id]?.name ?? id : 'неизвестный зверь') case (final g, _)?) ('m:$id', g),
      if (meeting case final name?)
        if (whereIs(s, name) case (final g, _)?) ('p:$name', g),
    ];
  }

  /// Что ищем для кузницы, котла или кухни: вещь и сколько нужно.
  (String, int)? get seeking {
    for (final e in state.flags.entries) {
      if (e.key.startsWith('seek:')) return (e.key.substring(5), e.value);
    }
    return null;
  }

  /// «Где взять?» — поставить стрелку к недостающей вещи. Возвращает, где она и можно ли дойти пешком.
  (Goal, bool)? seek(String item, int need) {
    final src = itemSource(state, item, itemById[item]?.name ?? item);
    if (src == null) return null;
    state.flags.removeWhere((k, _) => k.startsWith('seek:'));
    state.setFlag('seek:$item', need);
    track('i:$item');
    return src;
  }

  /// Охота из бестиария: монстр и сколько раз он был побеждён, когда начали. Победили ещё раз — охота кончилась.
  (String, int)? get hunting {
    for (final e in state.flags.entries) {
      if (e.key.startsWith('hunt:')) return (e.key.substring(5), e.value);
    }
    return null;
  }

  (Goal, bool)? hunt(String enemy) {
    final src = enemySource(state, enemy, state.bestiary.containsKey(enemy) ? enemyById[enemy]?.name ?? enemy : 'неизвестный зверь');
    if (src == null) return null;
    state.flags.removeWhere((k, _) => k.startsWith('hunt:'));
    state.flags['hunt:$enemy'] = state.bestiary[enemy] ?? 0;
    track('m:$enemy');
    return src;
  }

  /// К кому идём из вкладки «Отношения». Заговорили — встреча состоялась.
  String? get meeting {
    for (final k in state.flags.keys) {
      if (k.startsWith('meet:')) return k.substring(5);
    }
    return null;
  }

  void meet(String name) {
    state.flags.removeWhere((k, _) => k.startsWith('meet:'));
    state.setFlag('meet:$name');
    track('p:$name');
  }

  void stopSeeking() {
    state.flags.removeWhere((k, _) => k.startsWith('seek:'));
    if (tracked?.startsWith('i:') ?? false) track(null);
    notifyListeners();
  }

  /// Что игрок выбрал сам (null — вести по сюжету).
  String? get tracked {
    for (final k in state.flags.keys) {
      if (k.startsWith('track:')) return k.substring(6);
    }
    return null;
  }

  void track(String? key) {
    state.flags.removeWhere((k, _) => k.startsWith('track:'));
    if (key != null) state.setFlag('track:$key');
    _goalAt = DateTime.fromMillisecondsSinceEpoch(0);
    notifyListeners();
  }

  GoalView? _goal;
  DateTime _goalAt = DateTime.fromMillisecondsSinceEpoch(0);
  int _goalMap = -1;

  /// Текущая цель для стрелки, метки на мини-карте и строки сверху. Пересчитывается не чаще двух раз в секунду.
  GoalView? get goalView {
    if (!inGame) return null;
    final now = DateTime.now();
    if (_goalMap == mapVersion && now.difference(_goalAt).inMilliseconds < 500) return _goal;
    _goalAt = now;
    _goalMap = mapVersion;
    return _goal = _findGoal();
  }

  /// Забыть посчитанную цель: следующая [goalView] — точно свежая.
  void staleGoal() => _goalAt = DateTime.fromMillisecondsSinceEpoch(0);

  GoalView? _findGoal() {
    final all = trackable;
    if (all.isEmpty) return null;
    final want = tracked;
    var pick = all.first;
    if (want != null) {
      final m = all.where((x) => x.$1 == want);
      if (m.isEmpty) {
        // выбранная цель выполнена — снова ведём по сюжету
        state.flags.removeWhere((k, _) => k.startsWith('track:'));
      } else {
        pick = m.first;
      }
    }
    final (key, goal) = pick;
    final step = stepTo(state, goal);
    if (step == null) return GoalView(key: key, text: goal.text, at: null, here: false, where: mapDefs[goal.map]?.name ?? '', mapId: goal.map);
    Offset? at;
    if (key == 't:treasure' && step.here) {
      if (treasureSpot case final p?) at = Offset(p[0] * tileSize + tileSize / 2, p[1] * tileSize + tileSize / 2);
    }
    final name = step.point;
    if (name != null) {
      final d = mapData;
      if (d.hasPoint(name)) {
        final p = d.point(name);
        at = Offset(p[0] * tileSize + tileSize / 2, p[1] * tileSize + tileSize / 2);
      } else if (d.rects[name] case final r?) {
        at = Offset((r[0] + r[2] / 2) * tileSize, (r[1] + r[3] / 2) * tileSize);
      }
    }
    return GoalView(key: key, text: goal.text, at: at, here: step.here, where: step.here ? '' : mapDefs[goal.map]?.name ?? '', mapId: goal.map);
  }

  // ------------------------------------------------------------------ лечение вне боя

  /// Сколько здоровья не хватает отряду (доля 0..1).
  double get partyHurt {
    final sh = state.partySheets;
    final max = sh.fold<int>(0, (a, c) => a + c.maxHp);
    return max == 0 ? 0 : 1 - sh.fold<int>(0, (a, c) => a + c.hp) / max;
  }

  /// Быстро подлечить отряд: сначала магией исцеления (за ману), потом зельями попроще.
  void quickHeal() {
    final sh = state.partySheets;
    var healed = 0;
    var mana = 0;
    final used = <String, int>{};
    for (var guard = 0; guard < 60; guard++) {
      final hurt = sh.where((c) => c.hp < c.maxHp * 0.95).toList()
        ..sort((a, b) => (a.hp / a.maxHp).compareTo(b.hp / b.maxHp));
      if (hurt.isEmpty) break;
      final target = hurt.first;
      // лекарь с самым выгодным заклинанием
      CharacterSheet? who;
      Spell? best;
      for (final c in sh) {
        for (final sp in c.knownSpells) {
          if (!sp.onAllies || sp.power <= 0 || sp.cures || sp.applies != null || c.mp < c.costOf(sp)) continue;
          if (best == null || sp.power / c.costOf(sp) > best.power / who!.costOf(best)) {
            best = sp;
            who = c;
          }
        }
      }
      if (best != null && who != null) {
        final cost = who.costOf(best);
        who.mp -= cost;
        mana += cost;
        final power = best.power + who.magicPower;
        for (final t in best.target == SpellTarget.allAllies ? sh : [target]) {
          final before = t.hp;
          t.hp = math.min(t.maxHp, t.hp + power);
          healed += t.hp - before;
        }
        continue;
      }
      // магии нет — самое слабое подходящее зелье, но только тем, кому правда плохо
      if (target.hp > target.maxHp * 0.6) break;
      final items = [
        for (final id in state.items.keys)
          if (itemById[id] case final d? when d.kind == ItemKind.consumable && d.hp > 0) d,
      ]..sort((a, b) => a.price.compareTo(b.price));
      if (items.isEmpty) break;
      final d = items.first;
      final before = target.hp;
      target.hp = math.min(target.maxHp, target.hp + d.hp);
      healed += target.hp - before;
      state.addItem(d.id, -1);
      used[d.name] = (used[d.name] ?? 0) + 1;
    }
    if (healed == 0) {
      toast(sh.every((c) => c.hp >= c.maxHp * 0.95) ? 'Все здоровы.' : 'Лечить нечем: нужна магия исцеления, мана или еда и зелья.');
      return;
    }
    sound.sfx('heal');
    toast('Отряд подлечен: +$healed ❤'
        '${mana > 0 ? ' · мана −$mana' : ''}'
        '${used.isEmpty ? '' : ' · ${used.entries.map((e) => '${e.key} ×${e.value}').join(', ')}'}');
    notifyListeners();
  }

  /// Подсказки по ситуации — не больше одной за раз.
  void _contextTips() {
    final s = state;
    showHint('walk');
    if (hasPlan && mapDef.npcs.length > 11) showHint('plan');
    final list = <(String, bool, String)>[
      ('objective', s.objective.isNotEmpty, 'Цель — сверху. Нажми «Идти» рядом с ней, и герой пойдёт туда сам. Нажми на саму цель — откроется журнал.'),
      ('menu', s.hero.level >= 2, 'Новый уровень! В меню (☰) раздай очки и выбери талант во вкладке «Таланты».'),
      ('daily', s.flag('guild_member'), 'На доске гильдии каждый день новый «Заказ дня» — за него платят больше.'),
      ('travel', travelSpots.length >= 2, 'Карта мира — в меню: можно уехать на повозке в знакомый город. А мини-карта в углу открывает план места, где ты сейчас.'),
      ('ach', achievementsDone >= 1, 'Достижения дают деньги. Список — в меню, вкладка «Достижения».'),
    ];
    for (final t in list) {
      if (t.$2 && !s.flag('tip_${t.$1}')) {
        tip(t.$1, t.$3);
        return;
      }
    }
  }

  // ------------------------------------------------------------------ питомцы

  @override
  void adoptPet(String id) {
    final p = petById[id];
    if (p == null) return;
    state.pets.add(id);
    state.pet = id;
    sound.sfx('bonus');
    toast('${p.name} теперь с тобой! ${p.bonus}');
    worldVersion++;
    notifyListeners();
  }

  final Set<String> _touchedToday = {};

  /// Потрогали дерево или куст: с каждого раз в день, всего не больше [touchFindsPerDay] находок.
  void touchLoot(String kind, int x, int y) {
    final t = touches[kind];
    if (t == null || t.loot.isEmpty) return;
    if (state.flagValue('touch_day') != state.day) {
      state.setFlag('touch_day', state.day);
      state.setFlag('touch_n', 0);
      _touchedToday.clear();
    }
    if (state.flagValue('touch_n') >= touchFindsPerDay || !_touchedToday.add('${state.mapId}:$x,$y')) return;
    var roll = (state.day * 7919 + x * 10473 + y * 12983 + state.mapId.length * 331) % 100;
    for (final e in t.loot.entries) {
      roll -= e.value;
      if (roll >= 0) continue;
      state.setFlag('touch_n', state.flagValue('touch_n') + 1);
      state.addItem(e.key);
      sound.sfx('bonus', volume: 0.5);
      toast('Нашлось: ${itemById[e.key]?.name}', item: e.key);
      notifyListeners();
      return;
    }
  }

  /// Погладили зверя в городе или деревне.
  void pettedAnimal() {
    state.setFlag('petted', state.flagValue('petted') + 1);
    if (state.flagValue('petted') == 1) toast('Кажется, вы подружились.');
    notifyListeners();
  }

  int get _dogBonus => state.pet == 'dog' ? (petLevel(state.flags, 'dog') >= 4 ? 2 : 1) : 0;

  // ------------------------------------------------------------------ настрой Рудеуса (глава 9, «Болото»)

  int get rudeusMood => state.flags.containsKey('rudeus_mood') ? state.flagValue('rudeus_mood') : 50;

  /// Изменить настрой и показать, куда он сдвинулся.
  void changeMood(int delta) {
    final before = rudeusMood;
    final after = (before + delta).clamp(0, 100);
    state.setFlag('rudeus_mood', after);
    if (after == before) return;
    toast('Настрой Рудеуса: $before → $after${after >= 70 ? ' (в ударе!)' : after < 30 ? ' («Болото»)' : ''}');
  }

  void choosePet(String? id) {
    state.pet = id;
    worldVersion++;
    notifyListeners();
  }

  // ------------------------------------------------------------------ заказ дня

  String get boardRegion => regionOf(state.mapId);
  DailyTask dailyTask(String region) => dailyFor(region, state.day);
  bool dailyTaken(String region) => state.flagValue('daily_${region}_taken') == state.day + 1;
  bool dailyDone(String region) => state.flagValue('daily_${region}_done') == state.day + 1;
  int dailyProgress(String region) {
    final t = dailyTask(region);
    return t.kill ? state.flagValue('daily_${region}_prog') : state.count(t.target);
  }

  void acceptDaily(String region) {
    if (dailyTaken(region) || dailyDone(region)) return;
    state.setFlag('daily_${region}_taken', state.day + 1);
    state.setFlag('daily_${region}_prog', 0);
    sound.sfx('accept', volume: 0.7);
    notifyListeners();
  }

  void completeDaily(String region) {
    final t = dailyTask(region);
    if (!dailyTaken(region) || dailyDone(region) || dailyProgress(region) < t.count) return;
    if (!t.kill) state.addItem(t.target, -t.count);
    state.setFlag('daily_${region}_done', state.day + 1);
    state.setFlag('daily_done', state.flagValue('daily_done') + 1);
    state.money += t.money;
    state.guildPoints += t.points;
    sound.sfx('powerup');
    toast('Заказ дня «${t.title}» выполнен: ${formatMoney(t.money)}, ${t.points} очков гильдии');
    notifyListeners();
  }

  // ------------------------------------------------------------------ состязания

  /// 'archery' или 'race' — что сейчас на экране состязания.
  String contestKind = 'archery';

  @override
  void openContest(String kind) {
    contestKind = kind;
    _pendingMode = Mode.contest;
  }

  /// Итог состязания: для лука [score] — очки (0..50), для скачек — место (1..4).
  void finishContest(int score) {
    final s = state;
    var prize = 0;
    if (contestKind == 'archery') {
      prize = score >= 45 ? 300 : score >= 35 ? 120 : score >= 25 ? 50 : 0;
      if (score > s.flagValue('best_archery')) s.setFlag('best_archery', score);
      toast('Лук: $score очков из 50${prize > 0 ? ' — приз ${formatMoney(prize)}' : ''}');
    } else if (contestKind == 'snowball' || contestKind == 'sled') {
      prize = score >= 9 ? 200 : score >= 6 ? 80 : score >= 3 ? 20 : 0;
      final key = 'best_$contestKind';
      if (score > s.flagValue(key)) s.setFlag(key, score);
      toast('${contestKind == 'snowball' ? 'Снежки: попаданий' : 'Санки: чистых прыжков'} $score из 10'
          '${prize > 0 ? ' — приз ${formatMoney(prize)}' : ''}');
    } else {
      prize = switch (score) { 1 => 300, 2 => 120, 3 => 40, _ => 0 };
      final best = s.flagValue('best_race');
      if (best == 0 || score < best) s.setFlag('best_race', score);
      toast(score == 1 ? 'Скачки: первое место! Приз ${formatMoney(prize)}' : 'Скачки: $score-е место${prize > 0 ? ', приз ${formatMoney(prize)}' : ''}');
    }
    if (prize > 0) {
      s.money += prize;
      sound.sfx('victory', volume: 0.8);
    }
    mode = Mode.explore;
    notifyListeners();
  }

  void closeContest() {
    mode = Mode.explore;
    notifyListeners();
  }

  // ------------------------------------------------------------------ учёба в Раноа

  String lessonKind = 'mana';
  String lessonSubject = 'fire';
  bool lessonExam = false;

  /// Предметы, которые можно выбрать при зачислении.
  static const subjects = ['fire', 'water', 'wind', 'earth', 'heal', 'lang'];

  static String subjectTitle(String s) => switch (s) {
        'fire' => 'Магия огня',
        'water' => 'Магия воды',
        'wind' => 'Магия ветра',
        'earth' => 'Магия земли',
        'heal' => 'Исцеление',
        'lang' => 'Язык Бога Битвы',
        'carve' => 'Лепка фигурки',
        'research' => 'Исследование круга',
        'barrier' => 'Барьер Клиффа',
        'norn_study' => 'Занятие с Норн',
        'ch1_1' => 'Урок Рокси: водяной шар',
        'ch1_4' => 'Урок Рокси: каменная пуля',
        'ch1_5' => 'Урок мамы: исцеление',
        'ch1_6' => 'Урок Рокси: буквы демонов',
        _ => s,
      };

  List<String> get mySubjects => [for (final s in subjects) if (state.flag('subj_$s')) s];
  bool get lessonDoneToday => state.flagValue('lesson_day') == state.day + 1;

  /// Мини-игра предмета: огонь — стрелка, ветер — сферы, исцеление — ритм, языки — руны, остальное — мана.
  static String lessonKindFor(String subject) => switch (subject) {
        'fire' => 'needle',
        'wind' => 'catch',
        'heal' => 'rhythm',
        'lang' || 'research' => 'runes',
        _ => 'mana',
      };

  @override
  void openLesson(String kind, String subject, {bool exam = false}) {
    if (kind == 'auto') kind = lessonKindFor(subject);
    lessonKind = kind;
    lessonSubject = subject;
    lessonExam = exam;
    _pendingMode = Mode.lesson;
  }

  void closeLesson() {
    // уроки детства не повторяются: ушёл — значит, как получилось
    if (lessonSubject.startsWith('ch1_')) {
      finishLesson(0);
      return;
    }
    mode = Mode.explore;
    notifyListeners();
  }

  /// Можно ли сдавать экзамен по стихии: ранг по опыту выше подтверждённого.
  bool canExam(MagicElement e) {
    final h = state.hero;
    if (!h.knows(e) || !state.flag('enrolled')) return false;
    if (state.flagValue('exam_fail_day') == state.day + 1) return false;
    return rawRankForXp(h.magicXp[e]!) > (h.certs[e.name] ?? 0);
  }

  /// Итог мини-игры: [score] — 0..10.
  void finishLesson(int score) {
    final s = state;
    mode = Mode.explore;
    final subj = lessonSubject;
    if (lessonExam) {
      if (score >= 7) {
        s.setFlag('exam_el', MagicElement.values.indexWhere((e) => e.name == subj) + 1);
        toast('Теория сдана: $score из 10. Теперь — практика!');
        notifyListeners();
        playScene('exam_practical');
        return;
      }
      s.setFlag('exam_fail_day', s.day + 1);
      toast('Экзамен не сдан: $score из 10 (нужно 7). Приходи завтра.');
      sound.sfx('cancel');
      notifyListeners();
      return;
    }
    if (subj.startsWith('ch1_')) {
      final k = int.parse(subj.substring(4));
      final e = const {1: MagicElement.water, 4: MagicElement.earth, 5: MagicElement.heal}[k];
      if (e != null) {
        addMagicXp('hero', e, score * 5);
      } else {
        learnLanguage('demon', score);
      }
      sound.sfx(score >= 5 ? 'bonus' : 'cancel', volume: 0.7);
      notifyListeners();
      playScene(score >= 5 ? 'ch1_after_$k' : 'ch1_after_${k}_bad');
      return;
    }
    switch (subj) {
      case 'norn_study':
        if (score >= 5) {
          notifyListeners();
          playScene('norn_study_done');
          return;
        }
        toast('Норн сбилась: $score из 10. «Давай ещё раз…»');
      case 'barrier':
        if (score >= 6) {
          notifyListeners();
          playScene('cliff_barrier_done');
          return;
        }
        toast('Барьер дрогнул: $score из 10 (нужно 6). Клифф: «Ещё раз. Гении не сдаются.»');
      case 'fitz_heal':
        if (score >= 6) {
          s.setFlag('fitz_rhythm_ok');
          affinity('fitz', 3);
          toast('Ритм пойман: $score из 10. Поговори с Фитцем перед сном.');
        } else {
          toast('Сбились: $score из 10 (нужно 6). Фитц: «Ничего, попробуем ещё».');
        }
      case 'carve':
        s.setFlag('carve_day', s.day + 1);
        final fig = score >= 8 ? 'figure_fine' : score >= 5 ? 'figure' : 'figure_rough';
        s.addItem(fig);
        s.setFlag('figures_made', s.flagValue('figures_made') + 1);
        toast('Готово: ${itemById[fig]!.name} ($score из 10)');
        if (score >= 8) affinity('zanoba', 3);
      case 'research':
        s.setFlag('research_day', s.day + 1);
        const loot = ['crystal_shard', 'ghost_dust', 'mana_water', 'frost_crystal'];
        final got = loot[(s.day + score) % (score >= 8 ? 4 : 3)];
        s.addItem(got);
        addMagicXp('hero', MagicElement.wind, score * 6);
        affinity('nanahoshi', score >= 6 ? 2 : 1);
        toast('Исследование: $score из 10. Найдено: ${itemById[got]?.name ?? got}');
      default:
        s.setFlag('lesson_day', s.day + 1);
        s.setFlag('lessons', s.flagValue('lessons') + 1);
        if (subj == 'lang') {
          learnLanguage('fight', score * 2 + 2);
        } else {
          final e = MagicElement.values.firstWhere((e) => e.name == subj);
          addMagicXp('hero', e, score * 14 + 10);
          if (state.party.contains('rudeus')) addMagicXp('rudeus', e, score * 6);
        }
        if (score >= 7) changeMood(2);
        toast('${subjectTitle(subj)}: $score из 10${score >= 9 ? ' — учитель в восторге!' : ''}');
    }
    sound.sfx(score >= 5 ? 'bonus' : 'cancel', volume: 0.7);
    notifyListeners();
  }

  /// Практика сдана — ранг подтверждён.
  @override
  void certifyExam() {
    final i = state.flagValue('exam_el') - 1;
    if (i < 0) return;
    final e = MagicElement.values[i];
    final h = state.hero;
    final r = rawRankForXp(h.magicXp[e] ?? 0);
    h.certs[e.name] = r;
    state.flags.remove('exam_el');
    state.setFlag('exams_passed', state.flagValue('exams_passed') + 1);
    final prize = 150 * (r + 1);
    state.money += prize;
    toast('Диплом: ${e.title} — ранг «${rankName(r)}»! Премия ${formatMoney(prize)}');
    sound.sfx('victory', volume: 0.8);
  }

  // ------------------------------------------------------------------ охота за наградами

  /// Объявления, доступные в этой главе.
  List<Bounty> get openBounties => [for (final b in bounties) if (state.chapter >= b.minChapter) b];

  /// 0 — не взято, 1 — в розыске, 2 — побеждён (награда ждёт), 3 — выплачено.
  int bountyState(Bounty b) {
    final v = state.flagValue('bty_${b.id}');
    if (v >= 2) return 3;
    if (v == 1 && state.defeated.containsKey(b.spawnId)) return 2;
    return v;
  }

  void takeBounty(Bounty b) {
    if (bountyState(b) != 0) return;
    state.setFlag('bty_${b.id}');
    sound.sfx('accept', volume: 0.7);
    toast('Розыск: «${b.title}» — ${b.where}.');
    worldVersion++;
    notifyListeners();
  }

  void claimBounty(Bounty b) {
    if (bountyState(b) != 2) return;
    state.setFlag('bty_${b.id}', 2);
    state.money += b.money;
    if (b.item != null) state.addItem(b.item!);
    state.setFlag('bounties_done', state.flagValue('bounties_done') + 1);
    sound.sfx('powerup');
    toast('Награда за «${b.title}»: ${formatMoney(b.money)}${b.item != null ? ' и ${itemById[b.item!]?.name}' : ''}');
    notifyListeners();
  }

  // ------------------------------------------------------------------ коллекции

  void claimSet(String id) {
    final c = cardSetById[id];
    if (c == null || state.flag('set_$id') || !setComplete(state, c)) return;
    state.setFlag('set_$id');
    state.money += c.money;
    if (c.item != null) state.addItem(c.item!);
    sound.sfx('secret');
    toast('Набор «${c.title}» собран! +${formatMoney(c.money)}${c.item != null ? ', ${itemById[c.item!]?.name}' : ''}');
    notifyListeners();
  }

  void claimTreasures() {
    if (state.flag('set_treasures') || treasuresFound(state) < treasureIds.length) return;
    state.setFlag('set_treasures');
    state.money += treasureReward;
    sound.sfx('secret');
    toast('Все сокровища собраны! +${formatMoney(treasureReward)}');
    notifyListeners();
  }

  // ------------------------------------------------------------------ поездки

  /// Города, куда можно уехать с карты мира: на текущем континенте и уже посещённые.
  List<({String id, String name, String map, String point})> get travelSpots {
    final all = state.chapter >= 11
        ? const [
            (id: 'rapan', name: 'Лапан (Бегарит)', map: 'rapan', point: 'entry'),
            (id: 'sharia', name: 'Шария (Раноа)', map: 'sharia', point: 'entry'),
            (id: 'rosenberg', name: 'Розенберг', map: 'rosenberg', point: 'entry'),
            (id: 'ars', name: 'Арс (Асура)', map: 'ars', point: 'entry'),
            (id: 'rikarisu', name: 'Рикарис (Демонический континент)', map: 'rikarisu', point: 'circle15_front'),
            (id: 'necross', name: 'Некросс', map: 'necross', point: 'entry'),
            (id: 'stone_forest', name: 'Каменный лес', map: 'stone_forest', point: 'entry'),
            (id: 'irel', name: 'Ирель (Бихейрил)', map: 'irel', point: 'entry'),
            (id: 'superd_forest', name: 'Лес супердов', map: 'superd_forest', point: 'entry'),
          ]
        : state.chapter >= 10
        ? const [
            (id: 'sharia', name: 'Шария (Раноа)', map: 'sharia', point: 'entry'),
            (id: 'rosenberg', name: 'Розенберг', map: 'rosenberg', point: 'entry'),
            (id: 'fittoa_ruins', name: 'Лагерь Фиттоа', map: 'fittoa_ruins', point: 'entry'),
          ]
        : state.chapter >= 9
        ? const [
            (id: 'fittoa_ruins', name: 'Лагерь Фиттоа', map: 'fittoa_ruins', point: 'entry'),
            (id: 'rosenberg', name: 'Розенберг', map: 'rosenberg', point: 'entry'),
          ]
        : state.chapter >= 8
        ? const [
            (id: 'millishion', name: 'Миллишион', map: 'millishion', point: 'entry'),
            (id: 'red_jaw', name: 'Красная Челюсть', map: 'red_jaw', point: 'entry'),
            (id: 'fittoa_ruins', name: 'Лагерь Фиттоа', map: 'fittoa_ruins', point: 'entry'),
          ]
        : state.chapter >= 7
        ? const [
            (id: 'zant', name: 'Порт Зант', map: 'zant', point: 'entry'),
            (id: 'doldia', name: 'Деревня Дольдиа', map: 'doldia', point: 'entry'),
            (id: 'millishion', name: 'Миллишион', map: 'millishion', point: 'entry'),
          ]
        : state.chapter >= 5
        ? const [
            (id: 'rikarisu', name: 'Рикарис', map: 'rikarisu', point: 'entry'),
            (id: 'wind_port', name: 'Ветряной порт', map: 'wind_port', point: 'entry'),
          ]
        : const [
            (id: 'buena', name: 'Буэна', map: 'buena', point: 'greyrat_front'),
            (id: 'roa', name: 'Роа', map: 'roa', point: 'entry'),
          ];
    if (state.flag('epilogue_done')) {
      // после эпилога открыт весь мир: все города, где ты бывал
      final seen = <String>{};
      return [
        for (final t in _allSpots)
          if (state.flag('visited_${t.map}') && seen.add(t.map)) t,
      ];
    }
    return [
      for (final t in all)
        if (state.flag('visited_${t.map}') &&
            (t.map != 'ars' || state.flag('ch14_done')) &&
            (state.chapter < 11 || !_demonSpots.contains(t.map) || state.flag('kishirika15_done')))
          t,
    ];
  }

  static const _demonSpots = {'rikarisu', 'necross', 'stone_forest'};

  /// Все города мира — для свободной игры после эпилога.
  static const _allSpots = [
    (id: 'buena', name: 'Буэна', map: 'buena', point: 'greyrat_front'),
    (id: 'roa', name: 'Роа', map: 'roa', point: 'entry'),
    (id: 'rikarisu', name: 'Рикарис (Демонический континент)', map: 'rikarisu', point: 'circle15_front'),
    (id: 'wind_port', name: 'Ветряной порт', map: 'wind_port', point: 'entry'),
    (id: 'necross', name: 'Некросс', map: 'necross', point: 'entry'),
    (id: 'stone_forest', name: 'Каменный лес', map: 'stone_forest', point: 'entry'),
    (id: 'zant', name: 'Порт Зант', map: 'zant', point: 'entry'),
    (id: 'doldia', name: 'Деревня Дольдиа', map: 'doldia', point: 'entry'),
    (id: 'millishion', name: 'Миллишион', map: 'millishion', point: 'entry'),
    (id: 'red_jaw', name: 'Красная Челюсть', map: 'red_jaw', point: 'entry'),
    (id: 'fittoa_ruins', name: 'Лагерь Фиттоа', map: 'fittoa_ruins', point: 'entry'),
    (id: 'rosenberg', name: 'Розенберг', map: 'rosenberg', point: 'entry'),
    (id: 'sharia', name: 'Шария (Раноа)', map: 'sharia', point: 'entry'),
    (id: 'rapan', name: 'Лапан (Бегарит)', map: 'rapan', point: 'entry'),
    (id: 'ars', name: 'Арс (Асура)', map: 'ars', point: 'entry'),
    (id: 'irel', name: 'Ирель (Бихейрил)', map: 'irel', point: 'entry'),
    (id: 'superd_forest', name: 'Лес супердов', map: 'superd_forest', point: 'entry'),
  ];

  static const int travelCost = 30;

  static String _townOf(String mapId) => switch (mapId) {
        'greyrat_house' || 'buena_store' || 'buena_elder' => 'buena',
        'guild' || 'roa_inn' => 'roa',
        'rik_guild' || 'rik_inn' => 'rikarisu',
        'port_inn' || 'customs' || 'warehouse' => 'wind_port',
        'zant_inn' => 'zant',
        'millis_tavern' => 'millishion',
        _ => mapId,
      };

  String? travelBlocker(String map) {
    if (_townOf(state.mapId) == map) return 'ты уже здесь';
    if (state.money < travelCost) return 'нужно ${formatMoney(travelCost)}';
    if (const {'ship', 'manor', 'mine', 'ruins', 'doldia_jail', 'slaver_den'}.contains(state.mapId)) return 'отсюда не уехать';
    // в сезон дождей дороги размыты
    if (state.chapter == 7 && !state.flag('doldia_done') && (map == 'millishion' || state.mapId.startsWith('doldia'))) {
      return 'дороги размыло дождём';
    }
    return null;
  }

  void travel(String map, String point) {
    if (travelBlocker(map) != null) return;
    state.money -= travelCost;
    state.clock = (state.clock + 120) % 1440;
    mode = Mode.explore;
    sound.sfx('move', volume: 0.6);
    teleport(map, point);
    toast('Повозка довезла вас за пару часов.');
    autosave();
    checkBeats();
    // в дороге иногда что-то случается
    if (_scene == null) {
      final ev = roadEventFor(state);
      state.setFlag('trips', state.flagValue('trips') + 1);
      if (ev != null) {
        state.setFlag('road_events', state.flagValue('road_events') + 1);
        playScene(ev);
      }
    }
  }

  @override
  void setMusic(String? track) {
    musicOverride = track;
    notifyListeners();
  }

  @override
  void sfx(String name) => sound.sfx(name);

  /// Сменить причёску героя.
  void setLook(int look) {
    state.setFlag('hero_look', look);
    heroLook = look;
    worldVersion++;
    notifyListeners();
  }

  void newGame(String name, {bool skipPrologue = false, int look = 0}) {
    final s = GameState(heroName: name.trim().isEmpty ? 'Рейн' : name.trim());
    s.setFlag('hero_look', look);
    heroLook = look;
    s.characters['hero'] = makeHero(s.heroName);
    s.characters['rudeus'] = makeRudeus();
    s.languages['human'] = 0;
    _cardChapter = 0;
    chapterCard = null;
    _state = s;
    itemPlus = s.upgrades;
    itemEnchant = s.enchants;
    runeFlags = s.flags;
    _placeAt('greyrat_house', 'hero_wake');
    _resetSession();
    mode = Mode.explore;
    if (skipPrologue) {
      s.languages['human'] = 70;
      s.day = 1080;
      s.chapter = 1;
      s.hero.stats[Stat.intel] = 4;
      s.hero.stats[Stat.ctrl] = 4;
      playScene('roxy_arrives');
    } else {
      playScene('prologue');
    }
    notifyListeners();
  }

  // ------------------------------------------------------------------ Новая игра+

  /// Номер круга «Новой игры+» (0 — обычная игра).
  int get ngPlus => inGame ? state.flagValue('ng_plus') : 0;

  /// Начать новый круг можно после эпилога.
  bool get canNewGamePlus => inGame && state.flag('epilogue_done');

  /// Уровень, которого игра ждёт от героя сейчас (в «Новой игре+» — выше обычного).
  int get targetLevel =>
      expectedLevel(state.chapter) + (ngPlus > 0 ? state.flagValue('ng_level') - 1 : 0);

  /// Насколько враги сильнее обычного в этом круге.
  EnemyScale get enemyScale {
    if (state.flag('abyss_run')) {
      // Бездна: сила врагов зависит только от этажа
      final f = abyssFloor(state);
      return EnemyScale.toLevel(from: abyssGroup(f).$2, to: abyssLevel(f));
    }
    if (state.flag('scale_to')) {
      // испытания: соперник подстраивается под заданный уровень
      return EnemyScale.toLevel(from: math.max(1, state.flagValue('scale_from')), to: state.flagValue('scale_to'));
    }
    return EnemyScale.newGamePlus(
        lap: ngPlus, startLevel: state.flagValue('ng_level'), expected: expectedLevel(state.chapter));
  }

  /// «Новая игра+»: история с начала, но герой сохраняет уровень, умения, вещи и деньги, а враги сильнее.
  void newGamePlus() {
    if (!canNewGamePlus) return;
    final old = state;
    final oh = old.hero;
    bool keeps(String id) {
      final d = itemById[id];
      return d != null && d.kind != ItemKind.key;
    }

    // снаряжение спутников возвращается в сумку
    final bag = <String, int>{};
    void put(String? id, [int n = 1]) {
      if (id != null && n > 0 && keeps(id)) bag[id] = (bag[id] ?? 0) + n;
    }

    old.items.forEach(put);
    old.storage.forEach(put);
    for (final c in old.characters.values) {
      if (c.id == 'hero') continue;
      put(c.weapon);
      put(c.armor);
      put(c.accessory);
    }
    final lap = old.flagValue('ng_plus') + 1;
    const keepFlags = ['hero_look', 'ach_', 'medal_', 'hint_', 'tip_', 'treasure_'];
    final flags = <String, int>{
      for (final e in old.flags.entries)
        if (keepFlags.any(e.key.startsWith) ||
            e.key == 'set_treasures' ||
            (e.key.startsWith('rune_') && itemById.containsKey(e.key.substring(5))))
          e.key: e.value,
    };
    final money = old.money;
    final upgrades = Map.of(old.upgrades);
    final enchants = Map.of(old.enchants);

    newGame(old.heroName);
    final s = state;
    final h = s.hero;
    h
      ..level = oh.level
      ..xp = oh.xp
      ..statPoints = oh.statPoints
      ..perkPoints = oh.perkPoints
      ..manaBonus = oh.manaBonus
      ..silentTalent = oh.silentTalent
      ..allSilent = oh.allSilent
      ..weapon = oh.weapon != null && keeps(oh.weapon!) ? oh.weapon : null
      ..armor = oh.armor != null && keeps(oh.armor!) ? oh.armor : null
      ..accessory = oh.accessory != null && keeps(oh.accessory!) ? oh.accessory : null;
    h.stats
      ..clear()
      ..addAll(oh.stats);
    h.perks
      ..clear()
      ..addAll(oh.perks);
    h.magicXp.addAll(oh.magicXp);
    h.swordXp.addAll(oh.swordXp);
    h.certs.addAll(oh.certs);
    h.spellUses.addAll(oh.spellUses);
    h.silent.addAll(oh.silent);
    h.restore();
    bag.forEach((k, v) => s.addItem(k, v));
    s.money = money;
    s.upgrades.addAll(upgrades);
    s.enchants.addAll(enchants);
    s.flags.addAll(flags);
    s.setFlag('ng_plus', lap);
    s.setFlag('ng_level', oh.level);
    if (oh.heroClass != null) s.setFlag('class_prompted');
    if (oh.classTier2) s.setFlag('class2_prompted');
    if (oh.classTier3) s.setFlag('class3_prompted');
    // брат не отстаёт
    _catchUp('rudeus', h.level - 1);
    s.characters['rudeus']?.restore();
    toast('Новая игра+, круг $lap: враги сильнее, а ты уже не новичок.');
    autosave();
    notifyListeners();
  }

  Future<String?> loadSlot(String slot) async {
    final text = await saves.read(slot);
    if (text == null) return 'Сейв не найден или повреждён';
    try {
      _state = decodeSave(text);
      itemPlus = state.upgrades;
      itemEnchant = state.enchants;
      runeFlags = state.flags;
      heroLook = state.flagValue('hero_look').clamp(0, heroLooks.length - 1);
    } on SaveException catch (e) {
      return e.message;
    } catch (e) {
      return 'Не удалось загрузить: $e';
    }
    _cardChapter = state.chapter;
    chapterCard = null;
    if (!mapDefs.containsKey(state.mapId) || !assets.maps.containsKey(state.mapId)) {
      _placeAt(state.homeMap, state.homePoint);
    }
    // с главы 7 язык демонов уже выучен (долгая дорога с Руйердом)
    if (state.chapter >= 7 && state.lang('demon') < fluent) state.languages['demon'] = fluent;
    // сейвы из сборки 14: глава 15 пройдена — подсказать, где начнётся финал
    if (state.chapter == 15 && state.flag('ch15_done') && !state.flag('ch16_started') && state.objective.contains('следующем обновлении')) {
      state.objective = 'Финал «Бихейрил» начнётся наутро — переночуй дома в Шарии.';
    }
    // сейвы из сборки 13: глава 14 пройдена — подсказать, где начнётся глава 15
    if (state.chapter == 14 && state.flag('ch14_done') && !state.flag('ch15_started') && state.objective.contains('Свободная игра')) {
      state.objective = 'Глава 15 «Демонический континент» начнётся наутро — переночуй дома в Шарии.';
      if (state.day <= state.flagValue('ch14_done_day') + 1) state.setFlag('ch14_done_day', state.day - 2);
    }
    // сейвы из сборки 12: глава 13 пройдена — подсказать, где начнётся глава 14
    if (state.chapter == 13 && state.flag('ch13_done') && !state.flag('ch14_started') && state.objective.contains('следующем обновлении')) {
      state.objective = 'Глава 14 «Асура» начнётся наутро — переночуй дома в Шарии.';
    }
    _unstick();
    // старые сейвы: после катастрофы героям 10 лет (как в каноне)
    if (state.chapter >= 5 && state.day < 10 * daysPerYear + 3) state.day = 10 * daysPerYear + 3;
    // сокровища, найденные до появления коллекций
    for (final t in treasureIds) {
      if (state.has(t)) state.setFlag('treasure_$t');
    }
    _resetSession();
    mode = Mode.explore;
    mapVersion++;
    worldVersion++;
    notifyListeners();
    return null;
  }

  /// Карты меняются между версиями: если сейв стоит внутри стены — переставить на ближайшую свободную клетку.
  void _unstick() {
    final m = mapData;
    final tx = (state.x / tileSize).floor(), ty = ((state.y - 3) / tileSize).floor();
    if (!assets.solidAt(m, tx, ty)) return;
    for (var r = 1; r < 12; r++) {
      for (var dy = -r; dy <= r; dy++) {
        for (var dx = -r; dx <= r; dx++) {
          if (dx.abs() != r && dy.abs() != r) continue;
          final x = tx + dx, y = ty + dy;
          if (x < 0 || y < 0 || x >= m.w || y >= m.h || assets.solidAt(m, x, y)) continue;
          state.x = x * tileSize + tileSize / 2;
          state.y = y * tileSize + tileSize - 3.0;
          return;
        }
      }
    }
    if (state.mapId != state.homeMap) _placeAt(state.homeMap, state.homePoint);
  }

  void _resetSession() {
    said.clear();
    _scene = null;
    _node = null;
    _queue.clear();
    battle = null;
    _battleCall = null;
    _battleSpawn = null;
    shopId = null;
    joystick = Offset.zero;
    tapWorld = null;
    walkWish = null;
    mapHere = false;
    autoGoal.value = false;
  }

  void toTitle() {
    autosave();
    sound.ambient(null);
    _state = null;
    _resetSession();
    mode = Mode.title;
    notifyListeners();
  }

  // ------------------------------------------------------------------ сейвы

  String get placeName => inGame ? (mapDefs[state.mapId]?.name ?? state.mapId) : '';

  Future<void> saveTo(String slot) async {
    if (!inGame) return;
    await saves.write(slot, encodeSave(state, place: placeName, build: buildNumber, scene: backdropOf(state.mapId, mapDef), season: sceneSeason));
  }

  void autosave() {
    if (!inGame || mode == Mode.battle) return;
    if (_scene != null) return;
    unawaited(saveTo('auto'));
  }

  Future<String> exportCurrent() async => exportSave(encodeSave(state, place: placeName, build: buildNumber, scene: backdropOf(state.mapId, mapDef), season: sceneSeason));

  Future<String?> importToSlot(String text, String slot) async {
    try {
      final json = importSave(text);
      await saves.write(slot, json);
      return null;
    } on SaveException catch (e) {
      return e.message;
    } catch (_) {
      return 'Это не похоже на сейв';
    }
  }

  int _stray = 0;

  void tickSecond() {
    if (inGame && mode != Mode.title) {
      state.playSeconds++;
      // страховка: сцена «зависла», а игрок уже ходит по карте — закрыть её, иначе новые сцены не начнутся
      _stray = mode == Mode.explore && _scene != null ? _stray + 1 : 0;
      if (_stray >= 3) {
        _stray = 0;
        _scene = null;
        _node = null;
        _pendingMode = null;
        final waiting = [..._queue];
        _queue.clear();
        if (waiting.isNotEmpty) {
          playScene(waiting.first);
        } else {
          checkBeats();
        }
      }
      // одна секунда игры = одна минута в мире (сутки — 24 минуты); в бою и диалогах время стоит
      if (mode == Mode.explore) {
        state.clock = (state.clock + 1) % 1440;
        // раз в 10 игровых минут — обновить часы в интерфейсе и музыку (ночью — своя)
        if (state.clock % 10 == 0) notifyListeners();
      }
    }
  }

  /// Час суток с дробью (0..24) — для освещения мира.
  double get timeOfDay => inGame ? state.clock / 60.0 : 12;
  bool get isNight => timeOfDay >= 21 || timeOfDay < 5;

  // ------------------------------------------------------------------ позиция и карта

  void _placeAt(String mapId, String point) {
    cineWalks.clear();
    final data = assets.maps[mapId] ?? assets.maps['greyrat_house']!;
    final p = data.hasPoint(point) ? data.point(point) : [data.w ~/ 2, data.h ~/ 2];
    state.mapId = data.id;
    state.setFlag('visited_${data.id}');
    state.x = p[0] * tileSize + tileSize / 2;
    state.y = p[1] * tileSize + tileSize - 3;
    state.facing = 'down';
    // точка могла оказаться в кровати или в стене (комнаты перерисованы) — встать рядом
    _unstick();
  }

  @override
  void teleport(String mapId, String point) {
    _placeAt(mapId, point);
    mapVersion++;
    worldVersion++;
    if (mapId == 'tower_f1') showHint('runes');
    notifyListeners();
  }

  /// Результат шага на клетку перехода. true — игрок может стоять здесь.
  bool onWarp(WarpDef w) {
    if (_scene != null) return false;
    final ok = w.when == null || w.when!(state);
    if (ok) {
      if (w.toMap.isEmpty) return true;
      if (w.toMap == '@pad' || w.toMap == '@deep' || w.toMap == '@hydra') return _labWarp(w);
      sound.sfx('door', volume: 0.5);
      teleport(w.toMap, w.toPoint);
      autosave();
      checkBeats();
      if (_scene == null) _queueBanter();
      return true;
    }
    if (w.blockedScene != null) {
      playScene(w.blockedScene!);
    } else if (w.blocked.isNotEmpty) {
      toast(w.blocked);
    }
    return false;
  }

  // ------------------------------------------------------------------ разговоры в пути

  /// Строчки фоновой болтовни отряда (показываются сверху, не останавливая игру).
  final List<Line> banter = [];

  void _queueBanter() {
    if (banter.isNotEmpty) return;
    for (final b in banters) {
      if (state.flag('banter_${b.id}') || state.chapter < b.minChapter || !b.maps.contains(state.mapId)) continue;
      if (!b.who.every(state.party.contains)) continue;
      if (b.cond != null && !b.cond!(state)) continue;
      state.setFlag('banter_${b.id}');
      banter.addAll(b.lines);
      notifyListeners();
      return;
    }
  }

  /// Следующая строчка болтовни (по таймеру или по нажатию).
  void nextBanter() {
    if (banter.isEmpty) return;
    banter.removeAt(0);
    notifyListeners();
  }

  /// Кто говорит строчку болтовни и как его зовут на экране.
  ({String name, String? sprite, String text}) banterView(Line l) {
    final who = l.who == '{name}' ? state.heroName : (l.who ?? '');
    return (name: who, sprite: l.sprite ?? (l.who == '{name}' ? 'hero' : speakerSprites[l.who]), text: l.text.replaceAll('{name}', state.heroName));
  }

  // ------------------------------------------------------------------ семейный дом: огород, ужины, спарринг, шашки

  void _familyMood(int d) {
    final v = (state.flagValue('family_mood') + d).clamp(0, 100);
    state.setFlag('family_mood', v);
  }

  @override
  void familyAction(String action, [String arg = '', int n = 0]) {
    final s = state;
    switch (action) {
      case 'chores':
        s.setFlag('chores_day', s.day + 1);
        _familyMood(5);
        affinity('aisha', 2);
        toast('Дела по дому сделаны. Уют дома: ${s.flagValue('family_mood')}');
      case 'mood_report':
        final m = s.flagValue('family_mood');
        toast('Уют дома: $m из 100. ${m >= 50 ? 'Все спят спокойно — утром +20% опыта.' : 'Ужины, дела по дому и игры с семьёй его поднимают.'}');
      case 'plot_look':
        final i = int.parse(arg);
        final seed = s.flagValue('plot${i}_seed');
        if (seed == 0) {
          toast('Грядка пустая. Можно посадить семена.');
        } else {
          final (name, days, _, _) = seeds.values.elementAt(seed - 1);
          final left = days - (s.day - s.flagValue('plot${i}_day'));
          toast(left <= 0 ? '$name созрела!' : '$name: созреет через $left дн.');
        }
      case 'plant':
        final i = int.parse(arg);
        final key = seeds.keys.elementAt(n - 1);
        if (!s.has(key)) return;
        s.addItem(key, -1);
        s.setFlag('plot${i}_seed', n);
        s.setFlag('plot${i}_day', s.day);
        sound.sfx('step_grass', volume: 0.7);
        toast('Посажено: ${seeds[key]!.$1}');
        worldVersion++;
      case 'harvest':
        final i = int.parse(arg);
        final seed = s.flagValue('plot${i}_seed');
        if (seed == 0) return;
        final (_, _, crop, count) = seeds.values.elementAt(seed - 1);
        s.addItem(crop, count);
        s.setFlag('plot${i}_seed', 0);
        s.setFlag('harvests', s.flagValue('harvests') + 1);
        _familyMood(2);
        sound.sfx('bonus', volume: 0.7);
        toast('Урожай: ${itemById[crop]?.name ?? crop} ×$count');
        worldVersion++;
      case 'dinner':
        if (!s.has(arg)) return;
        s.addItem(arg, -1);
        s.setFlag('dinner_day', s.day + 1);
        s.setFlag('dinners', s.flagValue('dinners') + 1);
        final gain = (dinnerDishes[arg] ?? 8) + (s.flag('fh_kitchen') ? 5 : 0);
        _familyMood(gain);
        for (final who in const ['zenith', 'lilia', 'norn', 'aisha']) {
          affinity(who, 2);
        }
        changeMood(2);
        sound.sfx('heal', volume: 0.6);
        toast('Семейный ужин: ${itemById[arg]?.name ?? arg}. Уют +$gain (${s.flagValue('family_mood')})');
      case 'sleep':
        if (s.flag('fh_library')) {
          final h = s.hero;
          final best = MagicElement.values.where(h.knows).fold<MagicElement?>(
              null, (a, e) => a == null || (h.magicXp[e] ?? 0) > (h.magicXp[a] ?? 0) ? e : a);
          if (best != null) addMagicXp('hero', best, 15);
        }
        final cozy = s.flagValue('family_mood') >= 50;
        sleep();
        if (cozy) {
          s.setFlag('rested_day', s.day);
          toast('Семейный уют: весь день +20% опыта.');
        }
        _familyMood(-3);
    }
    notifyListeners();
  }

  // спарринг
  String sparId = 'dummy';
  String get sparName => const {
        'dummy': 'манекены',
        'norn': 'Норн',
        'talhand': 'Талханд',
        'zanoba': 'Заноба',
        'paul': 'Пол',
        'paul_kid': 'Пол',
        'orsted': 'Орстед',
        'eris': 'Эрис',
      }[sparId] ??
      sparId;

  /// Сколько секунд соперник замахивается: чем меньше, тем сложнее.
  double get sparWindup =>
      const {'paul_kid': 1.25, 'dummy': 1.15, 'norn': 1.35, 'zanoba': 1.0, 'talhand': 0.9, 'paul': 0.7, 'eris': 0.62, 'orsted': 0.5}[sparId] ?? 1.0;

  // шашки
  String checkersId = 'aisha';
  String get checkersName => const {
        'norn': 'Норн',
        'aisha': 'Айша',
        'lilia': 'Лилия',
        'zenith': 'Зенит',
        'roxy': 'Рокси',
        'zanoba': 'Заноба',
      }[checkersId] ??
      checkersId;
  int get checkersLevel => const {'norn': 0, 'zenith': 0, 'lilia': 1, 'zanoba': 1, 'aisha': 2, 'roxy': 2}[checkersId] ?? 1;

  @override
  void openFamilyGame(String kind, String partner) {
    if (kind == 'spar') {
      sparId = partner;
      _pendingMode = Mode.spar;
    } else {
      checkersId = partner;
      _pendingMode = Mode.checkers;
    }
  }

  void finishSpar(int score) {
    mode = Mode.explore;
    final school = switch (sparId) {
      'paul' || 'eris' || 'orsted' => SwordSchool.swordGod,
      'talhand' || 'zanoba' => SwordSchool.northGod,
      _ => SwordSchool.waterGod,
    };
    addSwordXp('hero', school, score * 8 + 4);
    if (sparId == 'norn') {
      affinity('norn', 3);
      _familyMood(3);
    } else if (sparId == 'paul') {
      affinity('paul', 2);
      _familyMood(2);
    } else if (sparId == 'orsted' || sparId == 'eris') {
      affinity(sparId, 2);
      if (sparId == 'orsted' && score >= 6) state.setFlag('orsted_spar_good');
      if (sparId == 'eris' && score >= 7) state.setFlag('eris_spar7');
    }
    if (sparId == 'paul' && score >= 8) state.setFlag('paul_spar8');
    if (score > state.flagValue('best_spar')) state.setFlag('best_spar', score);
    sound.sfx(score >= 7 ? 'victory' : 'bonus', volume: 0.6);
    if (sparId == 'paul_kid') {
      notifyListeners();
      playScene(score >= 5 ? 'paul_spar_good' : 'paul_spar_bad');
      return;
    }
    toast('Спарринг (${sparName}): $score из 10. Опыт меча +${score * 8 + 4}');
    notifyListeners();
  }

  void finishCheckers(bool won) {
    mode = Mode.explore;
    if (won) {
      state.setFlag('chk_win_$checkersId');
      state.setFlag('checkers_wins', state.flagValue('checkers_wins') + 1);
      affinity(checkersId, 3);
      _familyMood(3);
      toast(checkersId == 'zenith'
          ? 'Победа! Зенит долго смотрит на доску… и аккуратно расставляет шашки для новой партии.'
          : 'Победа над соперником: $checkersName!');
    } else {
      _familyMood(1);
      toast(checkersId == 'aisha' ? 'Айша: «Хи-хи. Ещё партию, братик?»' : '$checkersName выигрывает. Ничего — ещё партию!');
    }
    notifyListeners();
  }

  void closeFamilyGame() {
    mode = Mode.explore;
    notifyListeners();
  }

  // ------------------------------------------------------------------ магический доспех (глава 13)

  @override
  void openArmor() => _pendingMode = Mode.armor;

  /// Доспех собран: [score] из 12 → качество 1..3 (сколько раундов держится в бою: 2 + качество).
  void finishArmor(int score) {
    mode = Mode.explore;
    final q = score >= 10 ? 3 : score >= 6 ? 2 : 1;
    final first = !state.flag('armor_done');
    if (q > state.flagValue('armor_q')) state.setFlag('armor_q', q);
    state.setFlag('armor_done');
    if (score > state.flagValue('armor_best')) state.setFlag('armor_best', score);
    toast('Магический доспех: ${'★' * state.flagValue('armor_q')}. В бою держится ${2 + state.flagValue('armor_q')} раунда.');
    notifyListeners();
    if (first) playScene('armor_built');
  }

  void closeArmor() {
    mode = Mode.explore;
    notifyListeners();
  }

  // ------------------------------------------------------------------ кат-сцены с движением

  /// Для проверок: принудительная погода ('storm', 'petals', 'fog'…), null — как обычно.
  String? forceWeather;

  /// Погода на текущей карте: clear, rain, leaves, snow, dust, petals, storm, fog.
  /// Одна и та же для картинки мира и для боя (в бою она меняет силу стихий).
  String weatherHere() {
    final id = state.mapId;
    final forced = forceWeather;
    if (forced != null) return forced;
    final s = state;
    final h = (s.day * 2654435761 + id.length * 97) & 0x7fffffff;
    if (mapDef.indoor) return 'clear';
    if (const {'north_road', 'rosenberg'}.contains(id)) return (s.day * 7 + id.length) % 3 == 0 ? 'clear' : 'snow';
    if (id == 'mine' || id == 'ruins' || id == 'wasteland') return 'dust';
    if (const {'slaver_den', 'sokas_cave', 'sky_fortress'}.contains(id) || id.startsWith('lab_') || id.startsWith('catacombs') || id.startsWith('tower')) {
      return 'clear';
    }
    // пустыни и Демонический континент: ни снега, ни дождя — пыль или ясно
    if (_dryMaps.contains(id)) return h % 3 == 0 ? 'dust' : 'clear';
    // сезон дождей в Великом лесу — пока Святой Зверь не спасён
    if ((id == 'great_forest' || id == 'doldia') && s.chapter == 7 && !s.flag('doldia_done')) return 'rain';
    // зимой — снег или ясный морозный день
    if (sceneSeason == 3) return h % 3 != 0 ? 'snow' : 'clear';
    if (s.clock < 9 * 60 && h % 7 == 1) return 'fog';
    if (s.season == 1 && h % 9 == 2) return 'storm';
    if (s.season == 2 && h % 4 == 0) return 'rain';
    if (h % 5 == 0) return 'rain';
    if (id == 'forest' || (sceneSeason == 2 && h % 2 == 0)) return 'leaves';
    if (sceneSeason == 0 && h % 2 == 0) return 'petals';
    return 'clear';
  }

  static const _dryMaps = {
    'desert', 'rapan', 'begaritt_dunes', 'rikarisu', 'red_jaw', 'necross', 'stone_forest',
  };

  /// Карты с настоящими временами года: осенью желтеют деревья, зимой ложится снег.
  static const seasonalMaps = {
    'buena', 'forest', 'road', 'roa', 'fittoa_ruins', 'sharia', 'sharia_woods', 'family_yard', 'asura_road', 'ars', 'irel', 'superd_forest',
  };

  /// Время года там, где стоит герой: на севере всегда зима, в жарких и чужих краях — всегда лето.
  int get sceneSeason => const {'north_road', 'rosenberg'}.contains(state.mapId)
      ? 3
      : seasonalMaps.contains(state.mapId)
          ? state.season
          : 1;

  /// Кто куда идёт в сцене: id NPC или 'hero' → точка карты. Мир двигает их, пока идёт диалог.
  final Map<String, String> cineWalks = {};

  @override
  void cineWalk(String who, String point) {
    if (mapData.hasPoint(point)) cineWalks[who] = point;
  }

  // ------------------------------------------------------------------ лабиринт

  /// Случайные глубины лабиринта: какие карты-варианты бывают.
  static const deepFloors = ['lab_deep_a', 'lab_deep_b', 'lab_deep_c'];

  /// Сколько случайных этажей до логова гидры.
  static const deepToHydra = 2;

  bool _labWarp(WarpDef w) {
    final s = state;
    sound.sfx('magic', volume: 0.6);
    if (w.toMap == '@pad') {
      // круг переносит к другому кругу этого этажа; пары перемешиваются при каждом спуске
      final pads = [for (final x in mapDef.warps) if (x.toMap == '@pad') x.at]..sort();
      final i = pads.indexOf(w.at);
      if (i < 0 || pads.length < 2) return false;
      final seed = s.flagValue('lab_seed') + s.mapId.hashCode;
      final order = List.of(pads)..shuffle(math.Random(seed));
      final pos = order.indexOf(w.at);
      final dest = order[(pos + 1) % order.length];
      teleport(s.mapId, '${dest}_out');
      return true;
    }
    if (w.toMap == '@hydra' || (w.toMap == '@deep' && s.flagValue('lab_depth') >= deepToHydra && !s.flag('hydra_done'))) {
      teleport('lab_hydra', 'entry');
      autosave();
      checkBeats();
      return true;
    }
    final depth = s.flagValue('lab_depth') + 1;
    s.setFlag('lab_depth', depth);
    s.setFlag('lab_seed', math.Random().nextInt(1 << 30));
    final last = s.flagValue('lab_last');
    final options = [for (var i = 0; i < deepFloors.length; i++) if (i + 1 != last) i];
    final pick = options[math.Random(s.flagValue('lab_seed')).nextInt(options.length)];
    s.setFlag('lab_last', pick + 1);
    teleport(deepFloors[pick], 'entry');
    toast('Глубина лабиринта: $depth');
    autosave();
    return true;
  }

  /// Шагнул на клетку с предметом лабиринта.
  void stepOnObject(ObjDef o) {
    if (o.kind == ObjKind.plate && !state.flag('plate_${o.id}')) {
      state.setFlag('plate_${o.id}');
      sound.sfx('accept', volume: 0.7);
      final group = o.id.split('_').take(2).join('_');
      final all = [for (final x in mapDef.objects) if (x.kind == ObjKind.plate && x.id.startsWith(group)) x];
      final down = all.where((x) => state.flag('plate_${x.id}')).length;
      toast(down == all.length ? 'Все плиты опущены — где-то со скрежетом открылась дверь!' : 'Плита опустилась ($down из ${all.length})');
      if (down == all.length) sound.sfx('secret');
      worldVersion++;
      notifyListeners();
    }
  }

  /// Шипы ранят весь отряд (но не убивают).
  void trapHit() {
    var total = 0;
    for (final m in state.partySheets) {
      final d = math.max(1, (m.maxHp * 0.07).round());
      final dealt = math.min(d, m.hp - 1);
      if (dealt > 0) {
        m.hp -= dealt;
        total += dealt;
      }
    }
    sound.sfx('hit', volume: 0.7);
    if (total > 0) toast('Шипы! Отряд теряет $total ОЗ.');
    notifyListeners();
  }

  /// Нажата сфера головоломки: [color] — 'red', 'blue'… Порядок задаёт [orbOrder].
  static const orbOrder = ['red', 'blue', 'white', 'green'];

  @override
  void orbPress(String color) {
    if (state.flag('lab_orbs_done')) return;
    final i = state.flagValue('orb_seq');
    if (orbOrder[i] == color) {
      state.setFlag('orb_seq', i + 1);
      sound.sfx('magic', volume: 0.6);
      if (i + 1 == orbOrder.length) {
        state.setFlag('lab_orbs_done');
        sound.sfx('secret');
        toast('Сферы горят все разом. Печать на двери треснула!');
        worldVersion++;
      } else {
        toast('Сфера вспыхнула (${i + 1} из ${orbOrder.length})');
      }
    } else {
      state.setFlag('orb_seq', 0);
      sound.sfx('cancel');
      toast('Сферы гаснут. Не тот порядок.');
    }
    notifyListeners();
  }

  /// Руна на этаже Забытой башни: порядок — из записки на этаже. Ошибка — сброс и удар током.
  @override
  void runePress(String floor, String el) {
    final open = 'tower_${floor}_open';
    if (state.flag(open)) {
      toast('Руна спокойна. Печать уже снята.');
      return;
    }
    final order = runeOrders[floor] ?? const [];
    final i = state.flagValue('rune_${floor}_seq');
    if (i < order.length && order[i] == el) {
      state.setFlag('rune_${floor}_seq', i + 1);
      sound.sfx('magic', volume: 0.6);
      if (i + 1 == order.length) {
        state.setFlag(open);
        sound.sfx('secret');
        toast('Все три руны горят. Печать на лестнице рассыпается!');
        worldVersion++;
      } else {
        toast('Руна вспыхнула (${i + 1} из ${order.length})');
      }
    } else {
      state.setFlag('rune_${floor}_seq', 0);
      for (final c in state.partySheets) {
        c.hp = math.max(1, c.hp - (c.maxHp * 0.05).round());
      }
      sound.sfx('cancel');
      toast('Руны гаснут, по рукам бьёт искра. Не тот порядок.');
    }
    notifyListeners();
  }

  /// Сработает ли событие клетки сейчас (не было, если одноразовое, и условие выполнено).
  bool triggerReady(TriggerDef t) {
    if (t.once && state.flag('trig_${state.mapId}_${t.scene}')) return false;
    return t.when == null || t.when!(state);
  }

  void onTrigger(TriggerDef t) {
    if (_scene != null || mode != Mode.explore) return;
    if (!triggerReady(t)) return;
    if (t.once) state.setFlag('trig_${state.mapId}_${t.scene}');
    playScene(t.scene);
  }

  bool npcVisible(NpcDef n) => n.when == null || n.when!(state);
  bool npcMarked(NpcDef n) => n.mark != null && n.mark!(state);

  bool spawnActive(SpawnDef sp) {
    if (sp.when != null && !sp.when!(state)) return false;
    final d = state.defeated[sp.id];
    if (d == null) return true;
    if (d < 0) return false;
    return state.day >= d;
  }

  bool objectAvailable(ObjDef o) {
    if (o.when != null && !o.when!(state)) return false;
    if (o.kind == ObjKind.herb || o.kind == ObjKind.ore) {
      final d = state.defeated['obj:${o.id}'];
      return d == null || (d >= 0 && state.day >= d);
    }
    return true;
  }

  bool chestOpened(ObjDef o) => state.flag('chest_${o.id}');

  // ------------------------------------------------------------------ взаимодействие

  /// С кем заговорили: безымянный собеседник («Горожанин», «Кузнец») показывается с лицом этого жителя.
  NpcDef? _talkNpc;
  String? _talkWho;
  String _talkScene = '';

  /// Имена, под которыми говорят разные люди.
  static const _anyone = {
    'Горожанин', 'Горожанка', 'Житель', 'Жительница', 'Торговец', 'Торговка', 'Демон', 'Демоница', 'Кузнец', 'Хозяин таверны', 'Старик', 'Рыцарь храма',
    'Мальчишка', 'Контрабандист', 'Картёжник Зак', 'Горожанин Иреля', 'Стражник', 'Студент', 'Студентка', 'Священник', 'Матрос',
    'Хозяйка', 'Хозяин', 'Пилигрим', 'Ребёнок', 'Старая охотница', 'Тэнгу', 'Беженец', 'Беженка', 'Старый Ханс', 'Регистратор',
    'Распорядитель забав', 'Алхимичка', 'Старый маг', 'Распорядитель', 'Судья', 'Трактирщик', 'Оружейник', 'Риелтор', 'Учитель',
    'Мальчик', 'Жрец', 'Травница', 'Сосед', 'Мастер гильдии', 'Странствующий торговец', 'Старый авантюрист', 'Гонец', 'Прохожий',
    'Ночной сторож', 'Экзаменатор', 'Распорядитель ярмарки',
  };

  String? _spriteOf(Line l) {
    if (l.sprite != null) return l.sprite;
    final who = l.who;
    if (who == null) return null;
    if (who == '{name}') return 'hero';
    final known = speakerSprites[who];
    final npc = _talkNpc, sc = _scene;
    if (npc != null && sc != null && (known == null || _anyone.contains(who))) {
      if (_talkScene != sc.id) {
        // первый «ничейный» голос сцены и есть собеседник
        _talkScene = sc.id;
        _talkWho = null;
        for (final n in sc.nodes.values) {
          for (final x in n.lines) {
            final w = x.who;
            if (w == null || w == '{name}' || x.sprite != null) continue;
            if (speakerSprites[w] == null || _anyone.contains(w)) _talkWho ??= w;
          }
        }
      }
      if (who == _talkWho || who == npc.name) return npc.sprite.startsWith('mob:') ? known : npc.sprite;
    }
    return known;
  }

  void interactNpc(NpcDef npc) {
    if (_scene != null || mode != Mode.explore) return;
    for (final t in npc.talk) {
      if (t.when == null || t.when!(state)) {
        _talkNpc = npc;
        if (meeting == npc.name) state.flags.remove('meet:${npc.name}');
        playScene(t.scene);
        return;
      }
    }
  }

  void interactObject(ObjDef o) {
    if (_scene != null || mode != Mode.explore) return;
    switch (o.kind) {
      case ObjKind.chest:
        {
          if (chestOpened(o)) {
            toast('Пусто.');
            return;
          }
          state.setFlag('chest_${o.id}');
          final got = <String>[];
          final mul = o.secret && state.hero.hasPerk('treasure_sense') ? 2 : 1;
          o.loot.forEach((id, n) {
            final k = itemById[id]?.kind == ItemKind.key ? n : n * mul;
            state.addItem(id, k);
            got.add('${itemById[id]?.name ?? id}${k > 1 ? ' ×$k' : ''}');
          });
          if (o.money > 0) {
            state.money += o.money * mul;
            got.add(formatMoney(o.money * mul));
          }
          if (o.secret) {
            state.setFlag('secrets_found', state.flagValue('secrets_found') + 1);
            sound.sfx('secret');
          }
          toast('${o.secret ? 'Тайник' : 'Сундук'}: ${got.join(', ')}');
          if (o.secret) showHint('secrets');
          sound.sfx('bonus');
          worldVersion++;
          notifyListeners();
        }
      case ObjKind.herb:
        if (!objectAvailable(o)) return;
        o.loot.forEach((id, n) => state.addItem(id, n + _dogBonus));
        state.defeated['obj:${o.id}'] = o.respawnDays > 0 ? state.day + o.respawnDays : -1;
        toast('Собрано: ${o.loot.keys.map((k) => itemById[k]?.name ?? k).join(', ')}', item: o.loot.keys.firstOrNull);
        sound.sfx('bonus', volume: 0.7);
        worldVersion++;
        notifyListeners();
      case ObjKind.ore:
        {
          if (!objectAvailable(o)) return;
          if (!state.has('pickaxe')) {
            toast('Тут блестит руда. Нужна кирка — её продаёт кузнец в Роа.');
            return;
          }
          o.loot.forEach((id, n) => state.addItem(id, n + _dogBonus));
          state.defeated['obj:${o.id}'] = state.day + (o.respawnDays > 0 ? o.respawnDays : 3);
          sound.sfx('impact', volume: 0.7);
          toast('Добыто: ${o.loot.entries.map((e) => '${itemById[e.key]?.name ?? e.key}${e.value > 1 ? ' ×${e.value}' : ''}').join(', ')}', item: o.loot.keys.firstOrNull);
          worldVersion++;
          notifyListeners();
        }
      case ObjKind.fishing:
        startFishing(o);
      case ObjKind.board:
        if (!state.flag('guild_member')) {
          toast('Сначала зарегистрируйся у регистратора за стойкой.');
          return;
        }
        openGuildBoard();
        _applyPendingMode();
      default:
        for (final t in o.talk) {
          if (t.when == null || t.when!(state)) {
            playScene(t.scene);
            return;
          }
        }
    }
  }

  /// Открыть отложенное окно сразу (для автопилота).
  void applyPending() => _applyPendingMode();

  void _applyPendingMode() {
    if (_pendingMode != null) {
      mode = _pendingMode!;
      _pendingMode = null;
      notifyListeners();
    }
  }

  void encounter(SpawnDef sp) {
    if (mode != Mode.explore || _scene != null) return;
    if (DateTime.now().isBefore(graceUntil)) return;
    final g = groupById[sp.group];
    if (g == null) return;
    _battleSpawn = sp;
    sound.sfx('alert');
    final elite = isElite(sp);
    _startBattle(g, elite: elite);
    if (elite) toast('Элитный враг! Сильнее обычного — и добыча ценнее.');
  }

  // ------------------------------------------------------------------ диалоги

  Scene? _scene;

  String? get sceneId => _scene?.id;

  /// Оборвать сцену без последствий (тесты и меню разработчика).
  void abortScene() {
    battle = null;
    _queue.clear();
    _pendingMode = null;
    if (_scene != null) _endScene();
    _queue.clear();
    battle = null;
    mode = Mode.explore;
  }

  /// Сюжетная сцена — показываем «киношные» чёрные полосы.
  bool get cinematic => mode == Mode.dialogue && _scene != null && _cinematicScenes.contains(_scene!.id);

  static final Set<String> _cinematicScenes = {
    for (final b in beats) b.scene,
    'orsted_meet', 'ruijerd_farewell', 'alphonse_news', 'paul_meet', 'ice_boss', 'forest_cage', 'kraken_attack',
    'den_boss', 'counter_arrow_meet', 'wolf_den_fight', 'ranoa_letter', 'kishirika_meet',
    'orsted13_fight', 'ch13_end', 'armor_built', 'roxy_arrives', 'roxy_exam_ready',
  };
  Node? _node;
  int _line = 0;
  final List<String> _queue = [];
  bool _justWoke = false;

  bool get inScene => _scene != null;

  @override
  void playScene(String id, {String? node}) {
    if (_scene != null) {
      _queue.add(id);
      return;
    }
    final sc = allScenes[id];
    if (sc == null) {
      toast('Нет сцены «$id»');
      return;
    }
    _scene = sc;
    mode = Mode.dialogue;
    joystick = Offset.zero;
    _enterNode(node ?? sc.start);
  }

  /// Кто стоит на сцене при нарисованном фоне: спрайты слева направо.
  List<String> stage = const [];
  String _stageKey = '';

  /// Нарисованный фон вместо карты: когда говорят те, кого рядом с героем на карте нет.
  String? _autoBg;
  String _autoKey = '';

  /// Фон подобран по карте — значит, время суток и сезон настоящие.
  bool get stageAuto => _autoBg != null && (_node?.bg ?? _scene?.bg ?? backdropFor(_scene?.id ?? '', _node?.id ?? '')) == null;

  /// Какой пейзаж подходит карте для сцены.
  static String backdropOf(String mapId, MapDef def) => placeBackdrop(mapId) ?? switch (mapId) {
        'greyrat_house' => 'house',
        'buena' || 'irel' => 'village',
        'roa' || 'sharia' => 'city',
        'necross' => 'demon',
        'doldia' || 'superd_forest' => 'deepforest',
        'dorm' || 'orsted_office' => 'academy',
        'doldia_jail' || 'sokas_cave' => 'cave',
        'family_yard' => 'yard',
        _ => def.indoor && def.battleBg == 'field' ? 'house' : def.battleBg,
      };

  bool _nearby(String sprite) {
    if (sprite == 'hero') return true;
    for (final id in state.party) {
      if (state.characters[id]?.sprite == sprite) return true;
    }
    final d = mapData;
    for (final n in mapDef.npcs) {
      if (n.sprite != sprite || !npcVisible(n)) continue;
      if (!d.hasPoint(n.point)) return true;
      final p = d.point(n.point);
      if ((Offset(p[0] * tileSize.toDouble(), p[1] * tileSize.toDouble()) - Offset(state.x, state.y)).distance < 14 * tileSize) return true;
    }
    return false;
  }

  /// Больше трети реплик сцены — у тех, кого рядом нет: сцену играем на нарисованном фоне.
  String? _pickBackdrop(Scene sc) {
    final key = '${sc.id}/${state.mapId}';
    if (key == _autoKey) return _autoBg;
    _autoKey = key;
    var all = 0, away = 0;
    final here = <String, bool>{};
    for (final n in sc.nodes.values) {
      if ((n.bg ?? sc.bg) != null) continue;
      for (final l in n.lines) {
        final sprite = _spriteOf(l);
        if (l.who == null || sprite == null || sprite.startsWith('icon')) continue;
        all++;
        if (!(here[sprite] ??= _nearby(sprite))) away++;
      }
    }
    return _autoBg = away > 0 && away * 3 >= all ? backdropOf(state.mapId, mapDef) : null;
  }

  void _setStage(Scene sc, Node node) {
    final bg = node.bg ?? sc.bg ?? backdropFor(sc.id, node.id) ?? _pickBackdrop(sc) ?? 'map';
    if (bg == 'map' || bg == 'black' || bg == 'birth') {
      stage = const [];
      _stageKey = '';
      return;
    }
    final key = '${sc.id}/$bg';
    final fresh = key != _stageKey;
    final list = fresh ? <String>[if (state.chapter >= 1) 'hero'] : [...stage];
    _stageKey = key;
    void put(String? sprite) {
      if (sprite == null || sprite.startsWith('icon')) return;
      if (sprite.startsWith('-')) {
        final who = sprite.substring(1); // ушёл со сцены
        list.removeWhere((x) => x == who || x == 'lie:$who');
        return;
      }
      if (sprite.startsWith('lie:')) {
        final at = list.indexOf(sprite.substring(4)); // упал: лежит там же, где стоял
        if (at >= 0) {
          list[at] = sprite;
          return;
        }
      }
      if (!list.contains(sprite) && !list.contains('lie:$sprite')) list.add(sprite);
    }

    // спутники, которым есть что сказать в этой сцене, стоят рядом с самого начала
    if (fresh && partyOverride == null) {
      final talkers = {
        for (final n in sc.nodes.values)
          for (final l in n.lines)
            if (l.who != null) _spriteOf(l),
      };
      for (final m in state.partySheets) {
        if (talkers.contains(m.sprite)) put(m.sprite);
      }
    }
    node.cast.forEach(put);
    castFor(sc.id, node.id).forEach(put);
    for (final l in node.lines) {
      if (l.who != null) put(_spriteOf(l));
    }
    // на сцене помещаются пятеро: лишние — те, кто дольше молчал
    while (list.length > 5) {
      list.removeAt(list.first == 'hero' ? 1 : 0);
    }
    stage = list;
  }

  void _enterNode(String id) {
    final sc = _scene;
    if (sc == null) return;
    final node = sc.nodes[id];
    if (node == null) {
      _endScene();
      return;
    }
    _node = node;
    _line = 0;
    for (final fx in node.fx) {
      fx(this);
    }
    if (_scene != sc) return;
    _setStage(sc, node);
    if (node.lines.isEmpty) {
      _afterLines();
    } else {
      _voice();
      notifyListeners();
    }
  }

  /// Короткий «голос» при новой реплике: у каждого персонажа свой тембр и высота.
  void _voice() => voiceBlip(first: true);

  /// «Пиликанье» речи, пока печатается реплика. [first] — первый звук реплики, чуть громче.
  void voiceBlip({bool first = false}) {
    final node = _node;
    if (node == null || _line >= node.lines.length) return;
    final who = node.lines[_line].who;
    if (who == null || !settings.voices || fastForward) return;
    const voices = {
      'Рудеус': ('voice2', 1.1),
      '{name}': ('voice2', 1.0),
      'Эрис': ('voice5', 1.15),
      'Руйерд': ('voice4', 0.8),
      'Пол': ('voice4', 0.95),
      'Сильфи': ('voice5', 1.3),
      'Рокси': ('voice3', 1.15),
      'Гислен': ('voice4', 1.0),
      'Кисирика': ('voice6', 1.35),
      'Атофе': ('voice3', 0.95),
      'Бадигади': ('voice4', 0.7),
      'Мур': ('voice4', 0.9),
      'Гиз': ('voice2', 0.85),
      'Сандор': ('voice4', 0.85),
      'Александр': ('voice2', 0.95),
      'Норн': ('voice5', 1.45),
      'Гюэс': ('voice4', 0.85),
      'Сара': ('voice5', 1.2),
      'Сюзанна': ('voice3', 1.0),
      'Фитц': ('voice5', 1.25),
      'Сильфи (Фитц)': ('voice5', 1.3),
      'Заноба': ('voice4', 0.75),
      'Джули': ('voice6', 1.5),
      'Ариэль': ('voice3', 1.2),
      'Люк': ('voice2', 0.95),
      'Клифф': ('voice2', 1.25),
      'Линия': ('voice6', 1.3),
      'Пурсена': ('voice6', 1.05),
      'Нанахоси': ('voice3', 1.1),
      'Джинас': ('voice4', 0.9),
      'Талханд': ('voice4', 0.65),
      'Орстед': ('voice4', 0.6),
    };
    final vol = first ? 0.32 : 0.16;
    final jitter = first ? 1.0 : 0.94 + _blipRnd.nextDouble() * 0.12;
    final v = voices[who];
    if (v != null) {
      sound.sfx(v.$1, volume: vol, rate: v.$2 * jitter);
      return;
    }
    final h = who.codeUnits.fold<int>(7, (a, c) => (a * 31 + c) & 0xffff);
    const pool = ['voice', 'voice2', 'voice3', 'voice4', 'voice5', 'voice6'];
    sound.sfx(pool[h % pool.length], volume: vol * 0.9, rate: (0.85 + (h % 7) * 0.07) * jitter);
  }

  final math.Random _blipRnd = math.Random();

  void _afterLines() {
    final node = _node!;
    if (node.choices.isNotEmpty) {
      _line = node.lines.length;
      notifyListeners();
      return;
    }
    if (node.battle != null) {
      final id = node.battle!.group == '@road' ? roadAmbushGroup(state) : node.battle!.group;
      final g = groupById[id];
      if (g != null) {
        _battleCall = node.battle;
        _startBattle(g);
        return;
      }
    }
    for (final (cond, to) in node.alts) {
      if (cond(state)) {
        _enterNode(to);
        return;
      }
    }
    if (node.next != null) {
      _enterNode(node.next!);
    } else {
      _endScene();
    }
  }

  /// Нажатие на диалог: следующая реплика.
  /// Последние реплики — для кнопки «Реплики» в окне диалога (кто, портрет, что сказал; свой выбор — с «→»).
  final List<({String? who, String? sprite, String text})> said = [];

  void _remember(String? who, String? sprite, String text) {
    if (text.isEmpty) return;
    said.add((who: who, sprite: sprite, text: text));
    if (said.length > 80) said.removeAt(0);
  }

  void advance() {
    final node = _node;
    if (node == null || mode != Mode.dialogue) return;
    if (_line < node.lines.length) {
      final now = dialogue;
      if (now != null) _remember(now.speaker, now.sprite, now.translator != null ? now.original ?? now.text : now.text);
      _line++;
      if (_line >= node.lines.length) {
        _afterLines();
      } else {
        _voice();
        notifyListeners();
      }
    }
  }

  List<Choice> get _visibleChoices {
    final node = _node;
    if (node == null) return const [];
    return node.choices.where((c) => !c.hide || c.when == null || c.when!(state)).toList();
  }

  void choose(int index) {
    final choices = _visibleChoices;
    if (index < 0 || index >= choices.length) return;
    final c = choices[index];
    if (c.when != null && !c.when!(state)) return;
    sound.sfx('accept', volume: 0.6);
    _remember(state.heroName, 'hero', '→ ${_fill(c.text)}');
    final sc = _scene;
    for (final fx in c.fx) {
      fx(this);
    }
    if (_scene != sc) return;
    if (c.to != null) {
      _enterNode(c.to!);
    } else {
      _endScene();
    }
  }

  /// Перемотка диалога: реплики идут сами до ближайшего выбора (кнопка в окне диалога).
  bool fastForward = false;

  void setFastForward(bool on) {
    fastForward = on;
    notifyListeners();
  }

  void _endScene() {
    _scene = null;
    _node = null;
    _autoBg = null;
    _autoKey = '';
    _talkScene = '';
    if (_queue.isEmpty) _talkNpc = null;
    if (_queue.isEmpty) fastForward = false;
    partyOverride = null; // рассказ за другого героя живёт только внутри своей сцены
    if (_queue.isEmpty) musicOverride = null;
    if (_queue.isNotEmpty) {
      playScene(_queue.removeAt(0));
      return;
    }
    mode = _pendingMode ?? Mode.explore;
    _pendingMode = null;
    final wake = _justWoke;
    _justWoke = false;
    worldVersion++;
    notifyListeners();
    checkBeats(wake: wake);
    if (_scene == null && mode == Mode.explore) autosave();
  }

  String _fill(String t) => t.replaceAll('{name}', state.heroName).replaceAll('{fest}', festName(state));

  DialogueView? get dialogue {
    final sc = _scene;
    final node = _node;
    if (sc == null || node == null) return null;
    final bg = node.bg ?? sc.bg ?? backdropFor(sc.id, node.id) ?? _autoBg ?? 'map';
    if (_line < node.lines.length) return _lineView(node.lines[_line], bg, const []);
    final last = node.lines.isEmpty ? null : node.lines.last;
    final choices = <ChoiceView>[];
    final vis = _visibleChoices;
    for (var i = 0; i < vis.length; i++) {
      final c = vis[i];
      final ok = c.when == null || c.when!(state);
      choices.add(ChoiceView(i, _fill(c.text), ok, c.need));
    }
    if (last != null) return _lineView(last, bg, choices);
    return DialogueView(speaker: null, text: '', sprite: null, choices: choices, bg: bg, foreign: false);
  }

  /// Кто в отряде поймёт чужую речь и шепнёт перевод.
  String? _translator(String lang) {
    bool has(String id) => state.party.contains(id);
    if (lang == 'demon') {
      if (has('rudeus') && state.chapter >= 5) return 'Рудеус'; // учил язык у Рокси
      if (has('roxy')) return 'Рокси';
    }
    if (lang == 'beast') {
      if (has('ghislaine')) return 'Гислен';
      if (state.flag('doldia_ok') && townOf(state.mapId).startsWith('doldia')) return 'Гюэс';
    }
    return null;
  }

  DialogueView _lineView(Line l, String bg, List<ChoiceView> choices) {
    final text = _fill(l.text);
    final heard = l.lang != null && state.lang(l.lang!) < fluent ? garble(text, l.lang!, state.lang(l.lang!)) : text;
    final foreign = heard != text; // все слова уже знакомы — переводить нечего
    return DialogueView(
      speaker: l.who == null ? null : _fill(l.who!),
      text: heard,
      original: foreign ? text : null,
      translator: foreign ? _translator(l.lang!) : null,
      sprite: _spriteOf(l),
      choices: choices,
      bg: bg,
      foreign: foreign,
      emo: l.emo,
    );
  }

  /// На дворе настоящий Новый год (ставит main.dart): снег и гирлянда на титуле, подарок в сумке.
  bool holiday = false;

  void checkBeats({bool wake = false}) {
    if (!inGame || _scene != null || mode == Mode.battle) return;
    for (final b in beats) {
      if (state.flag('beat_${b.id}')) continue;
      if (b.onWake && !wake) continue;
      if (b.when(state)) {
        state.setFlag('beat_${b.id}');
        _justWoke = false;
        playScene(b.scene);
        return;
      }
    }
    // настоящие новогодние дни: свёрток от того, кто делал эту игру (один раз на сейв)
    if (holiday && state.chapter >= 2 && !state.flag('gift_holiday') && allScenes.containsKey('holiday_gift')) {
      playScene('holiday_gift');
      return;
    }
    // утро в семейном доме: иногда что-то случается
    if (wake) {
      final ev = homeEventFor(state);
      if (ev != null) playScene(ev);
    }
  }

  // ------------------------------------------------------------------ бой

  Battle? battle;
  BattlePhase battlePhase = BattlePhase.choosing;
  String battleBg = 'field';
  BattleCall? _battleCall;
  SpawnDef? _battleSpawn;
  final Map<String, BattleCommand> commands = {};
  int memberIndex = 0;
  List<String> roundLog = const [];
  List<String> resultLines = const [];
  BattleReport? report;

  Combatant? get currentMember {
    final b = battle;
    if (b == null || battlePhase != BattlePhase.choosing) return null;
    if (memberIndex < 0 || memberIndex >= b.party.length) return null;
    return b.party[memberIndex];
  }

  /// Какой уровень героя ожидает глава (для ровной прокачки).
  static int expectedLevel(int chapter) =>
      const [1, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20, 23, 25, 27, 29, 31, 33][chapter.clamp(0, 16)];

  /// Отстающий герой получает больше опыта, ушедший далеко вперёд — меньше.
  double get xpCatchUp {
    final d = state.hero.level - targetLevel;
    if (d <= -3) return 1.6;
    if (d <= -1) return 1.25;
    if (d >= 4) return 0.6;
    if (d >= 3) return 0.8;
    return 1.0;
  }

  /// Уровень дружбы с отрядом для боя: 0, 1 (30+), 2 (60+) или 3 (90+, «неразлучны»). Герою — по брату.
  static int bondLevel(int aff) => aff >= 90 ? 3 : aff >= 60 ? 2 : aff >= 30 ? 1 : 0;

  static const bondTitles = ['знакомые', 'друзья', 'близкие друзья', 'неразлучны'];

  // ------------------------------------------------------------------ ряды отряда

  /// Кто по умолчанию стоит сзади (маги и стрелки).
  static const defaultBack = {'rudeus', 'roxy', 'fitz', 'sylphie', 'sara', 'nanahoshi'};

  /// Стрелки бьют из заднего ряда без ослабления.
  static const rangedIds = {'sara'};

  bool isBack(String id) {
    final v = state.flagValue('row_$id');
    return v == 0 ? defaultBack.contains(id) : v == 2;
  }

  void setRow(String id, bool back) {
    state.setFlag('row_$id', back ? 2 : 1);
    notifyListeners();
  }

  // ------------------------------------------------------------------ элитные монстры

  /// Элитный ли сегодня этот монстр на карте (без случайности: зависит от дня, карты и монстра).
  bool isElite(SpawnDef sp) {
    if (state.chapter < 2 || (groupById[sp.group]?.boss ?? true) || sp.respawnDays < 0) return false;
    var h = state.day * 31 + sp.id.length * 7;
    for (final c in '${state.mapId}${sp.id}'.codeUnits) {
      h = (h * 17 + c) & 0x7fffffff;
    }
    return h % 6 == 0;
  }

  /// Рассказ за другого героя: в бою — только они (отряд героя ждёт за кадром).
  List<String>? partyOverride;

  @override
  void setPartyOverride(List<String>? ids) {
    partyOverride = ids;
    worldVersion++;
  }

  List<CharacterSheet> get battleSheets => partyOverride == null
      ? state.partySheets
      : [for (final id in partyOverride!) if (state.characters[id] != null) state.characters[id]!];

  Map<String, int> get partyBonds => {
        for (final id in state.party)
          id: bondLevel(id == 'hero' ? state.aff('rudeus') : state.aff(id)),
      };

  void startBattleDev(String groupId, {bool elite = false}) {
    if (_scene != null) abortScene();
    final g = groupById[groupId];
    if (g == null) return;
    _battleSpawn = null;
    _startBattle(g, elite: elite);
  }

  /// Сколько раз подряд отряд проиграл этому боссу (не больше трёх): за каждый раз он на 10% слабее.
  /// На «Трудном» поблажек нет.
  int bossAssist(EncounterGroup g) =>
      g.boss && !g.scriptedLoss && settings.difficulty < 2 ? math.min(3, state.flagValue('lost_${g.id}')) : 0;

  /// Собрать бой из нынешнего отряда. [tune] — сила босса (null — из таблицы настройки boss_tune.dart).
  Battle makeBattle(EncounterGroup g, {bool elite = false, BossTune? tune}) {
    final pet = state.pet;
    final petLv = pet == null ? 0 : petLevel(state.flags, pet);
    // в Бездне и на испытаниях сила врагов уже рассчитана под уровень
    final t = tune ?? (state.flag('abyss_run') || state.flag('scale_to') ? const BossTune(1, 1) : tuneFor(g, state.chapter));
    return Battle(
      difficulty: settings.difficulty,
      scale: enemyScale.tuned(t.hp, t.atk).times(1 - 0.1 * bossAssist(g)),
      elite: elite,
      backRow: {for (final id in partyOverride ?? state.party) if (isBack(id)) id},
      rangedIds: rangedIds,
      sigUpgraded: {for (final id in state.party) if (state.flag('sig2_$id')) id},
      group: g,
      partySheets: battleSheets,
      items: state.items,
      bonds: partyBonds,
      moods: state.chapter >= 9 && state.party.contains('rudeus') ? {'rudeus': rudeusMood} : const {},
      petName: pet == null ? null : (petById[pet]?.name.split(' ').last ?? 'Питомец'),
      petPower: pet == null ? 0 : petBite(pet, petLv),
      armorTurns: state.flag('armor_done') ? 2 + state.flagValue('armor_q').clamp(1, 3) : 0,
      weather: battleWeatherFor(g),
    );
  }

  void _startBattle(EncounterGroup g, {bool elite = false}) {
    final assist = bossAssist(g);
    if (assist > 0) toast('Вы уже знаете его приёмы: враг слабее на ${assist * 10}%.');
    lastCommands = const {};
    fastForward = false;
    if (g.boss) autoBattle = false; // боссов — своими руками
    battle = makeBattle(g, elite: elite);
    battleBg = g.bg == 'forest' ? mapDef.battleBg : g.bg;
    battlePhase = BattlePhase.choosing;
    commands.clear();
    memberIndex = -1;
    _nextMember();
    roundLog = ['${g.enemies.map((e) => enemyById[e]?.name ?? e).toSet().join(', ')} — бой!'];
    resultLines = const [];
    mode = Mode.battle;
    tip('battle', 'Бой: выбери действие каждому бойцу, потом цель. «Быстрее ▸▸» — промотать ход.');
    final b = battle!;
    if (b.party.any((p) => p.id == 'hero') && b.party.any((p) => p.id == 'rudeus') && state.chapter >= 2) showHint('combo');
    if (timingOn) showHint('timing');
    if (elite) showHint('elite');
    if (b.party.any((p) => p.back) && state.chapter >= 2) showHint('rows');
    if (b.weather != 'clear') showHint('weather');
    if (b.hasMedals && state.chapter >= 2) showHint('medals');
    if (b.enemies.any((e) => e.enemy?.revive ?? false)) showHint('revive');
    joystick = Offset.zero;
    notifyListeners();
  }

  /// Медали испытаний босса: лучший результат хранится битами во флаге medal_<группа>.
  static const medalNames = ['без зелий', 'быстро', 'все живы'];

  int medalMask(String groupId) => state.flagValue('medal_$groupId');
  int get goldMedals => state.flags.entries.where((e) => e.key.startsWith('medal_') && e.value == 7).length;

  List<String> _medals(Battle b) {
    final got = b.medals;
    final mask = got.asMap().entries.fold<int>(0, (m, e) => e.value ? m | (1 << e.key) : m);
    final before = medalMask(b.group.id);
    final best = before | mask;
    state.setFlag('medal_${b.group.id}', best);
    final parts = [
      for (var i = 0; i < 3; i++)
        '${got[i] ? '✓' : '✗'} ${medalNames[i]}${i == 1 ? ' (${b.round} из ${b.parRounds})' : ''}',
    ];
    final out = ['Испытания: ${parts.join(' · ')}'];
    final newOnes = best & ~before;
    if (newOnes != 0) {
      final money = 40 * (1 + state.chapter) * (newOnes & 1) +
          40 * (1 + state.chapter) * ((newOnes >> 1) & 1) +
          40 * (1 + state.chapter) * ((newOnes >> 2) & 1);
      state.money += money;
      out.add('Новые медали! +${formatMoney(money)}');
    }
    if (best == 7 && before != 7) {
      state.addItem('elite_core');
      out.add('🥇 Золотая медаль: все три испытания! Ядро элиты — в сумке.');
    }
    return out;
  }

  /// Погода в бою: та же, что на карте; в пещерах и домах — ясно, в пустыне ясным днём — жара.
  String battleWeatherFor(EncounterGroup g) {
    if (mapDef.indoor || const {'cave', 'manor', 'academy', 'ruins', 'ice'}.contains(g.bg)) return 'clear';
    final w = weatherHere();
    if (w == 'clear' && const {'rapan', 'begaritt_dunes', 'desert', 'wasteland'}.contains(state.mapId)) return 'heat';
    return Battle.weatherTitles.containsKey(w) ? w : 'clear';
  }

  /// Справки по ходу боя: что впервые случилось в этом раунде.
  void _battleHints(Battle b) {
    if (b.outcome != BattleOutcome.ongoing) return;
    if (b.enemies.any((e) => e.alive && e.maxStance > 0 && e.stance < e.maxStance)) showHint('break');
    if (b.revealed.isNotEmpty) showHint('weak');
    if (b.party.any((p) => p.alive && !p.isTwin && b.canSignature(p))) showHint('signature');
    if (b.round >= 2 && state.chapter >= 2) showHint('speed');
  }

  /// Авто-бой: решения за отряд принимает игра, пока игрок не выключит.
  bool autoBattle = false;

  void toggleAuto() {
    autoBattle = !autoBattle;
    if (autoBattle) tip('auto', 'Авто-бой: отряд дерётся сам — лечится, бьёт по слабостям. Нажми «Авто» ещё раз, чтобы командовать самому.');
    notifyListeners();
  }

  /// Выбрать за весь отряд и начать раунд.
  void autoStep() {
    final b = battle;
    if (b == null || !autoBattle) return;
    final ai = AutoBattle(useItems: true, thriftyMana: !b.group.boss);
    for (var i = 0; i < 8 && battlePhase == BattlePhase.choosing && currentMember != null; i++) {
      command(ai.choose(b, currentMember!));
    }
  }

  void _nextMember() {
    final b = battle!;
    var i = memberIndex + 1;
    while (i < b.party.length && (!b.party[i].alive || commands.containsKey(b.party[i].key))) {
      i++;
    }
    memberIndex = i;
    if (i >= b.party.length) _resolve();
  }

  /// Команда для текущего участника.
  void command(BattleCommand cmd) {
    final m = currentMember;
    if (m == null) return;
    commands[m.key] = cmd;
    if (cmd is ComboCmd) {
      final p = battle!.partnerOf(m);
      if (p != null) commands[p.key] = const PartnerCmd();
    }
    if (cmd is FleeCmd) {
      _resolve();
    } else {
      _nextMember();
    }
    notifyListeners();
  }

  /// Вернуться к выбору команды предыдущего участника.
  void commandBack() {
    final b = battle;
    if (b == null || battlePhase != BattlePhase.choosing) return;
    // назад — к последнему, кто выбирал сам (ход «в комбо» отменяется вместе с комбо)
    var i = memberIndex - 1;
    while (i >= 0 && (!b.party[i].alive || commands[b.party[i].key] is PartnerCmd)) {
      i--;
    }
    if (i >= 0) {
      memberIndex = i;
      final cmd = commands.remove(b.party[i].key);
      if (cmd is ComboCmd) {
        final p = b.partnerOf(b.party[i]);
        if (p != null) {
          commands.remove(p.key);
          final pi = b.party.indexOf(p);
          if (pi >= 0 && pi < i) memberIndex = pi;
        }
      }
      notifyListeners();
    }
  }

  /// Команды прошлого раунда — для кнопки «Повтор».
  Map<String, BattleCommand> lastCommands = const {};

  /// Можно повторить прошлый раунд: выбор только начался, прошлые команды есть.
  bool get canRepeat {
    final b = battle;
    if (b == null || battlePhase != BattlePhase.choosing || commands.isNotEmpty || lastCommands.isEmpty) return false;
    return b.party.any((p) => p.alive && lastCommands.containsKey(p.key));
  }

  /// Те же действия, что в прошлом раунде. Что сделать нельзя (мёртвая цель, нет маны, перезарядка),
  /// заменяется разумным: новая цель или обычная атака.
  void repeatLast() {
    final b = battle;
    if (b == null || !canRepeat) return;
    String foe(String t) {
      final c = b.byKey(t);
      if (c != null && c.alive && c.isEnemy) return t;
      return b.enemies.firstWhere((e) => e.alive, orElse: () => b.enemies.first).key;
    }

    String ally(String t, Combatant self) {
      final c = b.byKey(t);
      if (c != null && c.alive && !c.isEnemy) return t;
      return self.key;
    }

    final out = <String, BattleCommand>{};
    for (final m in b.party.where((p) => p.alive)) {
      if (out.containsKey(m.key)) continue;
      final last = lastCommands[m.key];
      final attack = AttackCmd(foe(''));
      if (last is PartnerCmd) continue; // партнёра по комбо заполнит тот, кто начинал комбо
      BattleCommand cmd;
      switch (last) {
        case AttackCmd(:final target):
          cmd = AttackCmd(foe(target));
        case SpellCmd(:final spellId, :final target, :final silent):
          final sp = spellById[spellId];
          if (sp == null || m.mp < b.costOf(m, sp)) {
            cmd = attack;
          } else {
            cmd = SpellCmd(spellId, sp.onAllies ? ally(target, m) : foe(target), silent: silent);
          }
        case TechCmd(:final techId, :final target):
          cmd = (m.cooldowns[techId] ?? 0) > 0 ? attack : TechCmd(techId, foe(target));
        case ItemCmd(:final itemId, :final target):
          cmd = b.itemsLeft(itemId) > 0 ? ItemCmd(itemId, ally(target, m)) : const DefendCmd();
        case ComboCmd(:final comboId, :final target):
          final p = b.partnerOf(m);
          if (b.canCombo(m) && p != null && !out.containsKey(p.key)) {
            cmd = ComboCmd(comboId, target.isEmpty ? '' : foe(target));
            out[p.key] = const PartnerCmd();
          } else {
            cmd = attack;
          }
        case SignatureCmd(:final target):
          cmd = b.canSignature(m) ? SignatureCmd(target.isEmpty ? '' : foe(target)) : attack;
        case ArmorCmd():
          cmd = b.canArmor(m) ? const ArmorCmd() : attack;
        case DefendCmd():
          cmd = const DefendCmd();
        case PartnerCmd() || RowCmd() || FleeCmd() || null:
          cmd = attack;
      }
      out[m.key] = cmd;
    }
    for (final m in b.party.where((p) => p.alive && !out.containsKey(p.key))) {
      out[m.key] = AttackCmd(foe(''));
    }
    commands
      ..clear()
      ..addAll(out);
    memberIndex = b.party.length;
    _resolve();
  }

  void _resolve() {
    final b = battle!;
    lastCommands = Map.of(commands);
    roundLog = b.resolveRound(Map.of(commands));
    if (godMode) {
      for (final p in b.party) {
        p.hp = p.maxHp;
        p.mp = p.maxMp;
      }
      if (b.outcome == BattleOutcome.lost) b.outcome = BattleOutcome.ongoing;
    }
    commands.clear();
    battlePhase = BattlePhase.log;
    _battleHints(b);
    notifyListeners();
  }

  /// После показа лога раунда.
  /// Сейчас в бою работают точные нажатия (со второго боя: в первом хватает нового и без них).
  bool get timingOn => settings.timing && settings.battleSpeed == 1 && !autoBattle && state.bestiary.isNotEmpty;

  ({int change, int counter, bool saved}) timedHit(BattleFx e, int grade) {
    final b = battle;
    if (b == null) return (change: 0, counter: 0, saved: false);
    final r = b.timedHit(e, grade);
    state.setFlag('timed_hits', state.flagValue('timed_hits') + 1);
    if (grade >= 2) state.setFlag('timed_perfect', state.flagValue('timed_perfect') + 1);
    if (r.saved) state.setFlag('timed_saved', state.flagValue('timed_saved') + 1);
    return r;
  }

  void battleContinue() {
    final b = battle;
    if (b == null) return;
    if (battlePhase == BattlePhase.log) {
      if (b.outcome == BattleOutcome.ongoing) {
        battlePhase = BattlePhase.choosing;
        memberIndex = -1;
        _nextMember();
      } else {
        _finishBattle();
      }
      notifyListeners();
    } else if (battlePhase == BattlePhase.result) {
      _closeBattle();
    }
  }

  void _finishBattle() {
    final b = battle!;
    b.writeBack();
    for (final p in b.party) {
      final id = p.id;
      if (id != null && p.back != isBack(id)) state.setFlag('row_$id', p.back ? 2 : 1);
    }
    final lines = <String>[];
    final rep = BattleReport(outcome: b.outcome, nonLethal: b.group.nonLethal, boss: b.group.boss);
    double frac(CharacterSheet c) => (c.xp / CharacterSheet.xpForLevel(c.level)).clamp(0.0, 1.0);
    final before = [for (final sh in battleSheets) (sh, sh.level, frac(sh))];
    // предметы, потраченные в бою
    b.usedItems.forEach((id, n) => state.addItem(id, -n));
    // опыт заклинаний и приёмов
    for (final u in b.usage) {
      final sheet = state.characters[u.member];
      if (sheet == null) continue;
      if (u.spellId != null) {
        final sp = spellById[u.spellId!];
        if (sp != null) rep.notes.addAll(onSpellCast(sheet, sp, silentCast: u.silent, age: state.age));
      }
      if (u.techId != null) {
        final t = techniqueById[u.techId!];
        if (t != null) rep.notes.addAll(gainSwordXp(sheet, t.school, 8 + t.rank * 4));
      }
    }
    lines.addAll(rep.notes);
    if (b.outcome == BattleOutcome.won) {
      final catchUp = xpCatchUp;
      final rested = state.flagValue('rested_day') == state.day + 1 ? 1.2 : 1.0;
      final petLv = state.pet == null ? 0 : petLevel(state.flags, state.pet!);
      final hyena = state.pet == 'hyena' ? 1.1 + (petLv - 1) * 0.03 : 1.0;
      final training = state.flag('ghost_house_bought') ? 1 + 0.05 * homeLevel('training') : 1.0;
      final xpAmount = (b.xpReward * hyena * catchUp * rested * training).round();
      if (state.pet != null) {
        state.setFlag('petxp_${state.pet}', state.flagValue('petxp_${state.pet}') + b.enemies.length);
        final after = petLevel(state.flags, state.pet!);
        if (after > petLv) {
          final t = '${petById[state.pet!]?.name ?? 'Питомец'}: уровень $after!';
          lines.add(t);
          rep.notes.add(t);
        }
      }
      lines.insert(0, 'Опыт: +$xpAmount${catchUp > 1 ? ' (догоняющий бонус)' : catchUp < 1 ? ' (враги слабы для тебя)' : ''}');
      rep
        ..xp = xpAmount
        ..xpNote = catchUp > 1 ? 'догоняющий бонус' : (catchUp < 1 ? 'враги слабы для тебя' : (rested > 1 ? 'отряд отдохнул' : ''));
      for (final sh in battleSheets) {
        lines.addAll(gainXp(sh, xpAmount));
      }
      // резерв учится, глядя со стороны: 70% опыта, без строк в отчёте
      for (final id in partyOverride == null ? state.reserve : const <String>[]) {
        final sh = state.characters[id];
        if (sh != null) gainXp(sh, (xpAmount * 0.7).round());
      }
      final cash = state.pet == 'cat' ? (b.moneyReward * (1.25 + (petLv - 1) * 0.05)).round() : b.moneyReward;
      if (state.pet == 'kitten') {
        for (final sh in battleSheets) {
          sh.mp = (sh.mp + sh.maxMp * (5 + petLv * 2) ~/ 100).clamp(0, sh.maxMp);
        }
        lines.add('Котёнок мурчит: мана +${5 + petLv * 2}%');
        rep.notes.add(lines.last);
      }
      if (cash > 0) {
        state.money += cash;
        lines.add('Деньги: +${formatMoney(cash)}');
        rep.money = cash;
      }
      b.drops.forEach((id, n) {
        state.addItem(id, n);
        lines.add('Добыча: ${itemById[id]?.name ?? id}${n > 1 ? ' ×$n' : ''}');
        rep.loot[id] = (rep.loot[id] ?? 0) + n;
      });
      if (state.partySheets.any((p) => p.hasPerk('lucky'))) {
        final extra = b.drops;
        extra.forEach((id, _) {
          state.addItem(id, 1);
          lines.add('Везение: ещё ${itemById[id]?.name ?? id}');
          rep.loot[id] = (rep.loot[id] ?? 0) + 1;
        });
      }
      for (final eid in b.defeatedEnemyIds) {
        for (final r in const ['roa', 'rik', 'port', 'north']) {
          final t = dailyTask(r);
          if (t.kill && t.target == eid && dailyTaken(r) && !dailyDone(r)) {
            state.setFlag('daily_${r}_prog', state.flagValue('daily_${r}_prog') + 1);
          }
        }
        final first = !state.bestiary.containsKey(eid);
        state.bestiary[eid] = (state.bestiary[eid] ?? 0) + 1;
        if (first) {
          lines.add('Бестиарий: ${enemyById[eid]?.name ?? eid}');
          rep.notes.add('Новое в бестиарии: ${enemyById[eid]?.name ?? eid}');
        }
        final race = enemyById[eid]?.race;
        if (race != null) meetRace(race);
        for (final e in state.quests.entries) {
          final def = questById[e.key];
          if (def == null || def.type != QuestType.kill || def.target != eid || e.value.status != 'active') continue;
          if (e.value.progress < def.count) {
            e.value.progress++;
            lines.add('${def.title}: ${e.value.progress}/${def.count}');
            rep.notes.removeWhere((x) => x.startsWith('${def.title}: '));
            rep.notes.add(lines.last);
          }
        }
      }
      final sp = _battleSpawn;
      if (sp != null) {
        state.defeated[sp.id] = sp.respawnDays < 0 ? -1 : state.day + sp.respawnDays;
      }
      final elites = b.enemies.where((e) => e.elite && !e.alive).length;
      if (elites > 0) {
        state.setFlag('elite_kills', state.flagValue('elite_kills') + elites);
        lines.add('Элитный враг повержен! Ядро элиты — в сумке.');
        rep.notes.add(lines.last);
      }
      if (b.hasMedals) {
        final m = _medals(b);
        lines.addAll(m);
        rep
          ..medals = b.medals
          ..rounds = b.round
          ..par = b.parRounds
          ..notes.addAll(m.skip(1));
      }
    } else if (b.outcome == BattleOutcome.fled) {
      graceUntil = DateTime.now().add(const Duration(seconds: 3));
      lines.add('Ты сбежал.');
    } else if (b.outcome == BattleOutcome.lost && !b.group.nonLethal) {
      lines.add('Ты теряешь сознание…');
    }
    if (b.group.boss) {
      if (b.outcome == BattleOutcome.lost) {
        state.setFlag('lost_${b.group.id}', state.flagValue('lost_${b.group.id}') + 1);
        final tip = b.group.scriptedLoss ? null : bossTip(b.group);
        if (tip != null) {
          lines.add('Совет: $tip');
          rep.notes.add('Совет: $tip');
        }
      } else if (b.outcome == BattleOutcome.won) {
        state.flags.remove('lost_${b.group.id}');
      }
    }
    for (final (sh, lv, fr) in before) {
      rep.rows.add(ReportRow(sh.name, sh.sprite, lv, fr, sh.level, frac(sh), b.party.any((p) => p.sheet == sh && p.alive)));
    }
    report = rep;
    resultLines = lines;
    battlePhase = BattlePhase.result;
    if (b.outcome == BattleOutcome.won) sound.sfx('victory');
    if (b.outcome == BattleOutcome.lost && !b.group.nonLethal) sound.sfx('gameover');
    if (lines.any((l) => l.contains('уровень') || l.contains('Уровень'))) sound.sfx('levelup');
  }

  void _closeBattle() {
    final b = battle!;
    final call = _battleCall;
    final lost = b.outcome == BattleOutcome.lost;
    final lethalLoss = lost && !b.group.nonLethal;
    battle = null;
    _battleCall = null;
    _battleSpawn = null;
    state.flags
      ..remove('scale_to')
      ..remove('scale_from');
    worldVersion++;
    if (call != null && _scene != null) {
      mode = Mode.dialogue;
      _enterNode(lost ? call.lose : call.win);
      notifyListeners();
      return;
    }
    mode = Mode.explore;
    if (lethalLoss) _defeat();
    notifyListeners();
    checkBeats();
    // путь героя: выбор на 10-м уровне, усиление на 20-м, мастер на 30-м
    if (_scene == null && !lethalLoss) {
      final h = state.hero;
      if (h.level >= 10 && h.heroClass == null && !state.flag('class_prompted')) {
        playScene('class_choice');
        showHint('class');
      } else if (h.level >= 20 && h.heroClass != null && !h.classTier2 && !state.flag('class2_prompted')) {
        playScene('class_up');
      } else if (h.level >= 30 && h.heroClass != null && !h.classTier3 && !state.flag('class3_prompted')) {
        playScene('class_master');
        showHint('master');
      }
    }
    autosave();
  }

  void _defeat() {
    final lost = state.money ~/ 10;
    state.money -= lost;
    teleport(state.homeMap, state.homePoint);
    state.day += 1;
    state.clock = 7 * 60;
    healParty();
    toast(lost > 0 ? 'Ты очнулся дома. Потеряно ${formatMoney(lost)}.' : 'Ты очнулся дома. Голова гудит.');
  }

  // ------------------------------------------------------------------ магазин, предметы, снаряжение

  String? shopId;

  int priceOf(String itemId) => discounted(itemById[itemId]?.price ?? 0);

  /// Цена со скидкой за Харизму и талант «Торг».
  int discounted(int base) {
    final cha = state.hero.stat(Stat.cha);
    var discount = ((cha - 3) * 0.02).clamp(0.0, 0.2);
    if (state.hero.hasPerk('haggler')) discount += 0.1;
    return math.max(1, (base * (1 - discount)).round());
  }

  /// Цена работы кузнеца: харизма и «Торг», плюс мастерская дома Грейратов (−15% за уровень).
  int forgePrice(int base) => math.max(1, (discounted(base) * (1 - 0.15 * homeLevel('workshop'))).round());

  // ------------------------------------------------------------------ дом Грейратов: улучшения

  int homeLevel(String room) => state.flagValue('home_$room');

  String? homeUpgradeBlocker(String room) {
    final r = homeRooms.where((x) => x.id == room).firstOrNull;
    if (r == null) return 'нет такой комнаты';
    final lv = homeLevel(room);
    if (lv >= r.costs.length) return 'уже лучше некуда';
    final (money, mats) = r.costs[lv];
    if (state.money < money) return 'не хватает денег';
    if (!hasMats(mats)) return 'не хватает материалов';
    return null;
  }

  @override
  void upgradeHome(String room) {
    final why = homeUpgradeBlocker(room);
    if (why != null) {
      toast('Пока нельзя: $why');
      notifyListeners();
      return;
    }
    final r = homeRooms.firstWhere((x) => x.id == room);
    final lv = homeLevel(room);
    final (money, mats) = r.costs[lv];
    state.money -= money;
    mats.forEach((k, v) => state.addItem(k, -v));
    state.setFlag('home_$room', lv + 1);
    sound.sfx('powerup');
    toast('${r.name}: уровень ${lv + 1}!');
    showHint('home');
    notifyListeners();
  }

  /// Утро дома: библиотека и кладовая дают своё.
  void _homeMorning() {
    if (!state.flag('ghost_house_bought')) return;
    final lib = homeLevel('library');
    if (lib > 0) {
      for (final id in const ['hero', 'rudeus']) {
        final c = state.characters[id];
        if (c == null) continue;
        for (final e in MagicElement.values.where(c.knows)) {
          gainMagicXp(c, e, 10 * lib);
        }
      }
    }
    final pantry = homeLevel('pantry');
    if (pantry >= 1) state.addItem('potion');
    if (pantry >= 2) {
      state.addItem('hi_potion');
      state.addItem('mana_brew');
    }
    if (lib > 0 || pantry > 0) toast('Дом: ${[if (lib > 0) 'библиотека — опыт магии', if (pantry > 0) 'кладовая — припасы'].join(', ')}');
  }

  // ------------------------------------------------------------------ руны

  String? runeBlocker(String itemId, RuneDef r) {
    final d = itemById[itemId];
    if (d == null || !runeFits(r, d)) return 'не подходит';
    if (runeOf(itemId) == r.index) return 'уже стоит';
    if (state.count('elite_core') < runeCores) return 'нужно ядро элиты';
    if (state.money < forgePrice(runeMoney)) return 'не хватает денег';
    return null;
  }

  void carveRune(String itemId, RuneDef r) {
    if (runeBlocker(itemId, r) != null) return;
    state.addItem('elite_core', -runeCores);
    state.money -= forgePrice(runeMoney);
    state.setFlag('rune_$itemId', r.index);
    for (final c in state.characters.values) {
      c.clampVitals();
    }
    sound.sfx('powerup');
    toast('${itemTitle(itemId)}: ${r.name}!');
    showHint('runes_gear');
    notifyListeners();
  }

  int sellPrice(String itemId) => ((itemById[itemId]?.price ?? 0) ~/ 2 * demand(itemId)).round();

  /// Спрос: что в каком городе ценят. Множитель к цене продажи (и ±10% от дня к дню).
  static const Map<String, Map<String, double>> _demand = {
    'sharia': {'figure': 1.6, 'figure_fine': 1.6, 'figure_rough': 1.4, 'crystal_shard': 1.3, 'ghost_dust': 1.3, 'manatite_shard': 1.5},
    'rapan': {'manatite_shard': 1.4, 'frost_crystal': 1.6, 'wolf_pelt': 1.5, 'fur_cloak': 1.3, 'figure_fine': 1.2},
    'rosenberg': {'venom_sac': 1.4, 'desert_cloak': 1.3, 'figure': 1.3, 'herb': 1.3},
    'roa': {'wolf_pelt': 1.2, 'herb': 1.2},
    'millishion': {'ghost_dust': 1.5, 'holy_water': 1.3},
  };

  /// Регион лавки (по карте, где стоит торговец).
  String get _marketRegion {
    final m = state.mapId;
    if (m == 'sharia' || m.startsWith('uni') || m == 'dorm') return 'sharia';
    if (m.startsWith('rapan')) return 'rapan';
    if (m.startsWith('rosen')) return 'rosenberg';
    if (m.startsWith('roa')) return 'roa';
    if (m.startsWith('millis')) return 'millishion';
    return m;
  }

  /// Множитель спроса на предмет сейчас (1.0 — обычная цена).
  double demand(String itemId) {
    final base = _demand[_marketRegion]?[itemId];
    if (base == null) return 1.0;
    final swing = ((state.day * 7 + itemId.length * 13) % 21 - 10) / 100;
    return base + swing;
  }

  void buy(String itemId, [int n = 1]) {
    final p = priceOf(itemId);
    n = p <= 0 ? n : math.min(n, state.money ~/ p);
    if (n <= 0) {
      toast('Не хватает денег');
      return;
    }
    state.money -= p * n;
    state.addItem(itemId, n);
    sound.sfx('coin');
    toast('Куплено: ${itemById[itemId]?.name}${n > 1 ? ' ×$n' : ''}');
    notifyListeners();
  }

  void sell(String itemId, [int n = 1]) {
    final def = itemById[itemId];
    if (def == null || def.kind == ItemKind.key || !state.has(itemId)) return;
    n = n.clamp(1, state.count(itemId));
    state.addItem(itemId, -n);
    state.money += sellPrice(itemId) * n;
    sound.sfx('coin');
    if (n > 1) toast('Продано: ${def.name} ×$n · +${formatMoney(sellPrice(itemId) * n)}');
    notifyListeners();
  }

  /// Снаряжение, которое никому не пригодится: хуже надетого у всех, без рун и закалки, не из сетов.
  List<(ItemDef, int)> get spareGear {
    final all = state.characters.values.where((c) => state.party.contains(c.id) || state.reserve.contains(c.id)).toList();
    final wanted = {
      for (final e in state.quests.entries)
        if (e.value.status == 'active') questById[e.key]?.target,
    };
    return [
      for (final e in state.items.entries)
        if (itemById[e.key] case final d?)
          if (e.value > 0 &&
              d.equippable &&
              d.price > 0 &&
              d.rarity.index <= Rarity.rare.index &&
              !wanted.contains(d.id) &&
              !gearSets.any((g) => g.pieces.contains(d.id)) &&
              itemTitle(d.id) == d.name &&
              state.flagValue('rune_${d.id}') == 0 &&
              all.every((c) => c.wornIn(d.kind) != null && !c.betterThanWorn(d)))
            (d, e.value),
    ];
  }

  int get spareGearMoney => spareGear.fold(0, (a, x) => a + sellPrice(x.$1.id) * x.$2);

  void sellSpareGear() {
    final list = spareGear;
    if (list.isEmpty) return;
    final sum = spareGearMoney;
    for (final (d, n) in list) {
      state.addItem(d.id, -n);
    }
    state.money += sum;
    sound.sfx('coin');
    toast('Лишнее продано: +${formatMoney(sum)}');
    notifyListeners();
  }

  void closePanel() {
    shopId = null;
    mode = Mode.explore;
    notifyListeners();
    autosave();
  }

  void equip(String memberId, String itemId) {
    final c = state.characters[memberId];
    final def = itemById[itemId];
    if (c == null || def == null || !def.equippable || !state.has(itemId)) return;
    String? old;
    switch (def.kind) {
      case ItemKind.weapon:
        old = c.weapon;
        c.weapon = itemId;
      case ItemKind.armor:
        old = c.armor;
        c.armor = itemId;
      default:
        old = c.accessory;
        c.accessory = itemId;
    }
    state.addItem(itemId, -1);
    if (old != null) state.addItem(old);
    c.clampVitals();
    if (c.activeSets.isNotEmpty || traitOf(itemId) != null) showHint('sets');
    notifyListeners();
  }

  /// Надеть лучшее из сумки: сначала отряд, потом резерв; каждый получает то, что подходит его роли.
  /// Возвращает, что поменялось («Эрис: Катана»). Собранные сеты не ломает.
  List<String> equipBest([Iterable<String>? members]) {
    final changes = <String>[];
    for (final id in members ?? [...state.party, ...state.reserve]) {
      final c = state.characters[id];
      if (c == null) continue;
      for (final slot in const [ItemKind.weapon, ItemKind.armor, ItemKind.accessory]) {
        final worn = c.wornIn(slot);
        // вещь из работающего сета снимать не стоит
        if (worn != null && c.activeSets.keys.any((g) => g.pieces.contains(worn))) continue;
        ItemDef? best;
        for (final e in state.items.entries) {
          final d = itemById[e.key];
          if (e.value <= 0 || d == null || d.kind != slot || !c.betterThanWorn(d)) continue;
          if (best == null || c.fit(d) > c.fit(best)) best = d;
        }
        if (best == null) continue;
        equip(id, best.id);
        changes.add('${c.name}: ${best.name}');
      }
    }
    if (changes.isEmpty) {
      toast('Лучше надетого в сумке ничего нет');
    } else {
      sound.sfx('armor_on', volume: 0.6);
      toast('Надето: ${changes.take(3).join(', ')}${changes.length > 3 ? ' и ещё ${changes.length - 3}' : ''}');
    }
    return changes;
  }

  /// В сумке лежит что-то лучше надетого (для точки на вкладке).
  bool get hasBetterGear {
    for (final id in state.party) {
      final c = state.characters[id];
      if (c == null) continue;
      for (final e in state.items.entries) {
        final d = itemById[e.key];
        if (e.value > 0 && d != null && d.equippable && c.betterThanWorn(d)) {
          final worn = c.wornIn(d.kind);
          if (worn != null && c.activeSets.keys.any((g) => g.pieces.contains(worn))) continue;
          return true;
        }
      }
    }
    return false;
  }

  void unequip(String memberId, ItemKind slot) {
    final c = state.characters[memberId];
    if (c == null) return;
    String? old;
    switch (slot) {
      case ItemKind.weapon:
        old = c.weapon;
        c.weapon = null;
      case ItemKind.armor:
        old = c.armor;
        c.armor = null;
      default:
        old = c.accessory;
        c.accessory = null;
    }
    if (old != null) state.addItem(old);
    c.clampVitals();
    notifyListeners();
  }

  /// Использовать предмет из меню (вне боя).
  void useItem(String itemId, String memberId) {
    final def = itemById[itemId];
    final c = state.characters[memberId];
    if (def == null || c == null || !state.has(itemId)) return;
    if (def.kind == ItemKind.consumable) {
      c.hp = math.min(c.maxHp, c.hp + (def.hp * (c.hasPerk('herbalist') ? 1.5 : 1.0)).round());
      c.mp = math.min(c.maxMp, c.mp + def.mp);
      state.addItem(itemId, -1);
      toast('${c.name}: ${def.name}');
    } else if (def.kind == ItemKind.book) {
      _readBook(def);
    }
    notifyListeners();
  }

  void _readBook(ItemDef def) {
    final key = 'book_${def.id}';
    if (state.flagValue(key) == state.day + 1) {
      toast('Сегодня ты уже читал эту книгу. Голова не резиновая.');
      return;
    }
    state.setFlag(key, state.day + 1);
    switch (def.id) {
      case 'book_demon':
        learnLanguage('demon', 12);
      case 'book_beast':
        learnLanguage('beast', 12);
      case 'book_races':
        for (final r in ['elf', 'dwarf', 'halfling', 'beastfolk', 'migurd', 'heavenfolk', 'seafolk']) {
          meetRace(r);
        }
        toast('Энциклопедия рас пополнена.');
      case 'book_magic':
        addMagicXp('hero', MagicElement.water, 10);
      case 'timo_notes':
        for (final e in const [MagicElement.earth, MagicElement.fire, MagicElement.wind]) {
          if (state.hero.knows(e)) addMagicXp('hero', e, 15);
        }
        toast('Записи Тимо: руны складываются в голове. Немного магии.');
      default:
        toast('Ты листаешь «${def.name}».');
    }
  }

  /// Распределить все свободные очки по роли персонажа.
  void autoAllocate(String memberId) {
    final c = state.characters[memberId];
    if (c == null) return;
    final plan = companionGrowth[memberId] ??
        switch (memberId) {
          'rudeus' || 'sylphie' => const [Stat.intel, Stat.ctrl, Stat.intel, Stat.vit],
          'eris' || 'ruijerd' => const [Stat.str, Stat.agi, Stat.vit],
          _ => c.stat(Stat.intel) > c.stat(Stat.str)
              ? const [Stat.intel, Stat.ctrl, Stat.vit]
              : const [Stat.str, Stat.vit, Stat.str, Stat.agi],
        };
    for (var i = 0; c.statPoints > 0; i++) {
      c.statPoints--;
      final st = plan[i % plan.length];
      c.stats[st] = c.stat(st) + 1;
    }
    sound.sfx('powerup', volume: 0.6);
    notifyListeners();
  }

  void allocate(String memberId, Stat s) {
    final c = state.characters[memberId];
    if (c == null || c.statPoints <= 0) return;
    c.statPoints--;
    c.stats[s] = c.stat(s) + 1;
    notifyListeners();
  }

  // ------------------------------------------------------------------ гильдия

  /// Доска гильдии: в Рикарисе — задания Демонического континента (id на «d_»), в Роа — свои.
  List<QuestDef> get boardQuests => quests
      .where((q) => q.guild && q.minRank <= state.guildRank + 1)
      .where((q) => boardRegion != 'port' && boardRegion != 'north' && q.id.startsWith('d_') == (boardRegion == 'rik'))
      .where((q) {
        final st = state.quests[q.id];
        return st == null || st.status == 'active' || q.repeatable;
      })
      .toList();

  void acceptQuest(String id) {
    final def = questById[id];
    if (def == null) return;
    if (def.minRank > state.guildRank) {
      toast('Нужен ранг ${guildRanks[def.minRank]}');
      return;
    }
    startQuest(id);
    notifyListeners();
  }

  // ------------------------------------------------------------------ EffectHost

  @override
  void toast(String text, {String? item}) {
    // показываются по два, остальные ждут своей очереди (ToastLayer); одинаковые подряд — один раз
    if (toasts.value.isNotEmpty && toasts.value.last.text == text) return;
    final list = [...toasts.value, Toast(text, item: item)];
    toasts.value = list.length > 10 ? list.sublist(list.length - 10) : list;
  }

  @override
  void giveItem(String id, [int n = 1]) {
    state.addItem(id, n);
    final name = itemById[id]?.name ?? id;
    toast('Получено: $name${n > 1 ? ' ×$n' : ''}', item: id);
  }

  @override
  void takeItem(String id, [int n = 1]) => state.addItem(id, -n);

  @override
  void addMoney(int copper) {
    state.money = math.max(0, state.money + copper);
    if (copper > 0) toast('+${formatMoney(copper)}');
  }

  @override
  void addXp(String who, int xp) {
    final c = state.characters[who];
    if (c == null) return;
    final msgs = gainXp(c, xp);
    for (final m in msgs) {
      toast(m);
    }
    if (msgs.isNotEmpty) sound.sfx('levelup');
  }

  @override
  void addMagicXp(String who, MagicElement e, int xp) {
    final c = state.characters[who];
    if (c == null) return;
    final msgs = gainMagicXp(c, e, xp);
    if (who == 'hero') {
      for (final m in msgs) {
        toast(m);
      }
    }
  }

  @override
  void addSwordXp(String who, SwordSchool s, int xp) {
    final c = state.characters[who];
    if (c == null) return;
    final msgs = gainSwordXp(c, s, xp);
    if (who == 'hero') {
      for (final m in msgs) {
        toast(m);
      }
    }
  }

  @override
  void addStat(String who, Stat s, int d) {
    final c = state.characters[who];
    if (c == null || d == 0) return;
    c.stats[s] = math.max(1, c.stat(s) + d);
  }

  @override
  void learnLanguage(String id, int points) {
    final before = state.lang(id);
    final after = math.min(100, before + points);
    state.languages[id] = after;
    final name = languageById[id]?.name ?? id;
    if (id == 'human' && state.chapter == 0) return;
    if (before < fluent && after >= fluent) {
      toast('Теперь ты понимаешь: $name!');
    } else {
      toast('$name: $after%');
    }
  }

  @override
  void affinity(String who, int d) {
    state.affinity[who] = state.aff(who) + d;
  }

  @override
  void startQuest(String id) {
    final def = questById[id];
    if (def == null) return;
    final prev = state.quests[id];
    state.quests[id] = QuestState(times: prev?.times ?? 0);
    if (id == 'g_letter') state.addItem('letter_roa');
    toast('Новое задание: ${def.title}');
  }

  @override
  void completeQuest(String id) {
    final def = questById[id];
    final st = state.quests[id];
    if (def == null || st == null || st.status != 'active') return;
    if (def.type == QuestType.collect) state.addItem(def.target, -def.count);
    st.status = 'done';
    st.times++;
    sound.sfx('powerup');
    if (def.money > 0) state.money += def.money;
    for (final sh in state.partySheets) {
      for (final m in gainXp(sh, def.xp)) {
        toast(m);
      }
    }
    def.rewardItems.forEach((k, v) => state.addItem(k, v));
    final rankBefore = state.guildRank;
    state.guildPoints += def.guildPoints;
    final parts = <String>[
      if (def.money > 0) formatMoney(def.money),
      if (def.xp > 0) '${def.xp} опыта',
      for (final e in def.rewardItems.entries) '${itemById[e.key]?.name ?? e.key}${e.value > 1 ? ' ×${e.value}' : ''}',
      if (def.guildPoints > 0) '${def.guildPoints} очков гильдии',
    ];
    toast('Задание «${def.title}» выполнено: ${parts.join(', ')}');
    if (state.guildRank > rankBefore) toast('Ранг гильдии повышен: ${guildRanks[state.guildRank]}!');
    notifyListeners();
  }

  @override
  void setObjective(String text) {
    if (text == state.objective) return; // та же цель — не повторять всплывашку
    state.objective = text;
    goalNews++;
  }

  @override
  void advanceDays(int days) {
    state.day += days;
    worldVersion++;
  }

  @override
  void healParty() {
    for (final c in state.partySheets) {
      c.restore();
    }
    for (final c in state.characters.values) {
      c.restore();
    }
  }

  @override
  void joinParty(String id) {
    if (!state.characters.containsKey(id)) {
      if (id == 'rudeus') state.characters['rudeus'] = makeRudeus();
      if (id == 'sylphie') state.characters['sylphie'] = makeSylphie();
      if (id == 'eris') state.characters['eris'] = makeEris();
      if (id == 'ruijerd') state.characters['ruijerd'] = makeRuijerd();
      if (id == 'sara') state.characters['sara'] = makeSara();
      if (id == 'suzanne') state.characters['suzanne'] = makeSuzanne();
      if (id == 'fitz') state.characters['fitz'] = makeFitz();
      if (id == 'zanoba') state.characters['zanoba'] = makeZanoba();
      if (id == 'paul') state.characters['paul'] = makePaul();
      if (id == 'roxy') state.characters['roxy'] = makeRoxy();
      if (id == 'talhand') state.characters['talhand'] = makeTalhand();
      if (id == 'badigadi') state.characters['badigadi'] = makeBadigadi();
      if (id == 'atofe') state.characters['atofe'] = makeAtofe();
      if (id == 'sandor') state.characters['sandor'] = makeSandor();
      // новые спутники догоняют героя по уровню и сами распределяют очки
      _catchUp(id, state.hero.level - 1);
    } else if (!state.party.contains(id) && !state.reserve.contains(id)) {
      // вернувшиеся после долгой разлуки тоже не остались на старом уровне
      final c = state.characters[id];
      if (c != null && c.level < state.hero.level - 3) _catchUp(id, state.hero.level - 1);
    }
    if (!state.party.contains(id) && state.characters.containsKey(id)) {
      state.reserve.remove(id);
      state.characters[id]!.restore();
      if (state.party.length >= 4) {
        if (!state.reserve.contains(id)) state.reserve.add(id);
        toast('${state.characters[id]!.name} в резерве (в бою — четверо, заменить можно в меню «Отряд»)');
      } else {
        state.party.add(id);
        toast('${state.characters[id]!.name} в отряде');
      }
    }
    worldVersion++;
  }

  void _catchUp(String id, int toLevel) {
    final c = state.characters[id];
    final growth = companionGrowth[id] ??
        (id == 'rudeus' && ngPlus > 0 ? const [Stat.intel, Stat.ctrl, Stat.intel, Stat.vit] : null);
    if (c == null || growth == null) return;
    while (c.level < toLevel) {
      gainXp(c, CharacterSheet.xpForLevel(c.level) - c.xp);
    }
    for (var i = 0; c.statPoints > 0; i++) {
      c.statPoints--;
      final st = growth[i % growth.length];
      c.stats[st] = c.stat(st) + 1;
    }
  }

  /// Поменять местами бойца и спутника из резерва (или просто вывести в резерв / вернуть в бой).
  void swapMember(String id) {
    if (id == 'hero') return;
    if (state.party.contains(id)) {
      if (state.party.length <= 1) return;
      state.party.remove(id);
      state.reserve.add(id);
      toast('${state.characters[id]?.name ?? id} — в резерве');
    } else if (state.reserve.contains(id)) {
      if (state.party.length >= 4) {
        toast('В бою уже четверо — сначала выведи кого-нибудь в резерв.');
        return;
      }
      state.reserve.remove(id);
      state.party.add(id);
      toast('${state.characters[id]?.name ?? id} — в бою');
    }
    sound.sfx('menu', volume: 0.6);
    worldVersion++;
    notifyListeners();
  }

  /// Поставить в бой ровно этих (из тех, кто с отрядом; остальные — в резерв). Для сюжетных боёв.
  @override
  void setActiveParty(List<String> ids) {
    final all = [...state.party, ...state.reserve];
    state.party
      ..clear()
      ..addAll([for (final id in ids) if (all.contains(id)) id].take(4));
    state.reserve
      ..clear()
      ..addAll([for (final id in all) if (!state.party.contains(id)) id]);
    worldVersion++;
  }

  @override
  void leaveParty(String id) {
    if (id == 'hero') return;
    final was = state.party.remove(id) | state.reserve.remove(id);
    if (was) toast('${state.characters[id]?.name ?? id} уходит из отряда');
    worldVersion++;
  }

  @override
  void meetRace(String id) {
    if (state.knownRaces.add(id)) {
      toast('Энциклопедия: ${raceById[id]?.name ?? id}');
    }
  }

  /// Хозяин лавки, кузницы или доски: (имя, спрайт) — тот, с кем только что говорили.
  (String, String)? keeper;

  void _noteKeeper({bool scene = false}) {
    final n = _talkNpc;
    if (n != null) {
      keeper = (n.name, n.sprite);
      return;
    }
    keeper = null;
    if (!scene) return;
    // странствующий торговец: говорит в дорожной сцене, на карте его нет
    for (final l in said.reversed.take(4)) {
      final sprite = l.sprite, who = l.who;
      if (who != null && sprite != null && !sprite.contains(':') && !state.characters.values.any((c) => c.sprite == sprite)) {
        keeper = (who, sprite);
        return;
      }
    }
  }

  @override
  void openShop(String id) {
    _noteKeeper(scene: true);
    shopId = id;
    _pendingMode = Mode.shop;
  }

  @override
  void openGuildBoard() {
    _noteKeeper();
    _pendingMode = Mode.board;
  }

  @override
  void openSaveMenu() {
    _pendingMode = Mode.menu;
    menuTab = 'save';
  }

  // ------------------------------------------------------------------ кузница

  @override
  void openForge() {
    _noteKeeper();
    _pendingMode = Mode.forge;
    tip('forge', 'Кузница: «Улучшить» поднимает атаку и защиту до +3, «Зачаровать» добавляет оружию стихию.');
  }

  bool hasMats(Map<String, int> mats) => mats.entries.every((e) => state.count(e.key) >= e.value);

  bool canCraft(Recipe r) => hasMats(r.mats) && state.money >= forgePrice(r.money);

  void craft(Recipe r) {
    if (!canCraft(r)) return;
    r.mats.forEach((k, v) => state.addItem(k, -v));
    state.money -= forgePrice(r.money);
    state.addItem(r.result);
    sound.sfx('powerup');
    toast('Выковано: ${itemById[r.result]?.name ?? r.result}');
    notifyListeners();
  }

  /// Можно улучшить этот предмет сейчас? null — да, иначе причина.
  String? upgradeBlocker(String id) {
    final d = itemById[id];
    if (d == null || !upgradable(d)) return 'не улучшается';
    final to = plusOf(id) + 1;
    if (to > maxPlus) return 'уже +$maxPlus';
    if (!hasMats(upgradeMats(to))) return 'не хватает материалов';
    if (state.money < forgePrice(upgradeMoney(to))) return 'не хватает денег';
    return null;
  }

  void upgrade(String id) {
    if (upgradeBlocker(id) != null) return;
    final to = plusOf(id) + 1;
    upgradeMats(to).forEach((k, v) => state.addItem(k, -v));
    state.money -= forgePrice(upgradeMoney(to));
    state.upgrades[id] = to;
    for (final c in state.characters.values) {
      c.clampVitals();
    }
    sound.sfx('powerup');
    toast('${itemTitle(id)} — готово!');
    notifyListeners();
  }

  /// Зачаровать оружие стихией (заменяет прежнее зачарование).
  String? enchantBlocker(String id) {
    final d = itemById[id];
    if (d == null || d.kind != ItemKind.weapon) return 'только оружие';
    if (d.element != null) return 'стихия уже в клинке';
    if (!hasMats(enchantMats)) return 'не хватает материалов';
    if (state.money < forgePrice(enchantMoney)) return 'не хватает денег';
    return null;
  }

  void enchant(String id, String element) {
    if (enchantBlocker(id) != null) return;
    enchantMats.forEach((k, v) => state.addItem(k, -v));
    state.money -= forgePrice(enchantMoney);
    state.enchants[id] = element;
    sound.sfx('magic');
    toast('${itemTitle(id)} — зачаровано!');
    notifyListeners();
  }

  /// Все экипируемые предметы, которые есть у отряда (в сумке или надеты).
  List<String> get ownedGear {
    final ids = <String>{
      ...state.items.entries.where((e) => e.value > 0).map((e) => e.key),
      for (final c in state.characters.values) ...[c.weapon, c.armor].whereType<String>(),
    };
    return ids.where((id) => itemById[id] != null && upgradable(itemById[id]!)).toList()..sort();
  }

  // ------------------------------------------------------------------ готовка и карты

  @override
  void openCooking() {
    _pendingMode = Mode.cooking;
  }

  @override
  void openCards() {
    _pendingMode = Mode.cards;
  }

  bool canCook(Dish d) => hasMats(d.ingredients);

  // ------------------------------------------------------------------ алхимия

  @override
  void openAlchemy() {
    _pendingMode = Mode.alchemy;
  }

  int get alchemyLv => alchemyLevel(state.flagValue('brewed'));

  bool canBrew(Brew b) => alchemyLv >= b.level && hasMats(b.ingredients);

  void brew(Brew b) {
    if (!canBrew(b)) return;
    final before = alchemyLv;
    b.ingredients.forEach((k, v) => state.addItem(k, -v));
    state.addItem(b.result, b.count);
    state.setFlag('brewed', state.flagValue('brewed') + 1);
    sound.sfx('heal', volume: 0.7);
    toast('Сварено: ${itemById[b.result]?.name ?? b.result}${b.count > 1 ? ' ×${b.count}' : ''}');
    if (alchemyLv > before) toast('Алхимия: уровень $alchemyLv! Открыты новые рецепты.');
    notifyListeners();
  }

  void cook(Dish d) {
    if (!canCook(d)) return;
    d.ingredients.forEach((k, v) => state.addItem(k, -v));
    state.addItem(d.result);
    state.setFlag('dishes_cooked', state.flagValue('dishes_cooked') + 1);
    sound.sfx('bonus', volume: 0.8);
    toast('Готово: ${itemById[d.result]?.name ?? d.result}');
    notifyListeners();
  }

  /// Итог раздачи в «Двадцать одно»: delta — выигрыш (или проигрыш со знаком минус) в медных.
  void cardsResult(int delta) {
    state.money = math.max(0, state.money + delta);
    state.setFlag('cards_played', state.flagValue('cards_played') + 1);
    if (delta > 0) state.setFlag('cards_won', state.flagValue('cards_won') + delta);
    sound.sfx(delta > 0 ? 'coin' : (delta < 0 ? 'cancel' : 'menu'), volume: 0.8);
    notifyListeners();
  }

  // ------------------------------------------------------------------ таланты

  void learnPerk(String memberId, String perkId) {
    final c = state.characters[memberId];
    if (c == null) return;
    if (takePerk(c, perkId)) {
      sound.sfx('levelup');
      // подряд выбранные таланты не копятся стопкой сообщений
      toasts.value = [for (final t in toasts.value) if (!t.text.contains(': талант «')) t];
      toast('${c.name}: талант «${perkById[perkId]?.name ?? perkId}»');
      notifyListeners();
    }
  }

  // ------------------------------------------------------------------ рыбалка

  ObjDef? fishingAt;

  void startFishing(ObjDef o) {
    if (!state.has('rod')) {
      toast('Тут клюёт. Нужна удочка — спроси рыбака Тома у реки в Буэне.');
      return;
    }
    fishingAt = o;
    mode = Mode.fishing;
    joystick = Offset.zero;
    sound.sfx('splash', volume: 0.6);
    notifyListeners();
  }

  /// Итог мини-игры: сколько подсечек удалось и сколько — точно в центр.
  void finishFishing(int hits, int perfect) {
    final o = fishingAt;
    fishingAt = null;
    mode = Mode.explore;
    state.clock = (state.clock + 25) % 1440;
    if (o == null || hits <= 0) {
      toast('Сорвалась…');
      notifyListeners();
      return;
    }
    final lucky = (state.day * 7 + state.clock) % 5 == 0;
    final String got;
    if (perfect >= 3 && lucky) {
      got = 'golden_fish';
    } else if (perfect >= 2 || (hits >= 3 && o.id.contains('pond'))) {
      got = 'fish_big';
    } else {
      got = 'fish';
    }
    final n = hits >= 3 && got == 'fish' ? 2 : 1;
    state.addItem(got, n);
    state.setFlag('fish_caught', state.flagValue('fish_caught') + n);
    sound.sfx(got == 'golden_fish' ? 'secret' : 'bonus');
    toast('Улов: ${itemById[got]?.name}${n > 1 ? ' ×$n' : ''}');
    notifyListeners();
  }

  String menuTab = 'hero';

  void openMenu([String tab = 'hero']) {
    if (canNewGamePlus) showHint('ngplus');
    if (mode != Mode.explore) return;
    menuTab = tab;
    sound.sfx('menu', volume: 0.6);
    mode = Mode.menu;
    joystick = Offset.zero;
    notifyListeners();
  }

  void closeMenu() {
    sound.sfx('close', volume: 0.5);
    mapHere = false;
    mode = Mode.explore;
    notifyListeners();
  }

  @override
  void setHome(String mapId, String point) {
    state.homeMap = mapId;
    state.homePoint = point;
  }

  @override
  void sleep() {
    state.day += 1;
    state.clock = 7 * 60;
    healParty();
    if (state.chapter == 1 && state.flag('roxy_here')) state.setFlag('lesson_ready');
    if (state.chapter >= 2) state.setFlag('paul_ready');
    if (state.flag('met_sylphie')) state.setFlag('sylphie_ready');
    if (state.chapter >= 4) {
      state.setFlag('ghis_ready');
      state.setFlag('eris_ready');
    }
    // Руйерд по вечерам учит языку демонов
    if (state.party.contains('ruijerd')) learnLanguage('demon', 6);
    // в Дольдиа по вечерам Гюэс учит языку зверей
    if (state.chapter >= 7 && state.mapId.startsWith('doldia')) learnLanguage('beast', 6);
    state.flags.remove('read_today');
    _justWoke = true;
    worldVersion++;
    toast('Новый день. Тебе ${state.ageText}. Здоровье и мана восстановлены.');
    if (state.mapId == 'family_home' || state.homeMap == 'family_home' && state.mapId.startsWith('family')) _homeMorning();
    unawaited(saveTo('auto'));
  }

  @override
  void trainMana() {
    for (final m in manaTraining(state.hero, state.age)) {
      toast(m);
    }
  }

  // ------------------------------------------------------------------ разработчик

  void devSetChapter(int c) {
    final s = state;
    switch (c) {
      case 1:
        s.day = math.max(s.day, 1080);
        s.languages['human'] = math.max(s.lang('human'), 70);
        s.setFlag('roxy_here');
        s.setFlag('lesson_ready');
      case 2:
        s.day = math.max(s.day, 1800);
        s.languages['human'] = math.max(s.lang('human'), 70);
        s.setFlag('roxy_here');
        s.setFlag('roxy_lessons', 6);
        s.setFlag('roxy_left');
        s.setFlag('paul_ready');
        for (final e in [MagicElement.water, MagicElement.fire, MagicElement.wind, MagicElement.earth, MagicElement.heal]) {
          if (!s.hero.knows(e)) gainMagicXp(s.hero, e, 80);
        }
        joinParty('rudeus');
        // как после уроков Рокси: у Рудеуса все стихии, земля — сильнее всего
        final r = s.characters['rudeus'];
        if (r != null && !r.knows(MagicElement.earth)) {
          for (final (e, xp) in const [
            (MagicElement.earth, 280),
            (MagicElement.fire, 220),
            (MagicElement.wind, 220),
            (MagicElement.heal, 220),
          ]) {
            gainMagicXp(r, e, xp);
          }
        }
      case 3:
        devSetChapter(2);
        s.day = math.max(s.day, 2520);
        for (final f in ['forest_ok', 'met_sylphie', 'lilia_done', 'lilia_stays', 'sisters_born', 'road_ok', 'to_roa']) {
          s.setFlag(f);
        }
        for (final id in const ['lilia', 'births', 'roa_plan']) {
          s.setFlag('beat_$id');
        }
        s.setFlag('paul_lessons', 4);
        gainSwordXp(s.hero, SwordSchool.swordGod, 120);
        gainSwordXp(s.hero, SwordSchool.waterGod, 80);
        gainSwordXp(s.hero, SwordSchool.northGod, 80);
        s.hero.weapon ??= 'short_sword';
      case 4:
        devSetChapter(3);
        s.day = math.max(s.day, 2600);
        for (final f in ['guild_member', 'met_ghislaine', 'manor_ok', 'ghis_intro', 'ghis_ready', 'eris_ready']) {
          s.setFlag(f);
        }
        for (final id in const ['manor_invite', 'rudeus_letter', 'manor_arrival']) {
          s.setFlag('beat_$id');
        }
        if (!s.has('manor_pass')) s.addItem('manor_pass');
        if (!s.has('guild_card')) s.addItem('guild_card');
        s.homeMap = 'manor';
        s.homePoint = 'hero_room';
      case 5:
        devSetChapter(4);
        s.day = math.max(s.day, 10 * daysPerYear + 3);
        for (final f in ['ch4_done', 'ball_done', 'plot_done', 'met_ruijerd', 'rik_ok', 'party_named', 'guild_member']) {
          s.setFlag(f);
        }
        for (final id in const ['philip_plot', 'ball_announce', 'eris_birthday', 'calamity', 'rik_arrival']) {
          s.setFlag('beat_$id');
        }
        s.languages['demon'] = math.max(s.lang('demon'), 30);
        for (final id in const ['rudeus', 'eris', 'ruijerd']) {
          joinParty(id);
        }
        s.homeMap = 'rik_inn';
        s.homePoint = 'beds';
      case 6:
        devSetChapter(5);
        for (final f in ['ch5_done', 'caravan_guard', 'port_ok']) {
          s.setFlag(f);
        }
        for (final id in const ['ch5_end', 'desert_start', 'port_arrival']) {
          s.setFlag('beat_$id');
        }
        s.languages['demon'] = math.max(s.lang('demon'), 45);
        s.setFlag('visited_rikarisu');
        s.setFlag('visited_wind_port');
        s.homeMap = 'port_inn';
        s.homePoint = 'beds';
      case 7:
        devSetChapter(6);
        for (final f in ['ch6_done', 'voyage', 'kraken_beaten', 'customs_bribed', 'zant_ok']) {
          s.setFlag(f);
        }
        for (final id in const ['voyage_start', 'zant_arrival']) {
          s.setFlag('beat_$id');
        }
        s.languages['demon'] = math.max(s.lang('demon'), fluent);
        s.languages['beast'] = math.max(s.lang('beast'), 10);
        s.setFlag('visited_zant');
        s.homeMap = 'zant_inn';
        s.homePoint = 'beds';
      case 8:
        devSetChapter(7);
        for (final f in ['doldia_ok', 'doldia_welcomed', 'beast_stolen', 'beast_saved', 'doldia_done', 'millis_ok',
          'paul_lead', 'paul_met', 'ch7_done']) {
          s.setFlag(f);
        }
        for (final id in const ['forest_enter', 'jail_wake', 'doldia_welcome', 'beast_stolen', 'den_enter',
          'beast_returned', 'millis_arrival', 'ch8_start']) {
          s.setFlag('beat_$id');
        }
        s.day = math.max(s.day, 11 * daysPerYear + 30);
        s.setFlag('visited_millishion');
        s.homeMap = 'millis_tavern';
        s.homePoint = 'beds';
      case 9:
        devSetChapter(8);
        for (final f in ['orsted_met', 'ruijerd_left', 'fittoa_ok', 'heard_sauros', 'eris_left', 'path_north', 'ch8_done']) {
          s.setFlag(f);
        }
        for (final id in const ['fittoa_arrival', 'ch9_start']) {
          s.setFlag('beat_$id');
        }
        s.party.remove('ruijerd');
        s.party.remove('eris');
        s.setFlag('rudeus_mood', 30);
        s.day = math.max(s.day, 12 * daysPerYear + 60);
        s.setFlag('visited_fittoa_ruins');
        s.homeMap = 'refugee_hq';
        s.homePoint = 'beds';
      case 10:
        devSetChapter(9);
        for (final f in ['rosen_guild', 'arrow_met', 'wolf_den_done', 'arrow_joined', 'ice_spirit_done', 'ch9_done']) {
          s.setFlag(f);
        }
        for (final id in const ['rosen_arrival', 'ice_cave_enter', 'ranoa_letter', 'ch10_start']) {
          s.setFlag('beat_$id');
        }
        s.setFlag('rudeus_mood', 45);
        s.day = math.max(s.day, 15 * daysPerYear + 40);
        s.setFlag('visited_sharia');
      case 11:
        devSetChapter(10);
        for (final f in ['enrolled', 'fitz_met', 'ariel_met', 'linia_beaten', 'cliff_beaten', 'zanoba_met', 'zanoba_joined',
            'nanahoshi_met', 'nanahoshi_exp', 'fitz_revealed', 'ch10_done', 'assassins_done', 'cliff_barrier', 'contest_done']) {
          s.setFlag(f);
        }
        s.setFlag('lessons', 5);
        for (final id in const ['fitz_meet', 'fitz_reveal', 'paul_letter']) {
          s.setFlag('beat_$id');
        }
        joinParty('fitz');
        joinParty('zanoba');
        s.day = math.max(s.day, 16 * daysPerYear + 40);
        s.homeMap = 'dorm';
        s.homePoint = 'beds';
      case 12:
        devSetChapter(11);
        for (final f in ['paul_joined', 'hydra_lore', 'roxy_found', 'lab_orbs_done', 'guardian_done', 'hydra_done', 'zenith_found',
            'ch11_done', 'paul_saved']) {
          s.setFlag(f);
        }
        for (final id in const ['rapan_arrival', 'lab_enter', 'ch12_start']) {
          s.setFlag('beat_$id');
        }
        for (final id in const ['paul', 'roxy', 'talhand']) {
          joinParty(id);
        }
        s.setFlag('family_mood', 20);
        s.day = math.max(s.day, 16 * daysPerYear + 120);
      case 13:
        devSetChapter(12);
        for (final f in ['ghost_house_bought', 'house_cleared', 'sisters_ok', 'norn_ok', 'zenith_care', 'paul_home_done', 'ch12_done',
            'ch13_started']) {
          s.setFlag(f);
        }
        for (final id in const ['ch12_end', 'ch13_start']) {
          s.setFlag('beat_$id');
        }
        s.setFlag('family_mood', 45);
        s.addItem('manatite_shard', 3);
        setHome('family_home', 'beds');
        s.day = math.max(s.day, 16 * daysPerYear + 160);
      case 14:
        devSetChapter(13);
        for (final f in ['armor_idea', 'armor_done', 'orsted13_done', 'eris_back', 'o_task1', 'o_task1_won', 'o_task1_done',
            'o_task2', 'o_task2_won', 'o_task2_done', 'o_task3', 'o_task3_done', 'ch13_done', 'ch14_started']) {
          s.setFlag(f);
        }
        s.setFlag('beat_ch14_start');
        joinParty('eris');
        final e = s.characters['eris'];
        if (e != null) {
          e.weapon = 'eris_blade';
          e.armor = 'sanctum_garb';
          e.restore();
        }
        s.day = math.max(s.day, 16 * daysPerYear + 200);
      case 15:
        devSetChapter(14);
        for (final f in ['ariel14_plan', 'perugius14_done', 'asura_departed', 'ghislaine14_met', 'ambush14_done', 'ars_arrived',
            'luke14_done', 'ledger_done', 'banquet14_done', 'ch14_done', 'ch15_started']) {
          s.setFlag(f);
        }
        s.setFlag('nobles_tried', 3);
        for (final id in const ['sky_arrival', 'asura_arrival', 'ars_arrival', 'ch15_start']) {
          s.setFlag('beat_$id');
        }
        s.setFlag('visited_ars');
        s.setFlag('ch14_done_day', s.day);
        setHome('family_home', 'beds');
        s.day = math.max(s.day, 16 * daysPerYear + 230);
      case 16:
        devSetChapter(15);
        for (final f in ['orsted15_done', 'kishirika15_done', 'kishirika15_fed', 'necross_gate_done', 'moore15_done', 'atofe_ally',
            'stone_raid_done', 'ruijerd15_done', 'heard_biheiril', 'geese15_done', 'hid_from_geese', 'ch15_done', 'orsted15_report',
            'ch16_started']) {
          s.setFlag(f);
        }
        for (final id in const ['rikarisu15', 'necross_arrival', 'stone_arrival', 'ch16_start']) {
          s.setFlag('beat_$id');
        }
        for (final v in const ['visited_rikarisu', 'visited_necross', 'visited_stone_forest']) {
          s.setFlag(v);
        }
        joinParty('badigadi');
        joinParty('ruijerd');
        s.setFlag('ch15_done_day', s.day);
        s.day = math.max(s.day, 16 * daysPerYear + 260);
    }
    s.chapter = c;
    s.objective = switch (c) {
      1 => 'Утром прийти на урок к Рокси в кабинет (справа в доме). Спать — в своей кровати.',
      2 => 'Пол учит мечу во дворе — подойди к нему утром. Можно гулять по деревне.',
      4 => 'Поместье Бореас: возьми урок у Гислен на тренировочном дворе в саду.',
      5 => 'Рикарис: задания гильдии, потерявшийся ребёнок, руины супердов на севере пустоши.',
      6 => 'Ветряной порт: узнай у капитана про корабль, достань печать таможни.',
      7 => 'Порт Зант: выходи через северные ворота в Великий лес.',
      8 => 'Красная Челюсть: иди по ущелью на север, к границе Асуры.',
      9 => 'Север: дорога к Розенбергу. Поддерживай Рудеуса.',
      10 => 'Раноа: найди Джинаса в главном корпусе университета (север Шарии).',
      11 => 'Бегарит: Пол ждёт в таверне Лапана.',
      12 => 'Шария: найди дом для семьи — риелтор у домов на юго-востоке.',
      13 => 'Глава 13: Заноба и Клифф ждут в подвале дома — там мастерская доспеха.',
      14 => 'Глава 14: Ариэль ждёт в университете Шарии (на площади перед корпусами).',
      15 => 'Глава 15: Орстед ждёт в своём домике в лесу за восточными воротами Шарии.',
      16 => 'Глава 16: Орстед ждёт в своём домике в лесу за восточными воротами Шарии.',
      _ => 'Гильдия авантюристов в Роа: бери задания на доске.',
    };
    toast('Глава $c, тебе ${s.ageText}');
    worldVersion++;
    notifyListeners();
  }

  void devTeleport(String mapId) {
    final data = assets.maps[mapId];
    if (data == null) return;
    const prefer = ['entry', 'greyrat_front', 'hero_wake', 'from_buena'];
    final point = prefer.firstWhere(data.hasPoint, orElse: () => data.points.keys.first);
    teleport(mapId, point);
    mode = Mode.explore;
    notifyListeners();
  }

  void devLevelUp() {
    for (final c in state.partySheets) {
      gainXp(c, CharacterSheet.xpForLevel(c.level) - c.xp);
    }
    toast('Уровень +1 всему отряду');
    notifyListeners();
  }

  void devLearnAll() {
    final h = state.hero;
    for (final e in MagicElement.values) {
      gainMagicXp(h, e, 300);
    }
    for (final s in SwordSchool.values) {
      gainSwordXp(h, s, 300);
    }
    h.manaBonus += 40;
    h.restore();
    toast('Вся магия и меч — до Высшего ранга');
    notifyListeners();
  }

  void devNewDay() {
    sleep();
    _justWoke = false;
    notifyListeners();
    checkBeats(wake: true);
  }

  void devMoney() {
    state.money += 1000;
    notifyListeners();
  }

  void devLanguages() {
    for (final l in languages) {
      state.languages[l.id] = 100;
    }
    toast('Все языки выучены');
    notifyListeners();
  }

  void devResetSpawns() {
    state.defeated.clear();
    worldVersion++;
    notifyListeners();
  }

  void refresh() => notifyListeners();
}
