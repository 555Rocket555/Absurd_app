import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnosis_catalog.dart';
import '../../../services/llm_game_master_service.dart';
import '../../game_router/data/mock_partida_controller.dart';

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
  MockDiagnostico? _protagonista;
  List<MockVeredictoSecundario> _resto = const [];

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
    MockPartidaController partida, {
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
        if (!r.esSenalados &&
            (r.defensorId == j.uid || r.detractorId == j.uid)) {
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
    notifyListeners();
  }

  /// Protagonista: mayor `debatesGanados + senalamientos`. Desempates:
  /// [MockResumenJugador.intensidad] (premia haber debatido) y, después, el
  /// orden de entrada a la sala.
  MockResumenJugador _elegirProtagonista() {
    final orden = [...entradas];
    orden.sort((a, b) {
      final p = b.puntuacion.compareTo(a.puntuacion);
      if (p != 0) return p;
      final i = b.intensidad.compareTo(a.intensidad);
      if (i != 0) return i;
      return entradas.indexOf(a).compareTo(entradas.indexOf(b));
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

  int get intensidad => debatesGanados * 2 + senalamientos * 2 + debatesJugados;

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
