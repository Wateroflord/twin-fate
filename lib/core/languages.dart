/// Языки мира. Пока язык выучен плохо, речь на нём показывается тарабарщиной.
library;

class Language {
  const Language(this.id, this.name, this.desc, this.syllables);
  final String id;
  final String name;
  final String desc;

  /// Из этих слогов собирается «непонятная» речь.
  final List<String> syllables;
}

const List<Language> languages = [
  Language('human', 'Язык Бога Людей', 'Общий язык Центрального континента. На нём говорят в Асуре.',
      ['ба', 'ма', 'ду', 'ли', 'то', 'нэ', 'ро', 'са']),
  Language('demon', 'Язык Бога Демонов', 'Язык Демонического континента. Рокси говорит на нём с детства.',
      ['кха', 'зу', 'рр', 'ут', 'гра', 'шэ', 'ок', 'вай']),
  Language('beast', 'Язык Бога Зверей', 'Язык звериного народа из Великого леса.',
      ['ну', 'рав', 'мья', 'го', 'рр', 'ки', 'вау', 'нья']),
  Language('heaven', 'Язык Бога Небес', 'Язык небесного народа. Звучит как ветер.', ['сии', 'ал', 'фэ', 'ли', 'ору']),
  Language('sea', 'Язык Бога Морей', 'Язык морского народа.', ['блу', 'ом', 'ша', 'ваа', 'лу']),
  Language('fight', 'Язык Бога Битвы', 'Язык Бегарита и тамошних воинов.', ['дар', 'гхо', 'ттэ', 'кор']),
];

final Map<String, Language> languageById = {for (final l in languages) l.id: l};

/// Сколько нужно знать язык, чтобы понимать всё.
const int fluent = 70;

int _hash(String s) {
  var h = 2166136261;
  for (final c in s.codeUnits) {
    h = (h ^ c) * 16777619 & 0x7fffffff;
  }
  return h;
}

/// Превращает фразу в частично понятную, в зависимости от знания языка (0..100).
/// Без случайности: одна и та же фраза при одном знании выглядит одинаково.
String garble(String text, String langId, int knowledge) {
  if (knowledge >= fluent) return text;
  final lang = languageById[langId] ?? languages.first;
  final words = text.split(' ');
  final chance = (knowledge * 100 / fluent).round();
  final out = <String>[];
  var aside = false; // ремарка в скобках — это не речь, её понимаем всегда
  for (var i = 0; i < words.length; i++) {
    final w = words[i];
    if (w.startsWith('(')) aside = true;
    final skip = aside;
    if (w.contains(')')) aside = false;
    if (skip) {
      out.add(w);
      continue;
    }
    final h = _hash('$w#$i#$langId');
    // Имена (слово с большой буквы не в начале фразы) узнаются на слух даже без знания языка.
    final isName = i > 0 && w.isNotEmpty && w[0] != w[0].toLowerCase();
    if (w.isEmpty || isName || h % 100 < chance) {
      out.add(w);
      continue;
    }
    final letters = w.replaceAll(RegExp(r'[^\p{L}]', unicode: true), '').length;
    final count = (letters / 2.5).ceil().clamp(1, 4);
    final sb = StringBuffer();
    for (var k = 0; k < count; k++) {
      sb.write(lang.syllables[(h >> (k * 3)) % lang.syllables.length]);
    }
    final tail = RegExp(r'[.,!?…]+$').firstMatch(w)?.group(0) ?? '';
    out.add('$sb$tail');
  }
  return out.join(' ');
}
