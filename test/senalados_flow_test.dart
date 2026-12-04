import 'dart:math';

import 'package:absurd_app/core/theme/app_theme.dart';
import 'package:absurd_app/features/game_router/data/mock_partida_controller.dart';
import 'package:absurd_app/features/game_router/room_state_router.dart';
import 'package:absurd_app/features/lobby/data/mock_lobby_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _jugadores = [
  MockPlayer(uid: 'h', alias: 'Host', esHost: true, avatarColorIndex: 0),
  MockPlayer(uid: 'a', alias: 'Ana', esHost: false, avatarColorIndex: 1),
  MockPlayer(uid: 'b', alias: 'Beto', esHost: false, avatarColorIndex: 2),
  MockPlayer(uid: 'c', alias: 'Caro', esHost: false, avatarColorIndex: 3),
];

MockPartidaController _crear(Set<String> modos, {int tiempoSeg = 2}) =>
    MockPartidaController(
      pin: '1234',
      nombreSala: 'Test',
      jugadores: _jugadores,
      categorias: const ['Tribunal Digital'],
      modosActivos: modos,
      tiempoDebateSeg: tiempoSeg,
      uidLocal: 'h',
      hostId: 'h',
      random: Random(3),
    )..iniciarPartida();

void main() {
  test('plan de modos: ambos alternan 3 debate + 2 Señalados', () {
    final c = _crear({ModoJuego.debateAbsurdo, ModoJuego.senalados});
    expect(c.rondas.values.map((r) => r.modo).toList(), [
      ModoJuego.debateAbsurdo,
      ModoJuego.senalados,
      ModoJuego.debateAbsurdo,
      ModoJuego.senalados,
      ModoJuego.debateAbsurdo,
    ]);
    // La rotación de debate cuenta solo rondas de debate.
    expect(c.rondas[1]!.roles['h'], RolJugador.defensor);
    expect(c.rondas[3]!.roles['h'], RolJugador.detractor);
    expect(c.rondas[5]!.roles['h'], RolJugador.publico);
    c.dispose();
  });

  test('ronda de Señalados: contrato de datos del Prompt 1', () {
    final c = _crear({ModoJuego.senalados});
    final comentadores = <String>{};
    for (final r in c.rondas.values) {
      expect(r.modo, ModoJuego.senalados);
      expect(r.posturaA, isNull);
      expect(r.posturaB, isNull);
      expect(r.primerOradorId, isNull);
      expect(r.roles.values.toSet(), {RolJugador.participante});
      comentadores.add(r.primerComentadorId!);
    }
    // Con 4 jugadores y 5 rondas, el primer comentador rota por toda la mesa.
    expect(comentadores.length, 4);
    expect(c.rondas[1]!.categoria, 'Tribunal Digital');
    expect(c.faseActual, FaseJuego.votacion);
    c.dispose();
  });

  testWidgets('FSM Señalados: votacion → discusion → resultados', (
    tester,
  ) async {
    final c = _crear({ModoJuego.senalados});

    // No se puede señalar a uno mismo.
    c.votarSenalado('h');
    expect(c.rondaEnCurso.votos.containsKey('h'), isFalse);

    c.votarSenalado('a');
    expect(c.rondaEnCurso.votos['h'], 'a');
    expect(c.faseActual, FaseJuego.votacion);

    await tester.pump(const Duration(seconds: 4)); // votos de los 3 bots
    expect(c.faseActual, FaseJuego.discusion);
    final res = c.rondaEnCurso.resultado!;
    expect(res.totalVotos, 4);
    expect(res.conteo.keys.toSet(), {'h', 'a', 'b', 'c'});
    // Nadie se votó a sí mismo.
    c.rondaEnCurso.votos.forEach((votante, elegido) {
      expect(votante, isNot(elegido));
    });
    // +1 señalamiento a cada más votado (incluye empates).
    for (final uid in res.masVotadosIds) {
      expect(c.senalamientos[uid], 1);
    }
    expect(res.ganadorId, res.masVotadosIds.length == 1 ? isNotNull : isNull);

    // Careo de 13 s: el reloj usa `segundosCareo`, no `tiempo_debate_seg`.
    expect(c.segundosRestantes(), MockPartidaController.segundosCareo);
    // Se cierra solo al llegar a 0 s (+ 0.5 s de gracia).
    await tester.pump(const Duration(seconds: 13, milliseconds: 600));
    expect(c.faseActual, FaseJuego.resultados);

    c.siguienteRonda();
    expect(c.rondaActual, 2);
    expect(c.faseActual, FaseJuego.votacion);

    // Ronda 2: el consenso "Listo" revela antes de que acabe el reloj.
    c.votarSenalado('b');
    await tester.pump(const Duration(seconds: 4));
    expect(c.faseActual, FaseJuego.discusion);
    c.marcarListo();
    expect(c.localListo, isTrue);
    expect(c.rondaEnCurso.listos.length, 1);
    expect(c.faseActual, FaseJuego.discusion); // faltan 3
    c.simularListosRestantes();
    expect(c.faseActual, FaseJuego.resultados);
    c.dispose();
  });

  testWidgets('RoomStateRouter recorre una ronda de Señalados a 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final lobby = MockLobbyController()
      ..crearSala(
        sala: 'Noche',
        hostAlias: 'Lucía',
        categoriasSeleccionadas: const ['Tribunal Digital'],
        modos: const {ModoJuego.senalados},
        tiempoSeg: 60,
      )
      ..simularJugadorEntrando()
      ..simularJugadorEntrando()
      ..simularJugadorEntrando();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: RoomStateRouter(lobbyController: lobby),
      ),
    );
    // Modal automático de instrucciones con "No volver a mostrar".
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No volver a mostrar'), findsOneWidget);
    await tester.tap(find.text('No volver a mostrar'));
    await tester.tap(find.text('Entendido'));
    await tester.pump(const Duration(milliseconds: 400));

    // Escalonado: dilema → 750 ms → candidatos → 750 ms → botón.
    expect(find.text('SEÑALA EN SECRETO'), findsOneWidget);
    expect(find.text('Lucía'), findsNothing); // no puede señalarse
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    // Los bots votan con retardo aleatorio de 900–3100 ms: se avanza hasta
    // ~3.5 s desde que abrió la votación para que todos hayan votado.
    await tester.pump(const Duration(milliseconds: 1100));

    await tester.ensureVisible(find.text('Mateo'));
    await tester.pump();
    await tester.tap(find.text('Mateo'));
    await tester.pump();
    expect(find.text('SEÑALADO'), findsOneWidget);
    await tester.tap(find.text('Señalar a Mateo'));
    await tester.pump();
    // Los bots votaron durante el modal y el escalonado: el voto local
    // completa la mesa y pasa directo al careo.
    expect(find.text('VOTO REGISTRADO'), findsNothing);

    // Careo sin spoiler.
    await tester.pump(const Duration(seconds: 4)); // bots votan
    expect(find.textContaining('VOTOS EMITIDOS'), findsOneWidget);
    expect(find.text('Este es el momento'), findsOneWidget);
    expect(find.textContaining('LA MESA SEÑALÓ'), findsNothing);
    expect(find.textContaining(RegExp(r'^Tienen \d+s$')), findsOneWidget);
    expect(find.text('Listo para revelar (0 de 4 listos)'), findsOneWidget);

    await tester.tap(find.text('Listo para revelar (0 de 4 listos)'));
    await tester.pump();
    expect(find.text('Esperando al resto (1 de 4 listos)'), findsOneWidget);
    await tester.tap(find.text('Simular listos restantes (mock)'));
    await tester.pump();
    expect(find.text('LA MESA HA HABLADO'), findsOneWidget);
    expect(find.text('SEÑALAMIENTOS'), findsOneWidget);

    // La preferencia evita el modal en la siguiente ronda.
    await tester.tap(find.text('Siguiente ronda'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Entendido'), findsNothing);

    await tester.pumpWidget(const SizedBox());
  });
}
