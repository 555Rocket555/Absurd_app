import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/widgets/carga_game_master.dart';
import '../../core/widgets/exit_confirm_dialog.dart';
import '../debate/debate_decision_screen.dart';
import '../debate/debate_role_screen.dart';
import '../debate/debate_timer_screen.dart';
import '../diagnosis/data/mock_diagnosis_controller.dart';
import '../diagnosis/final_diagnosis_screen.dart';
import '../lobby/data/lobby_controller.dart';
import '../senalados/senalados_discussion_screen.dart';
import '../senalados/senalados_voting_screen.dart';
import '../shared_round/round_results_screen.dart';
import 'data/partida_controller.dart';

/// Raíz de la partida activa: elige la pantalla según el par
/// (`estado/modo_ronda_actual`, `estado/fase_actual`).
///
/// Un `StreamBuilder` escucha [PartidaController.cambios]. En Firebase, el
/// controlador emite tras aplicar cada instantánea de `/salas/{pin}`, así que
/// los 3 dispositivos cambian de pantalla a la vez; en el modo local emite en
/// cada transición de la FSM.
///
/// Muestra `CargaGameMasterScreen` mientras el anfitrión genera contenido
/// (`estado/cargando_ia`) o mientras un invitado aún no recibe la sala. Una
/// vez visible, la carga del Game Master se mantiene al menos
/// [duracionMinimaCarga] aunque la API responda antes, para que la animación
/// de pensadores se sienta intencional y no como un parpadeo. Si la sala
/// desaparece, avisa y vuelve a `HomeScreen`.
///
/// Aquí vive el `PopScope(canPop: false)` de las rondas: como todas las
/// pantallas de juego se montan dentro de esta misma ruta, intercepta el gesto
/// de retroceso de cualquiera de ellas. En `diagnostico` cede el control al
/// `PopScope` propio de `FinalDiagnosisScreen`.
class RoomStateRouter extends StatefulWidget {
  final LobbyController lobbyController;

  /// Tiempo mínimo que la pantalla de carga del Game Master queda visible:
  /// dos ciclos completos de `PensadorRotativo.intervaloCarga` (2 × 1.3 s).
  static const Duration duracionMinimaCarga = Duration(milliseconds: 2600);

  const RoomStateRouter({super.key, required this.lobbyController});

  @override
  State<RoomStateRouter> createState() => _RoomStateRouterState();
}

class _RoomStateRouterState extends State<RoomStateRouter> {
  late final PartidaController _partida = widget.lobbyController.crearPartida()
    ..iniciarPartida();

  /// Se crea una sola vez, al entrar en `diagnostico`.
  MockDiagnosisController? _diagnostico;
  bool _avisandoCierre = false;
  bool _saliendo = false;

  /// Retención local de la carga: solo afecta a lo que pinta este
  /// dispositivo, nunca a la FSM ni a Firebase.
  bool _cargaEnPantalla = false;
  String _mensajeRetenido = '';
  Timer? _minimoCarga;

  @override
  void initState() {
    super.initState();
    _partida.addListener(_vigilarCierre);
  }

  @override
  void dispose() {
    _partida.removeListener(_vigilarCierre);
    _minimoCarga?.cancel();
    _diagnostico?.dispose();
    _partida.dispose();
    super.dispose();
  }

  /// Sala eliminada por el anfitrión (o por su desconexión): aviso y salida.
  Future<void> _vigilarCierre() async {
    if (!_partida.salaCerrada || _avisandoCierre || _saliendo) return;
    _avisandoCierre = true;
    // Cierra cualquier diálogo abierto (p. ej. el de confirmar salida).
    Navigator.of(context).popUntil((route) => route is! PopupRoute);
    await showSalaCerradaDialog(context);
    if (mounted) _salirAlInicio();
  }

  Future<void> _salirAlInicio() async {
    if (_saliendo) return;
    _saliendo = true;
    final navigator = Navigator.of(context);
    await _partida.abandonar();
    await widget.lobbyController.salir();
    navigator.popUntil((route) => route.isFirst);
  }

  Future<void> _confirmarSalida() async {
    // En `diagnostico` el retroceso lo gestiona el `PopScope` propio de
    // FinalDiagnosisScreen (Flutter avisa a todos los PopScope de la ruta).
    if (_partida.faseActual == FaseJuego.diagnostico) return;
    if (_partida.salaCerrada) return;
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

  /// Mensaje de carga a pintar: el actual del controlador o, si ya terminó
  /// pero aún no se cumplió [RoomStateRouter.duracionMinimaCarga], el último
  /// que se mostró.
  String? _mensajeCargaVisible() {
    final mensaje = _partida.mensajeCarga;
    if (mensaje != null) {
      _mensajeRetenido = mensaje;
      if (!_cargaEnPantalla) {
        _cargaEnPantalla = true;
        _minimoCarga?.cancel();
        _minimoCarga = Timer(RoomStateRouter.duracionMinimaCarga, () {
          // Si la carga ya terminó, toca repintar para soltarla.
          if (mounted && _partida.mensajeCarga == null) setState(() {});
        });
      }
      return mensaje;
    }
    if (_cargaEnPantalla && (_minimoCarga?.isActive ?? false)) {
      return _mensajeRetenido;
    }
    _cargaEnPantalla = false;
    return null;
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
          controller: _diagnostico ??= _partida.crearDiagnostico(),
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
      child: StreamBuilder<void>(
        stream: _partida.cambios,
        builder: (context, _) {
          if (_partida.salaCerrada) {
            return const CargaGameMasterScreen(
              key: ValueKey('sala_cerrada'),
              titulo: 'LA SALA SE CERRÓ',
              subtitulo: 'Volviendo a la pantalla principal.',
              mostrarPensadores: false,
            );
          }
          // Esperando al Game Master (dilema, veredicto o diagnóstico).
          final mensaje = _mensajeCargaVisible();
          if (mensaje != null) {
            return CargaGameMasterScreen(
              key: const ValueKey('carga_game_master'),
              titulo: mensaje,
            );
          }
          if (!_partida.sincronizado ||
              _partida.faseActual == FaseJuego.lobby) {
            return const CargaGameMasterScreen(
              key: ValueKey('sincronizando'),
              titulo: 'SINCRONIZANDO CON LA SALA...',
              subtitulo: 'Esperando al anfitrión.',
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
