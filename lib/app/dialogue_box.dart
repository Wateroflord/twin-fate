/// Окно диалога: портрет, имя, реплика, выборы.
library;

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'theme.dart';

List<Color> _bgColors(String bg) => switch (bg) {
      'black' => const [Color(0xFF000000), Color(0xFF0A0A12)],
      'white' => const [Color(0xFFF4F0E6), Color(0xFFD8D0C0)],
      'house' => const [Color(0xFF3A2818), Color(0xFF1E140C)],
      'night' => const [Color(0xFF0A1028), Color(0xFF02040C)],
      'village' => const [Color(0xFF4A7AB8), Color(0xFF6A9A5A)],
      'forest' => const [Color(0xFF1E3A1E), Color(0xFF0C180C)],
      'roa' => const [Color(0xFF5A6A8A), Color(0xFF3A3A4A)],
      _ => const [Color(0x00000000), Color(0x00000000)],
    };

class DialogueBox extends StatelessWidget {
  const DialogueBox({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  Widget build(BuildContext context) {
    final d = ctrl.dialogue;
    if (d == null) return const SizedBox.shrink();
    final fullBg = d.bg != 'map';
    final hasChoices = d.choices.isNotEmpty;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: hasChoices ? null : ctrl.advance,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (fullBg)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: _bgColors(d.bg),
                ),
              ),
            )
          else
            const ColoredBox(color: Color(0x33000000)),
          if (hasChoices)
            Positioned(
              right: 16,
              top: 12,
              bottom: 120,
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final c in d.choices)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: _ChoiceButton(choice: c, onTap: () => ctrl.choose(c.index)),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Positioned(
            left: 12,
            right: 12,
            bottom: 10,
            child: Container(
              constraints: const BoxConstraints(minHeight: 96),
              padding: const EdgeInsets.fromLTRB(12, 10, 14, 10),
              decoration: panelBox(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (d.sprite != null)
                    Container(
                      margin: const EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0A0D18),
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Pal.goldDim),
                      ),
                      child: SpriteView(sheets: sheets, sprite: sheets.faceFor(d.sprite!), size: 76),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (d.speaker != null)
                          Text(d.speaker!, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontSize: 15)),
                        if (d.speaker != null) const SizedBox(height: 3),
                        Text(
                          d.text,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            color: d.speaker == null ? const Color(0xFFD8D2C4) : Pal.text,
                            fontStyle: d.speaker == null || d.foreign ? FontStyle.italic : FontStyle.normal,
                          ),
                        ),
                        if (d.foreign)
                          const Padding(
                            padding: EdgeInsets.only(top: 4),
                            child: Text('(ты плохо знаешь этот язык)', style: TextStyle(color: Pal.dim, fontSize: 11)),
                          ),
                      ],
                    ),
                  ),
                  if (!hasChoices)
                    const Padding(
                      padding: EdgeInsets.only(left: 8, top: 40),
                      child: Icon(Icons.keyboard_arrow_down, color: Pal.gold),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ChoiceButton extends StatelessWidget {
  const _ChoiceButton({required this.choice, required this.onTap});
  final ChoiceView choice;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ok = choice.enabled;
    return Material(
      color: ok ? const Color(0xF01C2440) : const Color(0xE0141826),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: ok ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(color: ok ? Pal.gold : const Color(0xFF3A4058)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(choice.text, style: TextStyle(color: ok ? Pal.text : Pal.dim, fontSize: 14, height: 1.25)),
              if (choice.need != null)
                Text(ok ? '✓ ${choice.need}' : '🔒 нужно: ${choice.need}',
                    style: TextStyle(color: ok ? Pal.good : Pal.danger, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }
}
