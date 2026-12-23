/// Охота за наградами: объявления о розыске сильных монстров на досках гильдий.
library;

import '../core/world.dart';

class Bounty {
  const Bounty(this.id, this.title, this.where, this.map, this.point, this.group, this.sprite, this.minChapter, this.money,
      {this.item});
  final String id;
  final String title;
  final String where;
  final String map;
  final String point;
  final String group;
  final String sprite;
  final int minChapter;
  final int money;
  final String? item;

  /// id монстра на карте (в state.defeated после победы).
  String get spawnId => 'bounty_$id';
}

const List<Bounty> bounties = [
  Bounty('wolf', 'Седой вожак', 'лес у Буэны, северо-восток', 'forest', 'bounty', 'elite_wolf', 'mob:pack_leader', 2, 400,
      item: 'potion'),
  Bounty('slime', 'Королевский желатин', 'старая шахта, дальние штольни', 'mine', 'bounty', 'elite_slime', 'boss:boss_slime', 4,
      700, item: 'crystal_shard'),
  Bounty('lizard', 'Каменный василиск', 'пустоши, западный край', 'wasteland', 'bounty', 'elite_lizard', 'mob:lizard2', 5, 1000,
      item: 'mana_tea'),
  Bounty('bandit', 'Пустынный бей', 'пустыня, у стоянки каравана', 'desert', 'bounty', 'elite_bandit', 'char:demon_m', 6,
      1400, item: 'ore_silver'),
  Bounty('bear', 'Медведь-людоед', 'Великий лес, восток', 'great_forest', 'bounty', 'elite_bear', 'mob:bear', 7, 1800,
      item: 'bear_pelt'),
  Bounty('drake', 'Огненный дракон-подросток', 'Красная Челюсть, у стоянки', 'red_jaw', 'bounty', 'elite_drake',
      'boss:fire_dragon', 8, 2400, item: 'dragon_scale'),
  Bounty('slime2', 'Ледяной король слизней', 'северная дорога, северо-восток', 'north_road', 'bounty_n', 'elite_slime2',
      'boss:boss_slime2', 9, 3000, item: 'frost_crystal'),
];

final Map<String, Bounty> bountyById = {for (final b in bounties) b.id: b};

/// Монстры из розыска на карте: появляются, когда объявление взято.
List<SpawnDef> bountySpawns(String map) => [
      for (final b in bounties)
        if (b.map == map)
          SpawnDef(
              id: b.spawnId,
              point: b.point,
              group: b.group,
              sprite: b.sprite,
              respawnDays: -1,
              wander: 1,
              aggro: 3,
              when: (s) => s.flagValue('bty_${b.id}') == 1),
    ];
