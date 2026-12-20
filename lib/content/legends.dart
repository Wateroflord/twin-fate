/// Легендарные монстры: о них рассказывает летописец Ольгерд в Шарии. Каждый — один раз, с уникальной добычей.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';

class Legend {
  const Legend(this.id, this.name, this.map, this.place, this.minChapter, this.rumor, this.reward);
  final String id;

  /// Имя монстра (как в бестиарии).
  final String name;

  /// Карта, где он появляется (точка legend), и как это место назвать.
  final String map;
  final String place;
  final int minChapter;
  final String rumor;
  final String reward;
}

const legends = <Legend>[
  Legend('legend_stag', 'Лесной Владыка', 'sharia_woods', 'лес за восточными воротами Шарии', 10,
      'В лесу за Шарией видели оленя с рогами из живых ветвей. Где он ступает — трава растёт на глазах. Охотники '
          'говорят: пока рядом его побеги, стрелы его не берут.',
      'Венец Владыки'),
  Legend('legend_yeti', 'Белый Ужас', 'north_road', 'северная дорога у Розенберга', 10,
      'На северной дороге пропадают обозы. Следы — как от медведя, только втрое больше, и пахнет морозом даже летом.',
      'Шкура Белого Ужаса'),
  Legend('legend_worm', 'Песчаный Левиафан', 'begaritt_dunes', 'дюны Бегарита', 11,
      'В дюнах Бегарита есть место, где песок дышит. Говорят, под ним спит червь длиной с караван. Он боится воды — '
          'там, где её отродясь не бывало.',
      'Зуб Левиафана'),
  Legend('legend_knight', 'Безголовый Рыцарь', 'asura_road', 'тракт на Арс', 14,
      'На тракте к Арсу по ночам скачет рыцарь без головы. Говорят, это гвардеец, которого Дариус велел казнить '
          'без суда. Он ищет справедливости — или хоть кого-то, кто его выслушает.',
      'Плащ Безголового'),
  Legend('legend_lich', 'Древний лич', 'catacombs_f2', 'катакомбы под Арсом (люк у южной стены)', 14,
      'Под Арсом — катакомбы старше самого королевства. Барды поют, что там спит маг времён Лапласа. Его жизнь '
          'спрятана в кристаллах: пока они целы, его не убить.',
      'Филактерия лича'),
  Legend('legend_rex', 'Каменный Тиран', 'stone_forest', 'Каменный лес на Демоническом континенте', 15,
      'В Каменном лесу демоны боятся одного: шагов, от которых трескаются окаменевшие деревья. Вожак всех ящеров. '
          'Его шкура — скала, вода её точит, а пробить сразу можно, только ударив вдвоём.',
      'Чешуя Тирана'),
  Legend('legend_deer', 'Инеистый олень', 'superd_forest', 'лес супердов в Бихейриле', 16,
      'В лесах Бихейрила на рассвете появляется белый олень с рогами из инея. Охотники, что гонятся за ним, '
          'возвращаются седыми. Говорят, сначала его берёт камень, а когда начинается вьюга — только огонь.',
      'Рога из инея'),
];

Legend? legendById(String id) {
  for (final l in legends) {
    if (l.id == id) return l;
  }
  return null;
}

/// Слух услышан.
bool heardOf(GameState s, String id) => s.flag('rumor_$id');

/// Монстр побеждён (бестиарий знает его).
bool legendBeaten(GameState s, String id) => s.bestiary.containsKey(id);

Scene buildChronicler() {
  final choices = <Choice>[];
  final nodes = <Node>[];
  for (final l in legends) {
    choices.add(ch('Слух: ${l.place}', to: l.id, hide: true, when: (s) => s.chapter >= l.minChapter && !heardOf(s, l.id)));
    nodes.add(n(l.id, [
      say('Летописец Ольгерд', l.rumor),
      say('Летописец Ольгерд', 'Победишь — принеси мне подробности. Я запишу. А тебе останется ${l.reward.toLowerCase()}.'),
    ], fx: [flag('rumor_${l.id}'), toast('Слух записан в журнал: ${l.name}')]));
  }
  return Scene('chronicler', [
    n('c0', [
      say('Летописец Ольгерд', 'Летописец Ольгерд, собиратель легенд. Хочешь услышать о чудовищах, которых нет в учебниках?'),
    ], choices: [
      ...choices,
      ch('(Новых слухов пока нет — загляни позже, когда повидаешь больше мира)',
          hide: true, when: (s) => legends.every((l) => heardOf(s, l.id) || s.chapter < l.minChapter)),
      ch('Пока'),
    ]),
    ...nodes,
  ]);
}

final List<Scene> legendScenes = [
  buildChronicler(),
  Scene('legend_lich_fight', [
    n('l0', [
      nar('Посреди зала — фигура в истлевшей мантии. По бокам светятся два зелёных кристалла, от них к ней тянутся нити.'),
      say('Рудеус', 'Филактерии. Его жизнь — в кристаллах. Сначала их!'),
    ], battle: const BattleCall('legend_lich', win: 'won', lose: 'lost')),
    n('won', [nar('Лич рассыпается пылью. Кристаллы гаснут. Впервые за тысячу лет в катакомбах тихо.')]),
    n('lost', [nar('Вас отбрасывает к лестнице. Лич снова неподвижен. Ждёт.')]),
  ]),
  Scene('crypt_lever_a', [
    n('a0', [nar('Ржавый рычаг в стене склепа.')], choices: [
      ch('Потянуть', when: noFlag('crypt_lever_a'), hide: true, fx: [flag('crypt_lever_a'), toast('Где-то лязгнула цепь (1 из 2)')]),
      ch('(Рычаг уже опущен)', when: hasFlag('crypt_lever_a'), hide: true),
      ch('Отойти'),
    ]),
  ]),
  Scene('crypt_lever_b', [
    n('b0', [nar('Второй рычаг, покрытый паутиной.')], choices: [
      ch('Потянуть', when: noFlag('crypt_lever_b'), hide: true, fx: [flag('crypt_lever_b'), toast('Где-то лязгнула цепь (2 из 2)')]),
      ch('(Рычаг уже опущен)', when: hasFlag('crypt_lever_b'), hide: true),
      ch('Отойти'),
    ]),
  ]),
  Scene('crypt_note', [
    n('n0', [
      nar('Табличка у входа, буквы почти стёрлись: «Две руки держат решётку. Опусти обе — и сойдёшь к тому, кто не умер».'),
    ]),
  ]),
  Scene('catacomb_hatch', [
    n('h0', [nar('Тяжёлый люк в мостовой. Из щели тянет холодом и сыростью.')], choices: [
      ch('Спуститься в катакомбы', to: 'go', when: hasFlag('ch14_done'), hide: true),
      ch('(Стража не пустит, пока в городе неспокойно)', when: noFlag('ch14_done'), hide: true),
      ch('Отойти'),
    ]),
    n('go', [nar('Ступени уходят во тьму.')], fx: [goTo('catacombs_f1', 'entry')]),
  ]),
];
