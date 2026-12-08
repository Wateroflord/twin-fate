/// Титульный экран: продолжить, новая игра, загрузка, перенос сейва, настройки.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import '../services/save_service.dart';
import 'save_slots.dart';
import 'settings_dialog.dart';
import 'theme.dart';

class TitleScreen extends StatefulWidget {
  const TitleScreen({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<TitleScreen> {
  SlotInfo? _latest;
  bool _loaded = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _check();
  }

  Future<void> _check() async {
    final l = await widget.ctrl.saves.latest();
    if (mounted) {
      setState(() {
        _latest = l;
        _loaded = true;
      });
    }
  }

  Future<void> _continue() async {
    final l = _latest;
    if (l == null) return;
    final err = await widget.ctrl.loadSlot(l.slot);
    if (err != null && mounted) setState(() => _error = err);
  }

  Future<void> _newGame() async {
    final nameCtrl = TextEditingController(text: 'Рейн');
    var skip = false;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: Pal.panel2,
          title: const Text('Новая жизнь'),
          content: SizedBox(
            width: 380,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Как будут звать брата-близнеца Рудеуса Грейрата?'),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  maxLength: 16,
                  decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Имя'),
                ),
                if (widget.ctrl.settings.devMenu)
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: skip,
                    onChanged: (v) => set(() => skip = v ?? false),
                    title: const Text('Пропустить пролог (для тестов)', style: TextStyle(fontSize: 13)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Начать')),
          ],
        ),
      ),
    );
    if (go == true) widget.ctrl.newGame(nameCtrl.text, skipPrologue: skip);
  }

  Future<void> _load() async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pal.panel2,
        title: const Text('Загрузить'),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SaveSlotsPanel(ctrl: widget.ctrl, saving: false, onLoaded: () => Navigator.pop(c)),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Закрыть'))],
      ),
    );
    _check();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const CustomPaint(painter: _SkyPainter()),
          CustomPaint(painter: _LandPainter(widget.sheets)),
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('MUSHOKU',
                          style: TextStyle(fontSize: 44, letterSpacing: 10, color: Pal.gold, fontWeight: FontWeight.w800)),
                      const Text('TWIN FATE', style: TextStyle(fontSize: 22, letterSpacing: 8, color: Pal.text)),
                      const SizedBox(height: 6),
                      const Text('Реинкарнация близнецов', style: TextStyle(color: Pal.dim, fontStyle: FontStyle.italic)),
                      const SizedBox(height: 18),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SpriteView(sheets: widget.sheets, sprite: 'hero', size: 72),
                          const SizedBox(width: 6),
                          SpriteView(sheets: widget.sheets, sprite: 'rudeus', size: 72),
                        ],
                      ),
                    ],
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Center(
                    child: SizedBox(
                      width: 280,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_loaded && _latest != null) ...[
                            GoldButton('Продолжить', icon: Icons.play_arrow, onTap: _continue),
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 10),
                              child: Text(
                                '${_latest!.summary!.name}, ${_latest!.summary!.age} · ${_latest!.summary!.place}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Pal.dim, fontSize: 12),
                              ),
                            ),
                          ],
                          GoldButton('Новая игра', icon: Icons.auto_awesome, onTap: _newGame),
                          const SizedBox(height: 8),
                          GoldButton('Загрузить', icon: Icons.folder_open, onTap: _load),
                          const SizedBox(height: 8),
                          GoldButton('Перенести сейв', icon: Icons.swap_horiz, onTap: () async {
                            await showImportDialog(context, widget.ctrl);
                            _check();
                          }),
                          const SizedBox(height: 8),
                          GoldButton('Настройки', icon: Icons.settings, onTap: () => showSettingsDialog(context, widget.ctrl)),
                          if (_error != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(_error!, style: const TextStyle(color: Pal.danger)),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Positioned(
            right: 10,
            bottom: 6,
            child: Text('фан-игра · сборка $buildNumber', style: TextStyle(color: Pal.dim, fontSize: 11)),
          ),
        ],
      ),
    );
  }
}

class _SkyPainter extends CustomPainter {
  const _SkyPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF070A18), Color(0xFF16203E), Color(0xFF2A2440)],
        ).createShader(rect),
    );
    final rnd = math.Random(7);
    final star = Paint()..color = const Color(0xCCFFFFFF);
    for (var i = 0; i < 120; i++) {
      final p = Offset(rnd.nextDouble() * size.width, rnd.nextDouble() * size.height * 0.75);
      canvas.drawCircle(p, rnd.nextDouble() * 1.3 + 0.3, star);
    }
    // две луны — близнецы (над заголовком, чтобы не мешать кнопкам)
    final m1 = Offset(size.width * 0.37, size.height * 0.09);
    canvas.drawCircle(m1, 20, Paint()..color = const Color(0x33E8D8A0));
    canvas.drawCircle(m1, 14, Paint()..color = const Color(0xFFE8D8A0));
    final m2 = Offset(size.width * 0.37 + 26, size.height * 0.09 + 10);
    canvas.drawCircle(m2, 14, Paint()..color = const Color(0x33A8C8F0));
    canvas.drawCircle(m2, 9, Paint()..color = const Color(0xFFA8C8F0));
    // холмы
    final hills = Path()..moveTo(0, size.height);
    for (var x = 0.0; x <= size.width; x += 8) {
      hills.lineTo(x, size.height * 0.82 - math.sin(x / 90) * 18 - math.sin(x / 37) * 6);
    }
    hills
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(hills, Paint()..color = const Color(0xFF0C1424));
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

/// Ночная Буэна внизу титульного экрана: трава, деревья, дом Грейратов и дерево Сильфи — из тех же спрайтов, что мир.
class _LandPainter extends CustomPainter {
  const _LandPainter(this.atlas);
  final Atlas atlas;

  @override
  void paint(Canvas canvas, Size size) {
    const k = 3.0;
    final base = size.height - 16 * k * 1.6;
    final grass = atlas.groundSrc(atlas.m.ground['grass'] ?? 0);
    for (var y = base; y < size.height; y += 16 * k) {
      for (var x = 0.0; x < size.width; x += 16 * k) {
        canvas.drawImageRect(atlas.ground, grass, Rect.fromLTWH(x, y, 16 * k, 16 * k), atlas.px);
      }
    }
    void obj(String name, double cx, double bottom, [double kk = k]) {
      final r = atlas.objectSrc(name);
      if (r == null) return;
      canvas.drawImageRect(atlas.objects, r, Rect.fromLTWH(cx - r.width * kk / 2, bottom - r.height * kk, r.width * kk, r.height * kk), atlas.px);
    }

    final w = size.width;
    obj('pine', w * 0.03, base + 18);
    obj('tree1', w * 0.12, base + 22);
    obj('house_red', w * 0.62, base + 26);
    obj('fence_h', w * 0.53, base + 26);
    obj('fence_h', w * 0.71, base + 26);
    obj('bigtree', w * 0.86, base + 24);
    obj('tree2', w * 0.97, base + 20);
    obj('bush', w * 0.24, base + 30);
    obj('bush2', w * 0.44, base + 34);
    // ночь: синяя вуаль и тёплые окна
    canvas.drawRect(Rect.fromLTWH(0, base - 200, w, size.height - base + 200),
        Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0x990A1030), Color(0xCC060A1C)]).createShader(Rect.fromLTWH(0, base - 200, w, size.height - base + 200)));
    for (final x in [w * 0.62 - 30, w * 0.62 + 30]) {
      canvas.drawCircle(Offset(x, base - 18), 22, Paint()..shader = RadialGradient(colors: const [Color(0x66FFC46A), Color(0x00FFC46A)]).createShader(Rect.fromCircle(center: Offset(x, base - 18), radius: 22)));
    }
  }

  @override
  bool shouldRepaint(covariant _LandPainter old) => false;
}
