import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

/// Medallón `Lavender` para montar las caricaturas en tinta negra.
///
/// Las ilustraciones son trazos `Obsidian` con fondo transparente: sobre
/// superficies oscuras desaparecen, por eso SIEMPRE se colocan dentro de este
/// contenedor. Sobre fondos oscuros, pasar `borderColor: AppColors.cream`.
class IllustrationMedallion extends StatelessWidget {
  final String assetPath;
  final double size;
  final Color borderColor;
  final bool circular;

  const IllustrationMedallion({
    super.key,
    required this.assetPath,
    this.size = 64,
    this.borderColor = AppColors.obsidian,
    this.circular = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.09),
      decoration: BoxDecoration(
        color: AppColors.lavender,
        shape: circular ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: circular ? null : BorderRadius.circular(size * 0.2),
        border: Border.all(color: borderColor, width: 2.5),
      ),
      child: Image.asset(
        assetPath,
        fit: BoxFit.contain,
        errorBuilder: (_, _, _) => Icon(
          Icons.person_rounded,
          color: AppColors.obsidian,
          size: size * 0.5,
        ),
      ),
    );
  }
}
