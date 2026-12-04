import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../../services/llm_game_master_service.dart';
import '../../diagnosis/data/mock_diagnosis_controller.dart';
import '../../lobby/data/mock_lobby_controller.dart' show MockPlayer;

/// Valores de `/salas/{pin}/estado/modo_ronda_actual` y `/rondas/{n}/modo`.
class ModoJuego {
  ModoJuego._();

  static const String debateAbsurdo = 'debate_absurdo';
  static const String senalados = 'senalados';
}

/// Fases de la FSM (ver docs/02, sección 3).
///
/// La pantalla se elige con el par (`modo_ronda_actual`, fase):
/// - `debate_absurdo`: roles → debate → votacion → resultados_ronda
/// - `senalados`:      votacion → careo → resultados_ronda
///
/// En Firebase, `roles` y `debate` se guardan juntos como
/// `fase_actual = "ronda_activa"`, distinguidos por `estado/debate_iniciado`;
/// el resto coincide literalmente con `fase_actual`.
class FaseJuego {
  FaseJuego._();

  static const String lobby = 'lobby';
  static const String roles = 'roles';
  static const String debate = 'debate';
  static const String votacion = 'votacion';
  static const String discusion = 'careo';
  static const String resultados = 'resultados_ronda';
  static const String diagnostico = 'diagnostico_final';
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

  /// Auditoría del Prompt 2 (`/rondas/{n}/resultado/meta_llm`).
  final MetaLlm? metaLlm;

  const MockResultadoRonda({
    required this.ganadorId,
    required this.conteo,
    required this.veredictoIa,
    this.metaLlm,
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

  /// Auditoría del Prompt 1 que generó el dilema (`/rondas/{n}/meta_llm`).
  MetaLlm? metaLlm;

  /// Bandos del debate en orden de plan (`/rondas/{n}/defensor_ids` y
  /// `detractor_ids`): 1 jugador por bando en 1 vs. 1 y 2 en 2 vs. 2. Vacíos
  /// si la ronda llegó sin ellos (se derivan de [roles]).
  final List<String> _defensorIds;
  final List<String> _detractorIds;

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
    List<String> defensorIds = const [],
    List<String> detractorIds = const [],
  }) : _defensorIds = List.unmodifiable(defensorIds),
       _detractorIds = List.unmodifiable(detractorIds);

  bool get esSenalados => modo == ModoJuego.senalados;

  List<String> _conRol(String rol) => [
    for (final e in roles.entries)
      if (e.value == rol) e.key,
  ];

  /// Integrantes del bando Defensor (el primero es [defensorId]).
  List<String> get defensorIds =>
      _defensorIds.isNotEmpty ? _defensorIds : _conRol(RolJugador.defensor);

  /// Integrantes del bando Detractor (el primero es [detractorId]).
  List<String> get detractorIds =>
      _detractorIds.isNotEmpty ? _detractorIds : _conRol(RolJugador.detractor);

  /// Primer defensor: representa a su bando en votos, conteo y `ganador_id`.
  String get defensorId => defensorIds.first;

  /// Primer detractor: representa a su bando en votos, conteo y `ganador_id`.
  String get detractorId => detractorIds.first;

  /// `true` si algún bando tiene 2 integrantes.
  bool get esDosVsDos => defensorIds.length > 1 || detractorIds.length > 1;

  /// Todos los debatientes de ambos bandos.
  List<String> get debatientesIds => [...defensorIds, ...detractorIds];

  /// Integrantes del bando representado por [representanteId]
  /// ([defensorId] o [detractorId]).
  List<String> equipoDe(String representanteId) {
    if (representanteId == defensorId) return defensorIds;
    if (representanteId == detractorId) return detractorIds;
    return [representanteId];
  }

  /// Representante del bando de [uid], o `null` si no debate.
  String? bandoDe(String uid) {
    if (defensorIds.contains(uid)) return defensorId;
    if (detractorIds.contains(uid)) return detractorId;
    return null;
  }

  /// Compañero de bando de [uid] en 2 vs. 2 (`null` en 1 vs. 1 o si no
  /// debate).
  String? companeroDe(String uid) {
    final bando = bandoDe(uid);
    if (bando == null) return null;
    for (final otro in equipoDe(bando)) {
      if (otro != uid) return otro;
    }
    return null;
  }

  List<String> get publicoIds => roles.entries
      .where((e) => e.value == RolJugador.publico)
      .map((e) => e.key)
      .toList();

  /// Quiénes deben votar: el público en debate; todos en Señalados.
  List<String> get votantesIds =>
      esSenalados ? roles.keys.toList() : publicoIds;
}

/// Motor de la partida activa (Grupos 2 y 3): FSM, planificación de rondas,
/// resolución de votos y llamadas al Game Master.
///
/// Sus campos replican los nodos `estado`, `rondas` y las métricas de
/// `jugadores` del esquema de Firebase. Lo usan:
/// - [MockPartidaController]: un solo dispositivo con bots (pruebas y modo
///   sin conexión).
/// - `FirebasePartidaController`: en el anfitrión ejecuta esta misma FSM y
///   publica cada cambio en `/salas/{pin}`; en los invitados solo refleja la
///   sala y envía sus votos y *Listo*.
///
/// Gestiona:
/// - la planificación de las 5 rondas (modos alternos, roles y turnos),
/// - el reloj por marca de tiempo (`tiempo_inicio_fase`),
/// - los votos ciegos (de bots solo si [simularBots]).
///
/// El contenido lo genera [LlmGameMasterService]: el dilema de cada ronda
/// (Prompt 1) al entrar en ella, con precarga de la siguiente mientras se
/// muestran los resultados, y el veredicto (Prompt 2) al cerrar la votación.
/// Mientras responde la API, [cargandoIa] es `true` y `RoomStateRouter`
/// muestra `CargaGameMasterScreen`. Sin API keys el servicio responde de forma
/// síncrona desde su banco local y no hay pantalla de carga.
class PartidaController extends ChangeNotifier {
  static const int totalRondas = 5;

  /// Cupo de la sala (lo aplican `FirebaseRoomService` y el lobby simulado).
  static const int minJugadores = 3;
  static const int maxJugadores = 11;

  /// Desde este número de jugadores, Debate Absurdo se juega 2 vs. 2.
  static const int minJugadoresDosVsDos = 7;

  /// Integrantes por bando en Debate Absurdo con [n] jugadores: 1 (3–6) o
  /// 2 (7–11).
  static int debatientesPorBando(int n) => n >= minJugadoresDosVsDos ? 2 : 1;

  /// Duración del careo de Señalados (fase `discusion`), en segundos.
  static const int segundosCareo = 13;

  final String pin;
  final String nombreSala;

  /// Jugadores en orden de entrada a la sala (el anfitrión primero). En los
  /// invitados de Firebase se actualiza con cada instantánea.
  List<MockPlayer> jugadores;
  final List<String> categorias;
  final Set<String> modosActivos;
  final int tiempoDebateSeg;

  /// UID del dispositivo local (en el mock, siempre el anfitrión).
  final String uidLocal;
  final String hostId;

  /// `true` solo en [MockPartidaController]: el resto de la mesa son bots.
  final bool simularBots;

  final Random _random;
  final LlmGameMasterService _gameMaster;
  final bool _gameMasterPropio;

  /// Diferencia reloj del servidor − reloj local (ms). La ajusta
  /// `FirebasePartidaController` con `/.info/serverTimeOffset` para que todos
  /// los dispositivos calculen igual el tiempo restante.
  int offsetServidorMs = 0;

  final StreamController<void> _cambios = StreamController<void>.broadcast();

  // --- Espejo de /salas/{pin}/estado ---
  String faseActual = FaseJuego.lobby;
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

  PartidaController({
    required this.pin,
    required this.nombreSala,
    required this.jugadores,
    required this.categorias,
    required this.modosActivos,
    required this.tiempoDebateSeg,
    required this.uidLocal,
    required this.hostId,
    this.simularBots = false,
    Random? random,
    LlmGameMasterService? gameMaster,
  }) : _random = random ?? Random(),
       _gameMaster = gameMaster ?? LlmGameMasterService(random: random),
       _gameMasterPropio = gameMaster == null {
    _planificarRondas();
  }

  // ---------------------------------------------------------------------------
  // Lectura
  // ---------------------------------------------------------------------------

  bool get esHostLocal => uidLocal == hostId;

  /// `true` en el modo de un solo dispositivo: muestra los controles de
  /// simulación (p. ej. *Simular listos restantes*).
  bool get esSimulacion => simularBots;

  /// `false` mientras un invitado aún no recibe el estado completo de la
  /// sala: `RoomStateRouter` muestra la pantalla de carga.
  bool get sincronizado => true;

  /// `true` si la sala desapareció (el anfitrión la cerró o se desconectó).
  bool get salaCerrada => false;

  /// Se emite en cada cambio de estado (lo escucha el `StreamBuilder` de
  /// `RoomStateRouter`).
  Stream<void> get cambios => _cambios.stream;

  /// Hora actual corregida con el reloj del servidor (ms Unix).
  int get ahoraMs => DateTime.now().millisecondsSinceEpoch + offsetServidorMs;

  /// Game Master de la partida (solo lo usa el anfitrión).
  @protected
  LlmGameMasterService get gameMaster => _gameMaster;

  /// `false` si el jugador salió de la sala a mitad de partida: deja de
  /// contar para cerrar votaciones y consensos.
  bool estaPresente(String uid) => true;

  /// `true` mientras se espera al Game Master (dilema o veredicto).
  bool get cargandoIa => _mensajeCarga != null;

  /// Texto de la pantalla de carga (solo cuando [cargandoIa]).
  String? get mensajeCarga => _mensajeCarga;

  /// Invitados de Firebase: reflejan `estado/cargando_ia` del anfitrión.
  @protected
  set mensajeCarga(String? valor) => _mensajeCarga = valor;
  MockRonda get rondaEnCurso => rondas[rondaActual]!;
  bool get esRondaSenalados => rondaEnCurso.esSenalados;
  String get rolLocal => rondaEnCurso.roles[uidLocal] ?? RolJugador.publico;

  MockPlayer jugador(String uid) => jugadores.firstWhere(
    (j) => j.uid == uid,
    orElse: () => MockPlayer(
      uid: uid,
      alias: 'Jugador',
      esHost: false,
      avatarColorIndex: 0,
    ),
  );
  String aliasDe(String uid) => jugador(uid).alias;

  /// Alias de todo el bando representado por [representanteId], unidos con
  /// " y " (un solo alias en 1 vs. 1).
  String aliasBando(String representanteId) =>
      rondaEnCurso.equipoDe(representanteId).map(aliasDe).join(' y ');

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
    final ahora = ahoraMs ?? this.ahoraMs;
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
    if (faseActual != FaseJuego.lobby || cargandoIa) return;
    rondaActual = 1;
    esperarGameMaster(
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
    // El voto es por bando: se guarda el uid de su representante.
    final bando = ronda.bandoDe(uidElegido);
    if (bando == null) return;
    registrarVotoPropio(bando);
  }

  /// Voto ciego en Señalados: cualquier jugador excepto uno mismo.
  void votarSenalado(String uidElegido) {
    final ronda = rondaEnCurso;
    if (!esRondaSenalados || faseActual != FaseJuego.votacion) return;
    if (ronda.votos.containsKey(uidLocal)) return;
    if (!candidatosSenalables.contains(uidElegido)) return;
    registrarVotoPropio(uidElegido);
  }

  /// Guarda el voto (ya validado) del jugador local. Un invitado de Firebase
  /// lo sobrescribe para escribir solo `/rondas/{n}/votos/{uid_propio}`.
  @protected
  void registrarVotoPropio(String uidElegido) {
    rondaEnCurso.votos[uidLocal] = uidElegido;
    _notificar();
    verificarVotacionCompleta();
  }

  /// Careo de Señalados: el jugador local confirma que está listo para
  /// revelar (escribe solo `/rondas/{n}/listos/{uid_propio}`). Cuando toda la
  /// mesa está lista, se revela sin esperar al reloj.
  void marcarListo() {
    if (!esRondaSenalados || faseActual != FaseJuego.discusion) return;
    if (localListo) return;
    registrarListoPropio();
  }

  /// Marca *Listo* para el jugador local (ya validado). Un invitado de
  /// Firebase lo sobrescribe para escribir solo `/rondas/{n}/listos/{uid}`.
  @protected
  void registrarListoPropio() {
    rondaEnCurso.listos.add(uidLocal);
    _notificar();
    verificarConsenso();
  }

  /// Solo mock: simula que el resto de la mesa pulsa *Listo*.
  void simularListosRestantes() {
    if (!esSimulacion) return;
    if (!esRondaSenalados || faseActual != FaseJuego.discusion) return;
    rondaEnCurso.listos.addAll(jugadores.map((j) => j.uid));
    _notificar();
    verificarConsenso();
  }

  /// Cierra el careo cuando todos los jugadores presentes pulsaron *Listo*.
  @protected
  void verificarConsenso() {
    final listos = rondaEnCurso.listos;
    final todos = jugadores
        .where((j) => estaPresente(j.uid))
        .every((j) => listos.contains(j.uid));
    if (todos) cerrarDiscusion();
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
    esperarGameMaster(pendiente, 'EL JURADO DELIBERA...', _mostrarResultados);
  }

  /// resultados -> primera fase de la ronda + 1, o -> diagnostico tras la 5.
  void siguienteRonda() {
    if (faseActual != FaseJuego.resultados || cargandoIa) return;
    if (rondaActual >= totalRondas) {
      entrarADiagnostico();
      return;
    }
    final siguiente = rondaActual + 1;
    esperarGameMaster(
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
    entrarADiagnostico();
  }

  /// -> diagnostico_final. En Firebase, el anfitrión lo sobrescribe para
  /// generar y publicar antes el diagnóstico.
  @protected
  void entrarADiagnostico() {
    _cancelarTimers();
    _cambiarFase(FaseJuego.diagnostico);
    _notificar();
  }

  /// Controlador del diagnóstico final. En el modo local se calcula aquí;
  /// en Firebase se lee lo que publicó el anfitrión.
  MockDiagnosisController crearDiagnostico() =>
      MockDiagnosisController.desdePartida(this);

  /// Sale de la partida (en Firebase: el anfitrión elimina la sala; un
  /// invitado elimina solo su nodo).
  Future<void> abandonar() async {}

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
    tiempoInicioFase = ahoraMs;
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
        final bandos = _bandosDeDebate(k, n);
        final defensores = bandos.defensores;
        final detractores = bandos.detractores;
        rondas[r] = MockRonda(
          numero: r,
          modo: ModoJuego.debateAbsurdo,
          categoria: _categoriaDeRonda(r),
          dilema: '',
          posturaA: null,
          posturaB: null,
          primerOradorId: k.isOdd ? defensores.first : detractores.first,
          primerComentadorId: null,
          defensorIds: defensores,
          detractorIds: detractores,
          roles: {
            for (final j in jugadores)
              j.uid: defensores.contains(j.uid)
                  ? RolJugador.defensor
                  : detractores.contains(j.uid)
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

  /// Bandos de la [k]-ésima ronda de debate con [n] jugadores (ver docs/02
  /// §3.3).
  ///
  /// - 1 vs. 1 (3–6): el defensor avanza un lugar por ronda y el detractor es
  ///   el defensor anterior; el anfitrión (índice 0) vive los tres roles en
  ///   sus tres primeras rondas de debate.
  /// - 2 vs. 2 (7–11): bloques consecutivos de 4 jugadores que avanzan 4
  ///   lugares por ronda (defensores = 1.º y 2.º del bloque; detractores =
  ///   3.º y 4.º). Con 3 rondas de debate hay 12 cupos ≥ 11 jugadores: todos
  ///   debaten al menos una vez.
  ({List<String> defensores, List<String> detractores}) _bandosDeDebate(
    int k,
    int n,
  ) {
    String uid(int i) => jugadores[i % n].uid;
    if (debatientesPorBando(n) == 1) {
      return (defensores: [uid(k - 1)], detractores: [uid(k - 2 + n)]);
    }
    final base = (k - 1) * 4;
    return (
      defensores: [uid(base), uid(base + 1)],
      detractores: [uid(base + 2), uid(base + 3)],
    );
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
          ronda.metaLlm = r.meta;
          ronda.dilemaListo = true;
        });
  }

  /// Pide el veredicto (Prompt 2) y lo guarda en `ronda.resultado`.
  Future<void> _pedirVeredicto(
    MockRonda ronda,
    List<String> masVotados,
    Map<String, int> conteo,
  ) {
    // En debate cada clave es un bando: en 2 vs. 2 el veredicto recibe a la
    // pareja completa ("Ana y Luis"), no solo a su representante.
    String nombre(String uid) => ronda.esSenalados
        ? aliasDe(uid)
        : ronda.equipoDe(uid).map(aliasDe).join(' y ');
    return _gameMaster
        .generarVeredictoRonda(
          modo: ronda.modo,
          dilema: ronda.dilema,
          ganadorAlias: masVotados.isEmpty
              ? 'nadie'
              : masVotados.map(nombre).join(' y '),
          conteoVotos: {for (final e in conteo.entries) nombre(e.key): e.value},
        )
        .then((texto) {
          final previo = ronda.resultado!;
          ronda.resultado = MockResultadoRonda(
            ganadorId: previo.ganadorId,
            conteo: previo.conteo,
            veredictoIa: texto,
            metaLlm: _gameMaster.ultimaMetaVeredicto,
          );
        });
  }

  /// Ejecuta [continuar] cuando [tarea] termina. Si no terminó de forma
  /// síncrona, activa [cargandoIa] con [mensaje] mientras tanto. Un fallo
  /// (el servicio no debería lanzar) se registra y no bloquea la partida.
  @protected
  void esperarGameMaster(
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
        debugPrint('[PartidaController] Game Master: $e');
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
    for (final uid in simularBots ? ronda.votantesIds : const <String>[]) {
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
          verificarVotacionCompleta();
        }),
      );
    }
    verificarVotacionCompleta();
  }

  /// Cierra la votación cuando votaron todos los votantes presentes.
  @protected
  void verificarVotacionCompleta() {
    final ronda = rondaEnCurso;
    if (faseActual != FaseJuego.votacion) return;
    if (ronda.resultado != null) return; // ya cerrada; esperando veredicto
    final pendientes = ronda.votantesIds
        .where(estaPresente)
        .where((uid) => !ronda.votos.containsKey(uid));
    if (pendientes.isNotEmpty) return;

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
      // Gana el bando: +1 victoria a cada integrante (1 en 1 vs. 1, 2 en
      // 2 vs. 2).
      for (final uid in ronda.equipoDe(ganador)) {
        victorias[uid] = (victorias[uid] ?? 0) + 1;
      }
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
      esperarGameMaster(veredicto, 'EL JURADO DELIBERA...', _mostrarResultados);
    }
  }

  void _cancelarTimers() {
    _timerFase?.cancel();
    for (final t in _timersBots) {
      t.cancel();
    }
    _timersBots.clear();
  }

  void _notificar() => notificar();

  /// Notifica a la UI y llama a [alCambiar].
  @protected
  void notificar() {
    if (_disposed) return;
    notifyListeners();
    _cambios.add(null);
    alCambiar();
  }

  /// Gancho tras cada cambio de estado (el anfitrión de Firebase publica).
  @protected
  void alCambiar() {}

  /// Cancela los relojes de fase y de bots.
  @protected
  void cancelarTimers() => _cancelarTimers();

  @protected
  bool get disposed => _disposed;

  @override
  void dispose() {
    _disposed = true;
    _cancelarTimers();
    _cambios.close();
    if (_gameMasterPropio) _gameMaster.cerrar();
    super.dispose();
  }
}
