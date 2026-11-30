import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Indicador para invitados mientras el anfitrión controla la transición.
class EsperandoAnfitrionBanner extends StatelessWidget {
  final String texto;
  final bool sobreFondoOscuro;

  const EsperandoAnfitrionBanner({
    super.key,
    required this.texto,
    this.sobreFondoOscuro = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = sobreFondoOscuro ? AppColors.cream : AppColors.obsidian;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(50),
        border: Border.all(color: fg, width: 2.5),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2.5, color: fg),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              texto,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
