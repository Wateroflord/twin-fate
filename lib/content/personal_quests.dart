/// Личные задания спутников. Начинаются и продвигаются в разговорах с отрядом перед сном.
/// Стадия — флаг 'pq_<id>': 0 — не начато, 1..N — идёт шаг N, N+1 — выполнено.
/// Награда: дружба, особая вещь и усиленное умение спутника (+25%, флаг 'sig2_<id>').
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';

class PStep {
  const PStep(this.hint, this.ready, this.lines, {this.fx = const []});

  /// Что делать на этом шаге (видно в журнале).
  final String hint;

  /// Шаг выполнен — можно доложить спутнику.
  final Cond ready;

  /// Разговор, когда шаг выполнен.
  final List<Line> lines;
  final List<Effect> fx;
}

class PersonalQuest {
  const PersonalQuest(this.who, this.name, this.title, this.can, this.intro, this.steps, this.reward, this.rewardText);
  final String who;
  final String name;
  final String title;

  /// Когда спутник готов предложить задание.
  final Cond can;
  final List<Line> intro;
  final List<PStep> steps;
  final List<Effect> reward;
  final String rewardText;
}

int pqStage(GameState s, String who) => s.flagValue('pq_$who');
bool pqDone(GameState s, PersonalQuest q) => pqStage(s, q.who) > q.steps.length;

/// С кем можно говорить: в отряде или в резерве.
bool withUs(GameState s, String id) => s.party.contains(id) || s.reserve.contains(id);

Effect _base(String key, String counter) => custom((h) => h.state.setFlag(key, h.state.flagValue(counter)));

final List<PersonalQuest> personalQuests = [
  PersonalQuest(
    'eris',
    'Эрис',
    'Королева не ржавеет',
    (s) => s.flag('orsted13_done') && withUs(s, 'eris'),
    [
      say('Эрис', 'Три года я только и делала, что махала мечом. А тут — ужины, огород, шашки…'),
      say('Эрис', 'Я боюсь заржаветь. Найди мне по-настоящему сильного врага. Элитного. А потом — сразись со мной сам.'),
    ],
    [
      PStep('Победить элитного монстра (они светятся золотом на картах), пока Эрис в отряде.',
          (s) => s.flagValue('elite_kills') > s.flagValue('pq_eris_base'), [
        say('Эрис', 'Вот! Вот это был бой! Руки помнят всё.'),
        say('Эрис', 'Теперь ты. Двор, деревянные мечи. Не поддавайся — я узнаю.'),
      ]),
      PStep('Спарринг с Эрис во дворе дома: 7 очков из 10 или больше.', (s) => s.flag('eris_spar7'), [
        say('Эрис', 'Ты… стал быстрее. Хм. Ладно, признаю: неплохо.'),
        say('Эрис', 'Держи. Лента Святилища Меча. Гислейн дала мне её, когда я стала Королевой. Теперь твоя очередь.'),
      ]),
    ],
    [item('eris_ribbon'), aff('eris', 15), flag('sig2_eris')],
    'Лента Святилища Меча; «Клинок Королевы Меча» сильнее на 25%',
  ),
  PersonalQuest(
    'zanoba',
    'Заноба',
    'Кукла Мико',
    (s) => s.chapter >= 10 && withUs(s, 'zanoba'),
    [
      say('Заноба', 'Учитель-младший, слышали легенду? В Забытой башне магов к северу от Шарии хранится древняя кукла.'),
      say('Заноба', 'Её сделал мастер, который знал секрет живых фигур. Если найти её… может, я пойму, как они работают.'),
    ],
    [
      PStep('Найти древнюю куклу в Забытой башне магов (лес за восточными воротами Шарии, дорога на север).',
          (s) => s.has('ancient_doll'), [
        say('Заноба', 'Это она! Трещины, пыль, одна рука отломана… Прекрасна!', emo: 'happy'),
        say('Заноба', 'Мы с Джули её восстановим. Дайте нам день.'),
      ], fx: [take('ancient_doll'), _base('pq_zanoba_day', 'day_now')]),
      PStep('Подождать день, пока Заноба и Джули чинят куклу.', (s) => s.day + 1 > s.flagValue('pq_zanoba_day'), [
        say('Заноба', 'Смотрите. Пальцы гнутся, глаза блестят. Внутри — тонкие руны, как у вашего доспеха.'),
        say('Заноба', 'Джули плакала от счастья. А я сшил вам перчатки из ткани, что была внутри. С ними и вы — немного Мико.'),
      ]),
    ],
    [item('miko_gloves'), aff('zanoba', 15), flag('sig2_zanoba')],
    'Перчатки Мико; «Бросок Мико» сильнее на 25%',
  ),
  PersonalQuest(
    'fitz',
    'Фитц',
    'Беззвучная мелодия',
    (s) => s.chapter >= 10 && withUs(s, 'fitz'),
    [
      say('Фитц', 'Я умею лечить без слов одного человека. А хочу — сразу всех. Как ветер, который касается каждого.'),
      say('Фитц', 'Поможешь? Нужны пять лечебных трав для настоя и… кто-то, кто будет держать ритм.'),
    ],
    [
      PStep('Принести Фитцу 5 лечебных трав.', (s) => s.count('herb') >= 5, [
        say('Фитц', 'Отлично, пахнут ещё лесом. Теперь — ритм. Дыши со мной.'),
      ], fx: [take('herb', 5), custom((h) => h.openLesson('rhythm', 'fitz_heal'))]),
      PStep('Урок ритма с Фитцем: 6 из 10 или больше (повторить — в разговоре перед сном).', (s) => s.flag('fitz_rhythm_ok'), [
        say('Фитц', 'Получилось! Я почувствовал… всех вас. Сразу.', emo: 'happy'),
        say('Фитц', 'Возьми мои старые очки. Через них видно, как течёт мана. Мне они больше не нужны — теперь я её чувствую.'),
      ]),
    ],
    [item('fitz_glasses'), aff('fitz', 15), flag('sig2_fitz')],
    'Очки Фитца; «Беззвучное исцеление» сильнее на 25%',
  ),
  PersonalQuest(
    'roxy',
    'Рокси',
    'Письмо в Мигурд',
    (s) => s.chapter >= 11 && withUs(s, 'roxy'),
    [
      say('Рокси', 'Я ушла из деревни Мигурдов, когда была совсем маленькой. Ни разу не писала родителям. Стыдно.'),
      say('Рокси', 'Хочу написать, что стала Святой магии Воды. Но сначала… хочу проверить, правда ли я этого стою.'),
      say('Рокси', 'В Забытой башне магов есть водяной страж. Говорят, его не берёт ни одна стихия. Пойдём?'),
    ],
    [
      PStep('Победить водяного стража на втором этаже Забытой башни магов.', (s) => s.flag('tower_f2_boss'), [
        say('Рокси', 'Его всё-таки берёт вода. Если она сильнее. …Я стою своего ранга.'),
        say('Рокси', 'Письмо готово. Торговка на рынке Шарии отправляет посылки с караванами. Отнесёшь?'),
      ]),
      PStep('Отнести письмо Рокси торговке на рынке Шарии.', (s) => s.flag('roxy_letter_sent'), [
        say('Рокси', 'Спасибо. Мама, наверное, будет плакать. А папа скажет, что я выросла. Я ведь не выросла ни на сантиметр.'),
        say('Рокси', 'Вот, моя старая шляпа. Я сшила новую. А эта пусть приносит удачу тебе.'),
      ]),
    ],
    [item('roxy_hat'), aff('roxy', 15), flag('sig2_roxy')],
    'Шляпа Рокси; «Ливень» сильнее на 25%',
  ),
  PersonalQuest(
    'talhand',
    'Талханд',
    'Гномий молот',
    (s) => s.chapter >= 11 && withUs(s, 'talhand'),
    [
      say('Талханд', 'Хо, малец. Хочешь настоящее оружие? Не эту городскую жесть. Гномье.'),
      say('Талханд', 'Нужны два ядра элитных тварей и осколок манатита. Остальное — моя борода и мой молот.'),
    ],
    [
      PStep('Принести Талханду 2 ядра элиты и 1 осколок манатита.',
          (s) => s.count('elite_core') >= 2 && s.count('manatite_shard') >= 1, [
        say('Талханд', 'Хорошие ядра. Злые. Завтра будет готово.'),
      ], fx: [take('elite_core', 2), take('manatite_shard'), _base('pq_talhand_day', 'day_now')]),
      PStep('Подождать день, пока Талханд куёт.', (s) => s.day + 1 > s.flagValue('pq_talhand_day'), [
        say('Талханд', 'Держи. Тяжёлый, честный, с рунами в рукояти. Каждый удар сбивает врагу стойку.'),
        say('Талханд', 'И не благодари. Пол бы сделал для меня то же. …Ну, он бы не сделал, но ты понял.'),
      ]),
    ],
    [item('dwarf_hammer'), aff('talhand', 15), flag('sig2_talhand')],
    'Гномий молот; «Каменная крепость» сильнее на 25%',
  ),
  PersonalQuest(
    'paul',
    'Пол',
    'Отец и сыновья',
    (s) => s.flag('paul_saved') && withUs(s, 'paul'),
    [
      say('Пол', 'Слушай. Я был плохим отцом. Пил, орал, пропадал. Хочу кое-что исправить, пока не поздно.'),
      say('Пол', 'Давай по-честному: спарринг во дворе. Покажи, чему научился без меня. А потом — ужин всей семьёй.'),
    ],
    [
      PStep('Спарринг с Полом во дворе дома: 8 очков из 10 или больше.', (s) => s.flag('paul_spar8'), [
        say('Пол', 'Ха… Ха-ха! Ты меня почти достал! Мой сын!', emo: 'happy'),
        say('Пол', 'Теперь ужин. Без ужина не считается.'),
      ], fx: [_base('pq_paul_base', 'dinners')]),
      PStep('Устроить семейный ужин дома (после 17:00, за столом).', (s) => s.flagValue('dinners') > s.flagValue('pq_paul_base'), [
        nar('За столом Пол рассказывает, как маленький Рудеус сжёг занавески, а ты — пытался их потушить ведром молока.'),
        say('Пол', 'Возьми. Герб Грейратов. Его носил мой отец. Я — потерял на десять лет. Пусть будет у того, кто не потеряет.'),
      ]),
    ],
    [item('greyrat_crest'), aff('paul', 15), flag('sig2_paul')],
    'Герб Грейратов; «Танец трёх стилей» сильнее на 25%',
  ),
];

final Map<String, PersonalQuest> personalById = {for (final q in personalQuests) q.who: q};

/// Есть ли что сказать спутнику по его заданию (предложить или доложить).
bool personalReady(GameState s) => personalQuests.any((q) {
      final st = pqStage(s, q.who);
      if (st == 0) return q.can(s);
      if (st > q.steps.length || !withUs(s, q.who)) return false;
      return q.steps[st - 1].ready(s);
    });

/// Выборы и узлы для разговора перед сном.
(List<Choice>, List<Node>) personalTalk() {
  final choices = <Choice>[];
  final nodes = <Node>[];
  for (final q in personalQuests) {
    choices.add(ch('${q.name} (личное): «${q.title}»',
        to: 'pq_${q.who}_0', hide: true, when: (s) => pqStage(s, q.who) == 0 && q.can(s)));
    nodes.add(n('pq_${q.who}_0', q.intro, fx: [
      flag('pq_${q.who}', 1),
      custom((h) => h.state.setFlag('day_now', h.state.day + 1)),
      if (q.who == 'eris') _base('pq_eris_base', 'elite_kills'),
      toast('Личное задание: ${q.title}. Шаги — в журнале.'),
    ]));
    for (var i = 0; i < q.steps.length; i++) {
      final step = q.steps[i];
      final last = i == q.steps.length - 1;
      choices.add(ch('${q.name} (личное): шаг выполнен',
          to: 'pq_${q.who}_${i + 1}', hide: true, when: (s) => pqStage(s, q.who) == i + 1 && withUs(s, q.who) && step.ready(s)));
      nodes.add(n('pq_${q.who}_${i + 1}', step.lines, fx: [
        custom((h) => h.state.setFlag('day_now', h.state.day + 1)),
        ...step.fx,
        flag('pq_${q.who}', i + 2),
        if (last) ...q.reward,
        if (last) toast('Задание «${q.title}» выполнено! ${q.rewardText}.'),
      ]));
    }
  }
  choices.add(ch('Фитц (личное): ещё раз урок ритма', hide: true,
      when: (s) => pqStage(s, 'fitz') == 2 && !s.flag('fitz_rhythm_ok') && withUs(s, 'fitz'),
      fx: [custom((h) => h.openLesson('rhythm', 'fitz_heal'))]));
  return (choices, nodes);
}

/// Побочные сцены личных заданий.
final List<Scene> personalScenes = [
  Scene('roxy_letter', [
    n('r0', [
      say('Торговка', 'Письмо в деревню Мигурдов? Далеко… Караван на Демонический континент уходит через неделю. Доставим.'),
      nar('Ты отдаёшь письмо. Почерк у Рокси аккуратный, а на конверте нарисована маленькая шляпа.'),
    ], fx: [flag('roxy_letter_sent')]),
  ]),
];
