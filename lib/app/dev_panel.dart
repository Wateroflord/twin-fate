/// Меню разработчика: всё, чтобы быстро проверить любую часть игры.
library;

import 'package:flutter/material.dart';

import '../core/enemies.dart';
import '../services/game_controller.dart';
import '../services/world_assets.dart';
import 'theme.dart';

class DevPanel extends StatefulWidget {
  const DevPanel({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  State<DevPanel> createState() => _DevPanelState();
}

class _DevPanelState extends State<DevPanel> {
  GameController get ctrl => widget.ctrl;

  Widget _group(String title, List<Widget> buttons) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
            const SizedBox(height: 6),
            Wrap(spacing: 6, runSpacing: 6, children: buttons),
          ],
        ),
      );

  void _do(VoidCallback f) {
    f();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final s = ctrl.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Карта: ${s.mapId} · x ${s.x.toStringAsFixed(0)}, y ${s.y.toStringAsFixed(0)} · день ${s.day} · глава ${s.chapter}',
            style: const TextStyle(color: Pal.dim, fontSize: 12)),
        const SizedBox(height: 8),
        _group('Телепорт', [
          for (final id in WorldAssets.mapIds) GoldButton(id, dense: true, onTap: () => ctrl.devTeleport(id)),
        ]),
        _group('Глава', [
          GoldButton('1 — Рокси (3 года)', dense: true, onTap: () => _do(() => ctrl.devSetChapter(1))),
          GoldButton('2 — меч и Сильфи (5 лет)', dense: true, onTap: () => _do(() => ctrl.devSetChapter(2))),
          GoldButton('3 — Роа (7 лет)', dense: true, onTap: () => _do(() => ctrl.devSetChapter(3))),
          GoldButton('4 — поместье Бореас', dense: true, onTap: () => _do(() => ctrl.devSetChapter(4))),
          GoldButton('5 — Демонический континент', dense: true, onTap: () => _do(() => ctrl.devSetChapter(5))),
          GoldButton('6 — Ветряной порт', dense: true, onTap: () => _do(() => ctrl.devSetChapter(6))),
          GoldButton('7 — Миллис', dense: true, onTap: () => _do(() => ctrl.devSetChapter(7))),
          GoldButton('8 — Красная Челюсть', dense: true, onTap: () => _do(() => ctrl.devSetChapter(8))),
          GoldButton('9 — Север', dense: true, onTap: () => _do(() => ctrl.devSetChapter(9))),
          GoldButton('10 — Раноа', dense: true, onTap: () => _do(() => ctrl.devSetChapter(10))),
          GoldButton('11 — Бегарит', dense: true, onTap: () => _do(() => ctrl.devSetChapter(11))),
          GoldButton('12 — дом в Шарии', dense: true, onTap: () => _do(() => ctrl.devSetChapter(12))),
          GoldButton('13 — Орстед', dense: true, onTap: () => _do(() => ctrl.devSetChapter(13))),
          GoldButton('14 — Асура', dense: true, onTap: () => _do(() => ctrl.devSetChapter(14))),
          GoldButton('15 — Демонический континент', dense: true, onTap: () => _do(() => ctrl.devSetChapter(15))),
          GoldButton('16 — Бихейрил (финал)', dense: true, onTap: () => _do(() => ctrl.devSetChapter(16))),
        ]),
        _group('Герой', [
          GoldButton('+1 уровень', dense: true, onTap: () => _do(ctrl.devLevelUp)),
          GoldButton('Вся магия и меч', dense: true, onTap: () => _do(ctrl.devLearnAll)),
          GoldButton('+1000 монет', dense: true, onTap: () => _do(ctrl.devMoney)),
          GoldButton('Все языки', dense: true, onTap: () => _do(ctrl.devLanguages)),
          GoldButton('Вылечить', dense: true, onTap: () => _do(ctrl.healParty)),
          GoldButton('Следующий день', dense: true, onTap: () => _do(ctrl.devNewDay)),
          GoldButton('Рудеус в отряд', dense: true, onTap: () => _do(() => ctrl.joinParty('rudeus'))),
          GoldButton('Сильфи в отряд', dense: true, onTap: () => _do(() => ctrl.joinParty('sylphie'))),
        ]),
        _group('Мир', [
          GoldButton('Вернуть монстров и травы', dense: true, onTap: () => _do(ctrl.devResetSpawns)),
          GoldButton(ctrl.noClip ? 'Сквозь стены: ВКЛ' : 'Сквозь стены: выкл', dense: true,
              onTap: () => _do(() => ctrl.noClip = !ctrl.noClip)),
          GoldButton(ctrl.godMode ? 'Бессмертие: ВКЛ' : 'Бессмертие: выкл', dense: true,
              onTap: () => _do(() => ctrl.godMode = !ctrl.godMode)),
        ]),
        _group('Бой с…', [
          for (final g in encounterGroups)
            GoldButton(g.id, dense: true, onTap: () {
              ctrl.closeMenu();
              ctrl.startBattleDev(g.id);
            }),
        ]),
      ],
    );
  }
}
