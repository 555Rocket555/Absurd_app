import 'dart:math';

import 'package:flutter/material.dart';

/// Retrato fijo del collage del Home.
///
/// Todo es determinista (sin sorteos, timers ni medición post-frame), así que
/// el Home se pinta completo en el primer frame.
class PiezaCollage {
  /// Nombre del PNG en `assets/images/pensadores/`.
  final String id;

  /// 0..1: fracción del hueco de su celda que ocupa (tamaños variables).
  final double escala;

  /// Giro en radianes (negativo = hacia la izquierda).
  final double giro;

  /// Posición dentro de su celda, para romper la rejilla.
  final Alignment alineacion;

  const PiezaCollage(
    this.id, {
    required this.escala,
    required this.giro,
    this.alineacion = Alignment.center,
  });

  String get asset => 'assets/images/pensadores/$id.png';
}

/// Franja de retratos que ocupa un hueco libre del Home (encima del logo,
/// entre logo y botones, o entre botones y enlaces).
///
/// Cada fila reparte su ancho en celdas iguales y cada retrato cabe, ya
/// girado, dentro de su celda menos [separacion] por lado. Así nunca tapa ni
/// queda debajo de la tarjeta o los botones (vive en su propio hueco del
/// layout) y entre dos retratos vecinos siempre hay al menos
/// 2 × [separacion].
///
/// Si la franja es baja (pantallas de 640 px) y repartirla en varias filas
/// dejaría retratos diminutos, todas las piezas pasan a una sola fila.
class FranjaPensadores extends StatelessWidget {
  final List<List<PiezaCollage>> filas;
  final double separacion;

  /// Alto mínimo por fila para mantener el reparto en varias filas.
  static const double altoMinimoFila = 72;

  const FranjaPensadores({super.key, required this.filas, this.separacion = 6});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, c) {
          final reparto =
              filas.length > 1 && c.maxHeight / filas.length < altoMinimoFila
              ? [filas.expand((f) => f).toList()]
              : filas;
          return _filas(reparto);
        },
      ),
    );
  }

  Widget _filas(List<List<PiezaCollage>> reparto) {
    return Column(
      children: [
        for (final fila in reparto)
          Expanded(
            child: Row(
              children: [
                for (final pieza in fila)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.all(separacion),
                      child: LayoutBuilder(
                        builder: (context, c) =>
                            _Retrato(pieza: pieza, hueco: c.biggest),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Retrato extends StatelessWidget {
  final PiezaCollage pieza;
  final Size hueco;

  const _Retrato({required this.pieza, required this.hueco});

  @override
  Widget build(BuildContext context) {
    // Lado sin girar tal que la caja girada (lado · (cos θ + sin θ)) quepa.
    final double factorGiro = cos(pieza.giro.abs()) + sin(pieza.giro.abs());
    final double lado = max(
      0,
      min(hueco.width, hueco.height) * pieza.escala / factorGiro,
    );
    // La caja girada se alinea dentro del hueco; el retrato va centrado en
    // ella, así que la rotación nunca se sale de la celda.
    final double caja = lado * factorGiro;
    return Align(
      alignment: pieza.alineacion,
      child: SizedBox.square(
        dimension: caja,
        child: Center(
          child: SizedBox.square(
            dimension: lado,
            child: Transform.rotate(
              angle: pieza.giro,
              child: Image.asset(
                pieza.asset,
                fit: BoxFit.contain,
                errorBuilder: (_, _, _) => const SizedBox.shrink(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reparto fijo de los 14 pensadores en las tres franjas del Home.
class CollageHome {
  CollageHome._();

  /// Encima del logo: 5 retratos en dos filas escalonadas.
  static const List<List<PiezaCollage>> superior = [
    [
      PiezaCollage(
        'kant',
        escala: 0.92,
        giro: -0.10,
        alineacion: Alignment(-0.4, 0.3),
      ),
      PiezaCollage(
        'nietzsche',
        escala: 0.62,
        giro: 0.12,
        alineacion: Alignment(0.3, -0.6),
      ),
      PiezaCollage(
        'beauvoir',
        escala: 0.84,
        giro: -0.06,
        alineacion: Alignment(0.5, 0.4),
      ),
    ],
    [
      PiezaCollage(
        'camus',
        escala: 0.74,
        giro: 0.08,
        alineacion: Alignment(0.6, 0),
      ),
      PiezaCollage(
        'foucault',
        escala: 0.95,
        giro: -0.12,
        alineacion: Alignment(-0.6, 0.2),
      ),
    ],
  ];

  /// Entre el logo y los botones: 3 retratos.
  static const List<List<PiezaCollage>> media = [
    [
      PiezaCollage(
        'sartre',
        escala: 0.86,
        giro: 0.09,
        alineacion: Alignment(-0.5, 0),
      ),
      PiezaCollage('marx', escala: 0.7, giro: -0.11),
      PiezaCollage(
        'bauman',
        escala: 0.95,
        giro: 0.05,
        alineacion: Alignment(0.5, 0),
      ),
    ],
  ];

  /// Entre los botones y los enlaces: 6 retratos en dos filas escalonadas.
  static const List<List<PiezaCollage>> inferior = [
    [
      PiezaCollage(
        'mill',
        escala: 0.70,
        giro: -0.09,
        alineacion: Alignment(0.3, 0.5),
      ),
      PiezaCollage(
        'schopenhauer',
        escala: 0.95,
        giro: 0.10,
        alineacion: Alignment(0, -0.4),
      ),
      PiezaCollage(
        'greene',
        escala: 0.60,
        giro: -0.12,
        alineacion: Alignment(-0.4, 0.6),
      ),
    ],
    [
      PiezaCollage(
        'haidt',
        escala: 0.88,
        giro: 0.11,
        alineacion: Alignment(-0.5, -0.2),
      ),
      PiezaCollage(
        'kohlberg',
        escala: 0.64,
        giro: -0.07,
        alineacion: Alignment(0.2, 0.6),
      ),
      PiezaCollage(
        'bandura',
        escala: 0.90,
        giro: 0.06,
        alineacion: Alignment(0.6, -0.3),
      ),
    ],
  ];

  static Iterable<PiezaCollage> get todas =>
      [...superior, ...media, ...inferior].expand((fila) => fila);
}
