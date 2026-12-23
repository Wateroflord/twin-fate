/// Готовые надписи для рисования на холсте: разметка текста — дорогая, а в бою одни и те же имена
/// и числа рисуются каждый кадр. Хранит последние несколько сотен.
library;

import 'package:flutter/painting.dart';

class TextCache {
  static final Map<String, TextPainter> _all = {};
  static const _limit = 320;

  static TextPainter get(String key, TextPainter Function() make) {
    final had = _all.remove(key);
    if (had != null) return _all[key] = had; // снова последним в очереди
    if (_all.length >= _limit) {
      for (final k in _all.keys.take(_limit ~/ 4).toList()) {
        _all.remove(k)?.dispose();
      }
    }
    return _all[key] = make();
  }
}
