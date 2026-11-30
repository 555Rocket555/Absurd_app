import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'brutalist_card.dart';

/// Espera tras votar (o mientras votan otros): avatar o ilustración, mensaje y
/// avance `x de y` sin revelar el sentido de ningún voto.
///
/// [visual] se monta sobre `Obsidian`: usar `PlayerAvatarIcon` con borde
/// `Cream` o un `IllustrationMedallion` (nunca una ilustración suelta).
class EsperandoVotosCard extends StatelessWidget {
  final String titulo;
  final String mensaje;
  final Widget visual;
  final int votosEmitidos;
  final int totalVotantes;

  const EsperandoVotosCard({
    super.key,
    required this.titulo,
    required this.mensaje,
    required this.visual,
    required this.votosEmitidos,
    required this.totalVotantes,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 12),
        BrutalistCard(
          backgroundColor: AppColors.obsidian,
          padding: const EdgeInsets.all(22),
          child: Column(
            children: [
              visual,
              const SizedBox(height: 16),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.cream,
                  fontSize: 24,
                  fontWeight: FontWeight.w900,
                  letterSpacing: -0.4,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                mensaje,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.cream.withValues(alpha: 0.8),
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 18),
        BrutalistCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'VOTOS RECIBIDOS: $votosEmitidos DE $totalVotantes',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.6,
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: List.generate(totalVotantes, (i) {
                  final lleno = i < votosEmitidos;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: i < totalVotantes - 1 ? 6 : 0,
                      ),
                      child: Container(
                        height: 14,
                        decoration: BoxDecoration(
                          color: lleno
                              ? AppColors.obsidian
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(
                            color: AppColors.obsidian,
                            width: 2,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
