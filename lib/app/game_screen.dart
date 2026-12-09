/// Экран игры: мир (Flame) + интерфейс поверх.
library;

import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../game/twin_game.dart';
import '../services/game_controller.dart';
import 'battle_view.dart';
import 'cards_view.dart';
import 'alchemy_view.dart';
import 'contest_view.dart';
import 'cooking_view.dart';
import 'dialogue_box.dart';
import 'fishing_view.dart';
import 'forge_view.dart';
import 'hud.dart';
import 'menu_view.dart';
import 'minimap.dart';
import 'shop_view.dart';
import 'theme.dart';

class GameScreen extends StatefulWidget {
  const GameScreen({super.key, required this.ctrl, required this.sheets});
  final GameController ctrl;
  final SpriteSheets sheets;

  @override
  State<GameScreen> createState() => _GameScreenState();
}

class _GameScreenState extends State<GameScreen> with WidgetsBindingObserver {
  late final TwinGame _game = TwinGame(widget.ctrl, widget.sheets);
  Timer? _clock;

  GameController get ctrl => widget.ctrl;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => ctrl.tickSecond());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _clock?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      ctrl.joystick = Offset.zero;
      ctrl.sound.pause();
      if (ctrl.inGame) ctrl.saveTo('auto');
    } else if (state == AppLifecycleState.resumed) {
      ctrl.sound.resume();
    }
  }

  void _back() {
    switch (ctrl.mode) {
      case Mode.menu:
        ctrl.closeMenu();
      case Mode.shop:
      case Mode.board:
      case Mode.forge:
      case Mode.alchemy:
      case Mode.cooking:
      case Mode.cards:
        ctrl.closePanel();
      case Mode.fishing:
        ctrl.finishFishing(0, 0);
      case Mode.contest:
        ctrl.closeContest();
      case Mode.explore:
        ctrl.openMenu();
      default:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final mode = ctrl.mode;
    final scale = ctrl.settings.joystickScale;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: Pal.bg,
        body: Stack(
          fit: StackFit.expand,
          children: [
            GameWidget(game: _game),
            if (mode == Mode.explore) ...[
              Positioned(left: 8, top: 8, child: SafeArea(child: StatusHud(ctrl: ctrl, sheets: widget.sheets))),
              Positioned(
                right: 8,
                top: 8,
                child: SafeArea(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Material(
                        color: const Color(0xCC141A2E),
                        shape: const CircleBorder(side: BorderSide(color: Pal.goldDim)),
                        child: IconButton(
                          onPressed: () => ctrl.openMenu(),
                          icon: const Icon(Icons.menu, color: Pal.gold),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ObjectiveHud(ctrl: ctrl),
                      if (ctrl.settings.minimap && !ctrl.mapDef.indoor) ...[
                        const SizedBox(height: 6),
                        MiniMap(ctrl: ctrl),
                      ],
                    ],
                  ),
                ),
              ),
              Positioned(left: 24, bottom: 20, child: Joystick(ctrl: ctrl, scale: scale)),
              Positioned(right: 28, bottom: 24, child: ActionButton(ctrl: ctrl, scale: scale)),
            ],
            if (mode == Mode.dialogue) DialogueBox(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.battle) BattleView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.menu) MenuView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.shop) ShopView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.forge) ForgeView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.fishing) FishingView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.cooking) CookingView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.cards) CardsView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.contest) ContestView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.alchemy) AlchemyView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.board) GuildBoardView(ctrl: ctrl, sheets: widget.sheets),
            Positioned(
              // в мире — ниже панели статуса и цели, в диалогах и бою — у самого верха
              top: mode == Mode.explore ? 64 : 8,
              left: 0,
              right: 0,
              child: SafeArea(child: Center(child: ToastLayer(ctrl: ctrl))),
            ),
          ],
        ),
      ),
    );
  }
}
