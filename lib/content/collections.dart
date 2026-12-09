/// Коллекции: карточки монстров (выпадают после нескольких побед над видом) и сокровища.
library;

import '../core/game_state.dart';
import '../core/items.dart';

class CardSet {
  const CardSet(this.id, this.title, this.enemies, this.money, {this.item, this.need = 3});
  final String id;
  final String title;
  final List<String> enemies;
  final int money;
  final String? item;

  /// Сколько побед над видом нужно для карточки.
  final int need;
}

const List<CardSet> cardSets = [
  CardSet('buena', 'Леса Буэны', ['wolf', 'rabbit', 'boar', 'slime', 'mushroom', 'snake', 'treant'], 300, item: 'charm'),
  CardSet('mine', 'Старая шахта', ['bat', 'spider', 'skeleton', 'eye', 'goblin'], 500, item: 'mana_tea'),
  CardSet('demon', 'Демонический континент', ['lizard', 'hyena', 'flying_skull', 'ruin_ghost', 'larva'], 800),
  CardSet('desert', 'Пустыня и порт', ['monitor', 'sand_mole', 'desert_bandit', 'smuggler'], 900, item: 'hero_feast'),
  CardSet('forest', 'Великий лес', ['forest_bear', 'web_spider', 'thief_racoon', 'river_kappa', 'slaver'], 1200),
  CardSet('dragon', 'Королевство Драконов', ['red_drake', 'raptor', 'crag_owl'], 1500, item: 'dragon_scale'),
  CardSet('bosses', 'Боссы', ['slime_king', 'cyclops', 'fire_spirit', 'ruin_guardian', 'sand_giant', 'kraken', 'frog_king',
    'slaver_boss', 'jaw_tengu'], 4000, need: 1),
];

final Map<String, CardSet> cardSetById = {for (final c in cardSets) c.id: c};

bool hasCard(GameState s, String enemyId, int need) => (s.bestiary[enemyId] ?? 0) >= need;
int cardsIn(GameState s, CardSet c) => c.enemies.where((e) => hasCard(s, e, c.need)).length;
bool setComplete(GameState s, CardSet c) => cardsIn(s, c) == c.enemies.length;
int totalCards(GameState s) => cardSets.fold(0, (a, c) => a + cardsIn(s, c));
int treasuresFound(GameState s) => treasureIds.where((t) => s.flag('treasure_$t')).length;

/// Награда за все сокровища.
const int treasureReward = 3000;
