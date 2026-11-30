import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../services/llm_game_master_service.dart';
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
///
/// `modo`, roles y turnos se planifican al crear la partida; `categoria`,
/// `dilema` y posturas los rellena el Game Master al preparar la ronda
/// (ver [dilemaListo]).
class MockRonda {
  final int numero;
  final String modo;
  String categoria;
  String dilema;
  String? posturaA;
  String? posturaB;
  final String? primerOradorId;
  final String? primerComentadorId;
  final Map<String, String> roles;
  final Map<String, String> votos = {};

  /// Señalados: jugadores que pulsaron *Listo para revelar* durante el careo
  /// (espejo de `/rondas/{n}/listos/{uid} = true`).
  final Set<String> listos = {};
  MockResultadoRonda? resultado;

  /// `true` cuando `dilema` (y las posturas, en debate) ya llegaron del
  /// Game Master.
  bool dilemaListo = false;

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

/// Controlador simulado de la partida activa (Grupos 2 y 3).
///
/// Sus campos replican los nodos `estado`, `rondas` y las métricas de
/// `jugadores` del esquema de Firebase: es la pieza a sustituir por
/// `firebase_room_service.dart` + `llm_game_master_service.dart`. Simula:
/// - la planificación de las 5 rondas (modos alternos, roles y turnos),
/// - el reloj por marca de tiempo (`tiempo_inicio_fase`),
/// - los votos ciegos de los bots.
///
/// El contenido lo genera [LlmGameMasterService]: el dilema de cada ronda
/// (Prompt 1) al entrar en ella, con precarga de la siguiente mientras se
/// muestran los resultados, y el veredicto (Prompt 2) al cerrar la votación.
/// Mientras responde la API, [cargandoIa] es `true` y `RoomStateRouter`
/// muestra `CargaGameMasterScreen`. Sin API keys el servicio responde de forma
/// síncrona desde su banco local y no hay pantalla de carga.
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
  final LlmGameMasterService _gameMaster;
  final bool _gameMasterPropio;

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

  // --- Game Master ---
  String? _mensajeCarga;
  final Map<int, Future<void>> _preparando = {};
  Future<void>? _veredictoPendiente;

  /// Se incrementa al terminar la partida: invalida respuestas en vuelo.
  int _epoca = 0;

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
    LlmGameMasterService? gameMaster,
  }) : _random = random ?? Random(),
       _gameMaster = gameMaster ?? LlmGameMasterService(random: random),
       _gameMasterPropio = gameMaster == null {
    _planificarRondas();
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

  /// `true` mientras se espera al Game Master (dilema o veredicto).
  bool get cargandoIa => _mensajeCarga != null;

  /// Texto de la pantalla de carga (solo cuando [cargandoIa]).
  String? get mensajeCarga => _mensajeCarga;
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

  /// lobby -> primera fase de la ronda 1 (cuando llega su dilema).
  void iniciarPartida() {
    if (faseActual != 'lobby' || cargandoIa) return;
    rondaActual = 1;
    _esperarGameMaster(
      _prepararRonda(1),
      'EL GAME MASTER PREPARA LA RONDA 1...',
      _entrarARonda,
    );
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
  /// Si el veredicto pedido al cerrar la votación aún no llega, se espera
  /// con la pantalla de carga.
  void cerrarDiscusion() {
    if (!esRondaSenalados || faseActual != FaseJuego.discusion) return;
    if (cargandoIa) return;
    _timerFase?.cancel();
    final pendiente = _veredictoPendiente ?? SynchronousFuture<void>(null);
    _veredictoPendiente = null;
    _esperarGameMaster(pendiente, 'EL JURADO DELIBERA...', _mostrarResultados);
  }

  /// resultados -> primera fase de la ronda + 1, o -> diagnostico tras la 5.
  void siguienteRonda() {
    if (faseActual != FaseJuego.resultados || cargandoIa) return;
    if (rondaActual >= totalRondas) {
      _cambiarFase(FaseJuego.diagnostico);
      _notificar();
      return;
    }
    final siguiente = rondaActual + 1;
    _esperarGameMaster(
      _prepararRonda(siguiente),
      'EL GAME MASTER PREPARA LA RONDA $siguiente...',
      () {
        rondaActual = siguiente;
        _entrarARonda();
      },
    );
  }

  /// Cierre anticipado (habilitado para el anfitrión en las rondas 3 y 4).
  bool get puedeTerminarAnticipado =>
      esHostLocal && rondaActual >= 3 && rondaActual < totalRondas;

  void terminarPartida() {
    _epoca++;
    _mensajeCarga = null;
    _veredictoPendiente = null;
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

  /// Categoría de la ronda [numero]: recorre en ciclo las elegidas por el
  /// anfitrión (el Game Master puede ajustarla si su banco local se agota).
  String _categoriaDeRonda(int numero) =>
      categorias.isEmpty ? '' : categorias[(numero - 1) % categorias.length];

  /// Plan de las 5 rondas: modo, roles y turnos (deterministas, ver docs/02
  /// §3.3). El dilema y las posturas llegan después con [_prepararRonda].
  void _planificarRondas() {
    final n = jugadores.length;
    var k = 0; // índice de ronda de debate
    var s = 0; // índice de ronda de Señalados

    final plan = _planDeModos();
    for (var r = 1; r <= totalRondas; r++) {
      if (plan[r - 1] == ModoJuego.senalados) {
        s++;
        // Primer comentador: recorre la mesa hacia atrás desde el último en
        // entrar, sin repetir mientras haya jugadores disponibles.
        final comentador = jugadores[(n - s % n) % n].uid;
        rondas[r] = MockRonda(
          numero: r,
          modo: ModoJuego.senalados,
          categoria: _categoriaDeRonda(r),
          dilema: '',
          posturaA: null,
          posturaB: null,
          primerOradorId: null,
          primerComentadorId: comentador,
          roles: {for (final j in jugadores) j.uid: RolJugador.participante},
        );
      } else {
        k++;
        // Rotación por ronda de debate: el defensor avanza un lugar y el
        // detractor es el defensor anterior. El anfitrión (índice 0) vive los
        // tres roles en sus tres primeras rondas de debate.
        final defensor = jugadores[(k - 1) % n].uid;
        final detractor = jugadores[(k - 2 + n) % n].uid;
        rondas[r] = MockRonda(
          numero: r,
          modo: ModoJuego.debateAbsurdo,
          categoria: _categoriaDeRonda(r),
          dilema: '',
          posturaA: null,
          posturaB: null,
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

  // ---------------------------------------------------------------------------
  // Game Master (LlmGameMasterService)
  // ---------------------------------------------------------------------------

  /// Dilemas ya asignados, para que el Game Master no repita temas.
  List<String> get _historialDilemas => [
    for (var r = 1; r <= totalRondas; r++)
      if (rondas[r]!.dilemaListo) rondas[r]!.dilema,
  ];

  /// Pide al Game Master el dilema de la ronda [numero] (Prompt 1). Es
  /// idempotente: reutiliza la petición en curso o ya resuelta.
  Future<void> _prepararRonda(int numero) {
    final ronda = rondas[numero];
    if (ronda == null || ronda.dilemaListo) {
      return SynchronousFuture<void>(null);
    }
    return _preparando[numero] ??= _gameMaster
        .generarRonda(
          modo: ronda.modo,
          categorias: ronda.categoria.isEmpty ? categorias : [ronda.categoria],
          historialDilemas: _historialDilemas,
        )
        .then((r) {
          ronda.categoria = r.categoria;
          ronda.dilema = r.dilema;
          if (!ronda.esSenalados) {
            ronda.posturaA = r.posturaDefensor;
            ronda.posturaB = r.posturaDetractor;
          }
          ronda.dilemaListo = true;
        });
  }

  /// Pide el veredicto (Prompt 2) y lo guarda en `ronda.resultado`.
  Future<void> _pedirVeredicto(
    MockRonda ronda,
    List<String> masVotados,
    Map<String, int> conteo,
  ) {
    return _gameMaster
        .generarVeredictoRonda(
          modo: ronda.modo,
          dilema: ronda.dilema,
          ganadorAlias: masVotados.isEmpty
              ? 'nadie'
              : masVotados.map(aliasDe).join(' y '),
          conteoVotos: {
            for (final e in conteo.entries) aliasDe(e.key): e.value,
          },
        )
        .then((texto) {
          final previo = ronda.resultado!;
          ronda.resultado = MockResultadoRonda(
            ganadorId: previo.ganadorId,
            conteo: previo.conteo,
            veredictoIa: texto,
          );
        });
  }

  /// Ejecuta [continuar] cuando [tarea] termina. Si no terminó de forma
  /// síncrona, activa [cargandoIa] con [mensaje] mientras tanto. Un fallo
  /// (el servicio no debería lanzar) se registra y no bloquea la partida.
  void _esperarGameMaster(
    Future<void> tarea,
    String mensaje,
    VoidCallback continuar,
  ) {
    final epoca = _epoca;
    var terminada = false;
    void fin() {
      terminada = true;
      if (_disposed || epoca != _epoca) return;
      _mensajeCarga = null;
      continuar();
      _notificar();
    }

    tarea.then(
      (_) => fin(),
      onError: (Object e) {
        debugPrint('[MockPartidaController] Game Master: $e');
        fin();
      },
    );
    if (!terminada) {
      _mensajeCarga = mensaje;
      _notificar();
    }
  }

  /// -> resultados, y precarga en segundo plano el dilema de la siguiente
  /// ronda para que el salto no espere a la API.
  void _mostrarResultados() {
    _cambiarFase(FaseJuego.resultados);
    if (rondaActual < totalRondas) unawaited(_prepararRonda(rondaActual + 1));
    _notificar();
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
    if (ronda.resultado != null) return; // ya cerrada; esperando veredicto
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
      veredictoIa: '',
    );
    final veredicto = _pedirVeredicto(ronda, top, conteo);

    if (ronda.esSenalados) {
      // Careo sin spoiler (13 s): el resultado ya está calculado pero no se
      // muestra hasta `resultados`. El veredicto se genera mientras tanto.
      _veredictoPendiente = veredicto;
      _cambiarFase(FaseJuego.discusion);
      _programarCierreOral(cerrarDiscusion);
      _notificar();
    } else {
      _esperarGameMaster(
        veredicto,
        'EL JURADO DELIBERA...',
        _mostrarResultados,
      );
    }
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
    if (_gameMasterPropio) _gameMaster.cerrar();
    super.dispose();
  }
}
