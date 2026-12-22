/// Сила боссов: во сколько раз их здоровье и удары отличаются от записанных в enemies.dart.
/// Числа подобраны ботом (test/calibrate.dart): с толковой игрой бой идёт 5–9 раундов и в худший момент
/// у отряда остаётся около 55–65% здоровья.
library;

import 'enemies.dart';

class BossTune {
  const BossTune(this.hp, this.atk);
  final double hp;
  final double atk;
}

const _plain = BossTune(1, 1);

const Map<String, BossTune> bossTunes = {
  'pack_leader': BossTune(3.26, 1.21),
  'slime_king': BossTune(2.48, 1.69),
  'cyclops': BossTune(2.27, 1.28),
  'elite_wolf': BossTune(1.2, 1.08),
  'elite_slime': BossTune(0.9, 0.95),
  'kidnappers': BossTune(1.89, 1.35),
  'ruin_guardian': BossTune(2.48, 2.14),
  'fire_spirit': BossTune(3.57, 1.69),
  'elite_lizard': BossTune(1.32, 1.69),
  'smugglers': BossTune(3.57, 1.79),
  'kraken': BossTune(1.32, 2.14),
  'sand_giant': BossTune(3.57, 1.79),
  'elite_bandit': BossTune(1.0, 1.79),
  'slaver_boss': BossTune(1.89, 2.14),
  'paul_fight': BossTune(3.57, 2.48),
  'frog_king': BossTune(2.48, 1.69),
  'elite_bear': BossTune(1.73, 1.69),
  'jaw_tengu': BossTune(1.09, 1.79),
  'elite_drake': BossTune(0.9, 1.51),
  'arena_champ': BossTune(0.8, 1.14),
  'snow_wolves_den': BossTune(2.07, 1.69),
  'ice_spirit': BossTune(2.48, 1.6),
  'elite_slime2': BossTune(0.9, 1.79),
  'linia_pursena': BossTune(1.89, 1.89),
  'cliff_duel': BossTune(1.89, 1.69),
  'summon_beast': BossTune(1.44, 1.51),
  'duel_r3': BossTune(3.91, 1.79),
  'duel_final': BossTune(3.26, 1.69),
  'exam_golem': BossTune(3.57, 2.24),
  'legend_stag': BossTune(0.9, 1.89),
  'legend_yeti': BossTune(1.2, 1.6),
  'lab_guardian': BossTune(2.07, 1.43),
  'manatite_hydra': BossTune(1.0, 1.69),
  'legend_worm': BossTune(1.32, 1.51),
  'house_dolls': BossTune(2.27, 1.43),
  'orsted13': BossTune(1.0, 1.51),
  'apostle_den': BossTune(1.5, 1.45),
  'orsted_golem': BossTune(1.2, 1.43),
  'water_guardian': BossTune(1.73, 1.35),
  'mad_archmage': BossTune(1.73, 1.69),
  'nina_duel': BossTune(2.48, 2.12),
  'arumanfi': BossTune(0.8, 2.67),
  'knights_trapped': BossTune(1.4, 1.35),
  'auber': BossTune(1.58, 1.72),
  'reida': BossTune(1.0, 1.6),
  'knights_open': BossTune(2.98, 1.28),
  'reida_short': BossTune(1.0, 2.37),
  'legend_knight': BossTune(2.98, 1.6),
  'legend_lich': BossTune(3.57, 1.43),
  'atofe': BossTune(2.72, 1.38),
  'stone_raid': BossTune(2.27, 2.14),
  'legend_rex': BossTune(2.72, 1.35),
  'biheiril_army': BossTune(1.73, 1.79),
  'biheiril_army_trap': BossTune(2.07, 1.89),
  'spider_queen': BossTune(1.2, 1.6),
  'biheiril_army_big': BossTune(1.2, 1.79),
  'gal_farion': BossTune(1.2, 2.3),
  'ogre_god': BossTune(1.0, 1.89),
  'alexander': BossTune(0.8, 1.03),
  'geese_final': BossTune(1.32, 1.85),
  'legend_deer': BossTune(0.8, 1.6),
};

/// Обычные монстры: общий множитель по главам (1 — как записано).
const List<BossTune> fieldTunes = [
  _plain, _plain, _plain, BossTune(1.1, 1.1), BossTune(1.25, 1.3), // 0–4
  BossTune(1.45, 1.6), BossTune(1.5, 1.6), BossTune(1.5, 1.6), BossTune(1.5, 1.6), // 5–8
  BossTune(1.25, 1.3), BossTune(1.3, 1.5), BossTune(1.25, 1.6), BossTune(1.35, 1.6), // 9–12
  BossTune(1.3, 1.4), BossTune(1.15, 1.2), BossTune(1.4, 1.4), BossTune(1.25, 1.3), // 13–16
];

/// Временные множители вместо таблицы (только для настройки ботом).
final Map<String, BossTune> tuneOverrides = {};

BossTune tuneFor(EncounterGroup g, int chapter) {
  final o = tuneOverrides[g.boss ? g.id : 'field$chapter'];
  if (o != null) return o;
  if (g.boss) return bossTunes[g.id] ?? _plain;
  return chapter < fieldTunes.length ? fieldTunes[chapter] : _plain;
}
