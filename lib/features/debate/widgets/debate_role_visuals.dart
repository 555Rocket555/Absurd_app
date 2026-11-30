import '../../game_router/data/mock_partida_controller.dart';

/// Identidad visual de cada rol del modo Debate Absurdo.
class RolVisual {
  final String titulo;
  final String descripcion;
  final String assetPath;

  const RolVisual({
    required this.titulo,
    required this.descripcion,
    required this.assetPath,
  });

  static const defensor = RolVisual(
    titulo: 'DEFENSOR',
    descripcion:
        'Sostén tu postura a muerte. No importa lo que pienses de verdad.',
    assetPath: 'assets/images/pensadores/sartre.png',
  );

  static const detractor = RolVisual(
    titulo: 'DETRACTOR',
    descripcion:
        'Destruye la postura contraria. Sin piedad y sin cambiar de bando.',
    assetPath: 'assets/images/pensadores/nietzsche.png',
  );

  static const publico = RolVisual(
    titulo: 'PÚBLICO',
    descripcion: 'Escucha a ambos y decide quién defendió mejor su postura.',
    assetPath: 'assets/images/pensadores/foucault.png',
  );

  static RolVisual de(String rol) {
    switch (rol) {
      case RolJugador.defensor:
        return defensor;
      case RolJugador.detractor:
        return detractor;
      default:
        return publico;
    }
  }
}
