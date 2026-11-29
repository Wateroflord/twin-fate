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
              ctrl.saves.saveSettings(s);
              ctrl.refresh();
              Navigator.pop(c);
            },
            child: const Text('Готово'),
          ),
        ],
      ),
    ),
  );
}
