/// «Двадцать одно» в таверне: набери ближе к 21, чем картёжник, но не больше.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/items.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

class _Card {
  const _Card(this.rank, this.suit);
  final int rank; // 1..13
  final int suit; // 0..3
  int get value => rank == 1 ? 11 : math.min(rank, 10);
  String get label => '${switch (rank) { 1 => 'Т', 11 => 'В', 12 => 'Д', 13 => 'К', _ => '$rank' }}${const ['♠', '♥', '♦', '♣'][suit]}';
  bool get red => suit == 1 || suit == 2;
}

int _score(List<_Card> h) {
  var total = h.fold(0, (a, c) => a + c.value);
  var aces = h.where((c) => c.rank == 1).length;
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

class _CardsViewState extends State<CardsView> {
  final math.Random _rnd = math.Random();
  final List<_Card> _deck = [];
  List<_Card> _me = [];
  List<_Card> _dealer = [];
  int _bet = 10;
  bool _playing = false;
  String _msg = 'Сделай ставку. Туз — 1 или 11, картинки — 10. Перебор больше 21 — проигрыш.';

  GameController get ctrl => widget.ctrl;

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
    if (ctrl.state.money < _bet) {
      setState(() => _msg = 'Не хватает денег на такую ставку.');
      return;
    }
    _me = [_draw(), _draw()];
    _dealer = [_draw(), _draw()];
    _playing = true;
    _msg = 'Ещё карту или хватит?';
    ctrl.sound.sfx('menu', volume: 0.6);
    if (_score(_me) == 21) _finish(blackjack: true);
    setState(() {});
  }

  void _hit() {
    _me.add(_draw());
    ctrl.sound.sfx('menu', volume: 0.5);
    if (_score(_me) > 21) _finish();
    setState(() {});
  }

  void _stand() {
    while (_score(_dealer) < 17) {
      _dealer.add(_draw());
    }
    _finish();
    setState(() {});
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
      _msg = 'Перебор ($me). −${formatMoney(_bet)}';
    } else if (dl > 21 || me > dl) {
      delta = _bet;
      _msg = 'Победа: $me против $dl. +${formatMoney(_bet)}';
    } else if (me == dl) {
      delta = 0;
      _msg = 'Ничья: $me. Ставка возвращается.';
    } else {
      delta = -_bet;
      _msg = 'Картёжник ближе: $dl против $me. −${formatMoney(_bet)}';
    }
    ctrl.cardsResult(delta);
  }

  Widget _hand(String title, List<_Card> h, {bool hideSecond = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
            '$title${h.isEmpty ? '' : ' · ${hideSecond ? '${h.first.value}+?' : _score(h)}'}',
            style: const TextStyle(color: Pal.dim)),
        const SizedBox(height: 4),
        Row(
          children: [
            for (var i = 0; i < h.length; i++)
              Container(
                width: 40,
                height: 56,
                margin: const EdgeInsets.only(right: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: hideSecond && i == 1 ? const Color(0xFF3A2A5A) : const Color(0xFFF4EEDC),
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: Pal.goldDim, width: 1.5),
                ),
                child: hideSecond && i == 1
                    ? const Text('✦', style: TextStyle(color: Pal.gold, fontSize: 18))
                    : Text(h[i].label,
                        style: TextStyle(
                            color: h[i].red ? const Color(0xFFC0302A) : const Color(0xFF1A1A24),
                            fontWeight: FontWeight.bold, fontFamily: pixelFont,
                            fontSize: 15)),
              ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return MiniStage(
      ctrl: widget.ctrl,
      kind: 'house',
      child: SafeArea(
        child: Center(
          child: Container(
            width: 560,
            padding: const EdgeInsets.all(14),
            decoration: panelBox(),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                        child: Text('Двадцать одно', style: TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 16))),
                    Text(ctrl.state.moneyText, style: const TextStyle(color: Pal.dim)),
                    IconButton(onPressed: _playing ? null : ctrl.closePanel, icon: const Icon(Icons.close, color: Pal.gold)),
                  ],
                ),
                _hand('Картёжник', _dealer, hideSecond: _playing),
                const SizedBox(height: 8),
                _hand('Ты', _me),
                const SizedBox(height: 8),
                Text(_msg),
                const SizedBox(height: 8),
                if (_playing)
                  Row(children: [
                    GoldButton('Ещё карту', dense: true, onTap: _hit),
                    const SizedBox(width: 8),
                    GoldButton('Хватит', dense: true, onTap: _stand),
                  ])
                else
                  Row(children: [
                    for (final b in const [10, 50, 100, 300])
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(formatMoney(b)),
                          selected: _bet == b,
                          onSelected: (_) => setState(() => _bet = b),
                        ),
                      ),
                    const Spacer(),
                    GoldButton('Раздать', dense: true, onTap: _deal),
                  ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
