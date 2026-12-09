/// Алхимия: зелья из трав и материалов. Рецепты открываются с опытом алхимика.
library;

class Brew {
  const Brew(this.result, this.ingredients, this.level, {this.count = 1});
  final String result;
  final Map<String, int> ingredients;

  /// С какого уровня алхимии доступно.
  final int level;
  final int count;
}

const List<Brew> brews = [
  Brew('potion', {'herb': 2}, 1),
  Brew('antidote', {'herb': 1, 'nut': 1}, 1),
  Brew('mana_brew', {'herb': 1, 'crystal_shard': 1}, 2),
  Brew('hi_potion', {'potion': 2, 'honey': 1}, 2),
  Brew('panacea', {'antidote': 1, 'holy_water': 1}, 3),
  Brew('mana_water', {'ghost_dust': 1, 'herb': 1}, 3, count: 2),
  Brew('elixir', {'hi_potion': 1, 'mana_brew': 1, 'frost_crystal': 1}, 5),
  Brew('elixir', {'hi_potion': 1, 'mana_brew': 1, 'holy_fur': 1}, 5),
];

/// Уровень алхимии (1..5): каждые 4 варки — новый уровень.
int alchemyLevel(int brewed) => (1 + brewed ~/ 4).clamp(1, 5);
