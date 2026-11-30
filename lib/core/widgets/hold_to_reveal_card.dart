import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import 'brutalist_card.dart';

/// Capa de privacidad táctil (Hold-to-Reveal).
///
/// Por defecto muestra un bloqueo cromático `Obsidian`. Lo que revela depende
/// de quien lo monta: en `DebateTimerScreen`, la postura secreta para
/// Defensor/Detractor y el dilema + consejos de jurado para el Público. El contenido secreto
/// ([child]) solo se construye mientras haya al menos un dedo apoyado sobre la
/// tarjeta; al soltar (o si el sistema cancela el gesto) vuelve a ocultarse.
/// Se usa [Listener] en lugar de `onLongPress` para que la revelación sea
/// inmediata y no dependa del umbral de pulsación larga.
class HoldToRevealCard extends StatefulWidget {
  final Widget child;
  final String etiqueta;
  final String subetiqueta;

  /// Para pantallas `Obsidian`: sin contorno ni sombra desplazada; la capa se
  /// funde con el fondo y solo se ven la huella `Lavender` y la instrucción.
  final bool sobreFondoOscuro;
  final double alturaMinima;

  /// Ocupa todo el espacio que le dé su padre (usar dentro de `Expanded`):
  /// toda esa área es superficie táctil.
  final bool expandir;
  final ValueChanged<bool>? onRevealChanged;

  const HoldToRevealCard({
    super.key,
    required this.child,
    this.etiqueta = 'MANTÉN PRESIONADO PARA VER TU POSTURA',
    this.subetiqueta = 'Al soltar el dedo se vuelve a ocultar.',
    this.sobreFondoOscuro = false,
    this.alturaMinima = 150,
    this.expandir = false,
    this.onRevealChanged,
  });

  @override
  State<HoldToRevealCard> createState() => _HoldToRevealCardState();
}

class _HoldToRevealCardState extends State<HoldToRevealCard> {
  final Set<int> _punteros = {};

  bool get _revelado => _punteros.isNotEmpty;

  void _onDown(PointerDownEvent e) {
    final estabaOculto = !_revelado;
    setState(() => _punteros.add(e.pointer));
    if (estabaOculto) {
      HapticFeedback.selectionClick();
      widget.onRevealChanged?.call(true);
    }
  }

  void _onRelease(int pointer) {
    if (!_punteros.contains(pointer)) return;
    setState(() => _punteros.remove(pointer));
    if (!_revelado) widget.onRevealChanged?.call(false);
  }

  @override
  Widget build(BuildContext context) {
    final contenido = _revelado
        ? Align(alignment: Alignment.centerLeft, child: widget.child)
        : _CapaBloqueo(
            etiqueta: widget.etiqueta,
            subetiqueta: widget.subetiqueta,
            grande: widget.expandir,
          );
    // En modo expandido la capa se escala si el alto disponible es pequeño
    // (pantallas de 640 px) en lugar de desbordar.
    final Widget capa = (!_revelado && widget.expandir)
        ? FittedBox(
            fit: BoxFit.scaleDown,
            // Ancho de referencia para que la instrucción envuelva en líneas.
            child: SizedBox(width: 240, child: contenido),
          )
        : contenido;

    final Widget superficie;
    if (widget.sobreFondoOscuro) {
      // Sin Border.all ni sombra: integrada en el lienzo Obsidian. Al revelar
      // se convierte en una placa Cream de lectura.
      superficie = Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: widget.alturaMinima),
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _revelado ? AppColors.cream : AppColors.obsidian,
          borderRadius: BorderRadius.circular(16),
        ),
        // Revelado en modo expandido: el contenido (p. ej. dilema + consejos
        // del público) puede superar el alto en pantallas de 640 px, así que
        // se envuelve en scroll en lugar de desbordar.
        child: _revelado
            ? Center(
                child: widget.expandir
                    ? SingleChildScrollView(child: contenido)
                    : contenido,
              )
            : Center(child: capa),
      );
    } else {
      superficie = BrutalistCard(
        backgroundColor: _revelado ? AppColors.cream : AppColors.obsidian,
        padding: const EdgeInsets.all(18),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: widget.alturaMinima),
          child: contenido,
        ),
      );
    }

    return Semantics(
      button: true,
      label: widget.etiqueta,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _onDown,
        onPointerUp: (e) => _onRelease(e.pointer),
        onPointerCancel: (e) => _onRelease(e.pointer),
        child: widget.expandir
            ? SizedBox.expand(child: superficie)
            : superficie,
      ),
    );
  }
}

class _CapaBloqueo extends StatelessWidget {
  final String etiqueta;
  final String subetiqueta;
  final bool grande;

  const _CapaBloqueo({
    required this.etiqueta,
    required this.subetiqueta,
    this.grande = false,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: grande ? 84 : 58,
            height: grande ? 84 : 58,
            decoration: BoxDecoration(
              color: AppColors.lavender,
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.fingerprint_rounded,
              color: AppColors.obsidian,
              size: grande ? 50 : 34,
            ),
          ),
          const SizedBox(height: 12),
          Text(
            etiqueta,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.cream,
              fontSize: 13,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.6,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            subetiqueta,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: AppColors.cream.withValues(alpha: 0.7),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
