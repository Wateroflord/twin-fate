/// Арена, свой дом, состязания на ярмарке.
library;

import '../core/dialogue.dart';
import '../core/enemies.dart';
import '../core/game_state.dart';
import '../core/items.dart';
import '../core/magic.dart';
import '../core/ranks.dart';
import '../core/sword.dart';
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

/// Боссы для Зала воспоминаний: группа, главный враг (для бестиария), как назвать.
const memoryBosses = <(String, String, String)>[
  ('slime_king', 'slime_king', 'Король слизней'),
  ('cyclops', 'cyclops', 'Циклоп'),
  ('kidnappers', 'kidnap_boss', 'Главарь похитителей'),
  ('fire_spirit', 'fire_spirit', 'Дух огня'),
  ('ruin_guardian', 'ruin_guardian', 'Страж руин'),
  ('sand_giant', 'sand_giant', 'Песчаный великан'),
  ('kraken', 'kraken', 'Кракен'),
  ('frog_king', 'frog_king', 'Король жаб'),
  ('slaver_boss', 'slaver_boss', 'Хозяин рабского рынка'),
  ('ice_spirit', 'ice_spirit', 'Дух льда'),
  ('house_dolls', 'doll_queen', 'Королева кукол'),
  ('lab_guardian', 'lab_guardian', 'Страж лаборатории'),
  ('manatite_hydra', 'manatite_hydra', 'Манатитовая гидра'),
  ('summon_beast', 'summon_beast', 'Призванный зверь'),
  ('jaw_tengu', 'jaw_tengu', 'Тэнгу Красной Челюсти'),
  ('apostle_den', 'apostle_mage', 'Апостол Человека-Бога'),
  ('orsted_golem', 'orsted_golem', 'Голем Орстеда'),
  ('water_guardian', 'water_guardian', 'Водяной страж'),
  ('mad_archmage', 'mad_archmage', 'Безумный архимаг Кальдер'),
  ('arumanfi', 'arumanfi', 'Арманфи Светлый'),
  ('auber', 'auber', 'Северный император Обер Корвин'),
  ('nina_duel', 'nina', 'Нина Фарион'),
  ('atofe', 'atofe', 'Атофе'),
  ('stone_raid', 'stone_drake', 'Каменный дрейк'),
  ('spider_queen', 'spider_queen', 'Королева пещерных пауков'),
  ('gal_farion', 'gal_farion', 'Галл Фарион'),
  ('alexander', 'alexander', 'Александр'),
  ('geese_final', 'geese', 'Гиз'),
];

/// Череда боссов: пять иллюзий подряд, без отдыха между боями. Название, с какой главы, бои, приз.
const bossGauntlets = <(String, String, int, List<String>, int, String)>[
  ('small', 'Малая череда', 9, ['slime_king', 'cyclops', 'fire_spirit', 'kraken', 'ice_spirit'], 3000, 'gauntlet_ribbon'),
  ('great', 'Большая череда', 14, ['jaw_tengu', 'lab_guardian', 'manatite_hydra', 'water_guardian', 'mad_archmage'], 12000,
      'gauntlet_crown'),
];

/// Готов ли герой к испытанию на следующий ранг меча: школа → новый ранг.
Map<SwordSchool, int> swordExams(GameState s) {
  final h = s.hero;
  return {
    for (final sc in SwordSchool.values)
      if (h.swordXp[sc] case final xp? when rawRankForXp(xp) >= saintRank && rawRankForXp(xp) > (h.certs[sc.name] ?? 0))
        sc: rawRankForXp(xp),
  };
}

/// Испытание на ранг меча: бой с экзаменатором твоего уровня.
Scene buildSwordExam() => Scene('sword_exam', [
      n('x0', [
        say('Распорядитель', 'Испытание на ранг меча. Экзаменатор дерётся ровно на твоём уровне: не сильнее, но и не слабее.'),
      ], choices: [
        for (final sc in SwordSchool.values)
          ch('${sc.style}: испытание', to: 'go_${sc.name}', when: (s) => swordExams(s).containsKey(sc), hide: true),
        ch('В другой раз'),
      ]),
      for (final sc in SwordSchool.values) ...[
        n('go_${sc.name}', [nar('Экзаменатор молча кланяется и поднимает меч.')], fx: [
          custom((h) {
            h.state.setFlag('scale_from', 20);
            h.state.setFlag('scale_to', h.state.hero.level < 20 ? 20 : h.state.hero.level);
          }),
        ], battle: BattleCall('sword_exam', win: 'won_${sc.name}', lose: 'lost')),
        n('won_${sc.name}', [
          say('Экзаменатор', 'Достаточно. Меч не дрожит, ноги стоят, голова холодная. Ранг твой.'),
        ], fx: [
          custom((h) {
            final r = swordExams(h.state)[sc];
            if (r == null) return;
            h.state.hero.certs[sc.name] = r;
            h.toast('${sc.style}: ранг «${rankName(r)}»! Новый приём ждёт в бою.');
            h.addMoney(400 * r);
          }),
        ]),
      ],
      n('lost', [say('Экзаменатор', 'Ещё не сегодня. Приходи, когда меч станет частью руки.')], fx: [heal()]),
    ]);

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
  // Зал воспоминаний: маги арены воссоздают иллюзии побеждённых боссов — ради медалей испытаний.
  final memChoices = <Choice>[];
  for (final (g, boss, fallback) in memoryBosses) {
    final title = enemyById[boss]?.name ?? fallback;
    memChoices.add(ch(title, to: 'm_$g', hide: true, when: (s) => s.bestiary.containsKey(boss)));
    nodes.add(n('m_$g', [nar('Маги арены сплетают иллюзию. Из тумана на песок выходит $title — такой, каким ты его помнишь.')],
        battle: BattleCall(g, win: 'mw', lose: 'ml')));
  }
  nodes.add(n('mem', [
    say('Распорядитель', 'Зал воспоминаний! Наши маги воссоздадут любого врага, которого ты победил. Иллюзия бьёт по-настоящему, '
        'но проигрыш ничего не стоит. Ради медалей — самое то.'),
  ], choices: [...memChoices, ch('Не сейчас')]));
  // Череда боссов: бои идут подряд, раны и мана не восстанавливаются.
  final gauntletChoices = <Choice>[];
  for (final (id, title, minCh, groups, prize, reward) in bossGauntlets) {
    gauntletChoices.add(ch('$title: 5 боссов подряд (с главы $minCh)', to: 'g_${id}_0', when: (s) => s.chapter >= minCh));
    for (var i = 0; i < groups.length; i++) {
      final last = i == groups.length - 1;
      nodes.add(n('g_${id}_$i', [
        nar(i == 0
            ? 'Ворота закрываются за спиной. Маги арены поднимают посохи: пять иллюзий, одна за другой. Передышки не будет.'
            : 'Туман не успевает рассеяться — из него уже выходит следующий. Бой ${i + 1} из ${groups.length}.'),
      ], battle: BattleCall(groups[i], win: last ? 'g_${id}_win' : 'g_${id}_${i + 1}', lose: 'g_lose')));
    }
    nodes.add(n('g_${id}_win', [
      say('Распорядитель', 'ПЯТЬ ИЗ ПЯТИ! Трибуны такого не видели! $title пройдена!'),
    ], choices: [
      ch('Забрать приз', to: 'g_${id}_first', when: noFlag('gauntlet_$id'), hide: true),
      ch('Поклониться трибунам', to: 'g_again', when: hasFlag('gauntlet_$id'), hide: true),
    ]));
    nodes.add(n('g_${id}_first', [say('Распорядитель', 'Приз и памятная вещь — по праву твои.')],
        fx: [flag('gauntlet_$id'), money(prize), item(reward), heal()]));
  }
  nodes.add(n('g_again', [say('Распорядитель', 'Во второй раз приз — только слава. Зато какая!')], fx: [money(500), heal()]));
  nodes.add(n('g_lose', [say('Распорядитель', 'Череда оборвалась. Туман прощает — отдохни и попробуй с начала.')], fx: [heal()]));
  nodes.add(n('gauntlet', [
    say('Распорядитель', 'Череда боссов! Пять иллюзий подряд, без отдыха: раны и мана остаются. Зелья бери с собой.'),
  ], choices: [...gauntletChoices, ch('Не сейчас')]));
  // Отражение: бой с самим собой — после эпилога.
  nodes.add(n('mirror', [
    say('Распорядитель', 'Последнее, что у нас есть. Зеркало арены. Оно показывает бойцу его самого — со всей его силой. Ещё никто не победил.'),
    nar('Маги выкатывают на песок высокое тёмное зеркало. Твоё отражение смотрит на тебя — и делает шаг наружу.'),
  ], battle: const BattleCall('mirror_self', win: 'mirror_win', lose: 'mirror_lose')));
  nodes.add(n('mirror_win', [
    nar('Отражение улыбается твоей улыбкой, кивает — и рассыпается осколками. Один из них остаётся у тебя в руке.'),
    say('Распорядитель', '…Я тридцать лет ждал, что кто-то это сделает. Арена твоя. Навсегда.'),
  ], choices: [
    ch('Забрать осколок', to: 'mirror_first', when: noFlag('mirror_done'), hide: true),
    ch('Поклониться зеркалу', when: hasFlag('mirror_done'), hide: true),
  ]));
  nodes.add(n('mirror_first', [nar('Осколок тёплый. В нём всё ещё кто-то улыбается.')],
      fx: [flag('mirror_done'), item('mirror_shard'), money(20000)]));
  nodes.add(n('mirror_lose', [say('Распорядитель', 'Себя победить труднее всего. Зеркало подождёт.')]));
  nodes.add(n('mw', [say('Распорядитель', 'Блестяще! Иллюзия рассеялась. Медали записаны.')]));
  nodes.add(n('ml', [say('Распорядитель', 'Иллюзия взяла верх. Ничего, туман прощает. Приходи ещё.')]));
  return Scene('arena', [
    n('a0', [
      say('Распорядитель', 'Арена! Бои по рангам, призы, слава. Проиграешь — ничего не потеряешь, кроме гордости.'),
    ], choices: [
      ...choices,
      ch('Испытание на ранг меча', to: 'exam_go', when: (s) => swordExams(s).isNotEmpty, hide: true),
      ch('Зал воспоминаний: снова сразиться с боссом (медали)', to: 'mem', when: (s) => s.chapter >= 3, hide: true),
      ch('Череда боссов: пять подряд без отдыха', to: 'gauntlet', when: (s) => s.chapter >= 9, hide: true),
      ch('Зеркало арены: бой с самим собой', to: 'mirror', when: hasFlag('epilogue_done'), hide: true),
      ch('Ты уже чемпион. Пройтись по трибунам под овации', when: hasFlag('arena_champion'), hide: true,
          fx: [toast('Толпа скандирует твоё имя!')]),
      ch('Пока'),
    ]),
    n('exam_go', [nar('Распорядитель кивает на дальний круг песка.')], fx: [then('sword_exam')]),
    ...nodes,
  ]);
}

final List<Scene> systemScenes = [
  buildArena(),
  buildSwordExam(),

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
