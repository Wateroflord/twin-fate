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
  // Демонический континент
  Recipe('scale_armor', {'lizard_scale': 4, 'hyena_fang': 2}, 400),
  Recipe('demon_staff', {'crystal_shard': 3, 'ghost_dust': 2, 'ore_silver': 1}, 500),
  Recipe('flame_blade', {'flame_core': 1, 'katana': 1, 'ore_silver': 2}, 800, note: 'Сними изогнутый клинок перед ковкой'),
  Recipe('guardian_armor', {'guardian_steel': 1, 'scale_armor': 1}, 900, note: 'Сними чешуйчатую броню перед ковкой'),
  Recipe('giant_hammer', {'giant_core': 1, 'ore_silver': 3, 'lizard_scale': 2}, 1000),
  Recipe('tide_staff', {'kraken_ink': 1, 'demon_staff': 1, 'crystal_shard': 2}, 1100, note: 'Сними посох рогатого мага перед ковкой'),
  // Миллис
  Recipe('bear_coat', {'bear_pelt': 3, 'spider_silk': 2}, 500),
  Recipe('fang_blade', {'beast_fang': 1, 'ore_silver': 3, 'crystal_shard': 1}, 1300),
  Recipe('holy_robe', {'holy_fur': 1, 'spider_silk': 3, 'crystal_shard': 2}, 1300),
  // Королевство Драконов
  Recipe('dragon_mail', {'dragon_scale': 4, 'ore_silver': 3, 'bear_pelt': 1}, 1600),
  // Север
  Recipe('fur_cloak', {'bear_pelt': 3, 'frost_crystal': 1}, 1200),
  Recipe('frost_staff', {'frost_crystal': 1, 'crystal_shard': 3, 'ore_silver': 2}, 1800),
];

/// Зачарование оружия стихией: материалы и цена.
const Map<String, int> enchantMats = {'crystal_shard': 2, 'ghost_dust': 1};
const int enchantMoney = 250;

/// Материалы для улучшения до уровня [to] (1..5). +4 и +5 — для оружия глав 6–7.
Map<String, int> upgradeMats(int to) => switch (to) {
      1 => {'ore_iron': 1},
      2 => {'ore_iron': 2, 'ore_copper': 1},
      3 => {'ore_silver': 1, 'crystal_shard': 1},
      4 => {'ore_silver': 2, 'crystal_shard': 2, 'spider_silk': 1},
      _ => {'ore_silver': 3, 'crystal_shard': 3, 'bear_pelt': 1},
    };

int upgradeMoney(int to) => switch (to) { 1 => 60, 2 => 150, 3 => 320, 4 => 600, _ => 1000 };
