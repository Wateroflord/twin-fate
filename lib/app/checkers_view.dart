/// Шашки с семьёй и друзьями: доска 8×8 на столе, подсветка ходов, соперник сидит напротив и думает полсекунды.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/checkers.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'table_scene.dart';
import 'theme.dart';

class CheckersView extends StatefulWidget {
  const CheckersView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<CheckersView> createState() => _CheckersViewState();
}

class _CheckersViewState extends State<CheckersView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((now) => setState(() => _t = now.inMicroseconds / 1e6));
  final Checkers _g = Checkers();
  final math.Random _rnd = math.Random();
  double _t = 0;
  int? _sel;
  bool _thinking = false;
  int _result = 0;
  String _msg = 'Ты играешь белыми. Бить обязательно — можно цепочкой.';
  List<int> _lastPath = const [];

  /// Идущая сейчас шашка: путь, чья, когда пошла. И только что снятые с доски.
  double _moveAt = -9;
  int _moved = 0;
  List<(int, int)> _gone = const [];

  /// Кто обрадовался последним: 1 — герой, -1 — соперник.
  int _joy = 0;
  double _joyAt = -9;

  GameController get ctrl => widget.ctrl;

  List<CheckersMove> get _myMoves => _g.moves(1);

  String get _foeSprite => const {
        'norn': 'norn',
        'aisha': 'aisha',
        'lilia': 'maid',
        'zenith': 'mother',
        'roxy': 'tutor',
        'zanoba': 'zanoba',
      }[ctrl.checkersId] ??
      'aisha';

  /// Что говорит соперник, когда бьёт и когда у него берут.
  (String, String) get _barks => switch (ctrl.checkersId) {
        'aisha' => ('Хи-хи! Я это ещё три хода назад видела.', 'Ой. Так и было задумано! Наверное.'),
        'norn' => ('Вот! Я тоже умею!', 'Так нечестно… Ладно, честно.'),
        'lilia' => ('Простите, молодой господин.', 'Прекрасный ход, молодой господин.'),
        'zenith' => ('(Зенит чуть-чуть улыбается.)', '(Зенит гладит тебя по руке.)'),
        'roxy' => ('Урок первый: смотри на всю доску.', 'Хм! Ученик растёт.'),
        'zanoba' => ('О-о! Какая изящная комбинация вышла!', 'Моя фигурка! То есть… шашка!'),
        _ => ('Моя!', 'Эх.'),
      };

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  void _tap(int i) {
    if (_thinking || _result != 0) return;
    final moves = _myMoves;
    final target = moves.where((m) => m.path.first == _sel && m.path.last == i).toList();
    if (_sel != null && target.isNotEmpty) {
      _play(target.first);
      return;
    }
    if (moves.any((m) => m.path.first == i)) {
      setState(() => _sel = i);
      ctrl.sound.sfx('menu', volume: 0.4);
    } else if (_g.board[i] > 0) {
      setState(() => _msg = moves.any((m) => m.taken.isNotEmpty) ? 'Есть взятие — бить обязательно!' : 'Этой шашкой ходить некуда.');
    }
  }

  bool _apply(CheckersMove m) {
    _moved = _g.board[m.path.first];
    _gone = [for (final q in m.taken) (q, _g.board[q])];
    _moveAt = _t;
    _lastPath = m.path;
    return _g.apply(m);
  }

  void _play(CheckersMove m) {
    final crowned = _apply(m);
    ctrl.sound.sfx(m.taken.isNotEmpty ? 'hit' : 'move', volume: 0.5);
    setState(() {
      _sel = null;
      if (m.taken.isNotEmpty) {
        _joy = 1;
        _joyAt = _t;
      }
      _msg = crowned ? 'Дамка!' : (m.taken.isNotEmpty ? _barks.$2 : '${ctrl.checkersName} думает…');
      _result = _g.winner(-1);
      _thinking = _result == 0;
    });
    if (_result != 0) return _finish();
    Future.delayed(Duration(milliseconds: 650 + 180 * m.taken.length), _ai);
  }

  void _ai() {
    if (!mounted) return;
    final m = _g.aiMove(ctrl.checkersLevel, _rnd);
    if (m != null) {
      final crowned = _apply(m);
      ctrl.sound.sfx(m.taken.isNotEmpty ? 'hit2' : 'move', volume: 0.5);
      if (m.taken.isNotEmpty) {
        _joy = -1;
        _joyAt = _t;
      }
      _msg = m.taken.isNotEmpty ? _barks.$1 : (crowned ? '${ctrl.checkersName}: дамка!' : 'Твой ход.');
    }
    setState(() {
      _thinking = false;
      _result = _g.winner(1);
    });
    if (_result != 0) _finish();
  }

  void _finish() {
    setState(() {
      _joy = _result;
      _joyAt = _t + 0.3;
      _msg = _result > 0 ? 'Победа!' : '${ctrl.checkersName} выигрывает.';
    });
    Future.delayed(const Duration(milliseconds: 1900), () {
      if (mounted) ctrl.finishCheckers(_result > 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    return MiniStage(
      ctrl: ctrl,
      kind: 'house',
      dim: 0.25,
      horizon: 0.5,
      child: LayoutBuilder(builder: (context, box) {
        final side = (math.min(box.maxHeight - 18, box.maxWidth * 0.5) / 8).floorToDouble() * 8;
        final board = Rect.fromCenter(center: Offset(box.maxWidth / 2, box.maxHeight / 2), width: side, height: side);
        final wing = (box.maxWidth - side) / 2;
        return Stack(children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (d) {
                final p = d.localPosition - board.topLeft;
                final x = (p.dx / side * 8).floor(), y = (p.dy / side * 8).floor();
                if (Checkers.inside(x, y)) _tap(y * 8 + x);
              },
              child: CustomPaint(painter: _BoardPainter(this, board)),
            ),
          ),
          // слева — соперник и его слова, справа — счёт и «Сдаться»
          Positioned(
            left: 10,
            top: box.maxHeight * 0.56,
            width: wing - 24,
            child: SafeArea(
              right: false,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  decoration: panelBox(color: const Color(0xE0141A2C)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ctrl.checkersName, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text(_msg, style: const TextStyle(fontSize: 13, height: 1.2)),
                  ]),
                ),
              ]),
            ),
          ),
          Positioned(
            right: 10,
            top: box.maxHeight * 0.56,
            width: wing - 24,
            child: SafeArea(
              left: false,
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(10, 6, 10, 8),
                  decoration: panelBox(color: const Color(0xE0141A2C)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(ctrl.state.heroName, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15)),
                    const SizedBox(height: 2),
                    Text('Белых: ${_g.count(1)} · чёрных: ${_g.count(-1)}', style: const TextStyle(fontSize: 13)),
                  ]),
                ),
                const SizedBox(height: 8),
                GoldButton('Сдаться', dense: true, icon: Icons.flag, onTap: _result != 0 ? null : () => ctrl.finishCheckers(false)),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

class _BoardPainter extends CustomPainter {
  _BoardPainter(this.st, this.board);
  final _CheckersViewState st;
  final Rect board;

  static const _rows = [4, 2, 1, 1, 0, 0, 0, 0, 1, 1, 2, 4];

  static final Path _disc = () {
    final p = Path();
    for (var y = 0; y < 12; y++) {
      p.addRect(Rect.fromLTWH(_rows[y].toDouble(), y.toDouble(), 12.0 - _rows[y] * 2, 1));
    }
    return p;
  }();

  void _piece(Canvas c, Offset mid, double cell, int v, {double lift = 0, bool ready = false, double alpha = 1}) {
    final u = cell / 15;
    final light = v > 0;
    Color a(Color q) => q.withValues(alpha: alpha);
    final edge = a(light ? const Color(0xFF6A4A34) : const Color(0xFF0C0810));
    final side = a(light ? const Color(0xFFC8AC86) : const Color(0xFF2A1C2C));
    final face = a(light ? const Color(0xFFF8EEDC) : const Color(0xFF4A3448));
    final rim = a(light ? const Color(0xFFDCC8A6) : const Color(0xFF6A4C64));
    void disc(double dx, double dy, double grow, Color col) {
      c.save();
      c.translate(mid.dx + dx * u - (6 + grow / 2) * u, mid.dy + dy * u - (6 + grow / 2) * u);
      c.scale(u * (12 + grow) / 12);
      c.drawPath(_disc, Paint()
        ..color = col
        ..isAntiAlias = false);
      c.restore();
    }

    disc(0.6, 1.8, 1.2, a(const Color(0x66000000)));
    if (ready) disc(0, -lift, 3, a(Color.fromRGBO(248, 206, 92, 0.65 + 0.35 * math.sin(st._t * 5))));
    disc(0, 1 - lift, 1.6, edge);
    disc(0, 0.8 - lift, 0, side);
    disc(0, -0.6 - lift, 0, face);
    disc(0, -0.6 - lift, -4, rim);
    disc(0, -0.6 - lift, -6, face);
    void px(double x, double y, double w, double h, Color col) => c.drawRect(Rect.fromLTWH(mid.dx + x * u, mid.dy + (y - lift) * u, w * u, h * u), Paint()..color = col);
    px(-3, -5.6, 4, 0.9, a(light ? const Color(0xFFFFFFFF) : const Color(0xFF9A7C94)));
    if (v.abs() == 2) {
      // корона дамки
      final gold = a(light ? const Color(0xFFD8962A) : const Color(0xFFF8CE5C));
      px(-3, 0.2, 6, 1.6, gold);
      for (final x in [-3.0, -0.6, 1.8]) {
        px(x, -2.2, 1.2, 2.6, gold);
      }
    }
  }

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = st._t;
    final wing = (w - board.width) / 2;
    final joy = t - st._joyAt;
    double hop(int who) => st._joy == who && joy > 0 && joy < 0.9 ? math.sin(joy / 0.3 * math.pi).abs() : 0;
    const top = 0.44;
    final tall = math.min(h * 0.36, wing * 0.66);
    paintFoe(c, st.widget.sheets, st._foeSprite, Offset(wing * 0.52, h * top), tall, t, hop: hop(-1), sad: st._joy == 1 && joy < 2);
    paintFoe(c, st.widget.sheets, 'hero', Offset(w - wing * 0.52, h * top), tall, t + 1.3, hop: hop(1), sad: st._joy == -1 && joy < 2);
    paintTable(c, z, t, top: top, wood: const Color(0xFF80543A));

    // доска: рамка, клетки
    final cell = board.width / 8;
    c.drawRect(board.inflate(9).shift(const Offset(3, 5)), Paint()..color = const Color(0x77000000));
    c.drawRect(board.inflate(8), Paint()..color = const Color(0xFF24140E));
    c.drawRect(board.inflate(6), Paint()..color = const Color(0xFF8A5A34));
    c.drawRect(board.inflate(6).deflate(2), Paint()..color = const Color(0xFF6A4024));
    c.drawRect(board.inflate(1.5), Paint()..color = const Color(0xFF24140E));
    final moves = st._thinking || st._result != 0 ? const <CheckersMove>[] : st._myMoves;
    final targets = {for (final m in moves) if (m.path.first == st._sel) m.path.last};
    final movable = {for (final m in moves) m.path.first};
    for (var i = 0; i < 64; i++) {
      final x = i % 8, y = i ~/ 8, dark = (x + y).isOdd;
      final r = Rect.fromLTWH(board.left + x * cell, board.top + y * cell, cell, cell);
      var col = dark ? const Color(0xFF6E4630) : const Color(0xFFE6CDA2);
      if (dark && st._lastPath.contains(i)) col = const Color(0xFF8A6238);
      if (targets.contains(i)) col = const Color(0xFF5E8240);
      c.drawRect(r, Paint()..color = col);
      // волокна дерева
      final g = Paint()..color = dark ? const Color(0x22000000) : const Color(0x1E8A5A20);
      final s = (x * 7 + y * 13) % 5;
      c.drawRect(Rect.fromLTWH(r.left + cell * 0.1 * s, r.top + cell * 0.28, cell * 0.5, 1.5), g);
      c.drawRect(Rect.fromLTWH(r.left + cell * 0.08 * (4 - s), r.top + cell * 0.68, cell * 0.6, 1.5), g);
      if (targets.contains(i) && st._g.board[i] == 0) {
        final q = cell * (0.14 + 0.03 * math.sin(t * 6));
        c.drawRect(Rect.fromCenter(center: r.center, width: q * 2, height: q), Paint()..color = const Color(0xCCC8F09A));
        c.drawRect(Rect.fromCenter(center: r.center, width: q, height: q * 2), Paint()..color = const Color(0xCCC8F09A));
      }
      if (st._sel == i) {
        c.drawRect(r.deflate(1.5), Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = Pal.gold);
      }
    }
    Offset mid(int i) => Offset(board.left + (i % 8 + 0.5) * cell, board.top + (i ~/ 8 + 0.5) * cell);

    // шашка в пути: по клеткам цепочки, прыжками, если бьёт
    final path = st._lastPath;
    final steps = path.length - 1;
    final p = steps <= 0 ? 1.0 : ((t - st._moveAt) / (0.26 * steps)).clamp(0.0, 1.0);
    for (final (q, v) in st._gone) {
      final f = ((t - st._moveAt - 0.16) / 0.35).clamp(0.0, 1.0);
      if (f < 1) _piece(c, mid(q).translate(0, -f * cell * 0.5), cell * (1 - f * 0.3), v, alpha: 1 - f);
    }
    for (var i = 0; i < 64; i++) {
      final v = st._g.board[i];
      if (v == 0 || (p < 1 && path.isNotEmpty && i == path.last)) continue;
      _piece(c, mid(i), cell, v, lift: st._sel == i ? 1.6 + 0.5 * math.sin(t * 6) : 0, ready: movable.contains(i));
    }
    if (p < 1 && path.length > 1) {
      final k = (p * steps).floor().clamp(0, steps - 1), f = Curves.easeInOut.transform((p * steps - k).clamp(0.0, 1.0));
      _piece(c, Offset.lerp(mid(path[k]), mid(path[k + 1]), f)!, cell, st._moved, lift: math.sin(f * math.pi) * (st._gone.isEmpty ? 1.5 : 6));
    }
  }

  @override
  bool shouldRepaint(_BoardPainter old) => true;
}
