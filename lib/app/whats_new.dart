/// «Что нового»: список изменений прямо в игре — тот же текст, что и у выпуска (docs/whats_new.md).
library;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'theme.dart';

Future<void> showWhatsNew(BuildContext context) async {
  final text = await rootBundle.loadString('docs/whats_new.md');
  if (!context.mounted) return;
  await showDialog<void>(
    context: context,
    builder: (d) => Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
      child: Container(
        width: 640,
        padding: const EdgeInsets.fromLTRB(16, 6, 10, 10),
        decoration: panelBox(),
        child: Column(children: [
          Row(children: [
            const Expanded(
              child: Text('Что нового', style: TextStyle(color: Pal.gold, fontSize: 18, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
            ),
            IconButton(onPressed: () => Navigator.pop(d), icon: const Icon(Icons.close, color: Pal.gold)),
          ]),
          Expanded(
            child: Scrollbar(
              child: ListView(primary: true, padding: const EdgeInsets.only(right: 10, bottom: 12), children: markdownLines(text)),
            ),
          ),
        ]),
      ),
    ),
  );
}

/// Простая разметка: «## заголовок», «- пункт», «**жирный**», «---».
List<Widget> markdownLines(String text) {
  const body = TextStyle(fontSize: 14, height: 1.32, color: Pal.text);
  final out = <Widget>[];
  for (final raw in text.split('\n').skip(1)) {
    final line = raw.trimRight();
    if (line.trim().isEmpty) {
      out.add(const SizedBox(height: 7));
    } else if (line.trim() == '---') {
      out.add(const Divider(color: Pal.goldDim, height: 22));
    } else if (line.startsWith('#')) {
      out.add(Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Text(line.replaceFirst(RegExp(r'^#+\s*'), ''),
            style: const TextStyle(fontSize: 17, color: Pal.gold, fontWeight: FontWeight.bold, fontFamily: pixelFont)),
      ));
    } else if (line.trimLeft().startsWith('- ')) {
      out.add(Padding(
        padding: EdgeInsets.only(left: 4.0 + (line.length - line.trimLeft().length) * 6, bottom: 3),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Padding(
            padding: EdgeInsets.only(top: 7, right: 8),
            child: SizedBox(width: 5, height: 5, child: ColoredBox(color: Pal.goldDim)),
          ),
          Expanded(child: Text.rich(_bold(line.trimLeft().substring(2)), style: body)),
        ]),
      ));
    } else {
      out.add(Padding(padding: const EdgeInsets.only(bottom: 3), child: Text.rich(_bold(line), style: body)));
    }
  }
  return out;
}

/// «обычный **жирный** обычный» → куски с начертанием.
TextSpan _bold(String s) {
  final parts = s.split('**');
  return TextSpan(children: [
    for (final (i, p) in parts.indexed)
      if (p.isNotEmpty)
        TextSpan(text: p, style: i.isOdd ? const TextStyle(fontWeight: FontWeight.bold, color: Color(0xFFFFE2A0)) : null),
  ]);
}
