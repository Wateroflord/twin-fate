/// Постановка ключевых сцен: где происходит узел и кто на сцене, кроме говорящих.
/// Текст живёт в scenes_*.dart, здесь — только «декорации». Ключ — 'сцена/узел' или 'сцена/*'.
library;

/// Фон узла (виды — в lib/app/scenery.dart).
const Map<String, String> stageBackdrops = {
  // Роа: ложное похищение
  'philip_plot/warn': 'night',
  'philip_plot/go': 'house',
  'philip_plot/fight': 'house',
  'philip_plot/won': 'house',
  'philip_plot/lost': 'house',
  'philip_plot/home': 'manor',
  // Эрис
  'eris_talk/spar_won': 'yard',
  'eris_talk/walk': 'yard',
  'eris_talk/w1': 'yard',
  'eris_birthday/night': 'night',
  'eris_birthday/light': 'night',
  // Великий лес
  'forest_cage/*': 'deepforest',
  'jail_wake/*': 'cave',
  // дворец
  'banquet14/end': 'night',
  'banquet14/fin': 'night',
  'luke14/double': 'night',
  // эпилог
  'epilogue/friends': 'city',
  'epilogue/merc': 'city',
  'epilogue/eris': 'yard',
  'epilogue/demons': 'house',
  'epilogue/orsted': 'forest',
  'epilogue/roof': 'village',
  'epilogue/end': 'house',
};

/// Кто ещё на сцене. '-x' — ушёл.
const Map<String, List<String>> stageCasts = {
  'philip_plot/warn': ['-noble_m', 'rudeus'],
  'philip_plot/go': ['noble_girl', 'rudeus'],
  'philip_plot/won': ['-kidnapper', 'ghislaine', 'rudeus'],
  'philip_plot/home': ['sauros', 'noble_m', 'noble_girl', 'ghislaine'],
  'eris_birthday/light': ['noble_girl', 'rudeus'],
  'kraken_attack/k0': ['captain', 'boss:boss_squid', 'ruijerd'],
  'kraken_attack/won': ['-boss:boss_squid', 'noble_girl', 'ruijerd'],
  'kraken_attack/lost': ['-boss:boss_squid', 'noble_girl'],
  'forest_cage/c0': ['beast_girl', 'ruijerd', 'noble_girl'],
  'forest_cage/open': ['-ruijerd', '-noble_girl', 'beast_girl', 'beast_warrior', 'rudeus'],
  'forest_cage/surrender': ['-beast_girl', 'beast_warrior', 'rudeus'],
  'forest_cage/jail': ['-beast_girl', 'beast_warrior', 'rudeus'],
  'den_boss/won': ['slaver_boss', 'mob:holy_beast'],
  'den_boss/end': ['-slaver_boss', 'mob:holy_beast', 'ruijerd'],
  'beast_returned/*': ['mob:holy_beast'],
  'orsted_meet/o0': ['noble_girl', 'ruijerd', 'orsted', 'nanahoshi'],
  'orsted_meet/after': ['-ruijerd', '-noble_girl', 'orsted', 'nanahoshi', 'rudeus'],
  'orsted_meet/leave': ['-nanahoshi', 'orsted', 'noble_girl', 'ruijerd', 'rudeus'],
  'orsted13_fight/o0': ['orsted', 'rudeus'],
  'orsted13_fight/eris': ['orsted', 'rudeus', 'noble_girl'],
  'orsted13_fight/kneel': ['orsted', 'rudeus', 'noble_girl'],
  'ariel13/a0': ['ariel', 'luke', 'fitz'],
  'banquet14/b0': ['noble_m', 'ariel', 'luke'],
  'banquet14/end': ['rudeus', '-noble_m', '-ariel', '-luke', '-noble_girl'],
  'ruijerd15/r0': ['ruijerd', 'rudeus'],
  'ch16_start/s0': ['orsted', 'aisha', 'maid', 'norn'],
  'bh_battle/ogre': ['boss:boss_cyclops', 'rudeus', 'noble_girl', 'ruijerd'],
  'bh_battle/ogre_leave': ['-boss:boss_cyclops', 'rudeus', 'noble_girl', 'ruijerd'],
  'bh_battle/end': ['ruijerd', 'orsted'],
  'epilogue/e0': ['rudeus', 'aisha', 'norn', 'maid', 'tutor'],
  'epilogue/friends': ['zanoba', 'cliff', 'tutor'],
  'epilogue/merc': ['linia', 'pursena'],
  'epilogue/eris': ['noble_girl'],
  'epilogue/roof': ['rudeus'],
  'epilogue/end': ['rudeus', 'aisha', 'norn', 'tutor'],
};

String? backdropFor(String scene, String node) => stageBackdrops['$scene/$node'] ?? stageBackdrops['$scene/*'];
List<String> castFor(String scene, String node) => stageCasts['$scene/$node'] ?? stageCasts['$scene/*'] ?? const [];
