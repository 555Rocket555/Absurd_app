import 'package:flutter/material.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/widgets/brutalist_card.dart';
import '../data/mock_diagnosis_controller.dart';

/// Carta coleccionable del diagnóstico final (estilo TCG editorial).
///
/// Tiene un tamaño de diseño fijo ([ancho] × [alto]) para que la exportación
/// PNG sea idéntica en cualquier dispositivo: la pantalla la escala con un
/// `FittedBox`. Única vista, junto con `FinalDiagnosisScreen`, que carga
/// ilustraciones de `assets/images/personajes/`.
class TradingCardWidget extends StatelessWidget {
  static const double ancho = 320;
  static const double alto = 540;

  final MockDiagnostico diagnostico;

  const TradingCardWidget({super.key, required this.diagnostico});

  @override
  Widget build(BuildContext context) {
    final d = diagnostico;
    final p = d.personaje;
    final m = d.metricas;

    return SizedBox(
      width: ancho,
      height: alto,
      child: BrutalistCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
        borderRadius: 18,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // --- Cabecera: alias + autor ---
            Row(
              children: [
                Expanded(
                  child: Text(
                    d.alias,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.4,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _Pildora(
                  texto: p.filosofo,
                  fondo: AppColors.obsidian,
                  tinta: AppColors.cream,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                Text(
                  'N.º ${d.numeroCarta}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                _Pildora(
                  texto: d.rareza,
                  fondo: AppColors.lavender,
                  tinta: AppColors.obsidian,
                  borde: true,
                ),
              ],
            ),
            const SizedBox(height: 10),
            // --- Marco de ilustración (Lavender + borde Obsidian 2.5) ---
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.lavender,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.obsidian, width: 2.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(10, 10, 10, 26),
                      child: Image.asset(
                        p.assetPath,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const Icon(
                          Icons.person_outline_rounded,
                          size: 72,
                          color: AppColors.obsidian,
                        ),
                      ),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        color: AppColors.obsidian,
                        child: Text(
                          p.marcoTeorico,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.cream,
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            // --- Título del arquetipo ---
            Text(
              p.titulo,
              maxLines: 2,
              style: const TextStyle(
                fontSize: 23,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.6,
                height: 1.0,
              ),
            ),
            const SizedBox(height: 8),
            // --- Autopsia ---
            const Text(
              'AUTOPSIA',
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.2,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              d.analisis,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1.25,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              d.frase,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 13,
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w900,
                height: 1.15,
              ),
            ),
            const SizedBox(height: 10),
            // --- Métricas de la partida ---
            Row(
              children: [
                Expanded(
                  child: _Metrica(
                    valor: '${m.debatesGanados}/${m.debatesJugados}',
                    etiqueta: 'DEBATES',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _Metrica(
                    valor: '${m.senalamientos}',
                    etiqueta: 'SEÑALADO',
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _Metrica(
                    valor: '${m.coherencia}%',
                    etiqueta: 'COHERENCIA',
                    destacada: true,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            // --- Pie editorial ---
            Container(height: 2, color: AppColors.obsidian),
            const SizedBox(height: 6),
            const Text(
              'ABSURD APP • EXPEDIENTE MORAL',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 1.6,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pildora extends StatelessWidget {
  final String texto;
  final Color fondo;
  final Color tinta;
  final bool borde;

  const _Pildora({
    required this.texto,
    required this.fondo,
    required this.tinta,
    this.borde = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(50),
        border: borde ? Border.all(color: AppColors.obsidian, width: 2) : null,
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: tinta,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.9,
        ),
      ),
    );
  }
}

class _Metrica extends StatelessWidget {
  final String valor;
  final String etiqueta;
  final bool destacada;

  const _Metrica({
    required this.valor,
    required this.etiqueta,
    this.destacada = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = destacada ? AppColors.cream : AppColors.obsidian;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
      decoration: BoxDecoration(
        color: destacada ? AppColors.obsidian : AppColors.cream,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.obsidian, width: 2),
      ),
      child: Column(
        children: [
          Text(
            valor,
            style: TextStyle(
              color: fg,
              fontSize: 18,
              fontWeight: FontWeight.w900,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          Text(
            etiqueta,
            maxLines: 1,
            style: TextStyle(
              color: fg,
              fontSize: 8,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
        ],
      ),
    );
  }
}
