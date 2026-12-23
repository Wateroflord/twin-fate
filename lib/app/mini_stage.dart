/// Общая сцена мини-игр: живой пейзаж на весь экран, поверх — игра.
library;

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'chapter_card.dart';
import 'theme.dart';

class MiniStage extends StatelessWidget {
  const MiniStage({super.key, required this.ctrl, required this.kind, required this.child, this.dim = 0.35, this.horizon = 0.45, this.season});
  final GameController ctrl;
  final String kind;
  final Widget child;
  final double dim, horizon;
  final int? season;

  @override
  Widget build(BuildContext context) => Material(
        color: const Color(0xFF0A0E1A),
        child: Stack(children: [
          Positioned.fill(
            child: SceneryBackdrop(
                kind: kind, hour: ctrl.state.clock / 60, season: season ?? ctrl.sceneSeason, horizon: horizon, dim: dim),
          ),
          Positioned.fill(child: child),
        ]),
      );
}

/// Верхняя строка мини-игры: название со счётом, сообщение и выход.
class MiniTop extends StatelessWidget {
  const MiniTop({super.key, required this.title, required this.score, required this.msg, required this.done, this.onClose});
  final String title, score, msg;
  final bool done;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(10, 6, 10, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              padding: const EdgeInsets.fromLTRB(12, 5, 12, 6),
              decoration: panelBox(color: const Color(0xD0141A2C)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15)),
                Text(score, style: const TextStyle(fontSize: 12.5)),
              ]),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(color: const Color(0xA0101628), borderRadius: BorderRadius.circular(6)),
                  child: Text(msg,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: done ? 19 : 13.5, color: done ? Pal.gold : Colors.white)),
                ),
              ),
            ),
            const SizedBox(width: 10),
            if (!done && onClose != null)
              IconButton.filled(
                style: IconButton.styleFrom(backgroundColor: const Color(0xC0141A2C)),
                onPressed: onClose,
                icon: const Icon(Icons.close, color: Pal.gold),
              )
            else
              const SizedBox(width: 48),
          ]),
        ),
      );
}

/// Большая круглая кнопка действия.
class RoundAction extends StatelessWidget {
  const RoundAction({super.key, required this.icon, required this.label, required this.onTap, this.size = 92, this.on = true});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final double size;
  final bool on;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTapDown: on ? (_) => onTap() : null,
        child: Opacity(
          opacity: on ? 1 : 0.45,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xD0202A48),
              border: Border.all(color: Pal.gold, width: 2.5),
              boxShadow: const [BoxShadow(blurRadius: 8, color: Color(0x80000000))],
            ),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(icon, color: Pal.gold, size: size * 0.35),
              if (label.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(label, maxLines: 1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                  ),
                ),
            ]),
          ),
        ),
      );
}
