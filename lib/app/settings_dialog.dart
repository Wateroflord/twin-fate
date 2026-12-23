/// Настройки: слева разделы, справа — что в них. Всё видно без долгой прокрутки.
library;

import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'theme.dart';

Future<void> showSettingsDialog(BuildContext context, GameController ctrl) async {
  ctrl.sound.sfx('menu', volume: 0.5);
  await showDialog<void>(
    context: context,
    builder: (_) => Dialog(
      insetPadding: const EdgeInsets.all(14),
      backgroundColor: Colors.transparent,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 720, maxHeight: 460),
        child: SettingsView(ctrl: ctrl),
      ),
    ),
  );
  // закрыли кнопкой, пальцем мимо окна или «назад» — всё равно сохраняем
  ctrl.applySettings();
}

class SettingsView extends StatefulWidget {
  const SettingsView({super.key, required this.ctrl});
  final GameController ctrl;

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  static const _tabs = [
    ('Управление', Icons.gamepad),
    ('Бой', Icons.sports_martial_arts),
    ('Разговоры', Icons.chat_bubble),
    ('Звук', Icons.volume_up),
    ('Картинка', Icons.landscape),
    ('Для тестов', Icons.build),
  ];
  static int _last = 0;
  int _tab = _last;

  GameController get ctrl => widget.ctrl;

  void _set(VoidCallback f) => setState(f);

  @override
  Widget build(BuildContext context) => Material(
        color: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          decoration: panelBox(color: Pal.panel),
          child: Column(children: [
            Row(children: [
              const SizedBox(width: 4),
              const Expanded(
                child: Text('Настройки', style: TextStyle(color: Pal.gold, fontSize: 16, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
              ),
              GoldButton('Готово', dense: true, icon: Icons.check, onTap: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 6),
            Expanded(
              child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                SizedBox(
                  width: 142,
                  child: ListView(padding: EdgeInsets.zero, children: [
                    for (final (i, t) in _tabs.indexed) _tabButton(i, t.$1, t.$2),
                  ]),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ListView(key: ValueKey(_tab), padding: const EdgeInsets.only(right: 4), children: _page()),
                ),
              ]),
            ),
          ]),
        ),
      );

  Widget _tabButton(int i, String t, IconData icon) {
    final on = _tab == i;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => _set(() {
        if (!on) ctrl.sound.sfx('page', volume: 0.4);
        _tab = _last = i;
      }),
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 9),
        decoration: BoxDecoration(
          color: on ? const Color(0xFF2E3A64) : const Color(0x55202A48),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: on ? Pal.gold : const Color(0x22D8B25A)),
        ),
        child: Row(children: [
          Icon(icon, size: 17, color: on ? Pal.gold : Pal.dim),
          const SizedBox(width: 8),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(t, maxLines: 1, style: TextStyle(fontSize: 13.5, color: on ? const Color(0xFFFFE6B0) : Pal.text)),
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _page() {
    final s = ctrl.settings;
    void volumes() => ctrl.sound.setVolumes(s.musicVolume, s.sfxVolume);
    return switch (_tab) {
      0 => [
          _switch('Ходить по нажатию', 'Нажми на землю или человека — герой дойдёт сам', s.tapWalk, (v) => s.tapWalk = v),
          _switch('Джойстик под пальцем', 'Появляется там, где потянул. Выключи — будет только в углу', s.floatStick, (v) => s.floatStick = v),
          _slider('Размер джойстика и кнопки', s.joystickScale, 0.7, 1.5, 8, (v) => s.joystickScale = v,
              tail: SizedBox(
                height: 84,
                child: Center(
                  child: Container(
                    width: 52 * s.joystickScale,
                    height: 52 * s.joystickScale,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: const Color(0x33000000),
                      border: Border.all(color: const Color(0x99D8B25A), width: 2),
                    ),
                    child: Container(
                      width: 22 * s.joystickScale,
                      height: 22 * s.joystickScale,
                      decoration: const BoxDecoration(shape: BoxShape.circle, color: Color(0xFFD8B25A)),
                    ),
                  ),
                ),
              )),
          _switch('Вибрация', 'Лёгкая — с ударами, находками и новыми уровнями', s.vibration, (v) {
            s.vibration = v;
            ctrl.sound.haptics = v;
            if (v) ctrl.sound.sfx('clank', volume: 0.5);
          }),
          _switch('Подсказки новичку', 'Карточки при первой встрече с новым', s.tips, (v) => s.tips = v),
        ],
      1 => [
          _choice('Сложность', const ['Лёгкая', 'Обычная', 'Сложная'], s.difficulty, (v) => s.difficulty = v,
              note: const [
                'Враги слабее на 15–20%. Для тех, кто пришёл за сюжетом.',
                'Как задумано.',
                'Враги на 15–25% сильнее, зато опыта на 15% больше.',
              ][s.difficulty]),
          _choice('Скорость', const ['×1', '×2', '×3'], s.battleSpeed - 1, (v) => s.battleSpeed = v + 1,
              note: 'На ×3 раунды идут сами, без кнопки «Дальше». Переключается и прямо в бою.'),
          _switch('Точные нажатия', 'Кольцо вокруг цели: нажми вовремя — ударишь сильнее или отобьёшь удар', s.timing, (v) => s.timing = v),
        ],
      2 => [
          _slider('Размер текста', s.textScale, 0.8, 1.4, 6, (v) => s.textScale = v,
              tail: Container(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 9),
                decoration: panelBox(color: Pal.panel2),
                child: MediaQuery(
                  data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(s.textScale)),
                  child: const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Рудеус', style: TextStyle(color: Pal.gold, fontFamily: pixelFont, fontWeight: FontWeight.bold, fontSize: 13)),
                    Text('В этой жизни я постараюсь по-настоящему.', style: TextStyle(fontSize: 15, height: 1.3)),
                  ]),
                ),
              )),
          _switch('Текст по буквам', 'Реплики печатаются. Нажатие — показать сразу', s.typewriter, (v) => s.typewriter = v),
          if (s.typewriter) _choice('Скорость текста', const ['Медленно', 'Обычно', 'Быстро'], s.textSpeed, (v) => s.textSpeed = v),
          _switch('Голоса персонажей', 'У каждого свой «голосок», пока он говорит', s.voices, (v) => s.voices = v),
        ],
      3 => [
          _slider('Музыка', s.musicVolume, 0, 1, 10, (v) {
            s.musicVolume = v;
            volumes();
          }),
          _slider('Звуки', s.sfxVolume, 0, 1, 10, (v) {
            s.sfxVolume = v;
            volumes();
          }, onEnd: () => ctrl.sound.sfx('coin')),
        ],
      4 => [
          _choice('Камера', const ['Дальше', 'Обычно', 'Ближе'], s.cameraZoom, (v) => s.cameraZoom = v,
              note: 'Дальше — видно больше улицы, ближе — крупнее герои.'),
          _switch('Мини-карта', 'В углу экрана. Нажмёшь на неё — откроется план города', s.minimap, (v) => s.minimap = v),
          _switch('Погода и частицы', 'Дождь, снег, листья, светлячки, блики на воде. Выключи, если телефон греется', s.weather, (v) => s.weather = v),
          _switch('Тряска экрана', 'От сильных ударов и взрывов', s.screenShake, (v) => s.screenShake = v),
        ],
      _ => [
          _switch('Меню разработчика', 'Телепорт, уровни, бои, главы — чтобы быстро посмотреть любое место игры', s.devMenu, (v) => s.devMenu = v),
        ],
    };
  }

  Widget _card(Widget child) => Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.fromLTRB(12, 7, 8, 8),
        decoration: BoxDecoration(
          color: const Color(0x66202A48),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: const Color(0x22D8B25A)),
        ),
        child: child,
      );

  static const _title = TextStyle(fontSize: 14);
  static const _note = TextStyle(fontSize: 11.5, height: 1.25, color: Pal.dim);

  Widget _switch(String title, String note, bool value, void Function(bool) on) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _set(() {
          ctrl.sound.sfx('move', volume: 0.35);
          on(!value);
        }),
        child: _card(Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: _title),
              Text(note, style: _note),
            ]),
          ),
          const SizedBox(width: 8),
          _PixelSwitch(on: value),
        ])),
      );

  Widget _slider(String title, double value, double min, double max, int steps, void Function(double) on, {VoidCallback? onEnd, Widget? tail}) =>
      _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(title, style: _title)),
          Text('${(value * 100).round()}%', style: const TextStyle(fontSize: 13, color: Pal.gold, fontFamily: pixelFont, fontWeight: FontWeight.bold)),
          const SizedBox(width: 6),
        ]),
        SliderTheme(
          data: SliderTheme.of(context).copyWith(
            trackHeight: 5,
            activeTrackColor: Pal.gold,
            inactiveTrackColor: const Color(0xFF10141F),
            thumbColor: const Color(0xFFF2D890),
            activeTickMarkColor: Colors.transparent,
            inactiveTickMarkColor: const Color(0x55D8B25A),
          ),
          child: Slider(value: value, min: min, max: max, divisions: steps, onChanged: (v) => _set(() => on(v)), onChangeEnd: (_) => onEnd?.call()),
        ),
        ?tail,
      ]));

  Widget _choice(String title, List<String> names, int value, void Function(int) on, {String? note}) =>
      _card(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(title, style: _title),
        const SizedBox(height: 5),
        Row(children: [
          for (final (i, n) in names.indexed) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _set(() {
                  ctrl.sound.sfx('move', volume: 0.35);
                  on(i);
                }),
                child: Container(
                  height: 34,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  decoration: panelBox(
                      color: value == i ? const Color(0xFF4A3A14) : const Color(0xFF141A2E),
                      radius: 5,
                      border: value == i ? Pal.gold : const Color(0x44D8B25A)),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(n,
                        maxLines: 1,
                        style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            fontFamily: pixelFont,
                            color: value == i ? const Color(0xFFFFE6B0) : Pal.dim)),
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(width: 4),
        ]),
        if (note != null) Padding(padding: const EdgeInsets.only(top: 5), child: Text(note, style: _note)),
      ]));
}

/// Пиксельный переключатель.
class _PixelSwitch extends StatelessWidget {
  const _PixelSwitch({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        width: 46,
        height: 24,
        padding: const EdgeInsets.all(3),
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        decoration: BoxDecoration(
          color: on ? const Color(0xFF5A8A3A) : const Color(0xFF10141F),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: on ? const Color(0xFFB8E070) : const Color(0xFF4A5068), width: 1.5),
        ),
        child: Container(width: 15, height: 15, color: on ? const Color(0xFFF6FFE0) : const Color(0xFF7A8098)),
      );
}
