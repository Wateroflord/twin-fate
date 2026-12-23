/// Что стоит на картах: NPC, двери, сундуки, монстры, сюжетные зоны.
/// Координаты — по именам точек из assets/maps/<карта>.json (tools/build_maps.py).
library;

import 'homes.dart';
import '../core/dialogue.dart';
import '../core/game_state.dart';
import '../core/world.dart';
import 'bounties.dart';
import 'scenes_ranoa_year.dart' show ranoaYearOpen;
import 'scenes_ch1.dart' show lessonIs;
import 'scenes_ch2.dart' show paulLessonNo, paulLessonReady;
import 'scenes_ch4.dart' show erisReady;
import 'scenes_early.dart' show huntReady;
import 'scenes_ch6.dart' show hasPassage;
import 'scenes_side.dart' show nightVariant, isNight;
import 'scenes_ch13.dart' show orstedTasksDone;
import 'scenes_ch14.dart' show arsTasksDone, perugiusFavor;
import 'side_quests15.dart' show offerable;
import 'legends.dart';
import 'scenes_home.dart' show guests, guestToday;
import 'scenes_yolka.dart' show yolkaBuena, yolkaDorm, yolkaHome;

Cond _ch(int c) => (s) => s.chapter == c;
Cond _chMin(int c) => (s) => s.chapter >= c;

const _herbLoot = {'herb': 1};

/// Урок Гислен: до «похищения» — только первый, потом — раз в день.
bool _ghisLesson(GameState s) =>
    s.flag('ghis_ready') && (s.flag('plot_done') || s.flagValue('ghislaine_lessons') == 0);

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
        // приезд учительницы: стоит у двери, пока её знакомят с близнецами
        NpcDef(id: 'roxy_door', name: 'Рокси', sprite: 'tutor', point: 'entry', when: hasFlag('roxy_door'), talk: [const Talk('roxy_idle')]),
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
        const ObjDef(id: 'yolka_house', point: 'yolka', kind: ObjKind.generic, when: yolkaBuena, talk: [Talk('yolka_look')]),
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
        NpcDef(id: 'pet_dog', name: 'Лохматый пёс', sprite: 'mob:dog', point: 'pet_dog', wander: 2,
            when: (s) => !s.pets.contains('dog'), talk: [const Talk('pet_dog')]),
        NpcDef(
          id: 'paul_yard',
          name: 'Пол',
          sprite: 'father',
          point: 'yard_paul',
          facing: 'left',
          when: (s) => s.chapter == 2 || (s.chapter >= 3 && s.flag('stayed_buena')),
          mark: any([paulLessonReady(), huntReady()]),
          talk: [
            Talk('first_hunt', huntReady()),
            Talk('paul_lesson', paulLessonNo(0)),
            Talk('paul_lesson2', paulLessonNo(1)),
            Talk('paul_lesson3', paulLessonNo(2)),
            Talk('paul_lesson4', paulLessonReady()),
            const Talk('paul_idle'),
          ],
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
            mark: questReady('v_herbs'), talk: [Talk('hint_buena', (s) => s.chapter >= 3 && !s.flag('hint_buena')), const Talk('martha')]),
        NpcDef(id: 'kid', name: 'Мальчик', sprite: 'kid_b', point: 'kid_b', when: _chMin(2), wander: 3,
            talk: [const Talk('kid_rumor')]),
        NpcDef(id: 'villager1', name: 'Жительница', sprite: 'villager_f', point: 'villager1', when: _chMin(2), wander: 3,
            talk: [const Talk('villager')]),
        NpcDef(id: 'villager2', name: 'Житель', sprite: 'villager_m', point: 'villager2', when: _chMin(2), wander: 2,
            talk: [const Talk('villager')]),
        NpcDef(id: 'fisher', name: 'Рыбак Том', sprite: 'fisher', point: 'fisher', when: _chMin(2), facing: 'right',
            mark: questReady('v_fish'), talk: [const Talk('fisher')]),
      ],
      objects: [
        const ObjDef(id: 'yolka_buena', point: 'yolka', kind: ObjKind.generic, when: yolkaBuena, talk: [Talk('yolka_look')]),
        const ObjDef(id: 'secret_buena', point: 'secret_stump', kind: ObjKind.chest, secret: true, loot: {'charm': 1, 'herb': 3}, money: 150),
        ObjDef(id: 'yard_dummy', point: 'yard_dummy', kind: ObjKind.dummy, talk: [const Talk('dummy')]),
        ObjDef(id: 'well', point: 'well', kind: ObjKind.well, talk: [const Talk('well')]),
        ObjDef(id: 'sign_square', point: 'square_sign', kind: ObjKind.sign, talk: [const Talk('sign_square')]),
        ObjDef(id: 'sign_store', point: 'store_sign', kind: ObjKind.sign, talk: [const Talk('sign_store')]),
        ObjDef(id: 'chest_river', point: 'chest_river', kind: ObjKind.chest, loot: {'herb': 2, 'antidote': 1}, money: 30),
        const ObjDef(id: 'fish_river', point: 'fish_river', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'greyrat_door', toMap: 'greyrat_house', toPoint: 'entry'),
        const WarpDef(at: 'elder_door', toMap: 'buena_elder', toPoint: 'entry'),
        const WarpDef(at: 'store_door', toMap: 'buena_store', toPoint: 'entry'),
        const WarpDef(at: 'house3_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        const WarpDef(at: 'house4_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        const WarpDef(at: 'house5_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        const WarpDef(at: 'house6_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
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
        const ObjDef(id: 'fish_pond', point: 'fish_pond', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'buena', toPoint: 'from_forest'),
      ],
      spawns: [
        ...bountySpawns('forest'),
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
        SpawnDef(id: 'f_mush', point: 'mushroom1', group: 'mushrooms', sprite: 'mob:mushroom', respawnDays: 2, wander: 2,
            when: _chMin(3)),
        SpawnDef(id: 'f_snake', point: 'snake1', group: 'snake', sprite: 'mob:snake', respawnDays: 3, wander: 2,
            when: _chMin(3)),
        SpawnDef(id: 'f_slime_king', point: 'slime_king', group: 'slime_king', sprite: 'boss:boss_slime', respawnDays: -1,
            wander: 1, aggro: 3, when: any([questTaken('g_slime_king'), _chMin(4)])),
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
        ObjDef(id: 'mine_sign', point: 'mine_sign', kind: ObjKind.sign, talk: [const Talk('mine_sign')]),
      ],
      warps: [
        const WarpDef(at: 'mine_zone', toMap: 'mine', toPoint: 'entry'),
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
      triggers: [
        TriggerDef(area: 'thief_area', scene: 'thief_start',
            when: (s) => (s.chapter == 3 || s.chapter == 4) && s.flag('guild_member') && offerable('early_thief', always())(s)),
      ],
      npcs: [
        NpcDef(id: 'tim', name: 'Тим', sprite: 'kid_b', point: 'tim', wander: 1,
            when: (s) => s.flag('tim_helped') && s.chapter <= 4, talk: [const Talk('tim_talk')]),
        NpcDef(id: 'gate_guard', name: 'Стражник', sprite: 'guard', point: 'guard_gate', talk: [const Talk('gate_guard')]),
        NpcDef(id: 'mansion_guard1', name: 'Стражник', sprite: 'guard', point: 'mansion_guard1', talk: [const Talk('mansion_gate')]),
        NpcDef(id: 'mansion_guard2', name: 'Стражник', sprite: 'guard', point: 'mansion_guard2', talk: [const Talk('mansion_gate')]),
        NpcDef(id: 'market1', name: 'Торговец', sprite: 'merchant', point: 'market1', talk: [const Talk('market')]),
        NpcDef(id: 'townsman1', name: 'Горожанин', sprite: 'villager_m', point: 'townsman1', wander: 3, talk: [
          Talk('hint_roa', (s) => s.chapter >= 3 && !s.flag('hint_roa')),
          Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), 
          Talk('roa_gossip_light', (s) => s.chapter == 4 && s.flag('ball_done')),
          const Talk('townsman'),
        ]),
        NpcDef(id: 'townsman2', name: 'Горожанка', sprite: 'villager_f', point: 'townsman2', wander: 3, talk: [
          Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), 
          Talk('roa_gossip_ball', (s) => s.chapter == 4 && !s.flag('ball_done')),
          const Talk('townsman'),
        ]),
        NpcDef(id: 'roa_arena', name: 'Распорядитель арены', sprite: 'gladiator', point: 'arena_master', when: _chMin(3),
            talk: [const Talk('arena')]),
        NpcDef(id: 'roa_fair', name: 'Распорядитель ярмарки', sprite: 'merchant', point: 'fair_master', when: _chMin(3),
            talk: [const Talk('fair')]),
        NpcDef(id: 'roa_alchemist', name: 'Алхимичка', sprite: 'townswoman', point: 'alchemist', when: _chMin(3),
            mark: noFlag('alchemy_learned'), talk: [const Talk('rosen_alchemist')]),
        NpcDef(id: 'roa_realtor', name: 'Риелтор', sprite: 'noble_m', point: 'realtor', when: _chMin(3),
            mark: (s) => !s.flag('house_owned') && s.money >= 3000, talk: [const Talk('realtor')]),
        NpcDef(id: 'bard', name: 'Бард', sprite: 'adv_m', point: 'bard', mark: questReady('r_wolves'),
            talk: [const Talk('side_bard')]),
        NpcDef(id: 'pet_cat', name: 'Рыжая кошка', sprite: 'mob:cat', point: 'pet_cat',
            when: (s) => !s.pets.contains('cat'), talk: [const Talk('pet_cat')]),
        NpcDef(id: 'smith', name: 'Кузнец Грет', sprite: 'smith', point: 'smith', facing: 'left', talk: [const Talk('smith')]),
        NpcDef(
          id: 'ghislaine',
          name: 'Гислен',
          sprite: 'ghislaine',
          point: 'ghislaine_yard',
          when: (s) => s.chapter >= 4,
          mark: (s) => s.chapter == 4 && (!s.flag('ghis_intro') || _ghisLesson(s)),
          talk: [
            Talk('ghislaine_first', noFlag('ghis_intro')),
            Talk('ghislaine_lesson', _ghisLesson),
            const Talk('ghislaine_idle'),
          ],
        ),
        NpcDef(
          id: 'eris_yard',
          name: 'Эрис',
          sprite: 'noble_girl',
          point: 'eris_yard',
          when: (s) => s.chapter >= 4 && s.flag('plot_done') && !s.party.contains('eris'),
          mark: erisReady(),
          wander: 1,
          talk: [Talk('eris_talk', erisReady()), const Talk('eris_idle')],
        ),
      ],
      objects: [
        const ObjDef(id: 'secret_roa', point: 'secret_barrel', kind: ObjKind.chest, secret: true, loot: {'potion': 3, 'mana_ring': 1}, money: 300),
        ObjDef(id: 'guild_sign', point: 'guild_sign', kind: ObjKind.sign, talk: [const Talk('sign_guild')]),
        ObjDef(id: 'inn_sign', point: 'inn_sign', kind: ObjKind.sign, talk: [const Talk('sign_inn')]),
        ObjDef(id: 'roa_dummy', point: 'training_dummy', kind: ObjKind.dummy, talk: [const Talk('dummy')]),
        ObjDef(id: 'roa_well', point: 'roa_well', kind: ObjKind.well, talk: [const Talk('well')]),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'road', toPoint: 'from_roa'),
        const WarpDef(at: 'guild_door', toMap: 'guild', toPoint: 'entry'),
        const WarpDef(at: 'inn_door', toMap: 'roa_inn', toPoint: 'entry'),
        WarpDef(at: 'mansion_gate_zone', toMap: '', toPoint: '', when: hasItem('manor_pass'), blockedScene: 'mansion_gate'),
        const WarpDef(at: 'manor_door', toMap: 'manor', toPoint: 'entry'),
        WarpDef(at: 'house0_door', toMap: 'house_roa', toPoint: 'entry', when: hasFlag('house_owned'),
            blockedScene: 'house_for_sale'),
        for (var i = 1; i < 5; i++)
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
        NpcDef(id: 'roa_gambler', name: 'Картёжник', sprite: 'adv_m', point: 'gambler', talk: [const Talk('rik_gambler')]),
      ],
      objects: [
        ObjDef(id: 'inn_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'roa_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'roa', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'roa', toPoint: 'inn_front'),
      ],
    ),

    // ------------------------------------------------------------------ поместье Бореас
    MapDef(
      id: 'manor',
      name: 'Поместье Бореас',
      indoor: true,
      battleBg: 'manor',
      npcs: [
        NpcDef(id: 'sauros', name: 'Саурос', sprite: 'sauros', point: 'sauros', talk: [const Talk('sauros_talk')]),
        NpcDef(id: 'philip', name: 'Филипп', sprite: 'noble_m', point: 'philip',
            mark: (s) => s.flag('plot_done') && s.day >= s.flagValue('philip_pay'), talk: [const Talk('philip_talk')]),
        NpcDef(
          id: 'eris',
          name: 'Эрис',
          sprite: 'noble_girl',
          point: 'eris',
          when: (s) => !s.party.contains('eris'),
          mark: erisReady(),
          wander: 2,
          talk: [Talk('eris_talk', erisReady()), const Talk('eris_idle')],
        ),
        NpcDef(id: 'maid_manor', name: 'Горничная', sprite: 'maid', point: 'maid_manor', wander: 2, talk: [const Talk('maid_manor')]),
      ],
      objects: [
        ObjDef(id: 'manor_bed', point: 'hero_room_bed', kind: ObjKind.bed, talk: [const Talk('bed_manor')]),
        ObjDef(id: 'manor_library', point: 'library_shelf', kind: ObjKind.shelf, talk: [const Talk('manor_library')]),
        ObjDef(id: 'manor_chest', point: 'manor_chest', kind: ObjKind.chest, loot: {'potion': 2, 'mana_water': 1}, money: 120),
        ObjDef(id: 'eris_chest', point: 'eris_chest', kind: ObjKind.generic, talk: [const Talk('eris_chest')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'roa', toPoint: 'manor_front'),
        const WarpDef(at: 'exit_r', toMap: 'roa', toPoint: 'manor_front'),
      ],
    ),

    // ------------------------------------------------------------------ старая шахта
    MapDef(
      id: 'mine',
      name: 'Старая шахта',
      battleBg: 'cave',
      npcs: [
        NpcDef(id: 'lost_miner', name: 'Шахтёр Борн', sprite: 'eskimo', point: 'lost_miner',
            when: noFlag('talked_lost_miner'), mark: questActive('g_miner'), talk: [const Talk('lost_miner')]),
      ],
      objects: [
        for (final (i, loot) in const [
          (1, {'ore_iron': 2}),
          (2, {'ore_iron': 1, 'ore_copper': 1}),
          (3, {'ore_copper': 2}),
          (4, {'ore_iron': 2}),
          (5, {'ore_silver': 1}),
          (6, {'ore_iron': 1, 'crystal_shard': 1}),
        ])
          ObjDef(id: 'ore$i', point: 'ore$i', kind: ObjKind.ore, loot: loot, respawnDays: 3),
        ObjDef(id: 'chest_mine', point: 'chest_mine', kind: ObjKind.chest, loot: {'potion': 2, 'ore_copper': 2}, money: 80),
        ObjDef(id: 'chest_boss', point: 'chest_boss', kind: ObjKind.chest, loot: {'ore_silver': 2, 'crystal_shard': 2},
            money: 300, when: (s) => s.defeated.containsKey('m_cyclops')),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'road', toPoint: 'mine_entry'),
      ],
      spawns: [
        ...bountySpawns('mine'),
        const SpawnDef(id: 'm_bat1', point: 'bat1', group: 'bats', sprite: 'mob:bat', respawnDays: 2, wander: 3, aggro: 4),
        const SpawnDef(id: 'm_bat2', point: 'bat2', group: 'bats', sprite: 'mob:bat', respawnDays: 2, wander: 3, aggro: 4),
        const SpawnDef(id: 'm_spider1', point: 'spider1', group: 'spiders', sprite: 'mob:spider', respawnDays: 3, wander: 2),
        const SpawnDef(id: 'm_spider2', point: 'spider2', group: 'spider2', sprite: 'mob:spider', respawnDays: 3, wander: 2),
        const SpawnDef(id: 'm_skel', point: 'skeleton1', group: 'skeletons', sprite: 'char:skeleton', respawnDays: 4, wander: 2),
        const SpawnDef(id: 'm_eye', point: 'eye1', group: 'eye', sprite: 'mob:eye', respawnDays: 3, wander: 2, aggro: 4),
        const SpawnDef(id: 'm_gob', point: 'goblins', group: 'mine_goblins', sprite: 'char:goblin', respawnDays: 4, wander: 2),
        const SpawnDef(id: 'm_cyclops', point: 'boss', group: 'cyclops', sprite: 'boss:boss_cyclops', respawnDays: -1,
            wander: 1, aggro: 3),
      ],
      triggers: [
        TriggerDef(area: 'boss_area', scene: 'mine_boss_warning', when: (s) => !s.defeated.containsKey('m_cyclops')),
      ],
    ),

    // ------------------------------------------------------------------ Демонический континент: пустошь
    MapDef(
      id: 'wasteland',
      name: 'Пустошь Демонического континента',
      battleBg: 'waste',
      npcs: [],
      objects: [
        ObjDef(id: 'camp_fire', point: 'camp', kind: ObjKind.bed, talk: [const Talk('camp_bed')]),
        ObjDef(id: 'chest_camp', point: 'chest_camp', kind: ObjKind.chest, loot: {'demon_meat': 3, 'potion': 2}, money: 40),
        ObjDef(id: 'chest_gorge', point: 'chest_gorge', kind: ObjKind.chest, loot: {'crystal_shard': 2, 'ghost_dust': 1},
            money: 200, when: (s) => s.defeated.containsKey('w_fire_spirit')),
        ObjDef(id: 'sign_ruins', point: 'sign_ruins', kind: ObjKind.sign, talk: [const Talk('sign_ruins')]),
      ],
      warps: [
        WarpDef(at: 'exit_east_zone', toMap: 'rikarisu', toPoint: 'entry', when: hasFlag('met_ruijerd'),
            blocked: 'Сначала осмотрись: рядом кто-то есть.'),
        WarpDef(at: 'exit_north_zone', toMap: 'ruins', toPoint: 'entry', when: hasFlag('met_ruijerd'),
            blocked: 'Сначала осмотрись: рядом кто-то есть.'),
      ],
      spawns: [
        ...bountySpawns('wasteland'),
        const SpawnDef(id: 'w_lizard1', point: 'lizard1', group: 'lizards', sprite: 'mob:lizard2', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'w_lizard2', point: 'lizard2', group: 'lizards', sprite: 'mob:lizard2', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'w_hyena', point: 'hyena1', group: 'hyenas', sprite: 'mob:hyena', respawnDays: 2, wander: 4, aggro: 4),
        const SpawnDef(id: 'w_trex', point: 'trex1', group: 'trex', sprite: 'mob:trex', respawnDays: 3, wander: 2),
        SpawnDef(id: 'w_skulls', point: 'skull1', group: 'skulls', sprite: 'mob:skull_blue', respawnDays: 2, wander: 3,
            when: (s) => s.flag('met_ruijerd')),
        const SpawnDef(id: 'w_fire_spirit', point: 'gorge_boss', group: 'fire_spirit', sprite: 'boss:boss_flam',
            respawnDays: -1, wander: 1, aggro: 3),
      ],
      triggers: [
        TriggerDef(area: 'ruijerd_area', scene: 'ruijerd_meet', when: (s) => s.chapter >= 5 && !s.flag('met_ruijerd')),
        TriggerDef(area: 'gorge_area', scene: 'gorge_warning', when: (s) => !s.defeated.containsKey('w_fire_spirit')),
      ],
    ),

    // ------------------------------------------------------------------ Рикарис
    MapDef(
      id: 'rikarisu',
      name: 'Рикарис',
      battleBg: 'waste',
      npcs: [
        NpcDef(id: 'oma', name: 'Бабушка Ома', sprite: 'demon_f', point: 'oma',
            when: (s) => s.flag('met_ruijerd') && s.chapter <= 6,
            mark: (s) => offerable('early_lullaby', always())(s) || questReady('early_lullaby')(s),
            talk: [
              Talk('lullaby_start', offerable('early_lullaby', always())),
              Talk('lullaby_end', questReady('early_lullaby')),
              Talk('lullaby_wait', questActive('early_lullaby')),
              const Talk('lullaby_after'),
            ]),
        NpcDef(id: 'rik_guard', name: 'Стражник-демон', sprite: 'demon_guard', point: 'gate_guard', talk: [const Talk('rik_guard')]),
        NpcDef(id: 'rik_demon1', name: 'Демон', sprite: 'demon_m', point: 'demon1', wander: 3, talk: [
          Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), 
          Talk('rik_gossip_hero', (s) => s.defeated.containsKey('r_guardian')),
          const Talk('demon_talk'),
        ]),
        NpcDef(id: 'rik_demon2', name: 'Демоница', sprite: 'demon_f', point: 'demon2', wander: 3, talk: [const Talk('demon_talk2')]),
        NpcDef(id: 'rik_demon3', name: 'Демон', sprite: 'lion_boy', point: 'demon3', wander: 2, talk: [const Talk('demon_talk')]),
        NpcDef(id: 'rik_elder', name: 'Старейшина', sprite: 'demon_elder', point: 'elder', talk: [const Talk('rik_elder')]),
        NpcDef(id: 'kishirika15', name: 'Кисирика', sprite: 'kishirika', point: 'kishirika15',
            when: (s) => s.chapter >= 15 && s.flag('orsted15_done'), mark: (s) => !s.flag('kishirika15_done'),
            talk: [Talk('kishirika15', noFlag('kishirika15_done')), const Talk('kishirika15_after')]),
        NpcDef(id: 'badigadi15', name: 'Бадигади', sprite: 'demon_m', point: 'badigadi15',
            when: (s) => s.chapter >= 15 && s.flag('orsted15_done') && !s.flag('kishirika15_done'),
            talk: [const Talk('kishirika15')]),
        NpcDef(id: 'caravan15', name: 'Возница Гроб', sprite: 'demon_merchant', point: 'caravan15',
            when: hasFlag('kishirika15_done'), talk: [const Talk('caravan15')]),
        NpcDef(id: 'rik_tengu', name: 'Демон', sprite: 'tengu', point: 'tengu', wander: 2, talk: [const Talk('rik_tengu')]),
        NpcDef(id: 'rik_smith', name: 'Кузнец Горр', sprite: 'gladiator', point: 'smith', facing: 'left',
            talk: [const Talk('rik_smith')]),
        NpcDef(id: 'rik_arena', name: 'Распорядитель арены', sprite: 'gladiator', point: 'arena_master', talk: [const Talk('arena')]),
        NpcDef(id: 'rik_market', name: 'Торговец', sprite: 'demon_merchant', point: 'market', mark: questReady('k_dust'),
            talk: [const Talk('side_rik_market')]),
        NpcDef(id: 'pip', name: 'Малыш Пип', sprite: 'demon_kid', point: 'kid_lost',
            when: (s) => !s.flag('talked_lost_kid'), mark: questActive('d_lost_kid'), talk: [const Talk('lost_kid')]),
        NpcDef(
          id: 'pip_mother',
          name: 'Мать Пипа',
          sprite: 'demon_f',
          point: 'kid_mother',
          mark: (s) => s.flag('found_pip') && !s.flag('talked_lost_kid'),
          talk: [
            Talk('pip_mother', (s) => s.flag('found_pip') && !s.flag('talked_lost_kid')),
            Talk('pip_idle', hasFlag('talked_lost_kid')),
            const Talk('demon_talk2'),
          ],
        ),
      ],
      objects: [
        ObjDef(id: 'rik_well', point: 'well', kind: ObjKind.well, talk: [const Talk('well')]),
        ObjDef(id: 'rik_sign', point: 'guild_sign', kind: ObjKind.sign, talk: [const Talk('sign_guild')]),
        ObjDef(id: 'rik_circle15', point: 'circle15', kind: ObjKind.generic, when: hasFlag('orsted15_done'),
            talk: [const Talk('rik_circle15')]),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'wasteland', toPoint: 'from_rik'),
        const WarpDef(at: 'guild_door', toMap: 'rik_guild', toPoint: 'entry'),
        const WarpDef(at: 'inn_door', toMap: 'rik_inn', toPoint: 'entry'),
        WarpDef(at: 'exit_east_zone', toMap: 'desert', toPoint: 'entry', when: hasFlag('ch5_done'), blockedScene: 'rik_east_blocked'),
        for (var i = 0; i < 5; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'rik_guild',
      name: 'Гильдия Рикариса',
      indoor: true,
      npcs: [
        NpcDef(id: 'rik_clerk', name: 'Регистратор Ланна', sprite: 'demon_f', point: 'clerk',
            mark: noFlag('party_named'), talk: [const Talk('rik_clerk')]),
        NpcDef(id: 'rik_adv1', name: 'Демон', sprite: 'gladiator', point: 'adv1', talk: [const Talk('demon_talk')]),
        NpcDef(id: 'rik_adv2', name: 'Демоница', sprite: 'demon_f', point: 'adv2', talk: [const Talk('demon_talk2')]),
      ],
      objects: [
        ObjDef(id: 'rik_board', point: 'board', kind: ObjKind.board),
        ObjDef(id: 'rik_board2', point: 'board2', kind: ObjKind.board),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'rikarisu', toPoint: 'guild_front'),
        const WarpDef(at: 'exit_r', toMap: 'rikarisu', toPoint: 'guild_front'),
      ],
    ),

    MapDef(
      id: 'rik_inn',
      name: 'Таверна «Каменный котёл»',
      indoor: true,
      npcs: [
        NpcDef(id: 'rik_innkeeper', name: 'Хозяйка таверны', sprite: 'demon_f', point: 'keeper', talk: [const Talk('rik_innkeeper')]),
        NpcDef(id: 'rik_gambler', name: 'Картёжник Зак', sprite: 'tengu', point: 'cards', talk: [const Talk('rik_gambler')]),
        NpcDef(id: 'geese15', name: 'Гиз', sprite: 'geese', point: 'geese15',
            when: (s) => s.chapter >= 15 && s.flag('atofe_ally') && s.flag('ruijerd15_done'), mark: noFlag('geese15_done'),
            talk: [Talk('geese15', noFlag('geese15_done')), const Talk('geese15_after')]),
      ],
      objects: [
        ObjDef(id: 'rik_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'rik_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'rikarisu', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'rikarisu', toPoint: 'inn_front'),
      ],
    ),

    // ------------------------------------------------------------------ руины супердов
    MapDef(
      id: 'ruins',
      name: 'Руины деревни супердов',
      battleBg: 'ruins',
      objects: [
        ObjDef(id: 'ruins_mural', point: 'mural_sign', kind: ObjKind.sign, talk: [const Talk('ruins_mural')]),
        ObjDef(id: 'chest_ruins', point: 'chest_ruins', kind: ObjKind.chest, loot: {'ghost_dust': 2, 'mana_water': 2}, money: 150),
        ObjDef(id: 'chest_guardian', point: 'chest_boss', kind: ObjKind.chest, loot: {'crystal_shard': 3, 'ore_silver': 2},
            money: 400, when: (s) => s.defeated.containsKey('r_guardian')),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'wasteland', toPoint: 'from_ruins'),
      ],
      spawns: [
        const SpawnDef(id: 'r_ghost1', point: 'ghost1', group: 'ruin_ghosts', sprite: 'mob:ghost2', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'r_ghost2', point: 'ghost2', group: 'ruin_ghosts2', sprite: 'mob:ghost2', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'r_skull', point: 'skull1', group: 'skulls', sprite: 'mob:skull_blue', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'r_larvae', point: 'larva1', group: 'larvae', sprite: 'mob:larva', respawnDays: 3, wander: 2),
        const SpawnDef(id: 'r_guardian', point: 'boss', group: 'ruin_guardian', sprite: 'boss:boss_samurai', respawnDays: -1,
            wander: 1, aggro: 3),
      ],
      triggers: [
        TriggerDef(area: 'boss_area', scene: 'ruins_boss_warning', when: (s) => !s.defeated.containsKey('r_guardian')),
      ],
    ),

    // ------------------------------------------------------------------ глава 6: пустыня каравана
    MapDef(
      id: 'desert',
      name: 'Пустыня каравана',
      battleBg: 'desert',
      npcs: [
        NpcDef(id: 'caravan_master', name: 'Караванщик', sprite: 'demon_merchant', point: 'caravan_master',
            talk: [const Talk('caravan_master')]),
      ],
      objects: [
        ObjDef(id: 'desert_camp', point: 'camp', kind: ObjKind.bed, talk: [const Talk('camp_bed')]),
        const ObjDef(id: 'fish_oasis', point: 'fish_oasis', kind: ObjKind.fishing),
        ObjDef(id: 'chest_ruin_desert', point: 'chest_ruin', kind: ObjKind.chest, loot: {'crystal_shard': 1, 'sea_bread': 3},
            money: 120),
        ObjDef(id: 'chest_giant', point: 'chest_giant', kind: ObjKind.chest, loot: {'ore_silver': 2, 'ghost_dust': 2},
            money: 500, when: (s) => s.defeated.containsKey('d_giant')),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'rikarisu', toPoint: 'from_desert'),
        const WarpDef(at: 'exit_east_zone', toMap: 'wind_port', toPoint: 'entry'),
      ],
      spawns: [
        ...bountySpawns('desert'),
        const SpawnDef(id: 'd_monitor1', point: 'reptile1', group: 'monitors', sprite: 'mob:reptile', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'd_monitor2', point: 'reptile2', group: 'monitors', sprite: 'mob:reptile', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'd_moles', point: 'mole1', group: 'moles', sprite: 'mob:mole2', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'd_hyena', point: 'hyena1', group: 'hyenas', sprite: 'mob:hyena', respawnDays: 2, wander: 4, aggro: 4),
        const SpawnDef(id: 'd_bandits', point: 'bandits', group: 'desert_bandits', sprite: 'char:demon_m', respawnDays: 3,
            wander: 2, aggro: 4),
        const SpawnDef(id: 'd_giant', point: 'giant', group: 'sand_giant', sprite: 'boss:boss_cyclops2', respawnDays: -1,
            wander: 1, aggro: 3),
      ],
      triggers: [
        TriggerDef(area: 'giant_area', scene: 'giant_warning', when: (s) => !s.defeated.containsKey('d_giant')),
      ],
    ),

    // ------------------------------------------------------------------ Ветряной порт
    MapDef(
      id: 'wind_port',
      name: 'Ветряной порт',
      battleBg: 'city',
      npcs: [
        NpcDef(id: 'captain', name: 'Капитан', sprite: 'captain', point: 'captain', facing: 'down',
            mark: (s) => s.chapter == 6 && !s.flag('voyage'), talk: [const Talk('captain_talk')]),
        NpcDef(id: 'port_sailor', name: 'Матрос', sprite: 'sailor', point: 'sailor', wander: 2, talk: [const Talk('ship_sailor')]),
        NpcDef(id: 'kishirika', name: 'Кисирика', sprite: 'kishirika', point: 'kishirika',
            when: noFlag('kishirika_done'), mark: (s) => s.chapter >= 6, talk: [const Talk('kishirika_meet')]),
        NpcDef(id: 'slum_contact', name: 'Контрабандист', sprite: 'smuggler', point: 'slum_contact',
            when: (s) => s.flag('smuggler_hint') && !hasPassage(s), mark: noFlag('smuggler_lead'),
            talk: [const Talk('slum_contact')]),
        NpcDef(id: 'port_market', name: 'Торговец', sprite: 'merchant', point: 'market', talk: [const Talk('port_market')]),
        NpcDef(id: 'port_townsman', name: 'Горожанин', sprite: 'townsman', point: 'townsman1', wander: 3,
            talk: [const Talk('port_townsman')]),
        NpcDef(id: 'port_townsman2', name: 'Горожанка', sprite: 'townswoman', point: 'townsman2', wander: 3,
            mark: questReady('p_bread'),
            talk: [Talk('port_gossip_kraken', hasFlag('ch6_done')), const Talk('side_port_woman')]),
        NpcDef(id: 'dock_guard', name: 'Стражник', sprite: 'guard', point: 'dock_guard', talk: [const Talk('dock_guard')]),
      ],
      objects: [
        ObjDef(id: 'customs_sign', point: 'customs_sign', kind: ObjKind.sign, talk: [const Talk('sign_customs')]),
        const ObjDef(id: 'fish_port', point: 'fish_port', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'desert', toPoint: 'from_port'),
        const WarpDef(at: 'customs_door', toMap: 'customs', toPoint: 'entry'),
        const WarpDef(at: 'inn_door', toMap: 'port_inn', toPoint: 'entry'),
        WarpDef(at: 'warehouse_door', toMap: 'warehouse', toPoint: 'entry', when: hasFlag('smuggler_lead'), blockedScene: 'locked'),
        WarpDef(at: 'ship_zone', toMap: 'ship', toPoint: 'entry', when: hasPassage, blockedScene: 'ship_blocked'),
        for (var i = 0; i < 4; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'port_inn',
      name: 'Таверна «Солёный ветер»',
      indoor: true,
      npcs: [
        NpcDef(id: 'port_innkeeper', name: 'Хозяин таверны', sprite: 'innkeeper', point: 'keeper', talk: [const Talk('port_innkeeper')]),
        NpcDef(id: 'port_gambler', name: 'Картёжник', sprite: 'sailor', point: 'cards', talk: [const Talk('rik_gambler')]),
      ],
      objects: [
        ObjDef(id: 'port_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'port_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
        ObjDef(id: 'refugee_wall', point: 'guest', kind: ObjKind.sign, talk: [const Talk('port_guest')]),
        ObjDef(id: 'port_board', point: 'board', kind: ObjKind.board),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'wind_port', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'wind_port', toPoint: 'inn_front'),
      ],
    ),

    MapDef(
      id: 'customs',
      name: 'Таможня',
      indoor: true,
      npcs: [
        NpcDef(id: 'customs_officer', name: 'Таможенник', sprite: 'customs_officer', point: 'officer',
            mark: (s) => s.chapter == 6 && !hasPassage(s), talk: [const Talk('customs_talk')]),
        NpcDef(id: 'customs_guard', name: 'Стражник', sprite: 'guard', point: 'guard', talk: [const Talk('dock_guard')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'wind_port', toPoint: 'customs_front'),
        const WarpDef(at: 'exit_r', toMap: 'wind_port', toPoint: 'customs_front'),
      ],
    ),

    MapDef(
      id: 'warehouse',
      name: 'Склад у западной стены',
      indoor: true,
      battleBg: 'city',
      npcs: [
        NpcDef(id: 'smuggler_boss', name: 'Гарос', sprite: 'smuggler', point: 'boss',
            mark: (s) => !hasPassage(s), talk: [Talk('smuggler_deal', (s) => !hasPassage(s)), const Talk('smuggler_idle')]),
        NpcDef(id: 'thug1', name: 'Контрабандист', sprite: 'smuggler', point: 'thug1', talk: [const Talk('smuggler_idle')]),
        NpcDef(id: 'thug2', name: 'Контрабандист', sprite: 'bandit', point: 'thug2', talk: [const Talk('smuggler_idle')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'wind_port', toPoint: 'warehouse_front'),
        const WarpDef(at: 'exit_r', toMap: 'wind_port', toPoint: 'warehouse_front'),
      ],
    ),

    // ------------------------------------------------------------------ корабль
    MapDef(
      id: 'ship',
      name: '«Морская ласточка»',
      battleBg: 'sea',
      npcs: [
        NpcDef(id: 'ship_captain', name: 'Капитан', sprite: 'captain', point: 'captain', talk: [const Talk('ship_captain')]),
        NpcDef(id: 'ship_sailor', name: 'Матрос', sprite: 'sailor', point: 'sailor', wander: 2, talk: [const Talk('ship_sailor')]),
      ],
      objects: [
        ObjDef(id: 'ship_bunk', point: 'bunk', kind: ObjKind.bed, talk: [const Talk('ship_bunk')]),
      ],
      triggers: [
        TriggerDef(area: 'bow_area', scene: 'kraken_attack', when: (s) => s.flag('voyage') && !s.flag('kraken_beaten')),
      ],
    ),

    // ------------------------------------------------------------------ глава 7: порт Зант
    MapDef(
      id: 'zant',
      name: 'Порт Зант',
      battleBg: 'city',
      npcs: [
        NpcDef(id: 'zant_guard', name: 'Рыцарь храма', sprite: 'knight_gold', point: 'gate_guard', talk: [const Talk('zant_gate_guard')]),
        NpcDef(id: 'zant_priest', name: 'Священник', sprite: 'monk', point: 'priest', talk: [const Talk('zant_priest')]),
        NpcDef(id: 'zant_trader', name: 'Торговец', sprite: 'noble_m', point: 'beast_trader',
            mark: (s) => s.chapter == 7 && !s.flag('zant_trader_done'),
            when: (s) => !s.flag('zant_trader_done') || s.flag('zant_trader_reported'), talk: [const Talk('zant_trader')]),
        NpcDef(id: 'zant_market', name: 'Торговка', sprite: 'townswoman', point: 'market', talk: [const Talk('zant_market')]),
        NpcDef(id: 'zant_townsman', name: 'Горожанин', sprite: 'townsman', point: 'townsman1', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), const Talk('zant_townsman')]),
        NpcDef(id: 'zant_townsman2', name: 'Горожанин', sprite: 'villager_m', point: 'townsman2', wander: 3,
            talk: [const Talk('zant_townsman')]),
        NpcDef(id: 'zant_captain', name: 'Капитан', sprite: 'captain', point: 'captain_z', talk: [const Talk('ship_captain')]),
      ],
      objects: [
        ObjDef(id: 'church_sign_z', point: 'church_sign', kind: ObjKind.sign, talk: [const Talk('church_sign')]),
        const ObjDef(id: 'fish_zant', point: 'fish_zant', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'exit_north_zone', toMap: 'great_forest', toPoint: 'entry'),
        const WarpDef(at: 'inn_door', toMap: 'zant_inn', toPoint: 'entry'),
        const WarpDef(at: 'ship_zone', toMap: 'ship', toPoint: 'entry'),
        WarpDef(at: 'church_door', toMap: '', toPoint: '', when: _never, blockedScene: 'church_sign'),
        for (var i = 0; i < 5; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'zant_inn',
      name: 'Таверна «Святой якорь»',
      indoor: true,
      npcs: [
        NpcDef(id: 'zant_innkeeper', name: 'Хозяйка', sprite: 'maid', point: 'keeper', talk: [const Talk('zant_innkeeper')]),
        NpcDef(id: 'zant_pilgrim', name: 'Пилигрим', sprite: 'priest', point: 'guest',
            mark: (s) => !s.quests.containsKey('z_letter'), talk: [const Talk('side_pilgrim')]),
      ],
      objects: [
        ObjDef(id: 'zant_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'zant_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'zant', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'zant', toPoint: 'inn_front'),
      ],
    ),

    // ------------------------------------------------------------------ глава 7: Великий лес
    MapDef(
      id: 'great_forest',
      name: 'Великий лес',
      battleBg: 'forest',
      objects: [
        for (var i = 1; i <= 6; i++)
          ObjDef(id: 'gf_herb$i', point: 'herb$i', kind: ObjKind.herb, loot: _herbLoot, respawnDays: 2),
        ObjDef(id: 'gf_camp', point: 'camp', kind: ObjKind.bed, talk: [const Talk('camp_bed')]),
        const ObjDef(id: 'gf_fish', point: 'fish_river', kind: ObjKind.fishing),
        ObjDef(id: 'gf_sign', point: 'sign', kind: ObjKind.sign, talk: [const Talk('gforest_sign')]),
        ObjDef(id: 'chest_great_forest', point: 'chest_forest', kind: ObjKind.chest,
            loot: {'potion': 2, 'crystal_shard': 1}, money: 200),
        ObjDef(id: 'chest_swamp', point: 'chest_swamp', kind: ObjKind.chest, loot: {'ore_silver': 2, 'mana_tea': 2},
            money: 600, when: (s) => s.defeated.containsKey('gf_frog')),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'zant', toPoint: 'entry'),
        WarpDef(at: 'exit_north_zone', toMap: 'doldia', toPoint: 'entry', when: hasFlag('doldia_ok'),
            blockedScene: 'forest_north_blocked'),
      ],
      spawns: [
        ...bountySpawns('great_forest'),
        const SpawnDef(id: 'gf_bear1', point: 'bear1', group: 'bears', sprite: 'mob:bear', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'gf_bear2', point: 'bear2', group: 'forest_mix', sprite: 'mob:bear', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'gf_spider1', point: 'spider1', group: 'spiders2', sprite: 'mob:spider2', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'gf_spider2', point: 'spider2', group: 'spiders2', sprite: 'mob:spider2', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'gf_racoon', point: 'racoon1', group: 'racoons', sprite: 'mob:racoon', respawnDays: 2, wander: 4,
            aggro: 3),
        const SpawnDef(id: 'gf_kappa1', point: 'kappa1', group: 'kappas', sprite: 'mob:kappa_red', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'gf_kappa2', point: 'kappa2', group: 'kappas', sprite: 'mob:kappa_red', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'gf_bear3', point: 'snake1', group: 'bears', sprite: 'mob:bear', respawnDays: 3, wander: 2),
        const SpawnDef(id: 'gf_frog', point: 'frog_boss', group: 'frog_king', sprite: 'boss:boss_frog2', respawnDays: -1,
            wander: 1, aggro: 3),
      ],
      triggers: [
        TriggerDef(area: 'cage_area', scene: 'forest_cage', when: (s) => s.chapter == 7 && !s.flag('doldia_ok')),
        TriggerDef(area: 'frog_area', scene: 'frog_warning', when: (s) => !s.defeated.containsKey('gf_frog')),
      ],
    ),

    // ------------------------------------------------------------------ глава 7: деревня Дольдиа
    MapDef(
      id: 'doldia',
      name: 'Деревня Дольдиа',
      battleBg: 'forest',
      npcs: [
        NpcDef(id: 'gustav', name: 'Густав', sprite: 'doldia_chief', point: 'chief',
            mark: (s) => s.flag('beast_stolen') && !s.flag('beast_saved'), talk: [const Talk('doldia_chief')]),
        NpcDef(id: 'gyes', name: 'Гюэс', sprite: 'gyes', point: 'gyes', mark: questReady('b_bears'),
            talk: [const Talk('doldia_gyes')]),
        NpcDef(id: 'minitona', name: 'Минитона', sprite: 'beast_girl', point: 'minitona', wander: 2,
            mark: (s) => !s.quests.containsKey('b_herbs') || isQuestReady(s, 'b_herbs'), talk: [const Talk('doldia_minitona')]),
        NpcDef(id: 'tersena', name: 'Терсена', sprite: 'beast_girl', point: 'tersena', talk: [const Talk('doldia_tersena')]),
        NpcDef(id: 'doldia_w1', name: 'Воин Дольдиа', sprite: 'beast_warrior', point: 'warrior1',
            talk: [Talk('doldia_rain_blocked', noFlag('doldia_done')), const Talk('doldia_warrior')]),
        NpcDef(id: 'doldia_w2', name: 'Воин Дольдиа', sprite: 'beast_warrior', point: 'warrior2', talk: [const Talk('doldia_warrior')]),
        NpcDef(id: 'doldia_elder', name: 'Старая охотница', sprite: 'old_woman', point: 'elder_w', talk: [const Talk('doldia_trader')]),
        NpcDef(id: 'doldia_kid1', name: 'Ребёнок', sprite: 'lion_boy', point: 'kid1', wander: 3, talk: [const Talk('doldia_kid')]),
        NpcDef(id: 'doldia_kid2', name: 'Ребёнок', sprite: 'beast_girl', point: 'kid2', wander: 3, talk: [const Talk('doldia_kid')]),
        NpcDef(id: 'holy_beast_npc', name: 'Святой Зверь', sprite: 'mob:holy_beast', point: 'holy_beast',
            when: (s) => !s.flag('beast_stolen') || s.flag('beast_saved'), talk: [const Talk('doldia_shrine')]),
      ],
      objects: [
        ObjDef(id: 'doldia_camp', point: 'camp', kind: ObjKind.bed, talk: [const Talk('camp_bed')]),
        ObjDef(id: 'great_tree', point: 'great_tree', kind: ObjKind.sign, talk: [const Talk('great_tree')]),
        ObjDef(id: 'doldia_shrine', point: 'shrine', kind: ObjKind.generic,
            talk: [Talk('doldia_shrine_empty', (s) => s.flag('beast_stolen') && !s.flag('beast_saved')), const Talk('doldia_shrine')]),
        ObjDef(id: 'doldia_cooking', point: 'cooking', kind: ObjKind.generic, talk: [const Talk('stove')]),
        const ObjDef(id: 'fish_doldia', point: 'fish_doldia', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'great_forest', toPoint: 'from_doldia'),
        WarpDef(at: 'exit_north_zone', toMap: 'millishion', toPoint: 'entry', when: hasFlag('doldia_done'),
            blockedScene: 'doldia_rain_blocked'),
        WarpDef(at: 'exit_east_zone', toMap: 'slaver_den', toPoint: 'entry', when: hasFlag('beast_stolen'),
            blockedScene: 'doldia_east_blocked'),
        const WarpDef(at: 'jail_door', toMap: 'doldia_jail', toPoint: 'entry'),
        WarpDef(at: 'chief_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        for (var i = 0; i < 5; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'doldia_jail',
      name: 'Тюрьма Дольдиа',
      indoor: true,
      npcs: [
        NpcDef(id: 'jail_guard', name: 'Воин Дольдиа', sprite: 'beast_warrior', point: 'guard', talk: [const Talk('doldia_warrior')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'doldia', toPoint: 'jail_front'),
        const WarpDef(at: 'exit_r', toMap: 'doldia', toPoint: 'jail_front'),
      ],
    ),

    // ------------------------------------------------------------------ глава 7: логово работорговцев
    MapDef(
      id: 'slaver_den',
      name: 'Логово работорговцев',
      battleBg: 'cave',
      objects: [
        ObjDef(id: 'chest_den', point: 'chest_den', kind: ObjKind.chest, loot: {'potion': 3, 'mana_water': 2},
            money: 900, when: (s) => s.flag('den_boss_done')),
        ObjDef(id: 'chest_loot', point: 'chest_loot', kind: ObjKind.chest, loot: {'ore_silver': 1, 'antidote': 2}, money: 300),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'doldia', toPoint: 'from_den'),
      ],
      spawns: [
        const SpawnDef(id: 'den_guards1', point: 'guards1', group: 'slavers', sprite: 'char:slaver', respawnDays: -1, wander: 2,
            aggro: 4),
        const SpawnDef(id: 'den_guards2', point: 'guards2', group: 'slavers', sprite: 'char:slaver', respawnDays: -1, wander: 2,
            aggro: 4),
        const SpawnDef(id: 'den_mage', point: 'mage', group: 'slavers2', sprite: 'char:mage_enemy', respawnDays: -1, wander: 2,
            aggro: 4),
      ],
      triggers: [
        TriggerDef(area: 'kids_area', scene: 'den_kids', when: noFlag('kids_freed')),
        TriggerDef(area: 'boss_area', scene: 'den_boss', when: noFlag('den_boss_done')),
        TriggerDef(area: 'beast_area', scene: 'den_beast', when: (s) => s.flag('den_boss_done') && !s.flag('beast_saved')),
      ],
    ),

    // ------------------------------------------------------------------ глава 7: Миллишион
    MapDef(
      id: 'millishion',
      name: 'Святой город Миллишион',
      battleBg: 'city',
      npcs: [
        NpcDef(id: 'mia', name: 'Кто-то под прилавком', sprite: 'lion_boy', point: 'mia',
            when: (s) => s.chapter == 7 && offerable('early_mia', always())(s), mark: always(),
            talk: [const Talk('beast_kid_start')]),
        NpcDef(id: 'millis_knight1', name: 'Рыцарь храма', sprite: 'knight_gold', point: 'knight1', talk: [const Talk('millis_knight')]),
        NpcDef(id: 'millis_knight2', name: 'Рыцарь храма', sprite: 'guard', point: 'knight2', talk: [const Talk('millis_knight')]),
        NpcDef(id: 'millis_priest', name: 'Священник', sprite: 'monk', point: 'priest', talk: [const Talk('millis_priest')]),
        NpcDef(id: 'millis_townsman', name: 'Горожанин', sprite: 'townsman', point: 'townsman1', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), const Talk('millis_townsman')]),
        NpcDef(id: 'millis_townsman2', name: 'Горожанка', sprite: 'noble_girl', point: 'townsman2', wander: 3,
            talk: [const Talk('millis_townsman')]),
        NpcDef(id: 'millis_bard', name: 'Бард', sprite: 'adv_m', point: 'bard', talk: [const Talk('millis_bard')]),
        NpcDef(id: 'millis_market', name: 'Торговец', sprite: 'merchant', point: 'market', talk: [const Talk('millis_market')]),
        NpcDef(id: 'millis_smith', name: 'Кузнец', sprite: 'smith', point: 'smith', facing: 'left', talk: [const Talk('millis_smith')]),
        NpcDef(id: 'millis_arena', name: 'Распорядитель арены', sprite: 'gladiator', point: 'arena_master',
            talk: [const Talk('arena')]),
        NpcDef(id: 'millis_fair', name: 'Распорядитель ярмарки', sprite: 'merchant', point: 'fair_master', talk: [const Talk('fair')]),
        NpcDef(id: 'millis_realtor', name: 'Риелтор', sprite: 'noble_m', point: 'realtor', talk: [const Talk('realtor')]),
        NpcDef(id: 'geese', name: 'Гиз', sprite: 'geese', point: 'geese', mark: (s) => !s.flag('met_geese'),
            talk: [const Talk('millis_geese')]),
      ],
      objects: [
        ObjDef(id: 'search_board', point: 'search_board', kind: ObjKind.sign, talk: [const Talk('search_board')]),
        ObjDef(id: 'cathedral_sign', point: 'cathedral_sign', kind: ObjKind.sign, talk: [const Talk('cathedral_sign')]),
        ObjDef(id: 'tavern_sign', point: 'tavern_sign', kind: ObjKind.sign, talk: [const Talk('tavern_sign')]),
        ObjDef(id: 'millis_forge', point: 'forge', kind: ObjKind.generic, talk: [const Talk('millis_smith')]),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'doldia', toPoint: 'from_millis'),
        WarpDef(at: 'exit_north_zone', toMap: 'red_jaw', toPoint: 'entry', when: hasFlag('ch7_done'),
            blockedScene: 'millis_north_gate'),
        const WarpDef(at: 'tavern_door', toMap: 'millis_tavern', toPoint: 'entry'),
        WarpDef(at: 'cathedral_door', toMap: '', toPoint: '', when: _never, blockedScene: 'cathedral_sign'),
        WarpDef(at: 'guild_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        WarpDef(at: 'house0_door', toMap: 'house_millis', toPoint: 'entry', when: hasFlag('house_owned'),
            blockedScene: 'house_for_sale'),
        for (var i = 1; i < 8; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'millis_tavern',
      name: 'Таверна «Белый олень»',
      indoor: true,
      npcs: [
        NpcDef(id: 'paul_millis', name: 'Пол', sprite: 'father', point: 'paul', mark: (s) => s.flag('paul_lead') && !s.flag('ch7_done'),
            talk: [Talk('paul_meet', (s) => !s.flag('ch7_done')), const Talk('paul_idle7')]),
        NpcDef(id: 'norn', name: 'Норн', sprite: 'norn', point: 'norn', talk: [const Talk('norn_talk')]),
        NpcDef(id: 'vierra', name: 'Вьера', sprite: 'paul_ally', point: 'vierra', mark: questActive('z_letter'),
            talk: [Talk('side_vierra_letter', questActive('z_letter')), const Talk('millis_vierra')]),
        NpcDef(id: 'millis_innkeeper', name: 'Хозяин', sprite: 'innkeeper', point: 'keeper', talk: [const Talk('millis_innkeeper')]),
        NpcDef(id: 'millis_gambler', name: 'Картёжник', sprite: 'adv_f', point: 'cards', talk: [const Talk('rik_gambler')]),
      ],
      objects: [
        ObjDef(id: 'millis_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'millis_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'millishion', toPoint: 'tavern_front'),
        const WarpDef(at: 'exit_r', toMap: 'millishion', toPoint: 'tavern_front'),
      ],
    ),

    // ------------------------------------------------------------------ глава 8: Красная Челюсть
    MapDef(
      id: 'red_jaw',
      name: 'Красная Челюсть',
      battleBg: 'canyon',
      npcs: [
        NpcDef(id: 'orsted_npc', name: 'Орстед', sprite: 'orsted', point: 'orsted',
            when: (s) => s.chapter == 8 && !s.flag('orsted_met'), talk: [const Talk('orsted_meet')]),
        NpcDef(id: 'nanahoshi_npc', name: 'Девушка в маске', sprite: 'nanahoshi', point: 'nanahoshi',
            when: (s) => s.chapter == 8 && !s.flag('orsted_met'), talk: [const Talk('orsted_meet')]),
      ],
      objects: [
        ObjDef(id: 'jaw_camp', point: 'camp', kind: ObjKind.bed, talk: [const Talk('camp_bed')]),
        ObjDef(id: 'chest_jaw', point: 'chest_jaw', kind: ObjKind.chest, loot: {'potion': 2, 'dragon_scale': 1}, money: 300),
        ObjDef(id: 'chest_tengu', point: 'chest_tengu', kind: ObjKind.chest, loot: {'ore_silver': 3, 'crystal_shard': 2},
            money: 900, when: (s) => s.defeated.containsKey('rj_tengu')),
        ObjDef(id: 'border_stone', point: 'ruijerd_farewell', kind: ObjKind.sign, talk: [const Talk('border_stone')]),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'millishion', toPoint: 'from_north'),
        WarpDef(at: 'exit_north_zone', toMap: 'fittoa_ruins', toPoint: 'entry', when: hasFlag('orsted_met'),
            blockedScene: 'border_stone'),
      ],
      spawns: [
        ...bountySpawns('red_jaw'),
        const SpawnDef(id: 'rj_drake1', point: 'drake1', group: 'drakes', sprite: 'mob:dragonling', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'rj_drake2', point: 'drake2', group: 'drakes2', sprite: 'mob:dragonling', respawnDays: 3, wander: 3),
        const SpawnDef(id: 'rj_raptor1', point: 'raptor1', group: 'raptors', sprite: 'mob:trex', respawnDays: 2, wander: 4,
            aggro: 5),
        const SpawnDef(id: 'rj_raptor2', point: 'raptor2', group: 'jaw_mix', sprite: 'mob:trex', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'rj_owl1', point: 'owl1', group: 'owls', sprite: 'mob:owl', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'rj_owl2', point: 'owl2', group: 'owls', sprite: 'mob:owl', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'rj_tengu', point: 'tengu', group: 'jaw_tengu', sprite: 'boss:boss_tengu', respawnDays: -1,
            wander: 0, aggro: 2),
      ],
      triggers: [
        TriggerDef(area: 'orsted_area', scene: 'orsted_meet', when: (s) => s.chapter == 8 && !s.flag('orsted_met')),
        TriggerDef(area: 'border_area', scene: 'ruijerd_farewell',
            when: (s) => s.flag('orsted_met') && !s.flag('ruijerd_left')),
        TriggerDef(area: 'tengu_area', scene: 'tengu_warning', when: (s) => !s.defeated.containsKey('rj_tengu')),
      ],
    ),

    // ------------------------------------------------------------------ глава 8: развалины Фиттоа
    MapDef(
      id: 'fittoa_ruins',
      name: 'Развалины Фиттоа',
      battleBg: 'field',
      npcs: [
        NpcDef(id: 'tim_f', name: 'Тим', sprite: 'kid_b', point: 'tim_spot', when: hasFlag('tim_helped'),
            mark: noFlag('tim_reunion'),
            talk: [Talk('tim_fittoa', noFlag('tim_reunion')), const Talk('tim_fittoa_after')]),
        NpcDef(id: 'refugee1', name: 'Беженец', sprite: 'villager_m', point: 'refugee1', wander: 2, talk: [const Talk('refugee_talk')]),
        NpcDef(id: 'refugee2', name: 'Беженка', sprite: 'villager_f', point: 'refugee2', wander: 2, talk: [const Talk('refugee_talk2')]),
        NpcDef(id: 'refugee3', name: 'Беженец', sprite: 'townsman', point: 'refugee3', wander: 3, talk: [const Talk('refugee_talk')]),
        NpcDef(id: 'hans_fittoa', name: 'Старый Ханс', sprite: 'farmer', point: 'old_farmer', talk: [const Talk('old_farmer_fittoa')]),
        NpcDef(id: 'camp_merchant', name: 'Торговка', sprite: 'old_woman', point: 'camp_merchant', talk: [const Talk('camp_merchant')]),
      ],
      objects: [
        ObjDef(id: 'memorial', point: 'memorial', kind: ObjKind.sign, talk: [const Talk('memorial')]),
        ObjDef(id: 'fittoa_cooking', point: 'cooking', kind: ObjKind.generic, talk: [const Talk('stove')]),
        const ObjDef(id: 'fish_fittoa', point: 'fish_fittoa', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'red_jaw', toPoint: 'from_asura'),
        const WarpDef(at: 'hq_door', toMap: 'refugee_hq', toPoint: 'entry'),
        WarpDef(at: 'exit_north_zone', toMap: 'north_road', toPoint: 'entry',
            when: (s) => s.flag('ch8_done') && s.flag('path_north'), blockedScene: 'fittoa_north_gate'),
      ],
    ),

    MapDef(
      id: 'refugee_hq',
      name: 'Шатёр лагеря беженцев',
      indoor: true,
      npcs: [
        NpcDef(id: 'alphonse', name: 'Альфонс', sprite: 'priest', point: 'alphonse', mark: (s) => !s.flag('heard_sauros'),
            talk: [Talk('alphonse_news', (s) => !s.flag('heard_sauros')), const Talk('alphonse_idle')]),
        NpcDef(id: 'hq_clerk', name: 'Писарь', sprite: 'clerk', point: 'clerk', talk: [const Talk('refugee_talk2')]),
      ],
      objects: [
        ObjDef(id: 'hq_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'hq_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'fittoa_ruins', toPoint: 'hq_front'),
        const WarpDef(at: 'exit_r', toMap: 'fittoa_ruins', toPoint: 'hq_front'),
      ],
    ),

    MapDef(
      id: 'house_roa',
      name: 'Твой дом в Роа',
      indoor: true,
      objects: [
        ObjDef(id: 'house_roa_storage', point: 'storage', kind: ObjKind.generic, talk: [const Talk('house_storage')]),
        ObjDef(id: 'house_roa_bed', point: 'bed', kind: ObjKind.bed, when: hasFlag('house_bed'), talk: [const Talk('house_bed_s')]),
        ObjDef(id: 'house_roa_garden', point: 'garden', kind: ObjKind.generic, when: hasFlag('house_garden'),
            talk: [const Talk('house_garden')]),
        ObjDef(id: 'house_roa_shelf', point: 'shelf', kind: ObjKind.generic, when: hasFlag('house_shelf'), talk: [const Talk('house_shelf')]),
        ObjDef(id: 'house_roa_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'roa', toPoint: 'home_front'),
        const WarpDef(at: 'exit_r', toMap: 'roa', toPoint: 'home_front'),
      ],
    ),

    MapDef(
      id: 'house_millis',
      name: 'Твой дом в Миллишионе',
      indoor: true,
      objects: [
        ObjDef(id: 'house_millis_storage', point: 'storage', kind: ObjKind.generic, talk: [const Talk('house_storage')]),
        ObjDef(id: 'house_millis_bed', point: 'bed', kind: ObjKind.bed, when: hasFlag('house_bed'), talk: [const Talk('house_bed_s')]),
        ObjDef(id: 'house_millis_garden', point: 'garden', kind: ObjKind.generic, when: hasFlag('house_garden'),
            talk: [const Talk('house_garden')]),
        ObjDef(id: 'house_millis_shelf', point: 'shelf', kind: ObjKind.generic, when: hasFlag('house_shelf'), talk: [const Talk('house_shelf')]),
        ObjDef(id: 'house_millis_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'millishion', toPoint: 'home_front'),
        const WarpDef(at: 'exit_r', toMap: 'millishion', toPoint: 'home_front'),
      ],
    ),

    // ------------------------------------------------------------------ глава 9: север
    MapDef(
      id: 'north_road',
      name: 'Северная дорога',
      battleBg: 'snow',
      npcs: [
        NpcDef(id: 'wolf_cub', name: 'Волчонок', sprite: 'mob:snow_wolf', point: 'wolf_cub', wander: 1,
            when: (s) => s.chapter >= 9 && !s.pets.contains('snow_wolf'), talk: [const Talk('pet_wolf')]),
      ],
      objects: [
        for (var i = 1; i <= 5; i++)
          ObjDef(id: 'nr_herb$i', point: 'herb$i', kind: ObjKind.herb, loot: _herbLoot, respawnDays: 2),
        ObjDef(id: 'nr_camp', point: 'camp', kind: ObjKind.bed, talk: [const Talk('camp_bed')]),
        const ObjDef(id: 'nr_icefish', point: 'ice_fish', kind: ObjKind.fishing),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'fittoa_ruins', toPoint: 'from_north'),
        const WarpDef(at: 'exit_north_zone', toMap: 'rosenberg', toPoint: 'entry'),
        WarpDef(at: 'cave_zone', toMap: 'ice_cave', toPoint: 'entry', when: hasFlag('arrow_joined'), blockedScene: 'ice_cave_blocked'),
      ],
      spawns: [
        SpawnDef(id: 'legend_yeti', point: 'legend', group: 'legend_yeti', sprite: 'boss:white_terror', wander: 1, respawnDays: -1,
            when: hasFlag('rumor_legend_yeti')),
        ...bountySpawns('north_road'),
        const SpawnDef(id: 'nr_wolves1', point: 'wolves1', group: 'snow_wolves', sprite: 'mob:snow_wolf', respawnDays: 2, wander: 4,
            aggro: 5),
        const SpawnDef(id: 'nr_wolves2', point: 'wolves2', group: 'snow_wolves', sprite: 'mob:snow_wolf', respawnDays: 2, wander: 3),
        const SpawnDef(id: 'nr_wisp', point: 'wisp1', group: 'frost_slimes', sprite: 'mob:ice_wisp', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'nr_slime', point: 'slime1', group: 'frost_slimes', sprite: 'mob:frost_slime', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'nr_owl', point: 'owl1', group: 'snow_owls', sprite: 'mob:snow_owl', respawnDays: 2, wander: 2),
        const SpawnDef(id: 'nr_bear', point: 'bear1', group: 'frost_bears', sprite: 'mob:frost_bear', respawnDays: 3, wander: 2),
        const SpawnDef(id: 'nr_bandits', point: 'bandit_camp', group: 'snow_bandits', sprite: 'char:snow_bandit', respawnDays: 3,
            wander: 2, aggro: 4),
      ],
      triggers: [
        TriggerDef(area: 'old_pine', scene: 'lantern_pine', when: questActive('early_lantern'), once: false),
        TriggerDef(area: 'wolf_den', scene: 'wolf_den_fight', when: (s) => s.flag('arrow_met') && !s.flag('wolf_den_done')),
      ],
    ),

    MapDef(
      id: 'rosenberg',
      name: 'Розенберг',
      battleBg: 'snow',
      npcs: [
        NpcDef(id: 'bernt', name: 'Старый Бернт', sprite: 'demon_elder', point: 'bernt', when: _chMin(9),
            mark: offerable('early_lantern', _chMin(9)),
            talk: [
              Talk('lantern_start', offerable('early_lantern', _chMin(9))),
              Talk('lantern_wait', questActive('early_lantern')),
              const Talk('lantern_after'),
            ]),
        NpcDef(id: 'rosen_guard', name: 'Стражник', sprite: 'north_guard', point: 'guard', talk: [const Talk('rosen_guard')]),
        NpcDef(id: 'rosen_townsman', name: 'Горожанин', sprite: 'villager_m', point: 'townsman1', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), const Talk('rosen_townsman')]),
        NpcDef(id: 'rosen_townsman2', name: 'Горожанка', sprite: 'villager_f', point: 'townsman2', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), const Talk('rosen_townsman')]),
        NpcDef(id: 'rosen_old', name: 'Старик', sprite: 'priest', point: 'old_man', talk: [const Talk('rosen_old_man')]),
        NpcDef(id: 'rosen_market', name: 'Торговец', sprite: 'merchant', point: 'market', talk: [const Talk('rosen_market')]),
        NpcDef(id: 'rosen_smith', name: 'Кузнец', sprite: 'smith', point: 'smith', facing: 'left', talk: [const Talk('rosen_smith')]),
        NpcDef(id: 'rosen_alchemist', name: 'Алхимичка', sprite: 'townswoman', point: 'alchemist',
            mark: noFlag('alchemy_learned'), talk: [const Talk('rosen_alchemist')]),
        NpcDef(id: 'winter_master', name: 'Распорядитель забав', sprite: 'north_guard', point: 'winter_master',
            talk: [const Talk('winter_fun')]),
        NpcDef(id: 'rosen_kids', name: 'Дети', sprite: 'kid_b', point: 'kids', wander: 2, talk: [const Talk('winter_fun')]),
      ],
      objects: [
        ObjDef(id: 'rosen_forge', point: 'forge', kind: ObjKind.generic, talk: [const Talk('rosen_smith')]),
        const ObjDef(id: 'rosen_icefish', point: 'ice_fish', kind: ObjKind.fishing),
        ObjDef(id: 'ranoa_sign', point: 'ranoa_sign', kind: ObjKind.sign, talk: [const Talk('ranoa_sign')]),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'north_road', toPoint: 'from_rosen'),
        WarpDef(at: 'exit_west_zone', toMap: 'sharia', toPoint: 'entry', when: hasFlag('ch9_done'), blockedScene: 'ranoa_road_blocked'),
        const WarpDef(at: 'guild_door', toMap: 'rosen_guild', toPoint: 'entry'),
        const WarpDef(at: 'inn_door', toMap: 'rosen_inn', toPoint: 'entry'),
        for (var i = 0; i < 7; i++)
          WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    // ------------------------------------------------------------------ семейный дом в Шарии (глава 12)
    MapDef(
      id: 'family_home',
      name: 'Дом Грейратов',
      indoor: true,
      npcs: [
        NpcDef(id: 'norn_home', name: 'Норн', sprite: 'norn', point: 'norn', when: hasFlag('house_cleared'),
            mark: (s) => !s.flag('sisters_ok') || !s.flag('norn_ok'), talk: [const Talk('norn_home_talk')]),
        NpcDef(id: 'aisha_home', name: 'Айша', sprite: 'aisha', point: 'aisha', when: hasFlag('house_cleared'),
            talk: [const Talk('aisha_talk')]),
        NpcDef(id: 'zenith_home', name: 'Зенит', sprite: 'mother', point: 'zenith', when: hasFlag('house_cleared'),
            mark: noFlag('zenith_care'), talk: [const Talk('zenith_home')]),
        NpcDef(id: 'lilia_home', name: 'Лилия', sprite: 'maid', point: 'lilia', when: hasFlag('house_cleared'),
            talk: [const Talk('lilia_home')]),
        // гости: кто зашёл сегодня (по дню)
        for (final g in guests)
          NpcDef(id: 'guest_${g.id}', name: g.name, sprite: g.sprite, point: 'guest', when: (s) => guestToday(s) == g.id,
              mark: (s) => s.flagValue('gv_${g.id}_day') != s.day + 1, talk: [Talk('guest_${g.id}')]),
      ],
      objects: [
        const ObjDef(id: 'yolka_family', point: 'yolka', kind: ObjKind.generic, when: yolkaHome, talk: [Talk('yolka_look')]),
        ObjDef(id: 'family_beds', point: 'beds', kind: ObjKind.bed,
            talk: [Talk('family_bed', hasFlag('house_cleared')), const Talk('locked')]),
        ObjDef(id: 'family_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
        ObjDef(id: 'family_table', point: 'dinner_table', kind: ObjKind.generic,
            talk: [Talk('family_dinner', hasFlag('house_cleared')), const Talk('locked')]),
        ObjDef(id: 'family_games', point: 'game_table', kind: ObjKind.generic,
            talk: [Talk('game_table', hasFlag('fh_game_table')), const Talk('game_table_empty')]),
        ObjDef(id: 'family_chest', point: 'chest_home', kind: ObjKind.generic, talk: [const Talk('house_storage')]),
        ObjDef(id: 'family_stairs', point: 'basement', kind: ObjKind.generic, talk: [const Talk('basement_stairs')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'sharia', toPoint: 'ghost_front'),
        const WarpDef(at: 'exit_r', toMap: 'sharia', toPoint: 'ghost_front'),
        const WarpDef(at: 'back_l', toMap: 'family_yard', toPoint: 'entry'),
        const WarpDef(at: 'back_r', toMap: 'family_yard', toPoint: 'entry'),
      ],
    ),

    MapDef(
      id: 'family_basement',
      name: 'Подвал',
      indoor: true,
      battleBg: 'academy',
      npcs: [
        NpcDef(id: 'zanoba_ws', name: 'Заноба', sprite: 'zanoba', point: 'zanoba_ws', when: hasFlag('ch13_started'),
            mark: noFlag('armor_done'), talk: [const Talk('workshop')]),
        NpcDef(id: 'cliff_ws', name: 'Клифф', sprite: 'cliff', point: 'cliff_ws', when: hasFlag('ch13_started'),
            talk: [const Talk('workshop')]),
      ],
      objects: [
        const ObjDef(id: 'chest_doll', point: 'chest_doll', kind: ObjKind.chest, loot: {'crystal_shard': 3, 'mana_brew': 2},
            money: 800),
        ObjDef(id: 'armor_bench', point: 'workbench', kind: ObjKind.generic, when: hasFlag('ch13_started'),
            talk: [const Talk('workshop')]),
      ],
      triggers: [
        TriggerDef(area: 'dolls_area', scene: 'basement_dolls', when: noFlag('house_cleared'), once: false),
      ],
      warps: [
        const WarpDef(at: 'exit', toMap: 'family_home', toPoint: 'basement_out'),
      ],
    ),

    MapDef(
      id: 'family_yard',
      name: 'Двор Грейратов',
      npcs: [
        NpcDef(id: 'paul_yard', name: 'Пол', sprite: 'father', point: 'paul_yard', when: hasFlag('paul_saved'),
            mark: (s) => s.chapter >= 12 && !s.flag('paul_home_done'), talk: [const Talk('paul_home')]),
      ],
      objects: [
        for (var i = 0; i < 6; i++)
          ObjDef(id: 'plot_$i', point: 'plot_$i', kind: ObjKind.generic,
              when: i < 3 ? null : hasFlag('fh_greenhouse'), talk: [Talk('plot_$i')]),
        ObjDef(id: 'spar_spot', point: 'spar_spot', kind: ObjKind.generic, talk: [const Talk('spar_yard')]),
        ObjDef(id: 'paul_grave', point: 'grave', kind: ObjKind.generic, when: hasFlag('paul_died'),
            talk: [const Talk('paul_grave')]),
      ],
      warps: [
        const WarpDef(at: 'door', toMap: 'family_home', toPoint: 'from_yard'),
      ],
    ),

    // ------------------------------------------------------------------ глава 13: лес Орстеда
    MapDef(
      id: 'sharia_woods',
      name: 'Лес за Шарией',
      battleBg: 'forest',
      npcs: [
        NpcDef(id: 'orsted_clearing', name: 'Орстед', sprite: 'orsted', point: 'orsted_spot',
            when: (s) => s.flag('armor_done') && !s.flag('orsted13_done'), talk: [const Talk('orsted13_fight')]),
        NpcDef(id: 'ariel_circle', name: 'Ариэль', sprite: 'ariel', point: 'ariel_circle',
            when: (s) => s.flag('ariel14_plan') && !s.flag('asura_departed'),
            mark: (s) => !s.flag('perugius14_done') || !s.flag('asura_departed'),
            talk: [const Talk('sky_circle')]),
        NpcDef(id: 'merc_wagon', name: 'Купец Бёрк', sprite: 'merchant', point: 'merc_wagon',
            when: (s) => s.quests['sq_merc']?.status == 'active' && !s.flag('talked_merc_contract'), mark: always(),
            talk: [const Talk('sq_merc_wagon')]),
      ],
      triggers: [
        TriggerDef(area: 'clearing_area', scene: 'orsted13_fight',
            when: (s) => s.chapter >= 13 && s.flag('armor_done') && !s.flag('orsted13_done'), once: false),
        TriggerDef(area: 'clearing_area', scene: 'clearing_wait',
            when: (s) => s.chapter >= 13 && !s.flag('armor_done') && !s.flag('orsted13_done'), once: false),
        TriggerDef(area: 'clearing_area', scene: 'golem_test',
            when: (s) => s.flag('o_task2') && !s.flag('o_task2_won'), once: false),
      ],
      objects: [
        ObjDef(id: 'abyss_crystal', point: 'abyss_crystal', kind: ObjKind.generic, when: chapterAtLeast(12),
            talk: [const Talk('abyss')]),
        ObjDef(id: 'sky_circle', point: 'sky_circle', kind: ObjKind.generic, when: chapterAtLeast(14),
            talk: [const Talk('sky_circle')]),
        const ObjDef(id: 'secret_woods_tree', point: 'secret_tree', kind: ObjKind.chest, secret: true,
            loot: {'manatite_shard': 2, 'hi_potion': 2}),
        const ObjDef(id: 'secret_woods_rock', point: 'secret_rock', kind: ObjKind.chest, secret: true, loot: {'tengu_fan': 1},
            money: 500),
      ],
      spawns: [
        SpawnDef(id: 'legend_stag', point: 'legend', group: 'legend_stag', sprite: 'boss:forest_lord', wander: 1, respawnDays: -1,
            when: hasFlag('rumor_legend_stag')),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'sharia', toPoint: 'from_woods'),
        WarpDef(at: 'office_door', toMap: 'orsted_office', toPoint: 'entry', when: hasFlag('orsted13_done'),
            blockedScene: 'orsted_office_locked'),
        WarpDef(at: 'tower_path_zone', toMap: 'tower_f1', toPoint: 'entry', when: hasFlag('tower_seen'), blockedScene: 'tower_gate'),
      ],
    ),
    // ------------------------------------------------------------------ глава 14: Асура
    MapDef(
      id: 'sky_fortress',
      name: 'Небесная крепость Хаос Брейкер',
      battleBg: 'manor',
      indoor: true,
      npcs: [
        NpcDef(id: 'perugius', name: 'Перугиус', sprite: 'knight_gold', point: 'perugius',
            mark: noFlag('perugius14_done'),
            talk: [Talk('perugius14', noFlag('perugius14_done')), const Talk('perugius_after')]),
        NpcDef(id: 'sylvaril', name: 'Сильварил', sprite: 'priest', point: 'sylvaril', talk: [const Talk('sylvaril_talk')]),
        NpcDef(id: 'arumanfi_npc', name: 'Арманфи', sprite: 'adv_m', point: 'arumanfi', talk: [const Talk('arumanfi_talk')]),
      ],
      warps: [
        WarpDef(at: 'exit_l', toMap: 'sharia_woods', toPoint: 'circle_front', when: hasFlag('perugius14_done'),
            blocked: 'Двери крепости открываются только по слову Перугиуса.'),
        WarpDef(at: 'exit_r', toMap: 'sharia_woods', toPoint: 'circle_front', when: hasFlag('perugius14_done'),
            blocked: 'Двери крепости открываются только по слову Перугиуса.'),
      ],
    ),
    MapDef(
      id: 'asura_road',
      name: 'Тракт на Арс',
      battleBg: 'road',
      npcs: [
        NpcDef(id: 'ghislaine_road', name: 'Гислен', sprite: 'ghislaine', point: 'ghislaine_road',
            when: (s) => s.flag('ghislaine14_met') && !s.flag('ambush14_done'), talk: [const Talk('ghislaine14')]),
        NpcDef(id: 'ariel_road', name: 'Ариэль', sprite: 'ariel', point: 'ariel_road',
            when: (s) => s.flag('asura_departed') && !s.flag('ars_arrived'), talk: [const Talk('ariel_road_talk')]),
      ],
      objects: [
        ObjDef(id: 'road_circle', point: 'circle', kind: ObjKind.generic, talk: [const Talk('circle_back')]),
      ],
      spawns: [
        SpawnDef(id: 'legend_knight', point: 'legend_spot', group: 'legend_knight', sprite: 'boss:headless_knight', wander: 1, respawnDays: -1,
            when: hasFlag('rumor_legend_knight')),
        const SpawnDef(id: 'road_wolves14', point: 'camp', group: 'snow_wolves', sprite: 'mob:wolf', wander: 3, respawnDays: 2),
        SpawnDef(id: 'road_deserters', point: 'knight_spot', group: 'darius_remnants', sprite: 'char:guard', wander: 1,
            respawnDays: 1, when: (s) => s.quests['sq_bridge']?.status == 'active' && !isQuestReady(s, 'sq_bridge')),
      ],
      triggers: [
        TriggerDef(area: 'ambush_area', scene: 'road_ambush14',
            when: (s) => s.flag('asura_departed') && !s.flag('ambush14_done'), once: false),
      ],
      warps: [
        WarpDef(at: 'exit_east_zone', toMap: 'ars', toPoint: 'entry', when: hasFlag('ambush14_done'),
            blocked: 'Впереди засада — сначала разберись с ней.'),
      ],
    ),
    MapDef(
      id: 'ars',
      name: 'Арс — столица Асуры',
      battleBg: 'city',
      npcs: [
        NpcDef(id: 'palace_guard14', name: 'Стражник', sprite: 'guard', point: 'palace_guard', talk: [const Talk('palace_guard14')]),
        NpcDef(id: 'luke14', name: 'Люк', sprite: 'luke', point: 'luke_spot',
            when: (s) => s.flag('ars_arrived') && !s.flag('luke14_done'), mark: always(), talk: [const Talk('luke14')]),
        NpcDef(id: 'ghislaine_ars', name: 'Гислен', sprite: 'ghislaine', point: 'ghislaine_spot', when: hasFlag('ars_arrived'),
            talk: [const Talk('ghislaine14')]),
        NpcDef(id: 'noble_a', name: 'Граф Эвклид', sprite: 'noble_m', point: 'noble1',
            when: (s) => s.flag('ars_arrived') && !s.flag('banquet14_done'),
            mark: (s) => !s.flag('noble_a_tried'), talk: [
              Talk('noble_done', hasFlag('noble_a_tried')),
              const Talk('noble14_a'),
            ]),
        NpcDef(id: 'noble_b', name: 'Маркиза Ленора', sprite: 'townswoman', point: 'noble2',
            when: (s) => s.flag('ars_arrived') && !s.flag('banquet14_done'),
            mark: (s) => !s.flag('noble_b_tried'), talk: [
              Talk('noble_done', hasFlag('noble_b_tried')),
              const Talk('noble14_b'),
            ]),
        NpcDef(id: 'noble_c', name: 'Барон Кортес', sprite: 'north_guard', point: 'noble3',
            when: (s) => s.flag('ars_arrived') && !s.flag('banquet14_done'),
            mark: (s) => !s.flag('noble_c_tried'), talk: [
              Talk('noble_done', hasFlag('noble_c_tried')),
              const Talk('noble14_c'),
            ]),
        NpcDef(id: 'euclid_after', name: 'Граф Эвклид', sprite: 'noble_m', point: 'noble1', when: hasFlag('banquet14_done'),
            mark: (s) => offerable('sq_bridge', always())(s) || isQuestReady(s, 'sq_bridge'), talk: [const Talk('euclid_after')]),
        NpcDef(id: 'lenora_after', name: 'Маркиза Ленора', sprite: 'townswoman', point: 'noble2', when: hasFlag('banquet14_done'),
            mark: (s) => offerable('sq_refugees', always())(s) || isQuestReady(s, 'sq_refugees'),
            talk: [const Talk('lenora_after')]),
        NpcDef(id: 'ars_bard', name: 'Бард', sprite: 'adv_m', point: 'bard', talk: [const Talk('ars_bard')]),
        NpcDef(id: 'ars_townsman', name: 'Горожанин', sprite: 'townsman', point: 'townsman1', wander: 2,
            talk: [Talk('ars_townsman2', hasFlag('banquet14_done')), const Talk('ars_townsman')]),
        NpcDef(id: 'ars_townswoman', name: 'Жительница', sprite: 'townswoman', point: 'townswoman1', wander: 2,
            talk: [const Talk('ars_townswoman')]),
        NpcDef(id: 'ars_smith', name: 'Кузнец', sprite: 'smith', point: 'smith', talk: [const Talk('forge_open14')]),
      ],
      objects: [
        ObjDef(id: 'darius_door', point: 'darius_door', kind: ObjKind.generic, talk: [const Talk('darius_door')]),
        ObjDef(id: 'catacomb_hatch', point: 'catacomb_hatch', kind: ObjKind.generic, talk: [const Talk('catacomb_hatch')]),
        ObjDef(id: 'ars_market', point: 'market', kind: ObjKind.generic, talk: [const Talk('ars_market')]),
        ObjDef(id: 'ars_armory', point: 'armory', kind: ObjKind.generic, talk: [const Talk('ars_armory')]),
        const ObjDef(id: 'secret_ars', point: 'secret_ars', kind: ObjKind.chest, secret: true,
            loot: {'elite_core': 1, 'elixir': 2}, money: 800),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'asura_road', toPoint: 'from_ars'),
        WarpDef(at: 'palace_door', toMap: 'ars_palace', toPoint: 'entry', when: hasFlag('ars_arrived'), blockedScene: 'palace_locked'),
      ],
    ),
    MapDef(
      id: 'ars_palace',
      name: 'Дворец Асуры',
      battleBg: 'manor',
      indoor: true,
      npcs: [
        NpcDef(id: 'ariel_room14', name: 'Ариэль', sprite: 'ariel', point: 'ariel_room', when: noFlag('banquet14_done'),
            mark: (s) => arsTasksDone(s) && !s.flag('night14_done'),
            talk: [
              Talk('ariel14_room', (s) => !s.flag('night14_done')),
              const Talk('ariel14_after'),
            ]),
        NpcDef(id: 'fitz_room14', name: 'Фитц', sprite: 'fitz', point: 'fitz_room', when: noFlag('banquet14_done'),
            talk: [const Talk('fitz14_talk')]),
        NpcDef(id: 'luke_room14', name: 'Люк', sprite: 'luke', point: 'luke_room', when: hasFlag('luke14_done'),
            talk: [const Talk('luke14_after')]),
        // банкет: зал полон
        NpcDef(id: 'darius14', name: 'Дариус', sprite: 'noble_m', point: 'darius',
            when: (s) => s.flag('night14_done') && !s.flag('banquet14_done'), talk: [const Talk('noble_done')]),
        NpcDef(id: 'grabel14', name: 'Грабель', sprite: 'noble_m', point: 'grabel',
            when: (s) => s.flag('night14_done') && !s.flag('banquet14_done'), talk: [const Talk('noble_done')]),
        NpcDef(id: 'perugius_hall', name: 'Перугиус', sprite: 'knight_gold', point: 'perugius_spot',
            when: (s) => s.flag('night14_done') && perugiusFavor(s) >= 1 && !s.flag('banquet14_done'),
            talk: [const Talk('perugius_after')]),
        NpcDef(id: 'hall_noble_a', name: 'Знать', sprite: 'noble_girl', point: 'noble_a',
            when: (s) => s.flag('night14_done'), talk: [const Talk('noble_done')]),
        NpcDef(id: 'hall_noble_b', name: 'Знать', sprite: 'noble_m', point: 'noble_b',
            when: (s) => s.flag('night14_done'), talk: [const Talk('noble_done')]),
        NpcDef(id: 'ariel_throne', name: 'Ариэль', sprite: 'ariel', point: 'throne', when: hasFlag('banquet14_done'),
            mark: (s) => s.flag('refugees_ask_ariel') && !s.flag('talked_refugees_housed'),
            talk: [
              Talk('sq_refugees_ariel', (s) => s.flag('refugees_ask_ariel') && !s.flag('talked_refugees_housed')),
              const Talk('ariel14_after'),
            ]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'ars', toPoint: 'palace_front'),
        const WarpDef(at: 'exit_r', toMap: 'ars', toPoint: 'palace_front'),
        const WarpDef(at: 'hall_exit_l', toMap: 'ars', toPoint: 'palace_front'),
        const WarpDef(at: 'hall_exit_r', toMap: 'ars', toPoint: 'palace_front'),
      ],
    ),
    // ------------------------------------------------------------------ глава 16: Бихейрил
    MapDef(
      id: 'irel',
      name: 'Ирель — второй город Бихейрила',
      battleBg: 'forest',
      npcs: [
        NpcDef(id: 'sandor16', name: 'Сандор', sprite: 'captain', point: 'sandor', when: noFlag('sandor_joined'),
            mark: always(), talk: [const Talk('sandor16')]),
        NpcDef(id: 'irel_guard', name: 'Стражник', sprite: 'guard', point: 'gate_guard', talk: [const Talk('irel_guard')]),
        NpcDef(id: 'irel_townsman', name: 'Горожанин Иреля', sprite: 'townsman', point: 'townsman1', wander: 3,
            talk: [Talk('irel_townsman_after', hasFlag('bh_battle_done')), const Talk('irel_townsman')]),
        NpcDef(id: 'irel_woman', name: 'Горожанка', sprite: 'townswoman', point: 'townswoman1', wander: 2,
            talk: [Talk('irel_townsman_after', hasFlag('bh_battle_done')), const Talk('irel_woman')]),
        NpcDef(id: 'irel_kid', name: 'Мальчик', sprite: 'kid_b', point: 'kid', wander: 3, talk: [const Talk('irel_kid')]),
        NpcDef(id: 'irel_priest', name: 'Жрец', sprite: 'priest', point: 'priest', talk: [const Talk('irel_priest')]),
        NpcDef(id: 'irel_market', name: 'Торговка', sprite: 'merchant', point: 'market', talk: [const Talk('irel_market')]),
        NpcDef(id: 'irel_herbalist', name: 'Травница', sprite: 'villager_f', point: 'herbalist',
            talk: [const Talk('irel_herbalist')]),
      ],
      objects: [
        ObjDef(id: 'irel_circle', point: 'circle', kind: ObjKind.generic, talk: [const Talk('irel_circle')]),
        ObjDef(id: 'irel_notice', point: 'notice', kind: ObjKind.sign, talk: [const Talk('irel_notice')]),
        const ObjDef(id: 'secret_irel', point: 'secret_irel', kind: ObjKind.chest, secret: true,
            loot: {'elixir': 2, 'spider_silk': 2}, money: 1500),
      ],
      warps: [
        const WarpDef(at: 'inn_door', toMap: 'irel_inn', toPoint: 'entry'),
        WarpDef(at: 'exit_east_zone', toMap: 'superd_forest', toPoint: 'entry', when: hasFlag('sandor_joined'),
            blocked: 'Стражник: «В лес? Одним? Найдите сначала проводника — старик Сандор на площади знает дорогу».'),
        for (var i = 0; i < 7; i++) WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
        const WarpDef(at: 'hall_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),
    MapDef(
      id: 'irel_inn',
      name: 'Таверна «Сосновая шишка»',
      indoor: true,
      npcs: [
        NpcDef(id: 'irel_innkeeper', name: 'Трактирщик', sprite: 'innkeeper', point: 'keeper', talk: [const Talk('irel_innkeeper')]),
        NpcDef(id: 'irel_bard', name: 'Бард', sprite: 'adv_m', point: 'bard', talk: [const Talk('irel_bard')]),
      ],
      objects: [
        ObjDef(id: 'irel_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'irel_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'irel', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'irel', toPoint: 'inn_front'),
      ],
    ),
    MapDef(
      id: 'superd_forest',
      name: 'Лес супердов',
      battleBg: 'forest',
      npcs: [
        NpcDef(id: 'cap_baby', name: 'Молодой отец', sprite: 'ruijerd', point: 'cap_baby',
            when: (s) => s.flag('superd_cured') && (s.flag('lullaby_sung') || s.flag('lullaby_alone')) && !s.flag('cap_given'),
            mark: always(), talk: [const Talk('lullaby_superd')]),
        NpcDef(id: 'superd_elder', name: 'Старейшина супердов', sprite: 'ruijerd', point: 'superd_elder', when: hasFlag('superd_met'),
            mark: (s) => !s.flag('sokas_quest') || (s.has('sokas_grass', 3) && !s.flag('superd_cured')),
            talk: [
              Talk('superd_elder_after', hasFlag('superd_cured')),
              Talk('superd_elder_wait', hasFlag('sokas_quest')),
              const Talk('superd_elder16'),
            ]),
        NpcDef(id: 'superd_sentinel', name: 'Дозорный суперд', sprite: 'ruijerd', point: 'front',
            when: (s) => s.flag('bh_ready') && !s.flag('bh_battle_done'), mark: always(), talk: [const Talk('bh_battle')]),
        NpcDef(id: 'superd_sick1', name: 'Суперд', sprite: 'ruijerd', point: 'sick1', when: hasFlag('superd_met'),
            talk: [Talk('superd_well', hasFlag('superd_cured')), const Talk('superd_sick')]),
        NpcDef(id: 'superd_sick2', name: 'Суперд', sprite: 'ruijerd', point: 'sick2', when: hasFlag('superd_met'),
            talk: [Talk('superd_well', hasFlag('superd_cured')), const Talk('superd_sick')]),
      ],
      objects: [
        ObjDef(id: 'superd_well_obj', point: 'well', kind: ObjKind.well, talk: [const Talk('well')]),
        ObjDef(id: 'sokas_sign', point: 'cave_sign', kind: ObjKind.sign, talk: [const Talk('sokas_sign')]),
        const ObjDef(id: 'secret_superd', point: 'secret_superd', kind: ObjKind.chest, secret: true,
            loot: {'elixir': 2, 'elite_core': 1}, money: 1200),
      ],
      spawns: [
        SpawnDef(id: 'legend_deer', point: 'legend_bh', group: 'legend_deer', sprite: 'boss:frost_lord', wander: 1, respawnDays: -1,
            when: hasFlag('rumor_legend_deer')),
        const SpawnDef(id: 'bh_wolves1', point: 'wolves1', group: 'forest_wolves', sprite: 'mob:wolf', wander: 3, respawnDays: 2),
        const SpawnDef(id: 'bh_wolves2', point: 'wolves2', group: 'forest_wolves', sprite: 'mob:wolf', wander: 3, respawnDays: 2),
        SpawnDef(id: 'bh_patrol', point: 'geese_spot', group: 'biheiril_patrol', sprite: 'char:guard', wander: 2, respawnDays: 3,
            when: (s) => s.flag('superd_met') && !s.flag('bh_battle_done')),
      ],
      triggers: [
        TriggerDef(area: 'village_gate', scene: 'superd_arrival', when: (s) => s.chapter >= 16 && !s.flag('superd_met')),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'irel', toPoint: 'from_forest'),
        const WarpDef(at: 'cave_zone', toMap: 'sokas_cave', toPoint: 'entry'),
        for (var i = 0; i < 3; i++) WarpDef(at: 'hut${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),
    MapDef(
      id: 'sokas_cave',
      name: 'Пещера Сокаса',
      battleBg: 'cave',
      indoor: true,
      fog: true,
      objects: [
        ObjDef(id: 'sokas_1', point: 'grass1', kind: ObjKind.generic, when: (s) => s.flag('sokas_quest') && !s.flag('sokas_1'),
            talk: [const Talk('sokas_pick_1')]),
        ObjDef(id: 'sokas_2', point: 'grass2', kind: ObjKind.generic, when: (s) => s.flag('sokas_quest') && !s.flag('sokas_2'),
            talk: [const Talk('sokas_pick_2')]),
        ObjDef(id: 'sokas_3', point: 'grass3', kind: ObjKind.generic,
            when: (s) => s.flag('sokas_quest') && s.flag('spider_queen_done') && !s.flag('sokas_3'),
            talk: [const Talk('sokas_pick_3')]),
        const ObjDef(id: 'chest_sokas', point: 'chest_sokas', kind: ObjKind.chest, loot: {'spider_silk': 3, 'elixir': 1}, money: 800),
        const ObjDef(id: 'secret_sokas', point: 'secret_sokas', kind: ObjKind.chest, secret: true,
            loot: {'mana_brew': 2, 'manatite_shard': 1}),
      ],
      spawns: [
        const SpawnDef(id: 'sokas_m1', point: 'mob1', group: 'cave_spiders', sprite: 'mob:spider2', wander: 2, respawnDays: 3),
        const SpawnDef(id: 'sokas_m2', point: 'mob2', group: 'cave_spiders', sprite: 'mob:spider2', wander: 2, respawnDays: 3),
        const SpawnDef(id: 'sokas_m3', point: 'mob3', group: 'cave_spiders', sprite: 'mob:spider2', wander: 2, respawnDays: 3),
      ],
      triggers: [
        TriggerDef(area: 'boss_area', scene: 'spider_queen_fight', when: noFlag('spider_queen_done'), once: false),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'superd_forest', toPoint: 'from_cave'),
      ],
    ),

    // ------------------------------------------------------------------ глава 15: Демонический континент
    MapDef(
      id: 'necross',
      name: 'Некросс — замок Атофе',
      battleBg: 'waste',
      npcs: [
        NpcDef(id: 'gate_knight1', name: 'Чёрный рыцарь', sprite: 'demon_guard', point: 'gate_knight1',
            talk: [Talk('necross_knight_ok', hasFlag('necross_gate_done')), const Talk('necross_gate')]),
        NpcDef(id: 'gate_knight2', name: 'Чёрный рыцарь', sprite: 'demon_guard', point: 'gate_knight2',
            talk: [Talk('necross_knight_ok', hasFlag('necross_gate_done')), const Talk('necross_gate')]),
        NpcDef(id: 'moore15', name: 'Мур', sprite: 'demon_guard', point: 'moore', when: hasFlag('necross_gate_done'),
            mark: (s) =>
                !s.flag('moore15_done') || offerable('sq_moore', hasFlag('atofe_ally'))(s) || isQuestReady(s, 'sq_moore'),
            talk: [
              Talk('sq_moore_done', questReady('sq_moore')),
              Talk('moore15', noFlag('moore15_done')),
              Talk('sq_moore_offer', offerable('sq_moore', hasFlag('atofe_ally'))),
              const Talk('moore_hall'),
            ]),
      ],
      objects: [
        const ObjDef(id: 'secret_necross', point: 'secret_necross', kind: ObjKind.chest, secret: true,
            loot: {'elixir': 2, 'manatite_shard': 2}, money: 1200),
      ],
      spawns: [
        const SpawnDef(id: 'necross_k1', point: 'knight_yard1', group: 'black_knights', sprite: 'char:demon_guard', wander: 2,
            respawnDays: 3),
        const SpawnDef(id: 'necross_k2', point: 'knight_yard2', group: 'black_knights', sprite: 'char:demon_guard', wander: 2,
            respawnDays: 3),
        const SpawnDef(id: 'necross_w1', point: 'wild1', group: 'demon_raiders', sprite: 'char:bandit', wander: 3, respawnDays: 2),
        const SpawnDef(id: 'necross_w2', point: 'wild2', group: 'stone_lizards', sprite: 'mob:lizard2', wander: 3, respawnDays: 2),
      ],
      triggers: [
        TriggerDef(area: 'gate_zone', scene: 'necross_gate', when: noFlag('necross_gate_done'), once: false),
      ],
      warps: [
        WarpDef(at: 'hall_door', toMap: 'necross_hall', toPoint: 'entry', when: hasFlag('necross_gate_done'),
            blocked: 'Двери тронного зала заперты.'),
        const WarpDef(at: 'exit_south_zone', toMap: 'rikarisu', toPoint: 'circle15_front'),
      ],
    ),
    MapDef(
      id: 'necross_hall',
      name: 'Тронный зал Некросса',
      battleBg: 'manor',
      indoor: true,
      npcs: [
        NpcDef(id: 'atofe15', name: 'Атофе', sprite: 'demon_f', point: 'atofe', when: noFlag('atofe_joined'),
            mark: noFlag('atofe_ally'), talk: [Talk('atofe_after', hasFlag('atofe_ally')), const Talk('atofe15')]),
        NpcDef(id: 'moore_hall', name: 'Мур', sprite: 'demon_guard', point: 'moore_hall', talk: [const Talk('moore_hall')]),
        NpcDef(id: 'hall_knight_l', name: 'Чёрный рыцарь', sprite: 'demon_guard', point: 'knight_l',
            talk: [const Talk('necross_knight_ok')]),
        NpcDef(id: 'hall_knight_r', name: 'Чёрный рыцарь', sprite: 'demon_guard', point: 'knight_r',
            talk: [const Talk('necross_knight_ok')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'necross', toPoint: 'hall_front'),
        const WarpDef(at: 'exit_r', toMap: 'necross', toPoint: 'hall_front'),
      ],
    ),
    MapDef(
      id: 'stone_forest',
      name: 'Каменный лес',
      battleBg: 'waste',
      npcs: [
        NpcDef(id: 'stone_elder15', name: 'Старейшина каменной деревни', sprite: 'demon_elder', point: 'elder15',
            mark: (s) =>
                (s.chapter >= 15 && !s.flag('stone_raid_done')) ||
                offerable('sq_stone', hasFlag('ruijerd15_done'))(s) ||
                isQuestReady(s, 'sq_stone'),
            talk: [
              Talk('sq_stone_done', questReady('sq_stone')),
              Talk('sq_stone_offer', offerable('sq_stone', hasFlag('ruijerd15_done'))),
              Talk('stone_elder_after', hasFlag('stone_raid_done')),
              Talk('stone_elder15', chapterAtLeast(15)),
              const Talk('demon_talk'),
            ]),
        NpcDef(id: 'stone_kid', name: 'Демонёнок', sprite: 'demon_kid', point: 'village', wander: 2,
            talk: [const Talk('stone_kid')]),
        NpcDef(id: 'ruijerd15', name: 'Руйерд', sprite: 'ruijerd', point: 'ruijerd15',
            when: (s) => s.flag('stone_raid_done') && !s.flag('ruijerd15_done'), mark: always(),
            talk: [const Talk('ruijerd15')]),
      ],
      objects: [
        const ObjDef(id: 'secret_stone', point: 'secret_stone', kind: ObjKind.chest, secret: true,
            loot: {'mana_water': 3, 'crystal_shard': 3}, money: 900),
      ],
      spawns: [
        const SpawnDef(id: 'stone_b1', point: 'beast1', group: 'stone_lizards', sprite: 'mob:lizard2', wander: 3, respawnDays: 2),
        const SpawnDef(id: 'stone_b2', point: 'beast2', group: 'stone_lizards', sprite: 'mob:lizard2', wander: 3, respawnDays: 2),
        const SpawnDef(id: 'stone_b3', point: 'beast3', group: 'demon_raiders', sprite: 'char:bandit', wander: 3, respawnDays: 2),
        SpawnDef(id: 'legend_rex', point: 'legend', group: 'legend_rex', sprite: 'boss:stone_tyrant', wander: 1, respawnDays: -1,
            when: hasFlag('rumor_legend_rex')),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'rikarisu', toPoint: 'circle15_front'),
        for (var i = 0; i < 2; i++) WarpDef(at: 'hut${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),
    MapDef(
      id: 'darius_manor',
      name: 'Подвал особняка Дариуса',
      battleBg: 'manor',
      indoor: true,
      objects: [
        ObjDef(id: 'darius_ledger_chest', point: 'ledger', kind: ObjKind.generic, when: noFlag('ledger_done'),
            talk: [const Talk('ledger14')]),
        ObjDef(id: 'darius_desk', point: 'desk', kind: ObjKind.sign, talk: [const Talk('darius_desk')]),
      ],
      spawns: [
        const SpawnDef(id: 'manor_g1', point: 'guard1', group: 'manor_guards', sprite: 'char:guard', wander: 2, respawnDays: -1),
        const SpawnDef(id: 'manor_g2', point: 'guard2', group: 'manor_mages', sprite: 'char:mage_enemy', wander: 2, respawnDays: -1),
        const SpawnDef(id: 'manor_g3', point: 'guard3', group: 'manor_guards', sprite: 'char:guard', wander: 1, respawnDays: -1),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'ars', toPoint: 'darius_front'),
        const WarpDef(at: 'exit_r', toMap: 'ars', toPoint: 'darius_front'),
      ],
    ),
    MapDef(
      id: 'catacombs_f1',
      name: 'Катакомбы под Арсом',
      battleBg: 'ruins',
      indoor: true,
      objects: [
        ObjDef(id: 'crypt_lever_a', point: 'lever_a', kind: ObjKind.generic, talk: [const Talk('crypt_lever_a')]),
        ObjDef(id: 'crypt_lever_b', point: 'lever_b', kind: ObjKind.generic, talk: [const Talk('crypt_lever_b')]),
        ObjDef(id: 'crypt_gate', point: 'gate', kind: ObjKind.barrier,
            when: (s) => !(s.flag('crypt_lever_a') && s.flag('crypt_lever_b'))),
        ObjDef(id: 'crypt_gate2', point: 'gate2', kind: ObjKind.barrier,
            when: (s) => !(s.flag('crypt_lever_a') && s.flag('crypt_lever_b'))),
        ObjDef(id: 'crypt_note', point: 'crypt_note', kind: ObjKind.sign, talk: [const Talk('crypt_note')]),
        const ObjDef(id: 'secret_crypt', point: 'secret_crypt', kind: ObjKind.chest, secret: true,
            loot: {'elite_core': 1, 'panacea': 2}, money: 1200),
      ],
      spawns: [
        const SpawnDef(id: 'crypt1', point: 'mob1', group: 'crypt_bones', sprite: 'char:skeleton', wander: 2, respawnDays: 3),
        const SpawnDef(id: 'crypt2', point: 'mob2', group: 'crypt_spirits', sprite: 'mob:ghost', wander: 2, respawnDays: 3),
        const SpawnDef(id: 'crypt3', point: 'mob3', group: 'crypt_mix', sprite: 'char:skeleton', wander: 1, respawnDays: 3),
        const SpawnDef(id: 'crypt4', point: 'mob4', group: 'crypt_mix', sprite: 'mob:ghost', wander: 1, respawnDays: 3),
      ],
      warps: [
        const WarpDef(at: 'up_zone', toMap: 'ars', toPoint: 'from_catacombs'),
        const WarpDef(at: 'down', toMap: 'catacombs_f2', toPoint: 'entry'),
      ],
    ),
    MapDef(
      id: 'catacombs_f2',
      name: 'Катакомбы: зал лича',
      battleBg: 'ruins',
      indoor: true,
      objects: [
        ObjDef(id: 'chest_lich', point: 'chest_lich', kind: ObjKind.chest, loot: {'elixir': 3, 'elite_core': 2}, money: 2500,
            when: (s) => s.bestiary.containsKey('legend_lich')),
      ],
      spawns: [
        const SpawnDef(id: 'crypt5', point: 'mob1', group: 'crypt_mix', sprite: 'char:skeleton', wander: 1, respawnDays: 3),
        const SpawnDef(id: 'crypt6', point: 'mob2', group: 'crypt_spirits', sprite: 'mob:ghost', wander: 1, respawnDays: 3),
      ],
      triggers: [
        TriggerDef(area: 'lich_area', scene: 'legend_lich_fight', when: (s) => !s.bestiary.containsKey('legend_lich'), once: false),
      ],
      npcs: [
        NpcDef(id: 'lich_npc', name: 'Древний лич', sprite: 'mage_enemy', point: 'lich',
            when: (s) => !s.bestiary.containsKey('legend_lich'), talk: [const Talk('legend_lich_fight')]),
      ],
      warps: [
        const WarpDef(at: 'up_zone', toMap: 'catacombs_f1', toPoint: 'from_down'),
      ],
    ),
    // ------------------------------------------------------------------ Забытая башня магов
    for (final (i, f) in const [(1, 'f1'), (2, 'f2'), (3, 'f3')].indexed)
      MapDef(
        id: 'tower_${f.$2}',
        name: 'Забытая башня магов · этаж ${f.$1}',
        battleBg: 'cave',
        indoor: true,
        npcs: [
          if (f.$2 == 'f1')
            NpcDef(id: 'lost_student', name: 'Студент Тимо', sprite: 'kid_b', point: 'lost_student',
                when: (s) => s.quests['sq_student']?.status == 'active' && !s.flag('talked_lost_student'), mark: always(),
                talk: [const Talk('sq_student_found')]),
        ],
        objects: [
          for (final el in const ['fire', 'water', 'wind'])
            ObjDef(id: 'rune_${f.$2}_$el', point: 'rune_$el', kind: ObjKind.generic, talk: [Talk('rune_${f.$2}_$el')]),
          ObjDef(id: 'tower_riddle_${f.$2}', point: 'riddle', kind: ObjKind.sign, talk: [Talk('tower_riddle_${f.$2}')]),
          ObjDef(id: 'tower_seal_${f.$2}', point: 'seal', kind: ObjKind.barrier, when: noFlag('tower_${f.$2}_open')),
          if (f.$2 == 'f1') ...[
            const ObjDef(id: 'chest_t1', point: 'chest_t1', kind: ObjKind.chest, loot: {'tower_blade': 1}, money: 300),
            const ObjDef(id: 'secret_t1', point: 'secret_t1', kind: ObjKind.chest, secret: true,
                loot: {'superd_fang': 1, 'mana_brew': 2}),
          ],
          if (f.$2 == 'f2') const ObjDef(id: 'chest_doll', point: 'chest_doll', kind: ObjKind.chest, loot: {'ancient_doll': 1, 'elixir': 1}),
          if (f.$2 == 'f3') ...[
            const ObjDef(id: 'chest_t3', point: 'chest_t3', kind: ObjKind.chest, loot: {'archmage_eye': 1}),
            const ObjDef(id: 'secret_t3', point: 'secret_t3', kind: ObjKind.chest, secret: true,
                loot: {'cliff_amulet': 1, 'elite_core': 1}),
          ],
        ],
        spawns: [
          SpawnDef(id: 'tower_${f.$2}_m1', point: 'mob1', group: const ['tower_fire', 'tower_water', 'tower_wind'][i],
              sprite: const ['mob:flam', 'mob:ghost2', 'mob:eye'][i], wander: 2, respawnDays: 3),
          SpawnDef(id: 'tower_${f.$2}_m2', point: 'mob2', group: 'tower_mix', sprite: 'mob:skull_blue', wander: 2, respawnDays: 3),
        ],
        triggers: [
          if (f.$2 == 'f2')
            TriggerDef(area: 'guardian_area', scene: 'water_guardian_fight', when: noFlag('tower_f2_boss'), once: false),
        ],
        warps: [
          WarpDef(
              at: 'down',
              toMap: f.$2 == 'f1' ? 'sharia_woods' : 'tower_${const ['f1', 'f2', 'f3'][i - 1 < 0 ? 0 : i - 1]}',
              toPoint: f.$2 == 'f1' ? 'from_tower' : 'from_up'),
          WarpDef(
              at: 'up',
              toMap: f.$2 == 'f3' ? 'tower_top' : 'tower_${const ['f1', 'f2', 'f3'][i + 1 > 2 ? 2 : i + 1]}',
              toPoint: 'entry',
              when: (s) => f.$2 != 'f2' || s.flag('tower_f2_boss'),
              blocked: 'Водяной страж не пускает дальше.'),
        ],
      ),
    MapDef(
      id: 'tower_top',
      name: 'Вершина Забытой башни',
      battleBg: 'cave',
      objects: [
        for (final (i, loot) in const [
          {'archmage_staff': 1},
          {'archmage_robe': 1},
          {'elite_core': 2, 'elixir': 2},
        ].indexed)
          ObjDef(id: 'chest_top$i', point: 'chest_top$i', kind: ObjKind.chest, loot: loot, money: i == 2 ? 1200 : 0,
              when: hasFlag('archmage_done')),
      ],
      triggers: [
        TriggerDef(area: 'boss_area', scene: 'archmage_fight', when: noFlag('archmage_done'), once: false),
      ],
      npcs: [
        NpcDef(id: 'archmage', name: 'Кальдер', sprite: 'mage_enemy', point: 'archmage', when: noFlag('archmage_done'),
            talk: [const Talk('archmage_fight')]),
      ],
      warps: [
        const WarpDef(at: 'down', toMap: 'tower_f3', toPoint: 'from_up'),
      ],
    ),
    MapDef(
      id: 'orsted_office',
      name: 'Домик Орстеда',
      indoor: true,
      npcs: [
        NpcDef(id: 'orsted_mentor', name: 'Орстед', sprite: 'orsted', point: 'orsted',
            mark: (s) =>
                !s.flag('o_task1') ||
                (s.flag('o_task1_won') && !s.flag('o_task1_done')) ||
                (s.flag('o_task1_done') && !s.flag('o_task2')) ||
                (s.flag('o_task2_won') && !s.flag('o_task2_done')) ||
                (s.flag('o_task2_done') && !s.flag('o_task3')) ||
                (orstedTasksDone(s) && !s.flag('ch13_done')) ||
                (s.chapter == 15 && !s.flag('orsted15_done')) ||
                (s.flag('ch15_done') && !s.flag('orsted15_report') && s.chapter == 15) ||
                (s.chapter == 16 && !s.flag('orsted16_done')),
            talk: [
              Talk('ch13_end', (s) => orstedTasksDone(s) && !s.flag('ch13_done')),
              Talk('orsted15', (s) => s.chapter == 15 && !s.flag('orsted15_done')),
              Talk('orsted15_report', (s) => s.chapter == 15 && s.flag('ch15_done') && !s.flag('orsted15_report')),
              Talk('orsted16', (s) => s.chapter == 16 && !s.flag('orsted16_done')),
              const Talk('orsted_mentor'),
            ]),
      ],
      objects: [
        ObjDef(id: 'orsted_desk', point: 'desk', kind: ObjKind.generic, talk: [const Talk('orsted_desk')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'sharia_woods', toPoint: 'office_front'),
        const WarpDef(at: 'exit_r', toMap: 'sharia_woods', toPoint: 'office_front'),
      ],
    ),

    // ------------------------------------------------------------------ Бегарит
    MapDef(
      id: 'rapan',
      name: 'Лапан',
      battleBg: 'desert',
      npcs: [
        NpcDef(id: 'rapan_townsman', name: 'Горожанин', sprite: 'demon_m', point: 'townsman1', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), const Talk('rapan_townsman')]),
        NpcDef(id: 'rapan_townswoman', name: 'Горожанка', sprite: 'demon_f', point: 'townswoman1', wander: 3,
            talk: [Talk('night_c', nightVariant(2)), const Talk('rapan_townswoman')]),
        NpcDef(id: 'rapan_kid', name: 'Мальчишка', sprite: 'demon_kid', point: 'kid1', wander: 4, talk: [const Talk('rapan_kid')]),
        NpcDef(id: 'old_explorer', name: 'Старый искатель', sprite: 'sauros', point: 'explorer',
            mark: (s) => s.flag('paul_joined') && !s.flag('hydra_lore'), talk: [const Talk('old_explorer')]),
        NpcDef(id: 'rapan_market', name: 'Торговец', sprite: 'demon_merchant', point: 'market', talk: [const Talk('rapan_market')]),
        NpcDef(id: 'rapan_weapons', name: 'Оружейник', sprite: 'smith', point: 'weapon_shop', talk: [const Talk('rapan_weapons')]),
      ],
      objects: [
        ObjDef(id: 'rapan_circle', point: 'circle', kind: ObjKind.generic, talk: [const Talk('teleport_sharia')]),
        ObjDef(id: 'talhand_forge', point: 'talhand_forge', kind: ObjKind.generic,
            talk: [Talk('talhand_forge', hasFlag('paul_joined')), const Talk('locked')]),
      ],
      warps: [
        const WarpDef(at: 'exit_east_zone', toMap: 'begaritt_dunes', toPoint: 'entry'),
        const WarpDef(at: 'tavern_door', toMap: 'rapan_tavern', toPoint: 'entry'),
        for (var i = 0; i < 5; i++) WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'rapan_tavern',
      name: 'Таверна «Последний глоток»',
      indoor: true,
      npcs: [
        NpcDef(id: 'rapan_keeper', name: 'Трактирщик', sprite: 'innkeeper', point: 'keeper', talk: [const Talk('rapan_keeper')]),
        NpcDef(id: 'paul_rapan', name: 'Пол', sprite: 'father', point: 'paul', when: noFlag('paul_joined'), mark: noFlag('paul_joined'),
            talk: [const Talk('paul_reunion')]),
        NpcDef(id: 'talhand_rapan', name: 'Талханд', sprite: 'talhand', point: 'talhand', when: noFlag('paul_joined'),
            talk: [const Talk('paul_reunion')]),
      ],
      objects: [
        ObjDef(id: 'rapan_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'rapan_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'rapan', toPoint: 'tavern_front'),
        const WarpDef(at: 'exit_r', toMap: 'rapan', toPoint: 'tavern_front'),
      ],
    ),

    MapDef(
      id: 'begaritt_dunes',
      name: 'Дюны Бегарита',
      battleBg: 'desert',
      objects: [
        const ObjDef(id: 'chest_dune', point: 'chest_dune', kind: ObjKind.chest, loot: {'hi_potion': 2, 'antidote': 2}, money: 300),
      ],
      spawns: [
        SpawnDef(id: 'legend_worm', point: 'legend', group: 'legend_worm', sprite: 'boss:sand_worm_king', wander: 1, respawnDays: -1,
            when: hasFlag('rumor_legend_worm')),
        const SpawnDef(id: 'dune_scorp1', point: 'scorpions1', group: 'scorpions', sprite: 'mob:scorpion'),
        const SpawnDef(id: 'dune_scorp2', point: 'scorpions2', group: 'scorpions3', sprite: 'mob:scorpion'),
        const SpawnDef(id: 'dune_worm', point: 'worm1', group: 'sand_worm', sprite: 'mob:larva'),
        const SpawnDef(id: 'dune_mummy', point: 'mummy1', group: 'mummies', sprite: 'char:skeleton'),
        const SpawnDef(id: 'dune_raiders', point: 'raiders', group: 'raiders', sprite: 'char:smuggler'),
      ],
      warps: [
        const WarpDef(at: 'exit_west_zone', toMap: 'rapan', toPoint: 'entry'),
        WarpDef(at: 'lab_gate', toMap: 'lab_f1', toPoint: 'entry', when: hasFlag('paul_joined'), blockedScene: 'lab_gate_blocked'),
      ],
    ),

    MapDef(
      id: 'lab_f1',
      name: 'Лабиринт Телепортации · этаж 1',
      battleBg: 'cave',
      fog: true,
      objects: [
        for (var i = 0; i < 3; i++) ObjDef(id: 'f1_p_$i', point: 'f1_p_$i', kind: ObjKind.plate),
        for (var i = 0; i < 5; i++) ObjDef(id: 'f1_spike$i', point: 'f1_spike$i', kind: ObjKind.trap),
        for (final p in const ['seal_l', 'seal_r'])
          ObjDef(id: 'f1_$p', point: p, kind: ObjKind.barrier,
              when: (s) => !(s.flag('plate_f1_p_0') && s.flag('plate_f1_p_1') && s.flag('plate_f1_p_2'))),
        const ObjDef(id: 'chest_f1', point: 'chest_f1', kind: ObjKind.chest, loot: {'manatite_shard': 2, 'hi_potion': 1}),
        const ObjDef(id: 'chest_f1b', point: 'chest_f1b', kind: ObjKind.chest, loot: {'mana_brew': 2}, money: 250),
      ],
      spawns: [
        const SpawnDef(id: 'f1_mob1', point: 'mob1', group: 'lab_armors', sprite: 'char:demon_guard', wander: 2),
        const SpawnDef(id: 'f1_mob2', point: 'mob2', group: 'lab_wraiths', sprite: 'mob:ghost', wander: 2),
      ],
      npcs: [
        NpcDef(id: 'roxy_lab', name: 'Рокси', sprite: 'tutor', point: 'roxy', when: noFlag('roxy_found'), facing: 'down',
            talk: [const Talk('roxy_rescue')]),
      ],
      triggers: [
        TriggerDef(area: 'roxy_area', scene: 'roxy_rescue', when: noFlag('roxy_found')),
      ],
      warps: [
        const WarpDef(at: 'exit_up', toMap: 'begaritt_dunes', toPoint: 'lab_gate_out'),
        const WarpDef(at: 'pad_a1', toMap: 'lab_f1', toPoint: 'pad_b1_out'),
        const WarpDef(at: 'pad_b1', toMap: 'lab_f1', toPoint: 'pad_a1_out'),
        const WarpDef(at: 'pad_a2', toMap: 'lab_f1', toPoint: 'pad_c1_out'),
        const WarpDef(at: 'pad_c1', toMap: 'lab_f1', toPoint: 'pad_a2_out'),
        const WarpDef(at: 'pad_b2', toMap: 'lab_f1', toPoint: 'pad_d1_out'),
        const WarpDef(at: 'pad_d1', toMap: 'lab_f1', toPoint: 'pad_b2_out'),
        const WarpDef(at: 'down', toMap: 'lab_f2', toPoint: 'from_f1'),
      ],
    ),

    MapDef(
      id: 'lab_f2',
      name: 'Лабиринт Телепортации · этаж 2',
      battleBg: 'cave',
      fog: true,
      objects: [
        for (var i = 0; i < 5; i++) ObjDef(id: 'f2_spike$i', point: 'f2_spike$i', kind: ObjKind.trap),
        for (final c in const ['red', 'blue', 'white', 'green'])
          ObjDef(id: 'orb_$c', point: 'orb_$c', kind: ObjKind.generic, talk: [Talk('orb_$c')]),
        ObjDef(id: 'lab_riddle', point: 'riddle', kind: ObjKind.sign, talk: [const Talk('lab_riddle')]),
        for (final p in const ['seal_a', 'seal_b'])
          ObjDef(id: 'f2_$p', point: p, kind: ObjKind.barrier, when: noFlag('lab_orbs_done')),
        const ObjDef(id: 'chest_f2', point: 'chest_f2', kind: ObjKind.chest, loot: {'manatite_shard': 1, 'mana_brew': 2}),
        const ObjDef(id: 'chest_f2b', point: 'chest_f2b', kind: ObjKind.chest, loot: {'manatite_shard': 1}, money: 400),
      ],
      spawns: [
        const SpawnDef(id: 'f2_mob1', point: 'mob1', group: 'manatite_slimes', sprite: 'mob:slime_red', wander: 2),
        const SpawnDef(id: 'f2_mob2', point: 'mob2', group: 'lab_mix', sprite: 'char:demon_guard', wander: 2),
      ],
      triggers: [
        TriggerDef(area: 'guardian_area', scene: 'lab_guardian_fight', when: noFlag('guardian_done'), once: false),
      ],
      warps: [
        const WarpDef(at: 'up', toMap: 'lab_f1', toPoint: 'from_f2'),
        const WarpDef(at: 'pad_e1', toMap: 'lab_f2', toPoint: 'pad_s1_out'),
        const WarpDef(at: 'pad_s1', toMap: 'lab_f2', toPoint: 'pad_e1_out'),
        WarpDef(at: 'down', toMap: '@deep', toPoint: '', when: hasFlag('guardian_done'), blockedScene: 'lab_stairs_blocked'),
      ],
    ),

    for (final (id, n) in const [('lab_deep_a', 'А'), ('lab_deep_b', 'Б'), ('lab_deep_c', 'В')])
      MapDef(
        id: id,
        name: 'Глубины лабиринта · зал $n',
        battleBg: 'cave',
        fog: true,
        objects: [
          for (var i = 0; i < 3; i++) ObjDef(id: '${id}_spike$i', point: 'spike$i', kind: ObjKind.trap),
          for (var i = 1; i <= 3; i++)
            ObjDef(id: '${id}_chest$i', point: 'chest_$i', kind: ObjKind.chest,
                loot: i == 2 ? const {'manatite_shard': 1, 'elixir': 1} : const {'manatite_shard': 1}, money: 150 * i),
        ],
        spawns: [
          for (var i = 0; i < 4; i++)
            SpawnDef(id: '${id}_mob$i', point: 'mob$i', group: const ['lab_mix', 'lab_mimic', 'manatite_slimes', 'lab_wraiths'][i],
                sprite: const ['char:demon_guard', 'mob:eye', 'mob:slime_red', 'mob:ghost'][i], wander: 2, respawnDays: 1),
        ],
        warps: [
          for (final p in const ['pad_a', 'pad_b', 'pad_c', 'pad_d']) WarpDef(at: p, toMap: '@pad', toPoint: ''),
          const WarpDef(at: 'down', toMap: '@deep', toPoint: ''),
          const WarpDef(at: 'up', toMap: 'lab_f2', toPoint: 'down_out'),
        ],
      ),

    MapDef(
      id: 'lab_hydra',
      name: 'Дно лабиринта',
      battleBg: 'ice',
      fog: true,
      npcs: [
        NpcDef(id: 'zenith_lab', name: 'Зенит', sprite: 'mother', point: 'zenith', when: hasFlag('hydra_done'),
            talk: [const Talk('zenith_lab_talk')]),
      ],
      triggers: [
        TriggerDef(area: 'hydra_area', scene: 'hydra_fight', when: noFlag('hydra_done'), once: false),
      ],
      warps: [
        const WarpDef(at: 'exit_back', toMap: 'begaritt_dunes', toPoint: 'lab_gate_out'),
      ],
    ),

    // ------------------------------------------------------------------ Раноа
    MapDef(
      id: 'sharia',
      name: 'Шария',
      battleBg: 'yard',
      npcs: [
        NpcDef(id: 'ghost_student', name: 'Бледный студент', sprite: 'clerk', point: 'ghost_student',
            when: (s) => s.chapter >= 10 && s.flag('fitz_met') && !s.flag('talked_ghost'),
            mark: offerable('early_ghost', hasFlag('fitz_met')),
            talk: [Talk('ghost_start', offerable('early_ghost', hasFlag('fitz_met'))), const Talk('ghost_wait')]),
        NpcDef(id: 'sharia_townsman', name: 'Горожанин', sprite: 'townsman', point: 'townsman1', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), const Talk('sharia_townsman')]),
        NpcDef(id: 'sharia_townswoman', name: 'Горожанка', sprite: 'townswoman', point: 'townswoman1', wander: 3,
            talk: [Talk('night_a', nightVariant(0)), Talk('night_b', nightVariant(1)), Talk('night_c', nightVariant(2)), const Talk('sharia_townswoman')]),
        NpcDef(id: 'chronicler', name: 'Летописец Ольгерд', sprite: 'priest', point: 'chronicler', when: chapterAtLeast(10),
            mark: (s) => legends.any((l) => s.chapter >= l.minChapter && !heardOf(s, l.id)),
            talk: [const Talk('chronicler')]),
        NpcDef(id: 'sharia_old_mage', name: 'Старый маг', sprite: 'demon_elder', point: 'old_mage',
            talk: [Talk('hint_sharia', noFlag('hint_sharia')), const Talk('sharia_old_mage')]),
        NpcDef(id: 'sharia_market', name: 'Торговка', sprite: 'villager_f', point: 'market',
            mark: (s) =>
                (questActive('fam_lilia_cloth')(s) && !s.flag('talked_lilia_cloth')) ||
                (s.flagValue('pq_roxy') == 2 && !s.flag('roxy_letter_sent')),
            talk: [
              Talk('lilia_cloth_pick', (s) => questActive('fam_lilia_cloth')(s) && !s.flag('talked_lilia_cloth')),
              Talk('roxy_letter', (s) => s.flagValue('pq_roxy') == 2 && !s.flag('roxy_letter_sent')),
              const Talk('sharia_market'),
            ]),
        NpcDef(id: 'sharia_magic', name: 'Торговец', sprite: 'merchant', point: 'magic_shop', talk: [const Talk('sharia_magic_shop')]),
        NpcDef(id: 'sharia_alchemist', name: 'Алхимичка', sprite: 'old_woman', point: 'alchemist',
            mark: noFlag('alchemy_learned'), talk: [const Talk('rosen_alchemist')]),
        NpcDef(id: 'sharia_smith', name: 'Кузнец', sprite: 'smith', point: 'smith', facing: 'left', talk: [const Talk('sharia_smith')]),
        // кампус
        NpcDef(id: 'uni_student1', name: 'Студентка', sprite: 'villager_f', point: 'student1', wander: 2, talk: [const Talk('classmate_a')]),
        NpcDef(id: 'uni_student2', name: 'Студент', sprite: 'adv_m', point: 'student2', wander: 2, talk: [const Talk('classmate_b')]),
        NpcDef(id: 'linia', name: 'Линия', sprite: 'linia', point: 'linia_spot', when: chapterAtLeast(10),
            mark: (s) =>
                (s.flag('enrolled') && !s.flag('linia_beaten')) ||
                (ranoaYearOpen(s) && !s.flag('linia_debt_done')) ||
                offerable('sq_merc', hasFlag('ch14_done'))(s) ||
                isQuestReady(s, 'sq_merc'),
            talk: [
              Talk('sq_merc_done', questReady('sq_merc')),
              Talk('sq_merc_offer', offerable('sq_merc', hasFlag('ch14_done'))),
              Talk('linia_bully', (s) => s.flag('enrolled') && !s.flag('linia_beaten')),
              Talk('linia_debt', (s) => ranoaYearOpen(s) && !s.flag('linia_debt_done')),
              const Talk('linia_talk'),
            ]),
        NpcDef(id: 'pursena', name: 'Пурсена', sprite: 'pursena', point: 'pursena_spot', when: chapterAtLeast(10),
            talk: [
              Talk('sq_merc_done', questReady('sq_merc')),
              Talk('sq_merc_offer', offerable('sq_merc', hasFlag('ch14_done'))),
              Talk('linia_bully', (s) => s.flag('enrolled') && !s.flag('linia_beaten')),
              Talk('linia_debt', (s) => ranoaYearOpen(s) && !s.flag('linia_debt_done')),
              const Talk('pursena_talk'),
            ]),
        NpcDef(id: 'ariel', name: 'Ариэль', sprite: 'ariel', point: 'ariel_spot', when: hasFlag('enrolled'),
            mark: (s) =>
                !s.flag('ariel_met') ||
                (ranoaYearOpen(s) && !s.flag('assassins_done')) ||
                (s.flag('o_task3') && !s.flag('o_task3_done')) ||
                (s.chapter == 14 && !s.flag('ariel14_plan')),
            talk: [
              Talk('ariel14_plan', (s) => s.chapter == 14 && !s.flag('ariel14_plan')),
              Talk('ariel13', (s) => s.flag('o_task3') && !s.flag('o_task3_done')),
              Talk('ariel_meet', noFlag('ariel_met')),
              Talk('ariel_request', (s) => ranoaYearOpen(s) && !s.flag('assassins_done')),
              const Talk('ariel_talk'),
            ]),
        NpcDef(id: 'luke', name: 'Люк', sprite: 'luke', point: 'luke_spot', when: hasFlag('enrolled'),
            talk: [Talk('ariel_meet', noFlag('ariel_met')), const Talk('luke_talk')]),
        NpcDef(id: 'cliff', name: 'Клифф', sprite: 'cliff', point: 'cliff_spot', when: hasFlag('enrolled'),
            mark: (s) => !s.flag('cliff_beaten') || (ranoaYearOpen(s) && !s.flag('cliff_barrier')),
            talk: [
              Talk('cliff_meet', noFlag('cliff_beaten')),
              Talk('cliff_barrier', (s) => ranoaYearOpen(s) && !s.flag('cliff_barrier')),
              const Talk('cliff_talk'),
            ]),
        NpcDef(id: 'duel_master', name: 'Распорядитель', sprite: 'gladiator', point: 'duel_master', when: chapterAtLeast(10),
            talk: [const Talk('duel_club')]),
        NpcDef(id: 'sharia_realtor', name: 'Риелтор', sprite: 'merchant', point: 'realtor', when: chapterAtLeast(12),
            mark: noFlag('ghost_house_bought'), talk: [const Talk('sharia_realtor')]),
        NpcDef(id: 'apostle_trader', name: 'Торговец амулетами', sprite: 'mage_enemy', point: 'apostle_spot',
            when: (s) => s.flag('o_task1') && !s.flag('o_task1_won'), mark: always(), talk: [const Talk('apostle_trader')]),
      ],
      objects: [
        const ObjDef(id: 'yolka_sharia', point: 'yolka', kind: ObjKind.generic, when: yolkaHome, talk: [Talk('yolka_look_town')]),
        const ObjDef(id: 'secret_sharia', point: 'secret_statue', kind: ObjKind.chest, secret: true, loot: {'elite_core': 1, 'crystal_shard': 2}, money: 600),
        ObjDef(id: 'club_board', point: 'club_board', kind: ObjKind.sign, when: chapterAtLeast(10), talk: [const Talk('club_board')]),
        const ObjDef(id: 'sharia_guild_board', point: 'guild_board', kind: ObjKind.board),
        ObjDef(id: 'sharia_forge', point: 'forge', kind: ObjKind.generic, talk: [const Talk('sharia_smith')]),
        const ObjDef(id: 'sharia_well', point: 'well', kind: ObjKind.well),
      ],
      warps: [
        const WarpDef(at: 'exit_south_zone', toMap: 'rosenberg', toPoint: 'from_west'),
        WarpDef(at: 'exit_east_zone', toMap: 'sharia_woods', toPoint: 'entry', when: chapterAtLeast(10),
            blocked: 'Восточные ворота закрыты. Стражник: «В лес? Студентам там делать нечего».'),
        WarpDef(at: 'hall_door', toMap: 'uni_hall', toPoint: 'entry', when: chapterAtLeast(10), blocked: 'Корпус закрыт.'),
        WarpDef(at: 'dorm_door', toMap: 'dorm', toPoint: 'entry', when: hasFlag('enrolled'),
            blocked: 'Общежитие — только для студентов. Сначала к Джинасу в главный корпус.'),
        WarpDef(at: 'library_door', toMap: 'uni_library', toPoint: 'entry', when: chapterAtLeast(10), blocked: 'Библиотека закрыта.'),
        WarpDef(at: 'guild_door', toMap: '', toPoint: '', when: _never, blocked: 'Гильдия на ремонте — доска заданий у входа.'),
        for (var i = 0; i < 6; i++)
          if (i == 2)
            WarpDef(at: 'house2_door', toMap: 'family_home', toPoint: 'entry', when: hasFlag('ghost_house_bought'),
                blockedScene: 'ghost_house_sign')
          else
            WarpDef(at: 'house${i}_door', toMap: '', toPoint: '', when: _never, blockedScene: 'locked'),
      ],
    ),

    MapDef(
      id: 'uni_hall',
      name: 'Главный корпус университета',
      indoor: true,
      battleBg: 'academy',
      npcs: [
        NpcDef(id: 'uni_teacher', name: 'Учитель', sprite: 'clerk', point: 'teacher',
            mark: (s) => s.flag('enrolled') && s.flagValue('lesson_day') != s.day + 1,
            talk: [
              Talk('sq_student_done', questReady('sq_student')),
              Talk('uni_lesson', (s) => s.flag('enrolled') && s.flagValue('lesson_day') != s.day + 1),
              Talk('sq_student_offer', offerable('sq_student', hasFlag('ch14_done'))),
              Talk('lesson_done_today', hasFlag('enrolled')),
              const Talk('classmate_a'),
            ]),
        NpcDef(id: 'uni_classmate1', name: 'Студентка', sprite: 'villager_f', point: 'classmate1', talk: [const Talk('classmate_a')]),
        NpcDef(id: 'uni_classmate2', name: 'Студент', sprite: 'kid_b', point: 'classmate2', talk: [const Talk('classmate_b')]),
        NpcDef(id: 'jinas', name: 'Джинас', sprite: 'priest', point: 'jinas', mark: noFlag('enrolled'),
            talk: [Talk('jinas_enroll', noFlag('enrolled')), const Talk('jinas_office')]),
        NpcDef(id: 'uni_corridor', name: 'Студент', sprite: 'townsman', point: 'corridor_student', wander: 2, talk: [const Talk('dorm_student')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'sharia', toPoint: 'hall_front'),
        const WarpDef(at: 'exit_r', toMap: 'sharia', toPoint: 'hall_front'),
      ],
    ),

    MapDef(
      id: 'dorm',
      name: 'Общежитие университета',
      indoor: true,
      npcs: [
        NpcDef(id: 'zanoba', name: 'Заноба', sprite: 'zanoba', point: 'zanoba', when: noFlag('zanoba_joined'),
            mark: (s) => !s.flag('zanoba_met') || s.has('figure') || s.has('figure_fine'),
            talk: [Talk('zanoba_meet', noFlag('zanoba_met')), const Talk('zanoba_talk')]),
        NpcDef(id: 'julie', name: 'Джули', sprite: 'julie', point: 'julie',
            mark: (s) => ranoaYearOpen(s) && !s.flag('contest_done') && s.has('figure_fine'),
            talk: [Talk('figure_contest', (s) => ranoaYearOpen(s) && !s.flag('contest_done')), const Talk('julie_talk')]),
        NpcDef(id: 'dorm_student', name: 'Студент', sprite: 'adv_m', point: 'common_student', wander: 2, talk: [const Talk('dorm_student')]),
      ],
      objects: [
        const ObjDef(id: 'yolka_dorm', point: 'yolka', kind: ObjKind.generic, when: yolkaDorm, talk: [Talk('yolka_look')]),
        ObjDef(id: 'dorm_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_home')]),
        ObjDef(id: 'dorm_stove', point: 'stove', kind: ObjKind.generic, talk: [
          Talk('ghost_ambush', (s) => questActive('early_ghost')(s) && isNight(s)),
          const Talk('stove'),
        ]),
        ObjDef(id: 'workbench', point: 'workbench', kind: ObjKind.generic, talk: [const Talk('workbench')]),
        const ObjDef(id: 'chest_dorm', point: 'chest_dorm', kind: ObjKind.chest, loot: {'hi_potion': 2, 'mana_brew': 1}, money: 200),
        const ObjDef(id: 'dorm_chest2', point: 'dorm_chest', kind: ObjKind.chest, loot: {'crystal_shard': 2, 'ghost_dust': 1}),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'sharia', toPoint: 'dorm_front'),
        const WarpDef(at: 'exit_r', toMap: 'sharia', toPoint: 'dorm_front'),
      ],
    ),

    MapDef(
      id: 'uni_library',
      name: 'Библиотека университета',
      indoor: true,
      battleBg: 'academy',
      npcs: [
        NpcDef(id: 'librarian', name: 'Библиотекарь', sprite: 'tutor', point: 'librarian',
            mark: (s) => questActive('fam_norn_book')(s) && !s.flag('talked_norn_book'),
            talk: [
              Talk('norn_book_find', (s) => questActive('fam_norn_book')(s) && !s.flag('talked_norn_book')),
              const Talk('librarian'),
            ]),
        NpcDef(id: 'nanahoshi_lib', name: 'Нанахоси', sprite: 'nanahoshi', point: 'nanahoshi', when: chapterAtLeast(10),
            mark: (s) => !s.flag('nanahoshi_met') ||
                (!s.flag('nanahoshi_exp') && s.has('frost_crystal') && s.has('crystal_shard', 3) && s.has('ghost_dust', 2)),
            talk: [
              Talk('nanahoshi13', (s) => s.chapter == 13 && s.flag('armor_idea') && !s.flag('orsted13_done') && !s.flag('nana13')),
              Talk('nanahoshi_meet', noFlag('nanahoshi_met')),
              Talk('nanahoshi_exp2', (s) => ranoaYearOpen(s) && s.flag('nanahoshi_exp') && !s.flag('nanahoshi_exp2')),
              const Talk('nanahoshi_lab'),
            ]),
        NpcDef(id: 'lib_reader', name: 'Студент', sprite: 'kid_quiet', point: 'reader', talk: [const Talk('classmate_a')]),
      ],
      objects: [
        ObjDef(id: 'lab_desk', point: 'lab_desk', kind: ObjKind.generic, talk: [const Talk('lab_desk')]),
        ObjDef(id: 'summon_circle', point: 'summon_circle', kind: ObjKind.generic,
            talk: [Talk('teleport_begaritt', chapterAtLeast(11)), const Talk('summon_circle')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'sharia', toPoint: 'library_front'),
        const WarpDef(at: 'exit_r', toMap: 'sharia', toPoint: 'library_front'),
      ],
    ),

    MapDef(
      id: 'rosen_inn',
      name: 'Таверна «Тёплая печь»',
      indoor: true,
      npcs: [
        NpcDef(id: 'rosen_innkeeper', name: 'Хозяйка', sprite: 'maid', point: 'keeper', talk: [const Talk('rosen_innkeeper')]),
        NpcDef(id: 'sara_inn', name: 'Сара', sprite: 'sara', point: 'sara', when: hasFlag('arrow_met'), talk: [const Talk('sara_talk')]),
      ],
      objects: [
        ObjDef(id: 'rosen_beds', point: 'beds', kind: ObjKind.bed, talk: [const Talk('bed_inn')]),
        ObjDef(id: 'rosen_stove', point: 'stove', kind: ObjKind.generic, talk: [const Talk('stove')]),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'rosenberg', toPoint: 'inn_front'),
        const WarpDef(at: 'exit_r', toMap: 'rosenberg', toPoint: 'inn_front'),
      ],
    ),

    MapDef(
      id: 'rosen_guild',
      name: 'Гильдия Розенберга',
      indoor: true,
      npcs: [
        NpcDef(id: 'rosen_clerk', name: 'Регистратор', sprite: 'clerk', point: 'clerk', mark: noFlag('rosen_guild'),
            talk: [Talk('rosen_clerk', noFlag('rosen_guild')), const Talk('rosen_clerk_idle')]),
        NpcDef(id: 'suzanne', name: 'Сюзанна', sprite: 'suzanne', point: 'suzanne',
            mark: (s) => s.flag('rosen_guild') && !s.flag('arrow_met'),
            talk: [Talk('counter_arrow_meet', (s) => s.flag('rosen_guild') && !s.flag('arrow_met')), const Talk('suzanne_talk')]),
        NpcDef(id: 'timothy', name: 'Тимоти', sprite: 'timothy', point: 'timothy', talk: [const Talk('timothy_talk')]),
      ],
      objects: [
        const ObjDef(id: 'rosen_board', point: 'board', kind: ObjKind.board),
      ],
      warps: [
        const WarpDef(at: 'exit_l', toMap: 'rosenberg', toPoint: 'guild_front'),
        const WarpDef(at: 'exit_r', toMap: 'rosenberg', toPoint: 'guild_front'),
      ],
    ),

    MapDef(
      id: 'ice_cave',
      name: 'Ледяная пещера',
      battleBg: 'ice',
      objects: [
        ObjDef(id: 'chest_ice', point: 'chest_ice', kind: ObjKind.chest, loot: {'crystal_shard': 3, 'mana_tea': 2}, money: 1200,
            when: hasFlag('ice_spirit_done')),
        ObjDef(id: 'chest_ice2', point: 'chest_ice2', kind: ObjKind.chest, loot: {'ore_silver': 2, 'hot_soup': 2}, money: 400),
      ],
      warps: [
        const WarpDef(at: 'exit_zone', toMap: 'north_road', toPoint: 'from_cave'),
      ],
      spawns: [
        const SpawnDef(id: 'ic_wisps1', point: 'wisps1', group: 'wisps', sprite: 'mob:ice_wisp', respawnDays: 3, wander: 2, aggro: 4),
        const SpawnDef(id: 'ic_wisps2', point: 'wisps2', group: 'wisps', sprite: 'mob:ice_wisp', respawnDays: 3, wander: 2, aggro: 4),
      ],
      triggers: [
        TriggerDef(area: 'boss_area', scene: 'ice_boss', when: noFlag('ice_spirit_done')),
      ],
    ),
  ])
    m.id: withHomes(m),
  for (final h in homes) h.id: homeMap(h),
};

bool _never(dynamic _) => false;
