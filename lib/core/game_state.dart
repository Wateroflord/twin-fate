/// Всё, что сохраняется в сейв. Чистый Dart — потом то же самое сможет хранить сервер.
library;

import 'character.dart';
import 'items.dart';
import 'quests.dart';

/// Дней в году (12 месяцев по 30 дней).
const int daysPerYear = 360;

class GameState {
  GameState({
    required this.heroName,
    this.pastLife = '',
    this.day = 0,
    this.clock = 480,
    this.chapter = 0,
    this.mapId = 'greyrat_house',
    this.x = 0,
    this.y = 0,
    this.facing = 'down',
    Map<String, CharacterSheet>? characters,
    List<String>? party,
    Map<String, int>? items,
    this.money = 0,
    Map<String, int>? flags,
    Map<String, int>? affinity,
    Map<String, int>? languages,
    Map<String, QuestState>? quests,
    this.guildPoints = 0,
    Map<String, int>? defeated,
    Set<String>? knownRaces,
    this.objective = '',
    this.playSeconds = 0,
    this.homeMap = 'greyrat_house',
    this.homePoint = 'hero_wake',
    Map<String, int>? upgrades,
    Map<String, int>? bestiary,
    Map<String, String>? enchants,
    Set<String>? pets,
    Map<String, int>? storage,
    List<String>? reserve,
    Map<String, List<int>>? fog,
    this.pet,
  })  : upgrades = upgrades ?? {},
        reserve = reserve ?? [],
        fog = fog ?? {},
        pets = pets ?? {},
        storage = storage ?? {},
        bestiary = bestiary ?? {},
        enchants = enchants ?? {},
        characters = characters ?? {},
        party = party ?? ['hero'],
        items = items ?? {},
        flags = flags ?? {},
        affinity = affinity ?? {},
        languages = languages ?? {},
        quests = quests ?? {},
        defeated = defeated ?? {},
        knownRaces = knownRaces ?? {'human'};

  String heroName;
  String pastLife;

  /// Дней с рождения близнецов.
  int day;

  /// Время суток в минутах (0..1439). Идёт, пока играешь; сон — до утра.
  int clock;
  int chapter;
  String mapId;

  /// Позиция героя в пикселях карты (центр ног).
  double x;
  double y;
  String facing;

  /// hero, rudeus и другие спутники.
  final Map<String, CharacterSheet> characters;

  /// Кто в отряде (порядок — порядок в бою).
  final List<String> party;

  /// Спутники, которые путешествуют с отрядом, но не в бою (в бою — до четырёх).
  final List<String> reserve;

  /// Исследованные клетки карт с туманом: битовая маска по 2×2 клетки, по 30 бит в числе.
  final Map<String, List<int>> fog;

  bool explored(String map, int tx, int ty, int w) {
    final m = fog[map];
    if (m == null) return false;
    final i = (ty ~/ 2) * ((w + 1) ~/ 2) + tx ~/ 2;
    final word = i ~/ 30;
    return word < m.length && (m[word] >> (i % 30)) & 1 == 1;
  }

  /// Открыть клетки вокруг (радиус в клетках). Возвращает true, если что-то открылось.
  bool reveal(String map, int tx, int ty, int w, int h, int r) {
    final m = fog.putIfAbsent(map, () => []);
    final cw = (w + 1) ~/ 2;
    var changed = false;
    for (var y = (ty - r) ~/ 2; y <= (ty + r) ~/ 2; y++) {
      for (var x = (tx - r) ~/ 2; x <= (tx + r) ~/ 2; x++) {
        if (x < 0 || y < 0 || x >= cw || y * 2 >= h) continue;
        final i = y * cw + x;
        final word = i ~/ 30;
        while (m.length <= word) {
          m.add(0);
        }
        final bit = 1 << (i % 30);
        if (m[word] & bit == 0) {
          m[word] |= bit;
          changed = true;
        }
      }
    }
    return changed;
  }
  final Map<String, int> items;

  /// Медные монеты.
  int money;
  final Map<String, int> flags;

  /// Отношения с персонажами: rudeus, paul, zenith, lilia, roxy, sylphie …
  final Map<String, int> affinity;

  /// Знание языков 0..100.
  final Map<String, int> languages;
  final Map<String, QuestState> quests;
  int guildPoints;

  /// Побеждённые монстры на карте: id → день, когда появятся снова (-1 — никогда).
  final Map<String, int> defeated;
  final Set<String> knownRaces;
  String objective;
  int playSeconds;

  /// Где просыпаться после поражения или сна.
  String homeMap;
  String homePoint;

  /// Улучшения кузнеца: id предмета → +N.
  final Map<String, int> upgrades;

  /// Бестиарий: id врага → сколько побеждено.
  final Map<String, int> bestiary;

  /// Зачарования кузнеца: id оружия → стихия.
  final Map<String, String> enchants;

  /// Прирученные питомцы и тот, что сейчас ходит следом.
  final Set<String> pets;

  /// Сундук в своём доме (общий для всех домов).
  final Map<String, int> storage;
  String? pet;

  CharacterSheet get hero => characters['hero']!;
  int get age => day ~/ daysPerYear;
  /// Близнецы родились в апреле, так что новый год жизни (и почти каждая глава) начинается весной.
  int get monthOfYear => ((day % daysPerYear) ~/ 30 + 3) % 12 + 1;

  /// Время года: 0 — весна, 1 — лето, 2 — осень, 3 — зима.
  int get season => switch (monthOfYear) { 3 || 4 || 5 => 0, 6 || 7 || 8 => 1, 9 || 10 || 11 => 2, _ => 3 };
  String get seasonIcon => const ['🌸', '☀️', '🍂', '❄️'][season];
  String get seasonName => const ['весна', 'лето', 'осень', 'зима'][season];

  bool flag(String f) => (flags[f] ?? 0) != 0;
  int flagValue(String f) => flags[f] ?? 0;
  void setFlag(String f, [int v = 1]) => flags[f] = v;

  int aff(String who) => affinity[who] ?? 0;
  int lang(String id) => languages[id] ?? 0;
  int count(String item) => items[item] ?? 0;
  bool has(String item, [int n = 1]) => count(item) >= n;

  void addItem(String id, [int n = 1]) {
    if (n > 0 && treasureIds.contains(id)) flags['treasure_$id'] = 1;
    final v = count(id) + n;
    if (v <= 0) {
      items.remove(id);
    } else {
      items[id] = v;
    }
  }

  List<CharacterSheet> get partySheets => [
        for (final id in party)
          if (characters[id] != null) characters[id]!,
      ];

  int get guildRank => guildRankFor(guildPoints);

  String get ageText {
    final y = age;
    if (y == 0) return 'младенец';
    final w = (y % 10 == 1 && y % 100 != 11)
        ? 'год'
        : (y % 10 >= 2 && y % 10 <= 4 && (y % 100 < 10 || y % 100 >= 20))
            ? 'года'
            : 'лет';
    return '$y $w';
  }

  String get moneyText => formatMoney(money);

  Map<String, dynamic> toJson() => {
        'heroName': heroName,
        'pastLife': pastLife,
        'day': day,
        'clock': clock,
        'chapter': chapter,
        'mapId': mapId,
        'x': x,
        'y': y,
        'facing': facing,
        'characters': {for (final e in characters.entries) e.key: e.value.toJson()},
        'party': party,
        'reserve': reserve,
        'fog': fog,
        'items': items,
        'money': money,
        'flags': flags,
        'affinity': affinity,
        'languages': languages,
        'quests': {for (final e in quests.entries) e.key: e.value.toJson()},
        'guildPoints': guildPoints,
        'defeated': defeated,
        'knownRaces': knownRaces.toList(),
        'objective': objective,
        'playSeconds': playSeconds,
        'homeMap': homeMap,
        'homePoint': homePoint,
        'upgrades': upgrades,
        'bestiary': bestiary,
        'enchants': enchants,
        'pets': pets.toList(),
        'storage': storage,
        'pet': pet,
      };

  static Map<String, int> _ints(dynamic m) =>
      ((m as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt()));

  static GameState fromJson(Map<String, dynamic> j) {
    final chars = <String, CharacterSheet>{};
    ((j['characters'] as Map?) ?? const {}).forEach((k, v) {
      chars[k as String] = CharacterSheet.fromJson((v as Map).cast<String, dynamic>());
    });
    final qs = <String, QuestState>{};
    ((j['quests'] as Map?) ?? const {}).forEach((k, v) {
      qs[k as String] = QuestState.fromJson((v as Map).cast<String, dynamic>());
    });
    final s = GameState(
      heroName: j['heroName'] as String? ?? 'Герой',
      pastLife: j['pastLife'] as String? ?? '',
      day: (j['day'] as num?)?.toInt() ?? 0,
      clock: (j['clock'] as num?)?.toInt() ?? 480,
      chapter: (j['chapter'] as num?)?.toInt() ?? 0,
      mapId: j['mapId'] as String? ?? 'greyrat_house',
      x: (j['x'] as num?)?.toDouble() ?? 0,
      y: (j['y'] as num?)?.toDouble() ?? 0,
      facing: j['facing'] as String? ?? 'down',
      characters: chars,
      party: ((j['party'] as List?) ?? const ['hero']).cast<String>().toList(),
      reserve: ((j['reserve'] as List?) ?? const []).cast<String>().toList(),
      fog: {
        for (final e in ((j['fog'] as Map?) ?? const {}).entries)
          e.key as String: (e.value as List).map((v) => (v as num).toInt()).toList(),
      },
      items: _ints(j['items']),
      money: (j['money'] as num?)?.toInt() ?? 0,
      flags: _ints(j['flags']),
      affinity: _ints(j['affinity']),
      languages: _ints(j['languages']),
      quests: qs,
      guildPoints: (j['guildPoints'] as num?)?.toInt() ?? 0,
      defeated: _ints(j['defeated']),
      knownRaces: ((j['knownRaces'] as List?) ?? const ['human']).cast<String>().toSet(),
      objective: j['objective'] as String? ?? '',
      playSeconds: (j['playSeconds'] as num?)?.toInt() ?? 0,
      homeMap: j['homeMap'] as String? ?? 'greyrat_house',
      homePoint: j['homePoint'] as String? ?? 'hero_wake',
      upgrades: ((j['upgrades'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
      bestiary: ((j['bestiary'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
      enchants: ((j['enchants'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, v as String)),
      pets: ((j['pets'] as List?) ?? const []).cast<String>().toSet(),
      storage: ((j['storage'] as Map?) ?? const {}).map((k, v) => MapEntry(k as String, (v as num).toInt())),
      pet: j['pet'] as String?,
    );
    if (!s.characters.containsKey('hero')) {
      s.characters['hero'] = CharacterSheet(id: 'hero', name: s.heroName);
    }
    s.party.removeWhere((id) => !s.characters.containsKey(id));
    if (s.party.isEmpty) s.party.add('hero');
    return s;
  }
}
