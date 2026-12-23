/// Глава 12: «Возвращение домой» — Шария, дом с привидениями, семья под одной крышей, Норн и Айша, Зенит без памяти,
/// прощание с Полом (если он погиб), огород, ужины, спарринг и шашки. Финал — как в каноне: гость из будущего.
/// Романтических линий канона здесь нет — героям 16.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';
import '../core/items.dart';
import 'scenes_ch9.dart' show mood;
import 'scenes_party.dart' show partyTalkChoice;
import 'scenes_home.dart' show errandChoices, zenithChoices, zenithNodes, zenithSat;

/// Всё, что нужно для финала главы.
bool ch12Ready(GameState s) =>
    s.flag('house_cleared') &&
    s.flag('sisters_ok') &&
    s.flag('norn_ok') &&
    s.flag('zenith_care') &&
    (s.flag('paul_saved') ? s.flag('paul_home_done') : s.flag('paul_farewell')) &&
    s.flagValue('family_mood') >= 40;

int familyMood(GameState s) => s.flagValue('family_mood');

/// Семена: id → (название, дней роста, урожай, количество).
const Map<String, (String, int, String, int)> seeds = {
  'seed_herb': ('Лечебная трава', 1, 'herb', 3),
  'seed_carrot': ('Морковь', 2, 'carrot', 3),
  'seed_pumpkin': ('Тыква', 3, 'pumpkin', 1),
};

/// Мебель семейного дома: флаг → (название, цена).
const Map<String, (String, int)> familyFurniture = {
  'fh_game_table': ('Игровой столик (шашки с семьёй)', 500),
  'fh_dummies': ('Манекены во дворе (спарринг в одиночку)', 1000),
  'fh_kitchen': ('Новая кухня (ужины теплее: +5 уюта)', 1200),
  'fh_library': ('Домашняя библиотека (перед сном — опыт магии)', 1500),
  'fh_greenhouse': ('Теплица (ещё три грядки)', 1800),
};

/// Блюда, которыми можно накормить семью: id → уют.
const Map<String, int> dinnerDishes = {
  'honey_bread': 8,
  'fish_stew': 10,
  'meat_skewer': 10,
  'hot_soup': 10,
  'veggie_stew': 12,
  'pumpkin_pie': 15,
  'hero_feast': 15,
};

final List<Scene> ch12Scenes = [
  // ------------------------------------------------------------------ возвращение
  Scene('ch12_start', [
    n('s0', [
      nar('Шария встречает вас первым снегом. Зенит идёт между сыновьями и смотрит на всё с тихим любопытством, будто видит мир впервые.'),
      nar('У ворот университета — две девочки и высокая женщина с мечом. Вьера, из старого отряда Пола.'),
      say('Вьера', 'Довезла, как обещала. Миллис — Шария, без единой царапины. Ну, почти.'),
      say('Норн', '…Братья. Мама?..'),
      say('Айша', 'Братик Рудеус! И второй братик! А я уже знаю, где здесь лучший рынок и почём мука!'),
    ], next: 's1'),
    n('s1', [
      say('Лилия', 'Госпожа Зенит… не помнит. Но она жива. Я буду рядом с ней. Всегда.'),
      say('Рудеус', 'Нам нужен дом. Большой. Чтобы все под одной крышей.'),
    ], fx: [
      chapter(12),
      custom((h) => h.state.setFlag('family_mood', 20)),
      objective('Глава 12: найди дом для семьи. Риелтор Шарии — у домов на юго-востоке города.'),
    ]),
  ]),

  // ------------------------------------------------------------------ дом с привидениями
  Scene('sharia_realtor', [
    n('r0', [say('Риелтор', 'Большой дом? Есть один… Огромный, с двором, почти даром. Тысяча медяков.')], choices: [
      ch('«Почему так дёшево?»', to: 'why', when: noFlag('ghost_house_bought'), hide: true),
      ch('Купить (10 сер.)', to: 'buy', when: (s) => !s.flag('ghost_house_bought') && s.money >= 1000, hide: true),
      ch('(Дом стоит 1000 — пока не хватает)', when: (s) => !s.flag('ghost_house_bought') && s.money < 1000, hide: true),
      ch('«Дом теперь наш. Спасибо»', when: hasFlag('ghost_house_bought'), hide: true),
      ch('Пока'),
    ]),
    n('why', [
      say('Риелтор', 'Ну… Говорят, по ночам в подвале кто-то ходит. Прежние жильцы съехали за неделю. Трое. Подряд.'),
      say('Рудеус', 'Призраки? После гидры я не боюсь подвалов.'),
    ], next: 'r0'),
    n('buy', [
      say('Риелтор', 'Ключи ваши! Только… если что, я вам этого не продавал. Шучу. Наверное.'),
    ], fx: [
      money(-1000),
      flag('ghost_house_bought'),
      objective('Новый дом (юго-восток Шарии): разберись с тем, что ходит в подвале.'),
    ]),
  ]),
  Scene('ghost_house_sign', [
    n('g0', [nar('Большой дом с тёмными окнами. На двери табличка: «Продаётся. Спросить у риелтора».')]),
  ]),
  Scene('basement_dolls', [
    n('d0', [
      nar('В подвале тихо. Слишком тихо. В углу — фарфоровые куклы в человеческий рост. Одна поворачивает голову.'),
      say('Рудеус', 'Големы. Кто-то оставил их сторожить дом и… забыл выключить.'),
    ], battle: const BattleCall('house_dolls', win: 'won', lose: 'lost')),
    n('won', [
      nar('Куклы рассыпаются. В сундуке за ними — старые записи мага-кукольника и мешочек монет.'),
      say('Рудеус', 'Всё. Теперь это просто подвал. Можно звать семью.'),
    ], fx: [
      flag('house_cleared'),
      home('family_home', 'beds'),
      custom((h) => h.state.setFlag('family_mood', h.state.flagValue('family_mood') + 10)),
      objective('Дом свой! Семья переезжает. Поговори со всеми: Норн и Айша, Зенит и Лилия. Ужины, огород и игры поднимают уют.'),
      toast('Дом очищен! Теперь здесь спят и сохраняются.'),
    ]),
    n('lost', [nar('Куклы теснят вас к лестнице. Отдохнуть — и вернуться.')]),
  ]),

  // ------------------------------------------------------------------ сёстры
  Scene('norn_home_talk', [
    n('n0', [say('Норн', '…Привет. Мне тут нормально. Почти.')], choices: [
      ch('«Почему вы с Айшей не разговариваете?»', to: 'q0', when: noFlag('sisters_ok'), hide: true),
      ch('«Как университет?»', to: 'uni', when: (s) => s.flag('sisters_ok') && !s.flag('norn_ok'), hide: true),
      ch('Сыграть в шашки', when: hasFlag('fh_game_table'), hide: true, fx: [custom((h) => h.openFamilyGame('checkers', 'norn'))]),
      ch('Потренироваться на мечах', fx: [custom((h) => h.openFamilyGame('spar', 'norn'))]),
      ...errandChoices('norn'),
      ch('Пока'),
    ]),
    n('q0', [
      say('Норн', 'Айша всё умеет. Готовить, считать, читать в пять лет. А я… я даже косу ровно не заплету.'),
      say('Норн', 'И мама Айши — служанка. А моя мама… не помнит меня. Всё нечестно.'),
    ], choices: [
      ch('«Ты не обязана быть как Айша»', to: 'q1', fx: [aff('norn', 6)]),
      ch('«Айша тоже скучает по папе. Поговорите»', to: 'q1', fx: [aff('norn', 3), aff('aisha', 3)]),
    ]),
    n('q1', [
      nar('Вечером ты сажаешь сестёр за один стол. Сначала тишина. Потом Айша неловко протягивает Норн расчёску.'),
      say('Айша', 'Давай заплету. Я… тоже не всё умею. Я вот на мечах не умею. А ты хотела учиться.'),
      say('Норн', '…Только ровно заплети.'),
    ], fx: [flag('sisters_ok'), custom((h) => h.state.setFlag('family_mood', h.state.flagValue('family_mood') + 8))]),
    n('uni', [
      say('Норн', 'В университете все такие умные. А я на задней парте. Меня зовут «сестрой того самого Грейрата».'),
      say('Норн', 'Можно… я буду жить в общежитии? Как вы. Чтобы научиться сама.'),
    ], choices: [
      ch('«Конечно. Я поговорю с Джинасом»', to: 'dorm'),
      ch('«Давай сначала позанимаемся вместе» (руны)', to: 'study'),
    ]),
    n('dorm', [
      say('Норн', 'Правда? Спасибо, братик! Я буду приходить на ужины. Каждую неделю. Обещаю.'),
    ], fx: [flag('norn_ok'), aff('norn', 10)]),
    n('study', [say('Норн', 'Хорошо… Только не смейся, если ошибусь.')], fx: [custom((h) => h.openLesson('runes', 'norn_study'))]),
  ]),
  Scene('norn_study_done', [
    n('n0', [
      say('Норн', 'Я… запомнила! Все пять рядов! Может, я не такая глупая.'),
      say('Норн', 'Знаешь, я всё-таки попрошусь в общежитие. Хочу сама. Но на ужины — приду.'),
    ], fx: [flag('norn_ok'), aff('norn', 14)]),
  ]),
  Scene('aisha_talk', [
    n('a0', [say('Айша', 'Братик! Дом — на мне. Бельё, рынок, счета. Скажи, что купить — я всё устрою!')], choices: [
      ch('Помочь по дому', to: 'chores', when: (s) => s.flagValue('chores_day') != s.day + 1, hide: true),
      ch('Обустроить дом', to: 'shop', when: hasFlag('house_cleared'), hide: true),
      ch('Сыграть в шашки', when: hasFlag('fh_game_table'), hide: true, fx: [custom((h) => h.openFamilyGame('checkers', 'aisha'))]),
      ch('Как там уют?', to: 'mood'),
      ...errandChoices('aisha'),
      ch('Пока'),
    ]),
    n('chores', [say('Айша', 'Тогда выбирай!')], choices: [
      ch('Наносить воды', to: 'done', fx: [custom((h) => h.familyAction('chores'))]),
      ch('Вымести двор', to: 'done', fx: [custom((h) => h.familyAction('chores'))]),
      ch('Помочь Лилии на кухне', to: 'done', fx: [custom((h) => h.familyAction('chores')), aff('lilia', 2)]),
    ]),
    n('done', [say('Айша', 'Спасибо! Ты почти такой же аккуратный, как я. Почти.')]),
    n('shop', [say('Айша', 'Что заказать у плотников?')], choices: [
      for (final e in familyFurniture.entries)
        ch('${e.value.$1} — ${formatMoney(e.value.$2)}',
            to: 'bought',
            when: (s) => !s.flag(e.key) && s.money >= e.value.$2,
            hide: true,
            fx: [money(-e.value.$2), flag(e.key)]),
      ch('Ничего пока'),
    ]),
    n('bought', [say('Айша', 'Будет сделано! К вечеру всё привезут.')]),
    n('mood', [nar('Айша серьёзно смотрит в свою тетрадку.')], fx: [custom((h) => h.familyAction('mood_report'))]),
  ]),

  // ------------------------------------------------------------------ Зенит и Лилия
  Scene('zenith_home', [
    n('z0', [nar('Зенит сидит у окна и смотрит на улицу. Когда вы подходите, она поворачивается и улыбается — вежливо, как незнакомцам.')],
        choices: [
      ch('Спеть колыбельную из Буэны', to: 'song', when: noFlag('zenith_care'), hide: true),
      ch('Показать меч Пола', to: 'sword', when: noFlag('zenith_care'), hide: true),
      ...zenithChoices(),
      ch('Сыграть в шашки', when: hasFlag('fh_game_table'), hide: true, fx: [custom((h) => h.openFamilyGame('checkers', 'zenith'))]),
      ch('Отойти'),
    ]),
    n('song', [
      nar('Вы с Рудеусом напеваете песенку, которую Зенит пела вам в детстве. Сбиваетесь, начинаете снова.'),
      nar('Губы Зенит шевелятся. Она не поёт — но её пальцы отбивают такт по подоконнику. Точно в ритм.'),
      say('Лилия', '…Она так делала, когда вы были маленькими. Тело помнит, даже если голова — нет.'),
    ], fx: [flag('zenith_care'), aff('zenith', 10), mood(6)]),
    n('sword', [
      nar('Зенит долго смотрит на меч. Потом осторожно касается рукояти и хмурится, будто ищет слово.'),
      say('Лилия', 'Она ищет. Каждый день ищет. Это уже много.'),
    ], fx: [flag('zenith_care'), aff('zenith', 8), mood(4)]),
    n('sit', [nar('Вы сидите рядом молча. Зенит протягивает вам половину яблока.')], fx: [zenithSat()]),
    ...zenithNodes(),
  ]),
  Scene('lilia_home', [
    n('l0', [
      say('Лилия', 'Госпожа Зенит сегодня ела сама. И улыбнулась Айше. Мне этого достаточно, господин.'),
      say('Лилия', 'И ещё… спасибо, что взяли нас всех. Пол бы гордился.'),
    ], choices: [
      ...errandChoices('lilia'),
      ch('«Давай обустроим дом» (улучшения комнат)', fx: [then('home_upgrades')]),
      ch('Пока'),
    ]),
  ]),

  // ------------------------------------------------------------------ Пол
  Scene('paul_grave', [
    n('p0', [
      nar('Во дворе, под большим деревом, — простой камень. «Пол Грейрат. Мечник, отец, друг».'),
      say('Рудеус', 'Мы купили дом, пап. Большой. Норн учится, Айша командует, мама… мама улыбается.'),
    ], choices: [
      ch('Рассказать отцу, как прошёл день', to: 'talk'),
      ch('Помолчать рядом', to: 'quiet'),
    ]),
    n('talk', [
      me('Ты бы ругался, что у нас нет винного погреба. И смеялся над Занобой. И учил Норн держать меч.'),
      say('Рудеус', 'Я всё ещё злюсь, что ты ушёл. И всё ещё благодарен. Это нормально — и то, и то сразу?'),
      nar('Ветер шевелит ветви. Где-то в доме смеётся Айша.'),
    ], next: 'end'),
    n('quiet', [nar('Тень дерева медленно ползёт по камню. Вы стоите, пока не начинает темнеть.')], next: 'end'),
    n('end', [say('Рудеус', 'Пойдём домой, брат. Он бы так сказал: «Хватит киснуть, ужин стынет».')],
        fx: [flag('paul_farewell'), mood(10), custom((h) => h.state.setFlag('family_mood', h.state.flagValue('family_mood') + 5))]),
  ]),
  Scene('paul_home', [
    n('p0', [say('Пол', 'О, мои мечники! Сегодня тренировка или опять шашки?')], choices: [
      ch('Спарринг с Полом', fx: [custom((h) => h.openFamilyGame('spar', 'paul'))]),
      ch('«Как ты, пап?»', to: 'how', when: noFlag('paul_home_done'), hide: true),
      ch('Пока'),
    ]),
    n('how', [
      say('Пол', 'Каждое утро просыпаюсь и проверяю — все ли дышат. Глупо, да? Гидра снится.'),
      say('Пол', 'А потом Зенит подаёт мне чай. Не помнит, кто я. Но подаёт. И я думаю: начнём знакомиться заново. Я умею.'),
    ], fx: [flag('paul_home_done'), aff('paul', 8), mood(6)]),
  ]),

  // ------------------------------------------------------------------ огород
  for (var i = 0; i < 6; i++)
    Scene('plot_$i', [
      n('p0', [nar('Грядка.')], fx: [custom((h) => h.familyAction('plot_look', '$i'))], choices: [
        for (final e in seeds.entries)
          ch('Посадить: ${e.value.$1} (растёт ${e.value.$2} дн.)',
              when: (s) => s.flagValue('plot${i}_seed') == 0 && s.has(e.key), hide: true,
              fx: [custom((h) => h.familyAction('plant', '$i', seeds.keys.toList().indexOf(e.key) + 1))]),
        ch('Собрать урожай', when: (s) => _ripe(s, i), hide: true, fx: [custom((h) => h.familyAction('harvest', '$i'))]),
        ch('(Семена продаются в лавке Шарии)', when: (s) => s.flagValue('plot${i}_seed') == 0 && !seeds.keys.any(s.has), hide: true),
        ch('Отойти'),
      ]),
    ]),

  // ------------------------------------------------------------------ ужин, спарринг, шашки
  Scene('family_dinner', [
    n('d0', [nar('Большой стол. Айша расставляет тарелки, Лилия режет хлеб, Зенит сидит во главе.')], choices: [
      for (final d in dinnerDishes.keys)
        ch('Подать на ужин: ${itemById[d]?.name ?? d}',
            when: (s) => s.has(d) && s.flagValue('dinner_day') != s.day + 1 && s.clock >= 17 * 60, hide: true,
            fx: [custom((h) => h.familyAction('dinner', d))]),
      ch('(Ужин — вечером, с 17:00. Нужно готовое блюдо: его готовят у печи)',
          when: (s) => s.clock < 17 * 60 && s.flagValue('dinner_day') != s.day + 1, hide: true),
      ch('(Сегодня уже ужинали всей семьёй)', when: (s) => s.flagValue('dinner_day') == s.day + 1, hide: true),
      ch('Отойти'),
    ]),
  ]),
  Scene('spar_yard', [
    n('s0', [nar('Тренировочная площадка во дворе. Утоптанная земля, деревянные мечи у стены.')], choices: [
      ch('Спарринг с манекенами', when: hasFlag('fh_dummies'), hide: true, fx: [custom((h) => h.openFamilyGame('spar', 'dummy'))]),
      ch('(Манекены можно заказать у Айши)', when: noFlag('fh_dummies'), hide: true),
      ch('Спарринг с Талхандом', when: (s) => s.party.contains('talhand') || s.reserve.contains('talhand'), hide: true,
          fx: [custom((h) => h.openFamilyGame('spar', 'talhand'))]),
      ch('Спарринг с Занобой', when: (s) => s.party.contains('zanoba') || s.reserve.contains('zanoba'), hide: true,
          fx: [custom((h) => h.openFamilyGame('spar', 'zanoba'))]),
      ch('Спарринг с Эрис', when: (s) => s.flag('orsted13_done') && (s.party.contains('eris') || s.reserve.contains('eris')),
          hide: true, fx: [custom((h) => h.openFamilyGame('spar', 'eris'))]),
      ch('Отойти'),
    ]),
  ]),
  Scene('game_table', [
    n('g0', [nar('Игровой столик у окна. Доска для шашек, на ней — следы от чашек.')], choices: [
      ch('Шашки с Лилией', fx: [custom((h) => h.openFamilyGame('checkers', 'lilia'))]),
      ch('Шашки с Айшей', fx: [custom((h) => h.openFamilyGame('checkers', 'aisha'))]),
      ch('Шашки с Рокси', when: (s) => s.party.contains('roxy') || s.reserve.contains('roxy'), hide: true,
          fx: [custom((h) => h.openFamilyGame('checkers', 'roxy'))]),
      ch('Шашки с Занобой', when: (s) => s.party.contains('zanoba') || s.reserve.contains('zanoba'), hide: true,
          fx: [custom((h) => h.openFamilyGame('checkers', 'zanoba'))]),
      ch('Отойти'),
    ]),
  ]),
  Scene('game_table_empty', [
    n('g0', [nar('Пустой угол у окна. Айша говорит, сюда отлично встал бы игровой столик.')]),
  ]),
  Scene('family_bed', [
    n('b0', [nar('Своя кровать в своём доме. За стеной шепчутся сёстры.')], choices: [
      partyTalkChoice(),
      ch('Спать до утра', fx: [custom((h) => h.familyAction('sleep'))]),
      ch('Сохранить игру', fx: [custom((h) => h.openSaveMenu())]),
      ch('Отойти'),
    ]),
  ]),
  Scene('basement_stairs', [
    n('b0', [nar('Лестница в подвал.')], choices: [
      ch('Спуститься', fx: [goTo('family_basement', 'entry')]),
      ch('Отойти'),
    ]),
  ]),

  // ------------------------------------------------------------------ финал: гость из будущего
  Scene('ch12_end', [
    n('e0', [
      nar('Вечер. За большим столом — все: Зенит и Лилия, Норн и Айша, друзья. Айша командует, Норн краснеет, Зенит улыбается.'),
      say('Айша', 'Тост! За дом. За то, что мы все здесь.'),
      say('Норн', '…И за тех, кого здесь нет.'),
      nar('Все замолкают. Потом Зенит поднимает чашку — первой.'),
    ], next: 'night'),
    n('night', [
      nar('Ночью в дверь стучат. На пороге — сгорбленный старик в рваном плаще. Глаза — как у Рудеуса. Голос — тоже.'),
      say('Старик', '…Успел. Значит, это время. Значит, ещё не поздно.'),
      say('Рудеус', 'Кто вы?..'),
      say('Старик', 'Ты. Через много лет. Я прошёл сквозь время, чтобы отдать тебе это.'),
      nar('Он протягивает потрёпанный дневник. На первой странице — почерк Рудеуса.'),
      say('Старик', 'Не верь Человеку-Богу. Всё, что он советует, ведёт к беде. Я потерял из-за него всех.'),
      say('Старик', '…А тебя, брат, в моём времени рядом не было. Береги его. Берегите друг друга.'),
      nar('Старик улыбается — и тает, как утренний туман. На полу остаётся только дневник.'),
    ], bg: 'night', fx: [
      item('future_diary'),
      flag('ch12_done'),
      custom((h) => h.state.setFlag('ch12_end_day', h.state.day)),
      mood(-5),
      objective('Глава 12 пройдена! Свободная игра: дом, огород, ужины, спарринг, шашки, лабиринт и весь мир. '
          'Утром — глава 13.'),
    ]),
  ]),
];

bool _ripe(GameState s, int i) {
  final seed = s.flagValue('plot${i}_seed');
  if (seed == 0) return false;
  final days = seeds.values.elementAt(seed - 1).$2;
  return s.day - s.flagValue('plot${i}_day') >= days;
}

bool plotRipe(GameState s, int i) => _ripe(s, i);
