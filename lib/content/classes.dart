/// Пути героя: с 10-го уровня — Мечник, Маг, Страж или Ловкач; на 20-м путь усиливается.
/// Путь — особые «таланты» героя ('class_…', 'class2_…'), очков не тратит. Сменить можно в гильдии за плату.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';

const heroClasses = ['sword', 'mage', 'guard', 'rogue'];

String classTitle(String c, bool tier2) => switch (c) {
      'sword' => tier2 ? 'Мастер клинка' : 'Мечник',
      'mage' => tier2 ? 'Магистр' : 'Маг',
      'guard' => tier2 ? 'Бастион' : 'Страж',
      _ => tier2 ? 'Тень' : 'Ловкач',
    };

String classDesc(String c, bool tier2) => switch (c) {
      'sword' => tier2
          ? 'атака +20%, приёмы перезаряжаются на раунд быстрее и сбивают на 1 стойки больше'
          : 'атака +12%, приёмы меча перезаряжаются на раунд быстрее',
      'mage' => tier2 ? 'сила магии +20%, заклинания на 2 маны дешевле' : 'сила магии +12%, заклинания на 1 ману дешевле',
      'guard' => tier2
          ? 'защита +30%, здоровье +20%; в защите вызывает врагов на себя и прикрыт щитом'
          : 'защита +20%, здоровье +10%; в защите вызывает врагов на себя',
      _ => tier2
          ? 'ловкость +35%, первый удар в бою двойной, по оглушённым и пробитым — +50%'
          : 'ловкость +25%, первый обычный удар в бою — двойной (из засады)',
    };

/// Сколько стоит сменить путь в гильдии.
int classChangePrice(GameState s) => 300 + s.hero.level * 20;

Effect _setClass(String c) => custom((h) {
      final hero = h.state.hero;
      final tier2 = hero.classTier2 || hero.level >= 20;
      hero.perks.removeWhere((p) => p.startsWith('class_') || p.startsWith('class2_'));
      hero.perks.add('class_$c');
      if (tier2) hero.perks.add('class2_$c');
      hero.clampVitals();
      h.toast('Путь: ${classTitle(c, tier2)}.');
    });

List<Choice> _classChoices({bool paid = false}) => [
      for (final c in heroClasses)
        ch('${classTitle(c, false)}: ${classDesc(c, false)}', to: 'done',
            when: (s) => s.hero.heroClass != c && (!paid || s.money >= classChangePrice(s)),
            hide: paid,
            fx: [
              if (paid) custom((h) => h.addMoney(-classChangePrice(h.state))),
              _setClass(c),
              flag('class_prompted'),
            ]),
    ];

final List<Scene> classScenes = [
  Scene('class_choice', [
    n('c0', [
      nar('После боя ты долго стоишь, разглядывая свои руки. Десятый уровень — пора решить, каким бойцом ты станешь.'),
      say('Рудеус', 'Брат, у тебя свой путь. Я — маг. А ты? Можно и передумать потом — гильдия поможет.'),
    ], choices: [
      ..._classChoices(),
      ch('Подумать позже (выбор останется в гильдии)', fx: [flag('class_prompted')]),
    ]),
    n('done', [nar('Решение принято. Тело уже чувствует разницу.')]),
  ]),
  Scene('class_up', [
    n('u0', [
      nar('Двадцатый уровень. То, что раньше требовало усилия, теперь получается само.'),
    ], fx: [
      custom((h) {
        final c = h.state.hero.heroClass;
        if (c == null) return;
        h.state.hero.perks.add('class2_$c');
        h.state.hero.clampVitals();
        h.toast('Путь усилен: ${classTitle(c, true)}!');
      }),
      flag('class2_prompted'),
    ]),
  ]),
  Scene('class_change', [
    n('g0', [
      say('Мастер гильдии', 'Сменить путь? Можно. Наставник, тренировки, бумаги — всё вместе выйдет в копеечку.'),
      nar('Цена — 300 медных и ещё по 20 за каждый уровень героя.'),
    ], choices: [
      ..._classChoices(paid: true),
      ch('(Сменить путь стоит денег — цена растёт с уровнем)', when: (s) => s.money < classChangePrice(s), hide: true),
      ch('Не сейчас'),
    ]),
    n('done', [say('Мастер гильдии', 'Готово. Только не жалуйся, если старые привычки будут мешать первую неделю.')]),
  ]),
];
