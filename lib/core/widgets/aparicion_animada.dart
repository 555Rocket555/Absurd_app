import 'package:flutter/material.dart';

/// Entrada escalonada de un bloque: `AnimatedOpacity` + ligero desplazamiento
/// vertical (`AnimatedSlide`). Mientras [visible] es `false` el bloque ocupa
/// su sitio (no hay saltos de layout) pero es invisible e ignora los toques.
class AparicionAnimada extends StatelessWidget {
  final bool visible;
  final Widget child;
  final Duration duracion;

  const AparicionAnimada({
    super.key,
    required this.visible,
    required this.child,
    this.duracion = const Duration(milliseconds: 380),
  });

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : const Offset(0, 0.06),
        duration: duracion,
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: duracion,
          curve: Curves.easeOut,
          child: child,
        ),
      ),
    );
  }
}
