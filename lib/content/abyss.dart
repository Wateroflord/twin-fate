/// Бездна — бесконечное подземелье у поляны в лесу за Шарией. Этажи идут один за другим без отдыха,
/// враги с каждым этажом сильнее. Каждый пятый этаж — страж, за ним костёр: отдых, награда и точка возврата.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';

/// Обычные этажи: группа врагов и уровень, на который она рассчитана в сюжете.
const abyssFloors = <(String, int)>[
  ('wolves2', 2),
  ('skulls', 10),
  ('hyenas', 10),
  ('bears', 14),
  ('snow_wolves', 18),
  ('frost_bears', 18),
  ('scorpions3', 23),
  ('mummies', 23),
  ('tower_mix', 25),
  ('stone_lizards', 31),
  ('cave_spiders', 33),
  ('forest_wolves', 33),
];

/// Стражи каждого пятого этажа.
const abyssBosses = <(String, int)>[
  ('slime_king', 4),
  ('cyclops', 8),
  ('fire_spirit', 10),
  ('ice_spirit', 18),
  ('lab_guardian', 23),
  ('spider_queen', 33),
];

/// Особые награды за глубину (один раз).
const abyssPrizes = <int, String>{10: 'abyss_ring', 20: 'abyss_mantle', 30: 'abyss_heart'};

int abyssFloor(GameState s) => s.flagValue('abyss_floor');
int abyssBest(GameState s) => s.flagValue('abyss_best');
int abyssCamp(GameState s) => s.flagValue('abyss_camp');

bool _isBossFloor(int f) => f > 0 && f % 5 == 0;

/// Уровень, на который рассчитан этаж.
int abyssLevel(int floor) => 8 + (floor * 5) ~/ 2;

/// Группа врагов этажа и её «родной» уровень.
(String, int) abyssGroup(int floor) => _isBossFloor(floor)
    ? abyssBosses[(floor ~/ 5 - 1) % abyssBosses.length]
    : abyssFloors[(floor - 1 - floor ~/ 5) % abyssFloors.length];

Effect _start(int Function(GameState s) from) => custom((h) {
      final f = from(h.state);
      h.state.setFlag('abyss_floor', f);
      h.toast('Бездна: этаж $f');
    });

Effect _arm() => flag('abyss_run');

Effect _cleared() => custom((h) {
      final s = h.state;
      final f = abyssFloor(s);
      s.flags.remove('abyss_run');
      if (f > abyssBest(s)) s.setFlag('abyss_best', f);
      h.addMoney(40 * f);
      if (_isBossFloor(f)) {
        s.setFlag('abyss_camp', f > abyssCamp(s) ? f : abyssCamp(s));
        h.healParty();
        h.addMoney(400 * f);
        h.giveItem('elixir');
        final prize = abyssPrizes[f];
        if (prize != null && !s.flag('abyss_prize_$f')) {
          s.setFlag('abyss_prize_$f');
          h.giveItem(prize);
        }
      }
      s.setFlag('abyss_floor', f + 1);
      h.toast(_isBossFloor(f) ? 'Этаж $f пройден. Костёр: отряд отдохнул, точка возврата сохранена.' : 'Этаж $f пройден.');
    });

Effect _fell() => custom((h) {
      final s = h.state;
      s.flags.remove('abyss_run');
      h.healParty();
      h.toast('Бездна выбросила вас наверх. Рекорд: этаж ${abyssBest(s)}.');
    });

Scene buildAbyss() {
  final nodes = <Node>[];
  final go = <Choice>[];
  for (var i = 0; i < abyssFloors.length; i++) {
    go.add(ch('Спуститься на этаж', to: 'f$i', hide: true, when: (s) {
      final f = abyssFloor(s);
      return !_isBossFloor(f) && (f - 1 - f ~/ 5) % abyssFloors.length == i;
    }));
    nodes.add(n('f$i', [nar('Ступени уходят вниз. Внизу кто-то ждёт.')],
        fx: [_arm()], battle: BattleCall(abyssFloors[i].$1, win: 'won', lose: 'lost')));
  }
  for (var j = 0; j < abyssBosses.length; j++) {
    go.add(ch('Спуститься к стражу этажа', to: 'b$j', hide: true, when: (s) {
      final f = abyssFloor(s);
      return _isBossFloor(f) && (f ~/ 5 - 1) % abyssBosses.length == j;
    }));
    nodes.add(n('b$j', [nar('Зал шире прежних. Посреди него — страж этажа. За его спиной теплится костёр.')],
        fx: [_arm()], battle: BattleCall(abyssBosses[j].$1, win: 'won', lose: 'lost')));
  }
  return Scene('abyss', [
    n('a0', [
      nar('Кристалл на краю поляны гудит. Под ним — трещина в земле, а в трещине — ступени. Очень много ступеней.'),
      nar('Бездна. Этажи без конца, враги всё сильнее. Отдых — только у костров, на каждом пятом этаже.'),
    ], choices: [
      ch('Спуститься с первого этажа', to: 'go', fx: [_start((s) => 1)]),
      ch('Спуститься от последнего костра', to: 'go', when: (s) => abyssCamp(s) > 0, hide: true,
          fx: [_start((s) => abyssCamp(s) + 1)]),
      ch('Посмотреть рекорд', to: 'best'),
      ch('Отойти'),
    ]),
    n('best', [nar('На кристалле выцарапаны зарубки — по одной за каждый пройденный этаж.')],
        fx: [custom((h) => h.toast('Рекорд Бездны: этаж ${abyssBest(h.state)}. Костёр: этаж ${abyssCamp(h.state)}.'))]),
    n('go', [nar('Темно. Пахнет камнем и старой магией.')], choices: [
      ...go,
      ch('Вернуться наверх'),
    ]),
    n('won', [nar('Тишина. Внизу — ещё ступени.')], fx: [_cleared()], choices: [
      ch('Дальше вниз', to: 'go'),
      ch('Вернуться наверх (начать можно будет от последнего костра)'),
    ]),
    n('lost', [nar('Темнота смыкается — и выплёвывает вас на траву у кристалла. Живых. Бездна никого не держит.')],
        fx: [_fell()]),
    ...nodes,
  ]);
}
