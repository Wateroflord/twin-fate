/// Лавка, кузница, печь, котёл и доска заданий: слева — живая сценка с хозяином, справа — список.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/items.dart';
import '../core/languages.dart';
import '../services/game_controller.dart';
import 'mini_stage.dart';
import 'theme.dart';

enum KeeperKind { shop, forge, stove, cauldron, board }

/// Что говорит хозяин: встречает, продал, купил у тебя.
const Map<KeeperKind, (List<String>, List<String>, List<String>)> _lines = {
  KeeperKind.shop: (
    ['Смотри, щупай, спрашивай.', 'Всё свежее. Ну… почти всё.', 'Для хороших людей — честная цена.', 'Заходи, не стой на пороге!', 'Чего душа просит?'],
    ['Отличный выбор!', 'Заверну покрепче.', 'Вещь добрая. Береги.', 'Носи на здоровье!', 'С лёгкой рукой!'],
    ['Беру. По рукам.', 'За такой ко мне вчера приходили.', 'Пригодится.', 'Хм… Ладно, уговорил.'],
  ),
  KeeperKind.forge: (
    ['Железо ждать не любит. Что куём?', 'Не стой близко — искры.', 'Покажи-ка клинок. Хм. Видали и хуже.', 'Уголь горит, молот в руке. Говори.'],
    ['Держи. Ещё тёплая работа.', 'Вот это — вещь.', 'Звенит чисто. Слышишь?', 'За такое не стыдно и подпись поставить.'],
    ['Держи. Ещё тёплая работа.', 'Вот это — вещь.'],
  ),
  KeeperKind.stove: (
    ['Огонь ровный. Можно начинать.', 'Пахнет дымом и хлебом.', 'Рудеус сказал: главное — не солить дважды.'],
    ['Готово! Горячо!', 'Пахнет — с ума сойти.', 'Кажется, даже не пригорело.', 'Рудеус уже тянется с ложкой.'],
    ['Готово! Горячо!'],
  ),
  KeeperKind.cauldron: (
    ['Булькает. Это хорошо или плохо?', 'Травы — по часовой стрелке. Всегда.', 'Главное — не нюхать прямо над котлом.'],
    ['Цвет правильный!', 'Не взорвалось. Успех.', 'Ещё капля… есть!', 'Рокси поставила бы «отлично».'],
    ['Цвет правильный!'],
  ),
  KeeperKind.board: (
    ['Бери, что по силам.', 'Награда — после дела, не раньше.', 'Свежие листки повесили утром.', 'Живыми возвращайтесь.'],
    ['Записано. Удачи.', 'Отмечено в книге.', 'Хорошая работа.'],
    ['Записано. Удачи.', 'Хорошая работа.'],
  ),
};

class KeeperFrame extends StatefulWidget {
  const KeeperFrame({
    super.key,
    required this.ctrl,
    required this.sheets,
    required this.kind,
    required this.title,
    required this.onClose,
    required this.children,
    this.tabs,
    this.goods = const [],
  });
  final GameController ctrl;
  final SpriteSheets sheets;
  final KeeperKind kind;
  final String title;
  final VoidCallback onClose;
  final List<Widget> children;
  final Widget? tabs;

  /// Что разложено на прилавке.
  final List<String> goods;

  @override
  State<KeeperFrame> createState() => _KeeperFrameState();
}

class _KeeperFrameState extends State<KeeperFrame> with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker((now) {
    _t.value = now.inMicroseconds / 1e6;
    _noise();
  });
  final ValueNotifier<double> _t = ValueNotifier(0);
  final math.Random _rnd = math.Random();
  double _joyAt = -9;
  int _money = 0, _bag = 0;
  late String _say = _pick(_lines[widget.kind]!.$1);

  GameController get ctrl => widget.ctrl;
  int _beat = 0;

  /// Негромкие звуки места: молот о наковальню, бульканье котла.
  void _noise() {
    final every = switch (widget.kind) { KeeperKind.forge => 1.15, KeeperKind.cauldron => 0.9, _ => 0.0 };
    if (every == 0) return;
    final b = (_t.value / every).floor();
    if (b == _beat) return;
    _beat = b;
    if (widget.kind == KeeperKind.forge) {
      ctrl.sound.sfx('clank', volume: 0.16, rate: 0.85 + 0.1 * (b % 3));
    } else if (_rnd.nextInt(3) > 0) {
      ctrl.sound.sfx('bubble', volume: 0.22, rate: 0.8 + 0.4 * _rnd.nextDouble());
    }
  }

  int _count() => ctrl.state.items.values.fold(0, (a, b) => a + b);

  String _pick(List<String> from) => _tongue(from[_rnd.nextInt(from.length)]);

  /// На Демоническом континенте и у зверолюдов хозяева говорят на своём языке.
  String _tongue(String s) {
    if (widget.kind == KeeperKind.stove || widget.kind == KeeperKind.cauldron) return s;
    final id = ctrl.state.mapId;
    final lang = id.startsWith('rik') || id == 'wind_port' || id.startsWith('port_') ? 'demon' : (id == 'doldia' ? 'beast' : null);
    return lang == null || ctrl.state.lang(lang) >= fluent ? s : garble(s, lang, ctrl.state.lang(lang));
  }

  @override
  void initState() {
    super.initState();
    _money = ctrl.state.money;
    _bag = _count();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(KeeperFrame old) {
    super.didUpdateWidget(old);
    // купили, продали, сковали, сварили — хозяин отзывается
    final m = ctrl.state.money, n = _count();
    if (m == _money && n == _bag) return;
    _say = _pick(m > _money ? _lines[widget.kind]!.$3 : _lines[widget.kind]!.$2);
    _joyAt = _t.value;
    _money = m;
    _bag = n;
  }

  @override
  Widget build(BuildContext context) {
    var k = ctrl.keeper;
    if (widget.kind == KeeperKind.board) {
      // у доски — регистратор этой гильдии, если он тут есть
      k = null;
      for (final n in ctrl.mapDef.npcs) {
        if (n.id.contains('clerk') || n.sprite == 'clerk') k = (n.name, n.sprite);
      }
    }
    final self = widget.kind == KeeperKind.stove || widget.kind == KeeperKind.cauldron;
    final (name, sprite) = self
        ? (ctrl.state.heroName, ctrl.state.hero.sprite)
        : (k ?? switch (widget.kind) { KeeperKind.forge => ('Кузнец', 'smith'), KeeperKind.board => ('Гильдия', 'clerk'), _ => ('Торговец', 'merchant') });
    final place = GameController.backdropOf(ctrl.state.mapId, ctrl.mapDef);
    return MiniStage(
      ctrl: ctrl,
      kind: widget.kind == KeeperKind.board ? 'guild' : place,
      dim: 0.30,
      horizon: 0.52,
      child: LayoutBuilder(builder: (context, box) {
        final left = (box.maxWidth * 0.30).clamp(150.0, 270.0);
        return Stack(children: [
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: left + MediaQuery.paddingOf(context).left,
            child: CustomPaint(painter: _KeeperPainter(this, sprite)),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 10, 8),
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  width: left - 8,
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: Container(
                      padding: const EdgeInsets.fromLTRB(10, 5, 10, 7),
                      decoration: panelBox(color: const Color(0xE8141A2C)),
                      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(name, style: const TextStyle(color: Pal.gold, fontSize: 13.5, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
                        const SizedBox(height: 2),
                        Text(_say, style: const TextStyle(fontSize: 13, height: 1.2)),
                      ]),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.fromLTRB(12, 4, 8, 8),
                    decoration: panelBox(color: const Color(0xF0121828)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Row(children: [
                        Expanded(
                          child: Text(widget.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 15.5)),
                        ),
                        IconButton(visualDensity: VisualDensity.compact, onPressed: widget.onClose, icon: const Icon(Icons.close, color: Pal.gold)),
                      ]),
                      if (widget.tabs != null) Padding(padding: const EdgeInsets.only(bottom: 6), child: widget.tabs),
                      Expanded(child: ListView(padding: const EdgeInsets.only(right: 4), children: widget.children)),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
        ]);
      }),
    );
  }
}

class _KeeperPainter extends CustomPainter {
  _KeeperPainter(this.st, this.sprite) : super(repaint: st._t);
  final _KeeperFrameState st;
  final String sprite;

  @override
  void paint(Canvas c, Size z) {
    final w = z.width, h = z.height, t = st._t.value, a = st.widget.sheets, kind = st.widget.kind;
    final px = Paint()
      ..filterQuality = FilterQuality.none
      ..isAntiAlias = false;
    final joy = t - st._joyAt;
    final hop = joy < 0.7 ? math.sin(joy / 0.35 * math.pi).abs() : 0.0;

    void object(String name, double x, double foot, double k) {
      final src = a.objectSrc(name);
      if (src == null) return;
      c.drawOval(Rect.fromCenter(center: Offset(x, foot - k), width: src.width * k * 0.9, height: k * 5), Paint()..color = const Color(0x50000000));
      c.drawImageRect(a.objects, src, Rect.fromLTWH((x - src.width * k / 2).roundToDouble(), (foot - src.height * k).roundToDouble(), src.width * k, src.height * k), px);
    }

    void actor(double x, double foot, {int frame = 0}) {
      final k = math.max(2.0, (h * 0.34 / 16).floorToDouble());
      c.drawOval(Rect.fromCenter(center: Offset(x, foot), width: k * 12, height: k * 3), Paint()..color = const Color(0x55000000));
      a.draw(c, sprite, Rect.fromLTWH((x - 8 * k).roundToDouble(), (foot - 16 * k - hop * k * 2.2 + math.sin(t * 2) * k * 0.2).roundToDouble(), 16 * k, 16 * k), frame: frame);
    }

    void puff(double x, double y, Color col, {int n = 6, double rise = 0.30}) {
      for (var i = 0; i < n; i++) {
        final p = (t * 0.35 + i / n) % 1;
        final s = (3 + 9 * p).roundToDouble();
        c.drawRect(Rect.fromCenter(center: Offset((x + math.sin(i * 2.1 + p * 4) * 13).roundToDouble(), (y - p * h * rise).roundToDouble()), width: s, height: s),
            Paint()..color = col.withValues(alpha: (1 - p) * 0.42));
      }
    }

    void glow(Offset o, double r, Color col) =>
        c.drawCircle(o, r, Paint()..shader = RadialGradient(colors: [col, col.withValues(alpha: 0)]).createShader(Rect.fromCircle(center: o, radius: r)));

    final fl = 0.85 + 0.10 * math.sin(t * 8) + 0.05 * math.sin(t * 13);
    switch (kind) {
      case KeeperKind.shop:
        actor(w * 0.50, h * 0.80);
        // прилавок с товаром
        final top = h * 0.73;
        void r(double x, double y, double ww, double hh, Color col) => c.drawRect(Rect.fromLTWH(x, y, ww, hh), Paint()..color = col);
        r(w * 0.05, top - 2, w * 0.90, 16, const Color(0xFF1E120C));
        r(w * 0.05 + 2, top, w * 0.90 - 4, 5, const Color(0xFFD8A468));
        r(w * 0.05 + 2, top + 5, w * 0.90 - 4, 7, const Color(0xFFA8703E));
        r(w * 0.08, top + 14, w * 0.84, h - top, const Color(0xFF6A4228));
        for (var i = 0; i < 6; i++) {
          r(w * 0.08 + w * 0.84 / 6 * i, top + 14, 2, h - top, const Color(0xFF48290F));
          r(w * 0.08 + w * 0.84 / 6 * i + 2, top + 14, 2, h - top, const Color(0xFF82553A));
        }
        r(w * 0.08, top + 14, w * 0.84, 5, const Color(0x55000000));
        final goods = st.widget.goods.where((g) => itemById.containsKey(g)).take(4).toList();
        for (final (i, g) in goods.indexed) {
          final x = w * (0.50 + (i - (goods.length - 1) / 2) * 0.21);
          a.draw(c, 'icon:i_$g', Rect.fromLTWH((x - 18).roundToDouble(), (top - 31).roundToDouble(), 36, 36), paint: px);
        }
      case KeeperKind.forge:
        final o = Offset(w * 0.27, h * 0.72);
        object('forge', w * 0.27, h * 0.86, 3);
        glow(o, w * 0.42 * fl, const Color(0x66FF8A30));
        // удар молота раз в секунду с лишним
        final beat = (t % 1.15) / 1.15;
        final hit = beat < 0.16;
        actor(w * 0.68, h * 0.88, frame: hit ? 17 : 4);
        final anvil = Offset(w * 0.47, h * 0.94);
        void b(double x, double y, double ww, double hh, Color col) => c.drawRect(Rect.fromLTWH(anvil.dx + x * 3, anvil.dy + y * 3, ww * 3, hh * 3), Paint()..color = col);
        b(-9, -11, 18, 6, const Color(0xFF14161E));
        b(-8, -10, 16, 2, const Color(0xFFB4BECC));
        b(-8, -8, 16, 2, const Color(0xFF6A7488));
        b(-4, -5, 8, 4, const Color(0xFF3A4152));
        b(-7, -1, 14, 3, const Color(0xFF14161E));
        b(-6, -1, 12, 2, const Color(0xFF525C70));
        b(-3, -11, 7, 1, Color.lerp(const Color(0xFFFF7A28), const Color(0xFFFFE08A), hit ? 1 : 0.3 * fl)!);
        if (beat < 0.45) {
          final p = beat / 0.45;
          final rr = math.Random((t / 1.15).floor());
          for (var i = 0; i < 12; i++) {
            final ang = -math.pi * (0.1 + 0.8 * rr.nextDouble()), v = 30 + 60 * rr.nextDouble();
            final q = anvil.translate(math.cos(ang) * v * p, -33 + math.sin(ang) * v * p + 70 * p * p);
            c.drawRect(Rect.fromCenter(center: q, width: 3, height: 3), Paint()..color = Color.lerp(const Color(0xFFFFF4B0), const Color(0xFFFF6A20), p)!.withValues(alpha: 1 - p));
          }
        }
      case KeeperKind.stove:
        object('oven', w * 0.30, h * 0.92, 6);
        glow(Offset(w * 0.30, h * 0.80), w * 0.34 * fl, const Color(0x55FF9A40));
        puff(w * 0.30, h * 0.66, const Color(0xFFF0F0F4));
        actor(w * 0.70, h * 0.93, frame: 4);
      case KeeperKind.cauldron:
        object('cauldron', w * 0.32, h * 0.93, 6);
        glow(Offset(w * 0.32, h * 0.72), w * 0.36 * fl, joy < 1.4 ? const Color(0x88C8FF90) : const Color(0x558AF0C0));
        puff(w * 0.32, h * 0.68, joy < 1.4 ? const Color(0xFFE8FFB0) : const Color(0xFF9AF0C8), n: 9, rise: 0.36);
        actor(w * 0.74, h * 0.93, frame: 4);
      case KeeperKind.board:
        object('board', w * 0.28, h * 0.88, 6);
        actor(w * 0.72, h * 0.93);
    }
    if (joy < 0.8) {
      final r = math.Random(2);
      for (var i = 0; i < 10; i++) {
        final ang = r.nextDouble() * math.pi * 2, v = joy * 90 * (0.5 + r.nextDouble());
        final o = Offset(w * 0.6 + math.cos(ang) * v, h * 0.62 + math.sin(ang) * v * 0.7);
        final s = 5 * (1 - joy / 0.8);
        final p = Paint()..color = Color.fromRGBO(255, 226, 130, 1 - joy / 0.8);
        c.drawRect(Rect.fromCenter(center: o, width: s * 2, height: s * 0.6), p);
        c.drawRect(Rect.fromCenter(center: o, width: s * 0.6, height: s * 2), p);
      }
    }
  }

  @override
  bool shouldRepaint(_KeeperPainter old) => true;
}
