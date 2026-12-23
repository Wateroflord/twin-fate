/// Звук: интерфейс без зависимостей (в тестах — тишина) и настоящий проигрыватель для телефона.
library;

/// Музыка и звуки. Базовый класс молчит — так GameController работает в тестах без плагинов.
class Sound {
  /// Лёгкая вибрация телефона вместе с ударами, находками и новыми уровнями.
  bool haptics = true;

  /// Включить фоновую трек (assets/audio/music/<name>.ogg). Тот же трек не перезапускается.
  void music(String? track) {}

  /// Короткий звук (assets/audio/sfx/<name>.ogg). [rate] — высота/скорость (голоса персонажей).
  void sfx(String name, {double volume = 1, double rate = 1}) {}

  /// Фоновый звук окружения по кругу (дождь, река, волны, ветер). null — тишина.
  void ambient(String? loop, {double volume = 0.5}) {}

  void setVolumes(double music, double sfx) {}

  /// Приложение свернули/развернули.
  void pause() {}
  void resume() {}
}
