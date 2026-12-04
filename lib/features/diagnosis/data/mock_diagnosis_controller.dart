import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnosis_catalog.dart';
import '../../../services/llm_game_master_service.dart';
import '../../../services/firebase_room_service.dart';
import '../../game_router/data/partida_controller.dart';

/// Métricas resumidas de la partida de un jugador (impresas en la carta).
class MockMetricasJugador {
  /// Debates ganados (`jugadores/{uid}/victorias`).
  final int debatesGanados;

  /// Debates en los que fue Defensor o Detractor.
  final int debatesJugados;

  /// Rondas de Señalados en las que fue el más señalado (empates incluidos).
  final int senalamientos;

  /// Índice de coherencia moral (0–100): porcentaje de sus votos que
  /// coincidieron con el veredicto final de la mesa. Se calcula en Flutter
  /// a partir de `/rondas/{n}/votos`, no lo inventa el LLM.
  final int coherencia;

  const MockMetricasJugador({
    required this.debatesGanados,
    required this.debatesJugados,
    required this.senalamientos,
    required this.coherencia,
  });
}

/// Espejo de `/salas/{pin}/diagnosticos/{uid}` (salida del Prompt 3) más las
/// métricas calculadas localmente.
class MockDiagnostico {
  final String playerId;
  final String alias;
  final bool esLocal;

  /// Uno de los 16 IDs cerrados de [DiagnosisCatalog].
  final String personajeId;
  final String numeroCarta;
  final String rareza;
  final String analisis;
  final String frase;
  final MockMetricasJugador metricas;

  const MockDiagnostico({
    required this.playerId,
    required this.alias,
    required this.esLocal,
    required this.personajeId,
    required this.numeroCarta,
    required this.rareza,
    required this.analisis,
    required this.frase,
    required this.metricas,
  });

  /// Arquetipo (título, autor, marco teórico y PNG de `assets/images/personajes/`).
  CharacterArchetype get personaje => DiagnosisCatalog.getById(personajeId);
}

/// Espejo de `/salas/{pin}/diagnosticos/{uid}` para los jugadores que NO son
/// protagonistas: sin carta ni personaje, solo un comentario breve
/// (`veredicto_secundario` del Prompt 3).
class MockVeredictoSecundario {
  static const String etiquetaPerfilBajo = 'SIN ARQUETIPO • PERFIL BAJO';

  final String playerId;
  final String alias;
  final bool esLocal;
  final int avatarColorIndex;
  final String etiqueta;

  /// 1–2 líneas satíricas: por qué pasó demasiado desapercibido.
  final String comentario;

  const MockVeredictoSecundario({
    required this.playerId,
    required this.alias,
    required this.esLocal,
    required this.avatarColorIndex,
    required this.comentario,
    this.etiqueta = etiquetaPerfilBajo,
  });
}

/// Controlador del Grupo 4 (Diagnóstico Final).
///
/// Envía el `resumen_jugadores` al Prompt 3 de [LlmGameMasterService]
/// (Groq → OpenRouter → banco local) y combina su respuesta con las métricas
/// calculadas en Flutter (rareza, número de carta y coherencia). Para no gastar el catálogo de 16 personajes en una sola partida:
/// - **1 protagonista por partida:** el jugador con mayor puntuación
///   (`debates ganados + señalamientos`) recibe la carta completa con un
///   `personaje_id` del catálogo cerrado.
/// - **El resto de la mesa** recibe un [MockVeredictoSecundario] (comentario
///   satírico breve, sin personaje).
///
/// Es la única pieza, junto con su pantalla y su carta, autorizada a usar
/// `assets/images/personajes/`.
class MockDiagnosisController extends ChangeNotifier {
  /// Tiempo mínimo de la pantalla "redactando": aunque la respuesta llegue
  /// antes (banco local), el momento de suspense se conserva.
  static const Duration latenciaSimulada = Duration(milliseconds: 1200);

  final String uidLocal;
  final int rondasJugadas;

  /// Resumen por jugador (`resumen_jugadores` del Prompt 3).
  final List<MockResumenJugador> entradas;
  final Random _random;
  final LlmGameMasterService _gameMaster;
  final bool _gameMasterPropio;

  bool _listo = false;
  bool _disposed = false;
  Timer? _timer;
  bool _minimoCumplido = false;
  DiagnosticoGenerado? _respuesta;
  final Completer<void> _completado = Completer<void>();
  MockDiagnostico? _protagonista;
  List<MockVeredictoSecundario> _resto = const [];
  MetaLlm? _metaLlm;

  MockDiagnosisController._({
    required this.uidLocal,
    required this.rondasJugadas,
    required this.entradas,
    Random? random,
    LlmGameMasterService? gameMaster,
  }) : _random = random ?? Random(),
       _gameMaster = gameMaster ?? LlmGameMasterService(random: random),
       _gameMasterPropio = gameMaster == null;

  /// Construye el resumen de la sesión a partir de la partida terminada
  /// (equivalente al `resumen_jugadores` que se envía al Prompt 3).
  factory MockDiagnosisController.desdePartida(
    PartidaController partida, {
    Random? random,
    LlmGameMasterService? gameMaster,
  }) {
    final jugadas = partida.rondas.values
        .where((r) => r.resultado != null)
        .toList();

    final entradas = <MockResumenJugador>[];
    for (final j in partida.jugadores) {
      var debatesJugados = 0;
      var votosEmitidos = 0;
      var votosConMesa = 0;
      for (final r in jugadas) {
        // En 2 vs. 2 cuentan los dos integrantes de cada bando.
        if (!r.esSenalados && r.debatientesIds.contains(j.uid)) {
          debatesJugados++;
        }
        final voto = r.votos[j.uid];
        if (voto != null) {
          votosEmitidos++;
          if (r.resultado!.masVotadosIds.contains(voto)) votosConMesa++;
        }
      }
      entradas.add(
        MockResumenJugador(
          uid: j.uid,
          alias: j.alias,
          avatarColorIndex: j.avatarColorIndex,
          debatesGanados: partida.victorias[j.uid] ?? 0,
          debatesJugados: debatesJugados,
          senalamientos: partida.senalamientos[j.uid] ?? 0,
          rondasSenalados: jugadas.where((r) => r.esSenalados).length,
          votosEmitidos: votosEmitidos,
          votosConMesa: votosConMesa,
        ),
      );
    }

    return MockDiagnosisController._(
      uidLocal: partida.uidLocal,
      rondasJugadas: jugadas.length,
      entradas: entradas,
      random: random,
      gameMaster: gameMaster,
    );
  }

  bool get listo => _listo;

  /// Se completa cuando los diagnósticos están listos (tras [generar]).
  Future<void> get completado => _completado.future;

  /// Diagnóstico ya publicado por el anfitrión en
  /// `/salas/{pin}/diagnostico_final` (ver [aMapa]). Nace [listo]: los
  /// invitados nunca llaman al LLM.
  factory MockDiagnosisController.publicado(
    Map<String, dynamic> datos, {
    required String uidLocal,
  }) {
    final c = MockDiagnosisController._(
      uidLocal: uidLocal,
      rondasJugadas: (datos['rondas_jugadas'] as num?)?.toInt() ?? 0,
      entradas: const [],
    );
    final p = FirebaseRoomService.comoMapa(datos['protagonista']) ?? const {};
    final m = FirebaseRoomService.comoMapa(p['metricas']) ?? const {};
    int entero(Map<String, dynamic> mapa, String k) =>
        (mapa[k] as num?)?.toInt() ?? 0;
    final protaId = '${p['player_id'] ?? datos['protagonista_id'] ?? ''}';
    c._protagonista = MockDiagnostico(
      playerId: protaId,
      alias: '${p['alias'] ?? ''}',
      esLocal: protaId == uidLocal,
      personajeId: LlmGameMasterService.validarPersonajeId(p['personaje_id']),
      numeroCarta: '${p['numero_carta'] ?? '000'}',
      rareza: '${p['rareza'] ?? 'RARO'}',
      analisis: '${p['analisis'] ?? ''}',
      frase: '${p['frase'] ?? ''}',
      metricas: MockMetricasJugador(
        debatesGanados: entero(m, 'debates_ganados'),
        debatesJugados: entero(m, 'debates_jugados'),
        senalamientos: entero(m, 'senalamientos'),
        coherencia: entero(m, 'coherencia'),
      ),
    );
    final secundarios =
        FirebaseRoomService.hijos(datos['secundarios']).entries.toList()
          ..sort((a, b) => int.parse(a.key).compareTo(int.parse(b.key)));
    c._resto = [
      for (final e in secundarios)
        if (FirebaseRoomService.comoMapa(e.value) case final v?)
          MockVeredictoSecundario(
            playerId: '${v['player_id']}',
            alias: '${v['alias'] ?? ''}',
            esLocal: v['player_id'] == uidLocal,
            avatarColorIndex: (v['avatar_color_index'] as num?)?.toInt() ?? 0,
            comentario: '${v['comentario'] ?? ''}',
          ),
    ];
    c._metaLlm = MetaLlm.desdeMapa(
      FirebaseRoomService.comoMapa(datos['meta_llm']),
    );
    c._listo = true;
    c._completado.complete();
    return c;
  }

  /// Auditoría del Prompt 3 (origen, modelo y latencia). `null` si aún no
  /// hay diagnóstico o el anfitrión no la publicó.
  MetaLlm? get metaLlm => _metaLlm;

  /// Contenido de `/salas/{pin}/diagnostico_final` (solo cuando [listo]).
  Map<String, Object?> aMapa() {
    final p = protagonista;
    return {
      'protagonista_id': p.playerId,
      'rondas_jugadas': rondasJugadas,
      'protagonista': {
        'player_id': p.playerId,
        'alias': p.alias,
        'personaje_id': p.personajeId,
        'numero_carta': p.numeroCarta,
        'rareza': p.rareza,
        'analisis': p.analisis,
        'frase': p.frase,
        'metricas': {
          'debates_ganados': p.metricas.debatesGanados,
          'debates_jugados': p.metricas.debatesJugados,
          'senalamientos': p.metricas.senalamientos,
          'coherencia': p.metricas.coherencia,
        },
      },
      'secundarios': [
        for (final v in resto)
          {
            'player_id': v.playerId,
            'alias': v.alias,
            'avatar_color_index': v.avatarColorIndex,
            'comentario': v.comentario,
          },
      ],
      if (_metaLlm != null) 'meta_llm': _metaLlm!.toMap(),
    };
  }

  /// Único jugador con carta coleccionable (disponible cuando [listo]).
  MockDiagnostico get protagonista => _protagonista!;

  /// Veredictos breves del resto de la mesa, en orden de sala.
  List<MockVeredictoSecundario> get resto => _resto;

  /// Lanza el Prompt 3 y publica los diagnósticos cuando llega la respuesta
  /// y ha transcurrido [latenciaSimulada].
  void generar() {
    if (_listo || _timer != null) return;
    _timer = Timer(latenciaSimulada, () {
      _minimoCumplido = true;
      _publicar();
    });
    _gameMaster
        .generarDiagnosticoFinal(
          resumenJugadores: [for (final e in entradas) e.aMapa()],
        )
        .then(
          (r) {
            _respuesta = r;
            _publicar();
          },
          onError: (Object e) =>
              debugPrint('[MockDiagnosisController] Game Master: $e'),
        );
  }

  void _publicar() {
    final r = _respuesta;
    if (_disposed || _listo || !_minimoCumplido || r == null) return;
    _diagnosticar(r);
    _listo = true;
    if (!_completado.isCompleted) _completado.complete();
    notifyListeners();
  }

  /// Protagonista de respaldo (solo si el servicio devolvió un
  /// `protagonistaId` ajeno a la sala). Misma regla que el servicio:
  /// `puntuacion` → `debatesJugados` → `coherencia` → azar.
  MockResumenJugador _elegirProtagonista() {
    final desempate = {for (final e in entradas) e.uid: _random.nextDouble()};
    final orden = [...entradas];
    orden.sort((a, b) {
      final p = b.puntuacion.compareTo(a.puntuacion);
      if (p != 0) return p;
      final d = b.debatesJugados.compareTo(a.debatesJugados);
      if (d != 0) return d;
      final c = (b.coherencia ?? 0).compareTo(a.coherencia ?? 0);
      if (c != 0) return c;
      return desempate[a.uid]!.compareTo(desempate[b.uid]!);
    });
    return orden.first;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    if (_gameMasterPropio) _gameMaster.cerrar();
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Asignación de arquetipos
  // ---------------------------------------------------------------------------

  void _diagnosticar(DiagnosticoGenerado r) {
    _metaLlm = r.meta ?? _gameMaster.ultimaMetaDiagnostico;
    final e = entradas.firstWhere(
      (j) => j.uid == r.protagonistaId,
      orElse: _elegirProtagonista,
    );
    final coherencia = e.coherencia ?? 40 + _random.nextInt(21);
    final metricas = MockMetricasJugador(
      debatesGanados: e.debatesGanados,
      debatesJugados: e.debatesJugados,
      senalamientos: e.senalamientos,
      coherencia: coherencia,
    );
    _protagonista = MockDiagnostico(
      playerId: e.uid,
      alias: e.alias,
      esLocal: e.uid == uidLocal,
      personajeId: LlmGameMasterService.validarPersonajeId(r.personajeId),
      numeroCarta: (1 + _random.nextInt(999)).toString().padLeft(3, '0'),
      rareza: _rareza(e),
      analisis: r.diagnostico,
      frase: r.fraseLapidaria,
      metricas: metricas,
    );

    final comentarios = {
      for (final c in r.secundarios) c.playerId: c.comentario,
    };
    _resto = [
      for (final j in entradas)
        if (j.uid != e.uid)
          MockVeredictoSecundario(
            playerId: j.uid,
            alias: j.alias,
            esLocal: j.uid == uidLocal,
            avatarColorIndex: j.avatarColorIndex,
            comentario:
                comentarios[j.uid] ??
                'Expediente archivado por falta de pruebas: ${j.alias} fue demasiado normal para esta mesa.',
          ),
    ];
  }

  String _rareza(MockResumenJugador e) {
    final invicto =
        e.debatesJugados >= 2 && e.debatesGanados == e.debatesJugados;
    final siempreSenalado =
        e.rondasSenalados >= 2 && e.senalamientos >= e.rondasSenalados;
    if (invicto || siempreSenalado) return 'LEGENDARIO';
    if (e.debatesGanados >= 2 ||
        e.senalamientos >= 2 ||
        (e.debatesGanados >= 1 && e.senalamientos >= 1)) {
      return 'ÉPICO';
    }
    return 'RARO';
  }
}

class MockResumenJugador {
  final String uid;
  final String alias;
  final int avatarColorIndex;
  final int debatesGanados;
  final int debatesJugados;
  final int senalamientos;
  final int rondasSenalados;
  final int votosEmitidos;
  final int votosConMesa;

  const MockResumenJugador({
    required this.uid,
    required this.alias,
    required this.avatarColorIndex,
    required this.debatesGanados,
    required this.debatesJugados,
    required this.senalamientos,
    required this.rondasSenalados,
    required this.votosEmitidos,
    required this.votosConMesa,
  });

  /// 0–100: porcentaje de sus votos que coincidieron con la mesa; `null` si
  /// no votó.
  int? get coherencia =>
      votosEmitidos == 0 ? null : (votosConMesa * 100 / votosEmitidos).round();

  /// Entrada de `resumen_jugadores` del Prompt 3 ([ResumenJugadorKeys]).
  Map<String, dynamic> aMapa() => {
    ResumenJugadorKeys.playerId: uid,
    ResumenJugadorKeys.alias: alias,
    ResumenJugadorKeys.victorias: debatesGanados,
    ResumenJugadorKeys.debatesJugados: debatesJugados,
    ResumenJugadorKeys.senalamientos: senalamientos,
    ResumenJugadorKeys.rondasSenalados: rondasSenalados,
    ResumenJugadorKeys.coherencia: coherencia,
    ResumenJugadorKeys.puntuacion: puntuacion,
  };

  /// Criterio del protagonista: debates ganados + rondas como más señalado.
  int get puntuacion => debatesGanados + senalamientos;
}
