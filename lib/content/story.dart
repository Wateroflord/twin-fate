/// Сюжетные события, магазины и общий список сцен.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';
import 'scenes_ch1.dart';
import 'scenes_ch2.dart';
import 'scenes_ch4.dart';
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
  // --- глава 4: поместье Бореас
  Beat('manor_invite', 'manor_invite', (s) =>
      s.chapter == 3 && s.flag('to_roa') && s.flag('guild_member') && s.mapId == 'roa_inn',
      onWake: true),
  Beat('rudeus_letter', 'rudeus_letter', (s) =>
      s.chapter == 3 && s.flag('stayed_buena') && s.day >= 2560 && s.mapId == 'greyrat_house',
      onWake: true),
  Beat('manor_arrival', 'manor_arrival', (s) => s.chapter == 3 && s.mapId == 'manor'),
  Beat('philip_plot', 'philip_plot', (s) =>
      s.chapter == 4 && s.flagValue('ghislaine_lessons') >= 1 && !s.flag('plot_done') && s.mapId == 'manor',
      onWake: true),
  Beat('ball_announce', 'ball_announce', (s) =>
      s.chapter == 4 &&
      s.flag('plot_done') &&
      s.flagValue('ghislaine_lessons') >= 3 &&
      s.flagValue('eris_time') >= 2 &&
      s.mapId == 'manor'),
  Beat('eris_birthday', 'eris_birthday', (s) =>
      s.chapter == 4 &&
      s.flag('ball_soon') &&
      s.flagValue('eris_time') >= 3 &&
      s.mapId == 'manor',
      onWake: true),
];

/// Подсказка, что делать, если цель неочевидна (показывается в журнале).
String storyHint(GameState s) {
  if (s.chapter == 3 && s.flag('to_roa') && !s.flag('guild_member')) {
    return 'Запишись в гильдию авантюристов, потом выспись в таверне — утром за тобой придут.';
  }
  if (s.chapter == 3 && s.flag('to_roa') && s.flag('guild_member') && !s.has('manor_pass')) {
    return 'Выспись в таверне «Сытый грифон» — утром кое-кто придёт.';
  }
  if (s.chapter == 3 && s.flag('stayed_buena') && !s.has('manor_pass')) {
    final left = 2560 - s.day;
    return left > 0 ? 'Живи в Буэне: помогай деревне, ходи в гильдию Роа. Через $left дн. придёт письмо.' : 'Выспись дома — утром придёт письмо.';
  }
  if (s.chapter == 4 && !s.flag('plot_done')) {
    return s.flagValue('ghislaine_lessons') < 1
        ? 'Возьми первый урок у Гислен (тренировочный двор в саду поместья).'
        : 'Выспись в поместье — утром Филипп позовёт тебя.';
  }
  if (s.chapter == 4 && !s.flag('ball_done')) {
    final g = s.flagValue('ghislaine_lessons');
    final e = s.flagValue('eris_time');
    final parts = <String>[];
    if (g < 3) parts.add('уроки Гислен: $g/3');
    if (e < (s.flag('ball_soon') ? 3 : 2)) parts.add('время с Эрис: $e/${s.flag('ball_soon') ? 3 : 2}');
    if (s.flag('ball_soon') && !(s.has('ribbon') || s.has('toy_sword') || s.has('poem_book'))) parts.add('подарок с рынка Роа');
    if (parts.isNotEmpty) return 'До следующего события: ${parts.join(', ')}. Уроки — раз в день, после сна.';
    return 'Выспись в поместье — утром что-то случится.';
  }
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
    'potion', 'mana_water', 'antidote', 'honey', 'meat', 'short_sword', 'iron_sword', 'apprentice_staff', 'mage_staff',
    'leather', 'robe', 'chain', 'mana_ring', 'book_beast', 'book_races', 'ribbon', 'toy_sword', 'poem_book', 'rod',
  ]),
  'roa_smith': ShopDef('roa_smith', 'Кузница Грета', ['pickaxe', 'short_sword', 'iron_sword', 'rapier', 'leather', 'chain']),
};

final Map<String, Scene> allScenes = {
  for (final s in [...ch1Scenes, ...ch2Scenes, ...ch4Scenes, ...worldScenes]) s.id: s,
};
