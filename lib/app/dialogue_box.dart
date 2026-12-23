/// Окно диалога: портрет, имя, реплика, выборы.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../services/game_controller.dart';
import 'chapter_card.dart' show SceneryBackdrop;
import 'stage_actors.dart';
import 'theme.dart';

/// Пейзаж для сцены «не на карте»: пролог, сны, воспоминания.
String _sceneryFor(String bg) => switch (bg) {
      'black' => 'void',
      'roa' => 'city',
      _ => bg,
    };

class DialogueBox extends StatefulWidget {
  const DialogueBox({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<DialogueBox> createState() => _DialogueBoxState();
}

/// Реплика печатается по буквам, а персонаж «говорит» — свой голосок каждые несколько букв.
class _DialogueBoxState extends State<DialogueBox> with SingleTickerProviderStateMixin {
  GameController get ctrl => widget.ctrl;
  SpriteSheets get sheets => widget.sheets;
  late final Ticker _ticker = createTicker(_tick);
  String _text = '';
  double _shown = 0;
  Duration _last = Duration.zero;
  int _lastBlip = 0;

  /// Сколько секунд текущая реплика уже показана целиком (для перемотки).
  double _held = 0;

  /// Букв в секунду — по настройке скорости.
  double get _speed => const [28.0, 48.0, 95.0][ctrl.settings.textSpeed.clamp(0, 2)];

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

  bool get _typing => ctrl.settings.typewriter && _shown < _text.length;

  void _tick(Duration now) {
    final dt = ((now - _last).inMicroseconds / 1e6).clamp(0.0, 0.1);
    _last = now;
    // перемотка: реплики сменяются сами, пока не появится выбор
    if (ctrl.fastForward) {
      final d = ctrl.dialogue;
      if (d == null || d.choices.isNotEmpty) return;
      _held += dt;
      if (_held >= 0.16) {
        _held = 0;
        ctrl.advance();
      }
      return;
    }
    if (!_typing) return;
    setState(() {
      _shown = math.min(_text.length.toDouble(), _shown + dt * _speed);
      final n = _shown.floor();
      if (n - _lastBlip >= 3 && n < _text.length && _text[n - 1] != ' ') {
        _lastBlip = n;
        ctrl.voiceBlip();
      }
    });
  }

  void _tap() {
    if (ctrl.fastForward) {
      ctrl.setFastForward(false);
      return;
    }
    if (_typing) {
      setState(() => _shown = _text.length.toDouble());
      return;
    }
    ctrl.advance();
  }

  bool _log = false;
  final Turn _bgTurn = Turn();

  Widget _topButton(String text, IconData icon, VoidCallback onTap, {bool on = false}) => Material(
        color: on ? Pal.gold.withValues(alpha: 0.9) : const Color(0xAA1A1A2A),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 18, color: on ? const Color(0xFF1A1A2A) : Pal.gold),
                if (text.isNotEmpty) const SizedBox(width: 4),
                if (text.isNotEmpty) Text(text, style: TextStyle(fontSize: 12, color: on ? const Color(0xFF1A1A2A) : Pal.text)),
              ],
            ),
          ),
        ),
      );

  /// Прошлые реплики: свежие внизу, прокрутка вверх.
  Widget _logPanel() => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => setState(() => _log = false),
        child: Container(
          color: const Color(0xE60B0A14),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('Прошлые реплики', style: TextStyle(color: Pal.gold, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                  _topButton('Закрыть', Icons.close, () => setState(() => _log = false)),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.builder(
                  reverse: true,
                  itemCount: ctrl.said.length,
                  itemBuilder: (context, i) {
                    final l = ctrl.said[ctrl.said.length - 1 - i];
                    final mine = l.text.startsWith('→');
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(
                            width: 40,
                            height: l.who == null ? 4 : 38,
                            child: l.who == null || l.sprite == null ? null : SpriteView(sheets: sheets, sprite: sheets.faceFor(l.sprite!), size: 38),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text.rich(
                              TextSpan(children: [
                                if (l.who != null)
                                  TextSpan(text: '${l.who}  ', style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 13)),
                                TextSpan(
                                    text: l.text,
                                    style: TextStyle(
                                        color: mine ? Pal.good : (l.who == null ? Pal.dim : Pal.text),
                                        fontStyle: l.who == null ? FontStyle.italic : FontStyle.normal)),
                              ]),
                              style: const TextStyle(fontSize: 14, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      );

  /// Чужая речь: знакомые слова — светлые, незнакомые — приглушённые курсивом.
  List<TextSpan> _mixed(String visible, String full, String original) {
    final heard = full.split(' '), real = original.split(' ');
    final out = <TextSpan>[];
    var at = 0;
    for (var i = 0; i < heard.length && at < visible.length; i++) {
      final end = math.min(visible.length, at + heard[i].length + 1);
      final known = i < real.length && heard[i] == real[i];
      out.add(TextSpan(
        text: visible.substring(at, end),
        style: known ? const TextStyle(color: Pal.text) : const TextStyle(color: Color(0xFF9FB4D8), fontStyle: FontStyle.italic),
      ));
      at += heard[i].length + 1;
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final d = ctrl.dialogue;
    if (d == null) return const SizedBox.shrink();
    if (d.text != _text) {
      _text = d.text;
      _shown = d.choices.isNotEmpty || ctrl.fastForward ? _text.length.toDouble() : 0;
      _lastBlip = 0;
      _held = 0;
    }
    final visible = ctrl.settings.typewriter && !ctrl.fastForward
        ? _text.substring(0, _shown.floor().clamp(0, _text.length))
        : _text;
    final fullBg = d.bg != 'map';
    final hasChoices = d.choices.isNotEmpty;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: hasChoices ? null : _tap,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (fullBg)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: SceneryBackdrop(
                key: _bgTurn.key(d.bg),
                kind: _sceneryFor(d.bg),
                hour: d.bg == 'night' || d.bg == 'nursery' ? 23 : (ctrl.stageAuto ? ctrl.state.clock / 60 : 12),
                season: ctrl.stageAuto ? ctrl.sceneSeason : (const {'border', 'crater', 'grave'}.contains(d.bg) ? 1 : ctrl.state.season),
                horizon: 0.5,
              ),
            )
          else
            const ColoredBox(color: Color(0x33000000)),
          if (fullBg && ctrl.stage.isNotEmpty)
            Positioned.fill(
              child: StageActors(
                sheets: sheets,
                cast: ctrl.stage,
                speaker: d.speaker == null ? null : d.sprite,
                narrow: hasChoices,
                night: d.bg == 'night' || d.bg == 'nursery' || (ctrl.stageAuto && (ctrl.state.clock < 330 || ctrl.state.clock > 1230)),
                childish: ctrl.state.age < 12,
              ),
            ),
          // воспоминание: тёплая выцветшая картинка с тёмными краями
          if (fullBg && ctrl.partyOverride != null)
            const Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(radius: 0.95, colors: [Color(0x2AE0A850), Color(0x48906030), Color(0xC0201008)], stops: [0.2, 0.7, 1]),
                  ),
                ),
              ),
            ),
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
          // перемотка диалога до ближайшего выбора и список прошлых реплик
          Positioned(
            left: 12,
            top: 10,
            child: Row(children: [
              _topButton(ctrl.fastForward ? 'Стоп' : 'Перемотка', Icons.fast_forward, () => ctrl.setFastForward(!ctrl.fastForward), on: ctrl.fastForward),
              if (ctrl.said.isNotEmpty && !ctrl.fastForward) ...[
                const SizedBox(width: 6),
                _topButton('', Icons.history, () => setState(() => _log = true)),
              ],
            ]),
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
                    Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: Portrait(sheets: sheets, sprite: d.sprite!, text: d.original ?? d.text, foreign: d.foreign && d.translator == null, emo: d.emo),
                    ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (d.speaker != null)
                          Text(d.speaker!, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15)),
                        if (d.speaker != null) const SizedBox(height: 3),
                        Text.rich(
                          TextSpan(children: d.original == null ? [TextSpan(text: visible)] : _mixed(visible, d.text, d.original!)),
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            color: d.speaker == null ? const Color(0xFFD8D2C4) : Pal.text,
                            fontStyle: d.speaker == null ? FontStyle.italic : FontStyle.normal,
                          ),
                        ),
                        if (d.foreign)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: d.translator == null
                                ? const Text('(чужой язык — пока понятны только отдельные слова)', style: TextStyle(color: Pal.dim, fontSize: 11))
                                : Text.rich(
                                    TextSpan(children: [
                                      TextSpan(text: '${d.translator} переводит: ', style: const TextStyle(color: Pal.gold)),
                                      TextSpan(text: '«${d.original}»'),
                                    ]),
                                    style: const TextStyle(color: Color(0xFFCFD8E6), fontSize: 12.5, height: 1.25),
                                  ),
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
          if (_log) Positioned.fill(child: _logPanel()),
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


/// Настроение реплики по тексту: крик, вопрос, многоточие, радость, грусть, любовь.
String? emotionOf(String text) {
  final t = text.trim();
  final lower = t.toLowerCase();
  final caps = RegExp(r'[А-ЯЁA-Z]{4,}').hasMatch(t);
  if (t.contains('?!') || t.contains('!?')) return 'shock';
  if (caps || t.contains('!!')) return 'shout';
  if (RegExp(r'(ха-ха|хе-хе|хи-хи|хах|ура|ха!|смеётся|хохоч|великолепно|отлично!)').hasMatch(lower)) return 'happy';
  if (RegExp(r'(спасибо|люблю|обними|обнимает|краснеет)').hasMatch(lower)) return 'love';
  if (RegExp(r'(прости|скучаю|плач|слёз|больно|страшно|жаль|потерял)').hasMatch(lower)) return 'sad';
  if (RegExp(r'(дурак|ненавиж|убью|злая|злой|чёрт|как ты смеешь|бесит)').hasMatch(lower)) return 'angry';
  if (t.endsWith('?')) return 'question';
  if (t.startsWith('…') || t.startsWith('...') || t == '…') return 'dots';
  return null;
}

/// Портрет говорящего в пиксельной рамке: вздрагивает от крика, подпрыгивает от удивления,
/// рядом — облачко эмоции.
class Portrait extends StatefulWidget {
  const Portrait({super.key, required this.sheets, required this.sprite, required this.text, this.foreign = false, this.emo});
  final SpriteSheets sheets;
  final String sprite;
  final String text;
  final bool foreign;

  /// Эмоция из сцены; без неё — угадываем по тексту.
  final String? emo;

  @override
  State<Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<Portrait> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 420));

  @override
  void initState() {
    super.initState();
    _a.forward(from: 0);
  }

  @override
  void didUpdateWidget(Portrait old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text || old.sprite != widget.sprite) _a.forward(from: 0);
  }

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final emo = widget.foreign ? 'question' : (widget.emo ?? emotionOf(widget.text));
    return AnimatedBuilder(
      animation: _a,
      builder: (context, child) {
        final t = _a.value;
        var dx = 0.0, dy = 0.0;
        if (emo == 'shout' || emo == 'angry') dx = (1 - t) * 4 * ((t * 24).floor().isEven ? 1 : -1);
        if (emo == 'shock' || emo == 'happy') dy = -6 * (1 - (2 * t - 1) * (2 * t - 1));
        if (emo == 'sad') dy = 2 * t;
        return Transform.translate(offset: Offset(dx, dy), child: child);
      },
      child: SizedBox(
        width: 92,
        height: 92,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: Image.asset('assets/images/ui/faceset_box.png',
                  fit: BoxFit.fill, filterQuality: FilterQuality.none, centerSlice: const Rect.fromLTRB(8, 8, 40, 40)),
            ),
            Positioned(
              left: 8,
              top: 8,
              child: ColorFiltered(
                colorFilter: switch (emo) {
                  'sad' => const ColorFilter.mode(Color(0x332A4A9A), BlendMode.srcATop),
                  'angry' => const ColorFilter.mode(Color(0x26E03020), BlendMode.srcATop),
                  'love' => const ColorFilter.mode(Color(0x18FF6A9A), BlendMode.srcATop),
                  _ => const ColorFilter.mode(Color(0x00000000), BlendMode.srcATop),
                },
                child: SpriteView(sheets: widget.sheets, sprite: widget.sheets.faceFor(widget.sprite), size: 76),
              ),
            ),
            // аниме-значки поверх лица: румянец, слеза, «вена» злости, капля пота, тень уныния
            if (emo != null)
              Positioned(
                left: 8,
                top: 8,
                width: 76,
                height: 76,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _a,
                    builder: (context, _) => CustomPaint(painter: _EmoPainter(emo, _a.value)),
                  ),
                ),
              ),
            if (emo != null)
              Positioned(
                right: -10,
                top: -14,
                child: FadeTransition(
                  opacity: CurvedAnimation(parent: _a, curve: const Interval(0, 0.3)),
                  child: Image.asset('assets/images/emotes/$emo.png',
                      width: 30, height: 28, filterQuality: FilterQuality.none, fit: BoxFit.fill),
                ),
              ),
          ],
        ),
      ),
    );
  }
}


/// Пиксельные значки эмоций поверх портрета (лицо — квадрат 76×76).
class _EmoPainter extends CustomPainter {
  _EmoPainter(this.emo, this.t);
  final String emo;
  final double t;

  @override
  void paint(Canvas c, Size size) {
    final w = size.width;
    final p = Paint()..isAntiAlias = false;
    void px(double x, double y, double s, Color col) => c.drawRect(Rect.fromLTWH(x.roundToDouble(), y.roundToDouble(), s, s), p..color = col);
    final k = Curves.easeOut.transform(t.clamp(0.0, 1.0));
    switch (emo) {
      case 'happy':
      case 'love':
        // румянец на щеках
        final a = (emo == 'love' ? 0.55 : 0.35) * k;
        for (final cx in [w * 0.27, w * 0.73]) {
          for (var i = -2; i <= 2; i++) {
            px(cx + i * 3 - 1.5, w * 0.66, 3, Color.fromRGBO(255, 110, 140, a));
          }
        }
        if (emo == 'happy') {
          // искорки
          final sp = Color.fromRGBO(255, 240, 160, k);
          px(w * 0.08, w * 0.12 - 3 * k, 3, sp);
          px(w * 0.88, w * 0.2 - 4 * k, 3, sp);
        }
      case 'sad':
        // слеза скатывается из-под глаза
        final y = w * 0.52 + w * 0.22 * k;
        px(w * 0.70, y, 3, const Color(0xFF8AD0FF));
        px(w * 0.70, y + 3, 3, const Color(0xFF5AA8E8));
        // тень уныния на лбу
        for (var i = 0; i < 4; i++) {
          c.drawRect(Rect.fromLTWH(w * (0.3 + i * 0.12), 2, 2, w * 0.16 * k), p..color = const Color(0x553A3A8A));
        }
      case 'angry':
        // «вена» злости — крестик из четырёх скобок в углу
        final cx = w * 0.82, cy = w * 0.16;
        final col = Color.fromRGBO(230, 40, 40, k);
        for (final (dx, dy) in const [(-1.0, -1.0), (1.0, -1.0), (-1.0, 1.0), (1.0, 1.0)]) {
          px(cx + dx * 4, cy + dy * 2, 3, col);
          px(cx + dx * 2, cy + dy * 4, 3, col);
        }
      case 'shock':
        // капля пота у виска
        final y = w * 0.12 + 4 * k;
        px(w * 0.86, y, 3, const Color(0xFFBFEAFF));
        px(w * 0.83, y + 3, 6, const Color(0xFF8AD0FF));
        px(w * 0.83, y + 9, 6, const Color(0xFF5AA8E8));
      case 'shout':
        // линии крика вокруг
        final col = Color.fromRGBO(255, 255, 255, 0.8 * (1 - k * 0.5));
        for (var i = 0; i < 5; i++) {
          final a = -2.6 + i * 0.35;
          final r1 = w * 0.48 + 2 * k, r2 = r1 + 6;
          final o = Offset(w / 2, w / 2);
          c.drawLine(o + Offset.fromDirection(a, r1), o + Offset.fromDirection(a, r2),
              Paint()
                ..color = col
                ..strokeWidth = 2);
        }
      case 'dots':
        for (var i = 0; i < 3; i++) {
          c.drawRect(Rect.fromLTWH(w * (0.32 + i * 0.14), 2, 2, w * 0.12 * k), p..color = const Color(0x443A3A6A));
        }
    }
  }

  @override
  bool shouldRepaint(_EmoPainter old) => old.t != t || old.emo != emo;
}
