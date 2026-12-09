import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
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
  ///
  /// En web no hay sistema de archivos: el PNG se comparte desde memoria con
  /// `XFile.fromData` (Web Share API o descarga, según el navegador).
  static Future<bool> compartirPng(
    Uint8List bytes, {
    required String nombreArchivo,
    String? texto,
  }) async {
    final XFile archivo;
    if (kIsWeb) {
      archivo = XFile.fromData(
        bytes,
        mimeType: 'image/png',
        name: 'absurd_diagnostico.png',
      );
    } else {
      final dir = await getTemporaryDirectory();
      final ruta = '${dir.path}/$nombreArchivo.png';
      await File(ruta).writeAsBytes(bytes, flush: true);
      archivo = XFile(ruta, mimeType: 'image/png');
    }

    final resultado = await SharePlus.instance.share(
      ShareParams(files: [archivo], text: texto),
    );
    return resultado.status == ShareResultStatus.success;
  }
}
