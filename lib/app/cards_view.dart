/// «Двадцать одно» в таверне: набери ближе к 21, чем картёжник, но не больше.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/items.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'table_scene.dart';
import 'text_cache.dart';
import 'theme.dart';

class _Card {
  const _Card(this.rank, this.suit);
  final int rank; // 1..13
  final int suit; // 0..3: пики, червы, бубны, трефы
  int get value => rank == 1 ? 11 : math.min(rank, 10);
  String get label => switch (rank) { 1 => 'Т', 11 => 'В', 12 => 'Д', 13 => 'К', _ => '$rank' };
  bool get red => suit == 1 || suit == 2;
}

/// Карта на столе: когда вылетела из колоды и когда её открыли.
class _Dealt {
  _Dealt(this.card, this.at, {this.hidden = false});
  final _Card card;
  final double at;
  bool hidden;
  double openAt = -9;
}

int _score(Iterable<_Dealt> h) {
  var total = h.fold(0, (a, c) => a + c.card.value);
  var aces = h.where((c) => c.card.rank == 1).length;
  while (total > 21 && aces > 0) {
    total -= 10;
    aces--;
  }
  return total;
}

class CardsView extends StatefulWidget {
  const CardsView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<CardsView> createState() => _CardsViewState();
}

class _CardsViewState extends State<CardsView> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((now) => setState(() => _t = now.inMicroseconds / 1e6));
  final math.Random _rnd = math.Random();
  final List<_Card> _deck = [];
  List<_Dealt> _me = [];
  List<_Dealt> _dealer = [];
  double _t = 0, _joyT = -9;
  int _bet = 10, _last = 0;
  bool _playing = false, _busy = false;
  String _msg = 'Сделай ставку. Туз — 1 или 11, картинки — 10. Больше 21 — перебор.';

  GameController get ctrl => widget.ctrl;

  late final (String, String) _foe = () {
    for (final n in ctrl.mapDef.npcs) {
      if (n.id.endsWith('gambler')) return (n.name, n.sprite);
    }
    return ('Картёжник', 'adv_m');
  }();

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

  _Card _draw() {
    if (_deck.isEmpty) {
      for (var s = 0; s < 4; s++) {
        for (var r = 1; r <= 13; r++) {
          _deck.add(_Card(r, s));
        }
      }
      _deck.shuffle(_rnd);
    }
    return _deck.removeLast();
  }

  void _deal() {
    if (_busy || _playing) return;
    if (ctrl.state.money < _bet) {
      setState(() => _msg = 'Не хватает денег на такую ставку.');
      return;
    }
    _me = [_Dealt(_draw(), _t), _Dealt(_draw(), _t + 0.32)];
    _dealer = [_Dealt(_draw(), _t + 0.16), _Dealt(_draw(), _t + 0.48, hidden: true)];
    _playing = true;
    _last = 0;
    _msg = 'Ещё карту или хватит?';
    ctrl.sound.sfx('move', volume: 0.6);
    if (_score(_me) == 21) _reveal(blackjack: true);
    setState(() {});
  }

  void _hit() {
    if (_busy || !_playing) return;
    _me.add(_Dealt(_draw(), _t));
    ctrl.sound.sfx('move', volume: 0.5);
    if (_score(_me) > 21) _reveal();
    setState(() {});
  }

  /// Картёжник открывает карту и добирает до 17 — по одной, чтобы было видно.
  Future<void> _reveal({bool blackjack = false}) async {
    if (_busy) return;
    _busy = true;
    final bust = _score(_me) > 21;
    _msg = bust ? 'Перебор…' : 'Картёжник открывает карты.';
    await Future<void>.delayed(Duration(milliseconds: blackjack ? 1000 : 520));
    if (!mounted) return;
    for (final d in _dealer.where((d) => d.hidden)) {
      d.hidden = false;
      d.openAt = _t;
    }
    ctrl.sound.sfx('menu', volume: 0.5);
    while (!bust && !blackjack && _score(_dealer) < 17) {
      await Future<void>.delayed(const Duration(milliseconds: 620));
      if (!mounted) return;
      _dealer.add(_Dealt(_draw(), _t));
      ctrl.sound.sfx('move', volume: 0.5);
    }
    await Future<void>.delayed(const Duration(milliseconds: 480));
    if (!mounted) return;
    _busy = false;
    _finish(blackjack: blackjack);
  }

  void _finish({bool blackjack = false}) {
    _playing = false;
    final me = _score(_me), dl = _score(_dealer);
    int delta;
    if (blackjack && dl != 21) {
      delta = (_bet * 3) ~/ 2;
      _msg = 'Двадцать одно с раздачи! +${formatMoney(delta)}';
    } else if (me > 21) {
      delta = -_bet;
      _msg = 'Перебор: $me. −${formatMoney(_bet)}';
    } else if (dl > 21 || me > dl) {
      delta = _bet;
      _msg = dl > 21 ? 'У картёжника перебор: $dl. +${formatMoney(_bet)}' : 'Победа: $me против $dl. +${formatMoney(_bet)}';
    } else if (me == dl) {
      delta = 0;
      _msg = 'Ничья: $me. Ставка возвращается.';
    } else {
      delta = -_bet;
      _msg = 'Картёжник ближе: $dl против $me. −${formatMoney(_bet)}';
    }
    _last = delta;
    _joyT = _t;
    ctrl.cardsResult(delta);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final can = _playing && !_busy;
    return MiniStage(
      ctrl: ctrl,
      kind: 'tavern',
      dim: 0.30,
      horizon: 0.55,
      child: Stack(children: [
        Positioned.fill(child: CustomPaint(painter: _TablePainter(this))),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: MiniTop(
            title: 'Двадцать одно',
            score: 'Кошелёк: ${ctrl.state.moneyText}',
            msg: _msg,
            done: false,
            onClose: _playing ? null : ctrl.closePanel,
          ),
        ),
        if (_playing) ...[
          Positioned(right: 20, bottom: 14, child: SafeArea(child: RoundAction(icon: Icons.front_hand, label: 'Хватит', size: 84, on: can, onTap: _reveal))),
          Positioned(right: 116, bottom: 14, child: SafeArea(child: RoundAction(icon: Icons.add, label: 'Ещё', size: 84, on: can, onTap: _hit))),
        ] else ...[
          Positioned(right: 20, bottom: 14, child: SafeArea(child: RoundAction(icon: Icons.style, label: 'Раздать', onTap: _deal))),
          Positioned(
            left: 12,
            bottom: 12,
            child: SafeArea(
              child: Container(
                padding: const EdgeInsets.fromLTRB(10, 5, 6, 5),
                decoration: panelBox(color: const Color(0xD0141A2C)),
                width: 194,
                child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Ставка', style: TextStyle(color: Pal.dim, fontSize: 13)),
                  Wrap(spacing: 5, children: [
                    for (final b in const [10, 50, 100, 300])
                      SizedBox(
                        width: 84,
                        child: ChoiceChip(
                          labelPadding: EdgeInsets.zero,
                          label: SizedBox(width: 84, child: Text(formatMoney(b), textAlign: TextAlign.center, style: const TextStyle(fontSize: 13))),
                          showCheckmark: false,
                          visualDensity: VisualDensity.compact,
                          selected: _bet == b,
                          onSelected: (_) => setState(() => _bet = b),
                        ),
                      ),
                  ]),
                ]),
              ),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Масти 7×7 «пикселей».
const _pips = [
  ['...#...', '..###..', '.#####.', '#######', '#######', '.#.#.#.', '..###..'],
  ['.##.##.', '#######', '#######', '#######', '.#####.', '..###..', '...#...'],
  ['...#...', '..###..', '.#####.', '#######', '.#####.', '..###..', '...#...'],
  ['..###..', '..###..', '##.#.##', '#######', '##.#.##', '...#...', '..###..'],
];

final List<Path> _pipPaths = [
  for (final p in _pips)
    () {
      final path = Path();
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 7; x++) {
          if (p[y][x] == '#') path.addRect(Rect.fromLTWH(x.toDouble(), y.toDouble(), 1, 1));
        }
      }
      return path;
    }(),
];

class _TablePainter extends CustomPainter {
  _TablePainter(this.st);
  final _CardsViewState st;

  void _card(Canvas c, Offset at, double u, _Card card, bool face, double turn) {
    final sx = math.cos(turn).abs().clamp(0.04, 1.0);
    c.save();
    c.translate(at.dx, at.dy);
    c.scale(sx, 1);
    void px(double x, double y, double w, double h, Color col) => c.drawRect(Rect.fromLTWH((x - 6.5) * u, (y - 9) * u, w * u, h * u), Paint()..color = col);
    px(0.6, 1.2, 13, 18, const Color(0x55000000)); // тень
    px(1, 0, 11, 18, const Color(0xFF1C1620));
    px(0, 1, 13, 16, const Color(0xFF1C1620));
    if (face) {
      px(1, 1, 11, 16, const Color(0xFFF6EFDC));
      px(1, 15.4, 11, 1.6, const Color(0xFFD8CCB0));
      final ink = card.red ? const Color(0xFFC8342C) : const Color(0xFF24202E);
      final tp = TextCache.get('card|${card.label}|$u|${card.red}', () => TextPainter(
        text: TextSpan(text: card.label, style: TextStyle(fontFamily: pixelFont, fontWeight: FontWeight.bold, fontSize: u * 5.2, height: 1, color: ink)),
        textDirection: TextDirection.ltr,
      )..layout());
      tp.paint(c, Offset(-4.8 * u, -7.4 * u));
      final pip = Paint()
        ..color = ink
        ..isAntiAlias = false;
      c.save();
      c.translate(2.0 * u, -7.1 * u);
      c.scale(u * 0.5);
      c.drawPath(_pipPaths[card.suit], pip);
      c.restore();
      c.save();
      c.translate(-3.5 * u, -0.9 * u);
      c.scale(u);
      c.drawPath(_pipPaths[card.suit], pip);
      c.restore();
    } else {
      px(1, 1, 11, 16, const Color(0xFF5A2E6A));
      px(2, 2, 9, 14, const Color(0xFF7A4490));
      for (var y = 0; y < 7; y++) {
        for (var x = 0; x < 4; x++) {
          px(2.5 + x * 2 + (y.isOdd ? 1 : 0), 2.5 + y * 2, 1, 1, const Color(0xFFD8A848));
        }
      }
    }
    c.restore();
  }

  void _hand(Canvas c, List<_Dealt> hand, Offset mid, double u, Offset deck) {
    final gap = math.min(14.5 * u, 74 * u / math.max(1, hand.length));
    for (var i = 0; i < hand.length; i++) {
      final d = hand[i], to = mid.translate((i - (hand.length - 1) / 2) * gap, 0);
      final p = ((st._t - d.at) / 0.34).clamp(0.0, 1.0);
      if (p <= 0) continue;
      final e = Curves.easeOutCubic.transform(p);
      final at = Offset.lerp(deck, to, e)!.translate(0, -math.sin(e * math.pi) * 14);
      // в полёте карта рубашкой вверх, у места переворачивается
      final open = d.hidden ? 0.0 : (d.openAt > 0 ? ((st._t - d.openAt) / 0.3).clamp(0.0, 1.0) : ((st._t - d.at - 0.2) / 0.28).clamp(0.0, 1.0));
      _card(c, at, u, d.card, open > 0.5, open * math.pi);
    }
  }

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = st._t;
    final mid = w * 0.46, top = 0.47;
    final joy = t - st._joyT, foeWon = st._last < 0;
    paintFoe(c, st.widget.sheets, st._foe.$2, Offset(mid, h * top), h * 0.36, t,
        hop: foeWon && joy < 0.9 ? math.sin(joy / 0.3 * math.pi).abs() : 0, sad: st._last > 0 && joy < 4);
    paintTable(c, z, t, top: top);
    paintCandle(c, Offset(w * 0.17, h * 0.56), t);
    paintMug(c, Offset(w * 0.77, h * 0.58));
    final deck = Offset(w * 0.69, h * 0.70);
    final ud = math.max(2.0, (h * 0.20 / 18).floorToDouble()), um = math.max(3.0, (h * 0.27 / 18).floorToDouble());
    for (var i = 0; i < 4; i++) {
      _card(c, deck.translate(-i * 1.5, -i * 2.0), ud, const _Card(1, 0), false, 0);
    }
    // ставка — столбики монет; после победы их вдвое больше
    if (st._playing || st._last != 0) {
      final n = const {10: 2, 50: 4, 100: 7, 300: 12}[st._bet] ?? 3;
      if (!(st._last < 0 && joy > 0.8)) paintCoins(c, Offset(w * 0.25, h * 0.66), st._last > 0 ? n * 2 : n);
    }
    _hand(c, st._dealer, Offset(mid, h * 0.585), ud, deck);
    _hand(c, st._me, Offset(mid, h * 0.83), um, deck);
    if (st._dealer.isNotEmpty) {
      final hidden = st._dealer.any((d) => d.hidden);
      paintTag(c, hidden ? '${st._dealer.first.card.value}+?' : '${_score(st._dealer)}', Offset(mid - w * 0.17, h * 0.555), font: pixelFont, size: 16);
      final me = _score(st._me);
      paintTag(c, '$me', Offset(mid - w * 0.19, h * 0.80), font: pixelFont, size: 20, color: me > 21 ? Pal.danger : (me == 21 ? Pal.gold : const Color(0xFFF4ECD8)));
    } else {
      paintTag(c, st._foe.$1, Offset(mid, h * 0.56), size: 14, center: true, font: pixelFont);
    }
    // победа: монеты летят к игроку
    if (st._last > 0 && joy < 1.2) {
      final r = math.Random(3);
      for (var i = 0; i < 14; i++) {
        final p = ((joy - i * 0.03) / 0.9).clamp(0.0, 1.0);
        if (p <= 0 || p >= 1) continue;
        final o = Offset.lerp(Offset(mid, h * 0.5), Offset(mid + (r.nextDouble() - 0.5) * w * 0.4, h * 1.02), p)!.translate(0, -math.sin(p * math.pi) * h * 0.2);
        c.drawRect(Rect.fromCenter(center: o, width: 10 * (0.3 + 0.7 * math.cos(t * 14 + i).abs()), height: 10), Paint()..color = const Color(0xFFF8D060));
      }
    }
  }

  @override
  bool shouldRepaint(_TablePainter old) => true;
}
