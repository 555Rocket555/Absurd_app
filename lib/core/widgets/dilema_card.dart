import 'package:flutter/material.dart';

import 'brutalist_card.dart';

/// Tarjeta pública del dilema de la ronda (visible para toda la mesa).
class DilemaCard extends StatelessWidget {
  final String dilema;
  final String etiqueta;

  const DilemaCard({
    super.key,
    required this.dilema,
    this.etiqueta = 'EL DILEMA',
  });

  @override
  Widget build(BuildContext context) {
    return BrutalistCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            etiqueta,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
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
