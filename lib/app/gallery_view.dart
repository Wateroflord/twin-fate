import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../content/gallery.dart';
import '../game/atlas.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'theme.dart';

/// Галерея: сетка кадров. Закрытые — силуэты с вопросом.
class GalleryGrid extends StatelessWidget {
  const GalleryGrid({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    final open = galleryShots.where((g) => g.unlocked(s)).length;
    return LayoutBuilder(builder: (context, box) {
      final cols = box.maxWidth > 520 ? 2 : 1;
      final w = (box.maxWidth - 8 * (cols - 1)) / cols;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Открыто $open из ${galleryShots.length}. Новые кадры появляются по сюжету.',
              style: const TextStyle(fontSize: 12, color: Pal.dim)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in galleryShots)
                SizedBox(
                  width: w,
                  child: GestureDetector(
                    onTap: g.unlocked(s)
                        ? () => showDialog<void>(
                              context: context,
                              builder: (_) => Dialog(
                                backgroundColor: Pal.panel,
                                insetPadding: const EdgeInsets.all(16),
                                child: Padding(padding: const EdgeInsets.all(10), child: _Card(g: g, atlas: sheets, open: true, big: true)),
                              ),
                            )
                        : null,
                    child: _Card(g: g, atlas: sheets, open: g.unlocked(s)),
                  ),
                ),
            ],
          ),
        ],
      );
    });
  }
}

class _Card extends StatelessWidget {
  const _Card({required this.g, required this.atlas, required this.open, this.big = false});
  final GalleryShot g;
  final Atlas atlas;
  final bool open;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: panelBox(color: Pal.panel2, radius: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 7,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: CustomPaint(painter: _ShotPainter(g, atlas, open)),
            ),
          ),
          const SizedBox(height: 4),
          Text(open ? g.title : '???', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
          if (open) Text(g.caption, style: TextStyle(fontSize: big ? 13 : 11.5, color: Pal.dim, height: 1.25)),
        ],
      ),
    );
  }
}

class _ShotPainter extends CustomPainter {
  _ShotPainter(this.g, this.atlas, this.open);
  final GalleryShot g;
  final Atlas atlas;
  final bool open;

  /// Готовые пейзажи — по одному на кадр галереи.
  static final Map<String, Scenery> _cache = {};

  @override
  void paint(Canvas c, Size size) {
    if (!open) {
      c.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF12141E));
      final tp = TextPainter(
        text: const TextSpan(text: '?', style: TextStyle(fontSize: 34, color: Color(0xFF3A4060), fontWeight: FontWeight.bold, fontFamily: pixelFont)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
      return;
    }
    (_cache[g.id] ??= Scenery()).paint(c, size, g.bg, hour: g.night ? 23 : 12, horizon: 0.45, animate: false);
    final scale = (size.height / 34).clamp(2.0, 6.0);
    final base = size.height * 0.86;
    for (final (sprite, x, facing) in g.actors) {
      final isMob = sprite.contains(':');
      final w = 16 * scale * (isMob ? 1.3 : 1);
      final dst = Rect.fromLTWH(x * size.width - w / 2, base - w, w, w);
      c.drawOval(Rect.fromCenter(center: Offset(x * size.width, base - 1), width: w * 0.7, height: w * 0.18),
          Paint()..color = const Color(0x55000000));
      atlas.draw(c, sprite, dst, frame: isMob ? 0 : dirIndex(facing) * 4);
    }
    if (g.night) c.drawRect(Offset.zero & size, Paint()..color = const Color(0x33101830));
    // рамка-виньетка
    c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(Offset(size.width / 2, size.height / 2), size.width * 0.7,
              [const Color(0x00000000), const Color(0x66000000)]));
  }

  @override
  bool shouldRepaint(covariant _ShotPainter old) => old.g != g || old.open != open;
}
