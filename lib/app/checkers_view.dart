/// Шашки с семьёй и друзьями: доска 8×8, подсветка ходов, соперник думает полсекунды.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/checkers.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

class CheckersView extends StatefulWidget {
  const CheckersView({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  State<CheckersView> createState() => _CheckersViewState();
}

class _CheckersViewState extends State<CheckersView> {
  final Checkers _g = Checkers();
  final math.Random _rnd = math.Random();
  int? _sel;
  bool _thinking = false;
  int _result = 0;
  String _msg = 'Ты играешь белыми. Бить обязательно — можно цепочкой.';
  List<int> _lastPath = const [];

  GameController get ctrl => widget.ctrl;

  List<CheckersMove> get _myMoves => _g.moves(1);

  void _tap(int i) {
    if (_thinking || _result != 0) return;
    final moves = _myMoves;
    final fromHere = moves.where((m) => m.path.first == _sel).toList();
    final target = fromHere.where((m) => m.path.last == i).toList();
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

  void _play(CheckersMove m) {
    final crowned = _g.apply(m);
    ctrl.sound.sfx(m.taken.isNotEmpty ? 'hit' : 'move', volume: 0.5);
    setState(() {
      _sel = null;
      _lastPath = m.path;
      _msg = crowned ? 'Дамка!' : (m.taken.isNotEmpty ? 'Взято: ${m.taken.length}' : 'Ход соперника…');
      _result = _g.winner(-1);
      _thinking = _result == 0;
    });
    if (_result != 0) return _finish();
    Future.delayed(const Duration(milliseconds: 550), _ai);
  }

  void _ai() {
    if (!mounted) return;
    final m = _g.aiMove(ctrl.checkersLevel, _rnd);
    if (m != null) {
      final crowned = _g.apply(m);
      ctrl.sound.sfx(m.taken.isNotEmpty ? 'hit2' : 'move', volume: 0.5);
      _lastPath = m.path;
      _msg = m.taken.isNotEmpty
          ? '${ctrl.checkersName} бьёт: ${m.taken.length}${crowned ? ' и получает дамку' : ''}.'
          : (crowned ? '${ctrl.checkersName}: дамка!' : 'Твой ход.');
    }
    setState(() {
      _thinking = false;
      _result = _g.winner(1);
    });
    if (_result != 0) _finish();
  }

  void _finish() {
    setState(() => _msg = _result > 0 ? 'Победа!' : '${ctrl.checkersName} выигрывает.');
    Future.delayed(const Duration(milliseconds: 1400), () {
      if (mounted) ctrl.finishCheckers(_result > 0);
    });
  }

  @override
  Widget build(BuildContext context) {
    final moves = _myMoves;
    final targets = {for (final m in moves) if (m.path.first == _sel) m.path.last};
    final movable = {for (final m in moves) m.path.first};
    return MiniStage(
      ctrl: widget.ctrl,
      kind: 'house',
      child: SafeArea(
        child: LayoutBuilder(builder: (context, box) {
          final side = math.min(box.maxHeight - 24, box.maxWidth * 0.55).clamp(200.0, 420.0);
          return Center(
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: panelBox(),
              child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  width: side,
                  height: side,
                  child: GridView.builder(
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 8),
                    itemCount: 64,
                    itemBuilder: (context, i) {
                      final x = i % 8, y = i ~/ 8;
                      final dark = (x + y).isOdd;
                      final v = _g.board[i];
                      final hl = targets.contains(i);
                      final last = _lastPath.contains(i);
                      return GestureDetector(
                        onTap: () => _tap(i),
                        child: Container(
                          decoration: BoxDecoration(
                            color: dark
                                ? (hl ? const Color(0xFF5A7A3A) : last ? const Color(0xFF6A5236) : const Color(0xFF5A3E28))
                                : const Color(0xFFE8D4B0),
                            border: _sel == i ? Border.all(color: Pal.gold, width: 2) : null,
                          ),
                          child: v == 0
                              ? (hl ? const Center(child: Icon(Icons.circle, size: 10, color: Color(0xAAB8F08A))) : null)
                              : Center(
                                  child: Container(
                                    margin: const EdgeInsets.all(4),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: v > 0 ? const Color(0xFFF4EEE0) : const Color(0xFF2A2230),
                                      border: Border.all(
                                          color: movable.contains(i) && !_thinking ? Pal.gold : const Color(0xFF000000),
                                          width: movable.contains(i) && !_thinking ? 2 : 1),
                                      boxShadow: const [BoxShadow(color: Color(0x66000000), offset: Offset(0, 2), blurRadius: 2)],
                                    ),
                                    child: v.abs() == 2
                                        ? Icon(Icons.star, size: side / 20, color: v > 0 ? const Color(0xFFC89A30) : Pal.gold)
                                        : null,
                                  ),
                                ),
                        ),
                      );
                    },
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 170,
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('Шашки: ${ctrl.checkersName}',
                        style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 16)),
                    const SizedBox(height: 6),
                    Text('Белых: ${_g.count(1)} · чёрных: ${_g.count(-1)}', style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 8),
                    Text(_msg, style: const TextStyle(fontSize: 13)),
                    const SizedBox(height: 12),
                    GoldButton('Сдаться', dense: true, icon: Icons.flag, onTap: _result != 0 ? null : () => ctrl.finishCheckers(false)),
                  ]),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }
}
