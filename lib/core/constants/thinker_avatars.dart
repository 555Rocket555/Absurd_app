/// Retrato en tinta negra (fondo transparente) de `assets/images/pensadores/`.
///
/// REGLA DE ASSETS: cualquier ilustración de lobby/partida sale de
/// `pensadores/`. Los avatares de jugador ya NO usan estos retratos: son
/// vectoriales (`PlayerAvatarIcon` + `PlayerAvatarColors`). La carpeta `personajes/` queda
/// reservada para las 16 cartas del diagnóstico final (`DiagnosisCatalog`).
class ThinkerAvatar {
  /// Identificador estable del pensador (nombre del PNG).
  final String id;
  final String nombre;
  final String assetPath;

  const ThinkerAvatar({
    required this.id,
    required this.nombre,
    required this.assetPath,
  });
}

class ThinkerAvatars {
  ThinkerAvatars._();

  static const String _base = 'assets/images/pensadores';

  static const List<ThinkerAvatar> all = [
    ThinkerAvatar(id: 'kant', nombre: 'Kant', assetPath: '$_base/kant.png'),
    ThinkerAvatar(
      id: 'nietzsche',
      nombre: 'Nietzsche',
      assetPath: '$_base/nietzsche.png',
    ),
    ThinkerAvatar(
      id: 'beauvoir',
      nombre: 'Beauvoir',
      assetPath: '$_base/beauvoir.png',
    ),
    ThinkerAvatar(id: 'camus', nombre: 'Camus', assetPath: '$_base/camus.png'),
    ThinkerAvatar(
      id: 'foucault',
      nombre: 'Foucault',
      assetPath: '$_base/foucault.png',
    ),
    ThinkerAvatar(
      id: 'sartre',
      nombre: 'Sartre',
      assetPath: '$_base/sartre.png',
    ),
    ThinkerAvatar(id: 'marx', nombre: 'Marx', assetPath: '$_base/marx.png'),
    ThinkerAvatar(
      id: 'bauman',
      nombre: 'Bauman',
      assetPath: '$_base/bauman.png',
    ),
    ThinkerAvatar(id: 'mill', nombre: 'Mill', assetPath: '$_base/mill.png'),
    ThinkerAvatar(
      id: 'schopenhauer',
      nombre: 'Schopenhauer',
      assetPath: '$_base/schopenhauer.png',
    ),
    ThinkerAvatar(
      id: 'greene',
      nombre: 'Greene',
      assetPath: '$_base/greene.png',
    ),
    ThinkerAvatar(id: 'haidt', nombre: 'Haidt', assetPath: '$_base/haidt.png'),
    ThinkerAvatar(
      id: 'kohlberg',
      nombre: 'Kohlberg',
      assetPath: '$_base/kohlberg.png',
    ),
    ThinkerAvatar(
      id: 'bandura',
      nombre: 'Bandura',
      assetPath: '$_base/bandura.png',
    ),
  ];

  /// Pensador por `id`; si no existe, Camus como respaldo seguro.
  static ThinkerAvatar getById(String id) =>
      all.firstWhere((t) => t.id == id, orElse: () => byId('camus'));

  static ThinkerAvatar byId(String id) => all.firstWhere((t) => t.id == id);

  static String assetDe(String id) => getById(id).assetPath;

  /// Primer avatar no usado por la sala (cíclico si se agotan los 14).
  static ThinkerAvatar siguienteLibre(Iterable<String> usados) {
    final ocupados = usados.toSet();
    return all.firstWhere(
      (t) => !ocupados.contains(t.id),
      orElse: () => all[ocupados.length % all.length],
    );
  }
}
