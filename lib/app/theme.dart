/// Оформление: тёмное фэнтези, золото и ночное небо.
library;

import 'package:flutter/material.dart';

import '../core/items.dart';
import '../core/looks.dart';
import '../game/atlas.dart';

export '../game/atlas.dart' show Atlas;

class Pal {
  static const bg = Color(0xFF0E1220);
  static const panel = Color(0xF0141A2E);
  static const panel2 = Color(0xFF1C2440);
  static const gold = Color(0xFFD8B25A);
  static const goldDim = Color(0xFF8A7038);
  static const text = Color(0xFFEDE6D6);
  static const dim = Color(0xFF9AA0B4);
  static const hp = Color(0xFFD0504A);
  static const mp = Color(0xFF4A8AD8);
  static const xp = Color(0xFF7AC85A);
  static const danger = Color(0xFFE0605A);
  static const good = Color(0xFF8AD07A);
}

/// Пиксельный шрифт заголовков, имён и кнопок (tools/build_font.py). Длинные тексты — обычным, так легче читать.
const String pixelFont = 'Twin Pixel';

ThemeData buildTheme() {
  final base = ThemeData.dark(useMaterial3: true);
  return base.copyWith(
    scaffoldBackgroundColor: Pal.bg,
    colorScheme: base.colorScheme.copyWith(primary: Pal.gold, secondary: Pal.gold, surface: Pal.panel2),
    textTheme: base.textTheme.apply(bodyColor: Pal.text, displayColor: Pal.text),
    elevatedButtonTheme: ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: Pal.panel2,
        foregroundColor: Pal.text,
        side: const BorderSide(color: Pal.goldDim),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        textStyle: const TextStyle(fontFamily: pixelFont, fontSize: 15),
      ),
    ),
  );
}

/// Плавное появление окна: прозрачность и лёгкий подъём.
class Appear extends StatelessWidget {
  const Appear({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        builder: (context, v, child) =>
            Opacity(opacity: v, child: Transform.translate(offset: Offset(0, (1 - v) * 16), child: child)),
        child: child,
      );
}

/// Панель интерфейса. С обычной золотой рамкой — пиксельная рамка из ui_frame.png.
BoxDecoration panelBox({Color? color, double radius = 8, Color border = Pal.goldDim}) {
  final pixel = border == Pal.goldDim;
  return BoxDecoration(
    color: color ?? Pal.panel,
    borderRadius: BorderRadius.circular(pixel ? 3 : radius),
    border: pixel ? null : Border.all(color: border, width: 1.5),
    image: pixel
        ? const DecorationImage(
            image: AssetImage('assets/images/ui_frame.png'),
            centerSlice: Rect.fromLTRB(4, 4, 12, 12),
            filterQuality: FilterQuality.none,
          )
        : null,
    boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10)],
  );
}

/// Картинки спрайтов для интерфейса (портреты, бой, иконки) — тот же атлас, что у мира.
typedef SpriteSheets = Atlas;

/// Рисует спрайт из атласа, увеличенный без размытия, вписанным в квадрат size×size (низ по низу).
/// sprite: 'hero', 'char:bandit', 'mob:wolf', 'boss:boss_slime', 'face:hero', 'icon:herb'.
/// frame для персонажей: направление*4 + шаг (вниз 0, влево 4, вправо 8, вверх 12), удар 16+направление.
/// Выбор причёски героя: шесть портретов.
class LookPicker extends StatelessWidget {
  const LookPicker({super.key, required this.sheets, required this.value, required this.onPick});
  final SpriteSheets sheets;
  final int value;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) => Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (var i = 0; i < heroLooks.length; i++)
            GestureDetector(
              onTap: () => onPick(i),
              child: Container(
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(border: Border.all(color: i == value ? Pal.gold : const Color(0xFF3A4060), width: 2)),
                child: SpriteView(sheets: sheets, sprite: i == 0 ? 'face:hero_0' : 'face:hero_$i', size: 76),
              ),
            ),
        ],
      );
}

class SpriteView extends StatelessWidget {
  const SpriteView({
    super.key,
    required this.sheets,
    required this.sprite,
    this.size = 64,
    this.frame = 0,
    this.flip = false,
    this.dim = false,
    this.tint,
  });

  final SpriteSheets sheets;
  final String sprite;
  final double size;
  final int frame;
  final bool flip;
  final bool dim;
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _SpritePainter(sheets, sprite, frame, flip, dim, tint)),
    );
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.atlas, this.sprite, this.frame, this.flip, this.dim, this.tint);
  final Atlas atlas;
  final String sprite;
  final int frame;
  final bool flip;
  final bool dim;
  final Color? tint;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    if (dim) paint.colorFilter = const ColorFilter.mode(Color(0xAA000000), BlendMode.srcATop);
    if (tint != null) paint.colorFilter = ColorFilter.mode(tint!, BlendMode.srcATop);
    final nat = atlas.naturalSize(sprite);
    // целый масштаб, если спрайт меньше места; иначе — уменьшаем как есть
    final fit = size.shortestSide / nat.longestSide;
    final k = fit >= 1 ? fit.floorToDouble() : fit;
    final w = nat.width * k, h = nat.height * k;
    final dst = Rect.fromLTWH((size.width - w) / 2, size.height - h, w, h);
    atlas.draw(canvas, sprite, dst, frame: frame, flip: flip, paint: paint);
  }

  @override
  bool shouldRepaint(covariant _SpritePainter old) =>
      old.sprite != sprite || old.frame != frame || old.flip != flip || old.dim != dim || old.tint != tint;
}

/// Иконка предмета в рамке цвета редкости.
class ItemIcon extends StatelessWidget {
  const ItemIcon({super.key, required this.sheets, required this.item, this.size = 34});
  final SpriteSheets sheets;
  final ItemDef item;
  final double size;

  @override
  Widget build(BuildContext context) {
    final c = Color(item.rarity.color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: const Color(0xFF10141F),
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: item.rarity == Rarity.common ? const Color(0xFF3A4058) : c, width: 1.5),
      ),
      alignment: Alignment.center,
      child: SpriteView(sheets: sheets, sprite: 'icon:i_${item.id}', size: size - 6),
    );
  }
}

/// Иконка предмета/заклинания 24×24 из icons.png.
class IconView extends StatelessWidget {
  const IconView({super.key, required this.sheets, required this.icon, this.size = 24, this.dim = false});
  final SpriteSheets sheets;
  final String icon;
  final double size;
  final bool dim;

  @override
  Widget build(BuildContext context) =>
      SpriteView(sheets: sheets, sprite: 'icon:$icon', size: size, dim: dim);
}

class Bar extends StatelessWidget {
  const Bar({super.key, required this.value, required this.max, required this.color, this.height = 7, this.label});
  final int value;
  final int max;
  final Color color;
  final double height;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final f = max <= 0 ? 0.0 : (value / max).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null)
          Text('$label $value/$max', style: const TextStyle(fontSize: 11, color: Pal.dim, height: 1.1)),
        Container(
          height: height,
          width: double.infinity, // дорожка видна целиком, даже когда полоска пуста
          decoration: BoxDecoration(color: const Color(0xFF262C42), borderRadius: BorderRadius.circular(3)),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: f,
            child: Container(decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          ),
        ),
      ],
    );
  }
}

class GoldButton extends StatefulWidget {
  const GoldButton(this.text, {super.key, this.onTap, this.icon, this.dense = false});
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dense;

  @override
  State<GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<GoldButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final text = widget.text, onTap = widget.onTap, icon = widget.icon, dense = widget.dense;
    final enabled = onTap != null;
    return Listener(
      onPointerDown: enabled ? (_) => setState(() => _down = true) : null,
      onPointerUp: (_) => setState(() => _down = false),
      onPointerCancel: (_) => setState(() => _down = false),
      child: AnimatedScale(
        scale: _down ? 0.94 : 1,
        duration: const Duration(milliseconds: 90),
        child: _body(context, text, onTap, icon, dense, enabled),
      ),
    );
  }

  Widget _body(BuildContext context, String text, VoidCallback? onTap, IconData? icon, bool dense, bool enabled) {
    return Material(
      color: enabled ? Pal.panel2 : const Color(0xFF141826),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: dense ? 10 : 16, vertical: dense ? 7 : 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: enabled ? Pal.goldDim : const Color(0xFF2A3048)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: dense ? 16 : 18, color: enabled ? Pal.gold : Pal.dim), const SizedBox(width: 8)],
              Flexible(
                child: Text(text,
                    style: TextStyle(fontFamily: pixelFont, color: enabled ? Pal.text : Pal.dim, fontSize: dense ? 13 : 15, height: 1.2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Номер перемены: растёт, когда значение стало другим. Ключ для AnimatedSwitcher: если что-то быстро сменилось
/// туда и обратно, у старой и новой картинки были бы одинаковые ключи — и одна зависла бы на экране.
class Turn {
  Object? _last;
  int _n = 0;
  ValueKey<int> key(Object? value) {
    if (value != _last) {
      _last = value;
      _n++;
    }
    return ValueKey(_n);
  }
}
