/// Значки заклинаний, приёмов и команд боя — одни и те же в меню и в бою.
library;

import '../core/magic.dart';
import '../core/sword.dart';

const Map<MagicElement, List<String>> _spells = {
  MagicElement.fire: ['sp_fire', 'sp_fire3', 'sp_fire2', 'sp_explosion'],
  MagicElement.water: ['sp_water', 'sp_ice', 'sp_water2', 'sp_mist'],
  MagicElement.wind: ['sp_wind', 'sp_mist', 'sp_thunder', 'sp_cut'],
  MagicElement.earth: ['sp_rock', 'sp_rock2', 'sp_shield', 'sp_upgrade'],
  MagicElement.heal: ['sp_heal', 'sp_light', 'sp_plant', 'sp_light2'],
};

const Map<SwordSchool, List<String>> _techs = {
  SwordSchool.swordGod: ['sp_attack_up', 'sp_cut', 'guard', 'sp_weapon'],
  SwordSchool.waterGod: ['sp_counter', 'sp_shield', 'sp_water', 'sp_light2'],
  SwordSchool.northGod: ['sp_camo', 'act_punch', 'sp_mist', 'sp_luck'],
};

final Map<String, String> _spellById = {
  for (final e in MagicElement.values)
    for (final (i, s) in spellsOf(e).indexed) s.id: (_spells[e] ?? const ['sp_light'])[i % (_spells[e]?.length ?? 1)],
};

final Map<String, String> _techById = {
  for (final c in SwordSchool.values)
    for (final (i, t) in techniques.where((t) => t.school == c && t.perk == null).indexed) t.id: _techs[c]![i % 4],
};

String spellIcon(String id) => _spellById[id] ?? 'sp_light';
String techIcon(String id) => _techById[id] ?? 'sp_counter';
