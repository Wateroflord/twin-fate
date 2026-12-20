/// Улучшения дома Грейратов в Шарии: у Лилии. Каждая комната даёт постоянный бонус.
library;

import '../core/dialogue.dart';
import '../core/items.dart';

class HomeRoom {
  const HomeRoom(this.id, this.name, this.effects, this.costs);
  final String id;
  final String name;

  /// Что даёт каждый уровень.
  final List<String> effects;

  /// Цена каждого уровня: деньги и материалы.
  final List<(int, Map<String, int>)> costs;
}

const homeRooms = <HomeRoom>[
  HomeRoom('training', 'Тренировочный зал', ['+5% опыта в боях', '+10% опыта в боях'], [
    (3000, {'ore_iron': 4}),
    (9000, {'elite_core': 2, 'ore_silver': 2}),
  ]),
  HomeRoom('library', 'Библиотека', ['каждое утро: +10 опыта стихий близнецам', 'каждое утро: +20 опыта стихий'], [
    (2500, {'crystal_shard': 3}),
    (8000, {'manatite_shard': 1, 'crystal_shard': 3}),
  ]),
  HomeRoom('workshop', 'Мастерская', ['кузница и руны −15%', 'кузница и руны −30%'], [
    (3000, {'ore_iron': 3, 'ore_copper': 2}),
    (8000, {'elite_core': 1, 'ore_silver': 3}),
  ]),
  HomeRoom('pantry', 'Кладовая', ['каждое утро: зелье лечения', 'каждое утро: ещё сильное зелье и отвар маны'], [
    (2000, {'herb': 5}),
    (6000, {'honey': 3, 'herb': 5}),
  ]),
];

String _cost((int, Map<String, int>) c) =>
    [formatMoney(c.$1), ...c.$2.entries.map((e) => '${itemById[e.key]?.name ?? e.key} ×${e.value}')].join(', ');

Scene buildHomeUpgrades() {
  final choices = <Choice>[];
  final built = <Choice>[];
  for (final r in homeRooms) {
    for (var lv = 0; lv < r.costs.length; lv++) {
      final level = lv;
      choices.add(ch('${r.name} → ур. ${lv + 1}: ${r.effects[lv]} (${_cost(r.costs[lv])})',
          to: 'u0', hide: true, when: (s) => s.flagValue('home_${r.id}') == level, fx: [custom((h) => h.upgradeHome(r.id))]));
    }
    // готовые комнаты — просто строкой; выбор закрывает разговор
    built.add(ch('✓ ${r.name}: всё построено (${r.effects.last})',
        hide: true, when: (s) => s.flagValue('home_${r.id}') >= r.costs.length));
  }
  return Scene('home_upgrades', [
    n('u0', [
      say('Лилия', 'Дом большой, господин. Если позволите — можно обустроить комнаты. Каждая будет полезна.'),
    ], choices: [...choices, ch('Не сейчас'), ...built]),
  ]);
}
