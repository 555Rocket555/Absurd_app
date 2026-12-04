import 'package:flutter/material.dart';

import '../../../core/widgets/exit_confirm_dialog.dart';
import '../../game_router/room_state_router.dart';
import '../data/lobby_controller.dart';

/// Envuelve una sala de espera y reacciona a la sala remota:
/// - **Sala cerrada** (el anfitrión salió o se desconectó): aviso brutalista
///   y regreso a `HomeScreen`.
/// - **Partida iniciada** (solo invitados, [alIniciar] activo): navega a
///   `RoomStateRouter`. Es la última navegación imperativa; desde ahí manda
///   `estado/fase_actual`.
///
/// Reconstruye [builder] en cada cambio del lobby (jugadores que entran o
/// salen).
class VigilanteSala extends StatefulWidget {
  final LobbyController controller;
  final bool navegarAlIniciar;
  final WidgetBuilder builder;

  const VigilanteSala({
    super.key,
    required this.controller,
    required this.builder,
    this.navegarAlIniciar = false,
  });

  @override
  State<VigilanteSala> createState() => _VigilanteSalaState();
}

class _VigilanteSalaState extends State<VigilanteSala> {
  bool _actuando = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_revisar);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revisar());
  }

  @override
  void dispose() {
    widget.controller.removeListener(_revisar);
    super.dispose();
  }

  Future<void> _revisar() async {
    if (!mounted || _actuando) return;
    final c = widget.controller;
    if (c.salaCerrada) {
      _actuando = true;
      final navigator = Navigator.of(context);
      navigator.popUntil((route) => route is! PopupRoute);
      await showSalaCerradaDialog(context);
      await c.salir();
      navigator.popUntil((route) => route.isFirst);
      return;
    }
    if (widget.navegarAlIniciar && c.partidaIniciada) {
      _actuando = true;
      Navigator.of(context).popUntil((route) => route is! PopupRoute);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => RoomStateRouter(lobbyController: c)),
      );
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) => widget.builder(context),
  );
}
