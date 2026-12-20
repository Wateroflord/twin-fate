/// Галерея: ключевые моменты истории, собранные из спрайтов игры. Открываются по сюжету.
library;

import '../core/game_state.dart';

/// Кто стоит в кадре: спрайт, место по горизонтали (0..1), куда смотрит.
typedef GalleryActor = (String sprite, double x, String facing);

class GalleryShot {
  const GalleryShot(this.id, this.title, this.caption, this.bg, this.actors, this.unlocked, {this.night = false});
  final String id;
  final String title;
  final String caption;

  /// Фон: forest, yard, manor, waste, snow, academy, cave, desert, road, city, sea.
  final String bg;
  final List<GalleryActor> actors;
  final bool Function(GameState s) unlocked;
  final bool night;
}

final galleryShots = <GalleryShot>[
  GalleryShot('g_twins', 'Близнецы', 'Двое мальчишек в доме Грейратов. Один учит магию, другой — меч. Вместе — всё.', 'yard',
      [('father', 0.2, 'right'), ('hero', 0.42, 'down'), ('rudeus', 0.58, 'down'), ('mother', 0.8, 'left')], (s) => s.chapter >= 1),
  GalleryShot('g_roxy', 'Урок Рокси', 'Грозовое облако над Буэной. Святой ранг воды в пять лет.', 'yard',
      [('tutor', 0.28, 'right'), ('rudeus', 0.55, 'left'), ('hero', 0.7, 'left')], (s) => s.flag('water_saint')),
  GalleryShot('g_boreas', 'Поместье Бореас', 'Гислен гоняет троих деревянными мечами. Эрис — злее всех.', 'manor',
      [('ghislaine', 0.2, 'right'), ('noble_girl', 0.45, 'left'), ('hero', 0.62, 'left'), ('rudeus', 0.8, 'left')],
      (s) => s.chapter >= 5),
  GalleryShot('g_calamity', 'После света', 'Демонический континент. Руйерд ведёт троих детей домой — через полмира.', 'waste',
      [('ruijerd', 0.25, 'right'), ('noble_girl', 0.45, 'down'), ('hero', 0.6, 'down'), ('rudeus', 0.75, 'left')],
      (s) => s.chapter >= 6),
  GalleryShot('g_beast', 'Святой Зверь', 'Великий лес. Спасённый Святой Зверь сбрасывает шерсть вам на руки.', 'forest',
      [('mob:holy_beast', 0.3, 'right'), ('hero', 0.6, 'left'), ('rudeus', 0.75, 'left')], (s) => s.flag('beast_saved')),
  GalleryShot('g_north', 'Север', 'Розенберг. Снег, Сара и «Ответная стрела».', 'snow',
      [('sara', 0.3, 'right'), ('hero', 0.55, 'left'), ('rudeus', 0.72, 'left')], (s) => s.chapter >= 10),
  GalleryShot('g_sylphie', 'Фитц — это Сильфи', 'Общежитие Раноа. Дерево на холме, магия без слов — она помнила всё.', 'academy',
      [('fitz', 0.35, 'right'), ('hero', 0.6, 'left'), ('rudeus', 0.75, 'left')], (s) => s.flag('fitz_revealed')),
  GalleryShot('g_family', 'Дом в Шарии', 'Вся семья под одной крышей. Зенит улыбается — по-своему.', 'yard',
      [('maid', 0.12, 'right'), ('mother', 0.28, 'right'), ('norn', 0.42, 'down'), ('aisha', 0.56, 'down'), ('hero', 0.72, 'left'),
        ('rudeus', 0.86, 'left')], (s) => s.flag('ch12_done')),
  GalleryShot('g_orsted', 'Бог Драконов', 'Поляна за Шарией. Выстоять против Орстеда — и выбрать говорить, а не драться.', 'forest',
      [('orsted', 0.25, 'right'), ('hero', 0.6, 'left'), ('rudeus', 0.76, 'left')], (s) => s.flag('orsted13_done'), night: true),
  GalleryShot('g_eris', 'Королева Меча', 'Эрис вернулась. И больше никуда не уйдёт. Даже не спорьте.', 'forest',
      [('noble_girl', 0.4, 'right'), ('hero', 0.62, 'left'), ('rudeus', 0.78, 'left')], (s) => s.flag('orsted13_done')),
  GalleryShot('g_tower', 'Вершина башни', 'Кальдер искал магию сильнее стихий. Оказалось — это когда рядом кто-то.', 'cave',
      [('mage_enemy', 0.25, 'right'), ('hero', 0.6, 'left'), ('rudeus', 0.76, 'left')], (s) => s.flag('archmage_done')),
  GalleryShot('g_eris_story', 'Святилище Меча', 'Рассказ Эрис: снег, синяки и Нина Фарион. «Иди защищай своих идиотов».', 'snow',
      [('ghislaine', 0.3, 'right'), ('noble_girl', 0.5, 'right'), ('adv_f', 0.75, 'left')], (s) => s.flag('interlude_eris_done')),
  GalleryShot('g_paul_story', 'Поиски Зенит', 'Рассказ Пола: пустыня, лабиринт и письмо, которое он так и не отправил.', 'desert',
      [('father', 0.4, 'right'), ('talhand', 0.6, 'left')], (s) => s.flag('interlude_paul_done')),
  GalleryShot('g_sky', 'Небесная крепость', 'Перугиус испытывает гостей. Арманфи быстрее света — но не быстрее двоих.', 'manor',
      [('knight_gold', 0.22, 'right'), ('ariel', 0.45, 'left'), ('hero', 0.62, 'left'), ('rudeus', 0.78, 'left')],
      (s) => s.flag('perugius14_done')),
  GalleryShot('g_night', 'Ночь в Арсе', 'Северный император из-под пола, Богиня Воды у окна — и Орстед, которого никто не видел входящим.', 'city',
      [('orsted', 0.2, 'right'), ('old_woman', 0.4, 'right'), ('hero', 0.62, 'left'), ('rudeus', 0.78, 'left')],
      (s) => s.flag('night14_done'), night: true),
  GalleryShot('g_banquet', 'Наследница', 'Банкет в Арсе. Книга сказала всё. Асура опускается на колени перед Ариэль.', 'manor',
      [('noble_girl', 0.18, 'right'), ('hero', 0.34, 'right'), ('ariel', 0.5, 'down'), ('rudeus', 0.66, 'left'), ('luke', 0.82, 'left')],
      (s) => s.flag('banquet14_done')),
  GalleryShot('g_kishirika', 'Императрица и король', 'Рикарис. Кисирика требует еды, Бадигади хохочет так, что дрожат прилавки.', 'waste',
      [('kishirika', 0.25, 'right'), ('demon_m', 0.42, 'right'), ('hero', 0.62, 'left'), ('rudeus', 0.78, 'left')],
      (s) => s.flag('kishirika15_done')),
  GalleryShot('g_atofe', 'Бессмертная Королева', 'Некросс. Атофе сидит на полу тронного зала и хохочет: её победили по-честному.', 'manor',
      [('demon_guard', 0.16, 'right'), ('demon_f', 0.38, 'right'), ('hero', 0.6, 'left'), ('rudeus', 0.78, 'left')],
      (s) => s.flag('atofe_ally')),
  GalleryShot('g_ruijerd15', 'Те же глаза', 'Каменный лес. Спустя годы — тот же воин, то же копьё. «Вы выросли».', 'waste',
      [('ruijerd', 0.3, 'right'), ('hero', 0.55, 'left'), ('rudeus', 0.72, 'left')], (s) => s.flag('ruijerd15_done')),
  GalleryShot('g_superd', 'Сокас', 'Деревня супердов. Горький пар над котлом — и камни во лбах снова горят красным.', 'forest',
      [('ruijerd', 0.2, 'right'), ('ruijerd', 0.36, 'right'), ('rudeus', 0.58, 'left'), ('hero', 0.76, 'left')],
      (s) => s.flag('superd_cured')),
  GalleryShot('g_gal', 'Королева Меча', 'Учитель и ученица. Галл Фарион отдаёт свой меч той, что его превзошла.', 'forest',
      [('monk', 0.3, 'right'), ('noble_girl', 0.55, 'left'), ('hero', 0.75, 'left')], (s) => s.flag('gal_beaten')),
  GalleryShot('g_alexander', 'Отец и сын', 'Северный бог Кальман Второй забирает у сына проклятый меч. «Пойдём домой».', 'forest',
      [('captain', 0.3, 'right'), ('north_guard', 0.5, 'left'), ('hero', 0.7, 'left'), ('rudeus', 0.85, 'left')],
      (s) => s.flag('alexander_beaten')),
  GalleryShot('g_epilogue', 'Двое на крыше', 'Закат над Шарией. «Второй шанс — чтобы прожить жизнь с кем-то. С тобой».', 'city',
      [('hero', 0.42, 'right'), ('rudeus', 0.58, 'left')], (s) => s.flag('epilogue_done'), night: true),
];
