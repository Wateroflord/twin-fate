/// Заказ дня: каждый день на доске гильдии — одно новое задание с хорошей наградой.
library;

class DailyTask {
  const DailyTask(this.title, this.kill, this.target, this.count, this.money, this.points);
  final String title;

  /// true — победить врагов target, false — принести предметы target.
  final bool kill;
  final String target;
  final int count;
  final int money;
  final int points;
}

const Map<String, List<DailyTask>> dailyPool = {
  'roa': [
    DailyTask('Волки у дороги', true, 'wolf', 3, 120, 10),
    DailyTask('Травы для лекаря', false, 'herb', 4, 90, 8),
    DailyTask('Слизни в пруду', true, 'slime', 3, 110, 10),
    DailyTask('Руда для кузнеца Грета', false, 'ore_iron', 3, 150, 12),
    DailyTask('Ходячие грибы', true, 'mushroom', 3, 120, 10),
    DailyTask('Мыши в шахте', true, 'bat', 4, 130, 12),
  ],
  'rik': [
    DailyTask('Скальные ящерицы', true, 'lizard', 2, 200, 16),
    DailyTask('Хохот у ворот', true, 'hyena', 3, 190, 15),
    DailyTask('Чешуя для Горра', false, 'lizard_scale', 2, 180, 14),
    DailyTask('Синие огни', true, 'flying_skull', 2, 230, 18),
  ],
  'port': [
    DailyTask('Вараны на тропе', true, 'monitor', 2, 260, 18),
    DailyTask('Кроты под дюнами', true, 'sand_mole', 3, 240, 16),
    DailyTask('Свежая рыба для таверны', false, 'fish', 3, 150, 10),
    DailyTask('Сухари в дальний рейс', false, 'sea_bread', 4, 120, 8),
  ],
  'north': [
    DailyTask('Волки у дороги', true, 'snow_wolf_e', 3, 320, 20),
    DailyTask('Морозные слизни', true, 'frost_slime', 2, 300, 18),
    DailyTask('Шкуры на зиму', false, 'bear_pelt', 2, 280, 16),
    DailyTask('Суп для караульных', false, 'hot_soup', 2, 200, 12),
  ],
};

/// Регион доски заданий по карте.
String regionOf(String mapId) {
  if (mapId.startsWith('rik')) return 'rik';
  if (mapId.startsWith('rosen') || mapId == 'north_road' || mapId == 'sharia') return 'north';
  if (mapId.startsWith('rapan') || mapId == 'begaritt_dunes' || mapId.startsWith('lab_')) return 'port';
  if (const {'wind_port', 'port_inn', 'customs', 'desert'}.contains(mapId)) return 'port';
  return 'roa';
}

DailyTask dailyFor(String region, int day) {
  final p = dailyPool[region]!;
  return p[(day * 7 + region.length * 3) % p.length];
}
