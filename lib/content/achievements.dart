/// Достижения: открываются сами, когда выполнено условие, и дают награду деньгами.
library;

import 'homes.dart';
import '../core/game_state.dart';
import '../core/items.dart';
import '../core/languages.dart';

class Achievement {
  const Achievement(this.id, this.title, this.desc, this.done, {this.money = 0});
  final String id;
  final String title;
  final String desc;
  final bool Function(GameState s) done;

  /// Награда в медных.
  final int money;
}

bool _hasRarity(GameState s, Rarity r) {
  bool rare(String? id) => id != null && itemById[id]?.rarity == r;
  return s.items.entries.any((e) => e.value > 0 && rare(e.key)) ||
      s.characters.values.any((c) => rare(c.weapon) || rare(c.armor) || rare(c.accessory));
}

final List<Achievement> achievements = [
  Achievement('first_win', 'Первая победа', 'Победить любого врага.', (s) => s.bestiary.isNotEmpty, money: 20),
  Achievement('medal_gold1', 'Чистая работа', 'Получить золотую медаль за бой с боссом (все три испытания).',
      (s) => s.flags.entries.any((e) => e.key.startsWith('medal_') && e.value == 7), money: 300),
  Achievement('medal_gold5', 'Коллекционер медалей', 'Получить пять золотых медалей.',
      (s) => s.flags.entries.where((e) => e.key.startsWith('medal_') && e.value == 7).length >= 5, money: 1500),
  Achievement('hunter', 'Охотник', 'Узнать 10 видов врагов (бестиарий).', (s) => s.bestiary.length >= 10, money: 200),
  Achievement('monsterologist', 'Знаток монстров', 'Узнать 25 видов врагов.', (s) => s.bestiary.length >= 25, money: 800),
  Achievement('silent3', 'Без единого слова', 'Научиться трём заклинаниям без слов.', (s) => s.hero.silent.length >= 3,
      money: 150),
  Achievement('water_saint', 'Святой воды', 'Сдать экзамен Рокси на Святой ранг.', (s) => s.flag('water_saint'), money: 100),
  Achievement('guild_d', 'Авантюрист ранга D', 'Набрать ранг D в гильдии.', (s) => s.guildRank >= 2, money: 150),
  Achievement('guild_c', 'Авантюрист ранга C', 'Набрать ранг C в гильдии.', (s) => s.guildRank >= 3, money: 500),
  Achievement('rich', 'Богач', 'Скопить 1 золотой.', (s) => s.money >= 10000, money: 500),
  Achievement('fisher', 'Рыбак', 'Поймать 10 рыб.', (s) => s.flagValue('fish_caught') >= 10, money: 150),
  Achievement('golden_fish', 'Золотая рыбка', 'Поймать золотую рыбку.', (s) => s.has('golden_fish') || s.flag('golden_caught'),
      money: 300),
  Achievement('cook', 'Повар', 'Приготовить 5 блюд.', (s) => s.flagValue('dishes_cooked') >= 5, money: 150),
  Achievement('gambler', 'Счастливая рука', 'Выиграть в карты 5 серебра в сумме.', (s) => s.flagValue('cards_won') >= 500,
      money: 200),
  Achievement('smith', 'Подмастерье кузнеца', 'Улучшить предмет до +3.', (s) => s.upgrades.values.any((v) => v >= 3), money: 300),
  Achievement('master_smith', 'Мастер-кузнец', 'Улучшить предмет до +5.', (s) => s.upgrades.values.any((v) => v >= 5),
      money: 1000),
  Achievement('best_friends', 'Плечом к плечу', 'Подружиться с кем-то из отряда (60 очков отношений).',
      (s) => ['rudeus', 'eris', 'ruijerd', 'sylphie'].any((id) => s.aff(id) >= 60), money: 400),
  Achievement('helper', 'Добрый сосед', 'Выполнить 4 задания жителей вне гильдии.',
      (s) => ['v_fish', 'v_herbs', 'r_wolves', 'k_dust', 'p_bread', 'z_letter', 'b_herbs', 'b_bears']
              .where((q) => s.quests[q]?.status == 'done')
              .length >=
          4,
      money: 400),
  Achievement('enchanter', 'Зачарователь', 'Зачаровать оружие стихией.', (s) => s.enchants.isNotEmpty, money: 150),
  Achievement('legend', 'Легенда', 'Получить легендарный предмет.', (s) => _hasRarity(s, Rarity.legendary), money: 500),
  Achievement('cyclops', 'Хозяин шахты', 'Победить циклопа в старой шахте.', (s) => s.defeated.containsKey('m_cyclops'),
      money: 300),
  Achievement('ball', 'Первый танец', 'Пройти главу 4: бал Эрис.', (s) => s.flag('ch4_done'), money: 200),
  Achievement('dead_end', 'Мёртвый конец', 'Пройти главу 5.', (s) => s.flag('ch5_done'), money: 400),
  Achievement('strait', 'Покоритель пролива', 'Победить кракена и пройти главу 6.', (s) => s.flag('ch6_done'), money: 600),
  Achievement('frog', 'Тишина на болоте', 'Победить Короля болотных жаб в Великом лесу.',
      (s) => s.defeated.containsKey('gf_frog'), money: 600),
  Achievement('holy_beast', 'Хранитель хранителя', 'Спасти Святого Зверя Дольдиа.', (s) => s.flag('beast_saved'), money: 500),
  Achievement('family', 'Семья', 'Найти отца в Миллишионе и пройти главу 7.', (s) => s.flag('ch7_done'), money: 800),
  Achievement('orsted', 'Выжил', 'Встретить Бога Драконов и остаться в живых.', (s) => s.flag('orsted_met'), money: 500),
  Achievement('tengu', 'Достоин горного духа', 'Победить тэнгу Красной Челюсти.', (s) => s.defeated.containsKey('rj_tengu'),
      money: 800),
  Achievement('champion', 'Чемпион арены', 'Победить Рагнара и получить пояс чемпиона.', (s) => s.flag('arena_champion'),
      money: 1000),
  Achievement('homeowner', 'Свой угол', 'Купить дом.', (s) => s.flag('house_owned'), money: 300),
  Achievement('archer', 'Меткий глаз', 'Набрать 45 очков в стрельбе из лука.', (s) => s.flagValue('best_archery') >= 45,
      money: 300),
  Achievement('jockey', 'Первым на финише', 'Выиграть скачки.', (s) => s.flagValue('best_race') == 1, money: 300),
  Achievement('collector', 'Коллекционер', 'Собрать 3 набора карточек монстров.',
      (s) => ['buena', 'mine', 'demon', 'desert', 'forest', 'dragon', 'bosses'].where((id) => s.flag('set_$id')).length >= 3,
      money: 800),
  Achievement('bounty', 'Охотник за головами', 'Получить 3 награды за розыск.', (s) => s.flagValue('bounties_done') >= 3,
      money: 800),
  Achievement('alchemist', 'Алхимик', 'Сварить 12 зелий.', (s) => s.flagValue('brewed') >= 12, money: 400),
  Achievement('pet_master', 'Лучший друг зверей', 'Вырастить питомца до 5-го уровня.',
      (s) => s.flags.entries.any((e) => e.key.startsWith('petxp_') && e.value >= 80), money: 600),
  Achievement('north', 'Не болото', 'Поднять настрой Рудеуса до 70.', (s) => s.flagValue('rudeus_mood') >= 70, money: 500),
  Achievement('ranoa', 'Приглашение', 'Получить письмо из Раноа и пройти главу 9.', (s) => s.flag('ch9_done'), money: 1000),
  Achievement('student', 'Студент Раноа', 'Пройти 5 уроков в университете.', (s) => s.flagValue('lessons') >= 5, money: 500),
  Achievement('diploma', 'Дипломированный маг', 'Сдать экзамен на ранг магии.', (s) => s.flagValue('exams_passed') >= 1,
      money: 600),
  Achievement('uni_champion', 'Чемпион Раноа', 'Выиграть университетский турнир.', (s) => s.flagValue('tourney') >= 4, money: 800),
  Achievement('figurines', 'Ученик Занобы', 'Слепить 5 фигурок.', (s) => s.flagValue('figures_made') >= 5, money: 400),
  Achievement('labyrinth', 'Сквозь круги', 'Найти Рокси в Лабиринте Телепортации.', (s) => s.flag('roxy_found'), money: 800),
  Achievement('hydra', 'Девять голов', 'Победить гидру из манатита и спасти Зенит.', (s) => s.flag('hydra_done'), money: 2000),
  Achievement('father', 'Все живы', 'Спасти Пола в логове гидры.', (s) => s.flag('paul_saved'), money: 2000),
  Achievement('deep_dive', 'Глубже, ещё глубже', 'Спуститься на 6 залов вглубь лабиринта.', (s) => s.flagValue('lab_depth') >= 6,
      money: 1500),
  Achievement('home_sweet_home', 'Свой угол', 'Очистить дом с привидениями.', (s) => s.flag('house_cleared'), money: 800),
  Achievement('gardener', 'Огородник', 'Собрать 10 урожаев.', (s) => s.flagValue('harvests') >= 10, money: 600),
  Achievement('family_table', 'Все за столом', 'Устроить 7 семейных ужинов.', (s) => s.flagValue('dinners') >= 7, money: 800),
  Achievement('checkers_aisha', 'Обыграть Айшу', 'Победить Айшу в шашки.', (s) => s.flag('chk_win_aisha'), money: 700),
  Achievement('spar_master', 'Ни одного пропущенного', 'Набрать 10 из 10 в спарринге.', (s) => s.flagValue('best_spar') >= 10,
      money: 700),
  Achievement('future', 'Гость из будущего', 'Пройти главу 12.', (s) => s.flag('ch12_done'), money: 1500),
  // глава 13 и жизнь дома
  Achievement('no_secrets', 'Без тайн', 'Рассказать брату о сне Человека-Бога.', (s) => s.flag('hg13_told') || s.flag('hg13_confessed'),
      money: 500),
  Achievement('armor_master', 'Версия первая', 'Собрать магический доспех на три звезды.', (s) => s.flagValue('armor_q') >= 3,
      money: 800),
  Achievement('dragon_endure', 'Выстоять', 'Продержаться шесть раундов против Бога Драконов.', (s) => s.flag('orsted13_held'),
      money: 1500),
  Achievement('dragon_pupil', 'Ученик Бога Драконов', 'Выучить оба приёма Орстеда.', (s) => s.flag('o_task2_done'), money: 1000),
  Achievement('unseen_move', 'Ход, которого нет', 'Пройти главу 13.', (s) => s.flag('ch13_done'), money: 2000),
  Achievement('hospitable', 'Гостеприимный дом', 'Принять гостей 10 раз.', (s) => s.flagValue('guests_total') >= 10, money: 600),
  Achievement('mother_smile', 'Улыбка мамы', 'Провести с Зенит столько дней, чтобы она улыбнулась по-настоящему.',
      (s) => s.flag('zen_stage4'), money: 1200),
  Achievement('family_errands', 'Правая рука семьи', 'Выполнить все шесть поручений Айши, Норн и Лилии.',
      (s) => const ['fam_aisha_fish', 'fam_aisha_carrot', 'fam_norn_book', 'fam_norn_honey', 'fam_lilia_herbs', 'fam_lilia_cloth']
          .every((q) => s.quests[q]?.status == 'done'),
      money: 800),
  Achievement('morning_news', 'Утро в доме Грейратов', 'Пережить 6 утренних происшествий дома.',
      (s) => s.flagValue('home_events') >= 6, money: 500),
  Achievement('old_friend', 'Под большим деревом', 'Узнать тайну Фитца и пройти главу 10.', (s) => s.flag('ch10_done'),
      money: 1200),
  Achievement('homecoming', 'Возвращение', 'Вернуться в Асуру и пройти главу 8.', (s) => s.flag('ch8_done'), money: 1000),
  Achievement('polyglot', 'Полиглот', 'Свободно понимать три языка.',
      (s) => s.languages.values.where((v) => v >= fluent).length >= 3, money: 300),
  Achievement('talented', 'Талант', 'Взять 5 талантов героем.', (s) => s.hero.perks.where((p) => p != 'demon_eye' && !p.startsWith('o_') && !p.startsWith('class')).length >= 5,
      money: 300),
  Achievement('friend', 'Лучший друг', 'Завести питомца.', (s) => s.pets.isNotEmpty, money: 100),
  Achievement('worker', 'Работяга', 'Выполнить 5 заказов дня.', (s) => s.flagValue('daily_done') >= 5, money: 300),
  Achievement('guest1', 'Можно войти?', 'Побывать в гостях в 10 домах.', (s) => visitedHomes(s) >= 10, money: 200),
  Achievement('guest2', 'Гость по всему свету', 'Побывать в гостях в 40 домах.', (s) => visitedHomes(s) >= 40, money: 2000),
  Achievement('neighbor', 'Добрый сосед', 'Выполнить 10 просьб в чужих домах.', (s) => s.flagValue('home_wishes') >= 10, money: 1500),
  Achievement('yolka', 'Криво, но правильно', 'Собрать всю семью у ёлки в Шарии.', (s) => s.flag('yolka_home'), money: 800),
  Achievement('yolka_all', 'Где бы мы ни были', 'Поставить ёлку в Буэне, на Демоническом континенте, на севере, в общежитии и дома.',
      (s) => const ['yolka_first', 'yolka_waste', 'yolka_north_tree', 'yolka_dorm', 'yolka_home'].every(s.flag), money: 3000),
  Achievement('timing', 'Чувство ритма', 'Нажать вовремя 30 раз в бою.', (s) => s.flagValue('timed_hits') >= 30, money: 300),
  Achievement('timing2', 'Идеальный слух', '50 идеальных нажатий в бою.', (s) => s.flagValue('timed_perfect') >= 50, money: 1200),
  Achievement('timing3', 'На ногах!', 'Устоять от смертельного удара точным нажатием.', (s) => s.flagValue('timed_saved') >= 1, money: 500),
  Achievement('magpie', 'Сорока', 'Подобрать 25 блёсток.', (s) => s.flagValue('finds') >= 25, money: 400),
  Achievement('digger', 'Кладоискатель', 'Выкопать первый клад.', (s) => s.flagValue('treasures') >= 1, money: 200),
  Achievement('digger5', 'Золотая лихорадка', 'Выкопать пять кладов.', (s) => s.flagValue('treasures') >= 5, money: 1200),
  Achievement('animal_friend', 'Друг зверей', 'Погладить 10 животных в городах и деревнях.', (s) => s.flagValue('petted') >= 10, money: 200),
  Achievement('traveler', 'Путешественник', 'Побывать в 15 местах.', (s) => s.flags.keys.where((k) => k.startsWith('visited_') && !k.startsWith('visited_home_')).length >= 15,
      money: 300),
  Achievement('immortal', 'Бессмертную — по-честному', 'Победить Атофе в Некроссе.', (s) => s.flag('atofe_ally'), money: 1500),
  Achievement('allies', 'Союзники', 'Собрать союзников Орстеда и пройти главу 15.', (s) => s.flag('ch15_done'), money: 1500),
  Achievement('master', 'Мастер пути', 'Сделать второй шаг пути героя на 30-м уровне.', (s) => s.hero.classTier3, money: 1000),
  Achievement('superd', 'Зелёные волосы', 'Спасти супердов в Бихейриле.', (s) => s.flag('ch16_done'), money: 3000),
  Achievement('gauntlet', 'Пять из пяти', 'Пройти Большую череду боссов на арене.', (s) => s.flag('gauntlet_great'), money: 3000),
  Achievement('mirror', 'Сам себе соперник', 'Победить своё отражение в Зеркале арены.', (s) => s.flag('mirror_done'), money: 5000),
  Achievement('second_lap', 'Второй круг', 'Начать «Новую игру+».', (s) => s.flagValue('ng_plus') >= 1, money: 1000),
  Achievement('abyss10', 'Десять этажей', 'Пройти 10 этажей Бездны.', (s) => s.flagValue('abyss_best') >= 10, money: 2000),
  Achievement('abyss30', 'Дно не найдено', 'Пройти 30 этажей Бездны.', (s) => s.flagValue('abyss_best') >= 30, money: 8000),
  Achievement('the_end', 'Конец истории', 'Пройти эпилог.', (s) => s.flag('epilogue_done'), money: 5000),
];

final Map<String, Achievement> achievementById = {for (final a in achievements) a.id: a};
