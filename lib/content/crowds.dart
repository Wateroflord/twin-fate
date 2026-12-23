/// Кто ходит по улицам городов и сколько их (lib/core/crowd.dart).
library;

class CrowdDef {
  const CrowdDef(this.count, this.folk, {this.kids = const [], this.guards = const []});

  /// Сколько прохожих в разгар дня.
  final int count;
  final List<String> folk, kids, guards;
}

const Map<String, CrowdDef> crowds = {
  'buena': CrowdDef(5, ['villager_m', 'villager_f', 'farmer', 'old_woman'], kids: ['kid_bully', 'kid_b']),
  'roa': CrowdDef(11, ['townsman', 'townswoman', 'villager_m', 'villager_f', 'merchant', 'adv_m', 'adv_f', 'noble_m', 'old_woman'],
      kids: ['kid_b', 'kid_bully'], guards: ['guard']),
  'rikarisu': CrowdDef(11, ['demon_m', 'demon_f', 'demon_elder', 'demon_merchant', 'tengu', 'gladiator'], kids: ['demon_kid'], guards: ['demon_guard']),
  'wind_port': CrowdDef(9, ['sailor', 'demon_m', 'demon_f', 'townsman', 'townswoman', 'demon_merchant', 'fisher'], kids: ['demon_kid'], guards: ['guard']),
  'zant': CrowdDef(9, ['sailor', 'townsman', 'townswoman', 'merchant', 'monk', 'fisher', 'adv_m'], kids: ['kid_b'], guards: ['knight_gold']),
  'doldia': CrowdDef(6, ['beast_warrior', 'beast_girl', 'lion_boy']),
  'millishion': CrowdDef(13, ['townsman', 'townswoman', 'priest', 'monk', 'merchant', 'noble_m', 'adv_m', 'adv_f', 'old_woman', 'lion_boy'],
      kids: ['kid_b'], guards: ['knight_gold']),
  'rosenberg': CrowdDef(7, ['villager_m', 'villager_f', 'eskimo', 'adv_m', 'townswoman', 'priest'], kids: ['kid_b'], guards: ['north_guard']),
  'sharia': CrowdDef(12, ['townsman', 'townswoman', 'villager_f', 'priest', 'merchant', 'adv_m', 'adv_f', 'old_woman', 'demon_m', 'clerk'],
      kids: ['kid_b', 'kid_bully'], guards: ['guard']),
  'rapan': CrowdDef(11, ['demon_m', 'demon_f', 'demon_merchant', 'merchant', 'gladiator', 'townsman'], kids: ['demon_kid']),
  'ars': CrowdDef(13, ['noble_m', 'townswoman', 'townsman', 'merchant', 'adv_m', 'priest', 'old_woman', 'clerk'], kids: ['kid_b'], guards: ['guard', 'knight_gold']),
  'irel': CrowdDef(7, ['townsman', 'townswoman', 'villager_m', 'villager_f', 'farmer', 'adv_m'], kids: ['kid_b'], guards: ['guard']),
};

/// Доля дневной толпы в этот час: утром просыпаются, вечером расходятся, ночью почти никого.
double crowdShare(double hour) => switch (hour) {
      < 5 => 0.12,
      < 7 => 0.45,
      < 19 => 1,
      < 21 => 0.65,
      < 23 => 0.35,
      _ => 0.12,
    };
