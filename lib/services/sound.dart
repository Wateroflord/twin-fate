/// Звук: интерфейс без зависимостей (в тестах — тишина) и настоящий проигрыватель для телефона.
library;

/// Музыка и звуки. Базовый класс молчит — так GameController работает в тестах без плагинов.
class Sound {
  /// Включить фоновую трек (assets/audio/music/<name>.ogg). Тот же трек не перезапускается.
  void music(String? track) {}

  /// Короткий звук (assets/audio/sfx/<name>.ogg).
  void sfx(String name, {double volume = 1}) {}

  void setVolumes(double music, double sfx) {}

  /// Приложение свернули/развернули.
  void pause() {}
  void resume() {}
}
