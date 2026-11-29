/// Ранги магии и меча — как в мире «Реинкарнации безработного»:
/// Начальный → Средний → Высший → Святой → Королевский → Императорский → Божественный.
library;

const List<String> rankNames = [
  'Начальный',
  'Средний',
  'Высший',
  'Святой',
  'Королевский',
  'Императорский',
  'Божественный',
];

/// Опыт, с которого начинается ранг (по индексу ранга).
const List<int> rankXp = [0, 100, 300, 800, 2000, 5000, 12000];

/// С этого ранга нужен экзамен (у мага — у наставника, у мечника — у мастера школы).
const int saintRank = 3;

/// Ранг по опыту без учёта экзаменов.
int rawRankForXp(int xp) {
  var r = 0;
  for (var i = 0; i < rankXp.length; i++) {
    if (xp >= rankXp[i]) r = i;
  }
  return r;
}

/// Ранг с учётом экзамена: выше Высшего — только если сдан экзамен на этот ранг.
int rankFor(int xp, int certified) {
  final raw = rawRankForXp(xp);
  if (raw < saintRank) return raw;
  final cap = certified < saintRank - 1 ? saintRank - 1 : certified;
  return raw < cap ? raw : cap;
}

/// Сколько опыта осталось до следующего ранга (0 — максимум).
int xpToNextRank(int xp) {
  final r = rawRankForXp(xp);
  if (r >= rankXp.length - 1) return 0;
  return rankXp[r + 1] - xp;
}

String rankName(int r) => rankNames[r.clamp(0, rankNames.length - 1)];
