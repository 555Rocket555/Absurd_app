import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../core/constants/diagnosis_catalog.dart';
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

/// Controlador simulado del Grupo 4 (Diagnóstico Final).
///
/// Sustituye a la llamada del Prompt 3 de `llm_game_master_service.dart`.
/// Para no gastar el catálogo de 16 personajes en una sola partida:
/// - **1 protagonista por partida:** el jugador con mayor puntuación
///   (`debates ganados + señalamientos`) recibe la carta completa con un
///   `personaje_id` del catálogo cerrado.
/// - **El resto de la mesa** recibe un [MockVeredictoSecundario] (comentario
///   satírico breve, sin personaje).
///
/// Es la única pieza, junto con su pantalla y su carta, autorizada a usar
/// `assets/images/personajes/`.
class MockDiagnosisController extends ChangeNotifier {
  /// Latencia simulada de la llamada al LLM.
  static const Duration latenciaSimulada = Duration(milliseconds: 1200);

  final String uidLocal;
  final int rondasJugadas;

  /// Resumen por jugador (`resumen_jugadores` del Prompt 3).
  final List<MockResumenJugador> entradas;
  final Random _random;

  bool _listo = false;
  bool _disposed = false;
  Timer? _timer;
  MockDiagnostico? _protagonista;
  List<MockVeredictoSecundario> _resto = const [];

  MockDiagnosisController._({
    required this.uidLocal,
    required this.rondasJugadas,
    required this.entradas,
    Random? random,
  }) : _random = random ?? Random();

  /// Construye el resumen de la sesión a partir de la partida terminada
  /// (equivalente al `resumen_jugadores` que se envía al Prompt 3).
  factory MockDiagnosisController.desdePartida(
    MockPartidaController partida, {
    Random? random,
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
    );
  }

  bool get listo => _listo;

  /// Único jugador con carta coleccionable (disponible cuando [listo]).
  MockDiagnostico get protagonista => _protagonista!;

  /// Veredictos breves del resto de la mesa, en orden de sala.
  List<MockVeredictoSecundario> get resto => _resto;

  /// Simula la llamada al LLM y publica los diagnósticos.
  void generar() {
    if (_listo || _timer != null) return;
    _timer = Timer(latenciaSimulada, () {
      if (_disposed) return;
      _diagnosticar();
      _listo = true;
      notifyListeners();
    });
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
    super.dispose();
  }

  // ---------------------------------------------------------------------------
  // Asignación de arquetipos
  // ---------------------------------------------------------------------------

  void _diagnosticar() {
    final e = _elegirProtagonista();
    final id = _elegirPersonaje(e);
    final arquetipo = DiagnosisCatalog.getById(id);
    final coherencia = e.votosEmitidos == 0
        ? 40 + _random.nextInt(21)
        : (e.votosConMesa * 100 / e.votosEmitidos).round();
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
      personajeId: id,
      numeroCarta: (1 + _random.nextInt(999)).toString().padLeft(3, '0'),
      rareza: _rareza(e),
      analisis: '${arquetipo.descripcionDemo} ${_remate(e, metricas)}',
      frase: _frases[id] ?? '"Sin comentarios."',
      metricas: metricas,
    );

    final usadas = <String>{};
    _resto = [
      for (final r in entradas)
        if (r.uid != e.uid)
          MockVeredictoSecundario(
            playerId: r.uid,
            alias: r.alias,
            esLocal: r.uid == uidLocal,
            avatarColorIndex: r.avatarColorIndex,
            comentario: _comentarioSecundario(r, usadas),
          ),
    ];
  }

  /// Sustituto local de `veredicto_secundario` (Prompt 3): 1–2 líneas que se
  /// burlan de lo poco memorable que fue y empujan a jugar otra partida. Evita
  /// repetir plantilla dentro de la misma mesa mientras haya opciones.
  String _comentarioSecundario(MockResumenJugador r, Set<String> usadas) {
    final a = r.alias;
    final candidatas = <String>[
      if (r.debatesJugados == 0 && r.senalamientos == 0)
        '$a pasó la partida en modo avión: ni subió al estrado ni la mesa se acordó de señalarlo.',
      if (r.debatesJugados > 0 && r.debatesGanados == 0)
        '$a debatió ${r.debatesJugados} ${r.debatesJugados == 1 ? 'vez' : 'veces'} y no convenció ni a su reflejo. Ni para arquetipo alcanzó.',
      if (r.debatesGanados > 0)
        '$a ganó ${r.debatesGanados} ${r.debatesGanados == 1 ? 'debate' : 'debates'} sin que nadie lo notara. Lo eficiente no vende cartas.',
      if (r.senalamientos > 0)
        'La mesa señaló a $a, pero ni así logró ser memorable. Otra partida y quizá te ganes un personaje.',
      'Expediente archivado por falta de pruebas: $a fue demasiado normal para esta mesa. Revancha obligatoria.',
      '$a jugó con el perfil de un mueble elegante: presente, correcto e invisible. La próxima, ensúciate.',
      'El Game Master buscó algo que decir sobre $a y se quedó dormido. Vuelve a jugar y dale material.',
    ];
    // Orden aleatorio; se toma la primera plantilla que nadie de la mesa
    // haya recibido (se compara sin el alias).
    candidatas.shuffle(_random);
    final elegida = candidatas.firstWhere(
      (t) => !usadas.contains(t.replaceAll(a, '\u0000')),
      orElse: () => candidatas.first,
    );
    usadas.add(elegida.replaceAll(a, '\u0000'));
    return elegida;
  }

  /// Personaje del protagonista: se sortea entre los 3 primeros perfiles que
  /// mejor encajan con su partida, para que el mismo estilo de juego no
  /// produzca siempre la misma carta (rejugabilidad).
  String _elegirPersonaje(MockResumenJugador e) {
    final preferidos = <String>[];
    final v = e.debatesGanados;
    final s = e.senalamientos;
    final coherenciaAlta =
        e.votosEmitidos > 0 && e.votosConMesa / e.votosEmitidos >= 0.75;
    final coherenciaBaja =
        e.votosEmitidos > 0 && e.votosConMesa / e.votosEmitidos <= 0.34;

    if (v >= 2 && s == 0) {
      preferidos.addAll([
        'martillo_sin_piedad',
        'abogado_diablo',
        'operador_tranvias',
      ]);
    }
    if (v >= 1 && s >= 1) {
      preferidos.addAll(['cinico_barril', 'principe_sombras']);
    }
    if (s >= 2) {
      preferidos.addAll(['arquitecto_coartadas', 'pesimista_profesional']);
    }
    if (s == 1 && v == 0) {
      preferidos.addAll(['pesimista_profesional', 'sindicalista_caos']);
    }
    if (e.debatesJugados > 0 && v == 0) {
      preferidos.addAll(['rebelde_absurdo', 'sindicalista_caos']);
    }
    if (v == 1 && s == 0) {
      preferidos.addAll(['abogado_diablo', 'calculadora_humana']);
    }
    if (coherenciaAlta) {
      preferidos.addAll(['tribalista_incondicional', 'nino_estrellitas']);
    }
    if (coherenciaBaja) {
      preferidos.addAll(['vigilante_panoptico', 'amante_liquido']);
    }
    if (s == 0 && v == 0) {
      preferidos.addAll(['nino_estrellitas', 'vigilante_panoptico']);
    }
    preferidos.addAll([
      'detective_excusas',
      'policia_moral',
      'calculadora_humana',
      'operador_tranvias',
      'amante_liquido',
    ]);

    final unicos = <String>[];
    for (final id in preferidos) {
      if (!unicos.contains(id) && DiagnosisCatalog.characters.containsKey(id)) {
        unicos.add(id);
      }
    }
    if (unicos.isEmpty) return 'rebelde_absurdo';
    final top = unicos.take(3).toList();
    return top[_random.nextInt(top.length)];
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

  String _remate(MockResumenJugador e, MockMetricasJugador m) {
    final debates = e.debatesJugados == 0
        ? 'Nunca subiste al estrado'
        : 'Ganaste ${m.debatesGanados} de ${e.debatesJugados} '
              '${e.debatesJugados == 1 ? 'debate' : 'debates'}';
    final senal = m.senalamientos == 0
        ? 'la mesa jamás te señaló'
        : 'la mesa te señaló en ${m.senalamientos} '
              '${m.senalamientos == 1 ? 'ronda' : 'rondas'}';
    return '$debates y $senal.';
  }

  static const Map<String, String> _frases = {
    'abogado_diablo': '"Si es indefendible, es mío."',
    'policia_moral': '"Las reglas son sagradas. Salvo las mías."',
    'calculadora_humana': '"Te traicioné, pero por el bien de todos."',
    'martillo_sin_piedad': '"Tu argumento lloraba. Yo no."',
    'pesimista_profesional': '"Ya sabía que me iban a señalar."',
    'amante_liquido': '"Mi postura dura lo que dura la ronda."',
    'vigilante_panoptico': '"No hablé. Pero lo vi todo."',
    'sindicalista_caos': '"Si pierdo yo, perdió el sistema."',
    'rebelde_absurdo': '"Todo es ridículo. Por eso lo defiendo."',
    'detective_excusas': '"Tu coartada tiene agujeros."',
    'operador_tranvias': '"Cinco o uno. Ya jalé la palanca."',
    'tribalista_incondicional': '"Primero mis amigos, después la lógica."',
    'nino_estrellitas': '"Lo importante es que nadie se enoje."',
    'arquitecto_coartadas': '"No fui yo, fueron las circunstancias."',
    'principe_sombras': '"Yo solo hice una pregunta inocente."',
    'cinico_barril': '"Me reí de todos y aun así me votaron."',
  };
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

  /// Criterio del protagonista: debates ganados + rondas como más señalado.
  int get puntuacion => debatesGanados + senalamientos;
}
