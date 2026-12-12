import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../content/gallery.dart';
import '../game/atlas.dart';
import '../services/game_controller.dart';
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
          Text(open ? g.title : '???', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontSize: 13)),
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

  static const _skies = {
    'forest': [Color(0xFF2A4A3A), Color(0xFF1A3226)],
    'yard': [Color(0xFF8AB8E8), Color(0xFFCDE6F0)],
    'manor': [Color(0xFF3A2A2A), Color(0xFF5A4038)],
    'waste': [Color(0xFF3A1A2A), Color(0xFFB0603A)],
    'snow': [Color(0xFF8AA8D0), Color(0xFFE8F0FA)],
    'academy': [Color(0xFF2A2040), Color(0xFF5A4A78)],
    'cave': [Color(0xFF14121C), Color(0xFF2A2430)],
    'desert': [Color(0xFF6AA0E0), Color(0xFFF0D8A0)],
    'road': [Color(0xFF7A8AB8), Color(0xFFD8B080)],
    'city': [Color(0xFF7A9AD0), Color(0xFFE0C8A0)],
  };
  static const _grounds = {
    'forest': 'dgrass',
    'yard': 'grass',
    'manor': 'stone',
    'waste': 'cave_15',
    'snow': 'snow_15',
    'academy': 'plank',
    'cave': 'cave_15',
    'desert': 'stone',
    'road': 'dirt_15',
    'city': 'cobble_15',
  };

  @override
  void paint(Canvas c, Size size) {
    if (!open) {
      c.drawRect(Offset.zero & size, Paint()..color = const Color(0xFF12141E));
      final tp = TextPainter(
        text: const TextSpan(text: '?', style: TextStyle(fontSize: 34, color: Color(0xFF3A4060), fontWeight: FontWeight.bold)),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(c, Offset((size.width - tp.width) / 2, (size.height - tp.height) / 2));
      return;
    }
    final horizon = size.height * 0.45;
    final sky = _skies[g.bg] ?? _skies['yard']!;
    c.drawRect(Rect.fromLTWH(0, 0, size.width, horizon + 2),
        Paint()..shader = ui.Gradient.linear(Offset.zero, Offset(0, horizon), sky));
    final gi = atlas.m.ground[_grounds[g.bg] ?? 'grass'] ?? 0;
    final src = atlas.groundSrc(gi);
    final k = (size.height / 70).clamp(1.5, 4.0);
    for (var y = horizon; y < size.height; y += 16 * k) {
      for (var x = 0.0; x < size.width; x += 16 * k) {
        c.drawImageRect(atlas.ground, src, Rect.fromLTWH(x, y, 16 * k, 16 * k), atlas.px);
      }
    }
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
    if (g.night) c.drawRect(Offset.zero & size, Paint()..color = const Color(0x55101830));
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
