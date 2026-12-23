/// Экран загрузки: близнецы бегут по полоске, пока читаются карты, звуки и спрайты.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'theme.dart';

class LoadingApp extends StatelessWidget {
  const LoadingApp({super.key, required this.progress, this.chars});
  final ValueNotifier<double> progress;

  /// chars.png — появляется чуть позже самого экрана.
  final ValueNotifier<ui.Image?>? chars;

  static const tips = [
    'Разговоры у костра сближают отряд — а дружба помогает в бою.',
    'Нажми на мини-карту — откроется карта мира с поездками.',
    'Питомцы растут от побед и с 3-го уровня кусают врагов.',
    'На досках гильдий висят объявления о розыске — за них щедро платят.',
    'Кольцо в бою сошлось — жми в любом месте экрана. Золотое усилит удар, голубое отобьёт чужой.',
    'Удар по слабости сбивает стойку. Пробитый враг пропускает ход.',
    'Блёстки на земле загораются каждое утро в новых местах.',
    'Чужой язык учится сам — чаще слушай, что говорят вокруг.',
    'В жилые дома можно заходить. Хозяева будут рады — почти все.',
    'Задний ряд защищает от ударов вблизи. Магам там самое место.',
    'Пропустил реплику? Кнопка с часами в разговоре покажет, что было сказано.',
    'Погода меняет силу стихий: в дождь огонь слабее, а молния — сильнее.',
  ];

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        home: Scaffold(backgroundColor: const Color(0xFF0B0E1A), body: _Loading(this)),
      );
}

class _Loading extends StatefulWidget {
  const _Loading(this.app);
  final LoadingApp app;

  @override
  State<_Loading> createState() => _LoadingState();
}

class _LoadingState extends State<_Loading> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(_tick);
  final ValueNotifier<double> _t = ValueNotifier(0);
  final String _tip = LoadingApp.tips[DateTime.now().millisecondsSinceEpoch % LoadingApp.tips.length];
  double _shown = 0, _last = 0;

  void _tick(Duration d) {
    final now = d.inMicroseconds / 1e6, dt = (now - _last).clamp(0.0, 0.1);
    _last = now;
    _shown += (widget.app.progress.value - _shown) * (1 - 1 / (1 + dt * 7));
    _t.value = now;
  }

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Text('MUSHOKU', style: TextStyle(color: Color(0xFFFFD87A), fontSize: 46, fontWeight: FontWeight.bold, letterSpacing: 9, fontFamily: pixelFont, height: 1.1)),
            const Text('TWIN FATE', style: TextStyle(color: Color(0xFFF0E8D8), fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 8, fontFamily: pixelFont, height: 1.2)),
            const SizedBox(height: 14),
            SizedBox(height: 76, width: double.infinity, child: CustomPaint(painter: _RunPainter(this))),
            const SizedBox(height: 14),
            Text(_tip, textAlign: TextAlign.center, style: const TextStyle(color: Pal.dim, fontSize: 13.5, height: 1.3)),
          ]),
        ),
      );
}

class _RunPainter extends CustomPainter {
  _RunPainter(this.st) : super(repaint: st._t);
  final _LoadingState st;

  @override
  void paint(Canvas c, Size z) {
    final t = st._t.value, v = st._shown.clamp(0.0, 1.0);
    final y = z.height - 12;
    c.drawRect(Rect.fromLTWH(0, y, z.width, 8), Paint()..color = const Color(0xFF1C2238));
    c.drawRect(Rect.fromLTWH(0, y, z.width * v, 8), Paint()..color = const Color(0xFFD8B25A));
    c.drawRect(Rect.fromLTWH(0, y, z.width * v, 2.5), Paint()..color = const Color(0xFFFFE6A0));
    final img = st.widget.app.chars?.value;
    if (img == null) return;
    final p = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    final x = 40 + (z.width - 100) * v;
    // пыль из-под ног
    for (var i = 0; i < 5; i++) {
      final k = (t * 1.7 + i / 5) % 1;
      c.drawRect(Rect.fromLTWH(x - 44 - k * 30, y - 5 - k * 12 + (i % 2) * 3, 5 * (1 - k) + 1, 5 * (1 - k) + 1), Paint()..color = Color.fromRGBO(200, 190, 170, 0.5 * (1 - k)));
    }
    for (final (row, dx, ph) in const [(1, -30.0, 2), (0, 14.0, 0)]) {
      final f = 8 + ((t * 9).floor() + ph) % 4;
      final hop = (((t * 9).floor() + ph) % 2) * 2.0;
      c.drawImageRect(img, Rect.fromLTWH(f * 16.0, row * 16.0, 16, 16), Rect.fromLTWH((x + dx - 24).roundToDouble(), y - 48 - hop, 48, 48), p);
    }
  }

  @override
  bool shouldRepaint(_RunPainter old) => true;
}
