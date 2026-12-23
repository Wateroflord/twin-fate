/// Джойстик, кнопка действия, статус отряда, всплывающие сообщения.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../core/items.dart';
import '../services/game_controller.dart';
import 'theme.dart';

/// Касания мира: потянул палец — под ним джойстик (в любом месте экрана), коротко нажал — герой идёт туда сам.
/// Лежит под всеми панелями: кнопки и плашки забирают свои касания первыми.
class WorldTouch extends StatefulWidget {
  const WorldTouch({super.key, required this.ctrl, this.scale = 1});
  final GameController ctrl;
  final double scale;

  @override
  State<WorldTouch> createState() => _WorldTouchState();
}

class _WorldTouchState extends State<WorldTouch> {
  /// Палец, который держит джойстик, и где его середина.
  int? _finger;
  Offset _anchor = Offset.zero, _knob = Offset.zero;
  bool _live = false;

  /// Касания, которые могут оказаться нажатием: где и когда начались.
  final Map<int, (Offset, Duration)> _taps = {};

  double get _radius => 52 * widget.scale;
  Offset _home(Size size) => Offset(24 + _radius, size.height - 20 - _radius);

  void _push(Offset at) {
    var d = at - _anchor;
    final r = _radius;
    if (d.distance > r) {
      // джойстик под пальцем едет следом — разворачиваться легко
      if (widget.ctrl.settings.floatStick) _anchor = at - d / d.distance * r;
      d = d / d.distance * r;
    }
    setState(() => _knob = d);
    widget.ctrl.joystick = d / r;
  }

  void _release() {
    _finger = null;
    _live = false;
    widget.ctrl.joystick = Offset.zero;
    if (mounted) setState(() => _knob = Offset.zero);
  }

  void _down(PointerDownEvent e, Size size) {
    final home = _home(size);
    if (_finger == null && (e.localPosition - home).distance < _radius * 1.15) {
      _finger = e.pointer;
      _anchor = home;
      _live = true;
      _push(e.localPosition);
      return;
    }
    _taps[e.pointer] = (e.localPosition, e.timeStamp);
  }

  void _move(PointerMoveEvent e) {
    if (e.pointer == _finger) return _push(e.localPosition);
    final t = _taps[e.pointer];
    if (t == null || (e.localPosition - t.$1).distance < 12) return;
    // потянули — это уже не нажатие
    _taps.remove(e.pointer);
    if (_finger != null || !widget.ctrl.settings.floatStick) return;
    _finger = e.pointer;
    _anchor = t.$1;
    _live = true;
    _push(e.localPosition);
  }

  void _up(PointerEvent e, {bool cancel = false}) {
    if (e.pointer == _finger) return _release();
    final t = _taps.remove(e.pointer);
    if (t == null || cancel || !widget.ctrl.settings.tapWalk) return;
    if (e.timeStamp - t.$2 < const Duration(milliseconds: 450)) widget.ctrl.tapWorld = t.$1;
  }

  @override
  void dispose() {
    // начался разговор, пока палец на экране, — герой не должен уйти сам
    widget.ctrl.joystick = Offset.zero;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = box.biggest;
        final at = _live ? _anchor : _home(size);
        final r = _radius;
        return Listener(
          behavior: HitTestBehavior.opaque,
          onPointerDown: (e) => _down(e, size),
          onPointerMove: _move,
          onPointerUp: _up,
          onPointerCancel: (e) => _up(e, cancel: true),
          child: Stack(children: [
            Positioned(
              left: at.dx - r,
              top: at.dy - r,
              child: IgnorePointer(
                child: Opacity(
                  opacity: _live ? 1 : 0.6,
                  child: Container(
                    width: r * 2,
                    height: r * 2,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x33000000),
                      border: Border.all(color: const Color(0x66D8B25A), width: 2),
                    ),
                    child: Center(
                      child: Transform.translate(
                        offset: _knob,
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
                    ),
                  ),
                ),
              ),
            ),
          ]),
        );
      });
}

/// Кнопка действия: показывает, что будет, — поговорить, открыть, собрать… Когда рядом ничего нет — просто «А».
class ActionButton extends StatefulWidget {
  const ActionButton({super.key, required this.ctrl, required this.sheets, this.scale = 1});
  final GameController ctrl;
  final SpriteSheets sheets;
  final double scale;

  @override
  State<ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<ActionButton> {
  bool _down = false;
  final Turn _turn = Turn();

  static const _icons = {
    'Собрать': 'icon:herb',
    'Погладить': 'icon:act_interact',
    'Добыть': 'icon:i_pickaxe',
    'Рыбачить': 'icon:i_rod',
    'Задания': 'icon:scroll',
    'Читать': 'icon:scroll',
    'Кровать': 'icon:moon',
    'Книги': 'icon:book',
    'Манекен': 'icon:i_wood_sword',
    'Открыть': 'obj:chest',
    'Пусто': 'obj:chest',
    'Колодец': 'icon:mana_water',
  };

  @override
  Widget build(BuildContext context) {
    final scale = widget.scale;
    return ValueListenableBuilder<String?>(
      valueListenable: widget.ctrl.actionHint,
      builder: (context, hint, _) {
        final active = hint != null;
        final talk = hint == 'Говорить' || hint == 'Окликнуть';
        final sprite = _icons[hint];
        final Widget face;
        final key = _turn.key(talk ? 'talk' : sprite ?? hint ?? 'a');
        if (talk) {
          face = Icon(Icons.chat_bubble, key: key, size: 28 * scale, color: Pal.bg);
        } else if (hint == 'Осмотреть') {
          face = Icon(Icons.search, key: key, size: 32 * scale, color: Pal.bg);
        } else if (sprite != null) {
          face = SpriteView(key: key, sheets: widget.sheets, sprite: sprite, size: 48 * scale);
        } else {
          face = Text('A',
              key: key,
              style: TextStyle(fontSize: 26 * scale, fontWeight: FontWeight.bold, fontFamily: pixelFont, color: active ? Pal.bg : const Color(0xAA0E1220)));
        }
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
              onTapDown: (_) {
                widget.ctrl.actionRequested = true;
                setState(() => _down = true);
              },
              onTapUp: (_) => setState(() => _down = false),
              onTapCancel: () => setState(() => _down = false),
              child: AnimatedScale(
                scale: _down ? 0.88 : 1,
                duration: const Duration(milliseconds: 80),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 70 * scale,
                  height: 70 * scale,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: active ? const Color(0xE6D8B25A) : const Color(0x55D8B25A),
                    border: Border.all(color: const Color(0xFFF2D890), width: active ? 3 : 2),
                    boxShadow: [if (active) const BoxShadow(color: Color(0x66FFD878), blurRadius: 12, spreadRadius: 1)],
                  ),
                  alignment: Alignment.center,
                  child: AnimatedSwitcher(duration: const Duration(milliseconds: 140), child: face),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Отряд: лица, полоски здоровья и маны. Узкая колонка слева — не залезает на цель и сообщения.
class StatusHud extends StatelessWidget {
  const StatusHud({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  static const double width = 128;

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    final hurt = ctrl.partyHurt;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          onTap: () => ctrl.openMenu('hero'),
          child: Container(
            width: width,
            padding: const EdgeInsets.fromLTRB(5, 3, 7, 5),
            decoration: panelBox(color: const Color(0xCC141A2E), radius: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final c in s.partySheets)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        SpriteView(sheets: sheets, sprite: sheets.faceFor(c.sprite), size: 24),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(children: [
                                Expanded(
                                  child: Text(c.name,
                                      style: const TextStyle(fontSize: 10.5, height: 1.15), maxLines: 1, overflow: TextOverflow.ellipsis),
                                ),
                                Text(c.statPoints > 0 || c.perkPoints > 0 ? '▲${c.level}' : '${c.level}',
                                    style: TextStyle(
                                        fontSize: 10, height: 1.15, color: c.statPoints > 0 || c.perkPoints > 0 ? Pal.gold : Pal.dim)),
                              ]),
                              const SizedBox(height: 1),
                              Bar(value: c.hp, max: c.maxHp, color: c.hp * 3 < c.maxHp ? const Color(0xFFFF7A4A) : Pal.hp, height: 4),
                              const SizedBox(height: 1),
                              Bar(value: c.mp, max: c.maxMp, color: Pal.mp, height: 3),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
        // отряд ранен — рядом появляется кнопка быстрого лечения
        if (hurt > 0.25)
          Padding(
            padding: const EdgeInsets.only(left: 5),
            child: Material(
              color: hurt > 0.5 ? const Color(0xE07A2A2A) : const Color(0xCC1E3A2A),
              shape: const CircleBorder(side: BorderSide(color: Pal.goldDim)),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: ctrl.quickHeal,
                child: const SizedBox(width: 38, height: 38, child: Icon(Icons.healing, size: 20, color: Color(0xFF9AF08A))),
              ),
            ),
          ),
      ],
    );
  }
}

/// Строка сверху: место, время, погода, деньги.
class InfoBar extends StatelessWidget {
  const InfoBar({super.key, required this.ctrl});
  final GameController ctrl;

  static const _weatherIcon = {
    'rain': '🌧', 'storm': '⛈', 'snow': '❄', 'fog': '🌫', 'dust': '🌪', 'leaves': '🍂', 'petals': '🌸',
  };

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    final t = '${(s.clock ~/ 60).toString().padLeft(2, '0')}:${(s.clock % 60).toString().padLeft(2, '0')}';
    final w = ctrl.settings.weather && !ctrl.mapDef.indoor ? _weatherIcon[ctrl.weatherHere()] ?? '' : '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: const Color(0xAA0E1424), borderRadius: BorderRadius.circular(8)),
      child: Text('${ctrl.placeName}  ·  ${ctrl.isNight ? '☾' : '☀'} $t $w  ·  ${s.seasonIcon} ${s.ageText}  ·  ${s.moneyText}',
          maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFFC8CCDA))),
    );
  }
}

/// Цель: что делать и где. Нажатие открывает журнал — там можно выбрать, куда вести стрелку.
class ObjectiveHud extends StatefulWidget {
  const ObjectiveHud({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  State<ObjectiveHud> createState() => _ObjectiveHudState();
}

class _ObjectiveHudState extends State<ObjectiveHud> with SingleTickerProviderStateMixin {
  /// Новая цель: плашка вспыхивает золотом и гаснет.
  late final AnimationController _news = AnimationController(vsync: this, duration: const Duration(milliseconds: 4200), value: 1);

  GameController get ctrl => widget.ctrl;

  @override
  void dispose() {
    _news.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final o = ctrl.state.objective;
    final g = ctrl.goalView;
    if (o.isEmpty && g == null) return const SizedBox.shrink();
    // под заставкой главы и карточкой-подсказкой вспышку не видно — ждём
    if (ctrl.goalNews != ctrl.goalSeen && ctrl.chapterCard == null && ctrl.hint == null) {
      ctrl.goalSeen = ctrl.goalNews;
      _news.forward(from: 0);
    }
    return AnimatedBuilder(animation: _news, builder: (context, _) => _plate(o, g, _news.value));
  }

  Widget _plate(String o, GoalView? g, double t) {
    final glow = t >= 1 ? 0.0 : (1 - t) * (0.62 + 0.38 * math.cos(t * 26));
    final plate = GestureDetector(
      onTap: () => ctrl.openMenu('quests'),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 3, 8, 4),
        decoration: panelBox(
          color: Color.lerp(const Color(0xAA141A2E), const Color(0xF04A3A14), glow)!,
          radius: 6,
          border: Color.lerp(const Color(0x66D8B25A), Pal.gold, glow)!,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (t < 0.85)
              Opacity(
                opacity: ((0.85 - t) / 0.2).clamp(0.0, 1.0),
                child: const Text('Новая цель', style: TextStyle(fontSize: 10, height: 1.3, color: Color(0xFFFFE9A8), fontFamily: pixelFont)),
              ),
            if (g != null)
              Text('➤ ${g.text}${g.where.isEmpty ? '' : '  (${g.where})'}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
            if (o.isNotEmpty)
              Text(o,
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: g == null ? 11.5 : 10.5, height: 1.2, color: g == null ? Pal.text : Pal.dim),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
          ],
        ),
      ),
    );
    if (g?.at == null) return plate;
    return Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
      Flexible(child: plate),
      const SizedBox(width: 4),
      GoButton(ctrl: ctrl),
    ]);
  }
}

/// «Идти»: герой сам идёт к цели по стрелке, через двери и улицы. Ещё раз — стоп.
class GoButton extends StatelessWidget {
  const GoButton({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
        valueListenable: ctrl.autoGoal,
        builder: (context, on, _) => GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ctrl.sound.sfx('page', volume: 0.4);
            ctrl.autoGoal.value = !on;
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 30, minWidth: 44),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            alignment: Alignment.center,
            decoration: panelBox(
              color: on ? const Color(0xE64A3A14) : const Color(0xCC141A2E),
              radius: 6,
              border: on ? Pal.gold : const Color(0x99D8B25A),
            ),
            child: Text(on ? 'Стоп' : 'Идти',
                maxLines: 1, style: const TextStyle(fontSize: 12, color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
          ),
        ),
      );
}

/// Очередь сообщений: на экране не больше [max], остальные ждут. Пока открыта карточка-подсказка — молчат.
class ToastLayer extends StatefulWidget {
  const ToastLayer({super.key, required this.ctrl, required this.sheets, this.max = 2});
  final SpriteSheets sheets;
  final GameController ctrl;
  final int max;

  @override
  State<ToastLayer> createState() => _ToastLayerState();
}

class _ToastLayerState extends State<ToastLayer> {
  Timer? _timer;

  /// Когда сообщение появилось на экране.
  final Map<Toast, DateTime> _since = {};

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(milliseconds: 200), (_) => _step());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _step() {
    if (!mounted) return;
    final list = widget.ctrl.toasts.value;
    if (list.isEmpty) {
      _since.clear();
      return;
    }
    if (widget.ctrl.hint != null || widget.ctrl.chapterCard != null) return;
    final now = DateTime.now();
    // длинная очередь идёт быстрее
    final life = list.length > 5 ? 1500 : list.length > 3 ? 2100 : 3000;
    var changed = false;
    for (final t in list.take(widget.max)) {
      _since.putIfAbsent(t, () {
        changed = true;
        return now;
      });
    }
    final keep = [
      for (final t in list)
        if (_since[t] == null || now.difference(_since[t]!).inMilliseconds < life + t.text.length * 12) t,
    ];
    if (keep.length != list.length) {
      _since.removeWhere((t, _) => !keep.contains(t));
      widget.ctrl.toasts.value = keep;
    } else if (changed) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.ctrl.hint != null || widget.ctrl.chapterCard != null) return const SizedBox.shrink();
    return IgnorePointer(
      child: ValueListenableBuilder<List<Toast>>(
        valueListenable: widget.ctrl.toasts,
        builder: (context, list, _) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final t in list.take(widget.max))
              _ToastCard(key: ValueKey(t.at.microsecondsSinceEpoch ^ t.text.hashCode), toast: t, sheets: widget.sheets),
          ],
        ),
      ),
    );
  }
}


/// Одно всплывающее сообщение: въезжает сверху, у достижений и уровней — свой значок и цвет рамки.
class _ToastCard extends StatelessWidget {
  const _ToastCard({super.key, required this.toast, required this.sheets});
  final Toast toast;
  final SpriteSheets sheets;

  (String, Color) get _style {
    final t = toast.text;
    // у сообщения уже есть свой значок
    if (t.isNotEmpty && t.runes.first > 0x2190) return ('', t.startsWith('🏆') ? Pal.gold : Pal.goldDim);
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
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        constraints: const BoxConstraints(maxWidth: 430),
        decoration: panelBox(radius: 6, border: border),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (itemById[toast.item] case final d?) ...[ItemIcon(sheets: sheets, item: d, size: 28), const SizedBox(width: 8)],
          Flexible(
            child: Text(icon.isEmpty || toast.item != null ? toast.text : '$icon  ${toast.text}',
                textAlign: TextAlign.center, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, height: 1.2)),
          ),
        ]),
      ),
    );
  }
}
