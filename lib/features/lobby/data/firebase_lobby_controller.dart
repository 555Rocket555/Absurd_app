import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../services/firebase_room_service.dart';
import '../../../services/llm_game_master_service.dart';
import '../../game_router/data/firebase_partida_controller.dart';
import '../../game_router/data/partida_controller.dart';
import 'lobby_controller.dart';

/// Lobby real sobre `/salas/{pin}`: crea o se une a la sala y refleja
/// `config`, `jugadores` y el inicio de la partida en cada instantánea.
class FirebaseLobbyController extends LobbyController {
  final FirebaseRoomService servicio;

  /// Game Master para la partida (solo lo usa el anfitrión). Inyectable en
  /// pruebas; por defecto, uno nuevo por partida.
  final LlmGameMasterService? gameMaster;

  StreamSubscription<Map<String, dynamic>?>? _sub;
  String _hostId = '';
  bool _enSala = false;
  bool _partidaIniciada = false;
  bool _salaCerrada = false;

  FirebaseLobbyController(this.servicio, {this.gameMaster});

  @override
  bool get esSimulacion => false;

  @override
  int get minJugadores => FirebaseRoomService.minJugadores;

  @override
  int get maxJugadores => FirebaseRoomService.maxJugadores;

  @override
  bool get partidaIniciada => _partidaIniciada;

  @override
  bool get salaCerrada => _salaCerrada;

  @override
  Future<String?> crearSala({
    required String sala,
    required String hostAlias,
    required List<String> categoriasSeleccionadas,
    required Set<String> modos,
    required int tiempoSeg,
  }) async {
    try {
      final nuevoPin = await servicio.crearSala(
        nombreSala: sala.trim(),
        alias: hostAlias.trim(),
        categorias: categoriasSeleccionadas,
        modos: modos,
        tiempoDebateSeg: tiempoSeg,
      );
      _reiniciarEstado();
      pin = nuevoPin;
      nombreSala = sala.trim();
      esHost = true;
      _hostId = servicio.playerId;
      categorias = List.of(categoriasSeleccionadas);
      modosActivos = Set.of(modos);
      tiempoDebateSeg = tiempoSeg;
      jugadores = [
        MockPlayer(
          uid: servicio.playerId,
          alias: hostAlias.trim(),
          esHost: true,
          avatarColorIndex: 0,
        ),
      ];
      _escuchar();
      notifyListeners();
      return null;
    } on SalaException catch (e) {
      return e.mensaje;
    }
  }

  @override
  Future<String?> unirseASala({
    required String pinIngresado,
    required String playerAlias,
  }) async {
    try {
      final sala = await servicio.unirseASala(
        pin: pinIngresado,
        alias: playerAlias,
      );
      _reiniciarEstado();
      pin = pinIngresado;
      esHost = false;
      _aplicar(sala);
      _escuchar();
      return null;
    } on SalaException catch (e) {
      return e.mensaje;
    }
  }

  void _escuchar() {
    _enSala = true;
    _sub?.cancel();
    _sub = servicio
        .observarSala(pin)
        .listen(
          _aplicar,
          onError: (Object e) => debugPrint('[FirebaseLobby] sala: $e'),
        );
  }

  void _aplicar(Map<String, dynamic>? sala) {
    if (sala == null) {
      if (_enSala) {
        _salaCerrada = true;
        notifyListeners();
      }
      return;
    }
    final config = FirebaseRoomService.comoMapa(sala['config']) ?? const {};
    nombreSala = (config['nombre_sala'] as String?) ?? nombreSala;
    _hostId = (config['host_id'] as String?) ?? _hostId;
    categorias = [
      for (final c in (config['categorias'] as List?) ?? const []) '$c',
    ];
    modosActivos = {
      for (final m in (config['modos_activos'] as List?) ?? const []) '$m',
    };
    tiempoDebateSeg =
        (config['tiempo_debate_seg'] as num?)?.toInt() ?? tiempoDebateSeg;

    final remotos = FirebaseRoomService.hijos(sala['jugadores']).entries
        .map((e) => (e.key, FirebaseRoomService.comoMapa(e.value) ?? const {}))
        .toList();
    remotos.sort(
      (a, b) => ((a.$2['unido_en'] as num?) ?? 0).compareTo(
        (b.$2['unido_en'] as num?) ?? 0,
      ),
    );
    jugadores = [
      for (final (uid, j) in remotos)
        MockPlayer(
          uid: uid,
          alias: (j['alias'] as String?) ?? 'Jugador',
          esHost: uid == _hostId,
          avatarColorIndex: (j['avatar_color_index'] as num?)?.toInt() ?? 0,
        ),
    ];

    final estado = FirebaseRoomService.comoMapa(sala['estado']) ?? const {};
    _partidaIniciada =
        estado['fase_actual'] != 'lobby' || estado['cargando_ia'] != null;
    notifyListeners();
  }

  /// Entrega la sala a la partida: desde aquí la escucha
  /// [FirebasePartidaController].
  @override
  PartidaController crearPartida() {
    _sub?.cancel();
    _sub = null;
    return FirebasePartidaController(
      servicio: servicio,
      pin: pin,
      nombreSala: nombreSala,
      jugadores: List.of(jugadores),
      categorias: List.of(categorias),
      modosActivos: Set.of(modosActivos),
      tiempoDebateSeg: tiempoDebateSeg,
      hostId: _hostId,
      gameMaster: gameMaster,
    );
  }

  @override
  Future<void> salir() async {
    final estaba = _enSala;
    final eraHost = esHost;
    final pinSala = pin;
    _enSala = false;
    await _sub?.cancel();
    _sub = null;
    if (estaba && pinSala.isNotEmpty) {
      if (eraHost) {
        await servicio.cerrarSala(pinSala);
      } else {
        await servicio.abandonarSala(pinSala);
      }
    }
    _reiniciarEstado();
    notifyListeners();
  }

  void _reiniciarEstado() {
    _partidaIniciada = false;
    _salaCerrada = false;
    jugadores = const [];
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}
