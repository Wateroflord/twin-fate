/// Арена: бои по рангам за призы. Проигрыш ничего не отнимает.
library;

class ArenaRank {
  const ArenaRank(this.title, this.group, this.minChapter, this.money, {this.item});
  final String title;
  final String group;
  final int minChapter;
  final int money;
  final String? item;
}

const List<ArenaRank> arenaRanks = [
  ArenaRank('Ранг E — волчья стая', 'arena_e', 3, 120),
  ArenaRank('Ранг D — разбойники с большой дороги', 'arena_d', 3, 220, item: 'potion'),
  ArenaRank('Ранг C — нежить старой шахты', 'arena_c', 4, 400),
  ArenaRank('Ранг B — звери пустошей', 'arena_b', 5, 700, item: 'mana_tea'),
  ArenaRank('Ранг A — пустынные головорезы', 'arena_a', 6, 1000),
  ArenaRank('Ранг S — охотники Великого леса', 'arena_s', 7, 1400, item: 'holy_water'),
  ArenaRank('Ранг SS — твари Королевства Драконов', 'arena_ss', 8, 1800),
  ArenaRank('Бой за титул — Чемпион Рагнар', 'arena_champ', 7, 3000, item: 'champion_belt'),
];
