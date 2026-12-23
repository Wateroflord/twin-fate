import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'app/game_screen.dart';
import 'app/loading_screen.dart';
import 'app/perf_pilot.dart';
import 'app/smoke_pilot.dart';
import 'app/theme.dart';
import 'app/title_screen.dart';
import 'services/audio_service.dart';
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
  // экран загрузки, пока читаются карты, звуки и спрайты
  final progress = ValueNotifier<double>(0.05);
  final chars = ValueNotifier<ui.Image?>(null);
  runApp(LoadingApp(progress: progress, chars: chars));
  unawaited(_loadImage('assets/images/chars.png').then((i) => chars.value = i).catchError((_) => null));
  final assets = await WorldAssets.load();
  progress.value = 0.35;
  final audio = AudioService();
  await audio.init();
  progress.value = 0.5;
  final ctrl = GameController(assets, SaveService(), sound: audio);
  await ctrl.init();
  final now = DateTime.now();
  ctrl.holiday = !SmokePilot.enabled && !PerfPilot.enabled && (now.month == 12 && now.day >= 20 || now.month == 1 && now.day <= 10);
  progress.value = 0.7;
  final sheets = await Atlas.load(assets.manifest, _loadImage);
  progress.value = 1;
  await Future<void>.delayed(const Duration(milliseconds: 250));
  runApp(TwinFateApp(ctrl: ctrl, sheets: sheets));
  if (SmokePilot.enabled) SmokePilot(ctrl).run();
  if (PerfPilot.enabled) PerfPilot(ctrl).run();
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
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: ctrl.inGame
                  ? GameScreen(key: const ValueKey('game'), ctrl: ctrl, sheets: sheets)
                  : TitleScreen(key: const ValueKey('title'), ctrl: ctrl, sheets: sheets),
            ),
          );
        },
      ),
    );
  }
}

