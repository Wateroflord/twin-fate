/// Сюжетные события, магазины и общий список сцен.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';
import 'scenes_ch1.dart';
import 'scenes_ch2.dart';
import 'scenes_world.dart';

/// Сюжетное событие: срабатывает один раз, когда выполнено условие.
/// Проверяется после пробуждения, входа на карту, конца сцены и боя.
class Beat {
  const Beat(this.id, this.scene, this.when, {this.onWake = false});
  final String id;
  final String scene;
  final Cond when;

  /// Только утром после сна.
  final bool onWake;
}

final List<Beat> beats = [
  Beat('lilia', 'lilia_scandal', (s) =>
      s.chapter == 2 && s.flag('met_sylphie') && s.flagValue('paul_lessons') >= 2 && s.mapId == 'greyrat_house',
      onWake: true),
  Beat('births', 'births', (s) =>
      s.chapter == 2 && s.flag('lilia_done') && s.mapId == 'greyrat_house',
      onWake: true),
  Beat('roa_plan', 'roa_plan', (s) =>
      s.chapter == 2 &&
      s.flag('sisters_born') &&
      s.flagValue('paul_lessons') >= 4 &&
      s.flagValue('sylphie_plays') >= 2 &&
      s.mapId == 'greyrat_house',
      onWake: true),
];

/// Подсказка, что делать, если цель неочевидна (показывается в журнале).
String storyHint(GameState s) {
  if (s.chapter == 2 && s.flag('sisters_born')) {
    final lessons = s.flagValue('paul_lessons');
    final plays = s.flagValue('sylphie_plays');
    final parts = <String>[];
    if (lessons < 4) parts.add('уроки Пола: $lessons/4');
    if (plays < 2) parts.add('игры с Сильфи: $plays/2');
    if (parts.isNotEmpty) return 'До следующего события: ${parts.join(', ')}.';
    return 'Поспи дома — утром что-то случится.';
  }
  if (s.chapter == 2 && s.flag('met_sylphie') && !s.flag('lilia_done')) {
    final lessons = s.flagValue('paul_lessons');
    if (lessons < 2) return 'До следующего события: уроки Пола $lessons/2.';
    return 'Поспи дома — утром что-то случится.';
  }
  return '';
}

class ShopDef {
  const ShopDef(this.id, this.title, this.items);
  final String id;
  final String title;
  final List<String> items;
}

const Map<String, ShopDef> shops = {
  'buena_store': ShopDef('buena_store', 'Лавка Анны',
      ['bread', 'herb', 'antidote', 'honey', 'wood_sword', 'cloth', 'charm']),
  'road_merchant': ShopDef('road_merchant', 'Походный торговец',
      ['potion', 'mana_water', 'antidote', 'short_sword', 'leather', 'book_races']),
  'roa_market': ShopDef('roa_market', 'Рынок Роа', [
    'potion', 'mana_water', 'antidote', 'honey', 'short_sword', 'iron_sword', 'apprentice_staff', 'mage_staff',
    'leather', 'robe', 'chain', 'mana_ring', 'book_beast', 'book_races',
  ]),
};

final Map<String, Scene> allScenes = {
  for (final s in [...ch1Scenes, ...ch2Scenes, ...worldScenes]) s.id: s,
};
