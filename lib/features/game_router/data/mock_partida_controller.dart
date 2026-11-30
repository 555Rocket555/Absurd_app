import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../lobby/data/mock_lobby_controller.dart';

/// Valores de `/salas/{pin}/estado/modo_ronda_actual` y `/rondas/{n}/modo`.
class ModoJuego {
  ModoJuego._();

  static const String debateAbsurdo = 'debate_absurdo';
  static const String senalados = 'senalados';
}

/// Valores de `/salas/{pin}/estado/fase_actual` (ver docs/02, sección FSM).
///
/// La pantalla se elige con el par (`modo_ronda_actual`, `fase_actual`):
/// - `debate_absurdo`: roles → debate → votacion → resultados
/// - `senalados`:      votacion → discusion → resultados
class FaseJuego {
  FaseJuego._();

  static const String roles = 'roles';
  static const String debate = 'debate';
  static const String votacion = 'votacion';
  static const String discusion = 'discusion';
  static const String resultados = 'resultados';
  static const String diagnostico = 'diagnostico';
}

/// Valores de `/rondas/{n}/roles/{uid}`.
class RolJugador {
  RolJugador._();

  static const String defensor = 'defensor';
  static const String detractor = 'detractor';
  static const String publico = 'publico';
  static const String participante = 'participante';
}

/// Espejo de `/rondas/{n}/resultado`.
class MockResultadoRonda {
  /// Ganador del debate o más señalado. `null` cuando hay empate.
  final String? ganadorId;

  /// Votos recibidos por cada candidato (debatientes o todos los jugadores).
  final Map<String, int> conteo;
  final String veredictoIa;

  const MockResultadoRonda({
    required this.ganadorId,
    required this.conteo,
    required this.veredictoIa,
  });

  /// Jugadores con el conteo máximo (> 0). Más de uno = empate.
  List<String> get masVotadosIds {
    if (conteo.isEmpty) return const [];
    final maximo = conteo.values.reduce(max);
    if (maximo == 0) return const [];
    return conteo.entries
        .where((e) => e.value == maximo)
        .map((e) => e.key)
        .toList();
  }

  int get totalVotos => conteo.values.fold(0, (a, b) => a + b);
}

/// Espejo de `/rondas/{n}` (mismo contrato que devuelve el Prompt 1 del LLM).
class MockRonda {
  final int numero;
  final String modo;
  final String categoria;
  final String dilema;
  final String? posturaA;
  final String? posturaB;
  final String? primerOradorId;
  final String? primerComentadorId;
  final Map<String, String> roles;
  final Map<String, String> votos = {};

  /// Señalados: jugadores que pulsaron *Listo para revelar* durante el careo
  /// (espejo de `/rondas/{n}/listos/{uid} = true`).
  final Set<String> listos = {};
  MockResultadoRonda? resultado;

  MockRonda({
    required this.numero,
    required this.modo,
    required this.categoria,
    required this.dilema,
    required this.posturaA,
    required this.posturaB,
    required this.primerOradorId,
    required this.primerComentadorId,
    required this.roles,
  });

  bool get esSenalados => modo == ModoJuego.senalados;

  String _primeroConRol(String rol) =>
      roles.entries.firstWhere((e) => e.value == rol).key;

  String get defensorId => _primeroConRol(RolJugador.defensor);
  String get detractorId => _primeroConRol(RolJugador.detractor);

  List<String> get publicoIds => roles.entries
      .where((e) => e.value == RolJugador.publico)
      .map((e) => e.key)
      .toList();

  /// Quiénes deben votar: el público en debate; todos en Señalados.
  List<String> get votantesIds =>
      esSenalados ? roles.keys.toList() : publicoIds;
}

class _DilemaDebate {
  final String categoria;
  final String dilema;
  final String posturaA;
  final String posturaB;

  const _DilemaDebate(
    this.categoria,
    this.dilema,
    this.posturaA,
    this.posturaB,
  );
}

class _DilemaSenalados {
  final String categoria;
  final String pregunta;

  const _DilemaSenalados(this.categoria, this.pregunta);
}

/// Controlador simulado de la partida activa (Grupos 2 y 3).
///
/// Sus campos replican los nodos `estado`, `rondas` y las métricas de
/// `jugadores` del esquema de Firebase: es la pieza a sustituir por
/// `firebase_room_service.dart` + `llm_game_master_service.dart`. Simula:
/// - la precarga batch de las 5 rondas (Prompt 1), alternando modos,
/// - el reloj por marca de tiempo (`tiempo_inicio_fase`),
/// - los votos ciegos de los bots,
/// - el veredicto satírico de ronda (Prompt 2).
class MockPartidaController extends ChangeNotifier {
  static const int totalRondas = 5;

  /// Duración del careo de Señalados (fase `discusion`), en segundos.
  static const int segundosCareo = 13;

  final String pin;
  final String nombreSala;
  final List<MockPlayer> jugadores;
  final List<String> categorias;
  final Set<String> modosActivos;
  final int tiempoDebateSeg;

  /// UID del dispositivo local (en el mock, siempre el anfitrión).
  final String uidLocal;
  final String hostId;

  final Random _random;

  // --- Espejo de /salas/{pin}/estado ---
  String faseActual = 'lobby';
  int rondaActual = 1;
  String modoRondaActual = ModoJuego.debateAbsurdo;
  int tiempoInicioFase = 0;

  // --- Espejo de /salas/{pin}/rondas ---
  final Map<int, MockRonda> rondas = {};

  // --- Preferencias locales de sesión (no viajan a Firebase) ---

  /// "No volver a mostrar" del modal de instrucciones de Debate Absurdo: si es
  /// `true`, `DebateRoleScreen` deja de abrirlo automáticamente en las
  /// siguientes rondas (el botón `?` manual sigue disponible).
  bool ocultarAyudaDebate = false;

  /// Igual que [ocultarAyudaDebate], para el modal de `SenaladosVotingScreen`.
  bool ocultarAyudaSenalados = false;

  // --- Métricas acumuladas de /jugadores/{uid} ---
  final Map<String, int> victorias = {};
  final Map<String, int> senalamientos = {};

  Timer? _timerFase;
  final List<Timer> _timersBots = [];
  bool _disposed = false;

  MockPartidaController({
    required this.pin,
    required this.nombreSala,
    required this.jugadores,
    required this.categorias,
    required this.modosActivos,
    required this.tiempoDebateSeg,
    required this.uidLocal,
    required this.hostId,
    Random? random,
  }) : _random = random ?? Random() {
    _precargarRondas();
  }

  factory MockPartidaController.desdeLobby(MockLobbyController lobby) {
    final host = lobby.jugadores.firstWhere(
      (j) => j.esHost,
      orElse: () => lobby.jugadores.first,
    );
    return MockPartidaController(
      pin: lobby.pin,
      nombreSala: lobby.nombreSala,
      jugadores: List.unmodifiable(lobby.jugadores),
      categorias: List.unmodifiable(lobby.categorias),
      modosActivos: Set.unmodifiable(lobby.modosActivos),
      tiempoDebateSeg: lobby.tiempoDebateSeg,
      uidLocal: host.uid,
      hostId: host.uid,
    );
  }

  // ---------------------------------------------------------------------------
  // Lectura
  // ---------------------------------------------------------------------------

  bool get esHostLocal => uidLocal == hostId;
  MockRonda get rondaEnCurso => rondas[rondaActual]!;
  bool get esRondaSenalados => rondaEnCurso.esSenalados;
  String get rolLocal => rondaEnCurso.roles[uidLocal] ?? RolJugador.publico;

  MockPlayer jugador(String uid) => jugadores.firstWhere((j) => j.uid == uid);
  String aliasDe(String uid) => jugador(uid).alias;

  /// Índice de color del `PlayerAvatarIcon` del jugador.
  int avatarColorIndexDe(String uid) => jugador(uid).avatarColorIndex;

  /// Duración de la fase oral en curso: `tiempo_debate_seg` en `debate` y
  /// [segundosCareo] en el careo de Señalados (`discusion`).
  int get duracionFaseOralSeg =>
      faseActual == FaseJuego.discusion ? segundosCareo : tiempoDebateSeg;

  /// `duracion - floor((ahora - tiempo_inicio_fase) / 1000)`.
  /// Aplica a las dos fases orales: `debate` y `discusion`.
  int segundosRestantes([int? ahoraMs]) {
    final duracion = duracionFaseOralSeg;
    if (faseActual != FaseJuego.debate && faseActual != FaseJuego.discusion) {
      return duracion;
    }
    final ahora = ahoraMs ?? DateTime.now().millisecondsSinceEpoch;
    final restante = duracion - ((ahora - tiempoInicioFase) ~/ 1000);
    return restante.clamp(0, duracion);
  }

  /// Careo: ¿el jugador local ya pulsó *Listo para revelar*?
  bool get localListo => rondaEnCurso.listos.contains(uidLocal);

  /// Candidatos que el jugador local puede señalar (todos menos él mismo).
  List<String> get candidatosSenalables =>
      jugadores.map((j) => j.uid).where((uid) => uid != uidLocal).toList();

  // ---------------------------------------------------------------------------
  // Transiciones de la FSM (en producción, solo las escribe el anfitrión)
  // ---------------------------------------------------------------------------

  /// lobby -> primera fase de la ronda 1 (tras el batch a `/rondas`).
  void iniciarPartida() {
    if (faseActual != 'lobby') return;
    rondaActual = 1;
    _entrarARonda();
  }

  /// roles -> debate. Registra `tiempo_inicio_fase`.
  void iniciarDebate() {
    if (esRondaSenalados || faseActual != FaseJuego.roles) return;
    _cambiarFase(FaseJuego.debate);
    _programarCierreOral(cerrarDebate);
    _notificar();
  }

  /// debate -> votacion.
  void cerrarDebate() {
    if (esRondaSenalados || faseActual != FaseJuego.debate) return;
    _timerFase?.cancel();
    _cambiarFase(FaseJuego.votacion);
    _programarVotosBots();
    _notificar();
  }

  /// Voto ciego del público en Debate Absurdo: escribe solo `/votos/{uidLocal}`.
  void votar(String uidElegido) {
    final ronda = rondaEnCurso;
    if (esRondaSenalados || faseActual != FaseJuego.votacion) return;
    if (rolLocal != RolJugador.publico) return;
    if (ronda.votos.containsKey(uidLocal)) return;
    if (uidElegido != ronda.defensorId && uidElegido != ronda.detractorId) {
      return;
    }
    ronda.votos[uidLocal] = uidElegido;
    _notificar();
    _verificarVotacionCompleta();
  }

  /// Voto ciego en Señalados: cualquier jugador excepto uno mismo.
  void votarSenalado(String uidElegido) {
    final ronda = rondaEnCurso;
    if (!esRondaSenalados || faseActual != FaseJuego.votacion) return;
    if (ronda.votos.containsKey(uidLocal)) return;
    if (!candidatosSenalables.contains(uidElegido)) return;
    ronda.votos[uidLocal] = uidElegido;
    _notificar();
    _verificarVotacionCompleta();
  }

  /// Careo de Señalados: el jugador local confirma que está listo para
  /// revelar (escribe solo `/rondas/{n}/listos/{uid_propio}`). Cuando toda la
  /// mesa está lista, se revela sin esperar al reloj.
  void marcarListo() {
    if (!esRondaSenalados || faseActual != FaseJuego.discusion) return;
    rondaEnCurso.listos.add(uidLocal);
    _notificar();
    _verificarConsenso();
  }

  /// Solo mock: simula que el resto de la mesa pulsa *Listo*.
  void simularListosRestantes() {
    if (!esRondaSenalados || faseActual != FaseJuego.discusion) return;
    rondaEnCurso.listos.addAll(jugadores.map((j) => j.uid));
    _notificar();
    _verificarConsenso();
  }

  void _verificarConsenso() {
    if (rondaEnCurso.listos.length >= jugadores.length) cerrarDiscusion();
  }

  /// discusion -> resultados (Señalados): consenso *Listo* o reloj a 0 s.
  void cerrarDiscusion() {
    if (!esRondaSenalados || faseActual != FaseJuego.discusion) return;
    _timerFase?.cancel();
    _cambiarFase(FaseJuego.resultados);
    _notificar();
  }

  /// resultados -> primera fase de la ronda + 1, o -> diagnostico tras la 5.
  void siguienteRonda() {
    if (faseActual != FaseJuego.resultados) return;
    if (rondaActual >= totalRondas) {
      _cambiarFase(FaseJuego.diagnostico);
      _notificar();
      return;
    }
    rondaActual++;
    _entrarARonda();
  }

  /// Cierre anticipado (habilitado para el anfitrión en las rondas 3 y 4).
  bool get puedeTerminarAnticipado =>
      esHostLocal && rondaActual >= 3 && rondaActual < totalRondas;

  void terminarPartida() {
    _cancelarTimers();
    _cambiarFase(FaseJuego.diagnostico);
    _notificar();
  }

  // ---------------------------------------------------------------------------
  // Simulación interna
  // ---------------------------------------------------------------------------

  void _entrarARonda() {
    _cancelarTimers();
    modoRondaActual = rondaEnCurso.modo;
    if (esRondaSenalados) {
      // Señalados empieza directo en el voto ciego (antes de hablar).
      _cambiarFase(FaseJuego.votacion);
      _programarVotosBots();
    } else {
      _cambiarFase(FaseJuego.roles);
    }
    _notificar();
  }

  void _cambiarFase(String fase) {
    faseActual = fase;
    tiempoInicioFase = DateTime.now().millisecondsSinceEpoch;
  }

  /// Fases orales: el anfitrión cierra solo al agotarse el tiempo, con una
  /// gracia para que todos los dispositivos lleguen a 0 y vibren (1.5 s en el
  /// debate; 0.5 s en el careo, que es corto y debe sentirse inmediato).
  void _programarCierreOral(VoidCallback cerrar) {
    _timerFase?.cancel();
    final bool careo = faseActual == FaseJuego.discusion;
    _timerFase = Timer(
      Duration(seconds: duracionFaseOralSeg, milliseconds: careo ? 500 : 1500),
      cerrar,
    );
  }

  /// Plan de modos: un solo modo activo → 5 rondas de ese modo; ambos →
  /// alternancia empezando por debate (3 debate + 2 Señalados).
  List<String> _planDeModos() {
    final debate = modosActivos.contains(ModoJuego.debateAbsurdo);
    final senalados = modosActivos.contains(ModoJuego.senalados);
    return List.generate(totalRondas, (i) {
      if (debate && senalados) {
        return i.isEven ? ModoJuego.debateAbsurdo : ModoJuego.senalados;
      }
      return senalados ? ModoJuego.senalados : ModoJuego.debateAbsurdo;
    });
  }

  List<T> _priorizarCategorias<T>(List<T> pool, String Function(T) cat) {
    final elegidos = pool.where((d) => categorias.contains(cat(d)));
    final resto = pool.where((d) => !categorias.contains(cat(d)));
    return [...elegidos, ...resto];
  }

  void _precargarRondas() {
    final dilemasDebate = _priorizarCategorias(_poolDebate, (d) => d.categoria);
    final dilemasSenalados = _priorizarCategorias(
      _poolSenalados,
      (d) => d.categoria,
    );
    final n = jugadores.length;
    var k = 0; // índice de ronda de debate
    var s = 0; // índice de ronda de Señalados

    final plan = _planDeModos();
    for (var r = 1; r <= totalRondas; r++) {
      if (plan[r - 1] == ModoJuego.senalados) {
        s++;
        final d = dilemasSenalados[(s - 1) % dilemasSenalados.length];
        // Primer comentador: recorre la mesa hacia atrás desde el último en
        // entrar, sin repetir mientras haya jugadores disponibles.
        final comentador = jugadores[(n - s % n) % n].uid;
        rondas[r] = MockRonda(
          numero: r,
          modo: ModoJuego.senalados,
          categoria: d.categoria,
          dilema: d.pregunta,
          posturaA: null,
          posturaB: null,
          primerOradorId: null,
          primerComentadorId: comentador,
          roles: {for (final j in jugadores) j.uid: RolJugador.participante},
        );
      } else {
        k++;
        final d = dilemasDebate[(k - 1) % dilemasDebate.length];
        // Rotación por ronda de debate: el defensor avanza un lugar y el
        // detractor es el defensor anterior. El anfitrión (índice 0) vive los
        // tres roles en sus tres primeras rondas de debate.
        final defensor = jugadores[(k - 1) % n].uid;
        final detractor = jugadores[(k - 2 + n) % n].uid;
        rondas[r] = MockRonda(
          numero: r,
          modo: ModoJuego.debateAbsurdo,
          categoria: d.categoria,
          dilema: d.dilema,
          posturaA: d.posturaA,
          posturaB: d.posturaB,
          primerOradorId: k.isOdd ? defensor : detractor,
          primerComentadorId: null,
          roles: {
            for (final j in jugadores)
              j.uid: j.uid == defensor
                  ? RolJugador.defensor
                  : j.uid == detractor
                  ? RolJugador.detractor
                  : RolJugador.publico,
          },
        );
      }
    }
    for (final j in jugadores) {
      victorias[j.uid] = 0;
      senalamientos[j.uid] = 0;
    }
    modoRondaActual = rondas[1]!.modo;
  }

  void _programarVotosBots() {
    final ronda = rondaEnCurso;
    for (final uid in ronda.votantesIds) {
      if (uid == uidLocal) continue;
      final opciones = ronda.esSenalados
          ? jugadores.map((j) => j.uid).where((o) => o != uid).toList()
          : [ronda.defensorId, ronda.detractorId];
      final retraso = Duration(milliseconds: 900 + _random.nextInt(2200));
      _timersBots.add(
        Timer(retraso, () {
          if (_disposed || faseActual != FaseJuego.votacion) return;
          if (rondaEnCurso != ronda) return;
          ronda.votos[uid] = opciones[_random.nextInt(opciones.length)];
          _notificar();
          _verificarVotacionCompleta();
        }),
      );
    }
    _verificarVotacionCompleta();
  }

  void _verificarVotacionCompleta() {
    final ronda = rondaEnCurso;
    if (faseActual != FaseJuego.votacion) return;
    if (ronda.votos.length < ronda.votantesIds.length) return;

    final candidatos = ronda.esSenalados
        ? jugadores.map((j) => j.uid).toList()
        : [ronda.defensorId, ronda.detractorId];
    final conteo = <String, int>{for (final c in candidatos) c: 0};
    for (final voto in ronda.votos.values) {
      conteo[voto] = (conteo[voto] ?? 0) + 1;
    }

    final parcial = MockResultadoRonda(
      ganadorId: null,
      conteo: conteo,
      veredictoIa: '',
    );
    final top = parcial.masVotadosIds;
    final String? ganador = top.length == 1 ? top.first : null;

    if (ronda.esSenalados) {
      // Señalamiento: +1 a cada jugador con el conteo máximo (incluye empates).
      for (final uid in top) {
        senalamientos[uid] = (senalamientos[uid] ?? 0) + 1;
      }
    } else if (ganador != null) {
      victorias[ganador] = (victorias[ganador] ?? 0) + 1;
    }

    ronda.resultado = MockResultadoRonda(
      ganadorId: ganador,
      conteo: conteo,
      veredictoIa: ronda.esSenalados
          ? _veredictoSenaladosMock(ronda, top, conteo)
          : _veredictoDebateMock(ronda, ganador, conteo),
    );

    if (ronda.esSenalados) {
      // Careo sin spoiler (13 s): el resultado ya está calculado pero no se
      // muestra hasta `resultados`.
      _cambiarFase(FaseJuego.discusion);
      _programarCierreOral(cerrarDiscusion);
    } else {
      _cambiarFase(FaseJuego.resultados);
    }
    _notificar();
  }

  /// Sustituto local del Prompt 2 para Debate Absurdo.
  String _veredictoDebateMock(
    MockRonda ronda,
    String? ganador,
    Map<String, int> conteo,
  ) {
    if (ganador == null) {
      const empates = [
        'Empate perfecto. El público prefirió no comprometerse, igual que en sus relaciones.',
        'Nadie ganó. El jurado votó con la firmeza de un flan en plena licuadora.',
      ];
      return empates[ronda.numero % empates.length];
    }
    final perdedor = ganador == ronda.defensorId
        ? ronda.detractorId
        : ronda.defensorId;
    final g = aliasDe(ganador);
    final p = aliasDe(perdedor);
    final plantillas = [
      '$g convenció a la mesa de algo indefendible. $p sigue buscando el argumento que dejó en el estacionamiento.',
      '$g ganó ${conteo[ganador]} a ${conteo[perdedor]}. A $p le faltó convicción y le sobró sentido común.',
      'El público le compró el cuento a $g. $p acaba de descubrir que tener razón no sirve de nada.',
    ];
    return plantillas[ronda.numero % plantillas.length];
  }

  /// Sustituto local del Prompt 2 para Señalados.
  String _veredictoSenaladosMock(
    MockRonda ronda,
    List<String> top,
    Map<String, int> conteo,
  ) {
    if (top.length != 1) {
      final nombres = top.map(aliasDe).join(' y ');
      return 'La mesa no se puso de acuerdo ni para traicionar: empate entre $nombres. Todos culpables, nadie responsable.';
    }
    final s = aliasDe(top.first);
    final votos = conteo[top.first] ?? 0;
    final plantillas = [
      '$s fue entregado sin juicio previo. $votos amigos acaban de confesar lo que realmente piensan.',
      'Con $votos votos, la mesa ya tenía la respuesta antes de leer la pregunta: $s.',
    ];
    return plantillas[ronda.numero % plantillas.length];
  }

  void _cancelarTimers() {
    _timerFase?.cancel();
    for (final t in _timersBots) {
      t.cancel();
    }
    _timersBots.clear();
  }

  void _notificar() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _cancelarTimers();
    super.dispose();
  }

  static const List<_DilemaDebate> _poolDebate = [
    _DilemaDebate(
      'Mal Menor',
      'Colarte en la fila del metro porque vas tarde a una entrevista de trabajo.',
      'Tu futuro laboral vale más que cuarenta segundos de la gente de la fila: colarse es justo.',
      'Todos van tarde a algo: si te cuelas, eres exactamente el problema de esta ciudad.',
    ),
    _DilemaDebate(
      'Doble Moral',
      'Quedarte con el cambio de más que te dio el cajero de una cadena gigante.',
      'Esa cadena te cobra de más todo el año: ese cambio es apenas una devolución.',
      'El cajero lo paga de su sueldo: quedártelo es robarle a alguien igual de apretado que tú.',
    ),
    _DilemaDebate(
      'Vínculos Líquidos',
      'Terminar una relación de tres años con un mensaje de texto.',
      'Un mensaje es honesto y directo: ahorra lágrimas en público y escenas incómodas para ambos.',
      'Tres años merecen una conversación cara a cara: terminar por chat es cobardía con emojis.',
    ),
    _DilemaDebate(
      'Tribunal Digital',
      'Revisar el celular de tu pareja mientras duerme "solo para estar tranquilo".',
      'Si no hay nada que esconder, no hay daño: revisar es prevención emocional.',
      'Revisar es traición disfrazada de amor: la desconfianza ya rompió la relación.',
    ),
    _DilemaDebate(
      'Coartadas Perfectas',
      'Tu mejor amigo te pide que le mientas a su pareja para cubrir una noche que no quiere explicar.',
      'Cubrirlo es lealtad pura: la amistad va primero y lo que pasó esa noche no es asunto tuyo.',
      'Cubrirlo te vuelve cómplice: si su pareja pregunta, decir la verdad es lo único decente.',
    ),
    _DilemaDebate(
      'Caos Cotidiano',
      'Que los perros puedan votar en las elecciones municipales.',
      'Los perros son leales, honestos y no aceptan sobornos: votarían mejor que media ciudad.',
      'Un perro vota por quien le dé una salchicha: sería igual que ahora, pero con más pelo.',
    ),
  ];

  static const List<_DilemaSenalados> _poolSenalados = [
    _DilemaSenalados(
      'Mal Menor',
      '¿Quién de esta mesa sacrificaría a un amigo para salvar a cinco desconocidos… y dormiría tranquilo esa noche?',
    ),
    _DilemaSenalados(
      'Doble Moral',
      '¿Quién exige puntualidad a todo el mundo pero siempre llega veinte minutos tarde con una excusa?',
    ),
    _DilemaSenalados(
      'Vínculos Líquidos',
      '¿Quién terminaría una relación por mensaje y subiría una historia esa misma noche?',
    ),
    _DilemaSenalados(
      'Tribunal Digital',
      '¿Quién de esta mesa vendería los datos privados de sus amigos por un 15% de descuento en una app de comida?',
    ),
    _DilemaSenalados(
      'Coartadas Perfectas',
      '¿Quién tiene siempre una excusa perfectamente ensayada para no ayudar en una mudanza?',
    ),
    _DilemaSenalados(
      'Caos Cotidiano',
      '¿Quién duraría menos de un día en un apocalipsis zombi por detenerse a grabar historias?',
    ),
  ];
}
