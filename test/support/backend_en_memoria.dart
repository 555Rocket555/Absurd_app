import 'dart:async';

import 'package:absurd_app/services/firebase_room_service.dart';

/// Árbol JSON compartido que imita Realtime Database para las pruebas: las
/// escrituras se aplican en orden, `null` elimina y los nodos vacíos
/// desaparecen. Cada dispositivo lo usa a través de un [ClienteEnMemoria].
class ArbolEnMemoria {
  Map<String, dynamic> raiz = {};
  final List<_Observador> _observadores = [];

  static List<String> _partes(String ruta) =>
      ruta.split('/').where((p) => p.isNotEmpty).toList();

  Object? leer(String ruta) {
    Object? nodo = raiz;
    for (final p in _partes(ruta)) {
      if (nodo is! Map) return null;
      nodo = nodo[p];
    }
    return _copia(nodo);
  }

  void _poner(String ruta, Object? valor) {
    final partes = _partes(ruta);
    if (partes.isEmpty) {
      raiz = (_copia(valor) as Map<String, dynamic>?) ?? {};
      return;
    }
    final pila = <Map<String, dynamic>>[raiz];
    var nodo = raiz;
    for (final p in partes.take(partes.length - 1)) {
      final hijo = nodo[p];
      if (hijo is! Map<String, dynamic>) {
        if (valor == null) return;
        nodo[p] = <String, dynamic>{};
      }
      nodo = nodo[p] as Map<String, dynamic>;
      pila.add(nodo);
    }
    if (valor == null) {
      nodo.remove(partes.last);
    } else {
      nodo[partes.last] = _copia(valor);
    }
    // Poda de nodos vacíos.
    for (var i = pila.length - 1; i > 0; i--) {
      if (pila[i].isEmpty) pila[i - 1].remove(partes[i - 1]);
    }
  }

  void escribir(String ruta, Object? valor) {
    _poner(ruta, valor);
    _notificar();
  }

  void actualizar(String ruta, Map<String, Object?> rutas) {
    for (final e in rutas.entries) {
      _poner('$ruta/${e.key}', e.value);
    }
    _notificar();
  }

  Stream<Object?> observar(String ruta) {
    late final _Observador o;
    final controller = StreamController<Object?>(
      onCancel: () => _observadores.remove(o),
    );
    o = _Observador(ruta, controller);
    _observadores.add(o);
    // Como Firebase: el valor actual llega de forma asíncrona.
    scheduleMicrotask(() {
      if (!controller.isClosed) controller.add(leer(ruta));
    });
    return controller.stream;
  }

  void _notificar() {
    for (final o in List.of(_observadores)) {
      final valor = leer(o.ruta);
      scheduleMicrotask(() {
        if (!o.controller.isClosed) o.controller.add(valor);
      });
    }
  }

  static Object? _copia(Object? v) {
    if (v is Map) {
      return <String, dynamic>{
        for (final e in v.entries)
          if (e.value != null) '${e.key}': _copia(e.value),
      };
    }
    if (v is List) return v.map(_copia).toList();
    return v;
  }
}

class _Observador {
  final String ruta;
  final StreamController<Object?> controller;

  _Observador(this.ruta, this.controller);
}

/// Conexión de un dispositivo al [ArbolEnMemoria]: registra sus escrituras
/// (para comprobar que cada jugador solo toca sus hojas) y sus
/// `onDisconnect`.
class ClienteEnMemoria implements BackendSala {
  final ArbolEnMemoria arbol;
  final List<String> escrituras = [];
  final Set<String> _alDesconectar = {};

  ClienteEnMemoria(this.arbol);

  /// Simula la pérdida de conexión: ejecuta los `onDisconnect().remove()`.
  void desconectar() {
    for (final r in _alDesconectar) {
      arbol.escribir(r, null);
    }
    _alDesconectar.clear();
  }

  @override
  Future<Object?> leer(String ruta) async => arbol.leer(ruta);

  @override
  Future<void> escribir(String ruta, Object? valor) async {
    escrituras.add(ruta);
    arbol.escribir(ruta, valor);
  }

  @override
  Future<void> actualizar(String ruta, Map<String, Object?> rutas) async {
    escrituras.addAll(rutas.keys.map((k) => '$ruta/$k'));
    arbol.actualizar(ruta, rutas);
  }

  @override
  Future<bool> crearSiNoExiste(String ruta, Object valor) async {
    if (arbol.leer(ruta) != null) return false;
    escrituras.add(ruta);
    arbol.escribir(ruta, valor);
    return true;
  }

  @override
  Stream<Object?> observar(String ruta) => arbol.observar(ruta);

  @override
  Future<void> eliminarAlDesconectar(String ruta) async =>
      _alDesconectar.add(ruta);

  @override
  Future<void> cancelarAlDesconectar(String ruta) async =>
      _alDesconectar.remove(ruta);

  @override
  Stream<int> offsetServidor() => Stream.value(0);
}
