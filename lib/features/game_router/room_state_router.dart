import 'package:flutter/material.dart';

import '../../core/widgets/carga_game_master.dart';
import '../../core/widgets/exit_confirm_dialog.dart';
import 'data/mock_partida_controller.dart';
import '../debate/debate_decision_screen.dart';
import '../debate/debate_role_screen.dart';
import '../debate/debate_timer_screen.dart';
import '../diagnosis/data/mock_diagnosis_controller.dart';
import '../diagnosis/final_diagnosis_screen.dart';
import '../lobby/data/mock_lobby_controller.dart';
import '../senalados/senalados_discussion_screen.dart';
import '../senalados/senalados_voting_screen.dart';
import '../shared_round/round_results_screen.dart';

/// Raíz de la partida activa: elige la pantalla según el par
/// (`estado/modo_ronda_actual`, `estado/fase_actual`).
///
/// Versión mock-first: escucha a [MockPartidaController] con un
/// [ListenableBuilder]. Al conectar Firebase se sustituye por un
/// `StreamBuilder` sobre `/salas/{pin}/estado` sin tocar las pantallas.
///
/// Aquí vive el `PopScope(canPop: false)` de las rondas: como todas las
/// pantallas de juego se montan dentro de esta misma ruta, intercepta el gesto
/// de retroceso de cualquiera de ellas. En `diagnostico` cede el control al
/// `PopScope` propio de `FinalDiagnosisScreen`.
///
/// Mientras `MockPartidaController.cargandoIa` es `true` (esperando al
/// Game Master) muestra `CargaGameMasterScreen` en lugar de la fase.
class RoomStateRouter extends StatefulWidget {
  final MockLobbyController lobbyController;

  const RoomStateRouter({super.key, required this.lobbyController});

  @override
  State<RoomStateRouter> createState() => _RoomStateRouterState();
}

class _RoomStateRouterState extends State<RoomStateRouter> {
  late final MockPartidaController _partida = MockPartidaController.desdeLobby(
    widget.lobbyController,
  )..iniciarPartida();

  /// Se crea una sola vez, al entrar en `diagnostico`, con lo jugado hasta
  /// ese momento (equivale a lanzar el Prompt 3 y escuchar `/diagnosticos`).
  MockDiagnosisController? _diagnostico;

  @override
  void dispose() {
    _diagnostico?.dispose();
    _partida.dispose();
    super.dispose();
  }

  void _salirAlInicio() {
    widget.lobbyController.reiniciar();
    Navigator.of(context).popUntil((route) => route.isFirst);
  }

  Future<void> _confirmarSalida() async {
    // En `diagnostico` el retroceso lo gestiona el `PopScope` propio de
    // FinalDiagnosisScreen (Flutter avisa a todos los PopScope de la ruta).
    if (_partida.faseActual == FaseJuego.diagnostico) return;
    final bool host = _partida.esHostLocal;
    final ok = await showBrutalistConfirmDialog(
      context: context,
      title: host ? '¿Terminar y cerrar la sala?' : '¿Abandonar la partida?',
      message: host
          ? 'Eres el anfitrión. Si sales, la partida termina y la sala se elimina para todos los jugadores.'
          : 'Si sales, perderás tu lugar en esta partida y no podrás volver a entrar.',
      cancelText: 'Seguir jugando',
      confirmText: host ? 'Cerrar sala' : 'Abandonar',
    );
    if (ok && mounted) _salirAlInicio();
  }

  Widget _pantallaParaFase() {
    final bool senalados = _partida.modoRondaActual == ModoJuego.senalados;
    switch (_partida.faseActual) {
      case FaseJuego.debate:
        return DebateTimerScreen(controller: _partida);
      case FaseJuego.votacion:
        return senalados
            ? SenaladosVotingScreen(controller: _partida)
            : DebateDecisionScreen(controller: _partida);
      case FaseJuego.discusion:
        return SenaladosDiscussionScreen(controller: _partida);
      case FaseJuego.resultados:
        return RoundResultsScreen(controller: _partida);
      case FaseJuego.diagnostico:
        return FinalDiagnosisScreen(
          controller: _diagnostico ??= MockDiagnosisController.desdePartida(
            _partida,
          ),
          onSalir: _salirAlInicio,
        );
      case FaseJuego.roles:
      default:
        return DebateRoleScreen(controller: _partida);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _confirmarSalida();
      },
      child: ListenableBuilder(
        listenable: _partida,
        builder: (context, _) {
          // Esperando al Game Master (dilema de la ronda o veredicto).
          final mensaje = _partida.mensajeCarga;
          if (mensaje != null) {
            return CargaGameMasterScreen(
              key: const ValueKey('carga_game_master'),
              titulo: mensaje,
            );
          }
          return KeyedSubtree(
            // Cada (ronda, fase) monta un árbol nuevo: se reinician relojes,
            // selecciones de voto y animaciones del duelo.
            key: ValueKey('${_partida.rondaActual}_${_partida.faseActual}'),
            child: _pantallaParaFase(),
          );
        },
      ),
    );
  }
}
