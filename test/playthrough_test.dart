// Бот проходит всю игру сам: от рождения до эпилога, без читов, следуя только целям сюжета (goals.dart).
// Проверяет, что стрелка к цели всегда ведёт дальше, что нет тупиков и что силы отряда хватает на бои.
import 'package:flutter_test/flutter_test.dart';
import 'package:twin_fate/services/game_controller.dart';
import 'package:twin_fate/services/world_assets.dart';

import 'bot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('бот проходит всю игру по стрелке', () async {
    final c = GameController(await WorldAssets.load(), NoSaves());
    c.newGame('Бот');
    final bot = Bot(c, prefer: const ['Поехать с Рудеусом', 'Каждый день', 'Попробовать повторить']);
    try {
      bot.run();
    } finally {
      // ignore: avoid_print
      print([...bot.log, for (final id in ['hero', 'rudeus', 'eris', 'roxy']) if (c.state.characters[id] case final h?) '$id: магия ${{for (final e in h.magicXp.entries) e.key.name: e.value}} меч ${{for (final e in h.swordXp.entries) e.key.name: e.value}} ${h.weapon} ${h.armor} ${h.accessory} hp ${h.maxHp} mp ${h.maxMp} atk ${h.attack} def ${h.defense} mag ${h.magicPower}', '— боссы —', ...bot.bossLog, '— поражения —', ...bot.losses, '— обычные бои —', for (final e in bot.fieldStats.entries) 'гл.${e.key}: ${e.value.$1} боёв, раундов ${(e.value.$2 / e.value.$1).toStringAsFixed(1)}, худшее ${(100 * e.value.$3 / e.value.$1).round()}%'].join('\n'));
    }
    expect(c.state.flag('epilogue_done'), isTrue);
  });
}
