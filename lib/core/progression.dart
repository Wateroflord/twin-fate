/// Рост персонажа: уровни, ранги, каст без слов, рост маны в детстве.
/// Всё детерминировано — решают статы и опыт, а не кубики.
library;

import 'character.dart';
import 'magic.dart';
import 'perks.dart';
import 'ranks.dart';
import 'sword.dart';

/// Возраст, до которого мана растёт от тренировок (как в каноне — в детстве).
const int manaGrowthAge = 10;

/// Опыт персонажа. Возвращает сообщения о новых уровнях.
List<String> gainXp(CharacterSheet c, int amount) {
  final msgs = <String>[];
  if (amount <= 0) return msgs;
  c.xp += c.hasPerk('scholar') ? (amount * 1.2).round() : amount;
  while (c.xp >= CharacterSheet.xpForLevel(c.level)) {
    c.xp -= CharacterSheet.xpForLevel(c.level);
    c.level++;
    c.statPoints += 2;
    c.perkPoints += 1;
    c.restore();
    msgs.add('${c.name}: уровень ${c.level}! +2 очка характеристик, +1 талант.');
  }
  return msgs;
}

/// Спутники сдают экзамены сами: их ранг растёт вместе с опытом (герою нужен экзаменатор).
void _selfCertify(CharacterSheet c, String what, int xp) {
  final raw = rawRankForXp(xp);
  if (raw >= saintRank && raw > (c.certs[what] ?? 0)) c.certs[what] = raw;
}

/// Опыт стихии. Изучает стихию, если она была незнакома.
List<String> gainMagicXp(CharacterSheet c, MagicElement e, int amount) {
  final msgs = <String>[];
  final before = c.magicRank(e);
  if (!c.knows(e)) {
    c.magicXp[e] = 0;
    msgs.add('${c.name} изучает магию ${e.genitive}!');
  }
  c.magicXp[e] = c.magicXp[e]! + amount;
  if (c.id != 'hero') _selfCertify(c, e.name, c.magicXp[e]!);
  final after = c.magicRank(e);
  if (after > before && before >= 0) {
    msgs.add('${c.name}: магия ${e.genitive} — ранг «${rankName(after)}»!');
  }
  final raw = rawRankForXp(c.magicXp[e]!);
  final key = '_exam_hint_${e.name}';
  if (raw >= saintRank && (c.certs[e.name] ?? 0) < saintRank && !c.spellUses.containsKey(key)) {
    c.spellUses[key] = 1;
    msgs.add('${c.name} готов к экзамену на Святой ранг магии ${e.genitive}. Нужен наставник.');
  }
  return msgs;
}

List<String> gainSwordXp(CharacterSheet c, SwordSchool s, int amount) {
  final msgs = <String>[];
  final before = c.swordRank(s);
  if (!c.swordXp.containsKey(s)) {
    c.swordXp[s] = 0;
    msgs.add('${c.name} начинает учить ${s.style}!');
  }
  c.swordXp[s] = c.swordXp[s]! + amount;
  if (c.id != 'hero') _selfCertify(c, s.name, c.swordXp[s]!);
  final after = c.swordRank(s);
  if (after > before && before >= 0) {
    msgs.add('${c.name}: ${s.style} — ранг «${rankName(after)}»!');
  }
  final raw = rawRankForXp(c.swordXp[s]!);
  final key = '_exam_hint_${s.name}_$raw';
  if (c.id == 'hero' && raw >= saintRank && raw > (c.certs[s.name] ?? 0) && !c.spellUses.containsKey(key)) {
    c.spellUses[key] = 1;
    msgs.add('${c.name} готов к испытанию на ранг «${rankName(raw)}»: ${s.style}. Его принимают распорядители арен.');
  }
  return msgs;
}

/// Сколько раз надо прочитать заклинание вслух, чтобы научиться без слов.
int silentUsesNeeded(CharacterSheet c, Spell s) {
  final n = c.silentTalent ? 2 + s.rank * 2 : 8 + s.rank * 6;
  return c.hasPerk('silent_mind') ? (n / 2).ceil() : n;
}

/// Можно ли взять талант: очки, уровень, предыдущая ступень ветки.
String? perkBlocker(CharacterSheet c, PerkDef p) {
  if (c.hasPerk(p.id)) return 'уже взят';
  if (c.level < p.minLevel) return 'нужен уровень ${p.minLevel}';
  if (p.tier > 1 && !perks.any((q) => q.branch == p.branch && q.tier == p.tier - 1 && c.hasPerk(q.id))) {
    return 'сначала предыдущая ступень';
  }
  if (c.perkPoints <= 0) return 'нет очков таланта';
  return null;
}

bool takePerk(CharacterSheet c, String id) {
  final p = perkById[id];
  if (p == null || perkBlocker(c, p) != null) return false;
  c.perks.add(id);
  c.perkPoints--;
  c.clampVitals();
  return true;
}

/// Какой нужен Контроль маны для каста без слов.
int silentCtrlNeeded(Spell s) => 4 + s.rank * 3;

/// Заклинание прочитано (вслух или без слов). Даёт опыт стихии, учит каст без слов,
/// растит ману в детстве.
List<String> onSpellCast(CharacterSheet c, Spell s, {required bool silentCast, required int age}) {
  final msgs = <String>[];
  msgs.addAll(gainMagicXp(c, s.element, 6 + s.rank * 4 + (silentCast ? 2 : 0)));
  if (!silentCast && !c.canSilent(s)) {
    final uses = (c.spellUses[s.id] ?? 0) + 1;
    c.spellUses[s.id] = uses;
    if (uses >= silentUsesNeeded(c, s) && c.stat(Stat.ctrl) >= silentCtrlNeeded(s)) {
      c.silent.add(s.id);
      msgs.add('${c.name} научился читать «${s.name}» без слов!');
    }
  }
  if (age < manaGrowthAge) {
    final key = '_manaTicks';
    final t = (c.spellUses[key] ?? 0) + s.mp;
    final grow = t ~/ 12;
    c.spellUses[key] = t % 12;
    if (grow > 0) c.manaBonus += grow;
  }
  return msgs;
}

/// Почему заклинание пока не выходит без слов (для подсказки в меню).
String silentProgress(CharacterSheet c, Spell s) {
  if (c.canSilent(s)) return 'без слов';
  final uses = c.spellUses[s.id] ?? 0;
  final need = silentUsesNeeded(c, s);
  final ctrl = silentCtrlNeeded(s);
  final parts = <String>['вслух ${uses.clamp(0, need)}/$need'];
  if (c.stat(Stat.ctrl) < ctrl) parts.add('нужен Контроль маны $ctrl');
  return parts.join(', ');
}

/// Тренировка маны перед сном: тратишь всю ману — в детстве максимум растёт.
List<String> manaTraining(CharacterSheet c, int age) {
  final msgs = <String>[];
  if (c.mp <= 0) {
    msgs.add('Маны не осталось — сегодня тренировать нечего.');
    return msgs;
  }
  final spent = c.mp;
  c.mp = 0;
  if (age < manaGrowthAge) {
    final grow = 1 + spent ~/ 10 + (c.silentTalent ? 1 : 0);
    c.manaBonus += grow;
    msgs.add('${c.name} выжимает из себя всю ману, до головокружения. Максимум маны +$grow.');
  } else {
    msgs.add('Мана уже почти не растёт: тело выросло. Но контроль становится тоньше.');
    final key = '_ctrlTicks';
    final t = (c.spellUses[key] ?? 0) + 1;
    c.spellUses[key] = t % 5;
    if (t >= 5) {
      c.stats[Stat.ctrl] = c.stat(Stat.ctrl) + 1;
      msgs.add('Контроль маны +1.');
    }
  }
  return msgs;
}
