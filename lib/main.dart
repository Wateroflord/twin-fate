import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/game_screen.dart';
import 'app/smoke_pilot.dart';
import 'app/theme.dart';
import 'app/title_screen.dart';
import 'services/game_controller.dart';
import 'services/save_service.dart';
import 'services/world_assets.dart';

Future<ui.Image> _loadImage(String path) async {
  final data = await rootBundle.load(path);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  return (await codec.getNextFrame()).image;
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  final assets = await WorldAssets.load();
  final ctrl = GameController(assets, SaveService());
  await ctrl.init();
  final sheets = SpriteSheets(
    await _loadImage('assets/images/chars.png'),
    await _loadImage('assets/images/mobs.png'),
    assets.manifest.chars,
    assets.manifest.mobs,
  );
  runApp(TwinFateApp(ctrl: ctrl, sheets: sheets));
  if (SmokePilot.enabled) SmokePilot(ctrl).run();
}

class TwinFateApp extends StatelessWidget {
  const TwinFateApp({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Mushoku: Twin Fate',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: ListenableBuilder(
        listenable: ctrl,
        builder: (context, _) {
          final scale = ctrl.settings.textScale;
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: ctrl.inGame ? GameScreen(ctrl: ctrl, sheets: sheets) : TitleScreen(ctrl: ctrl, sheets: sheets),
          );
        },
      ),
    );
  }
}
