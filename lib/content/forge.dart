/// Кузница Роа: что можно выковать и сколько стоит улучшение.
library;

class Recipe {
  const Recipe(this.result, this.mats, this.money, {this.note = ''});
  final String result;
  final Map<String, int> mats;
  final int money;
  final String note;
}

const List<Recipe> recipes = [
  Recipe('iron_sword', {'ore_iron': 3}, 120),
  Recipe('rapier', {'ore_iron': 2, 'ore_copper': 1}, 160),
  Recipe('iron_armor', {'ore_iron': 4, 'wolf_pelt': 2}, 220),
  Recipe('ring_power', {'ore_copper': 2, 'boar_tusk': 2}, 150),
  Recipe('swift_boots', {'wolf_pelt': 3, 'bat_wing': 2}, 120),
  Recipe('amulet_ward', {'crystal_shard': 2, 'treant_bark': 1}, 160),
  Recipe('silk_robe', {'spider_silk': 3, 'crystal_shard': 1}, 200),
  Recipe('katana', {'ore_iron': 3, 'ore_silver': 1, 'leader_fang': 1}, 300, note: 'Нужен клык вожака стаи'),
  Recipe('silver_staff', {'ore_silver': 2, 'crystal_shard': 2, 'eye_lens': 1}, 280),
];

/// Материалы для улучшения до уровня [to] (1..3).
Map<String, int> upgradeMats(int to) => switch (to) {
      1 => {'ore_iron': 1},
      2 => {'ore_iron': 2, 'ore_copper': 1},
      _ => {'ore_silver': 1, 'crystal_shard': 1},
    };

int upgradeMoney(int to) => switch (to) { 1 => 60, 2 => 150, _ => 320 };
