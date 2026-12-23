/// Внешность героя: цвет волос. Картинки делает tools/build_looks.py (hero, hero_1 … hero_5).
library;

const heroLooks = ['Рыжий', 'Чёрный', 'Золотой', 'Серебряный', 'Синий', 'Зелёный'];

/// Выбранная внешность (номер в [heroLooks]); хранится в сейве флагом hero_look.
int heroLook = 0;

/// Имя картинки героя с учётом внешности.
String lookOf(String sprite) => sprite == 'hero' && heroLook > 0 ? 'hero_$heroLook' : sprite;
