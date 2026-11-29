/// Формат сейва и перенос старых сейвов на новую версию игры.
///
/// Правило: при изменении формата увеличь [saveFormat] и допиши шаг в [migrate].
/// Старые сейвы тогда открываются в новой версии, ничего не теряется.
library;

import 'dart:convert';

import 'game_state.dart';

const int saveFormat = 1;
const String exportPrefix = 'TWINFATE1:';

class SaveSummary {
  SaveSummary({
    required this.name,
    required this.age,
    required this.chapter,
    required this.place,
    required this.playSeconds,
    required this.savedAt,
    required this.level,
  });

  final String name;
  final String age;
  final int chapter;
  final String place;
  final int playSeconds;
  final DateTime savedAt;
  final int level;

  Map<String, dynamic> toJson() => {
        'name': name,
        'age': age,
        'chapter': chapter,
        'place': place,
        'playSeconds': playSeconds,
        'savedAt': savedAt.toIso8601String(),
        'level': level,
      };

  static SaveSummary fromJson(Map<String, dynamic> j) => SaveSummary(
        name: j['name'] as String? ?? '?',
        age: j['age'] as String? ?? '',
        chapter: (j['chapter'] as num?)?.toInt() ?? 0,
        place: j['place'] as String? ?? '',
        playSeconds: (j['playSeconds'] as num?)?.toInt() ?? 0,
        savedAt: DateTime.tryParse(j['savedAt'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
        level: (j['level'] as num?)?.toInt() ?? 1,
      );
}

class SaveException implements Exception {
  SaveException(this.message);
  final String message;
  @override
  String toString() => message;
}

String encodeSave(GameState s, {required String place, int build = 0}) {
  final summary = SaveSummary(
    name: s.heroName,
    age: s.ageText,
    chapter: s.chapter,
    place: place,
    playSeconds: s.playSeconds,
    savedAt: DateTime.now(),
    level: s.hero.level,
  );
  return const JsonEncoder.withIndent(' ').convert({
    'format': saveFormat,
    'build': build,
    'summary': summary.toJson(),
    'state': s.toJson(),
  });
}

Map<String, dynamic> _parse(String text) {
  final raw = jsonDecode(text);
  if (raw is! Map) throw SaveException('Файл сейва повреждён');
  return raw.cast<String, dynamic>();
}

/// Приводит сейв любой старой версии к текущему формату.
Map<String, dynamic> migrate(Map<String, dynamic> save) {
  var format = (save['format'] as num?)?.toInt() ?? 0;
  if (format > saveFormat) {
    throw SaveException('Сейв из более новой версии игры. Обнови игру.');
  }
  if (format == 0) {
    // Формат 0 — черновой: состояние лежало прямо в корне.
    save = {
      'format': 1,
      'summary': save['summary'] ?? {},
      'state': save['state'] ?? save,
    };
    format = 1;
  }
  // Сюда добавлять шаги: if (format == 1) { ...; format = 2; }
  save['format'] = format;
  return save;
}

GameState decodeSave(String text) {
  final save = migrate(_parse(text));
  final state = save['state'];
  if (state is! Map) throw SaveException('В сейве нет данных игры');
  return GameState.fromJson(state.cast<String, dynamic>());
}

SaveSummary? decodeSummary(String text) {
  try {
    final save = migrate(_parse(text));
    return SaveSummary.fromJson(((save['summary'] as Map?) ?? const {}).cast<String, dynamic>());
  } catch (_) {
    return null;
  }
}

/// Сейв одной строкой — чтобы скопировать в буфер и перенести на другой телефон.
String exportSave(String saveText) => exportPrefix + base64Encode(utf8.encode(saveText));

String importSave(String text) {
  final t = text.trim();
  if (!t.startsWith(exportPrefix)) {
    if (t.startsWith('{')) {
      decodeSave(t);
      return t;
    }
    throw SaveException('Это не сейв Twin Fate');
  }
  final json = utf8.decode(base64Decode(t.substring(exportPrefix.length)));
  decodeSave(json);
  return json;
}
