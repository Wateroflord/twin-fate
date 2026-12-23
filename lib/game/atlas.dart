/// Все картинки игры (Ninja Adventure, CC0) и как из них вырезать нужный кадр.
/// Им пользуется и мир (TwinGame), и интерфейс (портреты, бой, иконки).
library;

import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import '../core/looks.dart';
import '../core/world.dart';

/// Направления в листах персонажей и монстров: вниз, влево, вправо, вверх (по 4 кадра шага).
int dirIndex(String facing) => switch (facing) { 'left' => 1, 'right' => 2, 'up' => 3, _ => 0 };

class Atlas {
  Atlas({
    required this.m,
    required this.chars,
    required this.mobs,
    required this.bosses,
    required this.faces,
    required this.fx,
    required this.icons,
    required this.ground,
    required this.objects,
    this.groundAutumn,
    this.groundWinter,
    this.objectsAutumn,
    this.objectsWinter,
  });

  final SpriteManifest m;
  final ui.Image chars;
  final ui.Image mobs;
  final ui.Image bosses;
  final ui.Image faces;
  final ui.Image fx;
  final ui.Image icons;
  final ui.Image ground;
  final ui.Image objects;

  /// Те же листы в осенних и зимних цветах (tools/build_tiles.py).
  final ui.Image? groundAutumn, groundWinter, objectsAutumn, objectsWinter;

  /// Листы земли и предметов для времени года (0 весна … 3 зима).
  ui.Image groundFor(int season) => (season == 3 ? groundWinter : season == 2 ? groundAutumn : null) ?? ground;
  ui.Image objectsFor(int season) => (season == 3 ? objectsWinter : season == 2 ? objectsAutumn : null) ?? objects;

  static Future<Atlas> load(SpriteManifest m, Future<ui.Image> Function(String path) image) async => Atlas(
        m: m,
        chars: await image('assets/images/chars.png'),
        mobs: await image('assets/images/mobs.png'),
        bosses: await image('assets/images/bosses.png'),
        faces: await image('assets/images/faces.png'),
        fx: await image('assets/images/fx.png'),
        icons: await image('assets/images/icons.png'),
        ground: await image('assets/images/ground.png'),
        objects: await image('assets/images/objects.png'),
        groundAutumn: await image('assets/images/ground_autumn.png'),
        groundWinter: await image('assets/images/ground_winter.png'),
        objectsAutumn: await image('assets/images/objects_autumn.png'),
        objectsWinter: await image('assets/images/objects_winter.png'),
      );

  final Paint px = Paint()
    ..filterQuality = FilterQuality.none
    ..isAntiAlias = false;

  // ------------------------------------------------------------------ источники кадров

  /// Персонаж: 20 кадров 16×16 в строке. frame = dir*4 + шаг, удар = 16 + dir.
  Rect charSrc(String name, int frame) {
    final row = m.chars[lookOf(name)] ?? 0;
    return Rect.fromLTWH(frame * 16.0, row * 16.0, 16, 16);
  }

  /// Монстр/животное: 16 кадров 32×32 в строке (dir*4 + кадр).
  Rect mobSrc(String name, int frame) {
    final row = m.mobs[name] ?? 0;
    return Rect.fromLTWH((frame % 16) * 32.0, row * 32.0, 32, 32);
  }

  Rect? bossSrc(String name, int frame) {
    final s = m.bosses[name];
    if (s == null) return null;
    return Rect.fromLTWH((frame % s.n) * s.w.toDouble(), s.y.toDouble(), s.w.toDouble(), s.h.toDouble());
  }

  Rect? faceSrc(String name) {
    final i = m.faces[name == 'hero_0' ? 'hero' : lookOf(name)] ?? m.mobFaces[name];
    if (i == null) return null;
    return Rect.fromLTWH((i % 16) * 38.0, (i ~/ 16) * 38.0, 38, 38);
  }

  Rect? iconSrc(String name) {
    final i = m.icons[name];
    if (i == null) return null;
    return Rect.fromLTWH((i % 16) * 24.0, (i ~/ 16) * 24.0, 24, 24);
  }

  Rect groundSrc(int i) {
    final per = m.groundPerRow;
    return Rect.fromLTWH((i % per) * 16.0, (i ~/ per) * 16.0, 16, 16);
  }

  Rect? objectSrc(String name) {
    final r = m.objects[name];
    if (r == null) return null;
    return Rect.fromLTWH(r[0].toDouble(), r[1].toDouble(), r[2].toDouble(), r[3].toDouble());
  }

  Rect? fxSrc(String name, int frame) {
    final s = m.fx[name];
    if (s == null) return null;
    return Rect.fromLTWH((frame % s.n) * s.w.toDouble(), s.y.toDouble(), s.w.toDouble(), s.h.toDouble());
  }

  int fxFrames(String name) => m.fx[name]?.n ?? 1;

  // ------------------------------------------------------------------ рисование

  /// Рисует спрайт по строке вида 'hero', 'char:bandit', 'mob:wolf', 'boss:boss_slime', 'face:hero', 'icon:herb'
  /// в прямоугольник dst. Для боссов кадр выбирается по модулю их длины.
  void draw(Canvas c, String sprite, Rect dst, {int frame = 0, bool flip = false, Paint? paint}) {
    final p = paint ?? px;
    final (img, src) = source(sprite, frame);
    if (src == null) return;
    if (flip) {
      c.save();
      c.translate(dst.center.dx, 0);
      c.scale(-1, 1);
      c.drawImageRect(img, src, Rect.fromLTWH(-dst.width / 2, dst.top, dst.width, dst.height), p);
      c.restore();
    } else {
      c.drawImageRect(img, src, dst, p);
    }
  }

  (ui.Image, Rect?) source(String sprite, int frame) {
    final i = sprite.indexOf(':');
    final kind = i < 0 ? 'char' : sprite.substring(0, i);
    final name = i < 0 ? sprite : sprite.substring(i + 1);
    return switch (kind) {
      'mob' => (mobs, m.mobs.containsKey(name) ? mobSrc(name, frame) : null),
      'boss' => (bosses, bossSrc(name, frame)),
      'face' => (faces, faceSrc(name)),
      'icon' => (icons, iconSrc(name)),
      'obj' => (objects, objectSrc(name)),
      'fx' => (fx, fxSrc(name, frame)),
      _ => (chars, charSrc(name, frame)),
    };
  }

  /// Натуральный размер кадра спрайта в пикселях.
  Size naturalSize(String sprite) {
    final (_, src) = source(sprite, 0);
    return src?.size ?? const Size(16, 16);
  }

  /// Портрет для диалога: сначала настоящий faceset, иначе — кадр персонажа.
  String faceFor(String sprite) {
    final name = sprite.replaceFirst(RegExp(r'^(char|mob|boss):'), '');
    if (m.faces.containsKey(name) || m.mobFaces.containsKey(name)) return 'face:$name';
    return sprite;
  }
}
