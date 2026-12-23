/// Экран игры: мир (Flame) + интерфейс поверх.
library;

import 'dart:async';

import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../game/twin_game.dart';
import '../services/game_controller.dart';
import 'battle_view.dart';
import 'cards_view.dart';
import 'chapter_card.dart';
import 'alchemy_view.dart';
import 'contest_view.dart';
import 'lesson_view.dart';
import 'spar_view.dart';
import 'armor_view.dart';
import 'banter_strip.dart';
import 'checkers_view.dart';
import 'cooking_view.dart';
import 'dialogue_box.dart';
import 'fishing_view.dart';
import 'forge_view.dart';
import 'hint_card.dart';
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

  static const _keepers = {Mode.shop, Mode.forge, Mode.cooking, Mode.alchemy, Mode.board};
  static const _miniGames = {Mode.lesson, Mode.contest, Mode.spar, Mode.armor, Mode.fishing, Mode.cards, Mode.checkers};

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
      case Mode.lesson:
        ctrl.closeLesson();
      case Mode.spar:
      case Mode.checkers:
        ctrl.closeFamilyGame();
      case Mode.armor:
        ctrl.closeArmor();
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
              // под панелями: нажатия на мир и джойстик
              WorldTouch(ctrl: ctrl, scale: scale),
              // сверху: отряд слева, место, цель и сообщения посередине, меню и мини-карта справа — друг на друга не залезают
              Positioned(
                left: 8,
                right: 8,
                top: 6,
                child: SafeArea(
                  bottom: false,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: StatusHud.width + 44,
                        child: Align(alignment: Alignment.topLeft, child: StatusHud(ctrl: ctrl, sheets: widget.sheets)),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          children: [
                            InfoBar(ctrl: ctrl),
                            const SizedBox(height: 4),
                            ConstrainedBox(constraints: const BoxConstraints(maxWidth: 400), child: ObjectiveHud(ctrl: ctrl)),
                            const SizedBox(height: 6),
                            ToastLayer(ctrl: ctrl, sheets: widget.sheets),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      SizedBox(
                        width: 122,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Material(
                              color: const Color(0xCC141A2E),
                              shape: const CircleBorder(side: BorderSide(color: Pal.goldDim)),
                              child: IconButton(
                                onPressed: () => ctrl.openMenu(),
                                visualDensity: VisualDensity.compact,
                                icon: const Icon(Icons.menu, color: Pal.gold),
                              ),
                            ),
                            if (ctrl.settings.minimap && !ctrl.mapDef.indoor) ...[
                              const SizedBox(height: 6),
                              MiniMap(ctrl: ctrl),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // болтовня — внизу между джойстиком и кнопкой, чтобы не закрывать отряд и подсказки сверху
              if (ctrl.banter.isNotEmpty)
                Positioned(
                  left: 40 + 130 * scale,
                  right: 40 + 110 * scale,
                  bottom: 18,
                  child: SafeArea(child: Center(child: BanterStrip(ctrl: ctrl, sheets: widget.sheets))),
                ),
              Positioned(right: 28, bottom: 24, child: ActionButton(ctrl: ctrl, sheets: widget.sheets, scale: scale)),
            ],
            // кат-сцены: чёрные полосы сверху и снизу
            IgnorePointer(
              child: Column(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOut,
                    height: ctrl.cinematic ? 30 : 0,
                    color: Colors.black,
                  ),
                  const Spacer(),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 450),
                    curve: Curves.easeOut,
                    height: ctrl.cinematic ? 30 : 0,
                    color: Colors.black,
                  ),
                ],
              ),
            ),
            if (mode == Mode.dialogue) DialogueBox(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.battle) BattleView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.menu) Appear(child: MenuView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.shop) Appear(child: ShopView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.forge) Appear(child: ForgeView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.fishing) FishingView(ctrl: ctrl, sheets: widget.sheets),
            if (mode == Mode.cooking) Appear(child: CookingView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.cards) Appear(child: CardsView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.contest) Appear(child: ContestView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.alchemy) Appear(child: AlchemyView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.lesson) Appear(child: LessonView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.spar) Appear(child: SparView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.checkers) Appear(child: CheckersView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.armor) Appear(child: ArmorView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.board) Appear(child: GuildBoardView(ctrl: ctrl, sheets: widget.sheets)),
            if (mode == Mode.explore && ctrl.hint != null)
              Positioned.fill(
                child: ColoredBox(
                  color: const Color(0x66000000),
                  child: SafeArea(child: Center(child: HintCard(ctrl: ctrl, sheets: widget.sheets))),
                ),
              ),
            // в диалогах и бою сообщения — у самого верха, по одному; в мире они в верхней строке.
            // В мини-играх там подсказка, как играть, поэтому сообщения ждут конца игры
            if (_keepers.contains(mode))
              // в лавках — под словами хозяина, чтобы не закрывать цены
              Positioned(
                top: 82,
                left: 8,
                child: SafeArea(
                  child: SizedBox(
                    width: (MediaQuery.sizeOf(context).width * 0.30).clamp(150.0, 270.0) - 8,
                    child: Center(child: ToastLayer(ctrl: ctrl, sheets: widget.sheets, max: 2)),
                  ),
                ),
              ),
            if (mode != Mode.explore && !_miniGames.contains(mode) && !_keepers.contains(mode))
              Positioned(
                top: 8,
                left: 0,
                right: 0,
                child: SafeArea(child: Center(child: ToastLayer(ctrl: ctrl, sheets: widget.sheets, max: 1))),
              ),
            if (mode == Mode.explore && ctrl.chapterCard != null)
              Positioned.fill(child: ChapterCard(key: ValueKey('ch${ctrl.chapterCard}'), ctrl: ctrl, sheets: widget.sheets)),
          ],
        ),
      ),
    );
  }
}
