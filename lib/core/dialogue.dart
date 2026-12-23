/// Диалоги и сюжетные сцены: реплики, выборы с проверками статов, последствия.
library;

import 'character.dart';
import 'game_state.dart';
import 'magic.dart';
import 'quests.dart';
import 'sword.dart';

typedef Cond = bool Function(GameState s);
typedef Effect = void Function(EffectHost h);

/// То, что сцены могут делать с игрой. Реализует GameController.
abstract class EffectHost {
  GameState get state;
  void toast(String text);
  void giveItem(String id, [int n = 1]);
  void takeItem(String id, [int n = 1]);
  void addMoney(int copper);
  void addXp(String who, int xp);
  void addMagicXp(String who, MagicElement e, int xp);
  void addSwordXp(String who, SwordSchool s, int xp);
  void addStat(String who, Stat s, int d);
  void learnLanguage(String id, int points);
  void affinity(String who, int d);
  void teleport(String mapId, String point);
  void startQuest(String id);
  void completeQuest(String id);
  void setObjective(String text);
  void advanceDays(int days);
  void healParty();
  void joinParty(String id);
  void leaveParty(String id);
  void meetRace(String id);
  void playScene(String id);
  void openShop(String id);
  void openGuildBoard();
  void sleep();
  void trainMana();
  void openSaveMenu();
  void setHome(String mapId, String point);

  /// Музыка сцены (null — вернуть музыку места) и короткий звук.
  void setMusic(String? track);
  void sfx(String name);
  void openForge();
  void openCooking();
  void openCards();
  void adoptPet(String id);

  /// Котёл алхимика.
  void openAlchemy();

  /// Настрой Рудеуса в главе 9 (± к шкале 0..100).
  void changeMood(int delta);

  /// Состязание на ярмарке: 'archery' или 'race'.
  void openContest(String kind);

  /// Урок или работа с мини-игрой: [kind] — 'mana' (удержание маны) или 'runes' (повтори руны);
  /// [subject] — стихия ('fire'…), 'lang', 'carve' (фигурка) или 'research'.
  void openLesson(String kind, String subject, {bool exam = false});

  /// Практика экзамена сдана — подтвердить ранг.
  void certifyExam();

  /// Сфера головоломки лабиринта.
  void orbPress(String color);

  /// Кто идёт в бой (из тех, кто с отрядом); остальные — в резерв.
  void setActiveParty(List<String> ids);

  /// Кат-сцена: персонаж ([who] — id NPC или 'hero') идёт к точке карты, пока идёт диалог.
  void cineWalk(String who, String point);

  /// Семейная мини-игра: [kind] — 'checkers' или 'spar', [partner] — с кем.
  void openFamilyGame(String kind, String partner);

  /// Дела семейного дома: 'chores', 'dinner', 'plant', 'harvest', 'sleep', 'plot_look', 'mood_report'.
  void familyAction(String action, [String arg = '', int n = 0]);

  /// Верстак магического доспеха (мини-игра сборки).
  void openArmor();

  /// Руна на этаже Забытой башни магов.
  void runePress(String floor, String el);

  /// Рассказ за другого героя: в боях участвуют только эти персонажи (null — снова свой отряд).
  void setPartyOverride(List<String>? ids);

  /// Улучшить комнату дома Грейратов (если хватает денег и материалов).
  void upgradeHome(String room);
}

class Line {
  const Line(this.who, this.text, {this.lang, this.sprite, this.emo});

  /// Эмоция портрета: 'happy', 'angry', 'sad', 'shock', 'shout', 'love', 'dots', 'question' (null — по тексту).
  final String? emo;

  /// null — рассказчик.
  final String? who;
  final String text;

  /// На каком языке говорят (если герой его плохо знает — тарабарщина).
  final String? lang;

  /// Портрет (строка из chars.png), по умолчанию — по имени говорящего.
  final String? sprite;
}

class Choice {
  const Choice(this.text, {this.to, this.when, this.need, this.fx = const [], this.hide = false});
  final String text;

  /// Куда перейти (id узла). null — конец сцены.
  final String? to;

  /// Условие (например, проверка стата). Без условия — доступен всегда.
  final Cond? when;

  /// Подпись требования, видна игроку: «Харизма 6».
  final String? need;
  final List<Effect> fx;

  /// Если условие не выполнено — не показывать вовсе.
  final bool hide;
}

class BattleCall {
  const BattleCall(this.group, {required this.win, required this.lose});
  final String group;
  final String win;
  final String lose;
}

class Node {
  const Node(this.id, this.lines, {this.next, this.alts = const [], this.choices = const [], this.fx = const [], this.battle, this.bg, this.cast = const []});
  final String id;
  final List<Line> lines;

  /// Следующий узел, если выборов нет. null — конец сцены.
  final String? next;

  /// Развилка без вопроса игроку: первый узел, чьё условие выполнено, вместо [next].
  final List<(Cond, String)> alts;
  final List<Choice> choices;

  /// Выполняется при входе в узел.
  final List<Effect> fx;
  final BattleCall? battle;

  /// Фон: black, white, house, village, night, forest, roa, map (по умолчанию — текущая карта).
  final String? bg;

  /// Кто стоит на сцене, кроме говорящих (спрайты); '-kid_b' — ушёл. Важно только для нарисованных фонов.
  final List<String> cast;
}

class Scene {
  Scene(this.id, List<Node> nodes, {this.bg})
      : nodes = {for (final n in nodes) n.id: n},
        start = nodes.first.id;
  final String id;
  final Map<String, Node> nodes;
  final String start;
  final String? bg;
}

// ------------------------------------------------------------------ короткая запись для сценария

Line say(String who, String text, {String? lang, String? sprite, String? emo}) =>
    Line(who, text, lang: lang, sprite: sprite, emo: emo);
Line nar(String text) => Line(null, text);
Line me(String text, {String? emo}) => Line('{name}', text, sprite: 'hero', emo: emo);

Node n(String id, List<Line> lines,
        {String? next, List<(Cond, String)> alts = const [], List<Choice> choices = const [], List<Effect> fx = const [], BattleCall? battle, String? bg, List<String> cast = const []}) =>
    Node(id, lines, next: next, alts: alts, choices: choices, fx: fx, battle: battle, bg: bg, cast: cast);

Choice ch(String text, {String? to, Cond? when, String? need, List<Effect> fx = const [], bool hide = false}) =>
    Choice(text, to: to, when: when, need: need, fx: fx, hide: hide);

// ---- последствия
Effect flag(String f, [int v = 1]) => (h) => h.state.setFlag(f, v);
Effect unflag(String f) => (h) => h.state.flags.remove(f);
Effect aff(String who, int d) => (h) => h.affinity(who, d);
Effect stat(Stat s, int d, [String who = 'hero']) => (h) => h.addStat(who, s, d);
Effect item(String id, [int n = 1]) => (h) => h.giveItem(id, n);
Effect take(String id, [int n = 1]) => (h) => h.takeItem(id, n);
Effect money(int copper) => (h) => h.addMoney(copper);
Effect xp(int amount, [String who = 'hero']) => (h) => h.addXp(who, amount);
Effect magic(MagicElement e, int amount, [String who = 'hero']) => (h) => h.addMagicXp(who, e, amount);
Effect sword(SwordSchool s, int amount, [String who = 'hero']) => (h) => h.addSwordXp(who, s, amount);
Effect lang(String id, int points) => (h) => h.learnLanguage(id, points);

/// Язык выучен настолько, что понятно всё.
Effect fluently(String id) => (h) {
      final now = h.state.lang(id);
      if (now < 70) h.learnLanguage(id, 70 - now);
    };
Effect goTo(String map, String point) => (h) => h.teleport(map, point);
Effect quest(String id) => (h) => h.startQuest(id);
Effect finish(String id) => (h) => h.completeQuest(id);
Effect objective(String text) => (h) => h.setObjective(text);
Effect days(int d) => (h) => h.advanceDays(d);
Effect heal() => (h) => h.healParty();
Effect join(String id) => (h) => h.joinParty(id);
Effect leave(String id) => (h) => h.leaveParty(id);
Effect race(String id) => (h) => h.meetRace(id);
Effect then(String sceneId) => (h) => h.playScene(sceneId);
Effect toast(String text) => (h) => h.toast(text);
Effect chapter(int c) => (h) => h.state.chapter = c;
Effect home(String map, String point) => (h) => h.setHome(map, point);
Effect walk(String who, String point) => (h) => h.cineWalk(who, point);
Effect custom(void Function(EffectHost h) f) => f;

// ---- условия
Cond hasFlag(String f) => (s) => s.flag(f);
Cond noFlag(String f) => (s) => !s.flag(f);
Cond statAtLeast(Stat st, int v, [String who = 'hero']) => (s) => (s.characters[who]?.stat(st) ?? 0) >= v;
Cond affAtLeast(String who, int v) => (s) => s.aff(who) >= v;
Cond langAtLeast(String id, int v) => (s) => s.lang(id) >= v;
Cond hasItem(String id, [int count = 1]) => (s) => s.has(id, count);
Cond magicRankAtLeast(MagicElement e, int r, [String who = 'hero']) =>
    (s) => (s.characters[who]?.magicRank(e) ?? -1) >= r;
Cond swordRankAtLeast(int r, [String who = 'hero']) => (s) => (s.characters[who]?.bestSwordRank ?? -1) >= r;
Cond all(List<Cond> cs) => (s) => cs.every((c) => c(s));
Cond any(List<Cond> cs) => (s) => cs.any((c) => c(s));
Cond not(Cond c) => (s) => !c(s);
Cond chapterIs(int c) => (s) => s.chapter == c;
Cond chapterAtLeast(int c) => (s) => s.chapter >= c;
Cond questIs(String id, String status) => (s) => s.quests[id]?.status == status;
Cond questTaken(String id) => (s) => s.quests.containsKey(id);
Cond questActive(String id) => (s) => s.quests[id]?.status == 'active';
Cond questReady(String id) => (s) => isQuestReady(s, id);
Cond questFree(String id) => (s) {
      final q = s.quests[id];
      return q == null || (q.status == 'done' && (questById[id]?.repeatable ?? false));
    };

/// Можно ли сдать задание прямо сейчас.
bool isQuestReady(GameState s, String id) {
  final def = questById[id];
  final st = s.quests[id];
  if (def == null || st == null || st.status != 'active') return false;
  return switch (def.type) {
    QuestType.kill => st.progress >= def.count,
    QuestType.collect => s.has(def.target, def.count),
    QuestType.talk => s.flag('talked_${def.target}'),
  };
}
Cond always() => (s) => true;
