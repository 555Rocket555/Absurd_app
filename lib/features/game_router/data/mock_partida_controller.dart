import '../../lobby/data/lobby_controller.dart';
import 'partida_controller.dart';

export 'partida_controller.dart';

/// Partida de un solo dispositivo: el local es el anfitrión y el resto de la
/// mesa son bots que votan con un retardo aleatorio. Se usa en las pruebas y
/// cuando Firebase no está disponible (p. ej. `flutter run -d linux`).
class MockPartidaController extends PartidaController {
  static const int totalRondas = PartidaController.totalRondas;
  static const int segundosCareo = PartidaController.segundosCareo;

  MockPartidaController({
    required super.pin,
    required super.nombreSala,
    required super.jugadores,
    required super.categorias,
    required super.modosActivos,
    required super.tiempoDebateSeg,
    required super.uidLocal,
    required super.hostId,
    super.random,
    super.gameMaster,
  }) : super(simularBots: true);

  factory MockPartidaController.desdeLobby(LobbyController lobby) {
    final host = lobby.jugadores.firstWhere(
      (j) => j.esHost,
      orElse: () => lobby.jugadores.first,
    );
    return MockPartidaController(
      pin: lobby.pin,
      nombreSala: lobby.nombreSala,
      jugadores: List.unmodifiable(lobby.jugadores),
      categorias: List.unmodifiable(lobby.categorias),
      modosActivos: Set.unmodifiable(lobby.modosActivos),
      tiempoDebateSeg: lobby.tiempoDebateSeg,
      uidLocal: host.uid,
      hostId: host.uid,
    );
  }
}
