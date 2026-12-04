import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/carga_game_master.dart';
import '../../core/widgets/etiqueta_origen_ia.dart';
import '../../core/widgets/exit_confirm_dialog.dart';
import '../../core/widgets/player_avatar_icon.dart';
import '../../services/share_card_service.dart';
import 'data/mock_diagnosis_controller.dart';
import 'widgets/trading_card_widget.dart';

/// Fase `diagnostico`: la autopsia filosófica de la partida.
///
/// La monta `RoomStateRouter` cuando `fase_actual = diagnostico` (tras la
/// ronda 5 o al terminar la partida antes). Scroll vertical con:
/// 1. La **carta del protagonista** (el único jugador con personaje), dentro
///    de un `RepaintBoundary` para exportarla como PNG con *Compartir carta*.
/// 2. **EL RESTO DE LA MESA:** una tarjeta compacta por jugador con su
///    `PlayerAvatarIcon`, la píldora `SIN ARQUETIPO • PERFIL BAJO` y un
///    veredicto satírico breve.
class FinalDiagnosisScreen extends StatefulWidget {
  final MockDiagnosisController controller;

  /// Limpia la sala y vuelve a `HomeScreen` (vacía la pila de rutas).
  final VoidCallback onSalir;

  const FinalDiagnosisScreen({
    super.key,
    required this.controller,
    required this.onSalir,
  });

  @override
  State<FinalDiagnosisScreen> createState() => _FinalDiagnosisScreenState();
}

class _FinalDiagnosisScreenState extends State<FinalDiagnosisScreen> {
  final GlobalKey _claveCarta = GlobalKey(debugLabel: 'carta_protagonista');
  bool _exportando = false;

  @override
  void initState() {
    super.initState();
    widget.controller.generar();
  }

  Future<void> _confirmarSalida() async {
    final ok = await showBrutalistConfirmDialog(
      context: context,
      title: '¿Volver al inicio?',
      message: 'La sala se cerrará y la carta desaparecerá. Compártela antes si quieres conservarla.',
      cancelText: 'Quedarme',
      confirmText: 'Volver al inicio',
    );
    if (ok && mounted) widget.onSalir();
  }

  void _avisar(String texto) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.obsidian,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          content: Text(
            texto,
            style: const TextStyle(
              color: AppColors.cream,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
      );
  }

  Future<void> _compartirCarta() async {
    if (_exportando || !widget.controller.listo) return;
    final carta = widget.controller.protagonista;
    setState(() => _exportando = true);
    try {
      final bytes = await ShareCardService.capturarPng(_claveCarta);
      try {
        final compartida = await ShareCardService.compartirPng(
          bytes,
          nombreArchivo: 'absurd_${carta.personajeId}_${carta.numeroCarta}',
          texto:
              '${carta.alias} es ${carta.personaje.titulo} (${carta.personaje.filosofo}). Diagnóstico de Absurd APP.',
        );
        if (compartida) _avisar('Carta de ${carta.alias} compartida.');
      } catch (_) {
        // Sin plugin nativo (tests, escritorio): la captura sí funcionó.
        _avisar(
          'Carta lista (${(bytes.length / 1024).round()} KB), pero este dispositivo no permite compartirla.',
        );
      }
    } catch (_) {
      _avisar('No se pudo capturar la carta. Inténtalo de nuevo.');
    } finally {
      if (mounted) setState(() => _exportando = false);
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
      child: Scaffold(
        body: SafeArea(
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) =>
                widget.controller.listo ? _contenido() : const _Redactando(),
          ),
        ),
      ),
    );
  }

  Widget _contenido() {
    final c = widget.controller;
    final carta = c.protagonista;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'PARTIDA CONCLUIDA • ${c.rondasJugadas} '
                  '${c.rondasJugadas == 1 ? 'RONDA' : 'RONDAS'}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 2),
                const FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'AUTOPSIA FILOSÓFICA',
                    style: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                      height: 1.05,
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                _EncabezadoProtagonista(
                  alias: carta.esLocal ? '${carta.alias} (TÚ)' : carta.alias,
                ),
                const SizedBox(height: 10),
                Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: RepaintBoundary(
                      key: _claveCarta,
                      // Fondo Cream dentro del límite: el PNG sale limpio,
                      // con la sombra geométrica incluida y sin transparencias.
                      child: Container(
                        color: AppColors.cream,
                        padding: const EdgeInsets.all(10),
                        child: TradingCardWidget(diagnostico: carta),
                      ),
                    ),
                  ),
                ),
                // Fuera del RepaintBoundary: nunca sale en el PNG exportado.
                if (kDebugMode && c.metaLlm != null) ...[
                  const SizedBox(height: 6),
                  Center(child: EtiquetaOrigenIa(meta: c.metaLlm)),
                ],
                const SizedBox(height: 12),
                BrutalistButton(
                  label: _exportando
                      ? 'Preparando carta...'
                      : 'Compartir carta',
                  icon: Icons.ios_share_rounded,
                  onPressed: _exportando ? null : _compartirCarta,
                ),
                if (c.resto.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  const Text(
                    'EL RESTO DE LA MESA',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Sin carta esta vez. Hagan más ruido en la próxima partida.',
                    style: TextStyle(
                      color: AppColors.obsidian.withValues(alpha: 0.7),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final v in c.resto) ...[
                    _VeredictoSecundarioCard(veredicto: v),
                    const SizedBox(height: 14),
                  ],
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 6, 20, 16),
          child: BrutalistButton(
            label: 'Volver al inicio',
            isPrimary: false,
            onPressed: _confirmarSalida,
          ),
        ),
      ],
    );
  }
}

/// Píldora `PROTAGONISTA DE LA PARTIDA` + alias del dueño de la carta.
class _EncabezadoProtagonista extends StatelessWidget {
  final String alias;

  const _EncabezadoProtagonista({required this.alias});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.obsidian,
            borderRadius: BorderRadius.circular(50),
          ),
          child: const Text(
            'PROTAGONISTA DE LA PARTIDA',
            style: TextStyle(
              color: AppColors.cream,
              fontSize: 10.5,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
        ),
        Text(
          alias,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900),
        ),
      ],
    );
  }
}

/// Expediente menor: avatar, alias, píldora de perfil bajo y comentario.
class _VeredictoSecundarioCard extends StatelessWidget {
  final MockVeredictoSecundario veredicto;

  const _VeredictoSecundarioCard({required this.veredicto});

  @override
  Widget build(BuildContext context) {
    final v = veredicto;
    return BrutalistCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PlayerAvatarIcon(colorIndex: v.avatarColorIndex, size: 48),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  v.esLocal ? '${v.alias} (TÚ)' : v.alias,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lavender,
                    borderRadius: BorderRadius.circular(50),
                    border: Border.all(color: AppColors.obsidian, width: 2),
                  ),
                  child: Text(
                    v.etiqueta,
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  v.comentario,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    fontStyle: FontStyle.italic,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Carga mientras el Game Master "redacta" los expedientes (Prompt 3).
class _Redactando extends StatelessWidget {
  const _Redactando();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 200, child: BarraCargaBrutalista()),
            SizedBox(height: 18),
            Text(
              'EL GAME MASTER REDACTA LOS EXPEDIENTES...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.4,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'Cruzando victorias, señalamientos y votos de toda la partida.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
