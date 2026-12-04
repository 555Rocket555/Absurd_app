import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import 'brutalist_card.dart';

/// Capa de privacidad táctil (Hold-to-Reveal).
///
/// Oculto (por defecto): círculo `Lavender` con contorno claro y candado
/// cerrado, más la instrucción en mayúsculas, centrados. Revelado: una
/// tarjeta `Cream` con [child]; en modo [expandir] ocupa todo el ancho y alto
/// disponibles. El contenido secreto solo se construye mientras se mantiene
/// presionado.
///
/// Un [GestureDetector] opaco cubre toda la superficie:
/// - `onTapDown` revela; `onTapUp` / `onTapCancel` ocultan.
/// - Si el dedo sigue apoyado, `onLongPressStart` mantiene el revelado y
///   `onLongPressEnd` / `onLongPressCancel` lo ocultan al soltar.
///
/// Al ganar la pulsación larga el reconocedor de tap se cancela justo antes de
/// `onLongPressStart`; ambos cambios ocurren antes del siguiente frame, así
/// que no hay parpadeo.
class HoldToRevealCard extends StatefulWidget {
  final Widget child;
  final String etiqueta;
  final String subetiqueta;

  /// Para pantallas `Obsidian`: la capa oculta se funde con el fondo (sin
  /// contorno ni sombra) y la instrucción va en `Cream`.
  final bool sobreFondoOscuro;
  final double alturaMinima;

  /// Ocupa todo el espacio que le dé su padre (usar dentro de `Expanded`):
  /// toda esa área es superficie táctil.
  final bool expandir;
  final ValueChanged<bool>? onRevealChanged;

  const HoldToRevealCard({
    super.key,
    required this.child,
    this.etiqueta = 'MANTÉN PARA REVELAR TU POSTURA',
    this.subetiqueta = 'Mantén tu pantalla oculta de los demás',
    this.sobreFondoOscuro = false,
    this.alturaMinima = 150,
    this.expandir = false,
    this.onRevealChanged,
  });

  @override
  State<HoldToRevealCard> createState() => _HoldToRevealCardState();
}

class _HoldToRevealCardState extends State<HoldToRevealCard> {
  bool _revelado = false;

  void _revelar() {
    if (_revelado) return;
    setState(() => _revelado = true);
    widget.onRevealChanged?.call(true);
  }

  void _ocultar() {
    if (!_revelado) return;
    setState(() => _revelado = false);
    widget.onRevealChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final Widget superficie;
    if (_revelado) {
      if (widget.expandir) {
        // Tarjeta a todo el ancho y alto del bloque; el padding baja un poco
        // en alturas compactas (360x640).
        superficie = LayoutBuilder(
          builder: (context, c) => Container(
            width: double.infinity,
            height: double.infinity,
            padding: EdgeInsets.all(c.maxHeight < 340 ? 16 : 20),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.obsidian, width: 2.5),
            ),
            child: widget.child,
          ),
        );
      } else {
        superficie = ConstrainedBox(
          constraints: BoxConstraints(minHeight: widget.alturaMinima),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppColors.obsidian, width: 2.5),
            ),
            child: widget.child,
          ),
        );
      }
    } else {
      final capa = _CapaBloqueo(
        etiqueta: widget.etiqueta,
        subetiqueta: widget.subetiqueta,
        oscuro: widget.sobreFondoOscuro,
      );
      if (widget.sobreFondoOscuro) {
        superficie = ConstrainedBox(
          constraints: BoxConstraints(minHeight: widget.alturaMinima),
          // En alto reducido la capa se escala en vez de desbordar.
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: SizedBox(width: 280, child: capa),
            ),
          ),
        );
      } else {
        superficie = BrutalistCard(
          backgroundColor: AppColors.obsidian,
          padding: const EdgeInsets.all(18),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: widget.alturaMinima),
            child: Center(child: capa),
          ),
        );
      }
    }

    return Semantics(
      button: true,
      label: widget.etiqueta,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) {
          HapticFeedback.selectionClick();
          _revelar();
        },
        onTapUp: (_) => _ocultar(),
        onTapCancel: _ocultar,
        onLongPressStart: (_) => _revelar(),
        onLongPressEnd: (_) => _ocultar(),
        onLongPressCancel: _ocultar,
        child: widget.expandir
            ? SizedBox(
                width: double.infinity,
                height: double.infinity,
                child: superficie,
              )
            : superficie,
      ),
    );
  }
}

/// Estado oculto: candado `Obsidian` dentro de un círculo `Lavender` de 84 px
/// con contorno claro de 2 px, instrucción grande y subtítulo sutil.
class _CapaBloqueo extends StatelessWidget {
  final String etiqueta;
  final String subetiqueta;
  final bool oscuro;

  const _CapaBloqueo({
    required this.etiqueta,
    required this.subetiqueta,
    required this.oscuro,
  });

  @override
  Widget build(BuildContext context) {
    // Sobre la tarjeta BrutalistCard (Obsidian) el texto también va en Cream.
    const fg = AppColors.cream;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 84,
          height: 84,
          decoration: BoxDecoration(
            color: AppColors.lavender,
            shape: BoxShape.circle,
            border: Border.all(color: AppColors.cream, width: 2),
          ),
          child: const Icon(
            Icons.lock_rounded,
            color: AppColors.obsidian,
            size: 38,
          ),
        ),
        const SizedBox(height: 16),
        Text(
          etiqueta,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: fg,
            fontSize: oscuro ? 24 : 16,
            fontWeight: FontWeight.w900,
            letterSpacing: -0.3,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          subetiqueta,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: fg.withValues(alpha: 0.65),
            fontSize: 13,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
