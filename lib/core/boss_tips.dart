/// Советы после поражения: складываются из того, что игра знает о враге.
library;

import 'enemies.dart';

/// Особые советы для боёв с подвохом.
const _special = <String, String>{
  'ogre_god': 'Малту не победить — продержись 5 раундов: защита, лечение и доспех важнее урона.',
  'orsted13': 'Орстеда не победить — продержись 6 раундов: защита, лечение, доспех.',
  'gal_farion': 'Галл быстрее всех. Сбивай ему стойку: пробитый, он теряет ход. Перед «Клинком света» — защита.',
};

String? bossTip(EncounterGroup g) {
  final special = _special[g.id];
  if (special != null) return special;
  final defs = [for (final id in g.enemies) ?enemyById[id]];
  if (defs.isEmpty) return null;
  final main = defs.reduce((a, b) => b.hp > a.hp ? b : a);
  final parts = <String>[];
  if (main.guardedBy.isNotEmpty) parts.add('сначала убери защитников — пока они стоят, удары почти не проходят');
  if (main.barrier) parts.add('барьер разбивают комбо близнецов и пробой стойки');
  if (main.revive) parts.add('добивай только пробитым — иначе враг встанет снова');
  if (main.weak.isNotEmpty) {
    parts.add('слабость: ${main.weak.map((e) => e.title.toLowerCase()).join(', ')} — она и стойку сбивает быстрее');
  }
  if (main.phase2Weak.isNotEmpty) {
    parts.add('во второй фазе слабость меняется: ${main.phase2Weak.map((e) => e.title.toLowerCase()).join(', ')}');
  }
  EnemyMove? heavy;
  for (final m in [...main.pattern, ...main.phase2]) {
    if (m.mult >= 1.4 && (heavy == null || m.mult > heavy.mult)) heavy = m;
  }
  if (heavy != null) parts.add('перед «${heavy.name}» защищайся: намерение видно над врагом');
  if (parts.isEmpty) parts.add('лечись, когда здоровья меньше половины, и копи шкалу «Связь» для комбо');
  final text = parts.take(3).join('; ');
  return '${text[0].toUpperCase()}${text.substring(1)}.';
}
