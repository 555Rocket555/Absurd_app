import 'package:flutter/foundation.dart';

import '../../game_router/data/partida_controller.dart';
import 'mock_lobby_controller.dart' show MockPlayer;

export 'mock_lobby_controller.dart' show MockPlayer;

/// Contrato común del lobby (Grupo 1). Lo implementan:
/// - `MockLobbyController`: un solo dispositivo con jugadores simulados.
/// - `FirebaseLobbyController`: sala real en `/salas/{pin}`.
///
/// Los campos reflejan `/salas/{pin}/config` y `/salas/{pin}/jugadores`.
abstract class LobbyController extends ChangeNotifier {
  String pin = '';
  String nombreSala = '';
  bool esHost = true;
  List<String> categorias = const [];
  Set<String> modosActivos = const {};
  int tiempoDebateSeg = 120;

  /// Jugadores en orden de entrada (el anfitrión primero).
  List<MockPlayer> jugadores = const [];

  /// Mínimo de jugadores para que el anfitrión pueda comenzar.
  int get minJugadores => PartidaController.minJugadores;

  /// Cupo máximo de la sala.
  int get maxJugadores => PartidaController.maxJugadores;

  /// `true` en el modo de un solo dispositivo: muestra *Simular entrada de
  /// jugador* en la sala de espera.
  bool get esSimulacion;

  /// Invitado: `true` cuando el anfitrión ya comenzó la partida (la sala de
  /// espera navega entonces a `RoomStateRouter`).
  bool get partidaIniciada => false;

  /// `true` si la sala desapareció mientras el jugador estaba dentro.
  bool get salaCerrada => false;

  /// Crea la sala como anfitrión. Devuelve `null` si todo fue bien o un
  /// mensaje de error en español.
  Future<String?> crearSala({
    required String sala,
    required String hostAlias,
    required List<String> categoriasSeleccionadas,
    required Set<String> modos,
    required int tiempoSeg,
  });

  /// Se une a una sala existente como invitado. Devuelve `null` si todo fue
  /// bien o un mensaje de error en español.
  Future<String?> unirseASala({
    required String pinIngresado,
    required String playerAlias,
  });

  /// Solo en simulación: añade un jugador ficticio.
  void simularJugadorEntrando() {}

  /// Controlador de la partida para `RoomStateRouter`.
  PartidaController crearPartida();

  /// Sale de la sala (el anfitrión la elimina para todos) y deja el
  /// controlador listo para crear o unirse a otra.
  Future<void> salir();
}
