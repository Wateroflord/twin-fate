/// Персонажи истории: кто как выглядит в диалогах и с какими статами вступает в отряд.
library;

import '../core/character.dart';
import '../core/magic.dart';
import '../core/sword.dart';

/// Имя говорящего → строка спрайта в chars.png (для портрета в диалоге).
const Map<String, String> speakerSprites = {
  'Рудеус': 'rudeus',
  'Пол': 'father',
  'Зенит': 'mother',
  'Лилия': 'maid',
  'Рокси': 'tutor',
  'Сильфи': 'kid_quiet',
  'Сомаль': 'kid_bully',
  'Мальчишка': 'kid_b',
  'Ханс': 'farmer',
  'Бабушка Марта': 'old_woman',
  'Староста Ульрих': 'villager_m',
  'Анна': 'villager_f',
  'Регистратор Мира': 'clerk',
  'Стражник': 'guard',
  'Торговец': 'merchant',
  'Воительница': 'beast_warrior',
  'Авантюрист': 'adv_m',
  'Авантюристка': 'adv_f',
  'Хозяин таверны': 'merchant',
  'Горожанин': 'villager_m',
  'Бард': 'adv_m',
  'Деревенский мальчик': 'kid_b',
  'Жительница': 'villager_f',
  'Эрис': 'noble_girl',
  'Гислен': 'ghislaine',
  'Филипп': 'noble_m',
  'Саурос': 'sauros',
  'Кузнец Грет': 'smith',
  'Рыбак Том': 'fisher',
  'Шахтёр Борн': 'eskimo',
  'Горничная': 'maid',
  'Руйерд': 'ruijerd',
  'Человек-Бог': 'hitogami',
  'Стражник-демон': 'demon_guard',
  'Демон': 'demon_m',
  'Демоница': 'demon_f',
  'Старейшина': 'demon_elder',
  'Регистратор Ланна': 'demon_f',
  'Кузнец Горр': 'gladiator',
  'Хозяйка таверны': 'demon_f',
  'Картёжник Зак': 'tengu',
  'Малыш Пип': 'demon_kid',
  'Мать Пипа': 'demon_f',
  'Караванщик': 'demon_merchant',
  'Капитан': 'captain',
  'Таможенник': 'customs_officer',
  'Контрабандист': 'smuggler',
  'Гарос': 'smuggler',
  'Кисирика': 'kishirika',
  'Гюэс': 'gyes',
  'Густав': 'doldia_chief',
  'Минитона': 'beast_girl',
  'Терсена': 'beast_girl',
  'Воин Дольдиа': 'beast_warrior',
  'Норн': 'norn',
  'Гиз': 'geese',
  'Вьера': 'paul_ally',
  'Гальвин': 'slaver_boss',
  'Работорговец': 'slaver',
  'Священник': 'monk',
  'Рыцарь храма': 'knight_gold',
  'Святой Зверь': 'mob:holy_beast',
  'Орстед': 'orsted',
  'Нанахоси': 'nanahoshi',
  'Альфонс': 'priest',
  'Сара': 'sara',
  'Фитц': 'fitz',
  'Сильфи (Фитц)': 'fitz',
  'Ариэль': 'ariel',
  'Люк': 'luke',
  'Заноба': 'zanoba',
  'Джули': 'julie',
  'Клифф': 'cliff',
  'Линия': 'linia',
  'Пурсена': 'pursena',
  'Джинас': 'priest',
  'Талханд': 'talhand',
  'Айша': 'aisha',
  'Старик': 'sauros',
  'Старый искатель': 'sauros',
  'Учитель Раноа': 'clerk',
  'Библиотекарь': 'tutor',
  'Сюзанна': 'suzanne',
  'Тимоти': 'timothy',
  'Северный стражник': 'north_guard',
  'Матрос': 'sailor',
  'Моряк на пристани': 'sailor',
  'Похититель': 'kidnapper',
  'Главарь': 'mage_enemy',
  'Торговец амулетами': 'mage_enemy',
  'Галл Фарион': 'monk',
  'Атофе': 'demon_f',
  'Мур': 'demon_guard',
  'Бадигади': 'demon_m',
  'Чёрный рыцарь': 'demon_guard',
  'Старейшина каменной деревни': 'demon_elder',
  'Возница Гроб': 'demon_merchant',
  'Купец Бёрк': 'merchant',
  'Сандор': 'captain',
  'Александр': 'north_guard',
  'Бог Огров Малта': 'gladiator',
  'Старейшина супердов': 'ruijerd',
  'Суперд': 'ruijerd',
  'Солдат Бихейрила': 'guard',
  'Посланник Бихейрила': 'noble_m',
  'Горожанин Иреля': 'townsman',
  'Студент Тимо': 'kid_b',
  'Разбойник': 'bandit',
  'Демонёнок': 'demon_kid',
  'Нина Фарион': 'adv_f',
  'Ученик Святилища': 'adv_m',
  'Летописец Ольгерд': 'priest',
  'Перугиус': 'knight_gold',
  'Сильварил': 'priest',
  'Арманфи': 'adv_m',
  'Обер': 'gladiator',
  'Рейда': 'old_woman',
  'Изольда': 'adv_f',
  'Дариус': 'noble_m',
  'Грабель': 'noble_m',
  'Пилемон': 'noble_m',
  'Граф Эвклид': 'noble_m',
  'Маркиза Ленора': 'townswoman',
  'Барон Кортес': 'north_guard',
  'Капитан Дариуса': 'knight_gold',
};

CharacterSheet makeHero(String name) => CharacterSheet(
      id: 'hero',
      name: name,
      sprite: 'hero',
      weapon: null,
      armor: 'cloth',
    );

CharacterSheet makeRudeus() => CharacterSheet(
      id: 'rudeus',
      name: 'Рудеус',
      sprite: 'rudeus',
      stats: {
        Stat.str: 2,
        Stat.agi: 3,
        Stat.vit: 3,
        Stat.intel: 7,
        Stat.ctrl: 8,
        Stat.cha: 3,
      },
      magicXp: {MagicElement.water: 40},
      allSilent: true,
      silentTalent: true,
      manaBonus: 20,
      armor: 'cloth',
    );

CharacterSheet makeSylphie() => CharacterSheet(
      id: 'sylphie',
      name: 'Сильфи',
      sprite: 'kid_quiet',
      level: 3,
      stats: {
        Stat.str: 2,
        Stat.agi: 6,
        Stat.vit: 3,
        Stat.intel: 5,
        Stat.ctrl: 6,
        Stat.cha: 5,
      },
      magicXp: {MagicElement.wind: 140, MagicElement.heal: 110},
      silentTalent: true,
      silent: {'wind_blade', 'heal'},
      manaBonus: 12,
      armor: 'cloth',
    );

CharacterSheet makeEris() => CharacterSheet(
      id: 'eris',
      name: 'Эрис',
      sprite: 'noble_girl',
      level: 5,
      stats: {
        Stat.str: 7,
        Stat.agi: 8,
        Stat.vit: 6,
        Stat.intel: 2,
        Stat.ctrl: 2,
        Stat.cha: 4,
      },
      swordXp: {SwordSchool.swordGod: 260},
      weapon: 'rapier',
      armor: 'leather',
    );

CharacterSheet makeRuijerd() => CharacterSheet(
      id: 'ruijerd',
      name: 'Руйерд',
      sprite: 'ruijerd',
      level: 14,
      stats: {
        Stat.str: 11,
        Stat.agi: 12,
        Stat.vit: 10,
        Stat.intel: 4,
        Stat.ctrl: 6,
        Stat.cha: 3,
      },
      swordXp: {SwordSchool.northGod: 900, SwordSchool.waterGod: 600},
      weapon: 'ruijerd_spear',
      armor: 'leather',
    );

/// Сара из «Ответной стрелы»: лучница, быстрая и меткая.
CharacterSheet makeSara() => CharacterSheet(
      id: 'sara',
      name: 'Сара',
      sprite: 'sara',
      level: 12,
      stats: {
        Stat.str: 8,
        Stat.agi: 12,
        Stat.vit: 7,
        Stat.intel: 3,
        Stat.ctrl: 4,
        Stat.cha: 4,
      },
      swordXp: {SwordSchool.northGod: 300},
      weapon: 'arrow_bow',
      armor: 'leather',
    );

/// Сюзанна, командир «Ответной стрелы»: мечница и щит отряда.
CharacterSheet makeSuzanne() => CharacterSheet(
      id: 'suzanne',
      name: 'Сюзанна',
      sprite: 'suzanne',
      level: 13,
      stats: {
        Stat.str: 10,
        Stat.agi: 8,
        Stat.vit: 11,
        Stat.intel: 3,
        Stat.ctrl: 4,
        Stat.cha: 6,
      },
      swordXp: {SwordSchool.waterGod: 420},
      weapon: 'arrow_sword',
      armor: 'leather',
    );

/// Фитц — охранник принцессы Ариэль: белые волосы, тёмные очки, магия без слов.
CharacterSheet makeFitz() => CharacterSheet(
      id: 'fitz',
      name: 'Фитц',
      sprite: 'fitz',
      level: 14,
      stats: {
        Stat.str: 4,
        Stat.agi: 10,
        Stat.vit: 6,
        Stat.intel: 10,
        Stat.ctrl: 11,
        Stat.cha: 6,
      },
      magicXp: {MagicElement.wind: 900, MagicElement.heal: 700, MagicElement.fire: 200},
      silentTalent: true,
      silent: {'wind_blade', 'heal'},
      manaBonus: 20,
      weapon: 'fitz_wand',
      armor: 'robe',
    );

/// Заноба Широн — третий принц Широна, «Божье дитя» с чудовищной силой и любовью к фигуркам.
CharacterSheet makeZanoba() => CharacterSheet(
      id: 'zanoba',
      name: 'Заноба',
      sprite: 'zanoba',
      level: 14,
      stats: {
        Stat.str: 16,
        Stat.agi: 3,
        Stat.vit: 15,
        Stat.intel: 3,
        Stat.ctrl: 2,
        Stat.cha: 4,
      },
      weapon: 'zanoba_fists',
      armor: 'leather',
    );

/// Пол Грейрат — отец близнецов, мечник трёх стилей.
CharacterSheet makePaul() => CharacterSheet(
      id: 'paul',
      name: 'Пол',
      sprite: 'father',
      level: 20,
      stats: {
        Stat.str: 14,
        Stat.agi: 14,
        Stat.vit: 12,
        Stat.intel: 3,
        Stat.ctrl: 3,
        Stat.cha: 7,
      },
      swordXp: {SwordSchool.swordGod: 1400, SwordSchool.waterGod: 900, SwordSchool.northGod: 900},
      weapon: 'paul_sword',
      armor: 'leather',
    );

/// Рокси Мигурдия — учительница Рудеуса, маг воды.
CharacterSheet makeRoxy() => CharacterSheet(
      id: 'roxy',
      name: 'Рокси',
      sprite: 'tutor',
      level: 20,
      stats: {
        Stat.str: 3,
        Stat.agi: 9,
        Stat.vit: 7,
        Stat.intel: 14,
        Stat.ctrl: 13,
        Stat.cha: 8,
      },
      magicXp: {MagicElement.water: 2600, MagicElement.fire: 600, MagicElement.wind: 500, MagicElement.heal: 500},
      manaBonus: 30,
      weapon: 'roxy_staff',
      armor: 'robe',
    );

/// Талханд — гном-воин из старого отряда Пола: топор и магия земли.
CharacterSheet makeTalhand() => CharacterSheet(
      id: 'talhand',
      name: 'Талханд',
      sprite: 'talhand',
      level: 20,
      stats: {
        Stat.str: 13,
        Stat.agi: 5,
        Stat.vit: 16,
        Stat.intel: 6,
        Stat.ctrl: 5,
        Stat.cha: 4,
      },
      magicXp: {MagicElement.earth: 900},
      weapon: 'talhand_axe',
      armor: 'scale_armor',
    );

/// Бадигади — Бессмертный Король Демонов, старый соратник Кисирики и младший брат Атофе. Громкий смех, не умирает.
CharacterSheet makeBadigadi() => CharacterSheet(
      id: 'badigadi',
      name: 'Бадигади',
      sprite: 'demon_m',
      level: 28,
      stats: {
        Stat.str: 17,
        Stat.agi: 6,
        Stat.vit: 20,
        Stat.intel: 5,
        Stat.ctrl: 4,
        Stat.cha: 8,
      },
      weapon: 'cyclops_axe',
      armor: 'scale_armor',
    );

/// Атофе — Бессмертная Королева Демонов. Проиграла близнецам и теперь «командует» ими (по её словам).
CharacterSheet makeAtofe() => CharacterSheet(
      id: 'atofe',
      name: 'Атофе',
      sprite: 'demon_f',
      level: 29,
      stats: {
        Stat.str: 19,
        Stat.agi: 10,
        Stat.vit: 17,
        Stat.intel: 3,
        Stat.ctrl: 3,
        Stat.cha: 6,
      },
      swordXp: {SwordSchool.northGod: 1600},
      weapon: 'katana',
      armor: 'scale_armor',
    );

/// Сандор — старый воин, посланный Ариэль в Бихейрил. На самом деле — Северный бог Кальман II, Алекс Рыбак.
CharacterSheet makeSandor() => CharacterSheet(
      id: 'sandor',
      name: 'Сандор',
      sprite: 'captain',
      level: 32,
      stats: {
        Stat.str: 18,
        Stat.agi: 16,
        Stat.vit: 15,
        Stat.intel: 6,
        Stat.ctrl: 6,
        Stat.cha: 9,
      },
      swordXp: {SwordSchool.northGod: 3200},
      weapon: 'katana',
      armor: 'scale_armor',
    );

/// Гислен — гостья в рассказе Эрис (в отряд не вступает).
CharacterSheet makeGhislaine() => CharacterSheet(
      id: 'ghislaine',
      name: 'Гислен',
      sprite: 'ghislaine',
      level: 24,
      stats: {
        Stat.str: 16,
        Stat.agi: 16,
        Stat.vit: 12,
        Stat.intel: 2,
        Stat.ctrl: 2,
        Stat.cha: 3,
      },
      swordXp: {SwordSchool.swordGod: 2200},
      weapon: 'katana',
      armor: 'leather',
    );

/// Какие характеристики спутник прокачивает сам, когда догоняет героя по уровню.
const Map<String, List<Stat>> companionGrowth = {
  'sara': [Stat.agi, Stat.str],
  'suzanne': [Stat.vit, Stat.str],
  'fitz': [Stat.intel, Stat.ctrl, Stat.agi],
  'zanoba': [Stat.str, Stat.vit],
  'paul': [Stat.str, Stat.agi],
  'roxy': [Stat.intel, Stat.ctrl],
  'talhand': [Stat.vit, Stat.str],
  'eris': [Stat.str, Stat.agi, Stat.vit],
  'ruijerd': [Stat.agi, Stat.str, Stat.vit],
  'sylphie': [Stat.intel, Stat.ctrl, Stat.agi],
  'badigadi': [Stat.vit, Stat.str],
  'atofe': [Stat.str, Stat.vit, Stat.agi],
  'sandor': [Stat.agi, Stat.str, Stat.vit],
};

/// Прошлая жизнь героя (выбор в прологе) — бонусы к статам.
class PastLife {
  const PastLife(this.id, this.title, this.desc, this.bonus);
  final String id;
  final String title;
  final String desc;
  final Map<Stat, int> bonus;
}

const List<PastLife> pastLives = [
  PastLife('cashier', 'Кассир в маленьком магазине', 'Привык к людям, к счёту и к длинным сменам.',
      {Stat.cha: 1, Stat.intel: 1}),
  PastLife('student', 'Студент', 'Голова работает, даже когда не хочется.', {Stat.intel: 2}),
  PastLife('athlete', 'Ходил в зал и бегал по лесу', 'Тело помнит нагрузку, даже новое.', {Stat.str: 1, Stat.vit: 1}),
  PastLife('musician', 'Играл на гитаре', 'Чувство ритма и терпение — то же, что нужно для маны.',
      {Stat.cha: 1, Stat.ctrl: 1}),
  PastLife('gamer', 'Сидел в играх ночами', 'Знаешь, как устроены системы, и быстро реагируешь.',
      {Stat.ctrl: 1, Stat.agi: 1}),
];
