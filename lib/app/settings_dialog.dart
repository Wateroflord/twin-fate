import 'package:flutter/material.dart';

import '../services/game_controller.dart';
import 'theme.dart';

Future<void> showSettingsDialog(BuildContext context, GameController ctrl) async {
  final s = ctrl.settings;
  await showDialog<void>(
    context: context,
    builder: (c) => StatefulBuilder(
      builder: (c, set) => AlertDialog(
        backgroundColor: Pal.panel2,
        title: const Text('Настройки'),
        content: SizedBox(
          width: 420,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.devMenu,
                  onChanged: (v) => set(() => s.devMenu = v),
                  title: const Text('Меню разработчика'),
                  subtitle: const Text('Телепорт, уровни, бои, главы — для тестов', style: TextStyle(fontSize: 12)),
                ),
                Text('Размер джойстика: ${(s.joystickScale * 100).round()}%'),
                Slider(
                  value: s.joystickScale,
                  min: 0.7,
                  max: 1.5,
                  divisions: 8,
                  onChanged: (v) => set(() => s.joystickScale = v),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.tapWalk,
                  onChanged: (v) => set(() => s.tapWalk = v),
                  title: const Text('Ходить по нажатию'),
                  subtitle: const Text('Нажми на землю или человека — герой дойдёт сам', style: TextStyle(fontSize: 12)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.floatStick,
                  onChanged: (v) => set(() => s.floatStick = v),
                  title: const Text('Джойстик под пальцем'),
                  subtitle: const Text('Появляется там, где потянул; выключи — будет только в углу', style: TextStyle(fontSize: 12)),
                ),
                Text('Музыка: ${(s.musicVolume * 100).round()}%'),
                Slider(
                  value: s.musicVolume,
                  divisions: 10,
                  onChanged: (v) => set(() {
                    s.musicVolume = v;
                    ctrl.sound.setVolumes(s.musicVolume, s.sfxVolume);
                  }),
                ),
                Text('Звуки: ${(s.sfxVolume * 100).round()}%'),
                Slider(
                  value: s.sfxVolume,
                  divisions: 10,
                  onChanged: (v) => set(() {
                    s.sfxVolume = v;
                    ctrl.sound.setVolumes(s.musicVolume, s.sfxVolume);
                  }),
                  onChangeEnd: (_) => ctrl.sound.sfx('coin'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.screenShake,
                  onChanged: (v) => set(() => s.screenShake = v),
                  title: const Text('Тряска экрана в бою'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.vibration,
                  onChanged: (v) => set(() {
                    s.vibration = v;
                    ctrl.sound.haptics = v;
                    if (v) ctrl.sound.sfx('clank', volume: 0.5);
                  }),
                  title: const Text('Вибрация'),
                  subtitle: const Text('Лёгкая — с ударами, находками и новыми уровнями', style: TextStyle(fontSize: 12)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.weather,
                  onChanged: (v) => set(() => s.weather = v),
                  title: const Text('Погода и частицы'),
                  subtitle: const Text('Дождь, снег, листья, светлячки', style: TextStyle(fontSize: 12)),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.minimap,
                  onChanged: (v) => set(() => s.minimap = v),
                  title: const Text('Мини-карта'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.tips,
                  onChanged: (v) => set(() => s.tips = v),
                  title: const Text('Подсказки новичку'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.timing,
                  onChanged: (v) => set(() => s.timing = v),
                  title: const Text('Точные нажатия в бою'),
                  subtitle: const Text('Кольцо вокруг цели: нажми вовремя — ударишь сильнее или защитишься', style: TextStyle(fontSize: 12)),
                ),
                const Text('Скорость боя'),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 1, label: Text('×1')),
                      ButtonSegment(value: 2, label: Text('×2')),
                      ButtonSegment(value: 3, label: Text('×3')),
                    ],
                    selected: {s.battleSpeed},
                    onSelectionChanged: (v) => set(() => s.battleSpeed = v.first),
                  ),
                ),
                const Text('На ×3 раунды идут сами, без кнопки «Дальше». Переключается и прямо в бою.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF9AA0B4))),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.typewriter,
                  onChanged: (v) => set(() => s.typewriter = v),
                  title: const Text('Текст по буквам'),
                  subtitle: const Text('Реплики печатаются; нажатие — показать сразу', style: TextStyle(fontSize: 12)),
                ),
                if (s.typewriter)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: SegmentedButton<int>(
                      segments: const [
                        ButtonSegment(value: 0, label: Text('Медленно')),
                        ButtonSegment(value: 1, label: Text('Обычно')),
                        ButtonSegment(value: 2, label: Text('Быстро')),
                      ],
                      selected: {s.textSpeed},
                      onSelectionChanged: (v) => set(() => s.textSpeed = v.first),
                    ),
                  ),
                const Text('Сложность боёв'),
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 2),
                  child: SegmentedButton<int>(
                    segments: const [
                      ButtonSegment(value: 0, label: Text('Лёгкая')),
                      ButtonSegment(value: 1, label: Text('Обычная')),
                      ButtonSegment(value: 2, label: Text('Сложная')),
                    ],
                    selected: {s.difficulty},
                    onSelectionChanged: (v) => set(() => s.difficulty = v.first),
                  ),
                ),
                Text(
                  const [
                    'Враги слабее на 15–20%. Для сюжета.',
                    'Как задумано.',
                    'Враги на 15–25% сильнее, опыта на 15% больше.',
                  ][s.difficulty],
                  style: const TextStyle(fontSize: 12, color: Color(0xFF9AA0B4)),
                ),
                const SizedBox(height: 6),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: s.voices,
                  onChanged: (v) => set(() => s.voices = v),
                  title: const Text('Голоса персонажей'),
                  subtitle: const Text('У каждого свой «голосок», пока он говорит', style: TextStyle(fontSize: 12)),
                ),
                Text('Размер текста: ${(s.textScale * 100).round()}%'),
                Slider(
                  value: s.textScale,
                  min: 0.8,
                  max: 1.4,
                  divisions: 6,
                  onChanged: (v) => set(() => s.textScale = v),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              ctrl.applySettings();
              Navigator.pop(c);
            },
            child: const Text('Готово'),
          ),
        ],
      ),
    ),
  );
}
