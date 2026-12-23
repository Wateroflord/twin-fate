/// Сюжетные события, магазины и общий список сцен.
library;

import 'homes.dart';
import '../core/dialogue.dart';
import '../core/game_state.dart';
import 'scenes_ch1.dart';
import 'scenes_ch2.dart';
import 'scenes_ch4.dart';
import 'scenes_ch5.dart';
import 'scenes_ch6.dart';
import 'scenes_ch7.dart';
import 'scenes_ch8.dart';
import 'scenes_ch9.dart';
import 'scenes_ch10.dart';
import 'scenes_ranoa_year.dart';
import 'scenes_ch11.dart';
import 'scenes_ch12.dart';
import 'scenes_ch13.dart';
import 'scenes_ch14.dart';
import 'scenes_ch15.dart';
import 'side_quests15.dart';
import 'scenes_ch16.dart';
import 'epilogue.dart';
import 'abyss.dart';
import 'scenes_early.dart';
import 'scenes_home.dart';
import 'classes.dart';
import 'personal_quests.dart';
import 'home_rooms.dart';
import 'interludes.dart';
import 'legends.dart';
import 'scenes_tower.dart';
import 'scenes_party.dart';
import 'scenes_side.dart';
import 'scenes_systems.dart';
import 'scenes_world.dart';
import 'scenes_yolka.dart';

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
  // праздник из прошлой жизни (scenes_yolka)
  Beat('yolka_first', 'yolka_first', (s) =>
      s.chapter == 2 && s.flag('sisters_born') && s.season == 3 && s.party.contains('rudeus') && s.mapId == 'greyrat_house',
      onWake: true),
  Beat('yolka_waste', 'yolka_waste', (s) =>
      s.chapter == 5 &&
      s.flag('yolka_first') &&
      s.flag('party_named') &&
      deadEndQuests(s) >= 1 &&
      s.party.contains('ruijerd') &&
      s.party.contains('eris') &&
      s.mapId == 'rik_inn',
      onWake: true),
  Beat('yolka_north', 'yolka_north', (s) =>
      s.chapter == 9 && s.flag('yolka_first') && s.flag('arrow_met') && s.mapId == 'rosen_inn',
      onWake: true),
  Beat('yolka_dorm', 'yolka_dorm', (s) =>
      s.chapter == 10 &&
      s.flag('yolka_first') &&
      s.flag('zanoba_joined') &&
      s.flag('fitz_met') &&
      !s.flag('fitz_revealed') &&
      s.mapId == 'dorm',
      onWake: true),
  Beat('yolka_star11', 'yolka_star11', (s) =>
      s.chapter == 11 && s.flag('yolka_first') && s.party.contains('paul') && !s.flag('hydra_done') && s.mapId == 'lab_hydra'),
  Beat('roa_plan', 'roa_plan', (s) =>
      s.chapter == 2 &&
      s.flag('sisters_born') &&
      s.flagValue('paul_lessons') >= 4 &&
      s.flag('first_hunt') &&
      s.flagValue('sylphie_plays') >= 2 &&
      s.mapId == 'greyrat_house',
      onWake: true),
  // --- глава 4: поместье Бореас
  Beat('manor_invite', 'manor_invite', (s) =>
      s.chapter == 3 && s.flag('to_roa') && s.flag('guild_member') && roaReady(s) && s.mapId == 'roa_inn',
      onWake: true),
  Beat('rudeus_letter', 'rudeus_letter', (s) =>
      s.chapter == 3 && s.flag('stayed_buena') && s.day >= buenaLetterDay(s) && s.mapId == 'greyrat_house',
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
  // --- глава 5: катастрофа и Демонический континент
  Beat('calamity', 'calamity', (s) =>
      s.chapter == 4 && s.flag('ch4_done') && s.day >= s.flagValue('ball_day') + 2 && s.mapId == 'manor',
      onWake: true),
  Beat('rik_arrival', 'rik_arrival', (s) => s.chapter == 5 && s.mapId == 'rikarisu'),
  Beat('ch5_end', 'ch5_end', (s) =>
      s.chapter == 5 &&
      s.defeated.containsKey('r_guardian') &&
      s.flag('talked_lost_kid') &&
      deadEndQuests(s) >= 3 &&
      s.mapId == 'rik_inn',
      onWake: true),
  // --- глава 6: Ветряной порт
  Beat('desert_start', 'desert_start', (s) => s.chapter == 5 && s.flag('ch5_done') && s.mapId == 'desert'),
  Beat('port_arrival', 'port_arrival', (s) => s.chapter == 6 && s.mapId == 'wind_port'),
  Beat('voyage_start', 'voyage_start', (s) => s.chapter == 6 && s.mapId == 'ship'),
  // --- глава 7: Миллис
  Beat('zant_arrival', 'zant_arrival', (s) => s.chapter == 6 && s.flag('ch6_done') && s.mapId == 'zant'),
  Beat('forest_enter', 'forest_enter', (s) => s.chapter == 7 && s.mapId == 'great_forest'),
  Beat('jail_wake', 'jail_wake', (s) => s.chapter == 7 && s.flag('jailed') && s.mapId == 'doldia_jail'),
  Beat('doldia_welcome', 'doldia_welcome', (s) => s.chapter == 7 && s.flag('doldia_ok') && s.mapId == 'doldia'),
  Beat('beast_stolen', 'beast_stolen', (s) =>
      s.chapter == 7 &&
      s.flag('doldia_welcomed') &&
      s.day >= s.flagValue('doldia_day') + rainyDays &&
      s.mapId == 'doldia',
      onWake: true),
  Beat('den_enter', 'den_enter', (s) => s.chapter == 7 && s.mapId == 'slaver_den'),
  Beat('beast_returned', 'beast_returned', (s) => s.chapter == 7 && s.flag('beast_saved') && s.mapId == 'doldia'),
  Beat('millis_arrival', 'millis_arrival', (s) => s.chapter == 7 && s.mapId == 'millishion'),
  // --- глава 8: Красная Челюсть
  Beat('ch8_start', 'ch8_start', (s) => s.chapter == 7 && s.flag('ch7_done') && s.mapId == 'red_jaw'),
  Beat('fittoa_arrival', 'fittoa_arrival', (s) => s.chapter == 8 && s.mapId == 'fittoa_ruins'),
  // --- глава 9: север
  Beat('ch9_start', 'ch9_start', (s) => s.chapter == 8 && s.flag('ch8_done') && s.mapId == 'north_road'),
  Beat('rosen_arrival', 'rosen_arrival', (s) => s.chapter == 9 && s.mapId == 'rosenberg'),
  Beat('ice_cave_enter', 'ice_cave_enter', (s) => s.chapter == 9 && s.mapId == 'ice_cave'),
  Beat('ranoa_letter', 'ranoa_letter', (s) => s.chapter == 9 && s.flag('ice_spirit_done') && s.mapId == 'rosen_inn',
      onWake: true),
  // --- глава 10: Раноа
  Beat('ch10_start', 'ch10_start', (s) => s.chapter == 9 && s.flag('ch9_done') && s.mapId == 'sharia'),
  Beat('fitz_meet', 'fitz_meet', (s) => s.chapter == 10 && s.flag('enrolled') && s.mapId == 'dorm'),
  Beat('fitz_reveal', 'fitz_reveal', (s) => s.chapter == 10 && revealReady(s) && s.mapId == 'dorm', onWake: true),
  Beat('rapan_arrival', 'rapan_arrival', (s) => s.chapter == 11 && s.mapId == 'rapan'),
  Beat('lab_enter', 'lab_enter', (s) => s.chapter == 11 && s.mapId == 'lab_f1'),
  Beat('ch12_start', 'ch12_start', (s) => s.chapter == 11 && s.flag('ch11_done') && s.mapId == 'sharia'),
  Beat('ch12_end', 'ch12_end', (s) => s.chapter == 12 && ch12Ready(s) && s.mapId == 'family_home', onWake: true),
  Beat('ch13_start', 'ch13_start',
      (s) => s.chapter == 12 && s.flag('ch12_done') && s.mapId == 'family_home' && s.day > s.flagValue('ch12_end_day'),
      onWake: true),
  // --- глава 14: Асура
  Beat('ch14_start', 'ch14_start',
      (s) => s.chapter == 13 && s.flag('ch13_done') && s.mapId == 'family_home' && s.day > s.flagValue('ch13_done_day'),
      onWake: true),
  Beat('sky_arrival', 'sky_arrival', (s) => s.chapter == 14 && s.mapId == 'sky_fortress'),
  Beat('asura_arrival', 'asura_arrival', (s) => s.chapter == 14 && s.flag('asura_departed') && s.mapId == 'asura_road'),
  Beat('ars_arrival', 'ars_arrival', (s) => s.chapter == 14 && s.mapId == 'ars'),
  Beat('ch15_start', 'ch15_start',
      (s) => s.chapter == 14 && s.flag('ch14_done') && s.mapId == 'family_home' && s.day > s.flagValue('ch14_done_day') + 1,
      onWake: true),
  Beat('rikarisu15', 'rikarisu15', (s) => s.chapter == 15 && s.flag('orsted15_done') && s.mapId == 'rikarisu'),
  Beat('necross_arrival', 'necross_arrival', (s) => s.chapter == 15 && s.mapId == 'necross'),
  Beat('stone_arrival', 'stone_arrival', (s) => s.chapter == 15 && s.mapId == 'stone_forest'),
  Beat('ch16_start', 'ch16_start',
      (s) => s.chapter == 15 && s.flag('ch15_done') && s.mapId == 'family_home' && s.day > s.flagValue('ch15_done_day'),
      onWake: true),
  Beat('irel_arrival', 'irel_arrival', (s) => s.chapter == 16 && s.mapId == 'irel'),
  Beat('badi_feast', 'badi_feast', (s) => pqStage(s, 'badigadi') == 2 && s.mapId == 'rikarisu' && withUs(s, 'badigadi')),
  Beat('atofe_trophy', 'atofe_trophy',
      (s) => pqStage(s, 'atofe') == 2 && (s.mapId == 'necross' || s.mapId == 'necross_hall') && withUs(s, 'atofe')),
  Beat('epilogue', 'epilogue',
      (s) => s.chapter == 16 && s.flag('ch16_done') && s.mapId == 'family_home' && s.day > s.flagValue('ch16_done_day'),
      onWake: true),
  // отголоски ранних историй
  Beat('mia_letter', 'mia_letter',
      (s) => s.chapter == 10 && s.flag('mia_saved') && s.flag('linia_beaten') && s.mapId == 'sharia'),
  Beat('paul_letter', 'paul_letter',
      (s) => s.chapter == 10 && s.flag('ch10_done') && ranoaYearDone(s) >= 3 && s.mapId == 'dorm',
      onWake: true),
  // ёлка дома — последней: сюжетные утра важнее
  Beat('yolka_home', 'yolka_home', (s) =>
      s.chapter >= 12 && s.flag('house_cleared') && (s.chapter == 12 || s.season == 3) && s.mapId == 'family_home',
      onWake: true),
];

/// Подсказка, что делать, если цель неочевидна (показывается в журнале).
String storyHint(GameState s) {
  if (s.chapter == 3 && s.flag('to_roa') && !s.flag('guild_member')) {
    return 'Запишись в гильдию авантюристов — большой дом у площади Роа.';
  }
  if (s.chapter == 3 && s.flag('to_roa') && s.flag('guild_member') && !s.has('manor_pass')) {
    if (!roaReady(s)) {
      return 'Сделай себе имя в гильдии: выполни 2 задания с доски (${roaGuildDone(s)}/2). Шкуры, травы и кролики — в лесу и на дороге.';
    }
    return 'О братьях Грейрат уже говорят. Выспись в таверне «Сытый грифон» — утром кое-кто придёт.';
  }
  if (s.chapter == 3 && s.flag('stayed_buena') && !s.has('manor_pass')) {
    final left = buenaLetterDay(s) - s.day;
    return left > 0 ? 'Живи в Буэне: помогай деревне, ходи в гильдию Роа. Через $left дн. придёт письмо.' : 'Выспись дома — утром придёт письмо.';
  }
  if (s.chapter == 4 && !s.flag('plot_done')) {
    return s.flagValue('ghislaine_lessons') < 1
        ? 'Возьми первый урок у Гислен (тренировочный двор в саду поместья).'
        : 'Выспись в поместье — утром Филипп позовёт тебя.';
  }
  if (s.chapter == 4 && s.flag('ch4_done')) {
    return 'Выспись в поместье пару раз… Над Фиттоа всё ярче горит странный свет.';
  }
  if (s.chapter == 5 && !s.flag('met_ruijerd')) return 'Осмотрись в пустоши — к востоку от места, где вы очнулись.';
  if (s.chapter == 5 && !s.flag('rik_ok')) return 'Иди на восток по тропе, в город Рикарис.';
  if (s.chapter == 5 && !s.flag('party_named')) return 'Запишись в гильдию Рикариса — большой дом на севере города.';
  if (s.chapter == 5 && !s.flag('ch5_done')) {
    final parts = <String>[];
    final q = deadEndQuests(s);
    if (q < 3) parts.add('задания гильдии Рикариса: $q/3');
    if (!s.flag('talked_lost_kid')) parts.add('найти маму малыша Пипа');
    if (!s.defeated.containsKey('r_guardian')) parts.add('страж руин супердов (север пустоши)');
    if (parts.isNotEmpty) return 'До конца главы: ${parts.join(', ')}.';
    return 'Выспись в таверне Рикариса.';
  }
  if (s.chapter == 6 && !s.flag('port_ok')) return 'Иди на восток через пустыню — в Ветряной порт.';
  if (s.chapter == 6 && !s.flag('voyage')) {
    final parts = <String>[
      if (!s.flag('customs_bribed') && !s.flag('customs_letter') && !s.flag('passage_smuggle'))
        'договорись о проезде Руйерда: таможня (дом в центре) или склад у западной стены',
      if (!s.flag('kishirika_done')) 'странная девочка в плаще на рынке хочет есть',
    ];
    if (parts.isEmpty) return 'Иди по длинному пирсу на корабль.';
    return parts.join('; ');
  }
  if (s.chapter == 6 && !s.flag('ch6_done')) return 'Пройди на нос корабля.';
  if (s.chapter == 6 && s.flag('ch6_done')) return 'Поговори с капитаном у штурвала — он высадит вас в порту Зант.';
  if (s.chapter == 7 && !s.flag('doldia_ok')) {
    return s.mapId == 'zant' || s.mapId == 'zant_inn'
        ? 'Выходи через северные ворота Занта в Великий лес.'
        : 'В Великом лесу проверь поляну к западу от тропы, за рекой.';
  }
  if (s.chapter == 7 && !s.flag('beast_stolen')) {
    final left = s.flagValue('doldia_day') + rainyDays - s.day;
    return left > 0
        ? 'Сезон дождей: помоги Гюэсу и Минитоне, потренируйся, отдохни (ещё $left дн.). Спать — у костра в деревне.'
        : 'Выспись у костра в деревне Дольдиа.';
  }
  if (s.chapter == 7 && !s.flag('beast_saved')) return 'Восточная тропа из деревни — к логову работорговцев. Спаси детей и Святого Зверя.';
  if (s.chapter == 7 && !s.flag('doldia_done')) return 'Вернись со Святым Зверем в деревню Дольдиа.';
  if (s.chapter == 7 && !s.flag('paul_lead')) return 'Через северную тропу Дольдиа — в Миллишион. Там найди доску объявлений у гильдии.';
  if (s.chapter == 7 && !s.flag('ch7_done')) return 'Таверна «Белый олень» к западу от площади. Поговори с Полом.';
  if (s.chapter == 7 && s.flag('ch7_done')) return 'Северные ворота Миллишиона (справа вверху) — дорога в Королевство Драконов и домой.';
  if (s.chapter == 8 && !s.flag('orsted_met')) return 'Иди по ущелью Красной Челюсти на север.';
  if (s.chapter == 8 && !s.flag('ruijerd_left')) return 'Граница Асуры — в самом верху ущелья.';
  if (s.chapter == 8 && !s.flag('heard_sauros')) return 'Лагерь беженцев Фиттоа: большой шатёр в центре, управляющий Альфонс.';
  if (s.chapter == 8 && s.flag('ch8_done')) return 'Северная дорога из лагеря Фиттоа ведёт в Басерант (глава 9).';
  if (s.chapter == 9 && !s.flag('rosen_ok')) return 'Иди по северной дороге до города Розенберг.';
  if (s.chapter == 9 && !s.flag('arrow_met')) return 'Гильдия Розенберга: поговори с регистратором и Сюзанной.';
  if (s.chapter == 9 && !s.flag('wolf_den_done')) return 'Волчье логово — на западе северной дороги, у замёрзшей реки.';
  if (s.chapter == 9 && !s.flag('ice_spirit_done')) return 'Ледяная пещера — на востоке северной дороги. Дух в дальнем зале.';
  if (s.chapter == 9 && !s.flag('ch9_done')) return 'Выспись в таверне «Тёплая печь» в Розенберге.';
  if (s.chapter == 9 && s.flag('ch9_done')) return 'Дорога в Раноа — западный выезд из Розенберга (глава 10).';
  if (s.chapter == 10 && !s.flag('enrolled')) return 'Джинас — в главном корпусе университета, в кабинете справа.';
  if (s.chapter == 10 && !s.flag('fitz_met')) return 'Общежитие — восточный корпус кампуса.';
  if (s.chapter == 10 && s.flag('ch10_done')) return ranoaYearHint(s) ?? '';
  if (s.chapter == 13 && !s.flag('ch13_done')) {
    if (!s.flag('armor_idea')) return 'Подвал дома: Заноба и Клифф ждут в мастерской.';
    if (!s.flag('armor_done')) return 'Мастерская в подвале: собери доспех (3 осколка манатита или деньги на камни).';
    if (!s.flag('orsted13_done')) {
      return 'Поляна в лесу за восточными воротами Шарии. Бой не выиграть — нужно продержаться 6 раундов: защита, лечение, доспех.';
    }
    if (!s.flag('o_task1')) return 'Домик Орстеда в лесу за восточными воротами: возьми задание.';
    if (!s.flag('o_task1_won')) return 'Торговец амулетами у рынка Шарии — подойди после 20:00.';
    if (!s.flag('o_task1_done')) return 'Отнеси записку апостола Орстеду.';
    if (!s.flag('o_task2')) return 'Орстед ждёт в домике: следующее задание.';
    if (!s.flag('o_task2_won')) return 'Голем на поляне в лесу: разбей его в доспехе.';
    if (!s.flag('o_task2_done')) return 'Доложи Орстеду о големе.';
    if (!s.flag('o_task3')) return 'Орстед ждёт в домике: последнее задание.';
    if (!s.flag('o_task3_done')) return 'Отнеси письмо Ариэль — она на кампусе университета.';
    return 'Вернись к Орстеду в его домик.';
  }
  if (s.chapter == 15 && s.flag('ch15_done')) return 'Ночуй дома в Шарии — утром начнётся финал (глава 16).';
  if (s.chapter == 16 && s.flag('epilogue_done')) return 'Игра пройдена! Мир открыт: поездки, легенды, Зал воспоминаний.';
  if (s.chapter == 16 && s.flag('ch16_done')) return 'Ночуй дома в Шарии — начнётся эпилог.';
  if (s.chapter == 16) {
    if (!s.flag('orsted16_done')) return 'Домик Орстеда — в лесу за восточными воротами Шарии.';
    if (!s.flag('sandor_joined')) {
      return s.mapId == 'irel' ? 'Сандор — старик на площади Иреля, у перекрёстка.' : 'Круг у домика Орстеда ведёт в Ирель.';
    }
    if (!s.flag('superd_met')) return 'Восточные ворота Иреля → лес. Деревня супердов — на северо-востоке леса.';
    if (!s.flag('sokas_quest')) return 'Старейшина супердов — в центре деревни.';
    if (!s.flag('superd_cured')) {
      if (sokasFound(s) >= 3) return 'Отнеси траву сокас старейшине супердов.';
      return 'Пещера Сокаса: тропа на юг от деревни. Травы ${sokasFound(s)}/3; третья — в логове королевы пауков.';
    }
    return 'Дозорный суперд у западного края деревни: армия Бихейрила.';
  }
  if (s.chapter == 14 && s.flag('ch14_done')) return 'Через пару дней дома в Шарии придут вести (глава 15): ночуй дома.';
  if (s.chapter == 15 && !s.flag('ch15_done')) {
    if (!s.flag('orsted15_done')) return 'Домик Орстеда — в лесу за восточными воротами Шарии.';
    if (!s.mapId.startsWith('rik') && !s.flag('kishirika15_done') && s.mapId != 'necross' && s.mapId != 'stone_forest') {
      return 'Каменный круг у домика Орстеда ведёт в Рикарис.';
    }
    if (!s.flag('kishirika15_done')) return 'Кисирика — на базаре в центре Рикариса. Еда её задобрит (не обязательно).';
    if (!s.flag('atofe_ally') || !s.flag('ruijerd15_done')) {
      final parts = <String>[
        if (!s.flag('necross_gate_done')) 'Некросс: ворота охраняют чёрные рыцари',
        if (s.flag('necross_gate_done') && !s.flag('atofe_ally'))
          'Атофе в тронном зале: сломай ей стойку и добей, пока пробита — иначе она встаёт',
        if (!s.flag('stone_raid_done')) 'Каменный лес: деревня на северо-востоке, старейшина',
        if (s.flag('stone_raid_done') && !s.flag('ruijerd15_done')) 'Руйерд у деревни в Каменном лесу',
      ];
      return '${parts.join('; ')}. Возница Гроб — у западных ворот Рикариса.';
    }
    return 'Таверна «Каменный котёл» в Рикарисе (восточнее центра).';
  }
  if (s.chapter == 12 && s.flag('ch12_done')) return 'Выспись дома — утром начнётся глава 13.';
  if (s.chapter == 11 && s.flag('ch11_done')) return 'Домой, в Шарию: круг в руинах Лапана ведёт в библиотеку университета.';
  if (s.chapter == 12 && !s.flag('ch12_done')) {
    if (!s.flag('ghost_house_bought')) return 'Риелтор Шарии — у домов на юго-востоке города. Дом стоит 1000.';
    if (!s.flag('house_cleared')) return 'Новый дом: спустись в подвал (лестница справа в зале).';
    final parts = <String>[
      if (!s.flag('sisters_ok')) 'помири Норн и Айшу',
      if (!s.flag('norn_ok')) 'спроси Норн про университет',
      if (!s.flag('zenith_care')) 'побудь с Зенит',
      if (s.flag('paul_saved') && !s.flag('paul_home_done')) 'поговори с Полом во дворе',
      if (s.flag('paul_died') && !s.flag('paul_farewell')) 'попрощайся с Полом у камня во дворе',
      if (familyMood(s) < 40) 'уют дома ${familyMood(s)}/40 (ужины после 17:00, дела с Айшей, игры)',
    ];
    if (parts.isEmpty) return 'Дом готов. Выспись — вечером вся семья за одним столом.';
    return 'Дом: ${parts.join('; ')}.';
  }
  if (s.chapter == 11 && !s.flag('ch11_done')) {
    if (s.mapId == 'uni_library' || s.mapId.startsWith('uni') || s.mapId == 'sharia' || s.mapId == 'dorm') {
      if (!s.flag('paul_joined')) return 'Круг Нанахоси в библиотеке университета ведёт в Бегарит.';
    }
    if (!s.flag('paul_joined')) return 'Пол — в таверне Лапана (запад города).';
    if (!s.flag('roxy_found')) return 'Лабиринт (восток дюн), этаж 1: опусти все три плиты — печать откроется. Рокси за ней.';
    if (!s.flag('lab_orbs_done')) return 'Этаж 2: прочитай табличку и зажги сферы по порядку.';
    if (!s.flag('guardian_done')) return 'Этаж 2: страж у лестницы вниз.';
    final prep = hydraPrepared(s) ? '' : ' Подготовка: искатель у оазиса Лапана и молот Талханда (3 осколка манатита).';
    return 'Глубины: ищи лестницу через круги. После двух залов — логово гидры.$prep';
  }
  if (s.chapter == 10 && !s.flag('ch10_done')) {
    final parts = <String>[];
    final l = s.flagValue('lessons');
    if (l < 3) parts.add('уроки: $l/3 (учитель в главном корпусе)');
    if (!s.flag('linia_beaten')) parts.add('Линия и Пурсена у фонтана');
    if (!s.flag('ariel_met')) parts.add('принцесса Ариэль во дворе');
    if (!s.flag('cliff_beaten')) parts.add('вызов Клиффа');
    if (!s.flag('zanoba_joined')) parts.add('фигурка для Занобы (верстак в его комнате)');
    if (!s.flag('nanahoshi_exp')) parts.add('опыт Нанахоси в библиотеке');
    if (parts.isEmpty) return 'Выспись в общежитии — утром Фитца ждёт разговор.';
    return 'Раноа: ${parts.join('; ')}.';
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
  'rik_market': ShopDef('rik_market', 'Рынок Рикариса', [
    'potion', 'mana_water', 'antidote', 'demon_meat', 'nut', 'honey', 'bread', 'iron_sword', 'rapier', 'chain',
    'iron_armor', 'mage_staff',
  ]),
  'rosen_market': ShopDef('rosen_market', 'Северная лавка', [
    'hot_soup', 'potion', 'mana_water', 'antidote', 'holy_water', 'rod', 'swift_boots', 'bear_pelt',
  ]),
  'rapan_market': ShopDef('rapan_market', 'Лавка Лапана', [
    'potion', 'hi_potion', 'elixir', 'mana_brew', 'antidote', 'panacea', 'bread', 'meat', 'honey',
  ]),
  'rapan_weapons': ShopDef('rapan_weapons', 'Оружейная Лапана', [
    'scorpion_blade', 'desert_cloak', 'sage_staff', 'scholar_robe',
  ]),
  'sharia_market': ShopDef('sharia_market', 'Лавка Шарии', [
    'seed_herb', 'seed_carrot', 'seed_pumpkin', 'fish', 'nut',
    'potion', 'hi_potion', 'mana_water', 'mana_brew', 'antidote', 'bread', 'meat', 'honey', 'rod', 'ghost_dust',
    'crystal_shard',
  ]),
  'ars_market': ShopDef('ars_market', 'Столичный рынок Арса', [
    'potion', 'hi_potion', 'elixir', 'mana_brew', 'panacea', 'antidote', 'white_bread', 'honey', 'mana_tea', 'holy_water',
  ]),
  'ars_armory': ShopDef('ars_armory', 'Оружейная гвардии Асуры', [
    'asura_guard_sword', 'asura_guard_mail', 'katana', 'scale_armor', 'silver_staff', 'scholar_robe', 'swift_boots',
  ]),
  'irel_market': ShopDef('irel_market', 'Рынок Иреля', [
    'potion', 'hi_potion', 'elixir', 'mana_brew', 'panacea', 'antidote', 'white_bread', 'honey', 'meat',
  ]),
  'irel_armory': ShopDef('irel_armory', 'Лавка травницы и оружейника', [
    'pine_blade', 'ranger_mail', 'pine_staff', 'asura_guard_sword', 'asura_guard_mail', 'swift_boots',
  ]),
  'wander_merchant': ShopDef('wander_merchant', 'Фургон странствующего торговца', [
    'hi_potion', 'elixir', 'mana_brew', 'panacea', 'tengu_fan', 'swift_boots', 'amulet_ward', 'superd_pendant',
    'champion_belt', 'cliff_amulet',
  ]),
  'sharia_magic': ShopDef('sharia_magic', 'Магическая лавка Раноа', [
    'silver_staff', 'tide_staff', 'sage_staff', 'silk_robe', 'scholar_robe', 'mana_ring', 'mana_tea',
  ]),
  'camp_shop': ShopDef('camp_shop', 'Лавка лагеря беженцев', [
    'potion', 'mana_water', 'antidote', 'bread', 'meat', 'holy_water', 'white_bread', 'rod',
  ]),
  'millis_market': ShopDef('millis_market', 'Лавка святого города', [
    'white_bread', 'holy_water', 'potion', 'mana_water', 'antidote', 'mana_tea', 'rod', 'bone_whistle', 'scale_armor',
    'silk_robe', 'katana', 'silver_staff',
  ]),
  'doldia_trade': ShopDef('doldia_trade', 'Охотница Дольдиа', [
    'meat', 'honey', 'nut', 'herb', 'potion', 'antidote', 'bear_pelt', 'swift_boots',
  ]),
  'port_market': ShopDef('port_market', 'Лавка Ветряного порта', [
    'sea_bread', 'potion', 'mana_water', 'antidote', 'meat', 'honey', 'bread', 'rod', 'bone_whistle', 'chain',
    'iron_armor', 'mage_staff', 'scale_armor',
  ]),
  'roa_smith': ShopDef('roa_smith', 'Кузница Грета', ['pickaxe', 'short_sword', 'iron_sword', 'rapier', 'leather', 'chain']),
};

/// Все сцены игры (id не должны повторяться — это проверяет тест).
final List<Scene> sceneList = [
  ...ch1Scenes,
  ...ch1AfterScenes,
  ...ch2Scenes,
  ...yolkaScenes,
  ...earlyScenes,
  ...ch4Scenes,
  ...ch5Scenes,
  ...ch6Scenes,
  ...ch7Scenes,
  ...ch8Scenes,
  ...ch9Scenes,
  ...ch10Scenes,
  ...ranoaYearScenes,
  ...ch11Scenes,
  ...ch12Scenes,
  ...ch13Scenes,
  ...ch14Scenes,
  ...ch15Scenes,
  ...sideQuest15Scenes,
  ...ch16Scenes,
  ...epilogueScenes,
  buildAbyss(),
  ...interludeScenes,
  ...legendScenes,
  buildHomeUpgrades(),
  ...guestScenes,
  ...homeEventScenes,
  ...errandScenes,
  ...classScenes,
  ...personalScenes,
  ...towerScenes,
  ...worldScenes,
  ...buildHomeScenes(),
  ...sideScenes,
  ...systemScenes,
  buildPartyTalk(),
];

final Map<String, Scene> allScenes = {for (final s in sceneList) s.id: s};
