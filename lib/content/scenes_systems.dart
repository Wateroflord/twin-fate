/// Арена, свой дом, состязания на ярмарке.
library;

import '../core/dialogue.dart';
import '../core/game_state.dart';
import '../core/items.dart';
import '../core/magic.dart';
import 'arena.dart';
import 'collections.dart';
import 'scenes_party.dart';

/// Цены на дом и мебель (медные).
const int housePrice = 3000;
const Map<String, int> furniturePrices = {'house_bed': 500, 'house_garden': 800, 'house_shelf': 1000};
const Map<String, String> furnitureNames = {
  'house_bed': 'Большая кровать (отдых: +20% опыта на следующий день)',
  'house_garden': 'Грядка у окна (травы и мёд каждый день)',
  'house_shelf': 'Полка трофеев (каждый день — немного знаний о магии)',
};

int arenaRank(GameState s) => s.flagValue('arena_rank');

Scene buildArena() {
  final nodes = <Node>[];
  final choices = <Choice>[];
  for (var i = 0; i < arenaRanks.length; i++) {
    final r = arenaRanks[i];
    choices.add(ch('Бой: ${r.title} (приз ${formatMoney(r.money)})',
        to: 'r$i',
        hide: true,
        when: (s) => arenaRank(s) == i && s.chapter >= r.minChapter));
    choices.add(ch('(${r.title} — откроется в главе ${r.minChapter})',
        hide: true, when: (s) => arenaRank(s) == i && s.chapter < r.minChapter));
    nodes.add(n('r$i', [
      nar(i == arenaRanks.length - 1
          ? 'Трибуны встают. На песок выходит Рагнар — гора мышц в золотом шлеме. Толпа скандирует его имя.'
          : 'Гонг! Ворота напротив поднимаются, толпа ревёт.'),
    ], battle: BattleCall(r.group, win: 'w$i', lose: 'l$i')));
    nodes.add(n('w$i', [
      say('Распорядитель', i == arenaRanks.length - 1
          ? 'НЕВЕРОЯТНО! Новый чемпион арены! Пояс — твой!'
          : 'Победа! ${r.title} — пройден! Держи приз.'),
    ], fx: [
      flag('arena_rank', i + 1),
      money(r.money),
      if (r.item != null) item(r.item!),
      if (i == arenaRanks.length - 1) flag('arena_champion'),
    ]));
    nodes.add(n('l$i', [say('Распорядитель', 'Неплохо, но не сегодня. Подлечись и приходи ещё — бой ждёт.')]));
  }
  return Scene('arena', [
    n('a0', [
      say('Распорядитель', 'Арена! Бои по рангам, призы, слава. Проиграешь — ничего не потеряешь, кроме гордости.'),
    ], choices: [
      ...choices,
      ch('Ты уже чемпион. Пройтись по трибунам под овации', when: hasFlag('arena_champion'), hide: true,
          fx: [toast('Толпа скандирует твоё имя!')]),
      ch('Пока'),
    ]),
    ...nodes,
  ]);
}

final List<Scene> systemScenes = [
  buildArena(),

  // ------------------------------------------------------------------ дом
  Scene('house_for_sale', [
    n('h0', [nar('На двери табличка: «ПРОДАЁТСЯ. Спросить у риелтора рядом».')]),
  ]),
  Scene('realtor', [
    n('r0', [say('Риелтор', 'Дом с печью, двумя окнами и крепкой дверью! Для героя — по особой цене.')], choices: [
      ch('Купить дом (${formatMoney(housePrice)})', to: 'buy',
          when: (s) => !s.flag('house_owned') && s.money >= housePrice, hide: true),
      ch('(Дом стоит ${formatMoney(housePrice)} — пока не хватает)', when: (s) => !s.flag('house_owned') && s.money < housePrice,
          hide: true),
      for (final f in furniturePrices.keys)
        ch('${furnitureNames[f]} — ${formatMoney(furniturePrices[f]!)}',
            to: f,
            hide: true,
            when: (s) => s.flag('house_owned') && !s.flag(f) && s.money >= furniturePrices[f]!),
      ch('Пока'),
    ]),
    n('buy', [
      say('Риелтор', 'Поздравляю! Ключи — твои. Один подходит ко всем нашим домам — в Роа и в Миллишионе. Сундук внутри — общий.'),
    ], fx: [money(-housePrice), flag('house_owned')]),
    for (final f in furniturePrices.keys)
      n(f, [say('Риелтор', 'Доставим сегодня же! Плотники уже несут.')], fx: [money(-furniturePrices[f]!), flag(f)]),
  ]),
  Scene('house_storage', [
    n('s0', [
      nar('Большой дубовый сундук. Что положишь сюда — найдёшь в любом своём доме.'),
    ], choices: [
      ch('Сложить все материалы', to: 'put'),
      ch('Забрать всё из сундука', to: 'take', when: (s) => s.storage.isNotEmpty, need: 'сундук пуст'),
      ch('Посмотреть, что внутри', to: 'look', when: (s) => s.storage.isNotEmpty, hide: true),
      ch('Закрыть'),
    ]),
    n('put', [nar('Ты раскладываешь руду, шкуры и кристаллы по полкам сундука.')], fx: [
      custom((h) {
        final s = h.state;
        var n = 0;
        for (final e in s.items.entries.toList()) {
          if (itemById[e.key]?.kind == ItemKind.material && e.value > 0) {
            s.storage[e.key] = (s.storage[e.key] ?? 0) + e.value;
            s.items.remove(e.key);
            n += e.value;
          }
        }
        h.toast(n == 0 ? 'Материалов в сумке нет.' : 'В сундук: $n шт.');
      }),
    ]),
    n('take', [nar('Ты забираешь всё обратно в сумку.')], fx: [
      custom((h) {
        final s = h.state;
        s.storage.forEach((k, v) => s.addItem(k, v));
        final n = s.storage.values.fold<int>(0, (a, v) => a + v);
        s.storage.clear();
        h.toast('Из сундука: $n шт.');
      }),
    ]),
    n('look', [nar('В сундуке лежит всякое.')], fx: [
      custom((h) {
        final s = h.state;
        h.toast(s.storage.entries.map((e) => '${itemById[e.key]?.name ?? e.key} ×${e.value}').join(', '));
      }),
    ]),
  ]),
  Scene('house_bed_s', [
    n('b0', [nar('Своя кровать. Пахнет свежим бельём и деревом. Лучше любой таверны.')], choices: [
      partyTalkChoice(),
      ch('Спать до утра (отдохнуть как следует)', fx: [
        custom((h) => h.sleep()),
        custom((h) => h.state.setFlag('rested_day', h.state.day + 1)),
        toast('Ты отлично выспался: весь день +20% опыта.'),
      ]),
      ch('Сохранить игру', fx: [custom((h) => h.openSaveMenu())]),
      ch('Отойти'),
    ]),
  ]),
  Scene('house_garden', [
    n('g0', [nar('Грядка у окна. Травы тянутся к солнцу, над цветами жужжит пчела.')], choices: [
      ch('Собрать урожай', to: 'harvest', when: (s) => s.flagValue('garden_day') != s.day + 1, need: 'завтра'),
      ch('Отойти'),
    ]),
    n('harvest', [nar('Три пучка трав и сота мёда. Пахнет летом.')], fx: [
      item('herb', 3),
      item('honey'),
      custom((h) => h.state.setFlag('garden_day', h.state.day + 1)),
    ]),
  ]),
  Scene('house_shelf', [
    n('s0', [nar('Полка трофеев. Здесь — то, чем можно гордиться.')], fx: [
      custom((h) {
        final s = h.state;
        final ach = s.flags.keys.where((k) => k.startsWith('ach_')).length;
        h.toast('Достижений: $ach · карточек монстров: ${totalCards(s)} · сокровищ: ${treasuresFound(s)}/${treasureIds.length}');
      }),
    ], choices: [
      ch('Почитать книги с полки', to: 'read', when: (s) => s.flagValue('shelf_day') != s.day + 1, need: 'завтра'),
      ch('Отойти'),
    ]),
    n('read', [nar('Старый трактат о стихиях. Пара страниц — и в голове проясняется.')], fx: [
      magic(MagicElement.water, 8),
      magic(MagicElement.fire, 8),
      custom((h) => h.state.setFlag('shelf_day', h.state.day + 1)),
    ]),
  ]),

  // ------------------------------------------------------------------ ярмарка
  Scene('fair', [
    n('f0', [
      say('Распорядитель ярмарки', 'Состязания! Стрельба из лука и скачки. Двадцать медных за попытку — и приз лучшим!'),
    ], choices: [
      ch('Стрельба из лука (20 медных)', when: (s) => s.money >= 20, need: '20 медных',
          fx: [money(-20), custom((h) => h.openContest('archery'))]),
      ch('Скачки (20 медных)', when: (s) => s.money >= 20, need: '20 медных',
          fx: [money(-20), custom((h) => h.openContest('race'))]),
      ch('Мои рекорды', to: 'rec'),
      ch('Пока'),
    ]),
    n('rec', [nar('Распорядитель листает толстую книгу рекордов.')], fx: [
      custom((h) {
        final s = h.state;
        final a = s.flagValue('best_archery');
        final r = s.flagValue('best_race');
        h.toast('Лук: лучший счёт ${a == 0 ? '—' : a}/50 · скачки: ${r == 0 ? '—' : '$r-е место'}');
      }),
    ]),
  ]),
];
