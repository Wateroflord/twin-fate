/// Заставка главы: пейзаж, номер, название и пара слов. Нажатие — дальше; сама уходит через несколько секунд.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../content/chapters.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'theme.dart';

/// Пейзаж на весь виджет (фон заставки, пролога, сна).
class SceneryBackdrop extends StatefulWidget {
  const SceneryBackdrop({super.key, required this.kind, this.hour = 12, this.season = 1, this.horizon = 0.5, this.dim = 0});
  final String kind;
  final double hour;
  final int season;
  final double horizon;

  /// Затемнение 0..1.
  final double dim;

  @override
  State<SceneryBackdrop> createState() => _SceneryBackdropState();
}

class _SceneryBackdropState extends State<SceneryBackdrop> with SingleTickerProviderStateMixin {
  final Scenery _scenery = Scenery();
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker((d) => _t.value = d.inMilliseconds / 1000);

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    _scenery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(size: Size.infinite, painter: _BackdropPainter(this));
}

class _BackdropPainter extends CustomPainter {
  _BackdropPainter(this.s) : super(repaint: s._t);
  final _SceneryBackdropState s;

  @override
  void paint(Canvas canvas, Size size) {
    final w = s.widget;
    s._scenery.paint(canvas, size, w.kind, hour: w.hour, season: w.season, horizon: w.horizon, t: s._t.value);
    if (w.dim > 0) canvas.drawRect(Offset.zero & size, Paint()..color = Color.fromRGBO(0, 0, 0, w.dim));
  }

  @override
  bool shouldRepaint(covariant _BackdropPainter old) => true;
}

class ChapterCard extends StatefulWidget {
  const ChapterCard({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<ChapterCard> createState() => _ChapterCardState();
}

class _ChapterCardState extends State<ChapterCard> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..forward();
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 9), () {
      if (mounted) widget.ctrl.closeChapterCard();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final n = widget.ctrl.chapterCard ?? widget.ctrl.state.chapter;
    final info = chapterInfo(n);
    if (info == null) return const SizedBox.shrink();
    final s = widget.ctrl.state;
    Widget fade(double from, double to, Widget child) => FadeTransition(
          opacity: CurvedAnimation(parent: _a, curve: Interval(from, to, curve: Curves.easeOut)),
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.25), end: Offset.zero)
                .animate(CurvedAnimation(parent: _a, curve: Interval(from, to, curve: Curves.easeOut))),
            child: child,
          ),
        );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        if (_a.value < 0.9) {
          _a.value = 1;
        } else {
          widget.ctrl.closeChapterCard();
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: [
          SceneryBackdrop(kind: info.scenery, hour: n == 8 || n == 16 ? 19 : 12, season: s.season, horizon: 0.62),
          // тёмная полоса под текстом
          Align(
            alignment: Alignment.center,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 40),
              decoration: const BoxDecoration(
                gradient: LinearGradient(colors: [Color(0x00060810), Color(0xE6060810), Color(0xE6060810), Color(0x00060810)], stops: [0, 0.2, 0.8, 1]),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  fade(0, 0.35, Text('ГЛАВА ${chapterNumber(n)}', style: const TextStyle(color: Pal.gold, fontSize: 14, letterSpacing: 8))),
                  const SizedBox(height: 4),
                  fade(
                      0.12,
                      0.5,
                      Text(info.title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 34, fontWeight: FontWeight.bold, fontFamily: pixelFont, height: 1.1, color: Color(0xFFF8EED4)))),
                  const SizedBox(height: 4),
                  fade(0.3, 0.65, Text('${info.place} · ${s.ageText}', style: const TextStyle(color: Pal.dim, fontSize: 13))),
                  const SizedBox(height: 10),
                  fade(
                    0.45,
                    0.85,
                    ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 520),
                      child: Text(info.intro,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 15, height: 1.35, fontStyle: FontStyle.italic, color: Pal.text)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            right: 16,
            bottom: 12,
            child: fade(0.8, 1, const Text('нажми, чтобы продолжить', style: TextStyle(color: Color(0xAAFFFFFF), fontSize: 11))),
          ),
        ],
      ),
    );
  }
}
