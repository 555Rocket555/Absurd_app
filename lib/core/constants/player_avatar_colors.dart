import 'package:flutter/material.dart';

/// Paleta extendida de avatares de jugador.
///
/// EXCEPCIÓN AUTORIZADA a la restricción de `AppColors`: estos 8 colores
/// solo pueden usarse como relleno de fondo de `PlayerAvatarIcon`. Ninguna
/// otra superficie, texto o borde de la UI debe leerlos.
///
/// `/jugadores/{uid}/avatar_color_index` guarda el índice (0..7) de esta lista.
class PlayerAvatarColors {
  PlayerAvatarColors._();

  static const List<Color> paleta = [
    Color(0xFFF4A6C0), // 0 · Rosa pastel
    Color(0xFFFFD166), // 1 · Amarillo cálido
    Color(0xFF6BCB77), // 2 · Verde menta
    Color(0xFFFF7B54), // 3 · Coral
    Color(0xFF74C0FC), // 4 · Azul cielo
    Color(0xFFBCBDF0), // 5 · Lavanda
    Color(0xFFC792EA), // 6 · Morado suave
    Color(0xFF1D1D1F), // 7 · Obsidiana
  ];

  static int get total => paleta.length;

  /// Color del índice dado (cíclico, nunca lanza fuera de rango).
  static Color deIndice(int indice) => paleta[indice % paleta.length];

  /// Primer índice no usado por la sala, en el orden de la paleta (cíclico si
  /// entran más de 8 jugadores).
  static int siguienteLibre(Iterable<int> usados) {
    final ocupados = usados.toSet();
    for (var i = 0; i < paleta.length; i++) {
      if (!ocupados.contains(i)) return i;
    }
    return ocupados.length % paleta.length;
  }
}
