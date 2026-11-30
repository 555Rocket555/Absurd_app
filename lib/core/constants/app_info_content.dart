/// Textos de los modales informativos de `HomeScreen`.
///
/// EDITABLE A MANO: cambia libremente títulos y cuerpos. En los cuerpos, una
/// línea en blanco (`\n\n`) separa párrafos.
class AppInfoContent {
  AppInfoContent._();

  // ---------------------------------------------------------------------------
  // "Acerca de este juego"
  // ---------------------------------------------------------------------------
  static const String acercaTitulo = 'ACERCA DE ESTE JUEGO';

  static const String acercaCuerpo =
      'Absurd APP es un árbitro incómodo para reuniones en persona: te pide '
      'dejar el teléfono sobre la mesa, mirar a los demás a los ojos y '
      'defender en voz alta posturas moralmente indefendibles.\n\n'
      'Cada partida dura 5 rondas. En Debate Absurdo, dos jugadores sostienen '
      'posturas opuestas mientras el resto juzga. En Señalados, todos votan '
      'en secreto quién encaja mejor en un dilema incómodo.\n\n'
      'Al terminar, la app abandona toda cortesía y entrega a cada jugador una '
      'carta con el diagnóstico satírico de su verdadera arquitectura moral.';

  // ---------------------------------------------------------------------------
  // "Desarrolladores"
  // ---------------------------------------------------------------------------
  static const String desarrolladoresTitulo = 'DESARROLLADORES';

  static const String desarrolladoresCuerpo =
      '[Nombre del integrante] — Backend e IA (Firebase + Game Master LLM)\n\n'
      '[Nombre del integrante] — Lobby y Diagnóstico final\n\n'
      '[Nombre del integrante] — Modos de juego (Debate Absurdo y Señalados)\n\n'
      'Proyecto académico desarrollado en Flutter.';
}
