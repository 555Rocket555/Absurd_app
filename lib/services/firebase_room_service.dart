import 'dart:async';
import 'dart:math';

import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/foundation.dart';

import '../core/constants/player_avatar_colors.dart';

/// Error de sala con un mensaje listo para mostrar al jugador (en español).
class SalaException implements Exception {
  final String mensaje;

  const SalaException(this.mensaje);

  @override
  String toString() => mensaje;
}

/// Operaciones mínimas sobre la base de datos. En producción es
/// [BackendFirebase]; las pruebas usan una implementación en memoria, así que
/// no necesitan conexión ni `Firebase.initializeApp`.
abstract class BackendSala {
  /// Valor actual de [ruta] (`null` si no existe).
  Future<Object?> leer(String ruta);

  /// Reemplaza [ruta] por [valor] (`null` la elimina).
  Future<void> escribir(String ruta, Object? valor);

  /// Actualización multi-ruta atómica bajo [ruta] (claves relativas).
  Future<void> actualizar(String ruta, Map<String, Object?> rutas);

  /// Escribe [valor] en [ruta] solo si no existía (transacción). Devuelve
  /// `true` si lo escribió.
  Future<bool> crearSiNoExiste(String ruta, Object valor);

  /// Valor de [ruta] cada vez que cambia (`null` si se elimina).
  Stream<Object?> observar(String ruta);

  /// Programa la eliminación de [ruta] si este dispositivo se desconecta.
  Future<void> eliminarAlDesconectar(String ruta);

  /// Cancela lo programado con [eliminarAlDesconectar].
  Future<void> cancelarAlDesconectar(String ruta);

  /// Diferencia reloj del servidor − reloj local, en ms.
  Stream<int> offsetServidor();
}

/// [BackendSala] sobre Firebase Realtime Database.
class BackendFirebase implements BackendSala {
  final FirebaseDatabase? _inyectada;

  /// Sin [database] usa `FirebaseDatabase.instance`, que se resuelve en el
  /// primer acceso (no al construir).
  BackendFirebase([FirebaseDatabase? database]) : _inyectada = database;

  FirebaseDatabase get _db => _inyectada ?? FirebaseDatabase.instance;
  DatabaseReference _ref(String ruta) => _db.ref(ruta);

  @override
  Future<Object?> leer(String ruta) async => (await _ref(ruta).get()).value;

  @override
  Future<void> escribir(String ruta, Object? valor) => _ref(ruta).set(valor);

  @override
  Future<void> actualizar(String ruta, Map<String, Object?> rutas) =>
      _ref(ruta).update(rutas);

  @override
  Future<bool> crearSiNoExiste(String ruta, Object valor) async {
    final r = await _ref(ruta).runTransaction(
      (actual) =>
          actual == null ? Transaction.success(valor) : Transaction.abort(),
    );
    return r.committed;
  }

  @override
  Stream<Object?> observar(String ruta) =>
      _ref(ruta).onValue.map((e) => e.snapshot.value);

  @override
  Future<void> eliminarAlDesconectar(String ruta) =>
      _ref(ruta).onDisconnect().remove();

  @override
  Future<void> cancelarAlDesconectar(String ruta) =>
      _ref(ruta).onDisconnect().cancel();

  @override
  Stream<int> offsetServidor() => _db
      .ref('.info/serverTimeOffset')
      .onValue
      .map((e) => (e.snapshot.value as num?)?.toInt() ?? 0);
}

/// Acceso a `/salas/{pin}` (esquema en `docs/02_esquema_firebase_fsm.md`).
///
/// Cada jugador escribe solo sus propias hojas (`jugadores/{playerId}`,
/// `rondas/{n}/votos/{playerId}`, `rondas/{n}/listos/{playerId}`); el
/// anfitrión publica además `estado`, el contenido de `rondas` y
/// `diagnostico_final` con [publicar].
class FirebaseRoomService {
  /// Cupo de la sala: de 3 a 11 jugadores (mismos valores que
  /// `PartidaController.minJugadores` / `maxJugadores`; lo verifica una
  /// prueba). Las reglas de Realtime Database no pueden contar hijos, así que
  /// el tope lo aplica [unirseASala].
  static const int minJugadores = 3;
  static const int maxJugadores = 11;

  static const Duration timeoutConexion = Duration(seconds: 10);
  static const int _intentosPin = 25;

  static const String errorConexion =
      'No se pudo conectar con la sala. Revisa tu conexión e inténtalo de nuevo.';

  final BackendSala _backend;
  final Random _random;

  /// Identificador de este dispositivo durante la sesión de la app.
  final String playerId;

  FirebaseRoomService({
    FirebaseDatabase? database,
    BackendSala? backend,
    String? playerId,
    Random? random,
  }) : _backend = backend ?? BackendFirebase(database),
       _random = random ?? Random.secure(),
       playerId = playerId ?? _generarId(random ?? Random.secure());

  static String _generarId(Random r) {
    const abc =
        'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789';
    return 'p_${List.generate(20, (_) => abc[r.nextInt(abc.length)]).join()}';
  }

  static String rutaSala(String pin) => 'salas/$pin';
  String _rutaJugador(String pin) => 'salas/$pin/jugadores/$playerId';

  /// PIN válido: 4 dígitos entre 1000 y 9999.
  static bool pinValido(String pin) => RegExp(r'^[1-9][0-9]{3}$').hasMatch(pin);

  // ---------------------------------------------------------------------------
  // Lobby
  // ---------------------------------------------------------------------------

  /// Crea la sala con un PIN libre (la transacción evita colisiones) y
  /// registra al anfitrión. Si el anfitrión se desconecta, la sala entera se
  /// elimina. Devuelve el PIN.
  Future<String> crearSala({
    required String nombreSala,
    required String alias,
    required List<String> categorias,
    required Set<String> modos,
    required int tiempoDebateSeg,
  }) async {
    final ahora = DateTime.now().millisecondsSinceEpoch;
    try {
      for (var i = 0; i < _intentosPin; i++) {
        final pin = '${1000 + _random.nextInt(9000)}';
        final datos = <String, Object?>{
          'config': {
            'nombre_sala': nombreSala,
            'host_id': playerId,
            'creada_en': ahora,
            'categorias': categorias,
            'modos_activos': modos.toList(),
            'tiempo_debate_seg': tiempoDebateSeg,
          },
          'estado': {
            'fase_actual': 'lobby',
            'debate_iniciado': false,
            'ronda_actual': 0,
            'tiempo_inicio_fase': 0,
          },
          'jugadores': {playerId: _nuevoJugador(alias, true, 0, ahora)},
        };
        final creada = await _backend
            .crearSiNoExiste(rutaSala(pin), datos)
            .timeout(timeoutConexion);
        if (!creada) continue;
        await _backend.eliminarAlDesconectar(rutaSala(pin));
        return pin;
      }
    } on TimeoutException {
      throw const SalaException(errorConexion);
    } on SalaException {
      rethrow;
    } catch (e) {
      debugPrint('[FirebaseRoomService] crearSala: $e');
      throw const SalaException(errorConexion);
    }
    throw const SalaException(
      'No se encontró un PIN libre. Inténtalo de nuevo en un momento.',
    );
  }

  /// Se une como invitado. Valida que la sala exista, siga en el lobby,
  /// tenga cupo y que el alias no esté repetido. Devuelve el contenido de la
  /// sala tal como estaba al unirse.
  Future<Map<String, dynamic>> unirseASala({
    required String pin,
    required String alias,
  }) async {
    if (!pinValido(pin)) {
      throw const SalaException('El PIN debe tener 4 dígitos (1000 a 9999).');
    }
    try {
      final sala = comoMapa(
        await _backend.leer(rutaSala(pin)).timeout(timeoutConexion),
      );
      if (sala == null) {
        throw SalaException('No existe ninguna sala con el PIN $pin.');
      }
      final estado = comoMapa(sala['estado']) ?? const {};
      if (estado['fase_actual'] != 'lobby' || estado['cargando_ia'] != null) {
        throw const SalaException('La partida de esta sala ya comenzó.');
      }
      final jugadores = hijos(sala['jugadores']);
      if (jugadores.length >= maxJugadores) {
        throw const SalaException(
          'La sala está llena: ya hay $maxJugadores jugadores.',
        );
      }
      final aliasNorm = alias.trim().toLowerCase();
      final repetido = jugadores.values.any(
        (j) =>
            '${comoMapa(j)?['alias'] ?? ''}'.trim().toLowerCase() == aliasNorm,
      );
      if (repetido) {
        throw SalaException(
          'Ya hay alguien llamado "${alias.trim()}" en la sala. Elige otro alias.',
        );
      }
      final color = PlayerAvatarColors.siguienteLibre(
        jugadores.values.map(
          (j) => (comoMapa(j)?['avatar_color_index'] as num?)?.toInt() ?? -1,
        ),
      );
      final ahora = DateTime.now().millisecondsSinceEpoch;
      await _backend
          .escribir(
            _rutaJugador(pin),
            _nuevoJugador(alias.trim(), false, color, ahora),
          )
          .timeout(timeoutConexion);
      await _backend.eliminarAlDesconectar(_rutaJugador(pin));

      // Dos invitados pueden validar a la vez: si la sala quedó por encima
      // del cupo (las reglas también lo impiden), sale el último en entrar.
      final despues = hijos(
        await _backend
            .leer('${rutaSala(pin)}/jugadores')
            .timeout(timeoutConexion),
      );
      final orden = despues.entries.toList()
        ..sort((a, b) => _unidoEn(a.value).compareTo(_unidoEn(b.value)));
      if (orden.indexWhere((e) => e.key == playerId) >= maxJugadores) {
        await abandonarSala(pin);
        throw const SalaException('La sala se llenó justo antes de entrar.');
      }
      sala['jugadores'] = despues;
      return sala;
    } on SalaException {
      rethrow;
    } on TimeoutException {
      throw const SalaException(errorConexion);
    } catch (e) {
      debugPrint('[FirebaseRoomService] unirseASala: $e');
      throw const SalaException(errorConexion);
    }
  }

  Map<String, Object?> _nuevoJugador(
    String alias,
    bool esHost,
    int color,
    int ahora,
  ) => {
    'alias': alias,
    'es_host': esHost,
    'avatar_color_index': color,
    'puntaje': 0,
    'victorias': 0,
    'senalamientos': 0,
    'unido_en': ahora,
  };

  static int _unidoEn(Object? jugador) =>
      (comoMapa(jugador)?['unido_en'] as num?)?.toInt() ?? 0;

  // ---------------------------------------------------------------------------
  // Partida
  // ---------------------------------------------------------------------------

  /// Contenido de `/salas/{pin}` en cada cambio; `null` si la sala se
  /// eliminó.
  Stream<Map<String, dynamic>?> observarSala(String pin) =>
      _backend.observar(rutaSala(pin)).map(comoMapa);

  Stream<int> offsetServidor() => _backend.offsetServidor();

  /// Voto ciego: escribe solo `/rondas/{n}/votos/{playerId}`.
  Future<void> votar(String pin, int ronda, String elegidoId) => _backend
      .escribir('${rutaSala(pin)}/rondas/$ronda/votos/$playerId', elegidoId);

  /// Careo: escribe solo `/rondas/{n}/listos/{playerId}`.
  Future<void> marcarListo(String pin, int ronda) => _backend.escribir(
    '${rutaSala(pin)}/rondas/$ronda/listos/$playerId',
    true,
  );

  /// Anfitrión: actualización multi-ruta bajo `/salas/{pin}`.
  Future<void> publicar(String pin, Map<String, Object?> rutas) =>
      _backend.actualizar(rutaSala(pin), rutas);

  /// Anfitrión: elimina la sala para todos.
  Future<void> cerrarSala(String pin) async {
    try {
      await _backend.cancelarAlDesconectar(rutaSala(pin));
      await _backend.escribir(rutaSala(pin), null);
    } catch (e) {
      debugPrint('[FirebaseRoomService] cerrarSala: $e');
    }
  }

  /// Invitado: elimina solo su nodo de `jugadores`.
  Future<void> abandonarSala(String pin) async {
    try {
      await _backend.cancelarAlDesconectar(_rutaJugador(pin));
      await _backend.escribir(_rutaJugador(pin), null);
    } catch (e) {
      debugPrint('[FirebaseRoomService] abandonarSala: $e');
    }
  }

  // ---------------------------------------------------------------------------
  // Normalización de instantáneas
  // ---------------------------------------------------------------------------

  /// Convierte un nodo en `Map<String, dynamic>` (claves como texto, mapas
  /// anidados normalizados). Las listas se conservan.
  static Map<String, dynamic>? comoMapa(Object? valor) {
    if (valor is Map) {
      return {for (final e in valor.entries) '${e.key}': _normalizar(e.value)};
    }
    return null;
  }

  static Object? _normalizar(Object? v) {
    if (v is Map) return comoMapa(v);
    if (v is List) return v.map(_normalizar).toList();
    return v;
  }

  /// Hijos de un nodo con claves (Firebase devuelve como lista los nodos
  /// con claves numéricas consecutivas, p. ej. `rondas/1..5`).
  static Map<String, dynamic> hijos(Object? valor) {
    if (valor is Map) return comoMapa(valor)!;
    if (valor is List) {
      return {
        for (var i = 0; i < valor.length; i++)
          if (valor[i] != null) '$i': _normalizar(valor[i]),
      };
    }
    return {};
  }
}
