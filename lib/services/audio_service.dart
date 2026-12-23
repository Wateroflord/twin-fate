/// Настоящий звук на телефоне (audioplayers). Музыка — один плеер с плавной сменой трека,
/// звуки — несколько плееров по кругу, чтобы удары и шаги не обрывали друг друга.
library;

import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'sound.dart';

class AudioService extends Sound {
  AudioService();

  final AudioPlayer _music = AudioPlayer(playerId: 'music');
  final AudioPlayer _amb = AudioPlayer(playerId: 'ambient');
  String? _ambLoop;
  double _ambVol = 0.5;
  final List<AudioPlayer> _pool = [for (var i = 0; i < 6; i++) AudioPlayer(playerId: 'sfx$i')];
  int _next = 0;
  String? _track;
  double _musicVol = 0.6;
  double _sfxVol = 0.8;
  Timer? _fade;
  bool _paused = false;
  final Map<String, DateTime> _lastPlayed = {};

  Future<void> init() async {
    try {
      await AudioPlayer.global.setAudioContext(AudioContextConfig(focus: AudioContextConfigFocus.mixWithOthers).build());
      await _music.setReleaseMode(ReleaseMode.loop);
      await _amb.setReleaseMode(ReleaseMode.loop);
      for (final p in _pool) {
        await p.setPlayerMode(PlayerMode.lowLatency);
        await p.setReleaseMode(ReleaseMode.stop);
      }
    } catch (_) {
      // без звука игра всё равно работает
    }
  }

  @override
  void setVolumes(double music, double sfx) {
    _musicVol = music;
    _sfxVol = sfx;
    if (_fade == null) _music.setVolume(_musicVol).catchError((_) {});
    _amb.setVolume((_sfxVol * _ambVol).clamp(0.0, 1.0)).catchError((_) {});
  }

  @override
  void ambient(String? loop, {double volume = 0.5}) {
    if (loop == _ambLoop && volume == _ambVol) return;
    final changed = loop != _ambLoop;
    _ambLoop = loop;
    _ambVol = volume;
    if (!changed) {
      _amb.setVolume((_sfxVol * _ambVol).clamp(0.0, 1.0)).catchError((_) {});
      return;
    }
    _amb.stop().then((_) async {
      final loop = _ambLoop;
      if (loop == null || _paused || _sfxVol <= 0) return;
      await _amb.play(AssetSource('audio/sfx/$loop.ogg'), volume: (_sfxVol * _ambVol).clamp(0.0, 1.0));
    }).catchError((_) {});
  }

  @override
  void music(String? track) {
    if (track == _track) return;
    _track = track;
    _fade?.cancel();
    final start = _music.volume;
    var t = 0;
    // затухание старого трека ~0.5 с, потом новый
    _fade = Timer.periodic(const Duration(milliseconds: 50), (timer) async {
      t++;
      final k = 1 - t / 10;
      if (k > 0) {
        _music.setVolume(start * k).catchError((_) {});
        return;
      }
      timer.cancel();
      _fade = null;
      try {
        await _music.stop();
        if (_track != null && !_paused) {
          await _music.setVolume(_musicVol);
          await _music.play(AssetSource('audio/music/$_track.ogg'), volume: _musicVol);
        }
      } catch (_) {}
    });
  }

  DateTime _buzzed = DateTime.fromMillisecondsSinceEpoch(0);

  /// Вибрация под звук: удары — коротко, криты и взрывы — сильнее, находки и уровни — мягко.
  void _buzz(String name) {
    if (!haptics) return;
    final kind = switch (name) {
      'finisher' || 'explosion' || 'thunder' || 'gameover' => 3,
      'crit' || 'clank' || 'levelup' || 'powerup' || 'secret' || 'victory' => 2,
      'hit' || 'hit2' || 'slash2' || 'impact' || 'bonus' || 'armor_on' => 1,
      _ => 0,
    };
    if (kind == 0) return;
    final now = DateTime.now();
    if (now.difference(_buzzed).inMilliseconds < 90) return;
    _buzzed = now;
    (switch (kind) { 3 => HapticFeedback.heavyImpact(), 2 => HapticFeedback.mediumImpact(), _ => HapticFeedback.lightImpact() }).catchError((_) {});
  }

  @override
  void sfx(String name, {double volume = 1, double rate = 1}) {
    if (_paused) return;
    if (volume >= 0.35) _buzz(name); // тихие звуки фона телефон не трясут
    if (_sfxVol <= 0) return;
    // один и тот же звук не чаще раза в 60 мс (например, много попаданий подряд)
    final now = DateTime.now();
    final last = _lastPlayed[name];
    if (last != null && now.difference(last).inMilliseconds < 60) return;
    _lastPlayed[name] = now;
    final p = _pool[_next];
    _next = (_next + 1) % _pool.length;
    p.stop().then((_) async {
      await p.setPlaybackRate(rate);
      await p.play(AssetSource('audio/sfx/$name.ogg'), volume: (_sfxVol * volume).clamp(0.0, 1.0));
    }).catchError((_) {});
  }

  @override
  void pause() {
    _paused = true;
    _music.pause().catchError((_) {});
    _amb.pause().catchError((_) {});
  }

  @override
  void resume() {
    if (!_paused) return;
    _paused = false;
    if (_track != null) _music.resume().catchError((_) {});
    if (_ambLoop != null) _amb.resume().catchError((_) {});
  }
}
