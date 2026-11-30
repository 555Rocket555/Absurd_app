import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/player_avatar_colors.dart';

/// Avatar vectorial del jugador (sin imágenes): círculo con contorno
/// `Obsidian`, relleno con el color asignado al jugador y busto minimalista
/// `Cream` delineado en `Obsidian`.
///
/// Es el ÚNICO componente que puede usar `PlayerAvatarColors`. Los trazos
/// escalan con [size] (referencia: 48 px → contorno 2.5, busto 2).
class PlayerAvatarIcon extends StatelessWidget {
  /// Índice en `PlayerAvatarColors.paleta` (`avatar_color_index`).
  final int colorIndex;
  final double size;

  /// Contorno exterior. `Obsidian` por defecto; sobre superficies `Obsidian`
  /// puede pasarse `AppColors.cream` para que el borde no se pierda.
  final Color borderColor;

  const PlayerAvatarIcon({
    super.key,
    required this.colorIndex,
    this.size = 48,
    this.borderColor = AppColors.obsidian,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(
        painter: _PlayerAvatarPainter(
          fondo: PlayerAvatarColors.deIndice(colorIndex),
          borde: borderColor,
        ),
      ),
    );
  }
}

class _PlayerAvatarPainter extends CustomPainter {
  final Color fondo;
  final Color borde;

  const _PlayerAvatarPainter({required this.fondo, required this.borde});

  static const double _tamanoReferencia = 48;

  @override
  void paint(Canvas canvas, Size size) {
    final double d = size.shortestSide;
    final double escala = d / _tamanoReferencia;
    final double trazoExterior = 2.5 * escala;
    final double trazoBusto = 2.0 * escala;
    final Offset centro = Offset(size.width / 2, size.height / 2);
    // El contorno se dibuja centrado en el radio: se resta medio trazo para
    // que no se recorte en el borde del lienzo.
    final double radio = d / 2 - trazoExterior / 2;

    final Paint relleno = Paint()..color = fondo;
    canvas.drawCircle(centro, radio, relleno);

    // Busto recortado al interior del círculo (los hombros "salen" por abajo).
    canvas.save();
    canvas.clipPath(
      Path()..addOval(Rect.fromCircle(center: centro, radius: radio)),
    );

    final Paint crema = Paint()..color = AppColors.cream;
    final Paint contornoBusto = Paint()
      ..color = AppColors.obsidian
      ..style = PaintingStyle.stroke
      ..strokeWidth = trazoBusto
      ..strokeJoin = StrokeJoin.round;

    // Hombros: arco superior de una elipse ancha que nace bajo la cabeza.
    final Rect hombros = Rect.fromCenter(
      center: Offset(centro.dx, centro.dy + d * 0.47),
      width: d * 0.70,
      height: d * 0.62,
    );
    final Path pathHombros = Path()..addOval(hombros);
    canvas.drawPath(pathHombros, crema);
    canvas.drawPath(pathHombros, contornoBusto);

    // Cabeza.
    final Offset centroCabeza = Offset(centro.dx, centro.dy - d * 0.08);
    final double radioCabeza = d * 0.17;
    canvas.drawCircle(centroCabeza, radioCabeza, crema);
    canvas.drawCircle(centroCabeza, radioCabeza, contornoBusto);

    canvas.restore();

    final Paint contorno = Paint()
      ..color = borde
      ..style = PaintingStyle.stroke
      ..strokeWidth = trazoExterior;
    canvas.drawCircle(centro, radio, contorno);
  }

  @override
  bool shouldRepaint(covariant _PlayerAvatarPainter old) =>
      old.fondo != fondo || old.borde != borde;
}
