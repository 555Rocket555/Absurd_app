import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/dilema_card.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../game_router/data/partida_controller.dart';

/// Señalados · fase `discusion`: **careo sin spoiler**.
///
/// Los votos ya están emitidos (y el resultado calculado), pero nadie sabe
/// todavía quién fue el más señalado. La mesa tiene
/// [PartidaController.segundosCareo] segundos para justificar votos o
/// defender su inocencia. Se revela en `RoundResultsScreen` cuando:
/// - toda la mesa pulsa *Listo para revelar* (`/rondas/{n}/listos/{uid}`), o
/// - el reloj (derivado de `tiempo_inicio_fase`) llega a 0 s.
///
/// No navega: el cambio lo provoca `fase_actual = resultados`.
class SenaladosDiscussionScreen extends StatefulWidget {
  final PartidaController controller;

  const SenaladosDiscussionScreen({super.key, required this.controller});

  @override
  State<SenaladosDiscussionScreen> createState() =>
      _SenaladosDiscussionScreenState();
}

class _SenaladosDiscussionScreenState extends State<SenaladosDiscussionScreen> {
  Timer? _ticker;
  bool _vibrado = false;

  @override
  void initState() {
    super.initState();
    // Refresco local del contador 13s → 0s; nada se escribe cada segundo.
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

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final ronda = c.rondaEnCurso;
    final int restantes = c.segundosRestantes();
    final int listos = ronda.listos.length;
    final int total = c.jugadores.length;
    final bool yoListo = c.localListo;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: SegmentedRoundBar(
                rondaActual: c.rondaActual,
                totalRondas: PartidaController.totalRondas,
                modo: c.modoRondaActual,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Protagonista: cualquiera puede leerlo en voz alta.
                    DilemaCard(dilema: ronda.dilema, origen: ronda.metaLlm),
                    const SizedBox(height: 18),
                    _BloqueCareo(
                      restantes: restantes,
                      votosEmitidos: ronda.votos.length,
                      totalVotantes: ronda.votantesIds.length,
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Si era obvio y no hay nada más que decir...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.obsidian.withValues(alpha: 0.7),
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 8),
                  BrutalistButton(
                    label: yoListo
                        ? 'Esperando al resto ($listos de $total listos)'
                        : 'Listo para revelar ($listos de $total listos)',
                    icon: yoListo
                        ? Icons.hourglass_top_rounded
                        : Icons.visibility_outlined,
                    onPressed: yoListo ? null : c.marcarListo,
                  ),
                  // Solo en simulación: en producción cada teléfono escribe
                  // su propio `/listos/{uid}`.
                  if (c.esSimulacion) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: c.simularListosRestantes,
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.obsidian,
                        minimumSize: const Size(0, 36),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.smart_toy_outlined, size: 16),
                      label: const Text(
                        'Simular listos restantes (mock)',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tarjeta `Obsidian` del careo: insignia `VOTOS EMITIDOS`, provocación y
/// reloj de urgencia "Tienen Ns".
class _BloqueCareo extends StatelessWidget {
  final int restantes;
  final int votosEmitidos;
  final int totalVotantes;

  const _BloqueCareo({
    required this.restantes,
    required this.votosEmitidos,
    required this.totalVotantes,
  });

  @override
  Widget build(BuildContext context) {
    final bool agotado = restantes == 0;

    return BrutalistCard(
      backgroundColor: AppColors.obsidian,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: AppColors.lavender,
              borderRadius: BorderRadius.circular(50),
            ),
            child: Text(
              'VOTOS EMITIDOS • $votosEmitidos DE $totalVotantes',
              style: const TextStyle(
                color: AppColors.obsidian,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '¿Quieren justificar su voto? ¿Alguien quiere justificar su inocencia?',
            style: TextStyle(
              color: AppColors.cream,
              fontSize: 20,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.3,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            'Este es el momento',
            style: TextStyle(
              color: AppColors.cream.withValues(alpha: 0.8),
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            decoration: BoxDecoration(
              color: agotado ? AppColors.lavender : Colors.transparent,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.cream, width: 3),
            ),
            child: SizedBox(
              height: 64,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'Tienen ${restantes}s',
                  style: TextStyle(
                    color: agotado ? AppColors.obsidian : AppColors.cream,
                    fontSize: 56,
                    fontWeight: FontWeight.w900,
                    height: 1.0,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
