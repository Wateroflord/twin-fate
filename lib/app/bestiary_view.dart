/// Бестиарий: все противники картинками, незнакомые — тёмными силуэтами. Справа — выбранный, живьём и в своём краю.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../content/goals.dart';
import '../content/world.dart' show mapDefs;
import '../core/enemies.dart';
import '../core/items.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'theme.dart';

/// Где враг встречается первым: пейзаж для его картинки.
final Map<String, String> _homeBg = () {
  final m = <String, String>{};
  for (final g in encounterGroups) {
    for (final e in g.enemies) {
      m.putIfAbsent(e, () => g.bg);
    }
  }
  return m;
}();

class BestiaryView extends StatefulWidget {
  const BestiaryView({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<BestiaryView> createState() => _BestiaryViewState();
}

class _BestiaryViewState extends State<BestiaryView> {
  static String _kind = 'all';
  static String? _sel;

  Map<String, int> get _seen => widget.ctrl.state.bestiary;

  static String _kindOf(EnemyDef e) => e.sprite.startsWith('boss:') ? 'boss' : (e.sprite.startsWith('mob:') ? 'mob' : 'folk');

  @override
  Widget build(BuildContext context) {
    final list = [for (final e in enemies) if (_kind == 'all' || _kindOf(e) == _kind) e];
    final known = enemies.where((e) => _seen.containsKey(e.id)).toList();
    var sel = _sel == null ? null : enemyById[_sel];
    sel ??= known.isEmpty ? null : known.last;
    return Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(
            height: 36,
            child: ListView(scrollDirection: Axis.horizontal, children: [
              for (final (id, title) in const [('all', 'Все'), ('mob', 'Звери'), ('boss', 'Великаны'), ('folk', 'Люди')])
                Padding(
                  padding: const EdgeInsets.only(right: 5),
                  child: ChoiceChip(
                    label: Text(id == 'all' ? 'Все ${known.length}/${enemies.length}' : title, style: const TextStyle(fontSize: 12)),
                    showCheckmark: false,
                    visualDensity: VisualDensity.compact,
                    selected: _kind == id,
                    onSelected: (_) => setState(() => _kind = id),
                  ),
                ),
            ]),
          ),
          const SizedBox(height: 4),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.only(bottom: 10, right: 4),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 72, mainAxisSpacing: 5, crossAxisSpacing: 5),
              itemCount: list.length,
              itemBuilder: (context, i) => _tile(list[i], list[i].id == sel?.id),
            ),
          ),
        ]),
      ),
      const SizedBox(width: 8),
      SizedBox(
        width: 268,
        child: sel == null
            ? const Center(child: Text('Побеждённые враги\nпоявятся здесь.', textAlign: TextAlign.center, style: TextStyle(color: Pal.dim)))
            : _details(sel),
      ),
    ]);
  }

  Widget _tile(EnemyDef e, bool on) {
    final seen = _seen.containsKey(e.id);
    final folk = _kindOf(e) == 'folk';
    return GestureDetector(
      onTap: () => setState(() => _sel = e.id),
      child: Container(
        decoration: BoxDecoration(
          color: seen ? const Color(0xFF26314E) : const Color(0xFF10141F),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? Pal.gold : (seen ? const Color(0xFF4A5878) : const Color(0xFF262C40)), width: on ? 2 : 1.5),
        ),
        alignment: Alignment.center,
        child: !seen && folk
            ? const Text('?', style: TextStyle(fontSize: 26, color: Color(0xFF3A4260), fontWeight: FontWeight.bold, fontFamily: pixelFont))
            : LayoutBuilder(builder: (context, box) {
                // у зверей вокруг рисунка пустые поля — берём их вдвое крупнее и прячем края
                final size = e.sprite.startsWith('mob:') ? 64.0 : box.maxWidth - 8;
                return ClipRect(
                  child: OverflowBox(
                    maxWidth: size,
                    maxHeight: size,
                    child: SpriteView(sheets: widget.sheets, sprite: e.sprite, size: size, tint: seen ? null : const Color(0xFF05070C)),
                  ),
                );
              }),
      ),
    );
  }

  /// Где водится — и кнопка «Найти», если дотуда можно дойти.
  List<Widget> _where(EnemyDef e) {
    final ctrl = widget.ctrl, s = ctrl.state;
    final maps = enemyMaps(e.id);
    if (maps.isEmpty) return const [];
    final known = [for (final m in maps) if (s.flag('visited_$m')) mapDefs[m]!.name.split(' · ').first].toSet().toList();
    final src = enemySource(s, e.id, e.name);
    return [
      const SizedBox(height: 4),
      Text(
        known.isEmpty ? 'Водится там, где ты ещё не был.' : 'Водится: ${known.take(4).join(', ')}${known.length > 4 ? ' и ещё ${known.length - 4}' : ''}.',
        style: const TextStyle(fontSize: 12, height: 1.25, color: Color(0xFFBFD8F0)),
      ),
      if (known.isNotEmpty && !(src?.$2 ?? false))
        Text(src == null ? 'Сейчас никого: монстры вернутся через день-другой.' : 'Пешком отсюда не дойти: загляни в карту мира.',
            style: const TextStyle(fontSize: 11.5, height: 1.3, color: Pal.dim)),
    ];
  }

  Widget _details(EnemyDef e) {
    final n = _seen[e.id] ?? 0;
    const small = TextStyle(fontSize: 12, height: 1.25);
    Widget stat(IconData i, String t, int v) => Expanded(
          child: Column(children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(i, size: 12, color: Pal.goldDim),
                const SizedBox(width: 3),
                Text('$v', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, fontFamily: pixelFont, height: 1.1)),
              ]),
            ),
            Text(t, maxLines: 1, style: const TextStyle(fontSize: 9.5, color: Pal.dim, height: 1.1)),
          ]),
        );
    return Container(
      decoration: panelBox(color: Pal.panel2),
      padding: const EdgeInsets.all(5),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: SizedBox(
            height: 118,
            child: Stack(fit: StackFit.expand, children: [
              _Portrait(key: ValueKey(e.id), sheets: widget.sheets, enemy: e, known: n > 0),
              if (enemySource(widget.ctrl.state, e.id, e.name)?.$2 ?? false)
                Positioned(
                  right: 5,
                  bottom: 5,
                  child: GoldButton('Найти', dense: true, icon: Icons.search, onTap: () {
                    widget.ctrl.hunt(e.id);
                    widget.ctrl.closeMenu();
                    widget.ctrl.autoGoal.value = true;
                  }),
                ),
            ]),
          ),
        ),
        const SizedBox(height: 5),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 5),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(n > 0 ? e.name : '???', style: const TextStyle(fontWeight: FontWeight.bold, fontFamily: pixelFont, fontSize: 14, color: Pal.gold)),
              if (n == 0)
                const Text('Ещё не встречался. Победи — и страница откроется.', style: TextStyle(fontSize: 12, color: Pal.dim))
              else ...[
                Text(e.desc, style: small.copyWith(color: const Color(0xFFC8CCDC))),
                const SizedBox(height: 5),
                Row(children: [
                  stat(Icons.favorite, 'здоровье', e.hp),
                  stat(Icons.gavel, 'атака', e.atk),
                  stat(Icons.shield, 'защита', e.def),
                  stat(Icons.blur_on, 'от магии', e.mres),
                  stat(Icons.speed, 'ловкость', e.agi),
                ]),
                const SizedBox(height: 5),
                if (n >= 2) ...[
                  Text('Ходы: ${e.pattern.map((m) => m.name).join(' → ')}', style: small.copyWith(color: const Color(0xFFFFE0A0))),
                  if (e.weak.isNotEmpty) Text('Слаб к: ${e.weak.map((w) => w.title.toLowerCase()).join(', ')}', style: small.copyWith(color: const Color(0xFF9AE0A0))),
                  if (e.resist.isNotEmpty) Text('Стоек к: ${e.resist.map((w) => w.title.toLowerCase()).join(', ')}', style: small.copyWith(color: const Color(0xFFF0B0A0))),
                ] else
                  const Text('Победи ещё раз — узнаешь его ходы и слабости.', style: TextStyle(fontSize: 12, color: Pal.dim)),
                if (e.drops.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                      const Text('Добыча:', style: TextStyle(fontSize: 12, color: Pal.dim)),
                      for (final id in e.drops.keys)
                        if (itemById[id] case final d?) Tooltip(message: d.name, triggerMode: TooltipTriggerMode.tap, child: ItemIcon(sheets: widget.sheets, item: d, size: 28)),
                    ]),
                  ),
                Text('Побеждено: $n', style: const TextStyle(fontSize: 11.5, color: Pal.dim, height: 1.6)),
              ],
              ..._where(e),
            ]),
          ),
        ),
      ]),
    );
  }
}

/// Живая картинка: пейзаж и противник в движении.
class _Portrait extends StatefulWidget {
  const _Portrait({super.key, required this.sheets, required this.enemy, required this.known});
  final SpriteSheets sheets;
  final EnemyDef enemy;
  final bool known;

  @override
  State<_Portrait> createState() => _PortraitState();
}

class _PortraitState extends State<_Portrait> with SingleTickerProviderStateMixin {
  final ValueNotifier<double> _t = ValueNotifier(0);
  late final Ticker _ticker = createTicker((d) => _t.value = d.inMicroseconds / 1e6);
  final Scenery _scenery = Scenery();

  @override
  void initState() {
    super.initState();
    _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _t.dispose();
    _scenery.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _PortraitPainter(this));
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.st) : super(repaint: st._t);
  final _PortraitState st;

  @override
  void paint(Canvas c, Size z) {
    final e = st.widget.enemy, a = st.widget.sheets, t = st._t.value;
    if (!st.widget.known) {
      c.drawRect(Offset.zero & z, Paint()..color = const Color(0xFF0C0F18));
      if (e.sprite.startsWith('char:')) return;
    } else {
      st._scenery.paint(c, z, _homeBg[e.id] ?? 'field', hour: 13, season: 1, horizon: 0.5, t: t);
    }
    final nat = a.naturalSize(e.sprite);
    final fit = z.height * 0.86 / nat.height;
    final k = math.min(e.sprite.startsWith('boss:') ? 3.0 : 4.0, fit >= 2 ? fit.floorToDouble() : (fit * 2).floorToDouble() / 2);
    final foot = z.height * 0.95, w = nat.width * k, h = nat.height * k;
    c.drawOval(Rect.fromCenter(center: Offset(z.width / 2, foot - 2), width: w * 0.62, height: math.max(6, k * 4)), Paint()..color = const Color(0x55000000));
    final frame = e.sprite.startsWith('mob:') ? (t * 5).floor() % 4 : (e.sprite.startsWith('boss:') ? (t * 7).floor() : 0);
    a.draw(c, e.sprite, Rect.fromLTWH(((z.width - w) / 2).roundToDouble(), (foot - h).roundToDouble(), w, h),
        frame: frame,
        paint: Paint()
          ..filterQuality = FilterQuality.none
          ..isAntiAlias = false
          ..colorFilter = st.widget.known ? null : const ColorFilter.mode(Color(0xFF1C2233), BlendMode.srcATop));
  }

  @override
  bool shouldRepaint(_PortraitPainter old) => old.st != st;
}
