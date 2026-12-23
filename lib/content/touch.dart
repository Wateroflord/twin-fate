/// Мир можно трогать: дерево, бочка, фонтан, старая картина… Нажал — герой подошёл и что-то сказал,
/// а под деревом или кустом иногда находится мелочь.
library;

import '../core/game_state.dart';

/// Как откликается вещь: какие частицы и какой звук.
enum TouchFx { none, leaves, dust, splash, spark, petals }

class Touch {
  const Touch(this.lines, {this.fx = TouchFx.none, this.sound = 'step_wood', this.loot = const {}, this.winter = const []});
  final List<String> lines;

  /// Что говорят зимой (если есть).
  final List<String> winter;
  final TouchFx fx;
  final String sound;

  /// Что может найтись: предмет → сколько шансов из ста.
  final Map<String, int> loot;
}

/// Сколько находок в день можно вытрясти из деревьев и кустов.
const int touchFindsPerDay = 4;

const Map<String, Touch> touches = {
  'pine': Touch([
    'Смола липнет к пальцам. Пахнет праздником.',
    'Сосна. На такую и звезду повесить не стыдно.',
    'Высокая. Рудеус бы сказал: «Не лезь».',
    'Белка! Нет, показалось.',
  ], winter: ['Снег с веток — прямо за шиворот!', 'Вся в снегу. Как будто уже нарядили.'], fx: TouchFx.leaves, sound: 'step_grass', loot: {'nut': 22, 'herb': 6}),
  'tree': Touch([
    'Кора шершавая и тёплая.',
    'Кто-то вырезал сердечко. И две буквы — не разобрать.',
    'Листья шепчутся. Наверное, про нас.',
    'Хорошее дерево. Залезть бы, да дела.',
  ], winter: ['Голые ветки. Дерево спит.', 'Стукнешь — и весь снег твой.'], fx: TouchFx.leaves, sound: 'step_grass', loot: {'nut': 24, 'herb': 8, 'honey': 3}),
  'blossom': Touch([
    'Лепестки сыплются, как розовый снег.',
    'В прошлой жизни под такими ели из коробочек и пели.',
  ], fx: TouchFx.petals, sound: 'step_grass', loot: {'herb': 10}),
  'dead': Touch([
    'Сухое. Тронешь — сыплется труха.',
    'Дерево помнит, что тут было до пустоши. И молчит.',
    'Ветки как пальцы. Ночью мимо лучше не ходить.',
  ], fx: TouchFx.dust, loot: {'nut': 5}),
  'stump': Touch([
    'Кольца считать — до вечера не управиться.',
    'Пень. Отличный стул, если не спешишь.',
    'Под корой кто-то возится. Маленький и занятой.',
  ], fx: TouchFx.dust, loot: {'nut': 16, 'herb': 6}),
  'bush': Touch([
    'Шуршит. Надеюсь, не змея.',
    'Куст как куст. Зато какой пушистый!',
    'Кто-то спрятал тут мячик. И забыл.',
    'Паутина с росой. Красиво, но в лицо не надо.',
  ], winter: ['Под снегом — сухие веточки.', 'Куст притворился сугробом.'], fx: TouchFx.leaves, sound: 'step_grass', loot: {'herb': 22, 'nut': 10}),
  'rock': Touch([
    'Камень. Рудеус слепил бы лучше.',
    'Холодный. И тяжёлый — проверено ногой.',
    'Ящерка юркнула в щель.',
    'Обычный камень. Но если присмотреться… нет, обычный.',
  ], fx: TouchFx.dust, sound: 'step_stone', loot: {'crystal_shard': 2, 'ore_iron': 3}),
  'crate': Touch([
    'Заколочено. И правильно: чужое.',
    'Пахнет яблоками. Но яблоки не наши.',
    'Внутри что-то перекатывается.',
    'Рудеус смотрит. Ладно, ладно, не трогаю.',
  ]),
  'barrel': Touch([
    'Булькает. Вода? Эль? Лучше не знать.',
    'Стукнул — гудит. Пустая.',
    'Крышка прибита. Кто-то очень любит свою рыбу.',
  ]),
  'sack': Touch(['Мука. Теперь и на рукавах тоже.', 'Мешок с зерном. Мыши одобряют.'], fx: TouchFx.dust),
  'lamp': Touch(['Фонарь тёплый. Возле него всегда кто-нибудь ждёт.', 'Мотылёк стучится в стекло. Упорный.', 'Ночью тут светло и не страшно.'], fx: TouchFx.spark, sound: 'clank'),
  'candle': Touch(['Воск капает. Осторожно, рукава!', 'Маленький огонёк, а комната уже другая.'], fx: TouchFx.spark, sound: 'clank'),
  'statue': Touch([
    'Герой древности. Нос отбит, а взгляд гордый.',
    'На плите: «Он не отступил». А имя стёрлось.',
    'Голубь свил гнездо прямо в шлеме.',
  ], sound: 'step_stone'),
  'fountain': Touch([
    'Монетка блеснула на дне. Желание загадано!',
    'Вода холодная и чистая. Умылись — и сразу бодрее.',
    'На дне полно монеток. У всех есть мечты.',
  ], winter: ['Фонтан замёрз. Струя стоит, как стеклянная.'], fx: TouchFx.splash, sound: 'splash'),
  'well': Touch(['Крикнул «Эй!» — колодец ответил «Эй…»', 'Ведро скрипит. Вода пахнет железом и летом.'], fx: TouchFx.splash, sound: 'water'),
  'bench': Touch(['Присели на минутку. Хорошо сидим.', 'На спинке вырезано: «Здесь был Ганс». Молодец, Ганс.', 'Ноги гудят. Ещё чуть-чуть — и пойдём.']),
  'stall': Touch(['Товар разложен так, что глаза разбегаются.', 'Продавец следит за руками. За моими.', '«Руками не трогать!» Уже потрогал.']),
  'hay': Touch(['Сено! Прыгнуть бы… Но мы же взрослые. Почти.', 'Колется. И пахнет летом.'], fx: TouchFx.dust, sound: 'step_grass'),
  'cart': Touch(['Колесо скрипит, даже когда стоит.', 'Телега. Рудеуса в такой укачивает.']),
  'scarecrow': Touch(['Пугало в старой шляпе. Вороны с ним дружат.', 'Пожал ему руку. Рука осталась у меня.'], fx: TouchFx.dust, sound: 'step_grass'),
  'grave': Touch(['Тихое место. Постояли молча.', 'Кто-то приносит сюда цветы. Каждую неделю.'], sound: 'step_stone'),
  'crystal': Touch(['Внутри будто дышит свет.', 'Тёплый на ощупь. Кристаллы так не умеют. Этот — умеет.', 'Мана покалывает в пальцах.'], fx: TouchFx.spark, sound: 'spirit'),
  'ice': Touch(['Палец чуть не примёрз!', 'Внутри застыл пузырёк воздуха. Ему лет сто.'], fx: TouchFx.spark, sound: 'spirit'),
  'rune': Touch(['Знаки старше королевства. Рудеус уже достал тетрадь.', 'Руна моргнула. Правда-правда.'], fx: TouchFx.spark, sound: 'spirit'),
  'mushroom': Touch(['Светится сам по себе. Есть не будем.', 'Тронул — и он засветился ярче.'], fx: TouchFx.spark, sound: 'bounce', loot: {'herb': 8}),
  'orb': Touch(['В шаре клубится туман. На миг показалось лицо.', 'Шар загудел, как улей.'], fx: TouchFx.spark, sound: 'magic'),
  'shelf': Touch(['Корешки потёртые. Читали и любили.', '«Сто супов на каждый день». Серьёзная книга.', 'Полка скрипит от мудрости. Или от пыли.'], fx: TouchFx.dust, sound: 'page'),
  'empty_shelf': Touch(['Пусто. Только паук, и он тут хозяин.', 'Пыль, пуговица и сушёная муха.'], fx: TouchFx.dust),
  'book': Touch(['Страница открыта на рецепте. Или на заклинании. Почерк ужасный.', 'Кто-то загнул уголок. Рудеус этого не простит.'], sound: 'page'),
  'food': Touch(['Ещё тёплое! Но не наше.', 'Пахнет так, что живот заурчал.', 'Кто-то не доел корочку. Рискованно.']),
  'mugs': Touch(['Кружки в кружочек. Тут явно спорили.', 'Одна кружка с трещиной. Любимая, наверное.']),
  'oven': Touch(['Печка гудит. От неё не хочется уходить.', 'Угли красные. Руки погрели.'], fx: TouchFx.spark, sound: 'fire'),
  'clock': Touch(['Тик-так. В прошлой жизни время шло быстрее.', 'Часы спешат на пять минут. Хозяин — тоже.'], sound: 'clank'),
  'picture': Touch(['Художник старался. Корова получилась лучше короля.', 'На картине — море. Кто-то по нему скучает.', 'Рама дороже картины. Но картина честнее.']),
  'map': Touch(['Карта мира! Половина — «тут драконы».', 'Наш дом — меньше ногтя. А кажется огромным.'], sound: 'page'),
  'tapestry': Touch(['Вышита битва. Дракон, кстати, улыбается.', 'Если потянуть за нитку… Нет. Не потянем.']),
  'swords': Touch(['Мечи на стене. Тупые, но грозные.', 'Эрис бы уже один сняла.'], sound: 'clank'),
  'antlers': Touch(['Рога. На одном висит чья-то шапка.', 'Олень, похоже, не ожидал.']),
  'window': Touch(['За окном — жизнь. Кошка идёт по забору.', 'На стекле — отпечаток маленькой ладони.'], winter: ['Мороз нарисовал на стекле лес.']),
  'plant': Touch(['Листик блестит: кто-то протирает его каждый день.', 'Полили. На всякий случай.'], fx: TouchFx.leaves, sound: 'step_grass'),
  'vase': Touch(['Ваза. Дышать рядом страшно.', 'Внутри — ключ? Нет, пуговица.'], sound: 'clank'),
  'chair': Touch(['Стул качается. Подложить бы щепку.', 'Присел. Тут же захотелось пирога.']),
  'table': Touch(['На столе — крошки и чей-то рисунок. Кажется, дракон.', 'Столешница вся в зарубках: тут считали дни.']),
  'desk': Touch(['Чернила ещё не высохли. Письмо начинается: «Дорогая…» Не читаем.', 'Перья, свечи, счета. Скучно быть взрослым.'], sound: 'page'),
  'cauldron': Touch(['Булькает. Зелёное. Пузырь лопнул и подмигнул.', 'Пахнет травами и смелостью.'], fx: TouchFx.splash, sound: 'bubble'),
  'flasks': Touch(['Колбы звенят, если дышать на них.', '«Не пить». Подчёркнуто три раза.'], sound: 'clank'),
};

/// Имя предмета на карте → что это такое (ключ [touches]). null — трогать нечего.
String? touchKind(String name) {
  const exact = {
    'pine': 'pine', 'blossom': 'blossom', 'dead_tree': 'dead', 'stump': 'stump', 'big_stump': 'stump',
    'fern': 'bush', 'plant': 'plant', 'crate': 'crate', 'sack': 'sack', 'lamp_post': 'lamp', 'wall_lamp': 'lamp', 'candle': 'candle',
    'statue': 'statue', 'fountain': 'fountain', 'well': 'well', 'bench': 'bench', 'stall': 'stall', 'hay': 'hay', 'cart': 'cart',
    'scarecrow': 'scarecrow', 'grave': 'grave', 'manatite': 'crystal', 'ice_crystal': 'ice', 'rune_stone': 'rune', 'glowshroom': 'mushroom',
    'shelf': 'shelf', 'shelf_empty': 'empty_shelf', 'open_book': 'book', 'papers': 'book', 'plate_food': 'food', 'bread': 'food', 'mugs': 'mugs',
    'oven': 'oven', 'forge': 'oven', 'clock': 'clock', 'picture': 'picture', 'map_wall': 'map', 'swords': 'swords', 'antlers_wall': 'antlers',
    'urn': 'vase', 'vase': 'vase', 'jars': 'flasks', 'flasks': 'flasks', 'chair': 'chair', 'small_table': 'table', 'longtable': 'table', 'counter': 'table',
    'desk': 'desk', 'dresser': 'table', 'cauldron': 'cauldron', 'banner_red': 'tapestry',
  };
  final e = exact[name];
  if (e != null) return e;
  for (final (start, kind) in const [
    ('tree', 'tree'), ('bigtree', 'tree'), ('bush', 'bush'), ('boulder', 'rock'), ('rock', 'rock'), ('barrel', 'barrel'), ('crystal', 'crystal'),
    ('orb_', 'orb'), ('paint_', 'picture'), ('tapestry', 'tapestry'), ('window', 'window'),
  ]) {
    if (name.startsWith(start)) return kind;
  }
  return null;
}

/// Что сказать, коснувшись: зимой — про зиму, без повтора подряд ([skip] — сказанное недавно).
String? touchLine(GameState s, String kind, int seed, {Iterable<String> skip = const []}) {
  final t = touches[kind];
  if (t == null) return null;
  final all = s.season == 3 && t.winter.isNotEmpty ? [...t.winter, ...t.lines.take(1)] : t.lines;
  final fresh = all.where((l) => !skip.contains(l)).toList();
  final from = fresh.isEmpty ? all : fresh;
  return from[seed.abs() % from.length];
}
