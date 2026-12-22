/// Задания: деревенские и гильдии авантюристов.
library;

enum QuestType {
  /// Победить N врагов вида target.
  kill,

  /// Принести N предметов target (сдаются при сдаче).
  collect,

  /// Поговорить с NPC target (ставит флаг 'talked_<target>').
  talk,
}

class QuestDef {
  const QuestDef({
    required this.id,
    required this.title,
    required this.desc,
    required this.type,
    required this.target,
    this.count = 1,
    this.money = 0,
    this.xp = 0,
    this.guildPoints = 0,
    this.rewardItems = const {},
    this.minRank = 0,
    this.guild = false,
    this.repeatable = false,
    this.giver = '',
  });

  final String id;
  final String title;
  final String desc;
  final QuestType type;
  final String target;
  final int count;
  final int money;
  final int xp;
  final int guildPoints;
  final Map<String, int> rewardItems;

  /// Минимальный ранг гильдии (индекс в guildRanks).
  final int minRank;

  /// Задание с доски гильдии.
  final bool guild;
  final bool repeatable;
  final String giver;
}

const List<String> guildRanks = ['F', 'E', 'D', 'C', 'B', 'A', 'S'];
const List<int> guildRankPoints = [0, 30, 90, 200, 450, 1000, 2400];

int guildRankFor(int points) {
  var r = 0;
  for (var i = 0; i < guildRankPoints.length; i++) {
    if (points >= guildRankPoints[i]) r = i;
  }
  return r;
}

const List<QuestDef> quests = [
  // --- Буэна
  QuestDef(
      id: 'v_wolves', title: 'Волки у полей', giver: 'Фермер Ханс',
      desc: 'Волки повадились к восточному полю. Ханс просит прогнать троих в лесу.',
      type: QuestType.kill, target: 'wolf', count: 3, money: 40, xp: 25, rewardItems: {'bread': 3}),
  QuestDef(
      id: 'v_herbs', title: 'Травы для бабушки Марты', giver: 'Бабушка Марта',
      desc: 'Бабушке Марте нужны 4 лечебные травы из леса — для мази.',
      type: QuestType.collect, target: 'herb', count: 4, money: 25, xp: 20, rewardItems: {'honey': 2}),
  QuestDef(
      id: 'v_boar', title: 'Кабан в пшенице', giver: 'Фермер Ханс',
      desc: 'Кабан топчет западное поле. Нужен его клык как доказательство.',
      type: QuestType.collect, target: 'boar_tusk', count: 1, money: 60, xp: 30),
  // --- Истории в дороге (scenes_early): у каждой есть отголосок в поздних главах
  QuestDef(
      id: 'early_thief', title: 'Рыжий воришка', giver: 'Тим',
      desc: 'Мальчишка с рынка Роа стащил кошелёк — для больной сестры. Реши, как поступить.',
      type: QuestType.talk, target: 'tim', xp: 40, guildPoints: 5),
  QuestDef(
      id: 'early_lullaby', title: 'Песня соседей', giver: 'Бабушка Ома',
      desc: 'Старая демоница в Рикарисе помнит колыбельную супердов. Ей нужны 3 шкуры гиен из пустоши.',
      type: QuestType.collect, target: 'hyena_pelt', count: 3, xp: 260),
  QuestDef(
      id: 'early_mia', title: 'Дитя под прилавком', giver: 'Мия',
      desc: 'Маленькая девочка-зверолюд прячется на рынке Миллишиона. Выведи её из города мимо рыцарей храма.',
      type: QuestType.talk, target: 'mia', xp: 420),
  QuestDef(
      id: 'early_lantern', title: 'Фонарь в метели', giver: 'Старый Бернт',
      desc: 'Сын старого Бернта не вернулся из леса. Его капканы — у старой сосны на северной дороге, где поворот к реке.',
      type: QuestType.talk, target: 'bernt', money: 200, xp: 620),
  QuestDef(
      id: 'early_ghost', title: 'Призрак общежития', giver: 'Студент',
      desc: 'По ночам в общежитии вздыхает призрак, а утром нет молока. Устрой засаду у печи после 21:00.',
      type: QuestType.talk, target: 'ghost', xp: 700),
  // --- Гильдия (Роа)
  QuestDef(
      id: 'g_pelts', title: 'Шкуры для кожевника', guild: true, minRank: 0, repeatable: true,
      desc: 'Кожевник в Роа купит 3 волчьи шкуры. Волки водятся в лесу у Буэны и на дороге.',
      type: QuestType.collect, target: 'wolf_pelt', count: 3, money: 70, xp: 20, guildPoints: 8),
  QuestDef(
      id: 'g_rabbits', title: 'Рогатые кролики', guild: true, minRank: 0, repeatable: true,
      desc: 'Кролики подрывают огороды. Победи 4.',
      type: QuestType.kill, target: 'rabbit', count: 4, money: 40, xp: 18, guildPoints: 6),
  QuestDef(
      id: 'g_herbs', title: 'Травы для лекаря', guild: true, minRank: 0, repeatable: true,
      desc: 'Лекарю нужны 5 лечебных трав.',
      type: QuestType.collect, target: 'herb', count: 5, money: 50, xp: 18, guildPoints: 7),
  QuestDef(
      id: 'g_letter', title: 'Письмо в Буэну', guild: true, minRank: 0,
      desc: 'Отнеси письмо старосте Буэны и вернись за наградой.',
      type: QuestType.talk, target: 'elder_letter', money: 60, xp: 20, guildPoints: 10),
  QuestDef(
      id: 'g_boars', title: 'Кабаны на дороге', guild: true, minRank: 1, repeatable: true,
      desc: 'Кабаны пугают лошадей торговцев. Победи 3.',
      type: QuestType.kill, target: 'boar', count: 3, money: 120, xp: 45, guildPoints: 16),
  QuestDef(
      id: 'g_slimes', title: 'Слизь в пруду', guild: true, minRank: 1, repeatable: true,
      desc: 'В лесном пруду развелись слизни. Принеси 3 желе.',
      type: QuestType.collect, target: 'slime_gel', count: 3, money: 90, xp: 35, guildPoints: 12),
  QuestDef(
      id: 'g_bandits', title: 'Разбойники на дороге', guild: true, minRank: 1,
      desc: 'На дороге между Роа и Буэной грабят путников. Победи двоих разбойников.',
      type: QuestType.kill, target: 'bandit', count: 2, money: 220, xp: 70, guildPoints: 30,
      rewardItems: {'potion': 2}),
  QuestDef(
      id: 'g_treant', title: 'Ожившее дерево', guild: true, minRank: 2,
      desc: 'В лесу у Буэны ходит древень. Принеси кору.',
      type: QuestType.collect, target: 'treant_bark', count: 1, money: 200, xp: 60, guildPoints: 28),
  QuestDef(
      id: 'g_leader', title: 'Вожак стаи', guild: true, minRank: 2,
      desc: 'В глубине леса у Буэны поселился огромный чёрный волк. Принеси его клык.',
      type: QuestType.collect, target: 'leader_fang', count: 1, money: 500, xp: 150, guildPoints: 60,
      rewardItems: {'mana_ring': 1}),
  // --- побочные задания у жителей
  QuestDef(
      id: 'r_wolves', title: 'Баллада о волках', giver: 'Бард Роа',
      desc: 'Барду нужна песня о подвиге. Прогони 5 волков в лесу у Буэны или на дороге.',
      type: QuestType.kill, target: 'wolf', count: 5, money: 90, xp: 90, rewardItems: {'charm': 1}),
  QuestDef(
      id: 'k_dust', title: 'Пыль из руин', giver: 'Торговец Рикариса',
      desc: 'Торговцу нужна призрачная пыль. Принеси 2 щепотки (её роняют духи руин).',
      type: QuestType.collect, target: 'ghost_dust', count: 2, money: 350, xp: 150),
  QuestDef(
      id: 'p_bread', title: 'Сухари для беженцев', giver: 'Горожанка Ветряного порта',
      desc: 'Беженцы из Асуры голодают на пристани. Принеси 4 морских сухаря.',
      type: QuestType.collect, target: 'sea_bread', count: 4, money: 120, xp: 120, rewardItems: {'honey': 2}),
  QuestDef(
      id: 'z_letter', title: 'Письмо пилигрима', giver: 'Вьера (Миллишион)',
      desc: 'Отнеси письмо пилигрима из Занта девушке Вьере в таверну «Белый олень» в Миллишионе.',
      type: QuestType.talk, target: 'pilgrim_letter', money: 200, xp: 200, rewardItems: {'holy_water': 2}),
  // --- Дольдиа (глава 7)
  QuestDef(
      id: 'b_herbs', title: 'Травы для бабушки Минитоны', giver: 'Минитона',
      desc: 'Бабушка Минитоны кашляет. Принеси 4 пучка лечебной травы из Великого леса.',
      type: QuestType.collect, target: 'herb', count: 4, money: 60, xp: 120, rewardItems: {'nut': 3, 'honey': 1}),
  QuestDef(
      id: 'b_bears', title: 'Медведи у тропы', giver: 'Гюэс',
      desc: 'Сезон дождей гонит медведей к деревне. Прогони 3 лесных медведей в Великом лесу.',
      type: QuestType.kill, target: 'forest_bear', count: 3, money: 250, xp: 220, rewardItems: {'bear_pelt': 2}),
  // --- Буэна: рыбак
  QuestDef(
      id: 'v_fish', title: 'Улов для старого Тома', giver: 'Рыбак Том',
      desc: 'Старый Том простудился и не может рыбачить. Принеси ему 3 рыбы — удочку он даст.',
      type: QuestType.collect, target: 'fish', count: 3, money: 30, xp: 20, rewardItems: {'honey': 2}),
  // --- Гильдия: лес и шахта
  QuestDef(
      id: 'g_mushrooms', title: 'Грибная напасть', guild: true, minRank: 0, repeatable: true,
      desc: 'В лесу у Буэны грибы начали ходить. Победи 4 ходячих гриба.',
      type: QuestType.kill, target: 'mushroom', count: 4, money: 60, xp: 25, guildPoints: 8),
  QuestDef(
      id: 'g_miner', title: 'Пропавший шахтёр', guild: true, minRank: 1,
      desc: 'Шахтёр Борн ушёл в старую шахту к северу от дороги и не вернулся. Найди его.',
      type: QuestType.talk, target: 'lost_miner', money: 150, xp: 60, guildPoints: 25, rewardItems: {'pickaxe': 1}),
  QuestDef(
      id: 'g_ore', title: 'Руда для кузницы', guild: true, minRank: 1, repeatable: true,
      desc: 'Кузнец Роа платит за железную руду. Принеси 4. Нужна кирка.',
      type: QuestType.collect, target: 'ore_iron', count: 4, money: 110, xp: 30, guildPoints: 12),
  QuestDef(
      id: 'g_bats', title: 'Мыши в шахте', guild: true, minRank: 1, repeatable: true,
      desc: 'Пещерные мыши мешают шахтёрам. Победи 5.',
      type: QuestType.kill, target: 'bat', count: 5, money: 90, xp: 35, guildPoints: 12),
  QuestDef(
      id: 'g_silk', title: 'Паучий шёлк для портного', guild: true, minRank: 2, repeatable: true,
      desc: 'Портной в Роа шьёт мантии из паучьего шёлка. Принеси 3 мотка.',
      type: QuestType.collect, target: 'spider_silk', count: 3, money: 160, xp: 50, guildPoints: 18),
  QuestDef(
      id: 'g_slime_king', title: 'Король слизней', guild: true, minRank: 2,
      desc: 'В лесном пруду завёлся огромный слизень. Мечом его не взять. Принеси его «корону».',
      type: QuestType.collect, target: 'slime_crown', count: 1, money: 380, xp: 140, guildPoints: 50,
      rewardItems: {'amulet_ward': 1}),
  QuestDef(
      id: 'g_cyclops', title: 'Хозяин шахты', guild: true, minRank: 3,
      desc: 'В глубине старой шахты живёт циклоп. Победи его — и шахту снова откроют. Принеси рог.',
      type: QuestType.collect, target: 'cyclops_horn', count: 1, money: 900, xp: 320, guildPoints: 120,
      rewardItems: {'silver_staff': 1}),
  // --- Гильдия Рикариса (Демонический континент)
  QuestDef(
      id: 'd_lizards', title: 'Ящерицы у караванной тропы', guild: true, minRank: 0, repeatable: true,
      desc: 'Скальные ящерицы нападают на караваны в пустоши. Победи 3.',
      type: QuestType.kill, target: 'lizard', count: 3, money: 160, xp: 70, guildPoints: 18),
  QuestDef(
      id: 'd_hyenas', title: 'Стая гиен', guild: true, minRank: 0, repeatable: true,
      desc: 'Гиены хохочут у городских ворот по ночам. Победи 4.',
      type: QuestType.kill, target: 'hyena', count: 4, money: 150, xp: 60, guildPoints: 16),
  QuestDef(
      id: 'd_scales', title: 'Чешуя для кузнеца Горра', guild: true, minRank: 0, repeatable: true,
      desc: 'Горр платит за чешую скальных ящериц. Принеси 4.',
      type: QuestType.collect, target: 'lizard_scale', count: 4, money: 180, xp: 50, guildPoints: 15),
  QuestDef(
      id: 'd_lost_kid', title: 'Потерявшийся ребёнок', guild: true, minRank: 0,
      desc: 'Мать ищет сына по имени Пип. Его видели у южных домов города.',
      type: QuestType.talk, target: 'lost_kid', money: 100, xp: 60, guildPoints: 25),
  QuestDef(
      id: 'd_skulls', title: 'Огни в пустоши', guild: true, minRank: 1, repeatable: true,
      desc: 'По ночам над пустошью летают черепа с синим огнём. Победи 3.',
      type: QuestType.kill, target: 'flying_skull', count: 3, money: 220, xp: 90, guildPoints: 22),
  QuestDef(
      id: 'd_fire_spirit', title: 'Пламя в ущелье', guild: true, minRank: 3,
      desc: 'В ущелье к юго-востоку от тропы поселился огненный дух. Принеси его сердце.',
      type: QuestType.collect, target: 'flame_core', count: 1, money: 900, xp: 380, guildPoints: 120,
      rewardItems: {'demon_meat': 4, 'potion': 3}),
  QuestDef(
      id: 'd_ruins', title: 'Страж руин', guild: true, minRank: 3,
      desc: 'В руинах деревни супердов к северу от пустоши бродит древний страж. Принеси кусок его доспеха.',
      type: QuestType.collect, target: 'guardian_steel', count: 1, money: 1100, xp: 450, guildPoints: 140),
  // поручения семьи (дом в Шарии)
  QuestDef(
      id: 'fam_aisha_fish', title: 'Рыбный день', giver: 'Айша',
      desc: 'Айша хочет устроить рыбный ужин. Принеси 3 речные рыбы (лавка Шарии или рыбалка).',
      type: QuestType.collect, target: 'fish', count: 3, money: 60, xp: 40),
  QuestDef(
      id: 'fam_aisha_carrot', title: 'Морковный пирог', giver: 'Айша',
      desc: 'Айша изобрела морковный пирог. Нужно 4 моркови — с вашего огорода.',
      type: QuestType.collect, target: 'carrot', count: 4, money: 80, xp: 60, rewardItems: {'honey_bread': 2}),
  QuestDef(
      id: 'fam_norn_book', title: 'Потерянный учебник', giver: 'Норн',
      desc: 'Норн забыла учебник рун где-то в университете. Спроси библиотекаря.',
      type: QuestType.talk, target: 'norn_book', xp: 60),
  QuestDef(
      id: 'fam_norn_honey', title: 'Подарок подруге', giver: 'Норн',
      desc: 'У подруги Норн день рождения. Нужно 2 банки мёда — Норн испечёт медовые пряники.',
      type: QuestType.collect, target: 'honey', count: 2, money: 40, xp: 60),
  QuestDef(
      id: 'fam_lilia_herbs', title: 'Отвар для госпожи', giver: 'Лилия',
      desc: 'Лилия варит Зенит успокаивающий отвар. Нужно 5 лечебных трав (огород или лавка).',
      type: QuestType.collect, target: 'herb', count: 5, money: 60, xp: 50),
  QuestDef(
      id: 'fam_lilia_cloth', title: 'Голубая ткань', giver: 'Лилия',
      desc: 'Лилия заказала ткань у торговки на рынке Шарии. Забери заказ.',
      type: QuestType.talk, target: 'lilia_cloth', xp: 60),
  // побочные задания после главы 14 (с выбором)
  QuestDef(
      id: 'sq_merc', title: 'Первый контракт', giver: 'Линия',
      desc: 'Линия и Пурсена открыли в Шарии отряд наёмников. Первый клиент — купец, чей обоз грабят в лесу у Шарии. '
          'Обоз стоит у западного края леса.',
      type: QuestType.talk, target: 'merc_contract', xp: 900),
  QuestDef(
      id: 'sq_refugees', title: 'Беженцы Фиттоа', giver: 'Маркиза Ленора',
      desc: 'В Арсе живут беженцы из Фиттоа — в сараях у южных ворот. Маркиза Ленора просит помочь найти им дома.',
      type: QuestType.talk, target: 'refugees_housed', xp: 1200),
  QuestDef(
      id: 'sq_bridge', title: 'Дезертиры на тракте', giver: 'Граф Эвклид',
      desc: 'Дезертиры Дариуса берут «плату за проезд» на тракте к Арсу, у поворота за лагерем. Разгони их.',
      type: QuestType.kill, target: 'remnant_knight', count: 3, money: 1500, xp: 1100),
  QuestDef(
      id: 'sq_student', title: 'Пропавший студент', giver: 'Учитель',
      desc: 'Студент Тимо ушёл в Забытую башню магов и не вернулся. Учитель думает, что он на первом этаже.',
      type: QuestType.talk, target: 'lost_student', xp: 900),
  QuestDef(
      id: 'sq_stone', title: 'Каменные ящеры', giver: 'Старейшина каменной деревни',
      desc: 'Каменные ящеры подходят к деревне всё ближе. Старейшина просит прогнать четверых.',
      type: QuestType.kill, target: 'stone_lizard', count: 4, xp: 1300),
  QuestDef(
      id: 'sq_moore', title: 'Казна Некросса', giver: 'Мур',
      desc: 'Налётчики-демоны украли казну Некросса, пока Атофе «тренировалась». Мур просит вернуть — победи троих налётчиков.',
      type: QuestType.kill, target: 'demon_raider', count: 3, xp: 1300),
];

final Map<String, QuestDef> questById = {for (final q in quests) q.id: q};

class QuestState {
  QuestState({this.status = 'active', this.progress = 0, this.times = 0});

  /// active — взято, ready — можно сдавать (для kill/talk), done — сдано.
  String status;
  int progress;

  /// Сколько раз сдано (для повторяемых).
  int times;

  Map<String, dynamic> toJson() => {'status': status, 'progress': progress, 'times': times};

  static QuestState fromJson(Map<String, dynamic> j) => QuestState(
        status: j['status'] as String? ?? 'active',
        progress: (j['progress'] as num?)?.toInt() ?? 0,
        times: (j['times'] as num?)?.toInt() ?? 0,
      );
}
