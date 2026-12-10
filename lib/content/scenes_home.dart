/// Жизнь семейного дома (с главы 12): гости, случайные события утра, поручения семьи,
/// Зенит понемногу открывается (как в каноне: память не возвращается, но чувства — да).
library;

import '../core/character.dart';
import '../core/dialogue.dart';
import '../core/game_state.dart';
import '../core/magic.dart';
import 'scenes_ch9.dart' show mood;

// ------------------------------------------------------------------ уют

Effect cozy(int d) => custom((h) => h.state.setFlag('family_mood', (h.state.flagValue('family_mood') + d).clamp(0, 100)));

// ------------------------------------------------------------------ гости

/// Гость: имя, спрайт и когда он вообще может зайти.
class Guest {
  const Guest(this.id, this.name, this.sprite, this.can);
  final String id;
  final String name;
  final String sprite;
  final Cond can;
}

final List<Guest> guests = [
  Guest('zanoba', 'Заноба', 'zanoba', (s) => s.characters.containsKey('zanoba')),
  Guest('cliff', 'Клифф', 'cliff', (s) => s.flag('cliff_beaten')),
  Guest('roxy', 'Рокси', 'tutor', (s) => s.flag('roxy_found')),
  Guest('fitz', 'Фитц', 'fitz', (s) => s.characters.containsKey('fitz')),
  Guest('talhand', 'Талханд', 'talhand', (s) => s.characters.containsKey('talhand')),
  Guest('linia', 'Линия', 'linia', (s) => s.flag('linia_beaten')),
  Guest('nanahoshi', 'Нанахоси', 'nanahoshi', (s) => s.flag('nanahoshi_met')),
  Guest('orsted', 'Орстед', 'orsted', (s) => s.flag('orsted13_done')),
];

/// Кто сегодня в гостях (по дню — без случайности; в иные дни гостей нет).
String? guestToday(GameState s) {
  if (!s.flag('house_cleared')) return null;
  final avail = [for (final g in guests) if (g.can(s) && !s.party.contains(g.id)) g.id];
  if (avail.isEmpty) return null;
  final slot = (s.day * 7 + s.day ~/ 3) % (avail.length + 2);
  return slot < avail.length ? avail[slot] : null;
}

/// Сколько раз гость уже приходил (считается раз в день, при разговоре).
int visits(GameState s, String id) => s.flagValue('gv_$id');

Effect _visit(String id) => custom((h) {
      final s = h.state;
      if (s.flagValue('gv_${id}_day') == s.day + 1) return;
      s.setFlag('gv_${id}_day', s.day + 1);
      s.setFlag('gv_$id', visits(s, id) + 1);
      s.setFlag('guests_total', s.flagValue('guests_total') + 1);
      s.setFlag('family_mood', (s.flagValue('family_mood') + 3).clamp(0, 100));
      h.affinity(id, 2);
    });

/// Три разговора по кругу: первый визит, второй, третий, снова второй…
Cond _v(String id, int k) => (s) {
      final v = visits(s, id);
      final idx = v <= 1 ? 0 : (v == 2 ? 1 : 2 - (v % 2));
      return idx == k;
    };

Scene _guest(String id, String hello, List<Node> Function() body, {List<Choice> extra = const []}) => Scene('guest_$id', [
      n('g0', [say(guests.firstWhere((g) => g.id == id).name, hello)], fx: [_visit(id)], choices: [
        ch('Поговорить', to: 'v0', when: _v(id, 0), hide: true),
        ch('Поговорить', to: 'v1', when: _v(id, 1), hide: true),
        ch('Поговорить', to: 'v2', when: _v(id, 2), hide: true),
        ...extra,
        ch('«Заходи ещё!»'),
      ]),
      ...body(),
    ]);

final List<Scene> guestScenes = [
  _guest('zanoba', 'Учитель-младший! Я пришёл не с пустыми руками!', () => [
        n('v0', [
          say('Заноба', 'Вот! Фигурка «Близнецы». Вы оба — из одного камня. Чтобы не разлучались.', emo: 'happy'),
          nar('Нос у Рудеуса почему-то больше, чем у тебя. Заноба клянётся, что так и есть.'),
        ], fx: [
          custom((h) {
            if (!h.state.flag('zanoba_twins_given')) h.giveItem('zanoba_figure_twins');
          }),
          flag('zanoba_twins_given'),
        ]),
        n('v1', [
          say('Заноба', 'Джули тоже пришла. Она… стесняется.'),
          nar('Из-за спины Занобы выглядывает девочка-гном с крошечной глиняной кошкой в руках. Айша тут же утаскивает её смотреть кухню.'),
          say('Заноба', 'Её первая фигурка. Пусть стоит у вас. Ей важно, чтобы её работу видели.'),
        ], fx: [cozy(4)]),
        n('v2', [
          nar('Айша просит Занобу передвинуть шкаф. Заноба поднимает его одной рукой. Вместе с Норн, которая в этот момент сидела наверху.'),
          say('Норн', 'ПОСТАВЬ МЕНЯ!', emo: 'shout'),
          say('Заноба', 'Простите, сестрица-младшая. Вы весите как фигурка.'),
        ], fx: [cozy(4)]),
      ], extra: [
        ch('Вылепить фигурку вместе', when: (s) => s.flagValue('carve_day') != s.day + 1, hide: true,
            fx: [custom((h) => h.openLesson('mana', 'carve'))]),
      ]),
  _guest('cliff', 'Я ненадолго. Просто проходил мимо. Совершенно случайно.', () => [
        n('v0', [
          say('Клифф', 'Раз уж я здесь — благословлю дом. По обряду Миллиса. Не благодари.'),
          nar('Клифф обходит комнаты, бормоча молитву. Лилия почтительно склоняет голову. Зенит повторяет за ним жест — точь-в-точь.'),
        ], fx: [cozy(5), heal()]),
        n('v1', [
          say('Клифф', 'Я изучаю проклятия. Если когда-нибудь встречу человека, которого все боятся без причины, — я его вылечу.'),
          say('Клифф', 'Ты говоришь, Орстед… такой? Познакомь. Нет, серьёзно. Это же дело всей моей жизни!', emo: 'shock'),
        ]),
        n('v2', [
          say('Клифф', 'Айша взяла с меня плату за чай. За ЧАЙ. В доме, который я благословил.', emo: 'angry'),
          say('Айша', 'Благословение — бесплатно, чай — нет. Это бизнес, господин Клифф.'),
        ], fx: [cozy(3), money(20)]),
      ]),
  _guest('roxy', 'Можно? Я… давно не была в доме, где так пахнет пирогами.', () => [
        n('v0', [
          nar('Рокси садится с Норн за учебники. Через час Норн впервые без запинки читает заклинание воды.'),
          say('Норн', 'Получилось! Вода! Настоящая!', emo: 'happy'),
          say('Рокси', 'У тебя хорошие руки, Норн. Просто нужно, чтобы кто-то в тебя верил.'),
        ], fx: [aff('norn', 5), cozy(5)]),
        n('v1', [
          say('Рокси', 'Давай и с тобой позанимаемся. Покажи стойку маны. …Нет, плечи ниже. Вот так.'),
        ], fx: [magic(MagicElement.water, 25)]),
        n('v2', [
          say('Рокси', 'Пол учил меня держать меч. Получалось ужасно. Он смеялся так, что падал со стула.'),
          nar('Рокси улыбается и смотрит на дверь во двор.'),
        ], fx: [cozy(3), aff('roxy', 2)]),
      ]),
  _guest('fitz', 'Привет! Я… принёс семена. Для сада. Айша сказала, вы их любите.', () => [
        n('v0', [
          say('Айша', 'Фитц, а почему у тебя голос как у девочки?'),
          say('Фитц', 'Э-это… простуда! Да! Хроническая!', emo: 'shock'),
          nar('Норн прыскает в кулак. Фитц краснеет до кончиков ушей и отдаёт мешочек с семенами.'),
        ], fx: [item('seed_carrot', 2), item('seed_pumpkin', 1)]),
        n('v1', [
          nar('Фитц без единого слова поднимает над огородом тёплый ветер. Земля парит, ростки тянутся вверх.'),
          say('Фитц', 'Магия ветра без слов. Так растения думают, что пришла весна.'),
        ], fx: [
          custom((h) {
            for (var i = 0; i < 6; i++) {
              if (h.state.flagValue('plot${i}_seed') > 0) h.state.setFlag('plot${i}_day', h.state.flagValue('plot${i}_day') - 1);
            }
            h.toast('Грядки подросли на день.');
          }),
        ]),
        n('v2', [
          say('Фитц', 'У вас хорошо. Шумно, тесно… по-семейному. Можно я иногда буду приходить просто так?'),
        ], fx: [cozy(4)]),
      ]),
  _guest('talhand', 'Хо-хо! Где тут у вас кружки побольше?', () => [
        n('v0', [
          say('Талханд', 'Эль, малец? Ах да, тебе шестнадцать. Тогда гномий медовый взвар — тоже крепкий, но только для души.'),
        ], fx: [item('honey', 3)]),
        n('v1', [
          say('Талханд', 'Помню, как Пол, Гиз и Элинализ подрались в таверне из-за последней сосиски. Разнесли полгорода.'),
          say('Талханд', 'А сосиску в итоге съел я. Так-то.', emo: 'happy'),
        ], fx: [cozy(5)]),
        n('v2', [
          nar('Талханд лезет на крышу и поправляет черепицу. Ворчит, что строители Шарии не знают, с какой стороны держат молоток.'),
        ], fx: [cozy(4), item('manatite_shard')]),
      ]),
  _guest('linia', 'Ня-ха! Мы с Пурсеной зашли… просто так! Совершенно не за деньгами!', () => [
        n('v0', [
          say('Линия', 'Ну… может, немножко за деньгами. Двести медных. До пятницы. Честное звериное!'),
        ], choices: [
          ch('Одолжить 200', to: 'lend', when: (s) => s.money >= 200, fx: [money(-200), flag('linia_loan')]),
          ch('«Нет. Но ужином накормлю»', to: 'feed', fx: [cozy(3)]),
        ]),
        n('lend', [say('Линия', 'Ты лучший! Вернём! С процентами!', emo: 'happy')]),
        n('feed', [nar('Пурсена съедает две порции, Линия — три. Айша записывает это в тетрадку с выражением полководца.')]),
        n('v1', [
          say('Линия', 'Вот! Двести… и ещё сто сверху! Мы выиграли спор у Клиффа. Не спрашивай какой.'),
        ], fx: [
          custom((h) {
            if (h.state.flag('linia_loan')) {
              h.state.flags.remove('linia_loan');
              h.addMoney(300);
              h.toast('Линия вернула долг: 300 мед.');
            }
          }),
          cozy(3),
        ]),
        n('v2', [
          say('Пурсена', '…У вас вкусно пахнет. Мы просто посидим. Тихонько.'),
          nar('Через десять минут обе спят на диване, свернувшись, как кошки. Айша укрывает их пледом.'),
        ], fx: [cozy(4)]),
      ]),
  _guest('nanahoshi', 'Я… не помешаю? В общежитии слишком тихо.', () => [
        n('v0', [
          say('Нанахоси', 'Дома у меня тоже была сестра. Младшая. Мы ругались из-за пульта от телевизора.'),
          say('Айша', 'А что такое «телевизор»?'),
          say('Нанахоси', '…Долго объяснять.', emo: 'sad'),
          nar('Айша приносит ей чай. Нанахоси впервые за весь вечер улыбается.'),
        ], fx: [cozy(4)]),
        n('v1', [
          say('Нанахоси', 'Смотри. Круг телепорта — это уравнение. Если поменять здесь знак, он ведёт не туда, а обратно.'),
        ], fx: [magic(MagicElement.wind, 20)]),
        n('v2', [
          say('Нанахоси', 'Орстед спас меня, когда я только попала в этот мир. Он страшный. Но он… хороший. По-своему.'),
        ]),
      ]),
  _guest('orsted', '…Добрый вечер.', () => [
        n('v0', [
          nar('Айша роняет тарелку. Норн прячется за Лилию. Лилия бледнеет, но не отступает ни на шаг.'),
          nar('И только Зенит спокойно встаёт, наливает Орстеду чай и ставит чашку перед ним.'),
          say('Орстед', '…Она не боится.', emo: 'shock'),
          say('Орстед', 'За двести лет никто не налил мне чай без дрожи в руках.'),
        ], fx: [cozy(3), aff('zenith', 4)]),
        n('v1', [
          nar('Орстед садится за шашки с Айшей. Через двенадцать ходов Айша объявляет победу. Орстед смотрит на доску очень внимательно.'),
          say('Айша', 'Ты поддался! Признавайся!'),
          say('Орстед', 'Я никогда не вру.'),
        ], fx: [cozy(5), aff('aisha', 2)]),
        n('v2', [
          say('Орстед', 'Ваш дом шумный. В петлях я обычно ужинаю один.'),
          me('Тогда приходи ещё.'),
          say('Орстед', '…Посмотрим.'),
        ], fx: [aff('orsted', 3)]),
      ]),
];

// ------------------------------------------------------------------ утренние события

/// Утреннее событие дома: id сцены и когда оно возможно.
class HomeEvent {
  const HomeEvent(this.id, [this.can]);
  final String id;
  final Cond? can;
}

final List<HomeEvent> homeEvents = [
  const HomeEvent('hev_leak'),
  const HomeEvent('hev_kitten'),
  HomeEvent('hev_sick', (s) => s.chapter >= 12),
  const HomeEvent('hev_market'),
  HomeEvent('hev_letter', (s) => s.flag('eris_left') && !s.flag('orsted13_done')),
  const HomeEvent('hev_zenith_walk'),
  const HomeEvent('hev_festival'),
  const HomeEvent('hev_noise'),
  const HomeEvent('hev_rain'),
  HomeEvent('hev_paul_morning', (s) => s.flag('paul_saved')),
];

/// Какое событие случится этим утром (без случайности: зависит от дня; примерно два утра из пяти).
String? homeEventFor(GameState s) {
  if (!s.flag('house_cleared') || s.mapId != 'family_home') return null;
  if ((s.day * 37 + 11) % 5 >= 2) return null;
  for (var k = 0; k < homeEvents.length; k++) {
    final e = homeEvents[(s.day * 13 + 5 + k) % homeEvents.length];
    if (e.can != null && !e.can!(s)) continue;
    // одно и то же событие — не чаще раза в 8 дней
    final last = s.flagValue('${e.id}_day');
    if (last != 0 && s.day + 1 - last < 8) continue;
    return e.id;
  }
  return null;
}

Effect _evDone(String id) => custom((h) {
      h.state.setFlag('${id}_day', h.state.day + 1);
      h.state.setFlag('home_events', h.state.flagValue('home_events') + 1);
    });

final List<Scene> homeEventScenes = [
  Scene('hev_leak', [
    n('e0', [
      nar('Ночью шёл дождь. Утром Айша стоит посреди коридора с тазом и смотрит в потолок.'),
      say('Айша', 'Крыша течёт. Кап. Кап. Кап. Я считала до двухсот.', emo: 'angry'),
    ], fx: [_evDone('hev_leak')], choices: [
      ch('Залатать магией земли', to: 'magic', fx: [magic(MagicElement.earth, 10), cozy(5)]),
      ch('Позвать кровельщика (150 мед.)', to: 'pay', when: (s) => s.money >= 150, fx: [money(-150), cozy(3)]),
      ch('«Потом починим»', to: 'later', fx: [cozy(-3)]),
    ]),
    n('magic', [nar('Пара каменных пластин — и крыша как новая. Айша ставит тебе в тетрадке плюсик.')]),
    n('pay', [nar('Кровельщик ворчит, но работает быстро. К обеду сухо.')]),
    n('later', [say('Айша', 'Потом. Конечно. А таз будешь выносить ты.', emo: 'dots')]),
  ]),
  Scene('hev_kitten', [
    n('e0', [
      nar('На чердаке кто-то пищит. Норн и Айша, забыв про ссоры, вместе вытаскивают оттуда тощего рыжего котёнка.'),
      say('Норн', 'Можно оставить? Пожалуйста-пожалуйста!'),
    ], fx: [_evDone('hev_kitten')], choices: [
      ch('«Конечно. Он теперь Грейрат»', to: 'yes', fx: [flag('home_kitten'), cozy(6), aff('norn', 3), aff('aisha', 3)]),
      ch('«Отдадим соседям — у них мыши»', to: 'no', fx: [cozy(1)]),
    ]),
    n('yes', [nar('Котёнка называют Пол-младший. Решение принимает Айша. Возражения не принимаются.')]),
    n('no', [nar('Соседи счастливы. Норн вздыхает, но потом каждый день ходит его проведать.')]),
  ]),
  Scene('hev_sick', [
    n('e0', [
      nar('Норн не выходит к завтраку. Лилия трогает её лоб и хмурится.'),
      say('Лилия', 'Простуда. Ничего страшного, но ей нужен покой и что-то тёплое.'),
    ], fx: [_evDone('hev_sick')], choices: [
      ch('Вылечить магией исцеления', to: 'heal', when: (s) => s.hero.knows(MagicElement.heal), hide: true,
          fx: [magic(MagicElement.heal, 12), cozy(5), aff('norn', 4)]),
      ch('Отдать лечебную траву для отвара', to: 'herb', when: hasItem('herb'), hide: true,
          fx: [take('herb'), cozy(5), aff('norn', 4)]),
      ch('Посидеть с ней и почитать вслух', to: 'read', fx: [cozy(4), aff('norn', 5)]),
    ]),
    n('heal', [say('Норн', 'Тепло… Спасибо, братик. Только не говори Айше, что я ныла.', emo: 'love')]),
    n('herb', [nar('Лилия заваривает траву. К вечеру Норн уже спорит с Айшей. Значит, выздоровела.')]),
    n('read', [nar('Ты читаешь ей сказку про Бога Драконов. Норн засыпает на середине, держась за твой рукав.')]),
  ]),
  Scene('hev_market', [
    n('e0', [
      say('Айша', 'Братик! На рынке распродажа, но мне не хватает денег. Дай двести — принесу еды на неделю. Честно-честно.'),
    ], fx: [_evDone('hev_market')], choices: [
      ch('Дать 200', to: 'give', when: (s) => s.money >= 200,
          fx: [money(-200), item('fish', 3), item('honey_bread', 2), item('carrot', 2), cozy(3)]),
      ch('«В другой раз»', to: 'no'),
    ]),
    n('give', [say('Айша', 'Вот! Рыба, хлеб, морковь. Я выторговала ещё скидку на скидку. Я гений.', emo: 'happy')]),
    n('no', [say('Айша', 'Ладно. Но если продукты кончатся — виноват будешь ты.')]),
  ]),
  Scene('hev_letter', [
    n('e0', [
      nar('Под дверью — письмо без обратного адреса. Внутри одно слово, выведенное резким, знакомым почерком: «Скоро».'),
      say('Рудеус', 'Это… почерк Эрис?', emo: 'shock'),
    ], fx: [_evDone('hev_letter'), aff('rudeus', 2)]),
  ]),
  Scene('hev_zenith_walk', [
    n('e0', [
      nar('Утром Зенит нет в комнате. Лилия в панике. Вы находите её во дворе: она стоит босиком в траве и смотрит на облака.'),
    ], fx: [_evDone('hev_zenith_walk')], choices: [
      ch('Встать рядом и тоже смотреть на облака', to: 'stand', fx: [aff('zenith', 5), cozy(4)]),
      ch('Мягко отвести её домой', to: 'home', fx: [aff('lilia', 3), cozy(2)]),
    ]),
    n('stand', [nar('Вы стоите вдвоём минут десять. Зенит показывает пальцем на облако, похожее на зайца. Ты киваешь. Она смеётся.')]),
    n('home', [say('Лилия', 'Спасибо, господин. Я… испугалась. Больше не отойду от неё.')]),
  ]),
  Scene('hev_festival', [
    n('e0', [
      nar('В Шарии праздник первого снега… или урожая — Айша не уверена, но фонарики уже висят. Вся семья идёт гулять.'),
      say('Айша', 'Сладкие каштаны! Огненные фокусы! Братик, купи мне вон тот леденец в форме совы!'),
    ], fx: [_evDone('hev_festival')], choices: [
      ch('Купить всем леденцы (60 мед.)', to: 'treat', when: (s) => s.money >= 60, fx: [money(-60), cozy(8), aff('aisha', 3), aff('norn', 3)]),
      ch('Показать фокус с огненной магией', to: 'show', fx: [magic(MagicElement.fire, 10), cozy(6)]),
    ]),
    n('treat', [nar('Норн выбирает леденец-кошку, Айша — сову, Зенит — без колебаний — дракона.')]),
    n('show', [nar('Огненная птица взлетает над площадью и рассыпается искрами. Дети визжат. Айша делает вид, что не знает тебя. Потом хвастается всем, что знает.')]),
  ]),
  Scene('hev_noise', [
    n('e0', [
      nar('У ворот — сосед в ночном колпаке.'),
      say('Сосед', 'Каждое утро! Звон мечей! Каждое! Утро! Некоторые тут, между прочим, спят до обеда!', emo: 'angry'),
    ], fx: [_evDone('hev_noise')], choices: [
      ch('Извиниться и подарить пирог', to: 'pie', when: (s) => s.has('pumpkin_pie') || s.has('honey_bread'), hide: true,
          fx: [
            custom((h) {
              if (h.state.has('pumpkin_pie')) {
                h.takeItem('pumpkin_pie');
              } else {
                h.takeItem('honey_bread');
              }
            }),
            cozy(4),
          ]),
      ch('«Будем тренироваться попозже»', to: 'later', fx: [cozy(2)]),
      ch('Предложить ему потренироваться вместе', to: 'join', when: statAtLeast(Stat.cha, 8), need: 'Харизма 8', fx: [cozy(5)]),
    ]),
    n('pie', [say('Сосед', '…Пирог? Ну… Ладно. Но только до обеда тихо!')]),
    n('later', [say('Сосед', 'Вот и славно. Хм. А удар у мальчишки ничего.')]),
    n('join', [nar('Через неделю сосед приходит на тренировки сам. Говорит — для спины. Айша берёт с него плату.')]),
  ]),
  Scene('hev_rain', [
    n('e0', [
      nar('За окном льёт как из ведра. Никуда не пойти. Вся семья собирается в большой комнате.'),
    ], fx: [_evDone('hev_rain')], choices: [
      ch('Устроить турнир по шашкам', to: 'chk', fx: [cozy(6)]),
      ch('Рассказывать истории о путешествиях', to: 'tales', fx: [cozy(6), aff('norn', 2), aff('aisha', 2)]),
    ]),
    n('chk', [nar('Айша выигрывает у всех, кроме Лилии. Лилия выигрывает у всех и делает вид, что случайно.')]),
    n('tales', [nar('Ты рассказываешь про Демонический континент, Рудеус — про Руйерда. Норн слушает с открытым ртом. Зенит засыпает у тебя на плече.')]),
  ]),
  Scene('hev_paul_morning', [
    n('e0', [
      say('Пол', 'Подъём, мечники! Утренняя пробежка вокруг квартала! Последний моет посуду!', emo: 'shout'),
      nar('Бегут все: ты, Рудеус, Норн и даже Айша. Последней прибегает Айша — и тут же объявляет, что посуду моет Пол, потому что он «организатор».'),
    ], fx: [_evDone('hev_paul_morning'), cozy(5), aff('paul', 3)]),
  ]),
];

// ------------------------------------------------------------------ поручения семьи

/// Поручения по очереди: кто просит → [первое, второе].
const Map<String, List<String>> errands = {
  'aisha': ['fam_aisha_fish', 'fam_aisha_carrot'],
  'norn': ['fam_norn_book', 'fam_norn_honey'],
  'lilia': ['fam_lilia_herbs', 'fam_lilia_cloth'],
};

/// Следующее поручение этого члена семьи (null — все сделаны или одно уже идёт).
String? nextErrand(GameState s, String who) {
  for (final q in errands[who]!) {
    final st = s.quests[q];
    if (st == null) return q;
    if (st.status == 'active') return null;
  }
  return null;
}

/// Активное поручение (если есть).
String? activeErrand(GameState s, String who) {
  for (final q in errands[who]!) {
    if (s.quests[q]?.status == 'active') return q;
  }
  return null;
}

/// Выборы «помочь» и «сдать» для сцены члена семьи.
List<Choice> errandChoices(String who) => [
      ch('«Чем тебе помочь?»', when: (s) => nextErrand(s, who) != null, hide: true,
          fx: [custom((h) => h.startQuest(nextErrand(h.state, who)!))]),
      for (final q in errands[who]!)
        ch('Сдать поручение', when: questReady(q), hide: true, fx: [finish(q), cozy(6), aff(who, 5)]),
    ];

// ------------------------------------------------------------------ Зенит

/// Сколько разных дней ты сидел с Зенит.
int zenithVisits(GameState s) => s.flagValue('zen_visits');

/// Ступени: после скольких дней рядом Зенит делает что-то новое.
const zenithSteps = [2, 4, 7, 10];

/// Следующая ступень готова (сегодня ещё не сидели, и дней хватает).
bool zenithStageReady(GameState s, int k) =>
    !s.flag('zen_stage$k') &&
    (k == 1 || s.flag('zen_stage${k - 1}')) &&
    s.flagValue('zen_day') != s.day + 1 &&
    zenithVisits(s) + 1 >= zenithSteps[k - 1];

Effect zenithSat() => custom((h) {
      final s = h.state;
      if (s.flagValue('zen_day') == s.day + 1) return;
      s.setFlag('zen_day', s.day + 1);
      s.setFlag('zen_visits', zenithVisits(s) + 1);
      h.affinity('zenith', 2);
    });

/// Выборы для сцены Зенит: следующая ступень, если готова, иначе — просто посидеть.
List<Choice> zenithChoices() => [
      for (var k = 1; k <= zenithSteps.length; k++)
        ch('Посидеть рядом', to: 'z$k', when: (s) => zenithStageReady(s, k), hide: true),
      ch('Посидеть рядом', to: 'sit',
          when: (s) => ![for (var k = 1; k <= zenithSteps.length; k++) k].any((k) => zenithStageReady(s, k)), hide: true),
    ];

/// Узлы ступеней Зенит (вставляются в её сцену).
List<Node> zenithNodes() => [
      n('z1', [
        nar('Ты садишься рядом. Зенит не смотрит на тебя — но через минуту начинает тихо напевать. Ту самую колыбельную. Сама.'),
        say('Лилия', '(шёпотом) Она никогда раньше не пела сама. Никогда.', emo: 'shock'),
      ], fx: [zenithSat(), flag('zen_stage1'), cozy(5), mood(4)]),
      n('z2', [
        nar('Зенит берёт тебя за руку и ведёт к окну. На запотевшем стекле пальцем нарисованы три человечка. Два — одинаковых. Третий — поменьше, с длинными волосами.'),
        say('Рудеус', 'Это… мы? Мы с тобой — и Норн?', emo: 'shock'),
      ], fx: [zenithSat(), flag('zen_stage2'), cozy(6)]),
      n('z3', [
        nar('Зенит протягивает тебе два шарфа. Одинаковых. Петли кривые, один конец длиннее другого.'),
        nar('Она обматывает один вокруг твоей шеи и аккуратно поправляет — точно так же, как когда тебе было пять.'),
        say('Лилия', 'Руки помнят. Руки всегда помнят, господин.'),
      ], fx: [zenithSat(), flag('zen_stage3'), item('zenith_scarf', 2), cozy(8), aff('zenith', 6)]),
      n('z4', [
        nar('Вечером Зенит сама садится к столу, не дожидаясь Лилии. Смотрит на тебя — и улыбается. Не вежливо. По-настоящему.'),
        nar('Она не помнит, кто ты. Но она знает, что ты — свой.'),
        say('Рудеус', 'Брат… Она так улыбалась нам. Тогда. В Буэне.', emo: 'sad'),
      ], fx: [zenithSat(), flag('zen_stage4'), cozy(10), mood(10), aff('zenith', 10)]),
    ];

// ------------------------------------------------------------------ поручения: побочные разговоры

final List<Scene> errandScenes = [
  Scene('norn_book_find', [
    n('b0', [
      say('Библиотекарь', 'Учебник рун с именем «Норн» на обложке? Лежал на подоконнике. Внутри — рисунки котиков на полях.'),
      nar('Ты забираешь учебник. Котики, надо признать, нарисованы неплохо.'),
    ], fx: [flag('talked_norn_book')]),
  ]),
  Scene('lilia_cloth_pick', [
    n('c0', [
      say('Торговка', 'Ткань для госпожи Лилии? Голубая, мягкая, как она просила. Уже оплачено.'),
    ], fx: [flag('talked_lilia_cloth')]),
  ]),
];
