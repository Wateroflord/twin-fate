/// Джойстик, кнопка действия, статус отряда, всплывающие сообщения.
library;

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'theme.dart';

class Joystick extends StatefulWidget {
  const Joystick({super.key, required this.ctrl, this.scale = 1});
  final GameController ctrl;
  final double scale;

  @override
  State<Joystick> createState() => _JoystickState();
}

class _JoystickState extends State<Joystick> {
  Offset _knob = Offset.zero;

  double get _radius => 52 * widget.scale;

  void _update(Offset local) {
    final c = Offset(_radius, _radius);
    var d = local - c;
    if (d.distance > _radius) d = d / d.distance * _radius;
    setState(() => _knob = d);
    widget.ctrl.joystick = d / _radius;
  }

  void _end() {
    setState(() => _knob = Offset.zero);
    widget.ctrl.joystick = Offset.zero;
  }

  @override
  Widget build(BuildContext context) {
    final size = _radius * 2;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onPanStart: (d) => _update(d.localPosition),
      onPanUpdate: (d) => _update(d.localPosition),
      onPanEnd: (_) => _end(),
      onPanCancel: _end,
      child: SizedBox(
        width: size,
        height: size,
        child: Stack(
          children: [
            Container(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x33000000),
                border: Border.all(color: const Color(0x66D8B25A), width: 2),
              ),
            ),
            Positioned(
              left: _radius + _knob.dx - 22 * widget.scale,
              top: _radius + _knob.dy - 22 * widget.scale,
              child: Container(
                width: 44 * widget.scale,
                height: 44 * widget.scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x99D8B25A),
                  border: Border.all(color: const Color(0xFFF2D890), width: 1.5),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ActionButton extends StatelessWidget {
  const ActionButton({super.key, required this.ctrl, this.scale = 1});
  final GameController ctrl;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: ctrl.actionHint,
      builder: (context, hint, _) {
        final active = hint != null;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedOpacity(
              opacity: active ? 1 : 0,
              duration: const Duration(milliseconds: 150),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: panelBox(radius: 4),
                child: Text(hint ?? '', style: const TextStyle(fontSize: 12)),
              ),
            ),
            GestureDetector(
              onTapDown: (_) => ctrl.actionRequested = true,
              child: Container(
                width: 70 * scale,
                height: 70 * scale,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? const Color(0xCCD8B25A) : const Color(0x55D8B25A),
                  border: Border.all(color: const Color(0xFFF2D890), width: 2),
                ),
                alignment: Alignment.center,
                child: Text('A',
                    style: TextStyle(
                        fontSize: 26 * scale, fontWeight: FontWeight.bold, color: active ? Pal.bg : const Color(0xAA0E1220))),
              ),
            ),
          ],
        );
      },
    );
  }
}

class StatusHud extends StatelessWidget {
  const StatusHud({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    return GestureDetector(
      onTap: () => ctrl.openMenu('hero'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 4, 10, 6),
        decoration: panelBox(color: const Color(0xCC141A2E), radius: 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('${ctrl.placeName} · ${s.ageText} · ${s.seasonIcon} ${ctrl.isNight ? '☾' : '☀'} ${(s.clock ~/ 60).toString().padLeft(2, '0')}:${(s.clock % 60).toString().padLeft(2, '0')} · ${s.moneyText}',
                style: const TextStyle(fontSize: 11, color: Pal.dim)),
            const SizedBox(height: 2),
            for (final c in s.partySheets)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SpriteView(sheets: sheets, sprite: sheets.faceFor(c.sprite), size: 22),
                    const SizedBox(width: 4),
                    SizedBox(
                      width: 92,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${c.name}  ур.${c.level}', style: const TextStyle(fontSize: 11), overflow: TextOverflow.ellipsis),
                          Bar(value: c.hp, max: c.maxHp, color: Pal.hp, height: 4),
                          const SizedBox(height: 1),
                          Bar(value: c.mp, max: c.maxMp, color: Pal.mp, height: 4),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class ObjectiveHud extends StatelessWidget {
  const ObjectiveHud({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  Widget build(BuildContext context) {
    final o = ctrl.state.objective;
    if (o.isEmpty) return const SizedBox.shrink();
    return GestureDetector(
      onTap: () => ctrl.openMenu('quests'),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 320),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: panelBox(color: const Color(0xAA141A2E), radius: 6, border: const Color(0x66D8B25A)),
        child: Text('◆ $o', style: const TextStyle(fontSize: 11, color: Pal.text), maxLines: 2, overflow: TextOverflow.ellipsis),
      ),
    );
  }
}

class ToastLayer extends StatefulWidget {
  const ToastLayer({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  State<ToastLayer> createState() => _ToastLayerState();
}

class _ToastLayerState extends State<ToastLayer> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 500), (_) {
      final now = DateTime.now();
      final list = widget.ctrl.toasts.value;
      final keep = list.where((t) => now.difference(t.at).inMilliseconds < 3600).toList();
      if (keep.length != list.length) widget.ctrl.toasts.value = keep;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: ValueListenableBuilder<List<Toast>>(
        valueListenable: widget.ctrl.toasts,
        builder: (context, list, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in list) _ToastCard(key: ValueKey(t.at.microsecondsSinceEpoch ^ t.text.hashCode), toast: t),
          ],
        ),
      ),
    );
  }
}


/// Одно всплывающее сообщение: въезжает сверху, у достижений и уровней — свой значок и цвет рамки.
class _ToastCard extends StatelessWidget {
  const _ToastCard({super.key, required this.toast});
  final Toast toast;

  (String, Color) get _style {
    final t = toast.text;
    if (t.contains('Достижение')) return ('🏆', Pal.gold);
    if (t.contains('уровень') || t.contains('Уровень')) return ('⭐', const Color(0xFF8AD0FF));
    if (t.contains('Настрой')) return ('💙', const Color(0xFF6A9AE8));
    if (t.contains('Диплом') || t.contains('Чемпион')) return ('🎓', Pal.gold);
    if (t.contains('в отряде') || t.contains('уходит из отряда')) return ('👥', const Color(0xFF9AD08A));
    if (t.startsWith('+') || t.contains('Получено') || t.contains('Сундук')) return ('✨', Pal.goldDim);
    return ('', Pal.goldDim);
  }

  @override
  Widget build(BuildContext context) {
    final (icon, border) = _style;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.translate(offset: Offset(0, (1 - v) * -14), child: child),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        constraints: const BoxConstraints(maxWidth: 460),
        decoration: panelBox(radius: 6, border: border),
        child: Text(icon.isEmpty ? toast.text : '$icon  ${toast.text}',
            textAlign: TextAlign.center, style: const TextStyle(fontSize: 13)),
      ),
    );
  }
}
