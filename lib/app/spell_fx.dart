/// Магия в бою: у каждого заклинания свой полёт и свой удар. Всё рисуется крупными «пикселями», как и сам мир.
/// Случайности нет: одинаковое время — одинаковая картинка.
library;

import 'dart:math' as math;
import 'dart:ui';

/// Какой эффект у заклинания (id из core/magic.dart). Остальное — по стихии.
const Map<String, String> _bySpell = {
  'fireball': 'fireball',
  'flame_wall': 'firewall',
  'blaze_lance': 'lance',
  'inferno': 'firestorm',
  'crimson_sun': 'sun',
  'white_flame': 'whiteflame',
  'water_ball': 'waterball',
  'ice_spear': 'icespear',
  'water_wave': 'wave',
  'cumulonimbus': 'storm',
  'lightning': 'lightning',
  'absolute_zero': 'icefield',
  'wind_blade': 'blade',
  'gust': 'gust',
  'tornado': 'tornado',
  'sky_rend': 'rend',
  'vacuum_blade': 'blades',
  'heaven_storm': 'skystorm',
  'stone_bullet': 'bullet',
  'quagmire': 'mud',
  'stone_cannon': 'cannon',
  'stone_hail': 'hail',
  'cannon_limit': 'bigcannon',
  'mountain_fall': 'mountain',
};

const _fire = [Color(0xFFFFF8D0), Color(0xFFFFDA62), Color(0xFFFF9C30), Color(0xFFE8521E), Color(0xFF9A2618)];
const _white = [Color(0xFFFFFFFF), Color(0xFFF6F4FF), Color(0xFFD8E0FF), Color(0xFFA8B8F4), Color(0xFF7080D0)];
const _water = [Color(0xFFF2FCFF), Color(0xFFAEE4FF), Color(0xFF5CB6F8), Color(0xFF2E7EDA), Color(0xFF1C50A0)];
const _ice = [Color(0xFFFFFFFF), Color(0xFFDAF7FF), Color(0xFF9CDEF8), Color(0xFF5CAAE2), Color(0xFF3A70BA)];
const _earth = [Color(0xFFF0DAAC), Color(0xFFC89C66), Color(0xFF966A40), Color(0xFF6A4832), Color(0xFF3E2C24)];
const _wind = [Color(0xFFF6FFF6), Color(0xFFC4FAD0), Color(0xFF88E4A6), Color(0xFF4CB87E), Color(0xFF2E8060)];
const _volt = [Color(0xFFFFFFFF), Color(0xFFFFFCC8), Color(0xFFFFE660), Color(0xFFB8A4FF), Color(0xFF7A6CEA)];
const _holy = [Color(0xFFFFFFFF), Color(0xFFFFFAC8), Color(0xFFB8F48A), Color(0xFF6CD070), Color(0xFF3E9A5A)];

class SpellFx {
  const SpellFx(this.c);
  final Canvas c;

  /// Сторона «пикселя».
  static const g = 3.0;

  static String of(String? spell, String anim) =>
      _bySpell[spell] ??
      switch (anim) {
        'fire' => 'fireball',
        'explosion' => 'explosion',
        'water' => 'waterball',
        'pillar' => 'wave',
        'ice' => 'icespear',
        'rock' => 'bullet',
        'spike' => 'spikes',
        'wind' => 'blade',
        'heal' => 'heal',
        _ => 'spark',
      };

  /// Сколько секунд живёт удар.
  static double life(String fx) => switch (fx) {
        'fireball' || 'waterball' || 'blade' || 'bullet' || 'spark' || 'gust' => 0.65,
        'heal' || 'mud' || 'icespear' || 'cannon' || 'lance' => 0.8,
        _ => 1.0,
      };

  /// Тяжёлые заклинания: экран вздрагивает.
  static bool heavy(String fx) => const {'sun', 'whiteflame', 'firestorm', 'lightning', 'storm', 'icefield', 'skystorm', 'bigcannon', 'mountain', 'hail', 'explosion', 'blades'}.contains(fx);

  static double r(int n, [int salt = 0]) {
    var x = (n * 73856093 ^ salt * 19349663 ^ 0x5bd1e995) & 0x7fffffff;
    x = ((x ^ (x >> 15)) * 0x45d9f3b) & 0x7fffffff;
    x = ((x ^ (x >> 13)) * 0x45d9f3b) & 0x7fffffff;
    return ((x ^ (x >> 15)) & 0xffff) / 65535.0;
  }

  double _s(double v) => (v / g).roundToDouble() * g;

  void box(double x, double y, double w, double h, Color col) {
    if (w <= 0 || h <= 0 || col.a <= 0.01) return;
    c.drawRect(Rect.fromLTWH(_s(x), _s(y), math.max(g, _s(w)), math.max(g, _s(h))), Paint()..color = col);
  }

  void dot(double x, double y, Color col, [double k = 1]) => box(x - g * k / 2, y - g * k / 2, g * k, g * k, col);

  void disc(double x, double y, double rad, Color col, {double sy = 1}) {
    if (rad < g / 2) return dot(x, y, col);
    final p = Paint()..color = col;
    for (var dy = -rad * sy; dy <= rad * sy; dy += g) {
      final k = dy / (rad * sy);
      final hw = _s(rad * math.sqrt(math.max(0, 1 - k * k)));
      if (hw <= 0) continue;
      c.drawRect(Rect.fromLTWH(_s(x) - hw, _s(y + dy), hw * 2, g), p);
    }
  }

  void ring(double x, double y, double rad, Color col, {double sy = 1, double from = 0, double sweep = math.pi * 2, double k = 1}) {
    final n = math.max(8, (rad * sweep / g).round());
    for (var i = 0; i < n; i++) {
      final a = from + sweep * i / n;
      dot(x + math.cos(a) * rad, y + math.sin(a) * rad * sy, col, k);
    }
  }

  void line(double x1, double y1, double x2, double y2, Color col, [double k = 1]) {
    final n = math.max(1, (math.max((x2 - x1).abs(), (y2 - y1).abs()) / g).round());
    for (var i = 0; i <= n; i++) {
      dot(x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n, col, k);
    }
  }

  /// Язык пламени: широкое основание, острый дрожащий кончик, внутри — светлее.
  void flame(double x, double base, double h, double w, double phase, List<Color> pal, [double a = 1]) {
    for (var y = 0.0; y < h; y += g) {
      final k = y / h;
      final bend = math.sin(phase * 9 + k * 5) * w * 0.22 * k;
      final ww = w * (1 - k) * (0.85 + 0.2 * math.sin(phase * 13 + k * 9)) * (k < 0.12 ? 0.8 : 1);
      box(x + bend - ww / 2, base - y - g, ww, g, pal[k > 0.72 ? 3 : 2].withValues(alpha: a));
      if (ww > g * 3 && k < 0.7) box(x + bend - ww * 0.28, base - y - g, ww * 0.56, g, pal[k < 0.38 ? 0 : 1].withValues(alpha: a));
    }
  }

  /// Осколок льда или камня, торчащий из земли.
  void spike(double x, double base, double h, double w, double lean, List<Color> pal, [double a = 1]) {
    for (var y = 0.0; y < h; y += g) {
      final k = y / h, ww = w * (1 - k);
      final xx = x + lean * k * h;
      box(xx - ww / 2, base - y - g, ww, g, pal[3].withValues(alpha: a));
      box(xx - ww / 2, base - y - g, ww * 0.45, g, pal[1].withValues(alpha: a));
      if (k > 0.8) box(xx - ww / 2, base - y - g, ww, g, pal[0].withValues(alpha: a));
    }
  }

  void rock(double x, double y, double s, double spin, [double a = 1]) {
    final q = (spin * 2).floor() % 4;
    box(x - s / 2, y - s / 2, s, s, _earth[3].withValues(alpha: a));
    box(x - s / 2 + g, y - s / 2 - g, s - g * 2, s + g * 2, _earth[3].withValues(alpha: a));
    box(x - s / 2 + g, y - s / 2 + g, s - g * 2, s - g * 2, _earth[2].withValues(alpha: a));
    final (dx, dy) = const [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)][q];
    box(x + dx * s * 0.2 - s * 0.16, y + dy * s * 0.2 - s * 0.16, s * 0.34, s * 0.34, _earth[1].withValues(alpha: a));
  }

  /// Ломаная молния с ветками.
  void bolt(double x, double top, double y, int seed, List<Color> pal, [double a = 1, double k = 1]) {
    var px = x + (r(seed, 1) - 0.5) * 40, py = top;
    const n = 7;
    for (var i = 1; i <= n; i++) {
      final nx = i == n ? x : x + (r(seed + i * 7, 2) - 0.5) * 46 * (1 - i / n * 0.6), ny = top + (y - top) * i / n;
      line(px, py, nx, ny, pal[3].withValues(alpha: 0.5 * a), 3 * k);
      line(px, py, nx, ny, pal[1].withValues(alpha: a), 1.6 * k);
      line(px, py, nx, ny, pal[0].withValues(alpha: a), k);
      if (i < n && r(seed + i, 3) > 0.45) {
        final s = r(seed + i, 4) > 0.5 ? 1 : -1;
        line(nx, ny, nx + s * (12 + 16 * r(seed + i, 5)), ny + 12 + 10 * r(seed + i, 6), pal[2].withValues(alpha: 0.8 * a), k);
      }
      (px, py) = (nx, ny);
    }
  }

  void _twister(double x, double feet, double h, double w, double t, List<Color> pal, double a) {
    for (var y = 0.0; y < h; y += g) {
      final k = y / h, rad = w * (0.18 + 0.82 * k) / 2;
      final off = math.sin(t * 7 + k * 6) * w * 0.10;
      box(x + off - rad, feet - y - g, rad * 2, g, pal[3].withValues(alpha: 0.20 * a));
      for (var i = 0; i < 3; i++) {
        final ph = t * 14 + k * 9 + i * 2.1;
        final xx = x + off + math.cos(ph) * rad;
        box(xx - g * (1.5 + 2 * k), feet - y - g, g * (3 + 4 * k), g, pal[math.sin(ph) > 0 ? (i == 0 ? 0 : 1) : 3].withValues(alpha: (math.sin(ph) > 0 ? 0.9 : 0.45) * a));
      }
    }
  }

  /// Взмах оружия: полумесяц с хвостом. Цвет — по школе меча; когти — три борозды.
  void slash(Offset at, double dir, double k, String kind) {
    final pal = switch (kind) {
      'tech:swordGod' => const [Color(0xFFFFFFFF), Color(0xFFFFE9A0), Color(0xFFFFB840), Color(0xFFE86A2A)],
      'tech:waterGod' => const [Color(0xFFFFFFFF), Color(0xFFB8E8FF), Color(0xFF5CB0F8), Color(0xFF2E6CD0)],
      'tech:northGod' => const [Color(0xFFFFFFFF), Color(0xFFE4C8FF), Color(0xFFA878F0), Color(0xFF6A3CC0)],
      'claw' => const [Color(0xFFFFFFFF), Color(0xFFFFD0C0), Color(0xFFF07A5A), Color(0xFFB03030)],
      _ => const [Color(0xFFFFFFFF), Color(0xFFFFF6D8), Color(0xFFE0D8C8), Color(0xFFA8A0A0)],
    };
    final a = k < 0.55 ? 1.0 : (1 - k) / 0.45;
    if (kind == 'claw') {
      for (var i = -1; i <= 1; i++) {
        final head = math.min(1.0, k * 2.2), tail = math.max(0.0, k * 2.2 - 0.9).clamp(0.0, 1.0);
        final x0 = at.dx + 20 + i * 11, y0 = at.dy - 26.0;
        line(x0 - 36 * tail, y0 + 50 * tail, x0 - 36 * head, y0 + 50 * head, pal[2].withValues(alpha: a), 2);
        line(x0 - 36 * tail, y0 + 50 * tail, x0 - 36 * head, y0 + 50 * head, pal[0].withValues(alpha: a), 1);
      }
      return;
    }
    // полумесяц разворачивается, хвост отстаёт
    final tech = kind.startsWith('tech:'), rad = tech ? 42.0 : 34.0;
    final head = dir - 1.7 + 3.4 * (1 - (1 - math.min(1.0, k * 1.8)) * (1 - math.min(1.0, k * 1.8)));
    final tail = dir - 1.7 + 3.4 * math.max(0.0, k * 1.5 - 0.5);
    final n = math.max(2, ((head - tail) * rad / g).round());
    for (var i = 0; i <= n; i++) {
      final u = i / n, ang = tail + (head - tail) * u;
      final thick = (tech ? 15.0 : 11.0) * math.sin(math.min(1.0, u * 1.15) * math.pi * 0.86) * (1 - k * 0.5);
      for (var d = 0.0; d <= thick; d += g) {
        final rr = rad - d, col = d < g ? pal[2] : d < thick * 0.55 ? pal[0] : pal[1];
        dot(at.dx - math.cos(dir) * 14 + math.cos(ang) * rr, at.dy - math.sin(dir) * 14 + math.sin(ang) * rr, col.withValues(alpha: a * (0.35 + 0.65 * u)));
      }
    }
    if (tech) {
      for (var i = 0; i < 9; i++) {
        final ang = dir - 1.4 + 2.8 * r(i, 1), v = 30 + 46 * k * (0.5 + r(i, 2));
        dot(at.dx + math.cos(ang) * v, at.dy + math.sin(ang) * v, pal[1 + i % 3].withValues(alpha: a), 1.2);
      }
    }
  }

  // ------------------------------------------------------------------ полёт: [t] 0..1

  void flight(String fx, Offset from, Offset to, double feet, double t) {
    Offset at(double k, [double arc = 12]) => Offset.lerp(from, to, k.clamp(0.0, 1.0))! + Offset(0, -math.sin(k.clamp(0.0, 1.0) * math.pi) * arc);
    final p = at(t);
    final dir = (to - from).direction;
    switch (fx) {
      case 'fireball' || 'explosion':
        final s = fx == 'explosion' ? 1.6 : 1.0;
        for (var i = 9; i >= 1; i--) {
          final q = at(t - i * 0.032);
          final w = math.sin(t * 40 + i * 1.7) * 3;
          disc(q.dx, q.dy + w, (10 - i) * 1.05 * s, _fire[i > 6 ? 4 : i > 3 ? 3 : 2].withValues(alpha: 0.9 - i * 0.075));
        }
        disc(p.dx, p.dy, 11 * s, _fire[2]);
        disc(p.dx, p.dy, 8 * s, _fire[1]);
        disc(p.dx - 2, p.dy - 2, 4 * s, _fire[0]);
      case 'lance':
        for (var i = 0; i < 16; i++) {
          final q = at(t - i * 0.016, 0);
          final hw = i < 4 ? i * 1.4 + 1 : 6.0 - (i - 4) * 0.35;
          box(q.dx - g, q.dy - hw, g * 2, hw * 2, _fire[i < 3 ? 0 : i < 8 ? 1 : 2].withValues(alpha: 1 - i * 0.05));
          if (i.isEven) dot(q.dx, q.dy + (r(i, (t * 30).floor()) - 0.5) * 22, _fire[3].withValues(alpha: 0.8));
        }
      case 'sun' || 'whiteflame':
        // солнце собирается над целью и падает
        final pal = fx == 'sun' ? _fire : _white;
        final grow = (t / 0.6).clamp(0.0, 1.0), fall = ((t - 0.6) / 0.4).clamp(0.0, 1.0);
        final y = to.dy - 96 + 90 * fall * fall, rad = 8 + 22 * grow;
        for (var i = 0; i < 12; i++) {
          final a = i * math.pi / 6 + t * 5, rr = rad + 10 + 6 * math.sin(t * 20 + i);
          line(to.dx + math.cos(a) * rad, y + math.sin(a) * rad, to.dx + math.cos(a) * rr, y + math.sin(a) * rr, pal[2].withValues(alpha: 0.9));
        }
        disc(to.dx, y, rad + 4, pal[3].withValues(alpha: 0.7));
        disc(to.dx, y, rad, pal[2]);
        disc(to.dx, y, rad * 0.78, pal[1]);
        disc(to.dx - rad * 0.15, y - rad * 0.15, rad * 0.45, pal[0]);
      case 'firewall' || 'firestorm':
        // огонь бежит по земле к цели
        for (var i = 0; i < 9; i++) {
          final k = t - i * 0.07;
          if (k <= 0) continue;
          final q = Offset.lerp(Offset(from.dx, feet), Offset(to.dx, feet), k.clamp(0.0, 1.0))!;
          flame(q.dx, q.dy, 22.0 - i * 1.6, 13, t * 3 + i, _fire, 1 - i * 0.09);
        }
      case 'waterball':
        for (var i = 6; i >= 1; i--) {
          final q = at(t - i * 0.04);
          disc(q.dx, q.dy + math.sin(t * 20 + i) * 3, 6.5 - i * 0.8, _water[2].withValues(alpha: 0.75 - i * 0.1));
        }
        final wob = 1 + 0.14 * math.sin(t * 26);
        disc(p.dx, p.dy, 11 * wob, _water[3], sy: 1 / wob);
        disc(p.dx, p.dy, 8.5 * wob, _water[2], sy: 1 / wob);
        disc(p.dx - 3, p.dy - 3, 3.4, _water[0]);
      case 'icespear' || 'icefield':
        for (var j = 0; j < (fx == 'icefield' ? 3 : 1); j++) {
          final q = at(t - j * 0.12, 6.0 + j * 16) + Offset(0, (j - (fx == 'icefield' ? 1 : 0)) * 15.0);
          for (var i = -8; i <= 8; i++) {
            final hw = (i < 0 ? (8 + i) * 0.9 : (8 - i) * 0.55) + 1;
            final o = q - Offset.fromDirection(dir, i * g * 0.9);
            box(o.dx - g / 2, o.dy - hw, g, hw * 2, _ice[i < -4 ? 0 : i < 2 ? 1 : 2]);
          }
          for (var i = 1; i < 6; i++) {
            final o = at(t - j * 0.12 - i * 0.04, 6);
            dot(o.dx, o.dy + (r(i + j * 9, (t * 24).floor()) - 0.5) * 18, _ice[0].withValues(alpha: 0.9 - i * 0.14));
          }
        }
      case 'wave':
        // волна встаёт и катится к цели
        final x = from.dx + (to.dx - from.dx) * t, h = 16 + 40 * math.sin(t * math.pi * 0.62);
        final s = to.dx < from.dx ? -1.0 : 1.0;
        for (var i = 0; i < 16; i++) {
          final k = i / 15, hh = h * (1 - k) * (0.9 + 0.1 * math.sin(t * 20 + i));
          box(x - s * i * g * 1.7 - g, feet - hh, g * 2, hh, _water[k < 0.25 ? 2 : 3].withValues(alpha: 0.92 - k * 0.4));
          if (k < 0.5) box(x - s * i * g * 1.7 - g, feet - hh - g, g * 2, g * 2, _water[0]);
        }
        for (var i = 0; i < 8; i++) {
          dot(x + s * (4 + 12 * r(i, 1)), feet - h * (0.6 + 0.6 * r(i, (t * 18).floor())), _water[0]);
        }
      case 'storm' || 'lightning' || 'skystorm':
        // туча над целью
        final k = (t / 0.7).clamp(0.0, 1.0), y = to.dy - 92;
        for (var i = 0; i < 9; i++) {
          final a = i * 0.7, rr = (10 + 8 * r(i, 1)) * k;
          disc(to.dx + math.cos(a * 2.3) * 34 * k, y + math.sin(a * 3.1) * 7, rr, Color.lerp(const Color(0xFF2A2C48), const Color(0xFF5A5E88), r(i, 2))!.withValues(alpha: 0.92));
        }
        if (fx != 'skystorm' && math.sin(t * 60) > 0.75) disc(to.dx, y, 16, _volt[1].withValues(alpha: 0.5));
        if (fx == 'skystorm') ring(to.dx, y, 40 * k, _wind[0].withValues(alpha: 0.8), sy: 0.3, from: t * 12, sweep: 4.4);
        if (t > 0.45) {
          for (var i = 0; i < 14; i++) {
            final yy = y + 10 + ((t * 320 + i * 37) % 100);
            box(to.dx - 38 + i * 5.6, yy, g, g * 3, _water[1].withValues(alpha: 0.6));
          }
        }
      case 'blade' || 'blades' || 'rend':
        final n = fx == 'blades' ? 3 : 1, big = fx == 'rend' ? 1.7 : 1.0;
        for (var j = 0; j < n; j++) {
          final q = at(t - j * 0.14, 0) + Offset(0, (j - (n - 1) / 2) * 18);
          if (t - j * 0.14 <= 0) continue;
          for (final (rr, col, k) in [(15.0 * big, _wind[2], 1.6), (13.0 * big, _wind[0], 1.0), (17.0 * big, _wind[3].withValues(alpha: 0.5), 1.0)]) {
            ring(q.dx, q.dy, rr, col, from: dir - 1.15, sweep: 2.3, k: k);
          }
          for (var i = 1; i < 5; i++) {
            final o = at(t - j * 0.14 - i * 0.05, 0);
            box(o.dx, q.dy + (r(i + j * 5, 7) - 0.5) * 26 * big, g * 4, g, _wind[1].withValues(alpha: 0.7 - i * 0.14));
          }
        }
      case 'gust' || 'tornado':
        for (var i = 0; i < 9; i++) {
          final q = at(t - i * 0.035 - 0.02 * r(i, 1), 8);
          ring(q.dx, q.dy + (r(i, 2) - 0.5) * 46, 6 + 7 * r(i, 3), _wind[i % 3].withValues(alpha: 0.85), from: t * 16 + i, sweep: 3.6);
        }
      case 'cannon' || 'bigcannon':
        // каменная пушка: пуля крутится и рвёт воздух
        final s = fx == 'bigcannon' ? 1.7 : 1.0, q = at(t < 0.35 ? 0 : (t - 0.35) / 0.65, 0);
        if (t < 0.35) {
          final k = t / 0.35, o = from + Offset.fromDirection(dir, 20);
          for (var i = 0; i < 12; i++) {
            final a = i * math.pi / 6 + t * 9, rr = (1 - k) * 30 * s;
            dot(o.dx + math.cos(a) * rr, o.dy + math.sin(a) * rr, _earth[i % 3], s);
          }
          rock(o.dx, o.dy, (6 + 9 * k) * s, t * 20);
        } else {
          for (var i = 1; i < 12; i++) {
            final o = q - Offset.fromDirection(dir, i * 9.0);
            box(o.dx - 4, o.dy - (7 - i * 0.5) * s, 8, math.max(g, (14 - i) * s), const Color(0xFFFFFFFF).withValues(alpha: 0.42 - i * 0.033));
          }
          for (var i = 0; i < 3; i++) {
            ring(q.dx - math.cos(dir) * (10 + i * 16), q.dy, (9 + i * 5) * s, const Color(0xFFFFF4E0).withValues(alpha: 0.6 - i * 0.16), sy: 1.4, from: math.pi * 0.5, sweep: math.pi);
          }
          rock(q.dx, q.dy, 15 * s, t * 30);
        }
      case 'hail' || 'mountain':
        // тень на земле растёт, камень падает
        final big = fx == 'mountain';
        disc(to.dx, feet, (big ? 46 : 26) * t, const Color(0xFF000000).withValues(alpha: 0.35), sy: 0.26);
        if (big) {
          final y = to.dy - 190 + 170 * t * t;
          for (final (dx, dy, s) in const [(0.0, 0.0, 54.0), (-24.0, 9.0, 33.0), (26.0, 7.0, 36.0), (-7.0, -23.0, 33.0), (15.0, -18.0, 27.0)]) {
            rock(to.dx + dx, y + dy, s, dx + 40);
          }
        } else {
          for (var i = 0; i < 6; i++) {
            final k = (t * 1.3 - i * 0.12).clamp(0.0, 1.0);
            if (k <= 0) continue;
            rock(to.dx - 32 + i * 13, to.dy - 130 + (feet - to.dy + 118) * k * k, 9 + 6 * r(i, 1), t * 16 + i);
          }
        }
      case 'mud':
        for (var i = 0; i < 10; i++) {
          final k = t - i * 0.05;
          if (k <= 0) continue;
          final q = Offset.lerp(Offset(from.dx, feet), Offset(to.dx, feet), k)!;
          disc(q.dx, q.dy, 8.0 - i * 0.4, _earth[i.isEven ? 3 : 4].withValues(alpha: 0.9), sy: 0.4);
        }
      case 'spikes':
        for (var i = 0; i < 7; i++) {
          final k = (t * 1.5 - i * 0.16).clamp(0.0, 1.0);
          if (k <= 0) continue;
          final q = Offset.lerp(Offset(from.dx, feet), Offset(to.dx, feet), (i + 1) / 8)!;
          spike(q.dx, q.dy, 26 * math.sin(k * math.pi * 0.7), 10, 0.2, _earth);
        }
      case 'bullet':
        final q = at(t, 34);
        for (var i = 1; i < 5; i++) {
          final o = at(t - i * 0.045, 34);
          dot(o.dx, o.dy, _earth[1].withValues(alpha: 0.8 - i * 0.16), 1.6);
        }
        rock(q.dx, q.dy, 13, t * 22);
      default:
        disc(p.dx, p.dy, 6, _volt[2]);
        disc(p.dx, p.dy, 3.4, _volt[0]);
        for (var i = 0; i < 4; i++) {
          final a = r(i, (t * 30).floor()) * math.pi * 2;
          line(p.dx, p.dy, p.dx + math.cos(a) * 13, p.dy + math.sin(a) * 13, _volt[1]);
        }
    }
  }

  // ------------------------------------------------------------------ удар: [t] — секунды

  void burst(String fx, Offset at, double feet, double t) {
    final k = (t / life(fx)).clamp(0.0, 1.0), a = 1 - k;
    final x = at.dx, y = at.dy;
    double out(double v) => 1 - (1 - v) * (1 - v); // быстро, потом медленно
    void debris(int n, List<Color> pal, double reach, {double up = 40, double size = 1.4}) {
      for (var i = 0; i < n; i++) {
        final ang = i / n * math.pi * 2 + r(i, 1), v = reach * (0.5 + 0.5 * r(i, 2));
        dot(x + math.cos(ang) * v * out(k), y + math.sin(ang) * v * 0.6 * out(k) - math.sin(k * math.pi) * up * r(i, 3) + 30 * k * k, pal[i % 3].withValues(alpha: math.min(1, a * 1.8)), size * (0.7 + r(i, 4)));
      }
    }

    switch (fx) {
      case 'fireball' || 'lance' || 'explosion' || 'sun':
        final s = switch (fx) { 'sun' => 2.3, 'explosion' => 1.7, 'lance' => 1.2, _ => 1.0 };
        // клубы: белое ядро → огонь → дым
        for (var i = 0; i < (8 * s).round(); i++) {
          final ang = i * 2.4 + 0.3, d = out(k) * (14 + 16 * r(i, 1)) * s;
          final rad = (13 - 7 * k) * s * (0.6 + 0.5 * r(i, 2));
          final col = k < 0.18 ? _fire[0] : k < 0.38 ? _fire[1] : k < 0.58 ? _fire[2] : k < 0.72 ? _fire[3] : const Color(0xFF4A3C44);
          disc(x + math.cos(ang) * d, y + math.sin(ang) * d * 0.8 - 14 * k * s, rad, col.withValues(alpha: k < 0.7 ? 1 : a * 3));
        }
        ring(x, y, out(k) * 46 * s, _fire[1].withValues(alpha: a * 0.9), k: a > 0.5 ? 1.6 : 1);
        if (s > 1.5) ring(x, feet, out(k) * 80 * (s / 2), _fire[2].withValues(alpha: a), sy: 0.3, k: 2);
        debris((10 * s).round(), _fire, 52 * s);
      case 'firewall':
        final h = math.sin(math.min(1.0, k * 2.2) * math.pi / 2) * (1 - math.max(0, (k - 0.7) / 0.3)) * 74;
        for (var i = 0; i < 6; i++) {
          flame(x - 32 + i * 13, feet, h * (0.65 + 0.4 * r(i, 1)), 19, t * 2.4 + i, _fire);
        }
        debris(10, _fire, 34, up: 70, size: 1);
      case 'firestorm':
        _twister(x, feet, 118 * math.min(1, k * 4), 62, t * 1.4, _fire, k > 0.75 ? a * 4 : 1);
        for (var i = 0; i < 4; i++) {
          flame(x - 30 + i * 20, feet, 30 * math.min(1, a * 3), 16, t * 3 + i, _fire);
        }
        debris(14, _fire, 70, up: 60);
      case 'whiteflame':
        final w = 46 * math.sin(math.min(1.0, k * 1.5 + 0.1) * math.pi).clamp(0.0, 1.0);
        for (final (kk, i) in const [(1.6, 3), (1.0, 2), (0.66, 1), (0.32, 0)]) {
          box(x - w * kk / 2, feet - 190, w * kk, 190, _white[i].withValues(alpha: i == 3 ? 0.35 : 0.85));
        }
        ring(x, feet, out(k) * 74, _white[0].withValues(alpha: a), sy: 0.3, k: 2);
        for (var i = 0; i < 18; i++) {
          dot(x + (r(i, 1) - 0.5) * 80, feet - (r(i, 2) + k * 1.4) % 1.0 * 150, _white[i % 3].withValues(alpha: a * 1.4 > 1 ? 1 : a * 1.4));
        }
      case 'waterball' || 'wave':
        final s = fx == 'wave' ? 1.6 : 1.0;
        // корона брызг и круги на земле
        for (var i = 0; i < 9; i++) {
          final u = (i - 4) / 4, h = math.sin(math.min(1.0, k * 1.5) * math.pi) * (34 - 14 * u.abs()) * s;
          box(x + u * 24 * s * (0.6 + 0.6 * k) - g, feet - h, g * 2 * s, h, _water[i.isEven ? 2 : 3].withValues(alpha: 0.9));
          dot(x + u * 34 * s * (0.6 + 0.7 * k), feet - h - 8 * s + 20 * k * k, _water[0], 1.4);
        }
        ring(x, feet, out(k) * 44 * s, _water[1].withValues(alpha: a), sy: 0.3, k: 1.4);
        ring(x, feet, out(k) * 28 * s, _water[0].withValues(alpha: a), sy: 0.3);
        debris((9 * s).round(), _water, 40 * s, up: 54);
      case 'icespear' || 'icefield':
        final big = fx == 'icefield', n = big ? 11 : 5;
        for (var i = 0; i < n; i++) {
          final u = n == 1 ? 0.0 : (i / (n - 1) - 0.5) * 2;
          final pop = ((k * 6) - (u.abs() * 1.2)).clamp(0.0, 1.0);
          final h = (big ? 72.0 : 40.0) * (1 - u.abs() * 0.55) * (0.7 + 0.4 * r(i, 1)) * out(pop);
          final fade = k > 0.72 ? a / 0.28 : 1.0;
          spike(x + u * (big ? 54 : 24), feet + 2 * r(i, 2), h, big ? 17 : 12, u * 0.35, _ice, fade);
        }
        ring(x, feet, out(k) * (big ? 96 : 40), _ice[0].withValues(alpha: a), sy: 0.3, k: big ? 2 : 1);
        for (var i = 0; i < (big ? 26 : 10); i++) {
          dot(x + (r(i, 3) - 0.5) * (big ? 130 : 64), y + 10 - (r(i, 4) + k) % 1.0 * 70, _ice[i % 2].withValues(alpha: a));
        }
      case 'storm' || 'lightning':
        final big = fx == 'lightning';
        for (var i = 0; i < 9; i++) {
          disc(x + math.cos(i * 1.61) * 34, y - 92 + math.sin(i * 2.17) * 7, 10 + 8 * r(i, 1), Color.lerp(const Color(0xFF2A2C48), const Color(0xFF6A6E9A), r(i, 2))!.withValues(alpha: 0.92 * math.min(1, a * 2.2)));
        }
        final flash = (t * 11).floor();
        if (k < 0.62 && flash.isEven) {
          bolt(x, y - 88, feet, flash * 13 + 5, _volt, 1, big ? 2 : 1.2);
          if (big) {
            bolt(x - 16, y - 88, feet, flash * 17 + 3, _volt, 0.8);
            bolt(x + 18, y - 88, feet, flash * 19 + 1, _volt, 0.8);
          }
          disc(x, feet - 4, big ? 26 : 16, _volt[0].withValues(alpha: 0.8), sy: 0.6);
        }
        ring(x, feet, out(k) * (big ? 78 : 48), _volt[2].withValues(alpha: a), sy: 0.3, k: big ? 2 : 1.3);
        for (var i = 0; i < 8; i++) {
          final aa = r(i, flash) * math.pi * 2, rr = 14 + 26 * r(i, flash + 1);
          line(x + math.cos(aa) * 8, y + math.sin(aa) * 10, x + math.cos(aa) * rr, y + math.sin(aa) * rr, _volt[i % 3].withValues(alpha: a));
        }
      case 'tornado' || 'skystorm':
        final big = fx == 'skystorm';
        _twister(x, feet, (big ? 150 : 108) * math.min(1, k * 4), big ? 92 : 64, t, _wind, k > 0.72 ? a / 0.28 : 1);
        ring(x, feet, 30 + 18 * math.sin(t * 9), _wind[1].withValues(alpha: a), sy: 0.3, from: t * 10, sweep: 4.4, k: 1.4);
        debris(12, _earth, big ? 74 : 54, up: 64, size: 1.1);
        if (big && (t * 12).floor() % 3 == 0) bolt(x + 24, y - 110, feet, (t * 12).floor(), _volt, 0.9);
      case 'blade' || 'blades' || 'rend' || 'gust':
        final n = switch (fx) { 'blades' => 5, 'rend' => 1, 'gust' => 0, _ => 2 };
        for (var i = 0; i < n; i++) {
          final kk = ((k * 1.7) - i * 0.12).clamp(0.0, 1.0);
          if (kk <= 0 || kk >= 1) continue;
          final ang = fx == 'rend' ? 1.2 : (i.isEven ? 0.7 : -0.8) + i * 0.33, len = fx == 'rend' ? 96.0 : 34.0;
          final d = Offset(math.cos(ang), math.sin(ang)), head = Offset(x, y) + d * (len * (kk * 2 - 1));
          final tail = Offset(x, y) + d * (len * (math.max(0.0, kk - 0.45) * 2 - 1));
          line(tail.dx, tail.dy, head.dx, head.dy, _wind[2].withValues(alpha: 0.9), fx == 'rend' ? 3 : 1.8);
          line(tail.dx, tail.dy, head.dx, head.dy, _wind[0], fx == 'rend' ? 1.6 : 1);
        }
        for (var i = 0; i < 3; i++) {
          ring(x, y, 14 + i * 10 + 14 * k, _wind[i].withValues(alpha: a * 0.9), from: k * 11 + i * 2.1, sweep: 2.2, k: 1.3);
        }
        debris(8, _wind, 48, up: 20, size: 1);
      case 'bullet' || 'cannon' || 'bigcannon' || 'hail' || 'mountain':
        final s = switch (fx) { 'mountain' => 2.4, 'bigcannon' => 2.0, 'hail' => 1.5, 'cannon' => 1.3, _ => 1.0 };
        // осколки разлетаются, пыль стелется по земле
        for (var i = 0; i < (8 * s).round(); i++) {
          final u = (i / (8 * s - 1) - 0.5) * 2;
          disc(x + u * 48 * s * out(k), feet - 5 * r(i, 1) - 7 * k, (9 - 5 * k) * (0.6 + 0.3 * s) * (0.6 + 0.5 * r(i, 2)), const Color(0xFFD8C4A0).withValues(alpha: 0.75 * a), sy: 0.7);
        }
        for (var i = 0; i < (7 * s).round(); i++) {
          final ang = -math.pi * (0.1 + 0.8 * r(i, 3)), v = (36 + 40 * r(i, 4)) * s;
          rock(x + math.cos(ang) * v * k * 1.3, y + math.sin(ang) * v * k * 1.6 + 110 * k * k, (5 + 5 * r(i, 5)) * (0.7 + 0.3 * s), k * 18 + i, math.min(1, a * 2));
        }
        if (k < 0.25) disc(x, y, 20 * s * (1 - k * 3), _earth[0].withValues(alpha: 0.9));
        if (s >= 1.5) {
          ring(x, feet, out(k) * 58 * s * 0.8, _earth[0].withValues(alpha: a), sy: 0.3, k: 2);
          for (var i = 0; i < 6; i++) {
            final u = (i - 2.5) * 13 * s * 0.6;
            line(x + u * 0.3, feet, x + u, feet + 5 + 5 * r(i, 6), _earth[4].withValues(alpha: a));
          }
        }
      case 'spikes':
        for (var i = 0; i < 5; i++) {
          final u = i / 4 - 0.5, h = out((k * 5 - i * 0.25).clamp(0.0, 1.0)) * (52 - 44 * u.abs());
          spike(x + u * 56, feet, h, 15, u * 0.4, _earth, k > 0.7 ? a / 0.3 : 1);
        }
        debris(10, _earth, 46);
      case 'mud':
        disc(x, feet, 44 * out(math.min(1, k * 2)), _earth[4].withValues(alpha: 0.9 * math.min(1, a * 2.5)), sy: 0.28);
        disc(x, feet - 1, 36 * out(math.min(1, k * 2)), _earth[3].withValues(alpha: 0.9 * math.min(1, a * 2.5)), sy: 0.26);
        for (var i = 0; i < 9; i++) {
          final kk = (k * 2 + r(i, 1)) % 1.0;
          disc(x + (r(i, 2) - 0.5) * 66, feet - 3 - 9 * math.sin(kk * math.pi), 4.5 * math.sin(kk * math.pi), _earth[i % 2 + 1].withValues(alpha: a));
        }
      case 'heal':
        // столб мягкого света, крестики поднимаются
        final w = 34 * math.sin(math.min(1.0, k * 1.3 + 0.1) * math.pi).clamp(0.0, 1.0);
        box(x - w * 0.75, feet - 104, w * 1.5, 104, _holy[2].withValues(alpha: 0.14));
        box(x - w / 2, feet - 104, w, 104, _holy[1].withValues(alpha: 0.20));
        ring(x, feet, 14 + 24 * out(k), _holy[1].withValues(alpha: a), sy: 0.3, k: 1.4);
        ring(x, feet, 8 + 14 * out(k), _holy[2].withValues(alpha: a), sy: 0.3);
        for (var i = 0; i < 9; i++) {
          final kk = (k * 1.25 - r(i, 1) * 0.3).clamp(0.0, 1.0);
          if (kk <= 0) continue;
          final px = x + (r(i, 2) - 0.5) * 52 + math.sin(t * 5 + i) * 4, py = feet - 6 - kk * (62 + 26 * r(i, 3));
          final col = _holy[i % 3].withValues(alpha: math.min(1, (1 - kk) * 2.4));
          box(px - g * 1.5, py - g / 2, g * 3, g, col);
          box(px - g / 2, py - g * 1.5, g, g * 3, col);
        }
      default:
        final n = (t * 24).floor();
        for (var i = 0; i < 7; i++) {
          final aa = r(i, n) * math.pi * 2, rr = 16 + 20 * r(i, n + 1);
          line(x, y, x + math.cos(aa) * rr, y + math.sin(aa) * rr, _volt[i % 3].withValues(alpha: a));
        }
        ring(x, y, out(k) * 30, _volt[2].withValues(alpha: a));
    }
  }
}
