import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../services/llm_game_master_service.dart' show MetaLlm;
import '../../../services/firebase_room_service.dart';
import '../../diagnosis/data/mock_diagnosis_controller.dart';
import 'partida_controller.dart';

/// Correspondencia entre las fases del motor ([FaseJuego]) y
/// `/salas/{pin}/estado/fase_actual`.
///
/// `roles` y `debate` se publican juntos como `ronda_activa`; los distingue
/// `estado/debate_iniciado`. El resto se publica con el mismo valor.
class FaseRemota {
  FaseRemota._();

  static const String rondaActiva = 'ronda_activa';

  static ({String fase, bool debateIniciado}) desdeLocal(String fase) =>
      switch (fase) {
        FaseJuego.roles => (fase: rondaActiva, debateIniciado: false),
        FaseJuego.debate => (fase: rondaActiva, debateIniciado: true),
        _ => (fase: fase, debateIniciado: false),
      };

  static String aLocal(String? fase, bool debateIniciado) => switch (fase) {
    rondaActiva => debateIniciado ? FaseJuego.debate : FaseJuego.roles,
    null => FaseJuego.lobby,
    _ => fase,
  };
}

/// Partida multijugador sobre `/salas/{pin}` (arquitectura con autoridad
/// del anfitrión).
///
/// - **Anfitrión** (`uidLocal == hostId`): ejecuta la FSM de
///   [PartidaController] y el Game Master (dilemas, veredictos y diagnóstico)
///   y publica cada cambio con [FirebaseRoomService.publicar]. Incorpora los
///   votos y *Listo* que escriben los invitados en sus propias hojas.
/// - **Invitado**: nunca llama al LLM ni avanza la FSM. Refleja la sala en
///   cada instantánea y solo escribe su voto y su *Listo*.
class FirebasePartidaController extends PartidaController {
  final FirebaseRoomService servicio;

  StreamSubscription<Map<String, dynamic>?>? _subSala;
  StreamSubscription<int>? _subOffset;

  bool _recibido = false;
  bool _salaCerrada = false;
  bool _saliendo = false;
  bool _publicacionPendiente = false;

  /// Rondas cuyo voto / *Listo* del anfitrión ya se escribió (las reglas no
  /// permiten reescribir un voto).
  final Set<int> _votoPropioPublicado = {};
  final Set<int> _listoPropioPublicado = {};
  Set<String> _presentes;
  Map<String, dynamic>? _diagnosticoFinal;

  FirebasePartidaController({
    required this.servicio,
    required super.pin,
    required super.nombreSala,
    required super.jugadores,
    required super.categorias,
    required super.modosActivos,
    required super.tiempoDebateSeg,
    required super.hostId,
    super.random,
    super.gameMaster,
  }) : _presentes = {for (final j in jugadores) j.uid},
       super(uidLocal: servicio.playerId) {
    _subOffset = servicio.offsetServidor().listen(
      (o) => offsetServidorMs = o,
      onError: (Object e) => debugPrint('[FirebasePartida] offset: $e'),
    );
    _subSala = servicio
        .observarSala(pin)
        .listen(
          _aplicar,
          onError: (Object e) => debugPrint('[FirebasePartida] sala: $e'),
        );
  }

  // ---------------------------------------------------------------------------
  // Lectura
  // ---------------------------------------------------------------------------

  @override
  bool get sincronizado {
    if (esHostLocal) return true;
    if (!_recibido || !rondas.containsKey(rondaActual)) return false;
    return faseActual != FaseJuego.diagnostico || _diagnosticoFinal != null;
  }

  @override
  bool get salaCerrada => _salaCerrada;

  @override
  bool estaPresente(String uid) => _presentes.contains(uid);

  @override
  MockDiagnosisController crearDiagnostico() =>
      MockDiagnosisController.publicado(
        _diagnosticoFinal ?? const {},
        uidLocal: uidLocal,
      );

  // ---------------------------------------------------------------------------
  // Acciones: solo el anfitrión avanza la FSM
  // ---------------------------------------------------------------------------

  @override
  void iniciarPartida() {
    if (esHostLocal) super.iniciarPartida();
  }

  @override
  void iniciarDebate() {
    if (esHostLocal) super.iniciarDebate();
  }

  @override
  void cerrarDebate() {
    if (esHostLocal) super.cerrarDebate();
  }

  @override
  void cerrarDiscusion() {
    if (esHostLocal) super.cerrarDiscusion();
  }

  @override
  void siguienteRonda() {
    if (esHostLocal) super.siguienteRonda();
  }

  @override
  void terminarPartida() {
    if (esHostLocal) super.terminarPartida();
  }

  @override
  void registrarVotoPropio(String uidElegido) {
    if (esHostLocal) {
      // El motor lo registra; `alCambiar` publica la hoja propia.
      super.registrarVotoPropio(uidElegido);
      return;
    }
    rondaEnCurso.votos[uidLocal] = uidElegido;
    notificar();
    _escribir(servicio.votar(pin, rondaActual, uidElegido), 'votar');
  }

  @override
  void registrarListoPropio() {
    if (esHostLocal) {
      super.registrarListoPropio();
      return;
    }
    rondaEnCurso.listos.add(uidLocal);
    notificar();
    _escribir(servicio.marcarListo(pin, rondaActual), 'marcarListo');
  }

  /// Anfitrión: antes de pasar a `diagnostico_final` genera el diagnóstico
  /// (Prompt 3) y lo publica en `/diagnostico_final`.
  @override
  void entrarADiagnostico() {
    if (!esHostLocal) return;
    if (_diagnosticoFinal != null) {
      super.entrarADiagnostico();
      return;
    }
    final diag = MockDiagnosisController.desdePartida(
      this,
      gameMaster: gameMaster,
    )..generar();
    esperarGameMaster(
      diag.completado,
      'EL GAME MASTER REDACTA LOS EXPEDIENTES...',
      () {
        final datos = diag.aMapa();
        _diagnosticoFinal = FirebaseRoomService.comoMapa(datos);
        diag.dispose();
        _escribir(
          servicio.publicar(pin, {'diagnostico_final': datos}),
          'diagnostico_final',
        );
        super.entrarADiagnostico();
      },
    );
  }

  @override
  Future<void> abandonar() async {
    if (_saliendo) return;
    _saliendo = true;
    await _subSala?.cancel();
    if (esHostLocal) {
      await servicio.cerrarSala(pin);
    } else {
      await servicio.abandonarSala(pin);
    }
  }

  // ---------------------------------------------------------------------------
  // Publicación (anfitrión)
  // ---------------------------------------------------------------------------

  /// Agrupa los cambios de un mismo tick en una sola escritura multi-ruta.
  @override
  void alCambiar() {
    if (!esHostLocal || _saliendo || _salaCerrada || disposed) return;
    if (_publicacionPendiente) return;
    _publicacionPendiente = true;
    scheduleMicrotask(() {
      _publicacionPendiente = false;
      if (_saliendo || _salaCerrada || disposed) return;
      // Escrituras independientes: si una falla (p. ej. el marcador de un
      // jugador que acaba de salir), no arrastra al estado de la partida.
      // Las hojas propias van primero: las reglas solo aceptan un voto en
      // `votacion` y un *Listo* en `careo`, y este mismo cambio puede cerrar
      // esa fase (Firebase aplica en orden las escrituras de un cliente).
      _publicarHojasPropias();
      _escribir(servicio.publicar(pin, rutasPublicacion()), 'publicar');
      final marcador = rutasMarcador();
      if (marcador.isNotEmpty) {
        _escribir(servicio.publicar(pin, marcador), 'marcador');
      }
    });
  }

  /// Voto y *Listo* del anfitrión: una sola vez por ronda, en su propia hoja.
  void _publicarHojasPropias() {
    for (final r in rondas.values) {
      final voto = r.votos[uidLocal];
      if (voto != null && _votoPropioPublicado.add(r.numero)) {
        _escribir(servicio.votar(pin, r.numero, voto), 'voto propio');
      }
      if (r.listos.contains(uidLocal) && _listoPropioPublicado.add(r.numero)) {
        _escribir(servicio.marcarListo(pin, r.numero), 'listo propio');
      }
    }
  }

  /// Estado y contenido de las rondas que publica el anfitrión en cada
  /// cambio. No incluye votos ni *Listo* (cada jugador escribe los suyos).
  @visibleForTesting
  Map<String, Object?> rutasPublicacion() {
    final f = FaseRemota.desdeLocal(faseActual);
    final rutas = <String, Object?>{
      'estado': {
        'fase_actual': f.fase,
        'debate_iniciado': f.debateIniciado,
        'ronda_actual': rondaActual,
        'modo_ronda_actual': modoRondaActual,
        'tiempo_inicio_fase': tiempoInicioFase,
        'cargando_ia': mensajeCarga,
      },
    };
    for (final r in rondas.values) {
      final base = 'rondas/${r.numero}';
      rutas['$base/modo'] = r.modo;
      rutas['$base/categoria'] = r.categoria;
      rutas['$base/dilema'] = r.dilema;
      rutas['$base/postura_a'] = r.posturaA;
      rutas['$base/postura_b'] = r.posturaB;
      rutas['$base/primer_orador_id'] = r.primerOradorId;
      rutas['$base/primer_comentador_id'] = r.primerComentadorId;
      rutas['$base/roles'] = r.roles;
      // Bandos del debate (1 vs. 1 o 2 vs. 2). `defensor_id` / `detractor_id`
      // (primer integrante) se conservan por compatibilidad.
      final debate = !r.esSenalados;
      rutas['$base/defensor_ids'] = debate ? r.defensorIds : null;
      rutas['$base/detractor_ids'] = debate ? r.detractorIds : null;
      rutas['$base/defensor_id'] = debate ? r.defensorId : null;
      rutas['$base/detractor_id'] = debate ? r.detractorId : null;
      rutas['$base/dilema_listo'] = r.dilemaListo;
      rutas['$base/meta_llm'] = r.metaLlm?.toMap();
      final res = r.resultado;
      rutas['$base/resultado'] = res == null
          ? null
          : {
              'ganador_id': res.ganadorId,
              'conteo': res.conteo,
              'veredicto_ia': res.veredictoIa,
              'meta_llm': res.metaLlm?.toMap(),
            };
    }
    return rutas;
  }

  /// Marcador acumulado de los jugadores presentes.
  @visibleForTesting
  Map<String, Object?> rutasMarcador() {
    final rutas = <String, Object?>{};
    for (final uid in _presentes) {
      final v = victorias[uid] ?? 0;
      final s = senalamientos[uid] ?? 0;
      rutas['jugadores/$uid/victorias'] = v;
      rutas['jugadores/$uid/senalamientos'] = s;
      rutas['jugadores/$uid/puntaje'] = v + s;
    }
    return rutas;
  }

  // ---------------------------------------------------------------------------
  // Instantáneas
  // ---------------------------------------------------------------------------

  void _aplicar(Map<String, dynamic>? sala) {
    if (disposed || _saliendo) return;
    if (sala == null) {
      _salaCerrada = true;
      cancelarTimers();
      notificar();
      return;
    }
    final jugadoresRemotos = FirebaseRoomService.hijos(sala['jugadores']);
    final presentesAntes = _presentes;
    _presentes = jugadoresRemotos.keys.toSet();
    if (esHostLocal) {
      _incorporarEscriturasDeInvitados(sala, presentesAntes);
    } else {
      _reflejar(sala, jugadoresRemotos);
    }
  }

  /// Anfitrión: incorpora votos y *Listo* de los invitados de la ronda en
  /// curso, y reevalúa los cierres si alguien salió de la sala.
  void _incorporarEscriturasDeInvitados(
    Map<String, dynamic> sala,
    Set<String> presentesAntes,
  ) {
    if (!rondas.containsKey(rondaActual)) return;
    final ronda = rondaEnCurso;
    final remota =
        FirebaseRoomService.comoMapa(
          FirebaseRoomService.hijos(sala['rondas'])['$rondaActual'],
        ) ??
        const {};
    var cambio = !setEquals(presentesAntes, _presentes);

    if (faseActual == FaseJuego.votacion) {
      final votos = FirebaseRoomService.hijos(remota['votos']);
      for (final e in votos.entries) {
        final uid = e.key;
        final elegido = e.value;
        if (uid == uidLocal || ronda.votos.containsKey(uid)) continue;
        if (elegido is! String || !ronda.votantesIds.contains(uid)) continue;
        final valido = ronda.esSenalados
            ? elegido != uid && ronda.roles.containsKey(elegido)
            : elegido == ronda.defensorId || elegido == ronda.detractorId;
        // En debate el voto es por bando: siempre el uid del representante.
        if (!valido) continue;
        ronda.votos[uid] = elegido;
        cambio = true;
      }
      if (cambio) {
        notificar();
        verificarVotacionCompleta();
      }
    } else if (faseActual == FaseJuego.discusion) {
      final listos = FirebaseRoomService.hijos(remota['listos']);
      for (final e in listos.entries) {
        if (e.value != true || e.key == uidLocal) continue;
        if (!ronda.roles.containsKey(e.key)) continue;
        if (ronda.listos.add(e.key)) cambio = true;
      }
      if (cambio) {
        notificar();
        verificarConsenso();
      }
    } else if (cambio) {
      notificar();
    }
  }

  /// Invitado: refleja `/salas/{pin}` completo.
  void _reflejar(
    Map<String, dynamic> sala,
    Map<String, dynamic> jugadoresRemotos,
  ) {
    _recibido = true;
    for (final e in jugadoresRemotos.entries) {
      final j = FirebaseRoomService.comoMapa(e.value) ?? const {};
      victorias[e.key] = (j['victorias'] as num?)?.toInt() ?? 0;
      senalamientos[e.key] = (j['senalamientos'] as num?)?.toInt() ?? 0;
    }

    final estado = FirebaseRoomService.comoMapa(sala['estado']) ?? const {};
    faseActual = FaseRemota.aLocal(
      estado['fase_actual'] as String?,
      estado['debate_iniciado'] == true,
    );
    rondaActual = (estado['ronda_actual'] as num?)?.toInt() ?? rondaActual;
    if (rondaActual < 1) rondaActual = 1;
    modoRondaActual =
        (estado['modo_ronda_actual'] as String?) ?? modoRondaActual;
    tiempoInicioFase = (estado['tiempo_inicio_fase'] as num?)?.toInt() ?? 0;
    mensajeCarga = estado['cargando_ia'] as String?;

    final remotas = FirebaseRoomService.hijos(sala['rondas']);
    if (remotas.isNotEmpty) {
      rondas.clear();
      for (final e in remotas.entries) {
        final n = int.tryParse(e.key);
        final r = FirebaseRoomService.comoMapa(e.value);
        if (n == null || r == null) continue;
        rondas[n] = _rondaDesdeMapa(n, r);
      }
    }
    _diagnosticoFinal = FirebaseRoomService.comoMapa(sala['diagnostico_final']);
    notificar();
  }

  /// Lista de uids guardada como arreglo JSON (Firebase puede devolverla como
  /// lista o como mapa de índices).
  static List<String> _listaIds(Object? valor) {
    if (valor is List) {
      return [
        for (final v in valor)
          if (v is String) v,
      ];
    }
    final mapa = FirebaseRoomService.hijos(valor);
    final claves = mapa.keys.toList()
      ..sort((a, b) => (int.tryParse(a) ?? 0).compareTo(int.tryParse(b) ?? 0));
    return [
      for (final k in claves)
        if (mapa[k] is String) mapa[k] as String,
    ];
  }

  static MockRonda _rondaDesdeMapa(int n, Map<String, dynamic> r) {
    final ronda =
        MockRonda(
            numero: n,
            modo: (r['modo'] as String?) ?? ModoJuego.debateAbsurdo,
            categoria: (r['categoria'] as String?) ?? '',
            dilema: (r['dilema'] as String?) ?? '',
            posturaA: r['postura_a'] as String?,
            posturaB: r['postura_b'] as String?,
            primerOradorId: r['primer_orador_id'] as String?,
            primerComentadorId: r['primer_comentador_id'] as String?,
            roles: {
              for (final e in FirebaseRoomService.hijos(r['roles']).entries)
                e.key: '${e.value}',
            },
            defensorIds: _listaIds(r['defensor_ids']),
            detractorIds: _listaIds(r['detractor_ids']),
          )
          ..dilemaListo = r['dilema_listo'] == true
          ..metaLlm = MetaLlm.desdeMapa(
            FirebaseRoomService.comoMapa(r['meta_llm']),
          );
    for (final e in FirebaseRoomService.hijos(r['votos']).entries) {
      if (e.value is String) ronda.votos[e.key] = e.value as String;
    }
    for (final e in FirebaseRoomService.hijos(r['listos']).entries) {
      if (e.value == true) ronda.listos.add(e.key);
    }
    final res = FirebaseRoomService.comoMapa(r['resultado']);
    if (res != null) {
      ronda.resultado = MockResultadoRonda(
        ganadorId: res['ganador_id'] as String?,
        conteo: {
          for (final e in FirebaseRoomService.hijos(res['conteo']).entries)
            e.key: (e.value as num?)?.toInt() ?? 0,
        },
        veredictoIa: (res['veredicto_ia'] as String?) ?? '',
        metaLlm: MetaLlm.desdeMapa(
          FirebaseRoomService.comoMapa(res['meta_llm']),
        ),
      );
    }
    return ronda;
  }

  void _escribir(Future<void> escritura, String que) {
    escritura.catchError(
      (Object e) => debugPrint('[FirebasePartida] $que: $e'),
    );
  }

  @override
  void dispose() {
    _subSala?.cancel();
    _subOffset?.cancel();
    super.dispose();
  }
}
