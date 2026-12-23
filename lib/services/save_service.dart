/// Сейвы на телефоне: автосейв + 3 слота, настройки.
///
/// Файлы лежат в папке приложения (getApplicationDocumentsDirectory()/saves).
/// Android не трогает её при обновлении поверх (тот же ключ подписи) — сейвы остаются.
/// Запись атомарная: сначала во временный файл, старая версия — в .bak.
library;

import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../core/save_codec.dart';

const List<String> saveSlots = ['auto', 'slot1', 'slot2', 'slot3'];

String slotTitle(String slot) => switch (slot) {
      'auto' => 'Автосейв',
      'slot1' => 'Слот 1',
      'slot2' => 'Слот 2',
      'slot3' => 'Слот 3',
      _ => slot,
    };

class SlotInfo {
  SlotInfo(this.slot, this.summary, {this.broken = false});
  final String slot;
  final SaveSummary? summary;
  final bool broken;
  bool get empty => summary == null && !broken;
}

class Settings {
  Settings({
    this.devMenu = true,
    this.joystickScale = 1.0,
    this.textScale = 1.0,
    this.musicVolume = 0.6,
    this.sfxVolume = 0.8,
    this.screenShake = true,
    this.weather = true,
    this.timing = true,
    this.minimap = true,
    this.tips = true,
    this.battleSpeed = 1,
    this.voices = true,
    this.typewriter = true,
    this.textSpeed = 1,
    this.difficulty = 1,
    this.seenNews = 0,
    this.vibration = true,
    this.floatStick = true,
    this.tapWalk = true,
    this.cameraZoom = 1,
  });
  bool devMenu;
  double joystickScale;
  double textScale;
  double musicVolume;
  double sfxVolume;
  bool screenShake;
  bool weather;

  /// Точные нажатия в бою (кольцо вокруг цели). Работают на скорости ×1 и без «Авто».
  bool timing;
  bool minimap;
  bool tips;

  /// Скорость показа хода в бою: 1, 2 или 3 (на ×3 раунды идут сами, без «Дальше»).
  int battleSpeed;
  bool get fastBattle => battleSpeed > 1;

  /// «Голоса» персонажей — звук, пока печатается реплика.
  bool voices;

  /// Реплики печатаются по буквам (выкл. — сразу целиком).
  bool typewriter;

  /// Скорость печати: 0 — медленно, 1 — обычно, 2 — быстро.
  int textSpeed;

  /// Сложность боёв: 0 — лёгкая, 1 — обычная, 2 — сложная.
  int difficulty;

  /// Номер сборки, для которой уже открывали «Что нового».
  int seenNews;

  /// Лёгкая вибрация с ударами и находками.
  bool vibration;

  /// Джойстик появляется там, где потянул палец (иначе — только в углу).
  bool floatStick;

  /// Нажал на землю или человека — герой идёт туда сам.
  bool tapWalk;

  /// Камера в мире: 0 — дальше, 1 — обычно, 2 — ближе.
  int cameraZoom;

  Map<String, dynamic> toJson() => {
        'devMenu': devMenu,
        'joystickScale': joystickScale,
        'textScale': textScale,
        'musicVolume': musicVolume,
        'sfxVolume': sfxVolume,
        'screenShake': screenShake,
        'weather': weather,
        'timing': timing,
        'minimap': minimap,
        'tips': tips,
        'battleSpeed': battleSpeed,
        'voices': voices,
        'typewriter': typewriter,
        'textSpeed': textSpeed,
        'difficulty': difficulty,
        'seenNews': seenNews,
        'vibration': vibration,
        'floatStick': floatStick,
        'tapWalk': tapWalk,
        'cameraZoom': cameraZoom,
      };

  static Settings fromJson(Map<String, dynamic> j) => Settings(
        devMenu: j['devMenu'] as bool? ?? true,
        joystickScale: (j['joystickScale'] as num?)?.toDouble() ?? 1.0,
        textScale: (j['textScale'] as num?)?.toDouble() ?? 1.0,
        musicVolume: (j['musicVolume'] as num?)?.toDouble() ?? 0.6,
        sfxVolume: (j['sfxVolume'] as num?)?.toDouble() ?? 0.8,
        screenShake: j['screenShake'] as bool? ?? true,
        weather: j['weather'] as bool? ?? true,
        timing: j['timing'] as bool? ?? true,
        minimap: j['minimap'] as bool? ?? true,
        tips: j['tips'] as bool? ?? true,
        // старые настройки: «быстрые бои» = ×2
        battleSpeed: ((j['battleSpeed'] as num?)?.toInt() ?? ((j['fastBattle'] as bool? ?? false) ? 2 : 1)).clamp(1, 3),
        voices: j['voices'] as bool? ?? true,
        typewriter: j['typewriter'] as bool? ?? true,
        textSpeed: (j['textSpeed'] as num?)?.toInt() ?? 1,
        difficulty: ((j['difficulty'] as num?)?.toInt() ?? 1).clamp(0, 2),
        seenNews: (j['seenNews'] as num?)?.toInt() ?? 0,
        vibration: j['vibration'] as bool? ?? true,
        floatStick: j['floatStick'] as bool? ?? true,
        tapWalk: j['tapWalk'] as bool? ?? true,
        cameraZoom: ((j['cameraZoom'] as num?)?.toInt() ?? 1).clamp(0, 2),
      );
}

class SaveService {
  Directory? _dir;
  Future<void> _chain = Future.value();

  Future<Directory> get dir async {
    if (_dir != null) return _dir!;
    final base = await getApplicationDocumentsDirectory();
    final d = Directory('${base.path}${Platform.pathSeparator}saves');
    if (!await d.exists()) await d.create(recursive: true);
    return _dir = d;
  }

  Future<File> _file(String name) async => File('${(await dir).path}${Platform.pathSeparator}$name');

  /// Записи идут строго по очереди, чтобы автосейв не перебил ручной.
  Future<void> write(String slot, String json) {
    final f = _chain.then((_) => _write(slot, json));
    _chain = f.catchError((_) {});
    return f;
  }

  Future<void> _write(String slot, String json) async {
    final target = await _file('$slot.json');
    final tmp = await _file('$slot.json.tmp');
    final bak = await _file('$slot.json.bak');
    await tmp.writeAsString(json, flush: true);
    if (await target.exists()) {
      if (await bak.exists()) await bak.delete();
      await target.rename(bak.path);
    }
    await tmp.rename(target.path);
  }

  /// Читает сейв; если основной файл битый — берёт резервную копию.
  Future<String?> read(String slot) async {
    for (final name in ['$slot.json', '$slot.json.bak']) {
      final f = await _file(name);
      if (!await f.exists()) continue;
      try {
        final text = await f.readAsString();
        decodeSave(text);
        return text;
      } catch (_) {
        continue;
      }
    }
    return null;
  }

  Future<void> delete(String slot) async {
    for (final name in ['$slot.json', '$slot.json.bak', '$slot.json.tmp']) {
      final f = await _file(name);
      if (await f.exists()) await f.delete();
    }
  }

  Future<List<SlotInfo>> list() async {
    final out = <SlotInfo>[];
    for (final slot in saveSlots) {
      final f = await _file('$slot.json');
      if (!await f.exists()) {
        final b = await _file('$slot.json.bak');
        if (!await b.exists()) {
          out.add(SlotInfo(slot, null));
          continue;
        }
      }
      final text = await read(slot);
      final summary = text == null ? null : decodeSummary(text);
      out.add(SlotInfo(slot, summary, broken: summary == null));
    }
    return out;
  }

  Future<bool> hasAnySave() async => (await list()).any((s) => s.summary != null);

  Future<SlotInfo?> latest() async {
    SlotInfo? best;
    for (final s in await list()) {
      if (s.summary == null) continue;
      if (best == null || s.summary!.savedAt.isAfter(best.summary!.savedAt)) best = s;
    }
    return best;
  }

  Future<Settings> loadSettings() async {
    try {
      final f = await _file('settings.json');
      if (await f.exists()) return Settings.fromJson((jsonDecode(await f.readAsString()) as Map).cast<String, dynamic>());
    } catch (_) {}
    return Settings();
  }

  Future<void> saveSettings(Settings s) async {
    final f = await _file('settings.json');
    await f.writeAsString(jsonEncode(s.toJson()), flush: true);
  }
}
