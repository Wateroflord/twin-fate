/// Готовка у печи: из простой еды — блюда, которые лечат сильнее.
library;

class Dish {
  const Dish(this.result, this.ingredients);
  final String result;
  final Map<String, int> ingredients;
}

const List<Dish> dishes = [
  Dish('fish_stew', {'fish': 1, 'herb': 1}),
  Dish('veggie_stew', {'carrot': 2, 'herb': 1}),
  Dish('pumpkin_pie', {'pumpkin': 1, 'bread': 1, 'honey': 1}),
  Dish('honey_bread', {'bread': 1, 'honey': 1}),
  Dish('mana_tea', {'herb': 2, 'nut': 1}),
  Dish('meat_skewer', {'demon_meat': 1, 'nut': 1}),
  Dish('meat_skewer', {'meat': 1, 'nut': 1}),
  Dish('hero_feast', {'fish_big': 1, 'meat': 1, 'honey': 1}),
  Dish('hero_feast', {'fish_big': 1, 'demon_meat': 1, 'honey': 1}),
];
