// Новые механики боя и прокачки: комбо близнецов, стойка и пробой, ряды, умения спутников,
// сложность, элитные враги, сеты, свойства оружия, путь героя, порядок ходов.
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/content/cast.dart';
import 'package:twin_fate/core/battle.dart';
import 'package:twin_fate/core/battle_ai.dart';
import 'package:twin_fate/core/boss_tips.dart';
import 'package:twin_fate/core/boss_tune.dart';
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

  test('точное нажатие: свой удар сильнее, чужой слабее, от смертельного можно устоять', () {
    final b = Battle(group: groupById['wolves2']!, partySheets: [_hero(), _rudeus()], items: {});
    for (final e in b.enemies) {
      e.hp = e.maxHp;
    }
    b.fx.clear();
    b.resolveRound(_all(b, (p) => const AttackCmd('e:0')));
    final mine = b.fx.where((e) => e.kind == FxKind.hit && e.target!.startsWith('e:') && b.byKey(e.target!)!.alive).firstOrNull;
    if (mine != null) {
      final t = b.byKey(mine.target!)!, was = t.hp;
      final r = b.timedHit(mine, 2);
      expect(t.hp, was - r.change);
      expect(t.hp, greaterThan(0), reason: 'нажатие само не добивает');
    }
    final bite = b.fx.firstWhere((e) => e.kind == FxKind.hit && e.target!.startsWith('p:') && e.amount > 0);
    final p = b.byKey(bite.target!)!, was = p.hp;
    final r = b.timedHit(bite, 1);
    expect(r.change, greaterThan(0));
    expect(p.hp, was + r.change);
    expect(r.counter, 0, reason: 'ответный удар — только за идеальное нажатие');
    // смертельный удар
    p.hp = 0;
    final last = BattleFx(FxKind.hit, line: 0, actor: bite.actor, target: bite.target, amount: 20, hpAfter: 0);
    b.outcome = BattleOutcome.lost;
    final s = b.timedHit(last, 2);
    expect(s.saved, isTrue);
    expect(p.alive, isTrue);
    expect(b.outcome, BattleOutcome.ongoing);
    expect(b.timedHits, greaterThanOrEqualTo(2));
    // рано — ничего не меняет
    expect(b.timedHit(last, 0).change, 0);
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

  test('мастер пути (30-й уровень): третий шаг сильнее второго, у стража — щит для всего отряда', () {
    final h = _hero()..level = 30;
    h.perks.addAll(['class_sword', 'class2_sword']);
    final atk2 = h.attack;
    h.perks.add('class3_sword');
    expect(h.classTier3, isTrue);
    expect(h.attack, greaterThan(atk2));
    h.perks
      ..clear()
      ..addAll(['class_mage', 'class2_mage', 'class3_mage']);
    final spell = spellById['fireball']!;
    expect(h.costOf(spell), spell.mp - 3 < 1 ? 1 : spell.mp - 3);
    h.perks
      ..clear()
      ..addAll(['class_rogue', 'class2_rogue']);
    final agi2 = h.battleAgi;
    h.perks.add('class3_rogue');
    expect(h.battleAgi, greaterThan(agi2));

    // Несокрушимый: отряд получает меньше урона, пока он жив
    int hitTaken(bool bastion) {
      final g = _hero()..level = 30;
      g.perks.addAll(['class_guard', 'class2_guard', if (bastion) 'class3_guard']);
      g.restore();
      final b = Battle(group: groupById['atofe']!, partySheets: [g, _rudeus()], items: {});
      for (final p in b.party) {
        p.hp = 99999;
      }
      for (var i = 0; i < 3 && b.outcome == BattleOutcome.ongoing; i++) {
        b.resolveRound({'p:hero': const DefendCmd(), 'p:rudeus': const DefendCmd()});
      }
      return b.party.fold<int>(0, (a, p) => a + 99999 - p.hp);
    }

    final plain = hitTaken(false);
    final shielded = hitTaken(true);
    expect(shielded, lessThan(plain));

    // Призрак бьёт из засады снова на 4-м раунде
    final rogue = _hero()..level = 30;
    rogue.perks.addAll(['class_rogue', 'class2_rogue', 'class3_rogue']);
    rogue.restore();
    final b = Battle(group: groupById['atofe']!, partySheets: [rogue], items: {});
    var ambushes = 0;
    for (var i = 0; i < 4 && b.outcome == BattleOutcome.ongoing; i++) {
      b.party.first.hp = 99999;
      final log = b.resolveRound({'p:hero': const AttackCmd('e:0')});
      ambushes += log.where((l) => l.contains('из засады')).length;
    }
    expect(ambushes, 2);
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
  test('погода: дождь усиливает воду и ослабляет огонь, туман бережёт задний ряд', () {
    final h = _hero();
    gainMagicXp(h, MagicElement.fire, 10);
    gainMagicXp(h, MagicElement.water, 10);
    h.silent.addAll(['fireball', 'water_ball']);
    h.manaBonus = 80;
    h.restore();
    int dmg(String weather, String spell) {
      final b = Battle(group: groupById['wolf1']!, partySheets: [h], items: {}, weather: weather);
      final w = b.enemies.first;
      w.hp = 9000;
      b.resolveRound({'p:hero': SpellCmd(spell, 'e:0', silent: true)});
      return 9000 - w.hp;
    }

    expect(dmg('rain', 'water_ball'), greaterThan(dmg('clear', 'water_ball')));
    expect(dmg('rain', 'fireball'), lessThan(dmg('clear', 'fireball')));
    expect(Battle.weatherTitles.keys.toSet(), Battle.weatherEffects.keys.toSet());
  });

  test('загадки боссов: барьер гасит урон, комбо его разбивает; кристаллы защищают', () {
    final strong = _hero()..weapon = 'katana'; // без яда: яд действует сквозь барьер
    strong.stats[Stat.str] = 25;
    strong.restore();
    final b = Battle(group: groupById['mad_archmage']!, partySheets: [strong, _rudeus()], items: {});
    for (final p in b.party) {
      p.hp = 99999; // проверяем барьер, а не выживание
    }
    final boss = b.enemies.first;
    expect(boss.has(Status.barrier), isTrue);
    final before = boss.hp;
    b.resolveRound({'p:hero': const AttackCmd('e:0'), 'p:rudeus': const DefendCmd()});
    final small = before - boss.hp;
    b.twinLink = Battle.linkMax;
    final log = b.resolveRound({'p:hero': const ComboCmd('stone_cannon', 'e:0'), 'p:rudeus': const PartnerCmd()});
    expect(log.join('\n'), contains('разбивает барьер'));
    expect(boss.has(Status.barrier), isFalse);
    final mid = boss.hp;
    b.resolveRound({'p:hero': const AttackCmd('e:0'), 'p:rudeus': const DefendCmd()});
    expect(mid - boss.hp, greaterThan(small * 2), reason: 'без барьера удар проходит');

    final g = Battle(group: groupById['water_guardian']!, partySheets: [_hero()], items: {});
    final guardian = g.enemies.firstWhere((e) => e.enemy!.id == 'water_guardian');
    final hp0 = guardian.hp;
    g.resolveRound({'p:hero': AttackCmd(guardian.key)});
    expect(hp0 - guardian.hp, lessThan(20), reason: 'пока целы кристаллы — почти неуязвим');
  });

  test('бессмертная Атофе встаёт, пока её не добьют пробитой', () {
    final strong = _hero()..weapon = 'katana';
    strong.stats[Stat.str] = 30;
    strong.restore();
    final b = Battle(group: groupById['atofe']!, partySheets: [strong, _rudeus()], items: {});
    for (final p in b.party) {
      p.hp = 99999;
    }
    final atofe = b.enemies.first;
    expect(atofe.enemy!.revive, isTrue);
    atofe.hp = 1;
    final log = b.resolveRound({'p:hero': const AttackCmd('e:0'), 'p:rudeus': const DefendCmd()});
    expect(atofe.alive, isTrue, reason: 'добили не пробитой — встаёт');
    expect(atofe.revives, 1);
    expect(atofe.hp, (atofe.maxHp * 0.35).round());
    expect(log.join('\n'), contains('встаёт снова'));
    // пробитую — добить можно
    atofe.hp = 1;
    atofe.statuses[Status.broken] = 2;
    b.resolveRound({'p:hero': const AttackCmd('e:0'), 'p:rudeus': const DefendCmd()});
    expect(atofe.alive, isFalse);
    expect(b.outcome, BattleOutcome.won);
    // больше трёх раз не встаёт
    final b2 = Battle(group: groupById['atofe']!, partySheets: [strong], items: {});
    final a2 = b2.enemies.first..revives = 3;
    b2.party.first.hp = 99999;
    a2.hp = 1;
    b2.resolveRound({'p:hero': const AttackCmd('e:0')});
    expect(a2.alive, isFalse);
  });

  test('Новая игра+: враги сильнее под уровень героя, опыта больше; обычная игра не меняется', () {
    const plain = EnemyScale();
    expect(plain.hp, 1);
    expect(EnemyScale.newGamePlus(lap: 0, startLevel: 33, expected: 2).atk, 1);
    final early = EnemyScale.newGamePlus(lap: 1, startLevel: 33, expected: 2);
    final late = EnemyScale.newGamePlus(lap: 1, startLevel: 33, expected: 33);
    expect(early.hp, greaterThan(20), reason: 'волк из главы 1 должен стать соперником 33-му уровню');
    expect(early.atk, inInclusiveRange(6, 10));
    expect(late.hp, inInclusiveRange(1.5, 2.5));
    expect(late.atk, inInclusiveRange(1.3, 2.0));
    final lap2 = EnemyScale.newGamePlus(lap: 2, startLevel: 33, expected: 33);
    expect(lap2.hp, greaterThan(late.hp));
    final a = Battle(group: groupById['wolves2']!, partySheets: [_hero()], items: {});
    final b = Battle(group: groupById['wolves2']!, partySheets: [_hero()], items: {}, scale: early);
    expect(b.enemies.first.maxHp, greaterThan(a.enemies.first.maxHp * 20));
    expect(b.enemies.first.baseAtk, greaterThan(a.enemies.first.baseAtk * 5));
    for (final e in b.enemies) {
      e.hp = 0;
    }
    for (final e in a.enemies) {
      e.hp = 0;
    }
    expect(b.xpReward, greaterThan(a.xpReward * 50));
  });

  test('вторая фаза меняет слабости', () {
    final b = Battle(group: groupById['auber']!, partySheets: [_hero()], items: {});
    final auber = b.enemies.firstWhere((e) => e.enemy!.id == 'auber');
    expect(auber.weakSet, contains(MagicElement.fire));
    auber.phased = true;
    expect(auber.weakSet, contains(MagicElement.earth));
    expect(auber.weakSet, isNot(contains(MagicElement.fire)));
  });

  test('испытания босса: без зелий, быстро, все живы', () {
    final b = Battle(group: groupById['slime_king']!, partySheets: [_hero(), _rudeus()], items: {'potion': 2});
    expect(b.hasMedals, isTrue);
    for (var i = 0; i < 30 && b.outcome == BattleOutcome.ongoing; i++) {
      b.resolveRound({'p:hero': const AttackCmd('e:0'), 'p:rudeus': const AttackCmd('e:0')});
    }
    expect(b.medals[0], isTrue, reason: 'зелья не тратили');
    final arena = Battle(group: groupById['arena_e']!, partySheets: [_hero()], items: {});
    expect(arena.hasMedals, isFalse);
  });

  test('сравнение вещей и руны', () {
    final cmp = compareGear(itemById['katana']!, weapon: 'iron_sword');
    expect(cmp, contains('↑ атака'));
    expect(compareGear(itemById['iron_sword']!, weapon: 'iron_sword'), 'надето');
    expect(gearIsBetter(itemById['katana']!, weapon: 'iron_sword'), isTrue);
    final flags = <String, int>{};
    runeFlags = flags;
    final atk = effAtk(itemById['katana']!);
    flags['rune_katana'] = 1;
    expect(effAtk(itemById['katana']!), atk + 4);
    expect(runeFits(runes[0], itemById['katana']!), isTrue);
    expect(runeFits(runes[1], itemById['katana']!), isFalse, reason: 'руна фокуса — для посохов');
    runeFlags = {};
  });

  test('снаряжение подбирается по роли: магу — посох, мечнику — клинок', () {
    final staff = items.where((d) => d.kind == ItemKind.weapon && effMagic(d) > effAtk(d)).first;
    final blade = items.where((d) => d.kind == ItemKind.weapon && effAtk(d) >= effMagic(d) + 3).first;
    CharacterSheet sheet(int str, int intel) =>
        CharacterSheet(id: 'x', name: 'X', stats: {for (final s in Stat.values) s: 5, Stat.str: str, Stat.intel: intel});
    expect(sheet(4, 20).fit(staff) > sheet(20, 4).fit(staff), isTrue);
    expect(sheet(20, 4).fit(blade) > sheet(4, 20).fit(blade), isTrue);
    final m = sheet(4, 20);
    expect(m.betterThanWorn(staff), isTrue);
    m.weapon = staff.id;
    expect(m.betterThanWorn(staff), isFalse);
  });

  test('контроль: врага нельзя держать без хода бесконечно, босс стоит крепче', () {
    int skips(String group) {
      final r = _rudeus()..level = 30;
      gainMagicXp(r, MagicElement.water, 9000);
      final b = Battle(group: groupById[group]!, partySheets: [_hero(), r], items: {}, scale: const EnemyScale(hp: 500, atk: 0.01));
      var n = 0;
      for (var i = 0; i < 9; i++) {
        for (final p in b.party) {
          p.mp = 999;
          p.hp = p.maxHp;
        }
        final log = b.resolveRound({
          'p:hero': const DefendCmd(),
          'p:rudeus': SpellCmd('lightning', b.enemies.first.key, silent: true),
        });
        if (log.any((l) => l.startsWith(b.enemies.first.name) && l.contains('пропускает ход'))) n++;
      }
      return n;
    }

    expect(spellById['lightning']!.applies, Status.stunned);
    final wolf = skips('wolf1');
    final boss = skips('cyclops');
    expect(wolf, inInclusiveRange(3, 5), reason: 'обычный враг теряет не больше половины ходов');
    expect(boss, inInclusiveRange(2, 3), reason: 'босс — не больше трети');
  });

  test('таблица силы боссов: все группы существуют, множители разумные', () {
    for (final e in bossTunes.entries) {
      expect(groupById[e.key]?.boss, isTrue, reason: e.key);
      expect(e.value.hp, inInclusiveRange(0.7, 4.5), reason: e.key);
      expect(e.value.atk, inInclusiveRange(0.7, 3.0), reason: e.key);
    }
    final t = tuneFor(groupById['kraken']!, 6);
    final a = Battle(group: groupById['kraken']!, partySheets: [_hero()], items: {});
    final b = Battle(group: groupById['kraken']!, partySheets: [_hero()], items: {}, scale: const EnemyScale().tuned(t.hp, t.atk));
    expect(b.enemies.first.maxHp, closeTo(a.enemies.first.maxHp * t.hp, 2));
  });

  test('авто-бой: лечит, бьёт по слабости и выигрывает обычные бои', () {
    const ai = AutoBattle(useItems: true);
    final h = _hero();
    final r = _rudeus();
    gainMagicXp(r, MagicElement.fire, 300);
    final b = Battle(group: groupById['wolves3']!, partySheets: [h, r], items: {'potion': 3});
    for (var i = 0; i < 30 && b.outcome == BattleOutcome.ongoing; i++) {
      b.resolveRound({for (final m in b.party.where((m) => m.alive)) m.key: ai.choose(b, m)});
    }
    expect(b.outcome, BattleOutcome.won);
  });

  test('после поражения игра подсказывает слабости босса', () {
    final tip = bossTip(groupById['ice_spirit']!);
    expect(tip, isNotNull);
    expect(tip!.length, greaterThan(20));
  });
}
