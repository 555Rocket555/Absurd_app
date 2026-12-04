import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'brutalist_card.dart';
import 'pensador_rotativo.dart';

/// Barra de progreso indeterminada neobrutalista: carril `Cream` con contorno
/// grueso y un bloque `Obsidian` que lo recorre de lado a lado. Sin
/// degradados ni sombras difuminadas.
class BarraCargaBrutalista extends StatefulWidget {
  final double alto;

  const BarraCargaBrutalista({super.key, this.alto = 18});

  @override
  State<BarraCargaBrutalista> createState() => _BarraCargaBrutalistaState();
}

class _BarraCargaBrutalistaState extends State<BarraCargaBrutalista>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ciclo = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _ciclo.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: widget.alto,
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.obsidian, width: 2.5),
      ),
      padding: const EdgeInsets.all(2),
      child: LayoutBuilder(
        builder: (context, restricciones) {
          final ancho = restricciones.maxWidth;
          final bloque = ancho * 0.32;
          return AnimatedBuilder(
            animation: _ciclo,
            builder: (context, _) {
              final t = Curves.easeInOutCubic.transform(_ciclo.value);
              return Stack(
                children: [
                  Positioned(
                    left: (ancho - bloque) * t,
                    top: 0,
                    bottom: 0,
                    width: bloque,
                    child: Container(
                      decoration: BoxDecoration(
                        color: AppColors.obsidian,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Pantalla de espera mientras responde el Game Master (dilema de la ronda o
/// veredicto). Lienzo `Lavender`, tarjeta `Cream` con el medallón de
/// pensadores rotando cada 1.3 s ([PensadorRotativo]) y barra
/// [BarraCargaBrutalista].
///
/// La duración mínima visible (para que la carga se sienta intencional aunque
/// la API responda muy rápido) la garantiza `RoomStateRouter`.
class CargaGameMasterScreen extends StatelessWidget {
  final String titulo;
  final String subtitulo;

  /// `false` en avisos que no son una espera del Game Master (sala cerrada).
  final bool mostrarPensadores;

  const CargaGameMasterScreen({
    super.key,
    required this.titulo,
    this.subtitulo = 'El Game Master está pensando. Nadie toque nada.',
    this.mostrarPensadores = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.lavender,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: BrutalistCard(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (mostrarPensadores) ...[
                      const Center(
                        child: PensadorRotativo(
                          size: 110,
                          intervalo: PensadorRotativo.intervaloCarga,
                          borderColor: AppColors.obsidian,
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    Text(
                      titulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.obsidian,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                    const SizedBox(height: 16),
                    const BarraCargaBrutalista(),
                    const SizedBox(height: 12),
                    Text(
                      subtitulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: AppColors.obsidian,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
