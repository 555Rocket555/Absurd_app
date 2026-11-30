import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

class BrutalistCard extends StatelessWidget {
  final Widget child;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Offset shadowOffset;

  /// Color del contorno. Sobre lienzos `Obsidian` conviene usar `Cream`
  /// para que la silueta de la tarjeta no se funda con el fondo.
  final Color borderColor;

  /// Color de la sombra geométrica desplazada. Si es `null` se calcula
  /// automáticamente: `Cream` para superficies `Obsidian`, `Obsidian` para el resto.
  final Color? shadowColor;

  const BrutalistCard({
    super.key,
    required this.child,
    this.backgroundColor = AppColors.cream,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 16,
    this.shadowOffset = const Offset(4, 4),
    this.borderColor = AppColors.obsidian,
    this.shadowColor,
  });

  @override
  Widget build(BuildContext context) {
    final bool isDarkSurface = backgroundColor == AppColors.obsidian;

    return Padding(
      padding: EdgeInsets.only(right: shadowOffset.dx, bottom: shadowOffset.dy),
      child: Stack(
        // passthrough: la tarjeta respeta el ancho/alto que le impone su padre
        // (p. ej. `Expanded` o `CrossAxisAlignment.stretch`) en lugar de
        // encogerse al tamaño de su contenido.
        fit: StackFit.passthrough,
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Transform.translate(
              offset: shadowOffset,
              child: Container(
                decoration: BoxDecoration(
                  color:
                      shadowColor ??
                      (isDarkSurface ? AppColors.cream : AppColors.obsidian),
                  borderRadius: BorderRadius.circular(borderRadius),
                  border: Border.all(color: AppColors.obsidian, width: 2.5),
                ),
              ),
            ),
          ),
          Container(
            padding: padding,
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: BorderRadius.circular(borderRadius),
              border: Border.all(color: borderColor, width: 2.5),
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}
