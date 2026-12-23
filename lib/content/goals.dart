/// Цели сюжета как места на карте: для каждого шага истории — куда идти и к кому.
/// По ним рисуется стрелка на экране и метка на мини-карте, а бот в тестах проходит игру целиком.
library;

import '../core/dialogue.dart' show Cond, isQuestReady;
import '../core/enemies.dart';
import '../core/game_state.dart';
import '../core/items.dart';
import '../core/quests.dart';
import '../core/world.dart';
import 'scenes_ch10.dart' show revealReady;
import 'scenes_ch11.dart' show hydraPrepared;
import 'scenes_ch12.dart' show ch12Ready, familyMood;
import 'scenes_ch14.dart' show arsTasksDone;
import 'scenes_ch16.dart' show sokasFound;
import 'scenes_ch5.dart' show deadEndQuests;
import 'scenes_early.dart' show huntReady, roaReady, roaGuildDone;
import 'scenes_ranoa_year.dart' show ranoaYearDone;
import 'story.dart' show shops;
import 'world.dart';

/// Что нужно сделать в точке цели.
enum GoalKind { npc, object, trigger, sleep, spawn, visit }

class Goal {
  const Goal._(this.kind, this.map, this.id, this.text);
  const Goal.npc(String map, String id, String text) : this._(GoalKind.npc, map, id, text);
  const Goal.obj(String map, String id, String text) : this._(GoalKind.object, map, id, text);

  /// Дойти до зоны, где начинается сцена [scene].
  const Goal.zone(String map, String scene, String text) : this._(GoalKind.trigger, map, scene, text);
  const Goal.sleep(String map, [String text = 'Выспаться']) : this._(GoalKind.sleep, map, '', text);
  const Goal.fight(String map, String spawn, String text) : this._(GoalKind.spawn, map, spawn, text);

  /// Просто попасть на карту.
  const Goal.visit(String map, String text) : this._(GoalKind.visit, map, '', text);

  final GoalKind kind;
  final String map;
  final String id;
  final String text;

  /// Точка цели на своей карте (имя точки или зоны), null — вся карта.
  String? get point {
    final m = mapDefs[map];
    if (m == null) return null;
    switch (kind) {
      case GoalKind.npc:
        for (final n in m.npcs) {
          if (n.id == id) return n.point;
        }
      case GoalKind.object:
        for (final o in m.objects) {
          if (o.id == id) return o.point;
        }
      case GoalKind.trigger:
        for (final t in m.triggers) {
          if (t.scene == id) return t.area;
        }
      case GoalKind.sleep:
        for (final o in m.objects) {
          if (o.kind == ObjKind.bed) return o.point;
        }
      case GoalKind.spawn:
        for (final sp in m.spawns) {
          if (sp.id == id) return sp.point;
        }
      case GoalKind.visit:
        return null;
    }
    return null;
  }
}

/// Особые дороги между картами: круги, корабли, возницы (не двери). Из карты → в карту, предмет или житель.
class Portal {
  const Portal(this.from, this.to, {this.npc, this.obj, this.when});
  final String from;
  final String to;
  final String? npc;
  final String? obj;
  final Cond? when;

  String? get point => npc != null ? Goal.npc(from, npc!, '').point : Goal.obj(from, obj!, '').point;
}

final List<Portal> portals = [
  Portal('ship', 'zant', npc: 'ship_captain', when: (s) => s.flag('ch6_done')),
  Portal('uni_library', 'rapan', obj: 'summon_circle', when: (s) => s.chapter >= 11),
  Portal('rapan', 'uni_library', obj: 'rapan_circle', when: (s) => s.flag('ch11_done')),
  Portal('family_home', 'family_basement', obj: 'family_stairs'),
  Portal('sharia_woods', 'sky_fortress', obj: 'sky_circle', when: (s) => s.flag('ariel14_plan')),
  Portal('sharia_woods', 'asura_road', obj: 'sky_circle', when: (s) => s.flag('perugius14_done')),
  Portal('sharia_woods', 'rikarisu', obj: 'sky_circle', when: (s) => s.flag('orsted15_done')),
  Portal('sharia_woods', 'irel', obj: 'sky_circle', when: (s) => s.flag('orsted16_done')),
  Portal('asura_road', 'sharia_woods', obj: 'road_circle'),
  Portal('rikarisu', 'sharia_woods', obj: 'rik_circle15', when: (s) => s.flag('orsted15_done')),
  Portal('rikarisu', 'necross', npc: 'caravan15', when: (s) => s.flag('kishirika15_done')),
  Portal('rikarisu', 'stone_forest', npc: 'caravan15', when: (s) => s.flag('kishirika15_done')),
  Portal('irel', 'sharia_woods', obj: 'irel_circle'),
  Portal('ars', 'darius_manor', obj: 'darius_door', when: (s) => s.chapter >= 14),
];

Goal _bed(GameState s, String map, [String text = 'Выспаться — утром история пойдёт дальше']) => Goal.sleep(map, text);

/// Все текущие цели сюжета, самая важная — первая. Пусто — цели нет (свободная игра).
List<Goal> storyGoals(GameState s) {
  bool f(String k) => s.flag(k);
  int v(String k) => s.flagValue(k);
  switch (s.chapter) {
    case 1:
      if (!f('roxy_here')) return const [];
      if (v('roxy_lessons') >= 6) return const [Goal.npc('greyrat_house', 'roxy', 'Рокси: экзамен')];
      return [
        f('lesson_ready')
            ? const Goal.npc('greyrat_house', 'roxy', 'Урок магии у Рокси')
            : _bed(s, 'greyrat_house', 'Поспать до следующего урока'),
      ];
    case 2:
      const paul = Goal.npc('buena', 'paul_yard', 'Урок меча у Пола');
      const tree = Goal.zone('buena', 'sylphie_bullies', 'Старое дерево на холме');
      const syl = Goal.npc('buena', 'sylphie', 'Поиграть с Сильфи');
      final sleep = _bed(s, 'greyrat_house');
      if (!f('met_sylphie')) return [if (v('paul_lessons') < 1 && f('paul_ready')) paul, tree];
      if (!f('lilia_done')) return [if (v('paul_lessons') < 2) (f('paul_ready') ? paul : sleep) else sleep];
      if (!f('sisters_born')) return [sleep];
      return [
        if (huntReady()(s)) const Goal.npc('buena', 'paul_yard', 'Первая охота с Полом'),
        if (v('paul_lessons') < 4 && f('paul_ready')) paul,
        if (v('sylphie_plays') < 2 && f('sylphie_ready')) syl,
        sleep,
      ];
    case 3:
      if (s.has('manor_pass')) return const [Goal.visit('manor', 'Поместье Бореас в Роа')];
      if (f('stayed_buena')) return [_bed(s, 'greyrat_house', 'Жить в Буэне: письмо придёт утром')];
      if (!f('guild_member')) return const [Goal.npc('guild', 'clerk', 'Записаться в гильдию')];
      if (!roaReady(s)) return _guildGoals(s, 'guild', 'board', 'Задания гильдии: ${roaGuildDone(s)}/2');
      return [_bed(s, 'roa_inn', 'Выспаться в таверне «Сытый грифон»')];
    case 4:
      const ghis = Goal.npc('roa', 'ghislaine', 'Урок у Гислен');
      const eris = Goal.npc('manor', 'eris', 'Провести время с Эрис');
      final sleep = _bed(s, 'manor');
      if (!f('plot_done')) return [if (v('ghislaine_lessons') < 1) ghis else sleep];
      if (f('ch4_done')) return [sleep];
      final needEris = f('ball_soon') ? 3 : 2;
      return [
        if (v('ghislaine_lessons') < 3 && f('ghis_ready')) ghis,
        if (v('eris_time') < needEris && f('eris_ready')) eris,
        if (f('ball_soon') && !(s.has('ribbon') || s.has('toy_sword') || s.has('poem_book')) && v('eris_time') >= needEris)
          const Goal.npc('roa', 'market1', 'Купить Эрис подарок'),
        sleep,
      ];
    case 5:
      if (!f('met_ruijerd')) return const [Goal.zone('wasteland', 'ruijerd_meet', 'Осмотреться в пустоши')];
      if (!f('rik_ok')) return const [Goal.visit('rikarisu', 'Город Рикарис')];
      if (!f('party_named')) return const [Goal.npc('rik_guild', 'rik_clerk', 'Записаться в гильдию Рикариса')];
      if (f('ch5_done')) return const [Goal.visit('desert', 'Восточные ворота Рикариса — пустыня')];
      return [
        if (!f('talked_lost_kid'))
          f('found_pip')
              ? const Goal.npc('rikarisu', 'pip_mother', 'Мама малыша Пипа')
              : const Goal.npc('rikarisu', 'pip', 'Малыш Пип'),
        if (deadEndQuests(s) < 3) ..._guildGoals(s, 'rik_guild', 'rik_board', 'Задания гильдии Рикариса'),
        if (!s.defeated.containsKey('r_guardian')) const Goal.fight('ruins', 'r_guardian', 'Страж руин супердов'),
        _bed(s, 'rik_inn'),
      ];
    case 6:
      if (f('ch6_done')) return const [Goal.npc('ship', 'ship_captain', 'Капитан высадит в порту Зант')];
      if (f('voyage')) return const [Goal.zone('ship', 'kraken_attack', 'Нос корабля')];
      if (!f('port_ok')) return const [Goal.visit('wind_port', 'Ветряной порт — на востоке пустыни')];
      final passage = f('customs_bribed') || f('customs_letter') || f('passage_smuggle');
      return [
        if (!passage && !f('smuggler_hint')) const Goal.npc('wind_port', 'captain', 'Капитан корабля'),
        if (!passage)
          if (s.money >= 1500 || !f('customs_pleaded'))
            const Goal.npc('customs', 'customs_officer', 'Таможня: договориться о проезде')
          else if (!f('smuggler_lead'))
            const Goal.npc('wind_port', 'slum_contact', 'Человек у западных складов')
          else
            const Goal.npc('warehouse', 'smuggler_boss', 'Склад контрабандистов'),
        if (!f('kishirika_done')) const Goal.npc('wind_port', 'kishirika', 'Голодная девочка на рынке'),
        const Goal.npc('wind_port', 'captain', 'Сказать капитану, что вы готовы'),
        const Goal.visit('ship', 'Корабль у длинного пирса'),
      ];
    case 7:
      if (f('ch7_done')) return const [Goal.visit('red_jaw', 'Северные ворота Миллишиона')];
      if (!f('doldia_ok')) {
        if (f('jailed')) return const [Goal.npc('doldia_jail', 'jail_guard', 'Поговорить с тюремщиком')];
        return const [Goal.zone('great_forest', 'forest_cage', 'Поляна к западу от тропы, за рекой')];
      }
      if (!f('beast_stolen')) return [_bed(s, 'doldia', 'Переждать сезон дождей')];
      if (!f('beast_saved')) {
        return [
          if (!f('kids_freed')) const Goal.zone('slaver_den', 'den_kids', 'Спасти детей из логова'),
          if (!f('den_boss_done')) const Goal.zone('slaver_den', 'den_boss', 'Главарь работорговцев'),
          const Goal.zone('slaver_den', 'den_beast', 'Святой Зверь'),
        ];
      }
      if (!f('doldia_done')) return const [Goal.visit('doldia', 'Вернуть Святого Зверя в деревню')];
      if (!f('paul_lead')) return const [Goal.obj('millishion', 'search_board', 'Доска объявлений у гильдии Миллишиона')];
      return const [Goal.npc('millis_tavern', 'paul_millis', 'Пол в таверне «Белый олень»')];
    case 8:
      if (!f('orsted_met')) return const [Goal.zone('red_jaw', 'orsted_meet', 'Вверх по ущелью')];
      if (!f('ruijerd_left')) return const [Goal.zone('red_jaw', 'ruijerd_farewell', 'Граница Асуры')];
      if (!f('ch8_done')) return const [Goal.npc('refugee_hq', 'alphonse', 'Альфонс в большом шатре')];
      return const [Goal.visit('north_road', 'Северная дорога из лагеря')];
    case 9:
      if (f('ch9_done')) return const [Goal.visit('sharia', 'Западный выезд из Розенберга')];
      if (!f('rosen_ok')) return const [Goal.visit('rosenberg', 'Город Розенберг')];
      if (!f('arrow_met')) {
        return [
          if (!f('rosen_guild')) const Goal.npc('rosen_guild', 'rosen_clerk', 'Регистратор гильдии'),
          const Goal.npc('rosen_guild', 'suzanne', 'Сюзанна в гильдии'),
        ];
      }
      if (!f('wolf_den_done')) return const [Goal.zone('north_road', 'wolf_den_fight', 'Волчье логово у замёрзшей реки')];
      if (!f('ice_spirit_done')) return const [Goal.zone('ice_cave', 'ice_boss', 'Дух в дальнем зале пещеры')];
      return [_bed(s, 'rosen_inn')];
    case 10:
      if (!f('enrolled')) return const [Goal.npc('uni_hall', 'jinas', 'Джинас — кабинет справа в главном корпусе')];
      if (!f('fitz_met')) return const [Goal.visit('dorm', 'Общежитие')];
      if (f('ch10_done')) {
        if (ranoaYearDone(s) >= 3) return [_bed(s, 'dorm')];
        return [
          if (!f('assassins_done')) const Goal.npc('sharia', 'ariel', 'Просьба Ариэль'),
          if (!f('cliff_barrier')) const Goal.npc('sharia', 'cliff', 'Барьер Клиффа'),
          if (!f('linia_debt_done')) const Goal.npc('sharia', 'linia', 'Долги Линии и Пурсены'),
          if (!f('contest_done')) const Goal.npc('dorm', 'julie', 'Конкурс фигурок'),
          if (!f('nanahoshi_exp2')) const Goal.npc('uni_library', 'nanahoshi_lib', 'Второй опыт Нанахоси'),
        ];
      }
      if (revealReady(s)) return [_bed(s, 'dorm')];
      return [
        if (!f('ariel_met')) const Goal.npc('sharia', 'ariel', 'Принцесса Ариэль на кампусе'),
        if (!f('linia_beaten')) const Goal.npc('sharia', 'linia', 'Линия и Пурсена у фонтана'),
        if (!f('cliff_beaten')) const Goal.npc('sharia', 'cliff', 'Вызов Клиффа'),
        if (v('lessons') < 3 && v('lesson_day') != s.day + 1) const Goal.npc('uni_hall', 'uni_teacher', 'Урок в главном корпусе'),
        if (!f('zanoba_joined'))
          !f('zanoba_met')
              ? const Goal.npc('dorm', 'zanoba', 'Заноба в общежитии')
              : s.has('figure') || s.has('figure_fine')
                  ? const Goal.npc('dorm', 'zanoba', 'Отдать фигурку Занобе')
                  : v('carve_day') == s.day + 1
                      ? _bed(s, 'dorm', 'Лепить снова — завтра: выспаться')
                      : const Goal.obj('dorm', 'workbench', 'Верстак: слепить фигурку'),
        if (!f('nanahoshi_exp')) ...[
          if (f('nanahoshi_met'))
            for (final (id, n) in const [('frost_crystal', 1), ('crystal_shard', 3), ('ghost_dust', 2)])
              if (!s.has(id, n)) ?itemGoal(s, id, 'Для опыта Нанахоси: ${itemById[id]?.name ?? id}'),
          const Goal.npc('uni_library', 'nanahoshi_lib', 'Опыт Нанахоси'),
        ],
        _bed(s, 'dorm'),
      ];
    case 11:
      if (f('ch11_done')) return const [Goal.visit('sharia', 'Домой: круг в руинах Лапана')];
      if (!f('paul_joined')) return const [Goal.npc('rapan_tavern', 'paul_rapan', 'Пол в таверне Лапана')];
      if (!f('roxy_found')) return const [Goal.zone('lab_f1', 'roxy_rescue', 'Лабиринт: печать на первом этаже')];
      if (!f('guardian_done')) return const [Goal.zone('lab_f2', 'lab_guardian_fight', 'Страж второго этажа')];
      return [
        if (!hydraPrepared(s) && s.mapId.startsWith('rapan')) ...[
          if (!f('hydra_lore')) const Goal.npc('rapan', 'old_explorer', 'Старый искатель знает про гидру'),
          if (!s.has('manatite_breaker')) const Goal.obj('rapan', 'talhand_forge', 'Талханд: манатитовый молот'),
        ],
        const Goal.zone('lab_hydra', 'hydra_fight', 'Логово гидры'),
      ];
    case 12:
      if (f('ch12_done')) return [_bed(s, 'family_home')];
      if (!f('ghost_house_bought')) return const [Goal.npc('sharia', 'sharia_realtor', 'Риелтор Шарии')];
      if (!f('house_cleared')) return const [Goal.zone('family_basement', 'basement_dolls', 'Подвал нового дома')];
      if (ch12Ready(s)) return [_bed(s, 'family_home')];
      return [
        if (!f('sisters_ok') || !f('norn_ok')) const Goal.npc('family_home', 'norn_home', 'Поговорить с Норн'),
        if (!f('zenith_care')) const Goal.npc('family_home', 'zenith_home', 'Побыть с Зенит'),
        if (f('paul_saved') && !f('paul_home_done')) const Goal.npc('family_yard', 'paul_yard', 'Пол во дворе'),
        if (!f('paul_saved') && !f('paul_farewell')) const Goal.obj('family_yard', 'paul_grave', 'Камень Пола во дворе'),
        if (familyMood(s) < 40) const Goal.npc('family_home', 'aisha_home', 'Дела с Айшей (уют дома)'),
        if (familyMood(s) < 40) const Goal.obj('family_home', 'family_table', 'Семейный ужин (после 17:00)'),
        _bed(s, 'family_home'),
      ];
    case 13:
      if (f('ch13_done')) return [_bed(s, 'family_home')];
      if (!f('armor_idea')) return const [Goal.npc('family_basement', 'zanoba_ws', 'Заноба в мастерской')];
      if (!f('armor_done')) return const [Goal.obj('family_basement', 'armor_bench', 'Собрать магический доспех')];
      if (!f('orsted13_done')) return const [Goal.zone('sharia_woods', 'orsted13_fight', 'Поляна в лесу: Орстед')];
      if (f('o_task1') && !f('o_task1_won')) return const [Goal.npc('sharia', 'apostle_trader', 'Торговец амулетами (после 20:00)')];
      if (f('o_task2') && !f('o_task2_won')) return const [Goal.zone('sharia_woods', 'golem_test', 'Голем на поляне')];
      if (f('o_task3') && !f('o_task3_done')) return const [Goal.npc('sharia', 'ariel', 'Письмо для Ариэль')];
      return const [Goal.npc('orsted_office', 'orsted_mentor', 'Орстед в своём домике')];
    case 14:
      if (f('ch14_done')) return [_bed(s, 'family_home')];
      if (!f('ariel14_plan')) return const [Goal.npc('sharia', 'ariel', 'Ариэль на кампусе')];
      if (!f('perugius14_done')) return const [Goal.npc('sky_fortress', 'perugius', 'Перугиус в Небесной крепости')];
      if (!f('asura_departed')) return const [Goal.visit('asura_road', 'Каменный круг: в Асуру')];
      if (!f('ambush14_done')) return const [Goal.zone('asura_road', 'road_ambush14', 'По тракту на восток')];
      if (!f('ars_arrived')) return const [Goal.visit('ars', 'Город Арс')];
      if (arsTasksDone(s)) return const [Goal.npc('ars_palace', 'ariel_room14', 'Ариэль в покоях дворца')];
      return [
        if (!f('luke14_done')) const Goal.npc('ars', 'luke14', 'Люк у особняка Нотосов'),
        if (v('nobles_tried') < 3)
          for (final (id, name) in const [('noble_a', 'Граф Эвклид'), ('noble_b', 'Маркиза Ленора'), ('noble_c', 'Барон')])
            if (!f('${id}_tried')) Goal.npc('ars', id, '$name: голос за Ариэль'),
        if (!f('ledger_done'))
          s.mapId == 'darius_manor'
              ? const Goal.obj('darius_manor', 'darius_ledger_chest', 'Гроссбух Дариуса')
              : const Goal.obj('ars', 'darius_door', 'Подвал особняка Дариуса'),
      ];
    case 15:
      if (f('orsted15_report')) return [_bed(s, 'family_home')];
      if (f('ch15_done')) {
        return [const Goal.npc('orsted_office', 'orsted_mentor', 'Доложить Орстеду'), _bed(s, 'family_home')];
      }
      if (!f('orsted15_done')) return const [Goal.npc('orsted_office', 'orsted_mentor', 'Орстед в своём домике')];
      if (!f('kishirika15_done')) return const [Goal.npc('rikarisu', 'kishirika15', 'Кисирика на базаре Рикариса')];
      return [
        if (!f('necross_gate_done')) const Goal.zone('necross', 'necross_gate', 'Ворота Некросса'),
        if (f('necross_gate_done') && !f('atofe_ally')) const Goal.npc('necross_hall', 'atofe15', 'Атофе в тронном зале'),
        if (!f('stone_raid_done')) const Goal.npc('stone_forest', 'stone_elder15', 'Старейшина каменной деревни'),
        if (f('stone_raid_done') && !f('ruijerd15_done')) const Goal.npc('stone_forest', 'ruijerd15', 'Руйерд'),
        if (f('atofe_ally') && f('ruijerd15_done')) const Goal.npc('rik_inn', 'geese15', 'Гиз в таверне «Каменный котёл»'),
      ];
    case 16:
      if (f('epilogue_done')) return const [];
      if (f('ch16_done')) return [_bed(s, 'family_home')];
      if (!f('orsted16_done')) return const [Goal.npc('orsted_office', 'orsted_mentor', 'Орстед в своём домике')];
      if (!f('sandor_joined')) return const [Goal.npc('irel', 'sandor16', 'Сандор на площади Иреля')];
      if (!f('superd_met')) return const [Goal.zone('superd_forest', 'superd_arrival', 'Деревня супердов')];
      if (!f('sokas_quest')) return const [Goal.npc('superd_forest', 'superd_elder', 'Старейшина супердов')];
      if (!f('superd_cured')) {
        if (sokasFound(s) >= 3) return const [Goal.npc('superd_forest', 'superd_elder', 'Отнести траву сокас')];
        return [
          if (!f('sokas_1')) const Goal.obj('sokas_cave', 'sokas_1', 'Трава сокас'),
          if (!f('sokas_2')) const Goal.obj('sokas_cave', 'sokas_2', 'Трава сокас'),
          if (!f('spider_queen_done')) const Goal.zone('sokas_cave', 'spider_queen_fight', 'Логово королевы пауков'),
          const Goal.obj('sokas_cave', 'sokas_3', 'Последний пучок сокаса'),
        ];
      }
      return const [Goal.npc('superd_forest', 'superd_sentinel', 'Дозорный суперд: армия на подходе')];
  }
  return const [];
}

/// Цели гильдейских заданий: взять на доске, выполнить, сдать.
List<Goal> _guildGoals(GameState s, String map, String board, String text) {
  final out = <Goal>[];
  for (final e in s.quests.entries) {
    final q = questById[e.key];
    if (q == null || !q.guild || e.value.status != 'active') continue;
    final g = questGoal(s, q);
    // задания из далёких городов не мешают: туда сейчас нет дороги
    if (g != null && mapDefs[g.map] != null && routeTo(s, s.mapId, g.map, openOnly: false) != null) out.add(g);
  }
  return [...out.where((g) => g.kind != GoalKind.object || g.id != board), Goal.obj(map, board, text)];
}

/// Задания, где идти надо не к собеседнику, а в особое место.
const Map<String, Goal> _questSpots = {
  'early_lantern': Goal.zone('north_road', 'lantern_pine', 'Старая сосна у поворота к реке'),
  'early_ghost': Goal.obj('dorm', 'dorm_stove', 'Засада у печи (после 21:00)'),
};

/// Поручения, где надо поговорить или принести с грядки: к кому и куда идти, пока не готово.
Goal? _errand(GameState s, QuestDef q) => switch (q.id) {
      'z_letter' => Goal.npc('millis_tavern', 'vierra', q.title),
      'g_letter' => Goal.npc('buena_elder', 'elder', q.title),
      'd_lost_kid' => s.flag('found_pip') ? Goal.npc('rikarisu', 'pip_mother', 'Мама Пипа') : Goal.npc('rikarisu', 'pip', q.title),
      'fam_norn_book' => Goal.npc('uni_library', 'librarian', 'Спросить библиотекаря'),
      'fam_lilia_cloth' => Goal.npc('sharia', 'sharia_market', 'Забрать ткань у торговки'),
      'fam_norn_honey' => Goal.npc('sharia', 'sharia_market', 'Мёд продаёт торговка'),
      'fam_aisha_carrot' => Goal.obj('family_yard', 'plot_0', 'Морковь с огорода'),
      'sq_merc' => Goal.npc('sharia_woods', 'merc_wagon', q.title),
      'sq_refugees' => s.flag('refugees_ask_ariel') ? Goal.npc('ars_palace', 'ariel_throne', q.title) : Goal.npc('ars', 'lenora_after', q.title),
      _ => null,
    };

/// Кто держит лавку: товар лавки → на какой карте и к кому идти.
const List<(String, String, String)> shopKeepers = [
  ('buena_store', 'buena_store', 'anna'),
  ('road_merchant', 'road', 'road_merchant'),
  ('roa_market', 'roa', 'market1'),
  ('rik_market', 'rikarisu', 'rik_market'),
  ('port_market', 'wind_port', 'port_market'),
  ('millis_market', 'zant', 'zant_market'),
  ('millis_market', 'millishion', 'millis_market'),
  ('doldia_trade', 'doldia', 'doldia_elder'),
  ('camp_shop', 'fittoa_ruins', 'camp_merchant'),
  ('rosen_market', 'rosenberg', 'rosen_market'),
  ('sharia_market', 'sharia', 'sharia_market'),
  ('sharia_magic', 'sharia', 'sharia_magic'),
  ('rapan_market', 'rapan', 'rapan_market'),
  ('rapan_weapons', 'rapan', 'rapan_weapons'),
  ('ars_market', 'ars', 'ars_smith'),
  ('irel_market', 'irel', 'irel_market'),
  ('irel_armory', 'irel', 'irel_herbalist'),
];

/// Редкие вещи без постоянного места: что подсказать словами.
const Map<String, String> sourceHints = {
  'kraken_ink': 'Остаются после боя с кракеном в проливе.',
  'beast_fang': 'Дарят Дольдиа тем, кто спас Святого Зверя.',
  'holy_fur': 'Дарят Дольдиа тем, кто спас Святого Зверя.',
  'frost_crystal': 'Блестит на снегу: ищи блёстки на Северной дороге и в Розенберге.',
  'carrot': 'Вырасти на грядке во дворе дома в Шарии: семена — у торговки на рынке.',
  'pumpkin': 'Вырасти на грядке во дворе дома в Шарии: семена — у торговки на рынке.',
};

/// Где достать вещь для кузницы, котла или кухни: ближайшее из того, куда можно дойти пешком, — лавка, трава,
/// руда, сундук, зверь или река. Второе значение — можно ли дойти отсюда.
(Goal, bool)? itemSource(GameState s, String item, String name) {
  final dist = _distances(s);
  int? far(String map) => s.flag('visited_$map') ? dist[map] : null;
  final all = <Goal>[];
  for (final (shop, map, npc) in shopKeepers) {
    if (!(shops[shop]?.items.contains(item) ?? false)) continue;
    final n = mapDefs[map]?.npcs.where((n) => n.id == npc).firstOrNull;
    if (n == null || (n.when != null && !n.when!(s))) continue;
    all.add(Goal.npc(map, npc, '$name — купить'));
  }
  for (final m in mapDefs.values) {
    for (final o in m.objects) {
      if (!o.loot.containsKey(item) || o.secret || (o.when != null && !o.when!(s))) continue;
      if (o.kind == ObjKind.chest && s.flag('chest_${o.id}')) continue;
      final d = s.defeated['obj:${o.id}'];
      if (d == null || (d >= 0 && s.day >= d)) all.add(Goal.obj(m.id, o.id, '$name — собрать'));
    }
    for (final sp in m.spawns) {
      if (sp.when != null && !sp.when!(s)) continue;
      final d = s.defeated[sp.id];
      if (d != null && (d < 0 || s.day < d)) continue;
      if (groupById[sp.group]?.enemies.any((e) => enemyById[e]?.drops.containsKey(item) ?? false) ?? false) {
        all.add(Goal.fight(m.id, sp.id, '$name — добыча'));
      }
    }
  }
  if (item == 'fish' || item == 'fish_big') {
    for (final m in mapDefs.values) {
      for (final o in m.objects) {
        if (o.kind == ObjKind.fishing) all.add(Goal.obj(m.id, o.id, '$name — поймать'));
      }
    }
  }
  if ((item == 'carrot' || item == 'pumpkin') && s.flag('visited_family_yard')) all.add(Goal.obj('family_yard', 'plot_0', '$name — с грядки'));
  if (all.isEmpty) return null;
  Goal? best;
  var steps = 999;
  for (final g in all) {
    final d = far(g.map);
    if (d != null && d < steps) (best, steps) = (g, d);
  }
  if (best != null) return (best, true);
  final known = all.where((g) => s.flag('visited_${g.map}'));
  return (known.where((g) => !g.map.startsWith('lab_')).firstOrNull ?? known.firstOrNull ?? all.first, false);
}

/// Где выполнять задание (для стрелки): место с нужным врагом, предметом или собеседником; готовое — к заказчику.
Goal? questGoal(GameState s, QuestDef q) {
  if (s.quests[q.id]?.status == 'active') {
    final spot = _questSpots[q.id];
    if (spot != null) return spot;
  }
  if (isQuestReady(s, q.id)) return _giver(s, q);
  if (_errand(s, q) case final g?) return g;
  switch (q.type) {
    case QuestType.kill:
      return _spawnOf(s, (g) => g.enemies.contains(q.target), q.title);
    case QuestType.collect:
      return itemGoal(s, q.target, q.title);
    case QuestType.talk:
      for (final m in mapDefs.values) {
        for (final n in m.npcs) {
          if (n.id == q.target) return Goal.npc(m.id, n.id, q.title);
        }
      }
      return null;
  }
}

/// Где достать предмет: сбор на картах (трава, руда, сундуки) или враг, с которого он падает.
Goal? itemGoal(GameState s, String item, String text) {
  Goal? far;
  for (final m in mapDefs.values) {
    for (final o in m.objects) {
      if (!o.loot.containsKey(item) || o.secret || (o.when != null && !o.when!(s))) continue;
      if (o.kind == ObjKind.chest && s.flag('chest_${o.id}')) continue;
      final d = s.defeated['obj:${o.id}'];
      if (d != null && s.day < d) continue;
      final g = Goal.obj(m.id, o.id, text);
      if (s.flag('visited_${m.id}') && routeTo(s, s.mapId, m.id) != null) return g;
      far ??= g;
    }
  }
  return _spawnOf(s, (g) => g.enemies.any((e) => enemyById[e]?.drops.containsKey(item) ?? false), text) ?? far;
}

Goal? _spawnOf(GameState s, bool Function(EncounterGroup g) ok, String text) {
  Goal? far;
  for (final m in mapDefs.values) {
    for (final sp in m.spawns) {
      if (sp.when != null && !sp.when!(s)) continue;
      final g = groupById[sp.group];
      if (g == null || !ok(g)) continue;
      final goal = Goal.fight(m.id, sp.id, text);
      final d = s.defeated[sp.id];
      final alive = d == null || (d >= 0 && s.day >= d);
      if (alive && s.flag('visited_${m.id}') && routeTo(s, s.mapId, m.id) != null) return goal;
      if (alive) far ??= goal;
    }
  }
  return far;
}

Goal? _giver(GameState s, QuestDef q) {
  if (q.guild) {
    // сдать можно на любой доске гильдии — ближайшая из посещённых
    const boards = [('guild', 'board'), ('rik_guild', 'rik_board'), ('rosen_guild', 'rosen_board'), ('sharia', 'sharia_guild_board')];
    for (final (m, o) in boards.reversed) {
      if (s.flag('visited_$m')) return Goal.obj(m, o, 'Сдать: ${q.title}');
    }
    return null;
  }
  for (final m in mapDefs.values) {
    for (final n in m.npcs) {
      if (n.name == q.giver && (n.when == null || n.when!(s))) return Goal.npc(m.id, n.id, 'Сдать: ${q.title}');
    }
  }
  return null;
}

/// Шаг к цели на текущей карте: имя точки, куда идти (сама цель, дверь или круг), и текст.
class GoalStep {
  const GoalStep(this.point, this.text, {this.here = false});

  /// null — цель здесь, но точки нет.
  final String? point;
  final String text;

  /// Цель уже на этой карте.
  final bool here;
}

/// Дорога между картами: список карт от [from] до [to] (без [from]); пусто — уже на месте, null — дороги нет.
List<({String map, String point, bool portal})>? routeTo(GameState s, String from, String to, {bool openOnly = true}) {
  if (from == to) return const [];
  final prev = <String, (String, String, bool)>{};
  final queue = <String>[from];
  final seen = {from};
  while (queue.isNotEmpty) {
    final cur = queue.removeAt(0);
    final edges = <(String, String, bool)>[
      for (final w in mapDefs[cur]?.warps ?? const <WarpDef>[])
        if (w.toMap.isNotEmpty && w.toMap != '@pad' && (!openOnly || w.when == null || w.when!(s)))
          // глубины лабиринта каждый раз другие — но все лестницы вниз ведут к гидре
          (w.toMap.startsWith('@') ? 'lab_hydra' : w.toMap, w.at, false),
      for (final p in portals)
        if (p.from == cur && p.point != null && (p.when == null || p.when!(s))) (p.to, p.point!, true),
    ];
    for (final (m, at, portal) in edges) {
      if (!seen.add(m)) continue;
      prev[m] = (cur, at, portal);
      if (m == to) {
        final path = <({String map, String point, bool portal})>[];
        var x = to;
        while (x != from) {
          final (p, a, port) = prev[x]!;
          path.insert(0, (map: x, point: a, portal: port));
          x = p;
        }
        return path;
      }
      queue.add(m);
    }
  }
  return null;
}

/// Где сейчас знакомый [name] (по картам, где уже были) и можно ли дойти до него пешком.
(Goal, bool)? whereIs(GameState s, String name) {
  final dist = _distances(s);
  Goal? best, known;
  var steps = 999;
  for (final m in mapDefs.values) {
    if (!s.flag('visited_${m.id}')) continue;
    for (final n in m.npcs) {
      if (n.name != name || (n.when != null && !n.when!(s))) continue;
      final g = Goal.npc(m.id, n.id, 'Найти: $name');
      known ??= g;
      final far = dist[m.id];
      if (far != null && far < steps) (best, steps) = (g, far);
    }
  }
  if (best != null) return (best, true);
  return known == null ? null : (known, false);
}

/// На каких картах водится монстр (без тех, что появляются только в сценах).
List<String> enemyMaps(String enemy) => [
      for (final m in mapDefs.values)
        if (m.spawns.any((sp) => groupById[sp.group]?.enemies.contains(enemy) ?? false)) m.id,
    ];

/// Где сейчас ждёт монстр [enemy] и можно ли дойти до него пешком.
(Goal, bool)? enemySource(GameState s, String enemy, String name) {
  final dist = _distances(s);
  Goal? best, known;
  var steps = 999;
  for (final m in mapDefs.values) {
    for (final sp in m.spawns) {
      if (sp.when != null && !sp.when!(s)) continue;
      final d = s.defeated[sp.id];
      if (d != null && (d < 0 || s.day < d)) continue;
      if (!(groupById[sp.group]?.enemies.contains(enemy) ?? false)) continue;
      final g = Goal.fight(m.id, sp.id, 'Охота: $name');
      if (!s.flag('visited_${m.id}')) continue;
      known ??= g;
      final far = dist[m.id];
      if (far != null && far < steps) (best, steps) = (g, far);
    }
  }
  if (best != null) return (best, true);
  return known == null ? null : (known, false);
}

/// Сколько переходов пешком от героя до каждой карты (один обход вместо сотни поисков).
Map<String, int> _distances(GameState s) {
  final out = {s.mapId: 0};
  final queue = [s.mapId];
  for (var i = 0; i < queue.length; i++) {
    final cur = queue[i], d = out[cur]! + 1;
    void go(String to) {
      if (!out.containsKey(to)) {
        out[to] = d;
        queue.add(to);
      }
    }

    for (final w in mapDefs[cur]?.warps ?? const <WarpDef>[]) {
      if (w.toMap.isNotEmpty && w.toMap != '@pad' && (w.when == null || w.when!(s))) go(w.toMap.startsWith('@') ? 'lab_hydra' : w.toMap);
    }
    for (final p in portals) {
      if (p.from == cur && p.point != null && (p.when == null || p.when!(s))) go(p.to);
    }
  }
  return out;
}

/// Куда идти прямо сейчас, чтобы попасть к [g].
GoalStep? stepTo(GameState s, Goal g) {
  if (g.map == s.mapId) return GoalStep(g.point, g.text, here: true);
  final path = routeTo(s, s.mapId, g.map) ?? routeTo(s, s.mapId, g.map, openOnly: false);
  if (path == null || path.isEmpty) return null;
  return GoalStep(path.first.point, g.text);
}
