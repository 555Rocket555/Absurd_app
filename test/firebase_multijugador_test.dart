import 'dart:convert';
import 'dart:math';

import 'package:absurd_app/features/game_router/data/firebase_partida_controller.dart';
import 'package:absurd_app/features/game_router/data/partida_controller.dart';
import 'package:absurd_app/features/lobby/data/firebase_lobby_controller.dart';
import 'package:absurd_app/services/firebase_room_service.dart';
import 'package:absurd_app/services/llm_game_master_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'support/backend_en_memoria.dart';

/// Un "teléfono": su conexión, su servicio y su lobby.
class _Dispositivo {
  final ClienteEnMemoria cliente;
  final FirebaseRoomService servicio;
  final FirebaseLobbyController lobby;
  PartidaController? partida;

  _Dispositivo._(this.cliente, this.servicio, this.lobby);

  factory _Dispositivo.crear(
    ArbolEnMemoria arbol,
    String id, {
    LlmGameMasterService? gameMaster,
  }) {
    final cliente = ClienteEnMemoria(arbol);
    final servicio = FirebaseRoomService(
      backend: cliente,
      playerId: id,
      random: Random(id.hashCode),
    );
    return _Dispositivo._(
      cliente,
      servicio,
      FirebaseLobbyController(servicio, gameMaster: gameMaster),
    );
  }

  String get id => servicio.playerId;
}

/// Game Master con claves y un cliente HTTP que cuenta las llamadas: los
/// invitados nunca deben usarlo.
(LlmGameMasterService, List<int>) _gameMasterEspia() {
  final llamadas = <int>[];
  final gm = LlmGameMasterService(
    groqApiKey: 'gsk_test',
    openRouterApiKey: '',
    cliente: MockClient((req) async {
      llamadas.add(1);
      return http.Response(jsonEncode({}), 500);
    }),
  );
  return (gm, llamadas);
}

Future<void> _asentar(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 10));
  }
}

void main() {
  testWidgets('lobby: PIN, validaciones de unión y cupo de 3 a 11', (
    tester,
  ) async {
    final arbol = ArbolEnMemoria();
    final host = _Dispositivo.crear(arbol, 'host');
    final ana = _Dispositivo.crear(arbol, 'ana');
    final beto = _Dispositivo.crear(arbol, 'beto');
    final caro = _Dispositivo.crear(arbol, 'caro');

    expect(
      await host.lobby.crearSala(
        sala: 'Viernes',
        hostAlias: 'Host',
        categoriasSeleccionadas: const ['Mal Menor'],
        modos: const {ModoJuego.debateAbsurdo},
        tiempoSeg: 60,
      ),
      isNull,
    );
    final pin = host.lobby.pin;
    expect(FirebaseRoomService.pinValido(pin), isTrue);
    expect(arbol.leer('salas/$pin/estado/fase_actual'), 'lobby');
    expect(arbol.leer('salas/$pin/jugadores/host/puntaje'), 0);

    // PIN inexistente o mal formado.
    final otroPin = pin == '1000' ? '1001' : '1000';
    expect(
      await ana.lobby.unirseASala(pinIngresado: otroPin, playerAlias: 'Ana'),
      contains('No existe'),
    );
    expect(
      await ana.lobby.unirseASala(pinIngresado: '0123', playerAlias: 'Ana'),
      contains('4 dígitos'),
    );
    // Alias repetido.
    expect(
      await ana.lobby.unirseASala(pinIngresado: pin, playerAlias: 'host'),
      contains('Elige otro alias'),
    );

    expect(
      await ana.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Ana'),
      isNull,
    );
    expect(
      await beto.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Beto'),
      isNull,
    );
    expect(
      await caro.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Caro'),
      isNull,
    );
    // Hasta completar el cupo de 11.
    final extras = [
      for (var i = 5; i <= FirebaseRoomService.maxJugadores; i++)
        _Dispositivo.crear(arbol, 'j$i'),
    ];
    for (final d in extras) {
      expect(
        await d.lobby.unirseASala(pinIngresado: pin, playerAlias: d.id),
        isNull,
      );
    }
    // El jugador #12 se rechaza: sala llena.
    final doce = _Dispositivo.crear(arbol, 'j12');
    expect(
      await doce.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Doce'),
      'La sala está llena: ya hay 11 jugadores.',
    );
    await _asentar(tester);
    expect(FirebaseRoomService.maxJugadores, PartidaController.maxJugadores);
    expect(FirebaseRoomService.minJugadores, PartidaController.minJugadores);
    expect(host.lobby.maxJugadores, 11);
    expect(arbol.leer('salas/$pin/jugadores/j12'), isNull);
    expect(host.lobby.jugadores.map((j) => j.alias), [
      'Host',
      'Ana',
      'Beto',
      'Caro',
      for (final d in extras) d.id,
    ]);
    // Colores: únicos mientras alcanza la paleta de 8 y siempre dentro de
    // 0..7 (las reglas validan `avatar_color_index` <= 7).
    final colores = host.lobby.jugadores.map((j) => j.avatarColorIndex);
    expect(colores.take(8).toSet().length, 8);
    expect(colores.every((i) => i >= 0 && i <= 7), isTrue);
    expect(ana.lobby.nombreSala, 'Viernes');
    expect(ana.lobby.categorias, ['Mal Menor']);

    // Un invitado se desconecta: su nodo desaparece (onDisconnect).
    beto.cliente.desconectar();
    await _asentar(tester);
    expect(host.lobby.jugadores.length, 10);

    // El anfitrión se desconecta: la sala entera desaparece y el invitado
    // recibe el aviso de sala cerrada.
    host.cliente.desconectar();
    await _asentar(tester);
    expect(arbol.leer('salas/$pin'), isNull);
    expect(ana.lobby.salaCerrada, isTrue);

    // Con la partida iniciada ya no se puede entrar.
    final host2 = _Dispositivo.crear(arbol, 'host2');
    await host2.lobby.crearSala(
      sala: 'Sábado',
      hostAlias: 'Host',
      categoriasSeleccionadas: const ['Mal Menor'],
      modos: const {ModoJuego.senalados},
      tiempoSeg: 60,
    );
    arbol.escribir('salas/${host2.lobby.pin}/estado/fase_actual', 'votacion');
    expect(
      await doce.lobby.unirseASala(
        pinIngresado: host2.lobby.pin,
        playerAlias: 'Doce',
      ),
      contains('ya comenzó'),
    );
  });

  testWidgets(
    '2 vs. 2 con 7 dispositivos: defensor_ids / detractor_ids en Firebase y '
    'victoria para la dupla',
    (tester) async {
      final arbol = ArbolEnMemoria();
      final alias = ['Ana', 'Luis', 'Sofi', 'Diego', 'Eva', 'Juan', 'Mia'];
      final ids = [for (final a in alias) a.toLowerCase()];
      final todos = [for (final id in ids) _Dispositivo.crear(arbol, id)];
      final host = todos.first;

      await host.lobby.crearSala(
        sala: 'Mesa grande',
        hostAlias: 'Ana',
        categoriasSeleccionadas: const ['Mal Menor'],
        modos: const {ModoJuego.debateAbsurdo},
        tiempoSeg: 60,
      );
      final pin = host.lobby.pin;
      for (var i = 1; i < todos.length; i++) {
        expect(
          await todos[i].lobby.unirseASala(
            pinIngresado: pin,
            playerAlias: alias[i],
          ),
          isNull,
        );
      }
      await _asentar(tester);
      expect(host.lobby.jugadores.length, 7);

      host.partida = host.lobby.crearPartida()..iniciarPartida();
      await _asentar(tester);
      for (final d in todos.skip(1)) {
        d.partida = d.lobby.crearPartida()..iniciarPartida();
      }
      await _asentar(tester);
      final h = host.partida!;
      expect(h.faseActual, FaseJuego.roles);

      // Firebase guarda los bandos completos y el primer integrante de cada
      // uno (retrocompatible).
      List<Object?> lista(String ruta) =>
          FirebaseRoomService.hijos(arbol.leer(ruta)).values.toList();
      final base = 'salas/$pin/rondas/1';
      expect(lista('$base/defensor_ids'), ['ana', 'luis']);
      expect(lista('$base/detractor_ids'), ['sofi', 'diego']);
      expect(arbol.leer('$base/defensor_id'), 'ana');
      expect(arbol.leer('$base/detractor_id'), 'sofi');

      // Los invitados reconstruyen los bandos.
      final luis = todos[1].partida!;
      expect(luis.rondaEnCurso.defensorIds, ['ana', 'luis']);
      expect(luis.rondaEnCurso.detractorIds, ['sofi', 'diego']);
      expect(luis.rondaEnCurso.companeroDe('luis'), 'ana');
      expect(luis.rolLocal, RolJugador.defensor);

      h.iniciarDebate();
      await _asentar(tester);
      h.cerrarDebate();
      await _asentar(tester);
      expect(h.faseActual, FaseJuego.votacion);

      // El público (Eva, Juan, Mia) vota por los defensores; uno elige a
      // Luis, que se guarda como voto al bando (su representante, Ana).
      todos[4].partida!.votar('luis');
      todos[5].partida!.votar('ana');
      todos[6].partida!.votar('sofi');
      await _asentar(tester);
      expect(arbol.leer('$base/votos/eva'), 'ana');

      final res = h.rondaEnCurso.resultado!;
      expect(res.ganadorId, 'ana');
      expect(res.conteo, {'ana': 2, 'sofi': 1});
      // +1 victoria a los dos integrantes del bando ganador.
      expect(arbol.leer('salas/$pin/jugadores/ana/victorias'), 1);
      expect(arbol.leer('salas/$pin/jugadores/luis/victorias'), 1);
      expect(arbol.leer('salas/$pin/jugadores/sofi/victorias'), 0);
      expect(arbol.leer('salas/$pin/jugadores/diego/victorias'), 0);

      for (final d in todos) {
        d.partida?.dispose();
      }
    },
  );

  testWidgets(
    'partida completa con 3 dispositivos: el anfitrión manda y los invitados '
    'solo escriben sus hojas',
    (tester) async {
      final arbol = ArbolEnMemoria();
      final host = _Dispositivo.crear(arbol, 'host');
      final (gmAna, llamadasAna) = _gameMasterEspia();
      final (gmBeto, llamadasBeto) = _gameMasterEspia();
      final ana = _Dispositivo.crear(arbol, 'ana', gameMaster: gmAna);
      final beto = _Dispositivo.crear(arbol, 'beto', gameMaster: gmBeto);
      final todos = [host, ana, beto];

      await host.lobby.crearSala(
        sala: 'Viernes',
        hostAlias: 'Host',
        categoriasSeleccionadas: const ['Mal Menor', 'Tribunal Digital'],
        modos: const {ModoJuego.debateAbsurdo, ModoJuego.senalados},
        tiempoSeg: 60,
      );
      final pin = host.lobby.pin;
      await ana.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Ana');
      await beto.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Beto');
      await _asentar(tester);
      expect(host.lobby.jugadores.length, 3);
      expect(ana.lobby.partidaIniciada, isFalse);

      // El anfitrión pulsa *Comenzar*; los invitados lo detectan y montan
      // su propia partida.
      host.partida = host.lobby.crearPartida()..iniciarPartida();
      await _asentar(tester);
      for (final d in [ana, beto]) {
        expect(d.lobby.partidaIniciada, isTrue);
        d.partida = d.lobby.crearPartida()..iniciarPartida();
      }
      await _asentar(tester);

      PartidaController p(_Dispositivo d) => d.partida!;
      final h = p(host);
      expect(h, isA<FirebasePartidaController>());
      expect(arbol.leer('salas/$pin/estado/fase_actual'), 'ronda_activa');

      var rondasJugadas = 0;
      while (h.faseActual != FaseJuego.diagnostico) {
        await _asentar(tester);
        // Mientras el anfitrión espera al Game Master, todos ven la carga.
        if (h.cargandoIa) {
          expect(p(ana).mensajeCarga, h.mensajeCarga);
          continue;
        }
        if (h.faseActual == FaseJuego.diagnostico) break;
        // Los 3 teléfonos ven la misma fase, ronda y dilema.
        for (final d in [ana, beto]) {
          expect(p(d).sincronizado, isTrue);
          expect(p(d).faseActual, h.faseActual, reason: d.id);
          expect(p(d).rondaActual, h.rondaActual);
          expect(p(d).rondaEnCurso.dilema, h.rondaEnCurso.dilema);
          expect(p(d).rondaEnCurso.roles, h.rondaEnCurso.roles);
        }
        switch (h.faseActual) {
          case FaseJuego.roles:
            // Un invitado no puede avanzar la FSM.
            p(ana).iniciarDebate();
            await _asentar(tester);
            expect(h.faseActual, FaseJuego.roles);
            h.iniciarDebate();
            await _asentar(tester);
            expect(p(ana).faseActual, FaseJuego.debate);
            expect(arbol.leer('salas/$pin/estado/debate_iniciado'), isTrue);
            h.cerrarDebate();
          case FaseJuego.votacion:
            final ronda = h.rondaEnCurso;
            for (final d in todos) {
              if (ronda.esSenalados) {
                p(d).votarSenalado(d == host ? 'ana' : 'host');
              } else if (p(d).rolLocal == RolJugador.publico) {
                p(d).votar(ronda.defensorId);
              }
            }
          case FaseJuego.discusion:
            expect(p(ana).segundosRestantes(), PartidaController.segundosCareo);
            for (final d in todos) {
              p(d).marcarListo();
            }
          case FaseJuego.resultados:
            rondasJugadas++;
            expect(p(ana).rondaEnCurso.resultado, isNotNull);
            expect(
              p(beto).rondaEnCurso.resultado!.veredictoIa,
              h.rondaEnCurso.resultado!.veredictoIa,
            );
            h.siguienteRonda();
          default:
            fail('Fase inesperada: ${h.faseActual}');
        }
      }
      // El diagnóstico tarda al menos 1.2 s ("redactando").
      await tester.pump(const Duration(seconds: 2));
      await _asentar(tester);

      expect(rondasJugadas, 5);
      expect(arbol.leer('salas/$pin/estado/fase_actual'), 'diagnostico_final');
      expect(
        arbol.leer('salas/$pin/diagnostico_final/protagonista_id'),
        isNotNull,
      );

      // Auditoría `meta_llm` (sin claves: banco local) en rondas, veredictos
      // y diagnóstico, reflejada también en los invitados.
      for (var n = 1; n <= 5; n++) {
        expect(
          arbol.leer('salas/$pin/rondas/$n/meta_llm/fuente'),
          'bancoLocal',
        );
        expect(
          arbol.leer('salas/$pin/rondas/$n/meta_llm/operacion'),
          'generarRonda',
        );
        expect(
          arbol.leer('salas/$pin/rondas/$n/resultado/meta_llm/operacion'),
          'generarVeredictoRonda',
        );
      }
      expect(
        arbol.leer('salas/$pin/diagnostico_final/meta_llm/operacion'),
        'generarDiagnosticoFinal',
      );
      expect(p(beto).rondas[1]!.metaLlm?.fuente, FuenteGameMaster.bancoLocal);
      expect(
        p(beto).rondas[1]!.resultado!.metaLlm?.operacion,
        'generarVeredictoRonda',
      );

      // Marcador acumulado publicado por el anfitrión.
      for (final d in todos) {
        final v = h.victorias[d.id] ?? 0;
        final s = h.senalamientos[d.id] ?? 0;
        expect(arbol.leer('salas/$pin/jugadores/${d.id}/puntaje'), v + s);
      }
      // "host" fue señalado en las 2 rondas de Señalados.
      expect(h.senalamientos['host'], 2);

      // Los 3 ven el mismo diagnóstico: 1 protagonista + 2 secundarios.
      final diagnosticos = [for (final d in todos) p(d).crearDiagnostico()];
      for (final diag in diagnosticos) {
        expect(diag.listo, isTrue);
        expect(
          diag.protagonista.playerId,
          diagnosticos.first.protagonista.playerId,
        );
        expect(diag.resto.length, 2);
      }
      expect(diagnosticos.where((d) => d.protagonista.esLocal).length, 1);

      // Los invitados nunca llamaron al LLM.
      expect(llamadasAna, isEmpty);
      expect(llamadasBeto, isEmpty);

      // Cada invitado solo escribió sus propias hojas.
      for (final d in [ana, beto]) {
        final propias = RegExp(
          '^salas/$pin/(jugadores/${d.id}'
          '|rondas/[1-5]/votos/${d.id}'
          '|rondas/[1-5]/listos/${d.id})\$',
        );
        for (final ruta in d.cliente.escrituras) {
          expect(propias.hasMatch(ruta), isTrue, reason: '${d.id}: $ruta');
        }
      }
      // El anfitrión no escribió votos ni *Listo* de otros.
      for (final ruta in host.cliente.escrituras) {
        expect(
          RegExp(r'/(votos|listos)/(ana|beto)$').hasMatch(ruta),
          isFalse,
          reason: ruta,
        );
      }

      // El anfitrión cierra la sala: los invitados lo detectan.
      await tester.runAsync(h.abandonar);
      await _asentar(tester);
      expect(arbol.leer('salas/$pin'), isNull);
      expect(p(ana).salaCerrada, isTrue);
      expect(p(beto).salaCerrada, isTrue);

      for (final d in diagnosticos) {
        d.dispose();
      }
      for (final d in todos) {
        p(d).dispose();
      }
    },
  );

  testWidgets('careo: se cierra a los 13 s aunque falten *Listo*', (
    tester,
  ) async {
    final arbol = ArbolEnMemoria();
    final host = _Dispositivo.crear(arbol, 'host');
    final ana = _Dispositivo.crear(arbol, 'ana');
    final beto = _Dispositivo.crear(arbol, 'beto');
    await host.lobby.crearSala(
      sala: 'Viernes',
      hostAlias: 'Host',
      categoriasSeleccionadas: const ['Doble Moral'],
      modos: const {ModoJuego.senalados},
      tiempoSeg: 60,
    );
    final pin = host.lobby.pin;
    await ana.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Ana');
    await beto.lobby.unirseASala(pinIngresado: pin, playerAlias: 'Beto');
    await _asentar(tester);
    final h = host.lobby.crearPartida()..iniciarPartida();
    await _asentar(tester);
    final a = ana.lobby.crearPartida();
    final b = beto.lobby.crearPartida();
    await _asentar(tester);

    expect(a.faseActual, FaseJuego.votacion);
    h.votarSenalado('ana');
    a.votarSenalado('beto');
    await _asentar(tester);
    expect(h.faseActual, FaseJuego.votacion); // falta Beto
    b.votarSenalado('ana');
    await _asentar(tester);
    expect(a.faseActual, FaseJuego.discusion);

    a.marcarListo();
    await tester.pump(const Duration(seconds: 13, milliseconds: 600));
    await _asentar(tester);
    expect(b.faseActual, FaseJuego.resultados);
    expect(b.rondaEnCurso.resultado!.ganadorId, 'ana');

    for (final c in [h, a, b]) {
      c.dispose();
    }
  });

  test('hijos() acepta nodos que Firebase devuelve como lista', () {
    expect(FirebaseRoomService.hijos([null, 'a', null, 'c']), {
      '1': 'a',
      '3': 'c',
    });
    expect(FirebaseRoomService.hijos({1: 'x'}), {'1': 'x'});
    expect(FirebaseRoomService.hijos(null), isEmpty);
  });

  test('FaseRemota: roles y debate comparten ronda_activa', () {
    expect(FaseRemota.desdeLocal(FaseJuego.roles).fase, 'ronda_activa');
    expect(FaseRemota.desdeLocal(FaseJuego.debate).debateIniciado, isTrue);
    expect(FaseRemota.aLocal('ronda_activa', true), FaseJuego.debate);
    expect(FaseRemota.aLocal('ronda_activa', false), FaseJuego.roles);
    expect(FaseRemota.aLocal('careo', false), FaseJuego.discusion);
    expect(FaseRemota.aLocal(null, false), FaseJuego.lobby);
  });
}
