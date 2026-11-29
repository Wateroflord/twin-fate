/// Оформление: тёмное фэнтези, золото и ночное небо.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';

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
      ),
    ),
  );
}

BoxDecoration panelBox({Color? color, double radius = 8, Color border = Pal.goldDim}) => BoxDecoration(
      color: color ?? Pal.panel,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: border, width: 1.5),
      boxShadow: const [BoxShadow(color: Color(0x88000000), blurRadius: 10)],
    );

/// Картинки спрайтов для интерфейса (портреты, бой).
class SpriteSheets {
  SpriteSheets(this.chars, this.mobs, this.charRows, this.mobRows);
  final ui.Image chars;
  final ui.Image mobs;
  final Map<String, int> charRows;
  final Map<String, int> mobRows;
}

/// Рисует один кадр 16x16 из листа, увеличенный без размытия.
class SpriteView extends StatelessWidget {
  const SpriteView({
    super.key,
    required this.sheets,
    required this.sprite,
    this.size = 64,
    this.frame = 0,
    this.flip = false,
    this.dim = false,
  });

  final SpriteSheets sheets;

  /// 'hero', 'char:bandit' или 'mob:wolf'.
  final String sprite;
  final double size;
  final int frame;
  final bool flip;
  final bool dim;

  @override
  Widget build(BuildContext context) {
    final isMob = sprite.startsWith('mob:');
    final name = sprite.replaceFirst('mob:', '').replaceFirst('char:', '');
    final row = isMob ? (sheets.mobRows[name] ?? 0) : (sheets.charRows[name] ?? 0);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SpritePainter(isMob ? sheets.mobs : sheets.chars, row, frame, flip, dim),
      ),
    );
  }
}

class _SpritePainter extends CustomPainter {
  _SpritePainter(this.img, this.row, this.frame, this.flip, this.dim);
  final ui.Image img;
  final int row;
  final int frame;
  final bool flip;
  final bool dim;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    if (dim) paint.colorFilter = const ColorFilter.mode(Color(0xAA000000), BlendMode.srcATop);
    final src = Rect.fromLTWH(frame * 16.0, row * 16.0, 16, 16);
    if (flip) {
      canvas.save();
      canvas.translate(size.width, 0);
      canvas.scale(-1, 1);
    }
    canvas.drawImageRect(img, src, Offset.zero & size, paint);
    if (flip) canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SpritePainter old) =>
      old.row != row || old.frame != frame || old.flip != flip || old.dim != dim || old.img != img;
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
          decoration: BoxDecoration(color: const Color(0xFF0A0D18), borderRadius: BorderRadius.circular(3)),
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

class GoldButton extends StatelessWidget {
  const GoldButton(this.text, {super.key, this.onTap, this.icon, this.dense = false});
  final String text;
  final VoidCallback? onTap;
  final IconData? icon;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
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
                    style: TextStyle(color: enabled ? Pal.text : Pal.dim, fontSize: dense ? 13 : 15, height: 1.2)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
