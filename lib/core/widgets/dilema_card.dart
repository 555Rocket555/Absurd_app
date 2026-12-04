import 'package:flutter/material.dart';

import '../../services/llm_game_master_service.dart' show MetaLlm;
import 'brutalist_card.dart';
import 'etiqueta_origen_ia.dart';

/// Tarjeta pública del dilema de la ronda (visible para toda la mesa).
class DilemaCard extends StatelessWidget {
  final String dilema;
  final String etiqueta;

  /// Origen del dilema; solo se muestra en `kDebugMode`.
  final MetaLlm? origen;

  const DilemaCard({
    super.key,
    required this.dilema,
    this.etiqueta = 'EL DILEMA',
    this.origen,
  });

  @override
  Widget build(BuildContext context) {
    return BrutalistCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  etiqueta,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              Flexible(child: EtiquetaOrigenIa(meta: origen)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            dilema,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w900,
              height: 1.2,
              letterSpacing: -0.3,
            ),
          ),
        ],
      ),
    );
  }
}
