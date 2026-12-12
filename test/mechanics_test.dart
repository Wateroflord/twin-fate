// Новые механики боя и прокачки: комбо близнецов, стойка и пробой, ряды, умения спутников,
// сложность, элитные враги, сеты, свойства оружия, путь героя, порядок ходов.
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/cast.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/character.dart';
import 'package:twin_fate/core/enemies.dart';
import 'package:twin_fate/core/items.dart';
import 'package:twin_fate/core/magic.dart';
import 'package:twin_fate/core/progression.dart';
import 'package:twin_fate/core/signatures.dart';

CharacterSheet _hero() {
  final h = makeHero('Тест')..weapon = 'iron_sword';
  h.stats[Stat.str] = 8;
  h.stats[Stat.vit] = 8;
  h.stats[Stat.agi] = 6;
  h.restore();
  return h;
}

CharacterSheet _rudeus() {
  final r = makeRudeus();
  r.stats[Stat.vit] = 6;
  r.restore();
  return r;
}

Map<String, BattleCommand> _all(Battle b, BattleCommand Function(Combatant) f) =>
    {for (final p in b.party.where((p) => p.alive)) p.key: f(p)};

void main() {
  test('комбо близнецов: шкала копится, полная — общий удар, потом с нуля', () {
    final b = Battle(group: groupById['wolves2']!, partySheets: [_hero(), _rudeus()], items: {}, bonds: {'hero': 2});
    expect(b.twinLink, 20, reason: 'дружба братьев даёт стартовую связь');
    final hero = b.party.firstWhere((p) => p.id == 'hero');
    expect(b.canCombo(hero), isFalse);
    b.resolveRound(_all(b, (p) => const DefendCmd()));
    expect(b.twinLink, greaterThan(20), reason: 'шкала растёт, пока оба брата в бою');
    b.twinLink = Battle.linkMax;
    expect(b.canCombo(hero), isTrue);
    final hpBefore = b.enemies.map((e) => e.hp).toList();
    final log = b.resolveRound({'p:hero': const ComboCmd('blade_storm', 'e:0'), 'p:rudeus': const PartnerCmd()});
    expect(log.join('\n'), contains('Буря клинков'));
    for (var i = 0; i < b.enemies.length; i++) {
      expect(b.enemies[i].hp, lessThan(hpBefore[i]), reason: 'буря клинков бьёт всех врагов');
    }
    expect(b.twinLink, lessThan(Battle.linkMax));
  });

  test('комбо «Щит близнецов» лечит и защищает весь отряд', () {
    final b = Battle(group: groupById['wolf1']!, partySheets: [_hero(), _rudeus()], items: {});
    for (final p in b.party) {
      p.hp = p.maxHp ~/ 2;
    }
    b.twinLink = Battle.linkMax;
    b.resolveRound({'p:hero': const ComboCmd('twin_shield', ''), 'p:rudeus': const PartnerCmd()});
    for (final p in b.party) {
      expect(p.hp, greaterThan(p.maxHp ~/ 2));
    }
  });

  test('стойка: слабость сбивает её, на нуле — пробой, враг пропускает ход', () {
    final h = _hero();
    gainMagicXp(h, MagicElement.fire, 10);
    h.silent.add('fireball');
    h.manaBonus = 80;
    h.restore();
    final b = Battle(group: groupById['wolf1']!, partySheets: [h], items: {});
    final wolf = b.enemies.first;
    wolf.hp = 5000; // чтобы волк пережил оба шара
    expect(wolf.maxStance, 3);
    b.resolveRound({'p:hero': const SpellCmd('fireball', 'e:0', silent: true)});
    expect(wolf.stance, lessThan(3));
    expect(b.visibleWeak(wolf), contains(MagicElement.fire), reason: 'слабость открылась после попадания');
    final log = b.resolveRound({'p:hero': const SpellCmd('fireball', 'e:0', silent: true)});
    expect(log.join('\n'), contains('ПРОБОЙ'));
    expect(wolf.has(Status.broken), isTrue);
  });

  test('боссы: стойка крепче, чем у обычных врагов', () {
    final b = Battle(group: groupById['manatite_hydra']!, partySheets: [_hero()], items: {});
    expect(b.enemies.first.maxStance, 8);
  });

  test('ряды: звери с когтями бьют только передний ряд', () {
    final b = Battle(
        group: groupById['wolves2']!, partySheets: [_hero(), _rudeus()], items: {}, backRow: {'rudeus'});
    final rud = b.party.firstWhere((p) => p.id == 'rudeus');
    expect(rud.back, isTrue);
    for (var i = 0; i < 3; i++) {
      b.resolveRound(_all(b, (p) => const DefendCmd()));
    }
    expect(rud.hp, rud.maxHp, reason: 'Рудеус в заднем ряду, впереди стоит брат');
    final hero = b.party.firstWhere((p) => p.id == 'hero');
    expect(hero.hp, lessThan(hero.maxHp));
  });

  test('ряды: можно сменить ряд прямо в бою', () {
    final b = Battle(group: groupById['wolf1']!, partySheets: [_hero(), _rudeus()], items: {}, backRow: {'rudeus'});
    final rud = b.party.firstWhere((p) => p.id == 'rudeus');
    b.resolveRound({'p:hero': const DefendCmd(), 'p:rudeus': const RowCmd()});
    expect(rud.back, isFalse);
  });

  test('умение спутника: сначала перезарядка, потом удар, потом снова ждать', () {
    final eris = makeEris()..restore();
    final b = Battle(group: groupById['wolves2']!, partySheets: [_hero(), eris], items: {}, bonds: {'eris': 2});
    final e = b.party.firstWhere((p) => p.id == 'eris');
    expect(b.canSignature(e), isFalse);
    b.resolveRound(_all(b, (p) => const DefendCmd()));
    expect(b.canSignature(e), isTrue);
    final log = b.resolveRound({'p:hero': const DefendCmd(), 'p:eris': const SignatureCmd('e:0')});
    expect(log.join('\n'), contains(signatures['eris']!.name));
    expect(b.signatureWait(e), greaterThan(0));
    expect(signaturePower(3), greaterThan(signaturePower(0)));
  });

  test('сложность меняет силу врагов, элитный враг сильнее и даёт ядро', () {
    Battle mk(int d, {bool elite = false}) =>
        Battle(group: groupById['wolf1']!, partySheets: [_hero()], items: {}, difficulty: d, elite: elite);
    expect(mk(0).enemies.first.maxHp, lessThan(mk(1).enemies.first.maxHp));
    expect(mk(2).enemies.first.maxHp, greaterThan(mk(1).enemies.first.maxHp));
    final el = mk(1, elite: true);
    final w = el.enemies.first;
    expect(w.name, startsWith('Элитный'));
    expect(w.maxHp, greaterThan(mk(1).enemies.first.maxHp));
    expect(w.maxStance, 4);
    for (var i = 0; i < 30 && el.outcome == BattleOutcome.ongoing; i++) {
      el.resolveRound({'p:hero': const AttackCmd('e:0')});
    }
    expect(el.outcome, BattleOutcome.won);
    expect(el.drops['elite_core'], greaterThan(0));
    expect(el.xpReward, greaterThan(mk(1).xpReward));
  });

  test('сеты: два предмета дают бонус, три — особое свойство', () {
    final h = _hero()..weapon = 'scorpion_blade';
    final a1 = h.attack;
    h.armor = 'desert_cloak';
    expect(h.activeSets.keys.map((g) => g.id), contains('set_desert'));
    expect(h.hasSet('set_desert'), isFalse);
    expect(h.attack, greaterThanOrEqualTo(a1 + 4));
    h.accessory = 'superd_fang';
    expect(h.hasSet('set_desert'), isTrue);
    for (final g in gearSets) {
      for (final p in g.pieces) {
        expect(itemById.containsKey(p), isTrue, reason: '${g.id}: нет предмета $p');
      }
    }
  });

  test('особые свойства оружия есть у существующих предметов', () {
    for (final id in weaponTraits.keys) {
      expect(itemById.containsKey(id), isTrue, reason: 'нет оружия $id');
      expect(traitTitles.containsKey(weaponTraits[id]), isTrue, reason: 'нет описания свойства ${weaponTraits[id]}');
    }
    expect(traitOf('rapier'), 'pierce');
  });

  test('путь героя усиливает свою сторону, второй шаг — ещё сильнее', () {
    final h = _hero();
    final atk = h.attack;
    final def = h.defense;
    h.perks.add('class_sword');
    expect(h.heroClass, 'sword');
    expect(h.attack, greaterThan(atk));
    final atk1 = h.attack;
    h.perks.add('class2_sword');
    expect(h.attack, greaterThan(atk1));
    h.perks
      ..clear()
      ..add('class_guard');
    expect(h.defense, greaterThan(def));
    h.perks
      ..clear()
      ..add('class_mage');
    final spell = spellById['fireball']!;
    expect(h.costOf(spell), lessThan(spell.mp));
  });

  test('порядок ходов: по ловкости, отброшенные — в конце', () {
    final b = Battle(group: groupById['wolves2']!, partySheets: [_hero(), _rudeus()], items: {});
    final order = b.turnOrder();
    for (var i = 1; i < order.length; i++) {
      expect(order[i - 1].agi, greaterThanOrEqualTo(order[i].agi));
    }
    final first = order.first;
    first.statuses[Status.delayed] = 1;
    expect(b.turnOrder().last, same(first));
  });
}
