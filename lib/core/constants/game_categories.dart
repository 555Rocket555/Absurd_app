class GameCategoryItem {
  final String name;

  /// Pensador vinculado (no se muestra en la UI; referencia de diseño/docs).
  final String thinkerTag;
  final String assetPath;

  const GameCategoryItem({
    required this.name,
    required this.thinkerTag,
    required this.assetPath,
  });
}

class GameCategories {
  GameCategories._();

  static const List<GameCategoryItem> all = [
    GameCategoryItem(
      name: 'Mal Menor',
      thinkerTag: 'GREENE',
      assetPath: 'assets/images/pensadores/greene.png',
    ),
    GameCategoryItem(
      name: 'Doble Moral',
      thinkerTag: 'KANT',
      assetPath: 'assets/images/pensadores/kant.png',
    ),
    GameCategoryItem(
      name: 'Vínculos Líquidos',
      thinkerTag: 'BAUMAN',
      assetPath: 'assets/images/pensadores/bauman.png',
    ),
    GameCategoryItem(
      name: 'Tribunal Digital',
      thinkerTag: 'FOUCAULT',
      assetPath: 'assets/images/pensadores/foucault.png',
    ),
    GameCategoryItem(
      name: 'Coartadas Perfectas',
      thinkerTag: 'SARTRE',
      assetPath: 'assets/images/pensadores/sartre.png',
    ),
    GameCategoryItem(
      name: 'Caos Cotidiano',
      thinkerTag: 'CAMUS',
      assetPath: 'assets/images/pensadores/camus.png',
    ),
  ];

  /// Categoría seleccionada por defecto en `HostSetupScreen`.
  static String get porDefecto => all.first.name;

  static List<String> get nombres => all.map((c) => c.name).toList();
}
