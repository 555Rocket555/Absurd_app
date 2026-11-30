import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/constants/game_categories.dart';
import '../../../core/constants/player_avatar_colors.dart';

class MockPlayer {
  final String uid;
  final String alias;
  final bool esHost;

  /// Índice en `PlayerAvatarColors.paleta` (`/jugadores/{uid}/avatar_color_index`).
  /// Único por sala: lo dibuja `PlayerAvatarIcon`.
  final int avatarColorIndex;

  const MockPlayer({
    required this.uid,
    required this.alias,
    required this.esHost,
    required this.avatarColorIndex,
  });
}

class MockLobbyController extends ChangeNotifier {
  String pin = '4827';
  String nombreSala = '';
  bool esHost = true;
  List<String> categorias = [GameCategories.porDefecto];
  Set<String> modosActivos = {'debate_absurdo', 'senalados'};
  int tiempoDebateSeg = 120;
  List<MockPlayer> jugadores = [];

  static const List<MockPlayer> _botPool = [
    MockPlayer(
      uid: 'uid_mateo_02',
      alias: 'Mateo',
      esHost: false,
      avatarColorIndex: 1,
    ),
    MockPlayer(
      uid: 'uid_sofi_03',
      alias: 'Sofi',
      esHost: false,
      avatarColorIndex: 2,
    ),
    MockPlayer(
      uid: 'uid_diego_04',
      alias: 'Diego',
      esHost: false,
      avatarColorIndex: 3,
    ),
    MockPlayer(
      uid: 'uid_valeria_05',
      alias: 'Valeria',
      esHost: false,
      avatarColorIndex: 4,
    ),
  ];

  void crearSala({
    required String sala,
    required String hostAlias,
    required List<String> categoriasSeleccionadas,
    required Set<String> modos,
    required int tiempoSeg,
  }) {
    pin = (1000 + Random().nextInt(9000)).toString();
    nombreSala = sala.trim();
    esHost = true;
    categorias = List.from(categoriasSeleccionadas);
    modosActivos = Set.from(modos);
    tiempoDebateSeg = tiempoSeg;
    jugadores = [
      MockPlayer(
        uid: 'uid_host_01',
        alias: hostAlias.trim(),
        esHost: true,
        avatarColorIndex: 0,
      ),
    ];
    notifyListeners();
  }

  void unirseASala({
    required String pinIngresado,
    required String playerAlias,
  }) {
    pin = pinIngresado;
    nombreSala = 'Noche de Viernes';
    esHost = false;
    categorias = ['Mal Menor', 'Tribunal Digital'];
    modosActivos = {'debate_absurdo', 'senalados'};
    tiempoDebateSeg = 120;
    jugadores = [
      const MockPlayer(
        uid: 'uid_lucia_01',
        alias: 'Lucía',
        esHost: true,
        avatarColorIndex: 0,
      ),
      const MockPlayer(
        uid: 'uid_mateo_02',
        alias: 'Mateo',
        esHost: false,
        avatarColorIndex: 1,
      ),
      MockPlayer(
        uid: 'uid_local_player',
        alias: playerAlias.trim(),
        esHost: false,
        avatarColorIndex: 2,
      ),
    ];
    notifyListeners();
  }

  void simularJugadorEntrando() {
    if (jugadores.length >= 6) return;
    final nextIndex = (jugadores.length - 1) % _botPool.length;
    final candidate = _botPool[nextIndex];
    final aliasFinal = jugadores.any((j) => j.alias == candidate.alias)
        ? '${candidate.alias} ${jugadores.length}'
        : candidate.alias;

    jugadores = [
      ...jugadores,
      MockPlayer(
        uid: 'uid_sim_${jugadores.length + 1}',
        alias: aliasFinal,
        esHost: false,
        // Color automático: el primero de la paleta que nadie use todavía.
        avatarColorIndex: PlayerAvatarColors.siguienteLibre(
          jugadores.map((j) => j.avatarColorIndex),
        ),
      ),
    ];
    notifyListeners();
  }

  void reiniciar() {
    jugadores = [];
    notifyListeners();
  }
}
