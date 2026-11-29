/// Что стоит на картах: NPC, двери, сундуки, монстры, сюжетные зоны.
/// Координаты — по именам точек из assets/maps/<карта>.json (tools/build_maps.py).
library;

import '../core/dialogue.dart';
import '../core/world.dart';
import 'scenes_ch1.dart' show lessonIs;
import 'scenes_ch2.dart' show paulLessonReady;

Cond _ch(int c) => (s) => s.chapter == c;
Cond _chMin(int c) => (s) => s.chapter >= c;

const _herbLoot = {'herb': 1};

final Map<String, MapDef> mapDefs = {
  for (final m in [
    // ------------------------------------------------------------------ дом Грейратов
    MapDef(
      id: 'greyrat_house',
      name: 'Дом Грейратов',
      indoor: true,
      battleBg: 'yard',
      npcs: [
        NpcDef(
          id: 'roxy',
          name: 'Рокси',
          sprite: 'tutor',
          point: 'study_roxy',
          when: (s) => s.chapter == 1 && s.flag('roxy_here'),
          mark: any([lessonIs(0), lessonIs(1), lessonIs(2), lessonIs(3), lessonIs(4), lessonIs(5),
              (s) => s.chapter == 1 && s.flagValue('roxy_lessons') >= 6]),
          talk: [
            for (var k = 0; k < 6; k++) Talk('roxy_lesson_${k + 1}', lessonIs(k)),
            Talk('roxy_exam_ready', (s) => s.chapter == 1 && s.flagValue('roxy_lessons') >= 6),
            const Talk('roxy_idle'),
          ],
        ),
        NpcDef(
          id: 'rudeus_home',
          name: 'Рудеус',
          sprite: 'rudeus',
          point: 'rudeus_spot',
          when: (s) => !s.party.contains('rudeus') && !s.flag('rudeus_in_roa') && !s.flag('to_roa'),
          wander: 1,
          talk: [Talk('rudeus_ch1', _ch(1)), const Talk('rudeus_talk')],
        ),
        NpcDef(id: 'zenith', name: 'Зенит', sprite: 'mother', point: 'zenith', wander: 2, talk: [const Talk('zenith_talk')]),
        NpcDef(
          id: 'lilia',
          name: 'Лилия',
          sprite: 'maid',
          point: 'lilia',
          when: noFlag('lilia_left'),
          wander: 1,
          talk: [const Talk('lilia_talk')],
        ),
        NpcDef(id: 'paul_home', name: 'Пол', sprite: 'father', point: 'paul', when: _ch(1), talk: [const Talk('paul_house')]),
        NpcDef(
          id: 'sisters',
          name: 'Норн и Айша',
          sprite: 'baby',
          point: 'sisters',
          when: hasFlag('sisters_born'),
          talk: [const Talk('sisters')],
        ),
      ],
      objects: [
        ObjDef(id: 'bed_hero', point: 'bed_hero', kind: ObjKind.bed, talk: [const Talk('bed_home')]),
        ObjDef(id: 'bed_rudeus', point: 'bed_rudeus', kind: ObjKind.bed, talk: [const Talk('bed_home')]),
        ObjDef(id: 'chest_room', point: 'chest_room', kind: ObjKind.chest, loot: {'bread': 3, 'herb': 2}, money: 20),
        ObjDef(id: 'study_shelf', point: 'study_shelf', kind: ObjKind.shelf, talk: [const Talk('study_shelf')]),
        ObjDef(id: 'study_shelf2', point: 'study_shelf2', kind: ObjKind.shelf, talk: [const Talk('study_shelf')]),
        ObjDef(id: 'fireplace', point: 'fireplace', kind: ObjKind.generic, talk: [const Talk('fireplace')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'buena', toPoint: 'greyrat_front'),
        const WarpDef(at: 'exit_r', toMap: 'buena', toPoint: 'greyrat_front'),
      ],
    ),

    // ------------------------------------------------------------------ Буэна
    MapDef(
      id: 'buena',
      name: 'Деревня Буэна',
      battleBg: 'field',
      npcs: [
        NpcDef(
          id: 'paul_yard',
          name: 'Пол',
          sprite: 'father',
          point: 'yard_paul',
          facing: 'left',
          when: (s) => s.chapter == 2 || (s.chapter >= 3 && s.flag('stayed_buena')),
          mark: paulLessonReady(),
          talk: [Talk('paul_lesson', paulLessonReady()), const Talk('paul_idle')],
        ),
        NpcDef(
          id: 'sylphie',
          name: 'Сильфи',
          sprite: 'kid_quiet',
          point: 'sylphie_spot',
          when: (s) => s.flag('met_sylphie') && !s.party.contains('sylphie') && !s.flag('sylphie_joined'),
          mark: (s) => s.chapter == 2 && s.flag('sylphie_ready'),
          talk: [Talk('sylphie_play', (s) => s.flag('sylphie_ready')), const Talk('sylphie_idle')],
        ),
        NpcDef(id: 'hans', name: 'Ханс', sprite: 'farmer', point: 'farmer', when: _chMin(2), wander: 2,
            mark: any([questReady('v_wolves'), questReady('v_boar')]), talk: [const Talk('hans')]),
        NpcDef(id: 'martha', name: 'Бабушка Марта', sprite: 'old_woman', point: 'old_woman', when: _chMin(2),
            mark: questReady('v_herbs'), talk: [const Talk('martha')]),
        NpcDef(id: 'kid', name: 'Мальчик', sprite: 'kid_b', point: 'kid_b', when: _chMin(2), wander: 3,
            talk: [const Talk('kid_rumor')]),
        NpcDef(id: 'villager1', name: 'Жительница', sprite: 'villager_f', point: 'villager1', when: _chMin(2), wander: 3,
            talk: [const Talk('villager')]),
        NpcDef(id: 'villager2', name: 'Житель', sprite: 'villager_m', point: 'villager2', when: _chMin(2), wander: 2,
            talk: [const Talk('villager')]),
      ],
      objects: [
        ObjDef(id: 'yard_dummy', point: 'yard_dummy', kind: ObjKind.dummy, talk: [const Talk('dummy')]),
        ObjDef(id: 'well', point: 'well', kind: ObjKind.well, talk: [const Talk('well')]),
        ObjDef(id: 'sign_square', point: 'square_sign', kind: ObjKind.sign, talk: [const Talk('sign_square')]),
        ObjDef(id: 'sign_store', point: 'store_sign', kind: ObjKind.sign, talk: [const Talk('sign_store')]),
        ObjDef(id: 'chest_river', point: 'chest_river', kind: ObjKind.chest, loot: {'herb': 2, 'antidote': 1}, money: 30),
      ],
      warps: [
        const WarpDef(at: 'greyrat_door', toMap: 'greyrat_house', toPoint: 'entry'),
        const WarpDef(at: 'elder_door', toMap: 'buena_elder', toPoint: 'entry'),
        const WarpDef(at: 'store_door', toMap: 'buena_store', toPoint: 'entry'),
        const WarpDef(at: 'house3_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        const WarpDef(at: 'house4_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        const WarpDef(at: 'house5_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        WarpDef(at: 'yard_gate_zone', toMap: '', toPoint: '', when: _chMin(2), blockedScene: 'yard_gate_blocked'),
        WarpDef(at: 'exit_forest_zone', toMap: 'forest', toPoint: 'entry', when: hasFlag('forest_ok'),
            blockedScene: 'forest_blocked'),
        WarpDef(at: 'exit_road_zone', toMap: 'road', toPoint: 'from_buena', when: hasFlag('road_ok'),
            blockedScene: 'road_blocked'),
      ],
      spawns: [
        SpawnDef(id: 'buena_rabbits', point: 'field_east', group: 'rabbits', sprite: 'mob:rabbit', respawnDays: 2,
            when: hasFlag('forest_ok'), wander: 3),
      ],
      triggers: [
        TriggerDef(area: 'tree_area', scene: 'sylphie_bullies', when: (s) => s.chapter == 2 && !s.flag('met_sylphie')),
      ],
    ),

    MapDef(
      id: 'buena_store',
      name: 'Лавка Анны',
      indoor: true,
      npcs: [
        NpcDef(id: 'anna', name: 'Анна', sprite: 'villager_f', point: 'keeper', talk: [const Talk('anna')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'buena', toPoint: 'store_front'),
        const WarpDef(at: 'exit_r', toMap: 'buena', toPoint: 'store_front'),
      ],
    ),

    MapDef(
      id: 'buena_elder',
      name: 'Дом старосты',
      indoor: true,
      npcs: [
        NpcDef(id: 'elder', name: 'Староста Ульрих', sprite: 'villager_m', point: 'elder',
            mark: hasItem('letter_roa'), talk: [const Talk('elder')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'buena', toPoint: 'elder_front'),
        const WarpDef(at: 'exit_r', toMap: 'buena', toPoint: 'elder_front'),
      ],
    ),

    // ------------------------------------------------------------------ лес
    MapDef(
      id: 'forest',
      name: 'Лес Буэны',
      battleBg: 'forest',
      objects: [
        ObjDef(id: 'forest_sign', point: 'sign', kind: ObjKind.sign, talk: [const Talk('forest_sign')]),
        for (var i = 1; i <= 5; i++)
          ObjDef(id: 'herb$i', point: 'herb$i', kind: ObjKind.herb, loot: _herbLoot, respawnDays: 2),
        ObjDef(id: 'chest_deep', point: 'chest_deep', kind: ObjKind.chest, loot: {'mana_water': 1, 'charm': 1}, money: 100),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'buena', toPoint: 'from_forest'),
      ],
      spawns: [
        const SpawnDef(id: 'f_wolf1', point: 'wolf1', group: 'wolves2', sprite: 'mob:wolf'),
        const SpawnDef(id: 'f_wolf2', point: 'wolf2', group: 'wolf1', sprite: 'mob:wolf', respawnDays: 2),
        const SpawnDef(id: 'f_wolf3', point: 'wolf3', group: 'wolves3', sprite: 'mob:wolf', respawnDays: 4),
        const SpawnDef(id: 'f_rabbit1', point: 'rabbit1', group: 'rabbits', sprite: 'mob:rabbit', respawnDays: 2),
        const SpawnDef(id: 'f_rabbit2', point: 'rabbit2', group: 'rabbits', sprite: 'mob:rabbit', respawnDays: 2),
        const SpawnDef(id: 'f_boar1', point: 'boar1', group: 'boar', sprite: 'mob:boar'),
        const SpawnDef(id: 'f_boar2', point: 'boar2', group: 'boar_wolf', sprite: 'mob:boar', respawnDays: 4),
        const SpawnDef(id: 'f_slime1', point: 'slime1', group: 'slimes', sprite: 'mob:slime', wander: 2),
        const SpawnDef(id: 'f_treant', point: 'treant1', group: 'treant', sprite: 'mob:treant', respawnDays: 5, wander: 1, aggro: 2),
        SpawnDef(id: 'f_leader', point: 'boss', group: 'pack_leader', sprite: 'mob:pack_leader', respawnDays: -1,
            wander: 2, aggro: 5, when: any([questTaken('g_leader'), _chMin(3)])),
      ],
      triggers: [
        TriggerDef(area: 'boss_area', scene: 'boss_warning', when: (s) => !s.defeated.containsKey('f_leader')),
      ],
    ),

    // ------------------------------------------------------------------ дорога
    MapDef(
      id: 'road',
      name: 'Дорога в Роа',
      battleBg: 'road',
      npcs: [
        NpcDef(id: 'road_merchant', name: 'Торговец', sprite: 'merchant', point: 'merchant', talk: [const Talk('road_merchant')]),
      ],
      objects: [
        ObjDef(id: 'road_sign', point: 'sign', kind: ObjKind.sign, talk: [const Talk('sign_road')]),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'buena', toPoint: 'from_road'),
        const WarpDef(at: 'exit_east_zone', toMap: 'roa', toPoint: 'entry'),
      ],
      spawns: [
        const SpawnDef(id: 'r_bandits', point: 'bandit1', group: 'bandits', sprite: 'char:bandit', respawnDays: 4),
        const SpawnDef(id: 'r_bandit', point: 'bandit2', group: 'bandit1', sprite: 'char:bandit', respawnDays: 3),
        const SpawnDef(id: 'r_boar', point: 'boar1', group: 'boar', sprite: 'mob:boar'),
        const SpawnDef(id: 'r_wolf', point: 'wolf1', group: 'wolf1', sprite: 'mob:wolf', respawnDays: 2),
      ],
    ),

    // ------------------------------------------------------------------ Роа
    MapDef(
      id: 'roa',
      name: 'Роа',
      battleBg: 'road',
      npcs: [
        NpcDef(id: 'gate_guard', name: 'Стражник', sprite: 'guard', point: 'guard_gate', talk: [const Talk('gate_guard')]),
        NpcDef(id: 'mansion_guard1', name: 'Стражник', sprite: 'guard', point: 'mansion_guard1', talk: [const Talk('mansion_gate')]),
        NpcDef(id: 'mansion_guard2', name: 'Стражник', sprite: 'guard', point: 'mansion_guard2', talk: [const Talk('mansion_gate')]),
        NpcDef(id: 'market1', name: 'Торговец', sprite: 'merchant', point: 'market1', talk: [const Talk('market')]),
        NpcDef(id: 'townsman1', name: 'Горожанин', sprite: 'villager_m', point: 'townsman1', wander: 3, talk: [const Talk('townsman')]),
        NpcDef(id: 'townsman2', name: 'Горожанка', sprite: 'villager_f', point: 'townsman2', wander: 3, talk: [const Talk('townsman')]),
        NpcDef(id: 'bard', name: 'Бард', sprite: 'adv_m', point: 'bard', talk: [const Talk('bard')]),
      ],
      objects: [
        ObjDef(id: 'guild_sign', point: 'guild_sign', kind: ObjKind.sign, talk: [const Talk('sign_guild')]),
        ObjDef(id: 'inn_sign', point: 'inn_sign', kind: ObjKind.sign, talk: [const Talk('sign_inn')]),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'road', toPoint: 'from_roa'),
        const WarpDef(at: 'guild_door', toMap: 'guild', toPoint: 'entry'),
        const WarpDef(at: 'inn_door', toMap: 'roa_inn', toPoint: 'entry'),
        const WarpDef(at: 'mansion_gate_zone', toMap: '', toPoint: '', when: _never, blockedScene: 'mansion_gate'),
        for (var i = 0; i < 5; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'guild',
      name: 'Гильдия авантюристов',
      indoor: true,
      npcs: [
        NpcDef(id: 'clerk', name: 'Регистратор Мира', sprite: 'clerk', point: 'clerk', mark: noFlag('guild_member'),
            talk: [const Talk('clerk')]),
        NpcDef(id: 'adv1', name: 'Авантюрист', sprite: 'adv_m', point: 'adv1', talk: [const Talk('adv1')]),
        NpcDef(id: 'adv2', name: 'Авантюристка', sprite: 'adv_f', point: 'adv2', talk: [const Talk('adv2')]),
        NpcDef(id: 'adv3', name: 'Авантюрист', sprite: 'adv_m', point: 'adv3', talk: [const Talk('adv3')]),
        NpcDef(id: 'beast', name: 'Воительница', sprite: 'beast_warrior', point: 'beast', talk: [const Talk('beast_warrior')]),
      ],
      objects: [
        ObjDef(id: 'board', point: 'board', kind: ObjKind.board),
        ObjDef(id: 'board2', point: 'board2', kind: ObjKind.board),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'roa', toPoint: 'guild_front'),
        const WarpDef(at: 'exit_r', toMap: 'roa', toPoint: 'guild_front'),
      ],
    ),

    MapDef(
      id: 'roa_inn',
      name: 'Таверна «Сытый грифон»',
      indoor: true,
      npcs: [
        NpcDef(id: 'innkeeper', name: 'Хозяин таверны', sprite: 'merchant', point: 'keeper', talk: [const Talk('innkeeper')]),
      ],
      objects: [
        ObjDef(id: 'inn_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'roa', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'roa', toPoint: 'inn_front'),
      ],
    ),
  ])
    m.id: m,
};

bool _never(dynamic _) => false;
