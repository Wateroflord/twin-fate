import 'package:flutter/material.dart';

import '../core/character.dart';
import '../core/items.dart';

/// Подсказка «лучше / хуже надетого» для вещи: кому из отряда она лучше и насколько.
(String, bool)? gearHint(ItemDef d, List<CharacterSheet> party) {
  if (!d.equippable || party.isEmpty) return null;
  String cmp(CharacterSheet c) => compareGear(d, weapon: c.weapon, armor: c.armor, accessory: c.accessory);
  bool better(CharacterSheet c) => gearIsBetter(d, weapon: c.weapon, armor: c.armor, accessory: c.accessory);
  final wearing = party.where((c) => cmp(c) == 'надето').toList();
  final good = party.where(better).toList();
  if (good.isEmpty) {
    if (wearing.isNotEmpty) return ('надето: ${wearing.map((c) => c.name).join(', ')}', false);
    return ('не лучше надетого', false);
  }
  final first = good.first;
  final rest = good.skip(1).map((c) => c.name).toList();
  return ('${first.name}: ${cmp(first)}${rest.isEmpty ? '' : ' · лучше и для: ${rest.join(', ')}'}', true);
}

/// Строка-подсказка для списков вещей.
Widget gearHintText(ItemDef d, List<CharacterSheet> party) {
  final h = gearHint(d, party);
  if (h == null) return const SizedBox.shrink();
  return Text(h.$1,
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: 11.5, color: h.$2 ? const Color(0xFF8AE08A) : const Color(0xFF8A8FA4)));
}
