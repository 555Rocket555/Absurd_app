import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/hold_to_reveal_card.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../../core/widgets/waiting_host_banner.dart';
import '../game_router/data/mock_partida_controller.dart';
import 'widgets/debate_role_visuals.dart';

/// Fase `debate`: lienzo `Obsidian` ("Teléfonos abajo") con cuenta regresiva.
///
/// El tiempo restante se calcula localmente a partir de `tiempo_inicio_fase`;
/// nada se escribe cada segundo. Al llegar a 00:00 vibra con
/// `HapticFeedback.heavyImpact()`. Todo el espacio entre
/// el reloj y el botón inferior es superficie Hold-to-Reveal para todos: los
/// debatientes revelan su postura secreta; el público, el dilema y consejos
/// de jurado.
class DebateTimerScreen extends StatefulWidget {
  final MockPartidaController controller;

  const DebateTimerScreen({super.key, required this.controller});

  @override
  State<DebateTimerScreen> createState() => _DebateTimerScreenState();
}

class _DebateTimerScreenState extends State<DebateTimerScreen> {
  Timer? _ticker;
  bool _vibrado = false;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (widget.controller.segundosRestantes() == 0 && !_vibrado) {
        _vibrado = true;
        HapticFeedback.heavyImpact();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formato(int seg) {
    final m = (seg ~/ 60).toString().padLeft(2, '0');
    final s = (seg % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final ronda = c.rondaEnCurso;
    final rol = c.rolLocal;
    final visual = RolVisual.de(rol);
    final bool esDebatiente = rol != RolJugador.publico;
    final int restantes = c.segundosRestantes();
    final bool agotado = restantes == 0;
    final String primerOrador = ronda.primerOradorId == null
        ? ''
        : c.aliasDe(ronda.primerOradorId!);
    final String? postura = rol == RolJugador.defensor
        ? ronda.posturaA
        : ronda.posturaB;

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: SegmentedRoundBar(
                rondaActual: c.rondaActual,
                totalRondas: MockPartidaController.totalRondas,
                modo: c.modoRondaActual,
                sobreFondoOscuro: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'TELÉFONOS ABAJO.',
                    style: TextStyle(
                      color: AppColors.cream,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -1.0,
                      height: 1.0,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Debate en curso. Mírense a los ojos.',
                    style: TextStyle(
                      color: AppColors.cream.withValues(alpha: 0.75),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Reloj a todo el ancho; FittedBox lo escala al máximo que
                  // permita la pantalla sin desbordar.
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: agotado ? AppColors.lavender : Colors.transparent,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: AppColors.cream, width: 3.5),
                    ),
                    child: SizedBox(
                      height: 132,
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: Text(
                          agotado ? '¡TIEMPO!' : _formato(restantes),
                          style: TextStyle(
                            color: agotado
                                ? AppColors.obsidian
                                : AppColors.cream,
                            fontSize: 140,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 2,
                            height: 1.0,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (primerOrador.isNotEmpty)
                    Text(
                      'Abre: $primerOrador',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.cream,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                // Toda la mesa tiene la misma superficie Hold-to-Reveal
                // (expandida, sin borde): desde fuera no se distingue quién
                // es debatiente y quién público. Solo cambia lo que revela.
                child: HoldToRevealCard(
                  key: ValueKey('reveal_$rol'),
                  sobreFondoOscuro: true,
                  expandir: true,
                  alturaMinima: 0,
                  etiqueta: esDebatiente
                      ? 'MANTÉN PRESIONADO PARA RECORDAR TU POSTURA'
                      : 'MANTÉN PRESIONADO PARA VER EL DILEMA',
                  child: esDebatiente
                      ? _RevelarPostura(
                          titulo: visual.titulo,
                          postura: postura ?? '',
                        )
                      : _RevelarPublico(dilema: ronda.dilema),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: c.esHostLocal
                  ? BrutalistButton(
                      label: 'Cerrar debate y votar',
                      icon: Icons.how_to_vote_outlined,
                      isPrimary: false,
                      onPressed: c.cerrarDebate,
                    )
                  : const EsperandoAnfitrionBanner(
                      texto: 'La votación empieza al terminar el tiempo.',
                      sobreFondoOscuro: true,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Revelado de Defensor/Detractor: la postura secreta que debe sostener.
/// (Se mostraba en `DebateRoleScreen`; ahora vive solo aquí.)
class _RevelarPostura extends StatelessWidget {
  final String titulo;
  final String postura;

  const _RevelarPostura({required this.titulo, required this.postura});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'ERES $titulo • TU POSTURA',
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          postura,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          'Defiéndela a muerte. No importa lo que pienses de verdad.',
          style: TextStyle(
            color: AppColors.obsidian.withValues(alpha: 0.7),
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

/// Revelado del Público: el dilema de la ronda y consejos fijos de jurado.
class _RevelarPublico extends StatelessWidget {
  final String dilema;

  const _RevelarPublico({required this.dilema});

  static const List<String> consejosJurado = [
    'Elige a quien argumenta mejor, no a quien tiene razón.',
    'Si alguien acapara más tiempo del debido, párenlo.',
    'Premia la creatividad para sostener lo indefendible.',
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Text(
          'ERES EL PÚBLICO • EL DILEMA',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          dilema,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'CONSEJOS DE JURADO',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 6),
        for (final consejo in consejosJurado)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(top: 5, right: 8),
                  decoration: const BoxDecoration(
                    color: AppColors.obsidian,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  child: Text(
                    consejo,
                    style: const TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
