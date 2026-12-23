/// Фоновая болтовня отряда: строчка внизу экрана, уходит сама через несколько секунд (нажатие — дальше).
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'theme.dart';

class BanterStrip extends StatefulWidget {
  const BanterStrip({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<BanterStrip> createState() => _BanterStripState();
}

class _BanterStripState extends State<BanterStrip> {
  Timer? _timer;
  String? _shown;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _arm(String text) {
    if (_shown == text) return;
    _shown = text;
    _timer?.cancel();
    // время на чтение: от трёх до шести секунд
    final ms = (2600 + text.length * 45).clamp(3000, 6500);
    _timer = Timer(Duration(milliseconds: ms), () {
      if (mounted) widget.ctrl.nextBanter();
    });
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.ctrl;
    if (ctrl.banter.isEmpty) {
      _shown = null;
      return const SizedBox.shrink();
    }
    final v = ctrl.banterView(ctrl.banter.first);
    _arm(v.text);
    return GestureDetector(
      onTap: ctrl.nextBanter,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.fromLTRB(6, 5, 10, 5),
        decoration: BoxDecoration(
          color: const Color(0xD0101420),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: Pal.goldDim),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (v.sprite != null) SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(v.sprite!), size: 30),
          if (v.sprite != null) const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '${v.name}: ', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                TextSpan(text: v.text),
              ]),
              style: const TextStyle(fontSize: 13, height: 1.25),
            ),
          ),
        ]),
      ),
    );
  }
}
