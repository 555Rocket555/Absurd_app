import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Sello rotado `✓ SELECCIONADO` para superponer (con `Positioned`) en la
/// esquina superior de una tarjeta elegida, sin alterar su layout.
class SelloSeleccionado extends StatelessWidget {
  final String texto;

  const SelloSeleccionado({super.key, this.texto = 'SELECCIONADO'});

  @override
  Widget build(BuildContext context) {
    return Transform.rotate(
      angle: -0.06,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.lavender,
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: AppColors.obsidian, width: 2.5),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.check_rounded,
              size: 14,
              color: AppColors.obsidian,
            ),
            const SizedBox(width: 3),
            Text(
              texto,
              style: const TextStyle(
                color: AppColors.obsidian,
                fontSize: 11,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
