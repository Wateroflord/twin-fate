/// Поле боя: фон, бойцы, рывки к цели, вспышки попаданий, эффекты магии, всплывающие цифры, тряска.
/// Логика боя (core/battle.dart) уже посчитала раунд целиком; здесь он проигрывается по событиям Battle.fx.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../core/battle.dart';
import '../core/signatures.dart';
import '../core/magic.dart';
import '../core/enemies.dart';
import '../core/items.dart' show itemById;
import '../content/epithets.dart';
import '../content/stagecraft.dart';
import '../content/world.dart';
import '../services/game_controller.dart';
import 'scenery.dart';
import 'theme.dart';

/// Сколько длится событие (секунды).
double _duration(BattleFx e) => switch (e.kind) {
      FxKind.cast => e.big ? 1.05 : 0.5,
      FxKind.chant => 0.55,
      FxKind.hit => 0.6,
      FxKind.miss => 0.45,
      FxKind.heal => 0.5,
      FxKind.status => 0.45,
      FxKind.guard => 0.4,
      FxKind.down => 0.55,
      FxKind.skip => 0.5,
      FxKind.flee => 0.6,
    };

String? _sfxFor(BattleFx e) => switch (e.kind) {
      FxKind.cast => e.anim == 'boost' ? 'buff' : 'magic',
      FxKind.chant => 'spirit',
      FxKind.miss => 'whoosh',
      FxKind.heal => 'heal',
      FxKind.status => e.text == 'доспех!' ? 'armor_on' : (e.text == 'доспех погас' ? 'clank' : 'buff'),
      FxKind.guard => 'buff',
      FxKind.down => 'impact',
      FxKind.skip => 'bounce',
      FxKind.flee => 'jump',
      FxKind.hit => switch (e.anim) {
          'fire' => 'fire',
          'water' => 'water',
          'wind' => 'wind',
          'rock' => 'earth',
          'ice' => 'magic',
          'explosion' => 'explosion',
          'claw' => 'slash2',
          'smoke' => 'hit2',
          _ => 'slash',
        },
    };

class _Float {
  _Float(this.text, this.color, this.x, this.y, {this.size = 16});
  final String text;
  final Color color;
  final double x, y;
  final double size;
  double t = 0;
}

/// Искра от удара: летит, падает, гаснет.
class _Spark {
  _Spark(this.x, this.y, this.vx, this.vy, this.color, this.size);
  double x, y, vx, vy;
  final Color color;
  final double size;
  double t = 0;
}

class _Anim {
  _Anim(this.name, this.x, this.y, this.scale, {this.fps = 16});
  final String name;
  final double x, y, scale;
  final double fps;
  double t = 0;
}

/// Кольцо точного нажатия: сжимается к цели и сходится в миг удара.
class _Ring {
  _Ring(this.event, this.lead, this.defend);
  final BattleFx event;

  /// Через сколько секунд сойдётся.
  final double lead;

  /// Удар врага по отряду (иначе — отряда по врагу).
  final bool defend;
  double t = 0;

  /// null — ещё не нажали, 0 — рано, 1 — вовремя, 2 — идеально.
  int? grade;

  static const early = 0.17, late = 0.11, perfect = 0.055;
}

/// Изменяемое состояние анимации; painter читает его каждый кадр.
class _StageModel extends ChangeNotifier {
  final Map<String, double> shownHp = {};
  final Map<String, double> targetHp = {};
  final Map<String, double> shownMp = {};
  final Map<String, double> targetMp = {};
  final Map<String, double> flash = {}; // белая вспышка при попадании
  final Map<String, double> shakeOf = {}; // дрожь бойца
  final Map<String, double> deadT = {}; // 0..1 — исчезновение
  final Set<String> dead = {};
  final List<_Float> floats = [];
  final List<_Anim> anims = [];
  final List<_Spark> sparks = [];

  /// Дуга взмаха оружием: где, в какую сторону, сколько прошло.
  final List<(Offset, double, double)> swings = [];

  /// Уклонение: кто отпрыгнул и насколько (0..1..0).
  final Map<String, double> dodge = {};

  /// Летящие заклинания: откуда, куда, стихия, доля пути 0..1.
  final List<(Offset, Offset, String, double)> bolts = [];

  /// Эффекты школ магии у цели: где, стихия, сколько прошло.
  final List<(Offset, String, double)> blooms = [];
  String? lungeActor;
  String? lungeTarget;
  double lunge = 0; // 0..1..0
  String? glow; // кто колдует
  double glowT = 0;
  double screenShake = 0;

  /// Белая вспышка всего экрана (сильный удар) и приближение камеры на добивании.
  double screenFlash = 0;
  double zoom = 0;
  Offset zoomAt = Offset.zero;
  double fleeT = 0;
  double time = 0;

  /// Точное нажатие: кольцо и замах атакующего перед ударом (0..1).
  _Ring? ring;
  double windup = 0;

  /// Вставка-«катсцена» на комбо и особые умения: надпись и лица героев.
  String? cutText;
  List<String> cutFaces = const [];
  double cutT = 0;
  void tick() => notifyListeners();
}

class BattleStage extends StatefulWidget {
  const BattleStage({
    super.key,
    required this.ctrl,
    required this.atlas,
    required this.targetable,
    required this.onTarget,
    required this.onProgress,
  });

  final GameController ctrl;
  final Atlas atlas;

  /// Кого сейчас можно выбрать целью (null — никого).
  final bool Function(Combatant c)? targetable;
  final void Function(Combatant c) onTarget;

  /// Сколько строк лога уже «случилось» и идёт ли ещё анимация.
  final void Function(int lines, bool playing) onProgress;

  @override
  State<BattleStage> createState() => BattleStageState();
}

class BattleStageState extends State<BattleStage> with SingleTickerProviderStateMixin {
  final _StageModel _m = _StageModel();
  final Scenery _scenery = Scenery();
  late final Ticker _ticker;
  Duration _last = Duration.zero;
  int _playedRound = -1;
  List<BattleFx> _events = const [];
  int _i = 0;
  double _t = 0;
  bool _started = false;
  Map<String, Rect> _rects = const {};
  Size _size = Size.zero;

  /// Стоп-кадр после сильного удара (секунды) и номер события-добивания в раунде (-1 — нет).
  double _hitStop = 0;
  int _finisher = -1;

  GameController get ctrl => widget.ctrl;
  bool get playing => _i < _events.length;

  /// Заставка босса, секунды.
  static const double introTime = 2.7;

  /// Главный среди врагов — у кого больше всего здоровья.
  Combatant mainBoss(Battle b) => b.enemies.reduce((x, y) => y.maxHp > x.maxHp ? y : x);

  // ------------------------------------------------------------------ точные нажатия

  /// Замах перед ударом, секунды: столько кольцо сжимается до начала анимации удара.
  static const double _windTime = 0.5;

  /// Поправки к полоскам здоровья: раунд посчитан заранее, а нажатия меняют итог.
  final Map<String, double> _adj = {};
  final Set<String> _saved = {};

  /// Кому в этом раунде кольцо уже показывали; чей удар сейчас с оценкой (удары по всем — одна оценка).
  final Set<String> _ringed = {};
  String? _gradedActor;
  int _gradeNow = 0;
  BattleFx? _timedEvent;
  int _timedChange = 0;

  bool _wantsRing(BattleFx e) {
    if (!ctrl.timingOn || e.kind != FxKind.hit || e.amount <= 0 || e.actor == null || e.target == null) return false;
    return e.actor!.startsWith('e:') != e.target!.startsWith('e:') && _i != _finisher && !_ringed.contains(e.actor);
  }

  double _impactAt(BattleFx e) => _duration(e) * (e.anim != null && _spellAnims.contains(e.anim) ? 0.5 : 0.3);

  /// Для проверок: сколько секунд до удара (null — кольца нет) и нажали ли уже.
  (double?, bool) get ringLeft => (_m.ring == null ? null : _m.ring!.lead - _m.ring!.t, _m.ring?.grade != null);

  /// Палец коснулся экрана.
  void press() {
    final r = _m.ring;
    if (r == null || r.grade != null || r.t < 0.10) return;
    final d = r.t - r.lead;
    if (d < -_Ring.early) {
      r.grade = 0;
      final c = _center(r.event.target!);
      _float('рано', const Color(0xFFB0B4C0), c.dx, c.dy - 34, size: 13);
      return;
    }
    final g = r.grade = d.abs() <= _Ring.perfect ? 2 : 1;
    _gradedActor = r.event.actor;
    _gradeNow = g;
    _applyGrade(r.event, g, first: true);
  }

  void _applyGrade(BattleFx e, int grade, {bool first = false}) {
    final res = ctrl.timedHit(e, grade);
    final t = e.target!, enemy = t.startsWith('e:');
    final c = _center(t);
    _adj[t] = (_adj[t] ?? 0.0) + (enemy ? -res.change : res.change);
    if (res.saved) _saved.add(t);
    if (res.counter > 0 && e.actor != null) {
      final a = _center(e.actor!);
      _adj[e.actor!] = (_adj[e.actor!] ?? 0.0) - res.counter;
      _m.targetHp[e.actor!] = math.max(1.0, (_m.targetHp[e.actor!] ?? 1.0) - res.counter);
      _m.flash[e.actor!] = 1;
      _m.shakeOf[e.actor!] = 1;
      _float('ответ ${res.counter}', const Color(0xFFFFE08A), a.dx, a.dy - 26, size: 15);
      _burst(a, null, false);
    }
    if (_hitDone) {
      // нажали чуть позже удара — поправить полоску вслед
      final now = _m.targetHp[t] ?? 0.0;
      _m.targetHp[t] = enemy ? (now <= 0 ? 0.0 : math.max(1.0, now - res.change)) : now + res.change;
      if (res.change > 0) {
        _float(enemy ? '+${res.change}' : '−${res.change} урона', enemy ? const Color(0xFFFFE08A) : const Color(0xFF9AE0FF), c.dx + 26, c.dy - 6, size: 13);
      }
    } else {
      _timedEvent = e;
      _timedChange = res.change;
    }
    if (!first) return;
    ctrl.sound.sfx(enemy ? (grade == 2 ? 'crit' : 'slash2') : 'clank', volume: grade == 2 ? 1 : 0.8);
    _float(grade == 2 ? (enemy ? 'ИДЕАЛЬНО!' : 'ОТБИЛ!') : (enemy ? 'Точно!' : 'Прикрылся'), grade == 2 ? const Color(0xFFFFD75A) : const Color(0xFFE8F4FF), c.dx, c.dy - 52, size: grade == 2 ? 17 : 14);
    if (grade == 2) {
      _hitStop = math.max(_hitStop, 0.06);
      if (ctrl.settings.screenShake) _m.screenFlash = math.max(_m.screenFlash, 0.2);
    }
  }

  /// Здоровье после события с учётом нажатий.
  double _hpAfter(String key, int hp) {
    final double v = hp + (_adj[key] ?? 0.0);
    if (key.startsWith('e:')) return hp <= 0 ? 0 : math.max(1.0, v);
    if (hp <= 0 && !_saved.contains(key)) return 0;
    final max = ctrl.battle?.byKey(key)?.maxHp ?? 9999;
    return v.clamp(0.0, max.toDouble());
  }

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick)..start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _scenery.dispose();
    _m.dispose();
    super.dispose();
  }

  /// Пропустить анимацию раунда до конца.
  void skip() {
    _hitStop = 0;
    _m.ring = null;
    _m.windup = 0;
    while (_i < _events.length) {
      _apply(_events[_i], instant: true);
      _i++;
    }
    _m.lunge = 0;
    _m.lungeActor = null;
    _m.glow = null;
    _report();
  }

  void _sync(Battle b) {
    for (final c in b.all) {
      _m.targetHp[c.key] = c.hp.toDouble();
      _m.shownHp.putIfAbsent(c.key, () => c.hp.toDouble());
      _m.targetMp[c.key] = c.mp.toDouble();
      _m.shownMp.putIfAbsent(c.key, () => c.mp.toDouble());
      if (!c.alive) {
        _m.dead.add(c.key);
        _m.deadT[c.key] = 1;
      } else {
        _m.dead.remove(c.key);
        _m.deadT.remove(c.key);
      }
    }
  }

  void _onTick(Duration now) {
    var dt = (now - _last).inMicroseconds / 1e6;
    _last = now;
    if (dt <= 0 || dt > 0.1) dt = 0.016;
    final b = ctrl.battle;
    if (b == null) return;
    _m.time += dt;

    if (!_started) {
      _started = true;
      for (final c in b.all) {
        _m.shownHp[c.key] = c.hp.toDouble();
        _m.shownMp[c.key] = c.mp.toDouble();
      }
      _sync(b);
    }

    // новый раунд — начинаем проигрывать его события
    if (ctrl.battlePhase != BattlePhase.choosing && b.round != _playedRound) {
      _playedRound = b.round;
      _events = List.of(b.fx);
      _i = 0;
      _t = 0;
      _finisher = -1;
      _adj.clear();
      _saved.clear();
      _ringed.clear();
      _gradedActor = null;
      _timedEvent = null;
      _m.ring = null;
      if (b.outcome == BattleOutcome.won && !b.survived) {
        for (var k = _events.length - 1; k >= 0; k--) {
          final e = _events[k];
          if (e.kind == FxKind.hit && e.hpAfter == 0 && (e.target?.startsWith('e:') ?? false)) {
            _finisher = k;
            break;
          }
        }
      }
      _report();
    }
    if (ctrl.battlePhase == BattlePhase.choosing && !playing) _sync(b);

    if (playing) {
      final e = _events[_i];
      var ring = _m.ring;
      if (_t == 0 && ring?.event != e && _wantsRing(e)) {
        _ringed.add(e.actor!);
        ring = _m.ring = _Ring(e, _windTime + _impactAt(e), !e.actor!.startsWith('p:') && e.target!.startsWith('p:'));
      }
      if (ring != null) {
        if (_hitStop <= 0) ring.t += dt;
        if (ring.t > ring.lead + (ring.grade == null ? _Ring.late : 0.22)) _m.ring = null;
      }
      final waiting = ring != null && ring.event == e && _t == 0 && ring.t < _windTime;
      _m.windup = waiting ? math.min(1, ring.t / (_windTime * 0.6)) : math.max(0, _m.windup - dt * 8);
      if (waiting) _m.lungeActor = e.actor;
      if (waiting) _m.lungeTarget = e.target;
      if (_t == 0 && !waiting) _begin(e);
      final slow = _i == _finisher ? 0.4 : 1.0;
      if (waiting) {
        // ждём замах
      } else if (_hitStop > 0) {
        _hitStop -= dt;
      } else {
        _t += dt * ctrl.settings.battleSpeed * slow;
      }
      final d = _duration(e);
      if (!waiting) _during(e, (_t / d).clamp(0.0, 1.0));
      if (_t >= d) {
        _end(e);
        _i++;
        _t = 0;
        _report();
      }
    }

    // плавно тянем полоски здоровья и маны
    for (final k in _m.targetHp.keys) {
      final cur = _m.shownHp[k] ?? 0, to = _m.targetHp[k]!;
      _m.shownHp[k] = cur + (to - cur) * math.min(1, dt * 8);
    }
    for (final k in _m.targetMp.keys) {
      final cur = _m.shownMp[k] ?? 0, to = _m.targetMp[k]!;
      _m.shownMp[k] = cur + (to - cur) * math.min(1, dt * 8);
    }
    _decay(_m.flash, dt * 5);
    _decay(_m.shakeOf, dt * 3);
    for (final k in _m.dead) {
      _m.deadT[k] = math.min(1, (_m.deadT[k] ?? 0) + dt * 2.2);
    }
    for (final f in _m.floats) {
      f.t += dt;
    }
    _m.floats.removeWhere((f) => f.t > 1.1);
    for (final a in _m.anims) {
      a.t += dt;
    }
    for (var i = 0; i < _m.swings.length; i++) {
      final sw = _m.swings[i];
      _m.swings[i] = (sw.$1, sw.$2, sw.$3 + dt);
    }
    _m.swings.removeWhere((sw) => sw.$3 > 0.28);
    for (var i = 0; i < _m.blooms.length; i++) {
      final b = _m.blooms[i];
      _m.blooms[i] = (b.$1, b.$2, b.$3 + dt);
    }
    _m.blooms.removeWhere((b) => b.$3 > 0.7);
    for (final k in _m.dodge.keys.toList()) {
      _m.dodge[k] = _m.dodge[k]! + dt;
      if (_m.dodge[k]! > 0.4) _m.dodge.remove(k);
    }
    for (final p in _m.sparks) {
      p.t += dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += 420 * dt;
      p.vx *= 1 - dt * 2;
    }
    _m.sparks.removeWhere((p) => p.t > 0.55);
    _m.anims.removeWhere((a) => a.t * a.fps >= widget.atlas.fxFrames(a.name));
    _m.screenShake = math.max(0, _m.screenShake - dt * 3);
    _m.screenFlash = math.max(0, _m.screenFlash - dt * 5);
    final intro = b.group.boss && b.round <= 1 && !playing && _m.time < introTime - 0.5;
    if (intro) _m.zoomAt = _center(mainBoss(b).key);
    final zoomTo = playing && _i == _finisher ? 1.0 : (intro ? 1.5 : 0.0);
    _m.zoom += (zoomTo - _m.zoom) * math.min(1, dt * (zoomTo > _m.zoom ? 6 : 3));
    if (_m.glow != null) _m.glowT += dt;
    if (_m.cutText != null) {
      _m.cutT += dt;
      if (_m.cutT > 1.25) _m.cutText = null;
    }
    _m.tick();
  }

  void _decay(Map<String, double> m, double by) {
    for (final k in m.keys.toList()) {
      final v = m[k]! - by;
      if (v <= 0) {
        m.remove(k);
      } else {
        m[k] = v;
      }
    }
  }

  void _report() {
    final lines = playing ? _events[_i].line : ctrl.roundLog.length;
    widget.onProgress(math.max(1, lines), playing);
  }

  Offset _center(String key) {
    final r = _rects[key];
    if (r == null) return Offset(_size.width / 2, _size.height / 2);
    return r.center;
  }

  double _fxScale(String key) {
    final r = _rects[key];
    if (r == null) return 2;
    return math.max(1.5, (r.height / 34).floorToDouble());
  }

  /// Всплывающая надпись; если рядом уже висит свежая — встаёт выше неё.
  void _float(String text, Color color, double x, double y, {double size = 16}) {
    var yy = y;
    for (var guard = 0; guard < 6; guard++) {
      final busy = _m.floats.where((f) => f.t < 0.7 && (f.x - x).abs() < 60 && (f.y - yy).abs() < 13);
      if (busy.isEmpty) break;
      yy -= 14;
    }
    _m.floats.add(_Float(text, color, x.clamp(40.0, math.max(40.0, _size.width - 40)), math.max(16.0, yy), size: size));
  }

  void _begin(BattleFx e) {
    final s = _sfxFor(e);
    if (s != null) ctrl.sound.sfx(s, volume: e.kind == FxKind.hit && e.big ? 1 : 0.8);
    switch (e.kind) {
      case FxKind.cast:
      case FxKind.chant:
        _m.glow = e.actor;
        _m.glowT = 0;
        if (e.actor != null && e.anim != null) {
          final c = _center(e.actor!);
          _m.anims.add(_Anim(e.anim!, c.dx, c.dy, _fxScale(e.actor!), fps: 14));
        }
        if (e.big && e.text != null && e.actor != null) {
          // комбо близнецов или умение спутника — вставка с лицами
          final b = ctrl.battle;
          final a = b?.byKey(e.actor!);
          final isCombo = twinCombos.any((t) => t.name == e.text);
          final faces = <String>[
            if (isCombo) ...['hero', 'rudeus'].map((id) => b?.party.where((p) => p.id == id).firstOrNull?.sheet?.sprite ?? id)
            else if (a?.sheet != null) a!.sheet!.sprite,
          ];
          _m.cutText = isCombo ? 'КОМБО: ${e.text}' : e.text;
          _m.cutFaces = faces;
          _m.cutT = 0;
        } else if (e.text != null && e.actor != null) {
          final c = _center(e.actor!);
          _float(e.text!, const Color(0xFFFFE6A0), c.dx, c.dy - 40, size: 13);
        }
      case FxKind.hit:
      case FxKind.miss:
        _m.lungeActor = e.actor;
        _m.lungeTarget = e.target;
        _m.lunge = 0;
        if (_i == _finisher && e.target != null) _m.zoomAt = _center(e.target!);
      case FxKind.flee:
        _m.fleeT = 0;
      default:
        break;
    }
  }

  static const _spellAnims = {'fire', 'water', 'pillar', 'ice', 'rock', 'spike', 'wind', 'thunder', 'explosion', 'spark'};

  /// Школа магии по анимации заклинания.
  static String _school(String anim) => switch (anim) {
        'fire' || 'explosion' => 'fire',
        'water' || 'pillar' => 'water',
        'ice' => 'ice',
        'rock' || 'spike' => 'earth',
        'wind' => 'wind',
        _ => 'thunder',
      };

  void _during(BattleFx e, double k) {
    final spell = e.anim != null && _spellAnims.contains(e.anim) && e.actor != null && e.target != null;
    switch (e.kind) {
      case FxKind.hit:
      case FxKind.miss:
        if (spell) {
          // заклинание летит от мага к цели, удар — когда долетело
          final from = _center(e.actor!), to = _center(e.target!);
          _m.bolts.removeWhere((b) => b.$4 >= 1);
          if (!_hitDone) {
            _m.bolts
              ..clear()
              ..add((from, to, _school(e.anim!), (k / 0.5).clamp(0.0, 1.0)));
          }
          if (k >= 0.5 && !_hitDone) {
            _hitDone = true;
            _m.bolts.clear();
            _m.blooms.add((to, _school(e.anim!), 0));
            _impact(e);
            if (e.kind == FxKind.miss) _m.dodge[e.target!] = 0;
          }
          return;
        }
        // рывок вперёд за первые 35% и назад к концу
        _m.lunge = k < 0.35 ? k / 0.35 : math.max(0, 1 - (k - 0.35) / 0.45);
        if (k >= 0.3 && !_hitDone) {
          _hitDone = true;
          _impact(e);
          // взмах оружием у цели (у бойцов отряда — всегда; у врагов — при физическом ударе)
          if (e.target != null && (e.anim == null || e.anim == 'cut' || e.anim == 'slash' || e.anim == 'claw' || e.anim == 'cutx')) {
            final t = _center(e.target!);
            final from = e.actor == null ? t : _center(e.actor!);
            _m.swings.add((t, (t - from).direction, 0));
          }
          if (e.kind == FxKind.miss && e.target != null) _m.dodge[e.target!] = 0;
        }
      case FxKind.flee:
        _m.fleeT = k;
      default:
        break;
    }
  }

  bool _hitDone = false;

  void _impact(BattleFx e) {
    final t = e.target;
    if (t == null) return;
    final c = _center(t);
    if (e.kind == FxKind.miss) {
      _float(e.text ?? 'мимо', const Color(0xFFB0B4C0), c.dx, c.dy - 20, size: 14);
      return;
    }
    if (e.anim != null) _m.anims.add(_Anim(e.anim!, c.dx, c.dy, _fxScale(t)));
    _burst(c, e.anim, e.big);
    _m.flash[t] = 1;
    _m.shakeOf[t] = 1;
    final enemy = t.startsWith('e:');
    // удар по всем: оценка первого нажатия — на все цели этого удара
    if (_gradedActor != null && _gradedActor == e.actor && _timedEvent != e && _m.ring?.event != e && e.amount > 0) {
      _hitDone = false;
      _applyGrade(e, _gradeNow);
      _hitDone = true;
    }
    final fix = _timedEvent == e ? _timedChange : 0;
    if (e.hpAfter != null) _m.targetHp[t] = _hpAfter(t, e.hpAfter!);
    _float('${enemy ? e.amount + fix : math.max(0, e.amount - fix)}', enemy ? const Color(0xFFFFF4D0) : const Color(0xFFFF7A6A), c.dx, c.dy - 18,
        size: e.big ? 22 : 17);
    if (e.text != null) _float(e.text!, const Color(0xFFB0E0FF), c.dx, c.dy - 40, size: 12);
    if (e.big && ctrl.settings.screenShake) _m.screenShake = 1;
    final finisher = _i == _finisher;
    if (e.big || finisher) {
      _hitStop = finisher ? 0.16 : 0.07;
      if (ctrl.settings.screenShake) _m.screenFlash = finisher ? 1 : 0.6;
      ctrl.sound.sfx(finisher ? 'finisher' : 'crit', volume: 0.9);
      if (finisher) _float('ДОБИВАНИЕ!', const Color(0xFFFFD070), c.dx, c.dy - 58, size: 15);
    }
  }

  /// Искры при попадании — цвет по стихии.
  void _burst(Offset c, String? anim, bool big) {
    final colors = switch (anim) {
      'fire' || 'explosion' => const [Color(0xFFFFB040), Color(0xFFFF6A20), Color(0xFFFFE6A0)],
      'ice' => const [Color(0xFFB0F0FF), Color(0xFFFFFFFF), Color(0xFF6AC8F0)],
      'water' || 'pillar' => const [Color(0xFF6AB0FF), Color(0xFFD0ECFF)],
      'rock' || 'spike' => const [Color(0xFFB08A5A), Color(0xFF6A5038), Color(0xFFE0C8A0)],
      'thunder' || 'spark' => const [Color(0xFFFFF080), Color(0xFFFFFFFF)],
      'wind' => const [Color(0xFFA0F0B0), Color(0xFFE0FFE8)],
      _ => const [Color(0xFFFFF4D0), Color(0xFFFFD070), Color(0xFFFFFFFF)],
    };
    final n = big ? 18 : 10;
    for (var i = 0; i < n; i++) {
      // без случайности: разлёт по кругу с «дрожью» от времени
      final a = i / n * math.pi * 2 + _m.time * 3;
      final v = (big ? 170 : 120) * (0.6 + 0.4 * math.sin(i * 7.1 + _m.time * 11).abs());
      _m.sparks.add(_Spark(c.dx, c.dy, math.cos(a) * v, math.sin(a) * v - 80, colors[i % colors.length], big ? 4 : 3));
    }
  }

  void _end(BattleFx e) {
    _apply(e, instant: false);
    final next = _i + 1 < _events.length ? _events[_i + 1] : null;
    if (next == null || (next.actor != null && next.actor != _gradedActor)) _gradedActor = null;
    _hitDone = false;
    _m.lunge = 0;
    _m.lungeActor = null;
    if (e.kind == FxKind.cast || e.kind == FxKind.chant) {
      // свечение держится до удара
    } else {
      _m.glow = null;
    }
  }

  /// Итог события (для пропуска — сразу, без анимации).
  void _apply(BattleFx e, {required bool instant}) {
    final t = e.target;
    switch (e.kind) {
      case FxKind.hit:
        if (instant || !_hitDone) {
          if (t != null && e.hpAfter != null) _m.targetHp[t] = _hpAfter(t, e.hpAfter!);
          if (!instant) _impact(e);
        }
      case FxKind.heal:
        if (t != null) {
          if (e.hpAfter != null) _m.targetHp[t] = _hpAfter(t, e.hpAfter!);
          if (!instant) {
            final c = _center(t);
            _m.anims.add(_Anim('heal', c.dx, c.dy, _fxScale(t), fps: 12));
            _m.blooms.add((c, 'heal', 0));
            if (e.amount > 0) _float('+${e.amount}', const Color(0xFF8AF07A), c.dx, c.dy - 18, size: 17);
            if (e.text != null) _float(e.text!, const Color(0xFF8AC8FF), c.dx, c.dy - 36, size: 12);
          }
        }
      case FxKind.status:
      case FxKind.guard:
      case FxKind.skip:
        final who = t ?? e.actor;
        if (who != null && !instant) {
          final c = _center(who);
          if (e.anim != null) _m.anims.add(_Anim(e.anim!, c.dx, c.dy, _fxScale(who), fps: 12));
          if (e.text != null) _float(e.text!, const Color(0xFFE0C8FF), c.dx, c.dy - 28, size: 12);
        }
      case FxKind.down:
        if (t != null && _saved.contains(t)) {
          final c = _center(t);
          if (!instant) _float('УСТОЯЛ!', const Color(0xFFFFD75A), c.dx, c.dy - 40, size: 17);
        } else if (t != null) {
          _m.dead.add(t);
          _m.deadT[t] = instant ? 1 : 0;
          _m.targetHp[t] = 0;
          if (!instant) {
            final c = _center(t);
            _m.anims.add(_Anim('smoke', c.dx, c.dy, _fxScale(t), fps: 12));
          }
        }
      case FxKind.cast:
      case FxKind.chant:
        if (e.actor != null && e.mpAfter != null) _m.targetMp[e.actor!] = e.mpAfter!.toDouble();
      case FxKind.miss:
      case FxKind.flee:
        break;
    }
  }

  // ------------------------------------------------------------------ раскладка

  /// Ширина карточек отряда у правого края.
  static const double cardW = 138;

  static Map<String, Rect> layout(Size size, Battle b, Atlas atlas) {
    final out = <String, Rect>{};
    final h = size.height, w = size.width;
    final field = w - cardW - 10; // всё, что левее карточек
    final en = b.enemies;
    final n = en.length;
    final k = h >= 212 ? 3.0 : 2.0;
    final ek = n >= 4 ? 2.0 : k;
    Size enemySize(String sprite) {
      if (sprite.startsWith('boss:')) {
        final nat = atlas.naturalSize(sprite);
        // босс крупный, но целиком на экране: шаг увеличения — половина
        final part = sprite == 'boss:wood_doll' ? 0.46 : (nat.height > 66 ? 0.78 : 0.62);
        final bk = ((h * part / nat.height) * 2).floorToDouble() / 2;
        final z = bk.clamp(1.0, 4.0);
        return Size(nat.width * z, nat.height * z);
      }
      if (sprite.startsWith('mob:')) return Size(32 * ek, 32 * ek);
      return Size(16 * k, 16 * k);
    }

    // враги — слева; четверо и больше — в два ряда со сдвигом
    final two = n >= 4;
    final per = two ? (n / 2).ceil() : n;
    for (var i = 0; i < n; i++) {
      final row = two ? i ~/ per : 0;
      final col = two ? i % per : i;
      final cols = two ? (row == 0 ? per : n - per) : n;
      final span = field * 0.62;
      final x = field * 0.02 + span * (col + 0.5) / cols + (two && row == 1 ? span * 0.5 / per * (n.isOdd ? 0 : 0.9) : 0);
      final feet = two ? (row == 0 ? h * 0.50 : h * 0.83) : h * (n == 1 ? 0.80 : (i.isOdd ? 0.80 : 0.70));
      final s = enemySize(en[i].sprite);
      out[en[i].key] = Rect.fromLTWH(x - s.width / 2, feet - s.height, s.width, s.height);
    }
    // отряд — справа перед карточками: передний ряд ближе к врагам, задний дальше
    final pt = b.party;
    const feetOf = [
      [0.80],
      [0.68, 0.92],
      [0.60, 0.77, 0.94],
      [0.54, 0.68, 0.82, 0.96],
    ];
    for (var i = 0; i < pt.length; i++) {
      final s = Size(16 * k, 16 * k);
      final feet = h * feetOf[(pt.length - 1).clamp(0, 3)][i.clamp(0, 3)];
      final x = field * (pt[i].back ? 0.90 : 0.76) + (i.isOdd ? 8 : -4);
      out[pt[i].key] = Rect.fromLTWH(x - s.width / 2, feet - s.height, s.width, s.height);
    }
    return out;
  }

  /// Карточки отряда столбиком у правого края.
  static Map<String, Rect> cards(Size size, Battle b) {
    final n = b.party.length;
    final gap = 4.0;
    final ch = math.min(56.0, (size.height - 8 - gap * (n - 1)) / math.max(1, n));
    final top = (size.height - (ch * n + gap * (n - 1))) / 2;
    return {
      for (var i = 0; i < n; i++)
        b.party[i].key: Rect.fromLTWH(size.width - cardW - 4, top + i * (ch + gap), cardW, ch),
    };
  }

  Combatant? _hit(Offset p) {
    final b = ctrl.battle;
    if (b == null) return null;
    Combatant? best;
    var bestD = double.infinity;
    for (final e in cards(_size, b).entries) {
      if (e.value.inflate(2).contains(p)) return b.byKey(e.key);
    }
    for (final c in b.all) {
      final r = _rects[c.key];
      if (r == null) continue;
      final hit = r.inflate(14);
      if (hit.contains(p)) {
        final d = (r.center - p).distance;
        if (d < bestD) {
          bestD = d;
          best = c;
        }
      }
    }
    return best;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final b = ctrl.battle;
      final size = Size(box.maxWidth, box.maxHeight);
      if (b != null) {
        _size = size;
        _rects = layout(size, b, widget.atlas);
      }
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapUp: (d) {
          final c = _hit(d.localPosition);
          final can = widget.targetable;
          if (c != null && can != null && can(c)) widget.onTarget(c);
        },
        child: CustomPaint(
          size: size,
          painter: _StagePainter(this, _m),
        ),
      );
    });
  }
}

class _StagePainter extends CustomPainter {
  _StagePainter(this.s, this.m) : super(repaint: m);
  final BattleStageState s;
  final _StageModel m;

  Atlas get atlas => s.widget.atlas;

  @override
  void paint(Canvas c, Size size) {
    final b = s.ctrl.battle;
    if (b == null) return;
    final shake = m.screenShake > 0 ? Offset(math.sin(m.time * 70) * 5 * m.screenShake, math.cos(m.time * 55) * 3 * m.screenShake) : Offset.zero;
    c.save();
    c.clipRect(Offset.zero & size);
    c.translate(shake.dx, shake.dy);
    if (m.zoom > 0.001) {
      // добивание: камера наезжает на цель
      final z = 1 + 0.14 * (m.zoom > 1 ? m.zoom : Curves.easeInOut.transform(m.zoom.clamp(0.0, 1.0)));
      final f = Offset.lerp(Offset(size.width / 2, size.height / 2), m.zoomAt, 0.6)!;
      c.translate(f.dx, f.dy);
      c.scale(z);
      c.translate(-f.dx, -f.dy);
    }
    _background(c, size, s.ctrl.battleBg);

    final order = [...b.all]..sort((a, z) => (s._rects[a.key]?.bottom ?? 0).compareTo(s._rects[z.key]?.bottom ?? 0));
    for (final cb in order) {
      _fighter(c, cb, b, size);
    }
    final cardRects = BattleStageState.cards(size, b);
    for (final p in b.party) {
      _card(c, p, cardRects[p.key]!);
    }
    for (final a in m.anims) {
      final src = atlas.fxSrc(a.name, (a.t * a.fps).floor());
      if (src == null) continue;
      final w = src.width * a.scale, h = src.height * a.scale;
      c.drawImageRect(atlas.fx, src, Rect.fromCenter(center: Offset(a.x, a.y), width: w, height: h), atlas.px);
    }
    for (final sw in m.swings) {
      final k = (sw.$3 / 0.28).clamp(0.0, 1.0);
      final rad = 34.0;
      final start = sw.$2 - 1.6 + k * 0.6;
      c.drawArc(
        Rect.fromCircle(center: sw.$1, radius: rad),
        start,
        2.0 * (0.3 + k * 0.7),
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeWidth = 5 * (1 - k) + 1
          ..color = Color.fromRGBO(255, 250, 230, 0.9 * (1 - k)),
      );
    }
    for (final b in m.bolts) {
      _bolt(c, b.$1, b.$2, b.$3, b.$4);
    }
    for (final b in m.blooms) {
      _bloom(c, b.$1, b.$2, b.$3);
    }
    for (final p in m.sparks) {
      final a = (1 - p.t / 0.55).clamp(0.0, 1.0);
      c.drawRect(Rect.fromCenter(center: Offset(p.x.roundToDouble(), p.y.roundToDouble()), width: p.size, height: p.size),
          Paint()..color = p.color.withValues(alpha: a));
    }
    _paintRing(c);
    for (final f in m.floats) {
      final k = f.t / 1.1;
      final y = f.y - 26 * Curves.easeOut.transform(k.clamp(0.0, 1.0));
      final a = k < 0.7 ? 1.0 : (1 - (k - 0.7) / 0.4).clamp(0.0, 1.0);
      final pop = f.t < 0.12 ? 1 + (0.12 - f.t) * 4 : 1.0;
      _text(c, f.text, Offset(f.x, y), f.size * pop, f.color.withValues(alpha: a), bold: true, center: true, outline: true);
    }
    c.restore();
    if (s.ctrl.settings.weather) _weather(c, size, b.weather, m.time);
    if (m.cutText != null) _cutin(c, size);
    if (m.screenFlash > 0) {
      c.drawRect(Offset.zero & size, Paint()..color = Color.fromRGBO(255, 250, 235, 0.45 * m.screenFlash));
    }
    // полосы «кино» на добивании
    if (m.zoom > 0.01) {
      final bar = 22 * m.zoom.clamp(0.0, 1.0);
      final p = Paint()..color = const Color(0xFF000000);
      c.drawRect(Rect.fromLTWH(0, 0, size.width, bar), p);
      c.drawRect(Rect.fromLTWH(0, size.height - bar, size.width, bar), p);
    }
    _bossBanner(c, size, b);
    if (b.hasMedals) {
      final r = b.round.clamp(1, 99);
      final parts = [
        'раунд $r/${b.parRounds}${r > b.parRounds ? ' ✗' : ''}',
        b.usedItems.isEmpty ? 'без зелий' : 'зелья ✗',
        b.someoneFell ? 'потеря ✗' : 'все живы',
      ];
      _text(c, '🏅 ${parts.join(' · ')}', const Offset(8, 5), 10, const Color(0xFFE8D8A0), outline: true);
    }
  }

  /// Вставка на комбо и особые умения: тёмная полоса через экран, лица заезжают с краёв, надпись.
  void _cutin(Canvas c, Size size) {
    final t = m.cutT;
    final inK = Curves.easeOutBack.transform((t / 0.28).clamp(0.0, 1.0));
    final outK = t > 0.95 ? ((t - 0.95) / 0.3).clamp(0.0, 1.0) : 0.0;
    final a = 1 - outK;
    final h = size.height * 0.34;
    final y = size.height * 0.33;
    final band = Path()
      ..moveTo(0, y + 10)
      ..lineTo(size.width, y - 10)
      ..lineTo(size.width, y + h - 10)
      ..lineTo(0, y + h + 10)
      ..close();
    c.drawPath(band, Paint()..color = Color.fromRGBO(8, 6, 18, 0.82 * a));
    final gold = Paint()
      ..color = Color.fromRGBO(232, 200, 112, a)
      ..strokeWidth = 2;
    c.drawLine(Offset(0, y + 10), Offset(size.width, y - 10), gold);
    c.drawLine(Offset(0, y + h + 10), Offset(size.width, y + h - 10), gold);
    // скоростные линии
    final lines = Paint()..color = Color.fromRGBO(255, 255, 255, 0.10 * a);
    for (var i = 0; i < 9; i++) {
      final ly = y + 14 + i * (h - 28) / 8;
      final lx = (t * 900 + i * 137) % (size.width + 200) - 100;
      c.drawRect(Rect.fromLTWH(size.width - lx, ly, 60 + (i % 3) * 30, 2), lines);
    }
    final fs = h * 0.78;
    for (var i = 0; i < m.cutFaces.length; i++) {
      final fromLeft = i == 0;
      final target = m.cutFaces.length == 1
          ? size.width * 0.24
          : (fromLeft ? size.width * 0.16 : size.width * 0.84);
      final start = fromLeft ? -fs : size.width + fs;
      final cx = start + (target - start) * inK + (fromLeft ? -1 : 1) * outK * size.width * 0.5;
      final dst = Rect.fromCenter(center: Offset(cx, y + h / 2), width: fs, height: fs);
      atlas.draw(c, 'face:${m.cutFaces[i]}', dst, flip: !fromLeft, paint: Paint()..color = Color.fromRGBO(255, 255, 255, a));
    }
    final tx = m.cutFaces.length == 1 ? size.width * 0.62 : size.width / 2;
    _text(c, m.cutText ?? '', Offset(tx + (1 - inK) * 120, y + h / 2 - 12), 20, Color.fromRGBO(255, 232, 170, a),
        bold: true, center: true, outline: true);
  }

  /// Погода поверх сцены: дождь, гроза, снег, туман, пыль, марево жары. Детерминированно от времени.
  void _weather(Canvas c, Size size, String w, double t) {
    switch (w) {
      case 'rain' || 'storm':
        final n = w == 'storm' ? 70 : 45;
        final p = Paint()
          ..color = const Color(0x669AC0FF)
          ..strokeWidth = 1.2;
        for (var i = 0; i < n; i++) {
          final sx = (i * 97.3) % size.width;
          final sp = 380.0 + (i % 5) * 40;
          final y = ((t * sp + i * 53.7) % (size.height + 30)) - 15;
          final x = (sx - (y * 0.25)) % size.width;
          c.drawLine(Offset(x, y), Offset(x - 4, y + 13), p);
        }
        if (w == 'storm') {
          // редкая вспышка молнии
          final ph = (t % 7.0);
          if (ph < 0.12 || (ph > 0.22 && ph < 0.28)) {
            c.drawRect(Offset.zero & size, Paint()..color = const Color(0x40E8F0FF));
          }
        }
      case 'snow':
        final p = Paint()..color = const Color(0xCCFFFFFF);
        for (var i = 0; i < 40; i++) {
          final sp = 22.0 + (i % 4) * 9;
          final y = ((t * sp + i * 37.1) % (size.height + 10)) - 5;
          final x = ((i * 71.9) + math.sin(t * 1.3 + i) * 10) % size.width;
          c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 2.5, height: 2.5), p);
        }
      case 'fog':
        for (var k = 0; k < 3; k++) {
          final x = ((t * (12 + k * 6)) % (size.width * 1.4)) - size.width * 0.2;
          c.drawOval(Rect.fromCenter(center: Offset(x, size.height * (0.35 + k * 0.18)), width: size.width * 0.9, height: 60),
              Paint()..color = const Color(0x2ADDE4EE));
        }
        c.drawRect(Offset.zero & size, Paint()..color = const Color(0x18C8D0DA));
      case 'dust':
        final p = Paint()..color = const Color(0x55D8B080);
        for (var i = 0; i < 35; i++) {
          final x = ((t * (70 + (i % 3) * 30) + i * 61.3) % (size.width + 20)) - 10;
          final y = (i * 43.7 + math.sin(t + i) * 6) % size.height;
          c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 2, height: 2), p);
        }
      case 'heat':
        c.drawRect(Offset.zero & size, Paint()..color = Color.fromRGBO(255, 170, 80, 0.06 + 0.03 * math.sin(t * 2)));
    }
  }

  /// В начале боя с боссом: камера наезжает на него, внизу — имя, прозвище и лицо.
  void _bossBanner(Canvas c, Size size, Battle b) {
    if (!b.group.boss || m.time > BattleStageState.introTime || b.round > 1) return;
    final t = m.time;
    final inK = Curves.easeOutCubic.transform((t / 0.4).clamp(0.0, 1.0));
    final outK = t > BattleStageState.introTime - 0.45 ? ((t - BattleStageState.introTime + 0.45) / 0.45).clamp(0.0, 1.0) : 0.0;
    final a = 1 - outK;
    final boss = s.mainBoss(b);
    final same = b.enemies.where((e) => e.maxHp == boss.maxHp).length;
    final title = same > 1 ? b.enemies.map((e) => e.enemy?.name ?? e.name).toSet().join(' · ') : boss.enemy?.name ?? boss.name;
    final note = epithets[boss.enemy?.id] ?? '';
    // тёмная сцена, свет — на боссе
    final at = s._center(boss.key);
    c.drawRect(
        Offset.zero & size,
        Paint()
          ..shader = ui.Gradient.radial(at, size.height * 0.95,
              [const Color(0x00000000), Color.fromRGBO(6, 4, 14, 0.30 * a), Color.fromRGBO(6, 4, 14, 0.72 * a)], const [0.25, 0.55, 1]));
    const h = 58.0;
    final y = size.height - h - 6;
    final x = -size.width * (1 - inK) + size.width * outK * 0.25;
    c.drawRect(Rect.fromLTWH(x, y, size.width, h), Paint()..color = Color.fromRGBO(10, 6, 16, 0.86 * a));
    final gold = Paint()..color = Color.fromRGBO(216, 178, 90, a);
    c.drawRect(Rect.fromLTWH(x, y, size.width, 2), gold);
    c.drawRect(Rect.fromLTWH(x, y + h - 2, size.width, 2), gold);
    final face = Rect.fromLTWH(x + 14, y - 14, 72, 72);
    c.drawRect(face.inflate(2), gold);
    c.drawRect(face, Paint()..color = Color.fromRGBO(20, 27, 27, a));
    atlas.draw(c, atlas.faceFor(boss.sprite), face, paint: Paint()..filterQuality = FilterQuality.none..color = Color.fromRGBO(255, 255, 255, a));
    // имя печатается вслед за полосой
    final left = x + 104;
    _text(c, title, Offset(left, y + (note.isEmpty ? 16 : 7)), 23, Color.fromRGBO(255, 232, 170, a), bold: true, outline: true, maxWidth: size.width - 120);
    if (note.isNotEmpty && t > 0.35) {
      final k = ((t - 0.35) / 0.5).clamp(0.0, 1.0);
      _text(c, note.substring(0, (note.length * k).round()), Offset(left, y + 35), 13, Color.fromRGBO(214, 206, 190, a), outline: true, maxWidth: size.width - 120);
    }
  }

  // ------------------------------------------------------------------ точное нажатие

  void _paintRing(Canvas c) {
    final r = m.ring;
    if (r == null) return;
    final box = s._rects[r.event.target!];
    if (box == null) return;
    final base = (box.shortestSide * 0.52).clamp(20.0, 52.0);
    final at = box.center;
    final left = r.lead - r.t; // секунд до удара
    final open = left < _Ring.early && r.grade == null;
    final col = r.grade == 0
        ? const Color(0xFF8A8E9C)
        : (r.grade == 2 ? const Color(0xFFFFF0A0) : (r.defend ? const Color(0xFF7AD0FF) : const Color(0xFFFFC84A)));
    final gone = left < 0 ? (1 + left / 0.22).clamp(0.0, 1.0) : 1.0;
    final come = (r.t / 0.12).clamp(0.0, 1.0);
    final a = gone * come;
    // цель: внутреннее кольцо, загорается, когда пора
    c.drawCircle(at, base, Paint()..style = PaintingStyle.stroke..strokeWidth = 5..color = Color.fromRGBO(10, 8, 20, 0.55 * a));
    c.drawCircle(at, base, Paint()..style = PaintingStyle.stroke..strokeWidth = open ? 4 : 2..color = col.withValues(alpha: (open ? 1 : 0.7) * a));
    if (open) c.drawCircle(at, base, Paint()..color = col.withValues(alpha: 0.20 * a));
    // сжимающееся кольцо из отрезков
    final k = math.max(0.0, left / r.lead);
    final rad = base * (1 + 1.9 * k);
    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3 + 1.5 * (1 - k)
      ..color = col.withValues(alpha: (r.grade == null ? 0.95 : 0.5) * a);
    for (var i = 0; i < 4; i++) {
      c.drawArc(Rect.fromCircle(center: at, radius: rad), i * math.pi / 2 + k * 1.4 + 0.18, math.pi / 2 - 0.36, false, p);
    }
    if (r.grade != null && r.grade! > 0) {
      final w = (r.t - r.lead + 0.17).clamp(0.0, 0.4) / 0.4;
      c.drawCircle(at, base * (1 + 0.8 * w), Paint()..style = PaintingStyle.stroke..strokeWidth = 3 * (1 - w) + 0.5..color = col.withValues(alpha: (1 - w) * 0.9));
    }
    if (s.ctrl.state.flagValue('timed_hits') < 8 && r.grade == null) {
      _text(c, open ? 'ЖМИ!' : (r.defend ? 'защита…' : 'удар…'), Offset(at.dx, at.dy - base - 21), open ? 16 : 12, open ? col : const Color(0xFFD8DCE8), bold: open, center: true, outline: true);
    }
  }

  // ------------------------------------------------------------------ фон

  /// Какой пейзаж рисовать: по фону боя и карте.
  String _kind(String bg) {
    final map = s.ctrl.state.mapId;
    if (const {'great_forest', 'doldia', 'superd_forest'}.contains(map) && (bg == 'forest' || bg == 'field')) return 'deepforest';
    if (const {'necross', 'stone_forest'}.contains(map) && bg == 'waste') return 'demon';
    final place = placeBackdrop(map);
    if (place != null && (bg == 'city' || bg == mapDefs[map]?.battleBg)) return place;
    if (map == 'necross_hall') return 'manor';
    if (map == 'sky_fortress') return 'sky';
    return bg;
  }

  void _background(Canvas c, Size size, String bg) {
    s._scenery.paint(c, size, _kind(bg),
        hour: s.ctrl.timeOfDay, season: s.ctrl.sceneSeason, horizon: 0.34, t: m.time, animate: s.ctrl.settings.weather);
    // лёгкое затемнение к низу, чтобы бойцы читались
    c.drawRect(
      Rect.fromLTWH(0, size.height * 0.34, size.width, size.height * 0.66),
      Paint()
        ..shader = ui.Gradient.linear(Offset(0, size.height * 0.34), Offset(0, size.height), const [Color(0x00000000), Color(0x44000000)]),
    );
  }

  // ------------------------------------------------------------------ боец

  void _fighter(Canvas c, Combatant cb, Battle b, Size size) {
    final r0 = s._rects[cb.key];
    if (r0 == null) return;
    var r = r0;
    final deadT = m.deadT[cb.key] ?? 0;
    // рывок к цели
    if (m.lungeActor == cb.key && m.lungeTarget != null) {
      final to = s._rects[m.lungeTarget!];
      if (to != null) {
        final d = to.center - r.center;
        final reach = (d.distance - r.width * 0.6).clamp(0.0, 999.0);
        final dir = d.distance == 0 ? Offset.zero : d / d.distance;
        r = r.shift(dir * reach * 0.55 * Curves.easeInOut.transform(m.lunge.clamp(0.0, 1.0)));
        if (m.windup > 0) r = r.shift(-dir * 9 * Curves.easeOut.transform(m.windup.clamp(0.0, 1.0)));
      }
    }
    final sh = m.shakeOf[cb.key] ?? 0;
    if (sh > 0) r = r.shift(Offset(math.sin(m.time * 60) * 4 * sh, 0));
    final dg = m.dodge[cb.key];
    if (dg != null) {
      final k = math.sin((dg / 0.4).clamp(0.0, 1.0) * math.pi);
      r = r.shift(Offset((cb.isEnemy ? -1 : 1) * 22 * k, -10 * k));
    }
    if (!cb.isEnemy && m.fleeT > 0 && b.outcome == BattleOutcome.fled) r = r.shift(Offset(m.fleeT * 200, 0));

    final alpha = 1 - deadT;
    // тень
    c.drawOval(Rect.fromCenter(center: Offset(r.center.dx, r0.bottom - 2), width: r.width * 0.6, height: r.width * 0.16),
        Paint()..color = Color.fromRGBO(0, 0, 0, 0.35 * alpha));

    // цель можно выбрать — золотая стрелка
    final can = s.widget.targetable;
    final targetable = can != null && can(cb);
    if (targetable) {
      final bob = math.sin(m.time * 6) * 3;
      final ax = r0.center.dx, ay = r0.top - 10 + bob;
      final path = Path()
        ..moveTo(ax - 7, ay - 9)
        ..lineTo(ax + 7, ay - 9)
        ..lineTo(ax, ay)
        ..close();
      c.drawPath(path, Paint()..color = Pal.gold);
    }
    // ход этого бойца
    final active = s.ctrl.currentMember?.key == cb.key;
    if (active) {
      c.drawOval(Rect.fromCenter(center: Offset(r0.center.dx, r0.bottom - 2), width: r0.width * 0.9, height: r0.width * 0.26),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = Pal.gold.withValues(alpha: 0.6 + 0.4 * math.sin(m.time * 5)));
    }
    // свечение колдующего и магический круг под ногами
    if (m.glow == cb.key) {
      final g = 0.5 + 0.5 * math.sin(m.glowT * 10);
      c.drawCircle(r.center, r.width * 0.7,
          Paint()..shader = ui.Gradient.radial(r.center, r.width * 0.7, [Color.fromRGBO(140, 200, 255, 0.35 * g), const Color(0x00000000)]));
      final feet = Offset(r0.center.dx, r0.bottom - 2);
      final grow = Curves.easeOut.transform((m.glowT * 3).clamp(0.0, 1.0));
      c.save();
      c.translate(feet.dx, feet.dy);
      c.scale(1, 0.32);
      c.rotate(m.glowT * 2.4);
      final rad = r0.width * 0.62 * grow;
      final ring = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Color.fromRGBO(150, 210, 255, 0.85 * grow);
      c.drawCircle(Offset.zero, rad, ring);
      c.drawCircle(Offset.zero, rad * 0.72, ring..strokeWidth = 1.5);
      for (var i = 0; i < 6; i++) {
        final a = i * math.pi / 3;
        c.drawLine(Offset(math.cos(a), math.sin(a)) * rad * 0.72, Offset(math.cos(a + 2.1), math.sin(a + 2.1)) * rad * 0.72, ring);
      }
      c.restore();
    }

    // спрайт
    final paint = Paint()..filterQuality = FilterQuality.none;
    final fl = m.flash[cb.key] ?? 0;
    if (fl > 0.5) {
      paint.colorFilter = const ColorFilter.mode(Color(0xEEFFFFFF), BlendMode.srcATop);
    } else if (deadT > 0) {
      paint.colorFilter = ColorFilter.mode(Color.fromRGBO(60, 20, 40, 0.6 * deadT), BlendMode.srcATop);
    }
    if (alpha < 1) paint.color = Color.fromRGBO(0, 0, 0, alpha);
    final lunging = m.lungeActor == cb.key && m.lunge > 0.2;
    final anim = (m.time * 5).floor() % 4;
    int frame;
    if (cb.sprite.startsWith('mob:')) {
      frame = (cb.isEnemy ? 8 : 4) + anim;
    } else if (cb.sprite.startsWith('boss:')) {
      frame = (m.time * 7).floor();
    } else {
      frame = cb.isEnemy ? (lunging ? 18 : 8) : (lunging ? 17 : 4);
    }
    final armored = cb.has(Status.armored) && cb.alive;
    if (armored) {
      // магический доспех: стальной силуэт крупнее бойца и голубое ядро на груди
      final big = Rect.fromCenter(center: r.center.translate(0, -r.height * 0.06), width: r.width * 1.2, height: r.height * 1.2);
      final pulse = 0.5 + 0.5 * math.sin(m.time * 6);
      c.drawCircle(big.center, big.width * 0.62,
          Paint()..shader = ui.Gradient.radial(big.center, big.width * 0.62, [Color.fromRGBO(120, 200, 255, 0.28 + 0.12 * pulse), const Color(0x00000000)]));
      paint.colorFilter = fl > 0.5
          ? const ColorFilter.mode(Color(0xEEFFFFFF), BlendMode.srcATop)
          : const ColorFilter.mode(Color(0x8A8A96AA), BlendMode.srcATop);
      atlas.draw(c, cb.sprite, big, frame: frame, paint: paint);
      c.drawCircle(big.center.translate(0, big.height * 0.05), 3.5,
          Paint()..color = Color.fromRGBO(140, 220, 255, 0.7 + 0.3 * pulse));
    } else if (deadT < 1) {
      final sink = deadT * r.height * 0.15;
      atlas.draw(c, cb.sprite, r.shift(Offset(0, sink)), frame: frame, paint: paint);
      if (cb.alive) _heldWeapon(c, cb, r, fl > 0.5);
    }

    // имя, полоска, стойка, слабости, статусы — у врагов под ногами (у отряда всё это на карточках справа)
    if (!cb.isEnemy || deadT >= 1) return;
    final hp = (m.shownHp[cb.key] ?? cb.hp.toDouble()).clamp(0, cb.maxHp.toDouble()).toDouble();
    final w = (r0.width * 0.9).clamp(70.0, 130.0);
    final x = r0.center.dx - w / 2;
    final y = math.min(r0.bottom + 2, size.height - 36);
    _text(c, cb.name, Offset(r0.center.dx, y), 10.5, Colors.white.withValues(alpha: alpha), center: true, outline: true, maxWidth: w + 80);
    _bar(c, Rect.fromLTWH(x, y + 13, w, 6), hp / cb.maxHp, Pal.hp, alpha);
    final next = cb.nextMove;
    if (cb.alive && next != null && s.ctrl.battlePhase == BattlePhase.choosing) {
      final eye = b.party.any((p) => p.sheet?.hasPerk('demon_eye') ?? false);
      final after = eye ? cb.moveAt(1) : null;
      final heavy = next.mult >= 1.5 || next.kind == MoveKind.hitAll || next.kind == MoveKind.dispel;
      _text(c, '${_moveIcon(next)} ${next.name}${after != null ? ' → ${after.name}' : ''}', Offset(r0.center.dx, math.max(18, r0.top - 13)), 10,
          heavy ? const Color(0xFFFF9A7A) : const Color(0xFFFFE0A0), center: true, outline: true);
    }
    final sy = y + 21;
    var left = x;
    if (cb.alive && cb.maxStance > 0) {
      // стойка: ромбики; пустые — сбито
      const d = 3.6;
      for (var k = 0; k < cb.maxStance; k++) {
        final filled = k < cb.stance;
        final px = x + d + k * (d * 2 + 1);
        final path = Path()
          ..moveTo(px, sy)
          ..lineTo(px + d, sy + d)
          ..lineTo(px, sy + 2 * d)
          ..lineTo(px - d, sy + d)
          ..close();
        c.drawPath(path, Paint()..color = (filled ? const Color(0xFFE8C870) : const Color(0x773A3A50)).withValues(alpha: alpha));
        left = px + d + 3;
      }
    }
    if (cb.alive && cb.enemy != null) {
      final known = s.ctrl.state.bestiary.containsKey(cb.enemy!.id);
      final weak = b.visibleWeak(cb, known: known);
      final label = weak.isNotEmpty ? 'слаб ${weak.map((e) => e.icon).join()}' : (known ? '' : 'слаб ?');
      final icons = cb.statuses.keys.where((st) => st != Status.defending).map((st) => st.icon).take(5).join();
      final line = [if (label.isNotEmpty) label, if (icons.isNotEmpty) icons].join('  ');
      if (line.isNotEmpty) {
        final beside = left < x + w * 0.62;
        _text(c, line, Offset(beside ? left : r0.center.dx, beside ? sy - 3 : sy + 8), 9.5, const Color(0xFF9AD8FF).withValues(alpha: alpha),
            center: !beside, outline: true);
      }
    }
  }

  /// Оружие в руке: то самое, что надето. В покое чуть качается, при ударе рубит, при колдовстве поднимается.
  void _heldWeapon(Canvas c, Combatant cb, Rect r, bool flash) {
    final id = cb.isEnemy ? _foeWeapon(cb) : cb.sheet?.weapon;
    if (id == null || id.endsWith('fists') || id.endsWith('gloves') || cb.sprite.startsWith('mob:')) return;
    final side = cb.isEnemy ? 1.0 : -1.0; // отряд смотрит влево, враги — вправо
    final src = atlas.iconSrc('i_$id');
    if (src == null) return;
    final magic = (itemById[id]?.magic ?? 0) > 0 && (itemById[id]?.atk ?? 0) < (itemById[id]?.magic ?? 0);
    final k = r.width / 16;
    final size = 24 * k * (magic ? 0.66 : 0.6);
    final casting = m.glow == cb.key;
    var angle = (magic ? -0.42 : -0.1) + math.sin(m.time * 2.2 + r.left) * 0.05;
    var hand = Offset(r.center.dx + side * 3.8 * k, r.top + 12.6 * k);
    if (m.lungeActor == cb.key && (m.lunge > 0 || m.windup > 0)) {
      angle = m.lunge > 0 ? -0.75 + 2.1 * Curves.easeIn.transform(m.lunge.clamp(0.0, 1.0)) : -0.1 - 0.75 * m.windup.clamp(0.0, 1.0);
      hand += Offset(side * 1.5 * k * m.lunge, 0);
    } else if (casting) {
      final up = Curves.easeOut.transform((m.glowT * 4).clamp(0.0, 1.0));
      angle = angle * (1 - up) - 0.62 * up;
      hand += Offset(0, -2.4 * k * up);
    } else if (cb.has(Status.defending)) {
      angle = -0.75;
      hand += Offset(side * 0.6 * k, -0.6 * k);
    }
    c.save();
    c.translate(hand.dx, hand.dy);
    c.scale(side, 1);
    c.rotate(angle);
    if (casting) {
      final tip = Offset(size * 0.72, -size * 0.72), g = 0.6 + 0.4 * math.sin(m.glowT * 12);
      c.drawCircle(tip, 8 * k, Paint()..shader = ui.Gradient.radial(tip, 8 * k, [Color.fromRGBO(160, 220, 255, 0.55 * g), const Color(0x00000000)]));
    }
    final paint = Paint()..filterQuality = FilterQuality.none;
    if (flash) paint.colorFilter = const ColorFilter.mode(Color(0xEEFFFFFF), BlendMode.srcATop);
    c.drawImageRect(atlas.icons, src, Rect.fromLTWH(-size * 4 / 24, -size * 20 / 24, size, size), paint);
    c.restore();
  }

  /// Чем вооружён враг-человек: по спрайту, маги — с посохами, на тренировках — деревянные мечи.
  static String? _foeWeapon(Combatant cb) {
    final e = cb.enemy;
    if (e == null || !cb.sprite.startsWith('char:')) return null;
    final n = e.name.toLowerCase();
    if (n.contains('урок') || n.contains('спарринг')) return 'wood_sword';
    if (RegExp(r'(^|[ -])маг($|[ -])').hasMatch(n)) return 'mage_staff';
    return const {
      'goblin': 'wood_sword',
      'bandit': 'short_sword',
      'father': 'paul_sword',
      'skeleton': 'short_sword',
      'demon_m': 'short_sword',
      'smuggler': 'short_sword',
      'beast_warrior': 'short_sword',
      'slaver': 'short_sword',
      'mage_enemy': 'mage_staff',
      'slaver_boss': 'katana',
      'gladiator': 'katana',
      'snow_bandit': 'short_sword',
      'cliff': 'mage_staff',
      'adv_m': 'iron_sword',
      'adv_f': 'katana',
      'luke': 'rapier',
      'demon_guard': 'ruijerd_spear',
      'kidnapper': 'short_sword',
      'noble_girl': 'iron_sword',
      'ghislaine': 'katana',
      'demon_f': 'gal_sword',
      'guard': 'iron_sword',
      'north_guard': 'north_fang',
      'hero': 'iron_sword',
      'knight_gold': 'asura_guard_sword',
      'old_woman': 'katana',
    }[cb.sprite.substring(5)];
  }

  static String _moveIcon(EnemyMove mv) => switch (mv.kind) {
        MoveKind.hitAll => '🌪',
        MoveKind.stunHit => '💫',
        MoveKind.poisonHit => '☠',
        MoveKind.howl => '📣',
        MoveKind.heal => '✚',
        MoveKind.guard => '🛡',
        MoveKind.spell => mv.element?.icon ?? '✨',
        MoveKind.dispel => '❌',
        MoveKind.hit => mv.mult >= 1.5 ? '💥' : '⚔',
      };

  /// Карточка бойца отряда: лицо, имя, здоровье и мана с числами, статусы. Нажатие выбирает его целью.
  void _card(Canvas c, Combatant cb, Rect r) {
    final active = s.ctrl.currentMember?.key == cb.key;
    final can = s.widget.targetable;
    final targetable = can != null && can(cb);
    final fl = m.flash[cb.key] ?? 0;
    final sh = m.shakeOf[cb.key] ?? 0;
    if (sh > 0) r = r.shift(Offset(math.sin(m.time * 60) * 2.5 * sh, 0));
    if (active) r = r.shift(const Offset(-6, 0));
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(5));
    c.drawRRect(rr, Paint()..color = Color.lerp(cb.alive ? const Color(0xD8141A2E) : const Color(0xD8241418), const Color(0xFFB03030), fl * 0.6)!);
    final pulse = 0.65 + 0.35 * math.sin(m.time * 5);
    c.drawRRect(
        rr,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = active || targetable ? 2 : 1
          ..color = targetable
              ? const Color(0xFF8AF07A).withValues(alpha: pulse)
              : active
                  ? Pal.gold.withValues(alpha: pulse)
                  : const Color(0x66D8B25A));
    final compact = r.height < 46;
    final fs = compact ? r.height - 8 : 38.0;
    final face = Rect.fromLTWH(r.left + 4, r.center.dy - fs / 2, fs, fs);
    final sprite = cb.sprite.startsWith('char:') ? cb.sprite.substring(5) : cb.sprite;
    atlas.draw(c, atlas.faceFor(sprite), face,
        paint: Paint()
          ..filterQuality = FilterQuality.none
          ..colorFilter = cb.alive ? null : const ColorFilter.mode(Color(0xAA401010), BlendMode.srcATop));
    final x = face.right + 5, w = r.right - 6 - x;
    var y = r.top + (compact ? 2 : 4);
    _text(c, cb.name, Offset(x, y), 10.5, active ? Pal.gold : Colors.white, bold: true, maxWidth: w);
    y += 13;
    final hp = (m.shownHp[cb.key] ?? cb.hp.toDouble()).clamp(0, cb.maxHp.toDouble()).toDouble();
    final f = hp / cb.maxHp;
    _bar(c, Rect.fromLTWH(x, y, w, 9), f, f < 0.3 ? Color.lerp(Pal.hp, const Color(0xFFFFB040), pulse)! : Pal.hp, 1);
    _text(c, cb.alive ? '${hp.round()}/${cb.maxHp}' : 'без сил', Offset(x + w / 2, y - 1), 8.5, Colors.white, center: true, outline: true);
    y += 11;
    if (cb.maxMp > 0) {
      final mp = (m.shownMp[cb.key] ?? cb.mp.toDouble()).clamp(0, cb.maxMp.toDouble()).toDouble();
      _bar(c, Rect.fromLTWH(x, y, w, 7), mp / cb.maxMp, Pal.mp, 1);
      _text(c, '${mp.round()}', Offset(x + w / 2, y - 2), 8, const Color(0xFFD0E4FF), center: true, outline: true);
      y += 9;
    }
    final icons = [
      if (cb.back) '⤵',
      for (final st in cb.statuses.keys) st.icon,
    ].take(6).join();
    if (icons.isNotEmpty && y + 10 <= r.bottom + 2) _text(c, icons, Offset(x, y - 1), 9, const Color(0xFFC8B0FF), outline: true);
    if (s.ctrl.battlePhase == BattlePhase.choosing && s.ctrl.commands.containsKey(cb.key)) {
      _text(c, '✓', Offset(r.right - 12, r.top + 2), 11, const Color(0xFF8AF07A), bold: true, outline: true);
    }
  }

  void _bar(Canvas c, Rect r, double f, Color color, double alpha) {
    c.drawRRect(RRect.fromRectAndRadius(r, const Radius.circular(2)), Paint()..color = Color.fromRGBO(10, 12, 24, 0.8 * alpha));
    final fill = Rect.fromLTWH(r.left + 1, r.top + 1, (r.width - 2) * f.clamp(0.0, 1.0), r.height - 2);
    c.drawRRect(RRect.fromRectAndRadius(fill, const Radius.circular(1.5)), Paint()..color = color.withValues(alpha: alpha));
  }

  static Color _schoolColor(String school) => switch (school) {
        'fire' => const Color(0xFFFF8A30),
        'water' => const Color(0xFF5AA8FF),
        'ice' => const Color(0xFFC8F0FF),
        'earth' => const Color(0xFFB08A5A),
        'wind' => const Color(0xFF8AF0A0),
        'heal' => const Color(0xFF8AF07A),
        _ => const Color(0xFFFFF080),
      };

  /// Летящее заклинание: у каждой школы — свой снаряд.
  void _bolt(Canvas c, Offset from, Offset to, String school, double t) {
    final col = _schoolColor(school);
    // земля летит дугой, остальное — прямо
    final arc = school == 'earth' ? 60.0 : 14.0;
    Offset at(double k) => Offset.lerp(from, to, k)! + Offset(0, -math.sin(k * math.pi) * arc);
    final p = at(t);
    switch (school) {
      case 'fire':
        for (var i = 5; i >= 0; i--) {
          final q = at((t - i * 0.04).clamp(0.0, 1.0));
          c.drawCircle(q, 9.0 - i, Paint()..color = col.withValues(alpha: 0.18 + (5 - i) * 0.1));
        }
        c.drawCircle(p, 6, Paint()..color = const Color(0xFFFFF0B0));
      case 'water':
        for (var i = 4; i >= 0; i--) {
          c.drawCircle(at((t - i * 0.035).clamp(0.0, 1.0)), 5.0 - i * 0.6, Paint()..color = col.withValues(alpha: 0.25 + (4 - i) * 0.15));
        }
      case 'ice':
        final path = Path()
          ..moveTo(p.dx + 10, p.dy)
          ..lineTo(p.dx, p.dy - 5)
          ..lineTo(p.dx - 10, p.dy)
          ..lineTo(p.dx, p.dy + 5)
          ..close();
        c.drawPath(path, Paint()..color = col);
        c.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = Colors.white);
      case 'earth':
        c.save();
        c.translate(p.dx, p.dy);
        c.rotate(t * 9);
        c.drawRect(const Rect.fromLTWH(-6, -6, 12, 12), Paint()..color = col);
        c.drawRect(const Rect.fromLTWH(-6, -6, 12, 4), Paint()..color = const Color(0xFFD8B888));
        c.restore();
      case 'wind':
        for (var i = 0; i < 3; i++) {
          final q = at((t - i * 0.06).clamp(0.0, 1.0));
          c.drawArc(Rect.fromCircle(center: q, radius: 10.0 - i * 2), t * 14 + i, 2.4, false,
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 2.5 - i * 0.6
                ..color = col.withValues(alpha: 0.9 - i * 0.25));
        }
      default:
        c.drawCircle(p, 5, Paint()..color = col);
    }
  }

  /// Удар заклинания у цели: огонь — кольцо жара, вода — всплеск, ветер — вихрь, земля — обломки сверху, лёд — иней.
  void _bloom(Canvas c, Offset at, String school, double t) {
    final k = (t / 0.7).clamp(0.0, 1.0);
    final a = 1 - k;
    final col = _schoolColor(school);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * a + 0.5
      ..color = col.withValues(alpha: 0.85 * a);
    switch (school) {
      case 'fire':
        c.drawCircle(at, 10 + k * 46, ring);
        c.drawCircle(at, 6 + k * 24, Paint()..color = col.withValues(alpha: 0.25 * a));
      case 'water':
        c.drawOval(Rect.fromCenter(center: at + const Offset(0, 22), width: 20 + k * 80, height: 6 + k * 18), ring);
        for (var i = 0; i < 6; i++) {
          final x = at.dx - 20 + i * 8;
          final y = at.dy - math.sin(k * math.pi) * (24 + i % 3 * 8) + 10;
          c.drawCircle(Offset(x, y), 2.2, Paint()..color = col.withValues(alpha: a));
        }
      case 'ice':
        for (var i = 0; i < 8; i++) {
          final ang = i * math.pi / 4;
          final r = 8 + k * 30;
          c.drawLine(at, at + Offset(math.cos(ang) * r, math.sin(ang) * r),
              Paint()
                ..strokeWidth = 2 * a + 0.5
                ..color = col.withValues(alpha: a));
        }
      case 'wind':
        for (var i = 0; i < 3; i++) {
          c.drawArc(Rect.fromCircle(center: at, radius: 14 + i * 9 + k * 10), k * 10 + i * 2.1, 2.2, false, ring);
        }
      case 'earth':
        for (var i = 0; i < 5; i++) {
          final x = at.dx - 24 + i * 12;
          final y = at.dy - 60 + math.min(1.0, k * 1.6 + i * 0.05) * 60;
          c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 7, height: 7), Paint()..color = col.withValues(alpha: a));
        }
        c.drawOval(Rect.fromCenter(center: at + const Offset(0, 20), width: 30 + k * 40, height: 8 + k * 6),
            Paint()..color = const Color(0xFFD8C8A0).withValues(alpha: 0.4 * a));
      case 'heal':
        for (var i = 0; i < 6; i++) {
          final x = at.dx - 20 + i * 8;
          final y = at.dy + 20 - k * (40 + (i % 3) * 10);
          final p = Paint()..color = col.withValues(alpha: a);
          c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 6, height: 2), p);
          c.drawRect(Rect.fromCenter(center: Offset(x, y), width: 2, height: 6), p);
        }
        c.drawRect(Rect.fromCenter(center: at, width: 26, height: 70),
            Paint()..color = col.withValues(alpha: 0.12 * a));
      default:
        // молния — зигзаг сверху
        final path = Path()..moveTo(at.dx, at.dy - 90);
        for (var i = 1; i <= 6; i++) {
          path.lineTo(at.dx + (i.isOdd ? 8 : -8), at.dy - 90 + i * 15);
        }
        c.drawPath(path, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3 * a + 1
          ..color = col.withValues(alpha: a));
    }
  }

  void _text(Canvas c, String text, Offset at, double size, Color color,
      {bool bold = false, bool center = false, bool outline = false, double maxWidth = double.infinity}) {
    TextPainter tp(Paint? fg, Color? col) => TextPainter(
          text: TextSpan(
            text: text,
            style: TextStyle(
              fontFamily: pixelFont,
              fontFamilyFallback: const ['Roboto', 'Noto Color Emoji'],
              fontSize: size,
              fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              foreground: fg,
              color: col,
            ),
          ),
          textDirection: TextDirection.ltr,
          maxLines: 1,
          ellipsis: maxWidth.isFinite ? '…' : null,
        )..layout(maxWidth: maxWidth);
    final main = tp(null, color);
    final pos = center ? Offset(at.dx - main.width / 2, at.dy) : at;
    if (outline) {
      final o = tp(
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = Color.fromRGBO(0, 0, 0, 0.8 * color.a),
          null);
      o.paint(c, pos);
    }
    main.paint(c, pos);
  }

  @override
  bool shouldRepaint(covariant _StagePainter old) => true;
}
