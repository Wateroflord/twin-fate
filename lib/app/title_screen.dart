/// Титульный экран: продолжить, новая игра, загрузка, перенос сейва, настройки.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../game/atlas.dart';
import '../services/game_controller.dart';
import '../services/save_service.dart';
import 'chapter_card.dart' show SceneryBackdrop;
import 'save_slots.dart';
import 'settings_dialog.dart';
import 'theme.dart';
import 'whats_new.dart';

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
    var look = 0;
    final settings = widget.ctrl.settings;
    final go = await showDialog<bool>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => AlertDialog(
          backgroundColor: Pal.panel2,
          titlePadding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
          contentPadding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
          title: const Text('Новая жизнь', style: TextStyle(fontFamily: pixelFont, fontWeight: FontWeight.bold)),
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          content: SizedBox(
            width: 600,
            child: SingleChildScrollView(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Как будут звать брата-близнеца Рудеуса Грейрата?', style: TextStyle(fontSize: 14)),
                        const SizedBox(height: 10),
                        TextField(
                          controller: nameCtrl,
                          autofocus: false,
                          maxLength: 16,
                          decoration: const InputDecoration(border: OutlineInputBorder(), labelText: 'Имя', isDense: true, counterText: ''),
                        ),
                        const SizedBox(height: 12),
                        const Text('Сложность боёв', style: TextStyle(color: Pal.dim, fontSize: 13)),
                        const SizedBox(height: 4),
                        Wrap(spacing: 6, children: [
                          for (final (i, t) in const ['Лёгкая', 'Обычная', 'Сложная'].indexed)
                            ChoiceChip(
                              label: Text(t, style: const TextStyle(fontSize: 13)),
                              showCheckmark: false,
                              visualDensity: VisualDensity.compact,
                              selected: settings.difficulty == i,
                              onSelected: (_) => set(() {
                                settings.difficulty = i;
                                widget.ctrl.applySettings();
                              }),
                            ),
                        ]),
                        if (settings.devMenu)
                          CheckboxListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            value: skip,
                            onChanged: (v) => set(() => skip = v ?? false),
                            title: const Text('Пропустить пролог (для тестов)', style: TextStyle(fontSize: 13)),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  SizedBox(
                    width: 264,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Волосы', style: TextStyle(color: Pal.dim, fontSize: 13)),
                        const SizedBox(height: 4),
                        LookPicker(sheets: widget.sheets, value: look, onPick: (v) => set(() => look = v)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Отмена')),
            TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Начать')),
          ],
        ),
      ),
    );
    if (go == true) widget.ctrl.newGame(nameCtrl.text, skipPrologue: skip, look: look);
  }

  Future<void> _load() async {
    await showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        backgroundColor: Pal.panel2,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        titlePadding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
        contentPadding: const EdgeInsets.fromLTRB(16, 0, 16, 0),
        actionsPadding: const EdgeInsets.fromLTRB(0, 0, 10, 2),
        title: const Text('Загрузить', style: TextStyle(fontFamily: pixelFont, fontWeight: FontWeight.bold, fontSize: 18)),
        content: SizedBox(
          width: 600,
          child: SingleChildScrollView(
            child: SaveSlotsPanel(ctrl: widget.ctrl, sheets: widget.sheets, saving: false, onLoaded: () => Navigator.pop(c)),
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Закрыть'))],
      ),
    );
    _check();
  }

  /// Надпись с тёмной обводкой — читается на любом пейзаже.
  Widget _outlined(String text, double size, double spacing, Color color) {
    final base = TextStyle(fontSize: size, letterSpacing: spacing, fontWeight: FontWeight.bold, fontFamily: pixelFont, height: 1.1);
    return Stack(children: [
      Text(text,
          style: base.copyWith(
              foreground: Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = math.max(3, size / 7)
                ..strokeJoin = StrokeJoin.round
                ..color = const Color(0xE614182A))),
      Text(text, style: base.copyWith(color: color, shadows: const [Shadow(color: Color(0x80000000), offset: Offset(0, 3), blurRadius: 6)])),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          _Journey(sheets: widget.sheets, holiday: widget.ctrl.holiday),
          if (widget.ctrl.holiday) const Positioned(left: 0, right: 0, top: 0, height: 70, child: _Garland()),
          SafeArea(
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      _outlined('MUSHOKU', 54, 10, const Color(0xFFFFD87A)),
                      _outlined('TWIN FATE', 26, 9, Colors.white),
                      const SizedBox(height: 4),
                      _outlined('Реинкарнация близнецов', 14, 1, const Color(0xFFF0E8D8)),
                      // место для близнецов, которые идут внизу
                      const SizedBox(height: 120),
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
                              padding: const EdgeInsets.only(top: 4, bottom: 8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(color: const Color(0xA8101628), borderRadius: BorderRadius.circular(4)),
                                child: Text(
                                  '${_latest!.summary!.name}, ${_latest!.summary!.age} · ${_latest!.summary!.place}',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(color: Color(0xFFE8DCC0), fontSize: 12),
                                ),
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
          Positioned(
            left: 10,
            bottom: 8,
            child: SafeArea(
              child: Stack(clipBehavior: Clip.none, children: [
                GoldButton('Что нового', dense: true, icon: Icons.new_releases_outlined, onTap: () async {
                  final st = widget.ctrl.settings;
                  if (st.seenNews != buildNumber) {
                    st.seenNews = buildNumber;
                    widget.ctrl.applySettings();
                    setState(() {});
                  }
                  await showWhatsNew(context);
                }),
                if (widget.ctrl.settings.seenNews < buildNumber)
                  const Positioned(
                    right: -3,
                    top: -3,
                    child: SizedBox(width: 11, height: 11, child: DecoratedBox(decoration: BoxDecoration(color: Pal.gold, shape: BoxShape.circle))),
                  ),
              ]),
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

/// Титул — путешествие близнецов: пейзажи мира сменяют друг друга, а они идут и идут.
class _Journey extends StatefulWidget {
  const _Journey({required this.sheets, this.holiday = false});
  final Atlas sheets;

  /// Новый год у игрока за окном: везде снег, а по дороге попадаются ёлки.
  final bool holiday;

  @override
  State<_Journey> createState() => _JourneyState();
}

class _JourneyState extends State<_Journey> with SingleTickerProviderStateMixin {
  /// Пейзаж, час, сезон, попутчики и что попадается по дороге.
  static const _stops = [
    ('village', 9.0, 1, <String>[], ['bush', 'fern', 'rock']),
    ('forest', 11.0, 1, ['kid_quiet'], ['fern', 'bush2', 'stump']),
    ('manor', 13.0, 1, ['noble_girl', 'ghislaine'], <String>[]),
    ('waste', 18.6, 1, ['noble_girl', 'ruijerd'], ['rock', 'rock2', 'boulder']),
    ('port', 12.0, 1, ['noble_girl', 'ruijerd'], ['barrel', 'crate']),
    ('deepforest', 12.0, 1, ['noble_girl', 'ruijerd'], ['fern', 'bush3', 'big_stump']),
    ('snow', 15.0, 3, <String>[], ['rock', 'bush']),
    ('city', 19.2, 1, ['fitz', 'zanoba'], ['crate', 'barrel', 'pot']),
    ('bazaar', 14.0, 1, ['tutor', 'talhand'], ['pot', 'barrel', 'rock2']),
    ('night', 23.0, 1, ['tutor', 'fitz', 'noble_girl'], <String>[]),
  ];
  static const _hold = 10.0;

  late final Ticker _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6);
  final ValueNotifier<double> _t = ValueNotifier(0);
  int _at = 0;
  final Turn _turn = Turn();

  @override
  void initState() {
    super.initState();
    _t.addListener(() {
      final i = (_t.value / _hold).floor() % _stops.length;
      if (i != _at) setState(() => _at = i);
    });
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final (kind, hour0, season0, friends, props) = _stops[_at];
    final winter = widget.holiday && !const {'waste', 'bazaar', 'port'}.contains(kind);
    final season = winter ? 3 : season0, hour = winter && hour0 < 14 ? 17.5 : hour0;
    return Stack(fit: StackFit.expand, children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 1500),
        child: SceneryBackdrop(key: _turn.key(kind), kind: kind, hour: hour, season: season, horizon: 0.62),
      ),
      // меню справа — на затемнении
      const DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(colors: [Color(0x00000000), Color(0x00000000), Color(0x90080C18)], stops: [0, 0.45, 1]),
        ),
      ),
      CustomPaint(painter: _WalkersPainter(widget.sheets, _t, friends, props, season, _hold, winter)),
    ]);
  }
}

class _WalkersPainter extends CustomPainter {
  _WalkersPainter(this.a, this.t, this.friends, this.props, this.season, this.hold, this.yolka) : super(repaint: t);
  final bool yolka;
  final Atlas a;
  final ValueNotifier<double> t;
  final List<String> friends, props;
  final int season;
  final double hold;

  @override
  void paint(Canvas c, Size z) {
    final now = t.value, w = z.width, h = z.height;
    final foot = h * 0.93;
    final run = now * w * 0.11;
    // придорожные мелочи проплывают мимо
    for (var i = 0; i < 5 && props.isNotEmpty; i++) {
      final r = a.objectSrc(props[i % props.length]);
      if (r == null) continue;
      final span = w * 1.3;
      final x = span - (run + i * span / 5 + (i * 73 % 40)) % span - w * 0.12;
      final y = i.isEven ? foot + h * 0.055 : foot - h * 0.105;
      final k = i.isEven ? 3.4 : 2.4;
      if (i.isOdd) c.drawImageRect(a.objectsFor(season), r, Rect.fromLTWH(x, y - r.height * k, r.width * k, r.height * k), a.px);
    }
    if (yolka) {
      final src = a.bossSrc('yolka', 0);
      if (src != null) {
        final k = (h * 0.42 / src.height).floorToDouble().clamp(1.0, 8.0);
        final span = w * 1.5;
        final x = span - (run * 0.8 + w * 0.75) % span - w * 0.2;
        c.drawOval(Rect.fromCenter(center: Offset(x + src.width * k / 2, foot - h * 0.1), width: src.width * k * 0.7, height: h * 0.03), Paint()..color = const Color(0x40000000));
        a.draw(c, 'boss:yolka', Rect.fromLTWH(x.roundToDouble(), (foot - h * 0.1 - src.height * k).roundToDouble(), src.width * k, src.height * k), frame: (now * 2).floor());
      }
    }
    final party = ['hero', 'rudeus', ...friends];
    final size = (h * 0.24 / 16).floorToDouble() * 16;
    final inStop = now % hold;
    for (var i = party.length - 1; i >= 0; i--) {
      // попутчики догоняют близнецов в начале каждой остановки
      final join = i < 2 ? 1.0 : Curves.easeOut.transform(((inStop - 0.4 - i * 0.25) / 1.4).clamp(0.0, 1.0));
      final x = w * 0.335 - i * size * 0.98 - (1 - join) * w * 0.4;
      final step = (now * 7 + i * 1.3).floor() % 4;
      final bob = step.isOdd ? -size * 0.03 : 0.0;
      c.drawOval(Rect.fromCenter(center: Offset(x + size / 2, foot), width: size * 0.74, height: size * 0.15), Paint()..color = const Color(0x50000000));
      a.draw(c, 'char:${party[i]}', Rect.fromLTWH(x.roundToDouble(), (foot - size + bob).roundToDouble(), size, size), frame: 8 + step);
    }
    for (var i = 0; i < 5 && props.isNotEmpty; i += 2) {
      final r = a.objectSrc(props[i % props.length]);
      if (r == null) continue;
      final span = w * 1.3;
      final x = span - (run * 1.35 + i * span / 5) % span - w * 0.12;
      c.drawImageRect(a.objectsFor(season), r, Rect.fromLTWH(x, foot + h * 0.09 - r.height * 3.2, r.width * 3.2, r.height * 3.2), a.px);
    }
  }

  @override
  bool shouldRepaint(_WalkersPainter old) => old.friends != friends || old.a != a;
}

/// Гирлянда над титулом: провод дугами и лампочки, которые загораются по очереди.
class _Garland extends StatefulWidget {
  const _Garland();

  @override
  State<_Garland> createState() => _GarlandState();
}

class _GarlandState extends State<_Garland> with SingleTickerProviderStateMixin {
  late final AnimationController _t = AnimationController(vsync: this, duration: const Duration(seconds: 6))..repeat();

  @override
  void dispose() {
    _t.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(child: CustomPaint(painter: _GarlandPainter(_t)));
}

class _GarlandPainter extends CustomPainter {
  _GarlandPainter(this.t) : super(repaint: t);
  final Animation<double> t;

  static const _colors = [Color(0xFFFF5A4E), Color(0xFFFFD257), Color(0xFF5AB4FF), Color(0xFF7BE07A), Color(0xFFFF9AD0)];

  @override
  void paint(Canvas c, Size z) {
    const arcs = 5, bulbs = 7;
    final step = z.width / arcs;
    final wire = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = const Color(0xFF1E3A2A);
    Offset at(int arc, double k) => Offset((arc + k) * step, 2 + 4 * k * (1 - k) * (arc.isEven ? 34 : 26));
    for (var i = 0; i < arcs; i++) {
      final path = Path()..moveTo(at(i, 0).dx, at(i, 0).dy);
      for (var k = 1; k <= 16; k++) {
        final p = at(i, k / 16);
        path.lineTo(p.dx, p.dy);
      }
      c.drawPath(path, wire);
      for (var b = 0; b < bulbs; b++) {
        final p = at(i, (b + 0.5) / bulbs);
        final n = i * bulbs + b;
        final col = _colors[n % _colors.length];
        final glow = 0.5 + 0.5 * math.sin(t.value * math.pi * 2 * 3 + n * 1.9);
        c.drawCircle(p + const Offset(0, 7), 15, Paint()..shader = RadialGradient(colors: [col.withValues(alpha: 0.5 * glow), col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: p + const Offset(0, 7), radius: 15)));
        c.drawRect(Rect.fromLTWH((p.dx - 2).roundToDouble(), p.dy.roundToDouble(), 4, 3), Paint()..color = const Color(0xFF1E3A2A));
        c.drawRect(Rect.fromLTWH((p.dx - 3).roundToDouble(), p.dy.roundToDouble() + 3, 6, 7), Paint()..color = Color.lerp(col, Colors.black, 0.45 * (1 - glow))!);
        c.drawRect(Rect.fromLTWH((p.dx - 1).roundToDouble(), p.dy.roundToDouble() + 10, 2, 2), Paint()..color = Color.lerp(col, Colors.black, 0.45 * (1 - glow))!);
        c.drawRect(Rect.fromLTWH((p.dx - 2).roundToDouble(), p.dy.roundToDouble() + 4, 2, 2), Paint()..color = Colors.white.withValues(alpha: 0.35 + 0.6 * glow));
      }
    }
  }

  @override
  bool shouldRepaint(_GarlandPainter old) => false;
}
