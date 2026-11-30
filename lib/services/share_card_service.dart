import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Exporta una carta del diagnóstico final como imagen PNG y la comparte.
///
/// La carta debe estar envuelta en un `RepaintBoundary` con su propia
/// [GlobalKey]. La captura usa el tamaño de diseño de la carta (no el escalado
/// en pantalla), así que el PNG es idéntico en cualquier dispositivo.
class ShareCardService {
  ShareCardService._();

  /// Densidad de la exportación: 320 × 540 pt → 960 × 1620 px.
  static const double pixelRatio = 3.0;

  /// Captura el `RepaintBoundary` asociado a [clave] como bytes PNG.
  static Future<Uint8List> capturarPng(
    GlobalKey clave, {
    double pixelRatio = ShareCardService.pixelRatio,
  }) async {
    final contexto = clave.currentContext;
    final render = contexto?.findRenderObject();
    if (render is! RenderRepaintBoundary) {
      throw StateError('La carta aún no está renderizada.');
    }
    final ui.Image imagen = await render.toImage(pixelRatio: pixelRatio);
    try {
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
      if (datos == null) throw StateError('No se pudo codificar el PNG.');
      return datos.buffer.asUint8List();
    } finally {
      imagen.dispose();
    }
  }

  /// Escribe el PNG en el directorio temporal y abre la hoja nativa de
  /// compartir. Devuelve `true` si el usuario eligió un destino.
  static Future<bool> compartirPng(
    Uint8List bytes, {
    required String nombreArchivo,
    String? texto,
  }) async {
    final dir = await getTemporaryDirectory();
    final archivo = File('${dir.path}/$nombreArchivo.png');
    await archivo.writeAsBytes(bytes, flush: true);

    final resultado = await SharePlus.instance.share(
      ShareParams(
        files: [XFile(archivo.path, mimeType: 'image/png')],
        text: texto,
      ),
    );
    return resultado.status == ShareResultStatus.success;
  }
}
