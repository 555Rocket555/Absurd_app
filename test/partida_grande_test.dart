import 'dart:math';

import 'package:absurd_app/core/theme/app_theme.dart';
import 'package:absurd_app/core/widgets/hold_to_reveal_card.dart';
import 'package:absurd_app/features/debate/debate_decision_screen.dart';
import 'package:absurd_app/features/debate/debate_role_screen.dart';
import 'package:absurd_app/features/debate/debate_timer_screen.dart';
import 'package:absurd_app/features/diagnosis/data/mock_diagnosis_controller.dart';
import 'package:absurd_app/features/game_router/data/partida_controller.dart';
import 'package:absurd_app/features/lobby/data/mock_lobby_controller.dart';
import 'package:absurd_app/features/lobby/host_waiting_room_screen.dart';
import 'package:absurd_app/features/senalados/senalados_voting_screen.dart';
import 'package:absurd_app/features/shared_round/round_results_screen.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pruebas de mesas grandes: cupo de 3 a 11, Debate Absurdo 1 vs. 1 (3–6) y
/// 2 vs. 2 (7–11), victoria por dupla y layouts a 360x640 con 11 jugadores.

const _alias = [
  'Ana',
  'Luis',
  'Sofi',
  'Diego',
  'Eva',
  'Juan',
  'Mia',
  'Leo',
  'Noa',
  'Paz',
  'Teo',
];

List<MockPlayer> _jugadores(int n) => [
  for (var i = 0; i < n; i++)
    MockPlayer(
      uid: 'p$i',
      alias: _alias[i],
      esHost: i == 0,
      avatarColorIndex: i % 8,
    ),
];

/// Partida sin bots (los votos se emiten a mano). [local] es el jugador de
/// este dispositivo; el anfitrión siempre es `p0`.
PartidaController _partida(
  int n, {
  String local = 'p0',
  Set<String> modos = const {ModoJuego.debateAbsurdo},
}) => PartidaController(
  pin: '1234',
  nombreSala: 'Mesa grande',
  jugadores: _jugadores(n),
  categorias: const ['Mal Menor'],
  modosActivos: modos,
  tiempoDebateSeg: 60,
  uidLocal: local,
  hostId: 'p0',
  random: Random(3),
);

Iterable<MockRonda> _debates(PartidaController c) =>
    c.rondas.values.where((r) => !r.esSenalados);

Future<void> _montar(
  WidgetTester tester,
  Widget pantalla, {
  Size tam = const Size(360, 640),
}) async {
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(theme: AppTheme.lightTheme, home: pantalla),
  );
}

void main() {
  group('plan de bandos', () {
    test('cupo de sala y umbral 2 vs. 2', () {
      expect(PartidaController.minJugadores, 3);
      expect(PartidaController.maxJugadores, 11);
      expect(PartidaController.minJugadoresDosVsDos, 7);
      for (var n = 3; n <= 11; n++) {
        expect(PartidaController.debatientesPorBando(n), n >= 7 ? 2 : 1);
      }
    });

    for (var n = 3; n <= 6; n++) {
      test('$n jugadores: 1 vs. 1 y el resto público', () {
        final c = _partida(n);
        for (final r in _debates(c)) {
          expect(r.defensorIds, hasLength(1));
          expect(r.detractorIds, hasLength(1));
          expect(r.defensorId, isNot(r.detractorId));
          expect(r.esDosVsDos, isFalse);
          expect(r.publicoIds, hasLength(n - 2));
          expect(r.companeroDe(r.defensorId), isNull);
        }
        c.dispose();
      });
    }

    for (final n in const [7, 9, 11]) {
      test('$n jugadores: 2 vs. 2 y el resto público', () {
        final c = _partida(n);
        for (final r in _debates(c)) {
          expect(r.defensorIds, hasLength(2));
          expect(r.detractorIds, hasLength(2));
          expect(r.debatientesIds.toSet(), hasLength(4));
          expect(r.esDosVsDos, isTrue);
          expect(r.publicoIds, hasLength(n - 4));
          // `defensor_id` / `detractor_id` = primer integrante de cada bando.
          expect(r.defensorId, r.defensorIds.first);
          expect(r.detractorId, r.detractorIds.first);
          for (final uid in r.defensorIds) {
            expect(r.roles[uid], RolJugador.defensor);
          }
          for (final uid in r.detractorIds) {
            expect(r.roles[uid], RolJugador.detractor);
          }
          expect(r.companeroDe(r.defensorIds[0]), r.defensorIds[1]);
          expect(r.companeroDe(r.detractorIds[1]), r.detractorIds[0]);
          expect([r.defensorId, r.detractorId], contains(r.primerOradorId));
        }
        c.dispose();
      });
    }

    test('ronda 1 con 7: Ana y Luis defienden; Sofi y Diego detractan', () {
      final c = _partida(7);
      final r = c.rondas[1]!;
      expect(r.defensorIds, ['p0', 'p1']);
      expect(r.detractorIds, ['p2', 'p3']);
      c.dispose();
    });

    for (final n in const [7, 11]) {
      test('$n jugadores en modo mixto (3 debates): todos debaten', () {
        final c = _partida(
          n,
          modos: const {ModoJuego.debateAbsurdo, ModoJuego.senalados},
        );
        expect(_debates(c), hasLength(3));
        final debatieron = {for (final r in _debates(c)) ...r.debatientesIds};
        expect(debatieron, hasLength(n));
        c.dispose();
      });
    }
  });

  group('puntuación por dupla', () {
    test('gana el bando defensor: +1 victoria a los dos integrantes', () {
      // p6 (Mia) es público en la ronda 1.
      final c = _partida(7, local: 'p6')..iniciarPartida();
      expect(c.faseActual, FaseJuego.roles);
      c
        ..iniciarDebate()
        ..cerrarDebate();
      final r = c.rondaEnCurso;
      r.votos['p4'] = r.defensorId;
      r.votos['p5'] = r.detractorId;
      // Votar por el segundo defensor cuenta como voto a su bando.
      c.votar('p1');
      expect(r.votos['p6'], 'p0');

      expect(c.faseActual, FaseJuego.resultados);
      expect(r.resultado!.ganadorId, 'p0');
      expect(r.resultado!.conteo, {'p0': 2, 'p2': 1});
      expect(c.victorias['p0'], 1);
      expect(c.victorias['p1'], 1);
      expect(c.victorias['p2'], 0);
      expect(c.victorias['p3'], 0);
      expect(c.aliasBando('p0'), 'Ana y Luis');
      // El veredicto (banco local) recibe a la pareja ganadora completa.
      expect(r.resultado!.veredictoIa, contains('Ana y Luis'));
      expect(c.aliasBando('p2'), 'Sofi y Diego');

      // Ambos integrantes de cada bando suman un debate jugado.
      final d = MockDiagnosisController.desdePartida(c);
      int jugados(String uid) =>
          d.entradas.firstWhere((e) => e.uid == uid).debatesJugados;
      for (final uid in ['p0', 'p1', 'p2', 'p3']) {
        expect(jugados(uid), 1, reason: uid);
      }
      expect(jugados('p4'), 0);
      d.dispose();
      c.dispose();
    });

    test('el público no puede votar por alguien que no debate', () {
      final c = _partida(7, local: 'p6')..iniciarPartida();
      c
        ..iniciarDebate()
        ..cerrarDebate()
        ..votar('p5');
      expect(c.rondaEnCurso.votos, isEmpty);
      c.dispose();
    });
  });

  group('layouts con 11 jugadores a 360x640', () {
    testWidgets('DebateRoleScreen muestra al compañero de bando', (
      tester,
    ) async {
      // p1 (Luis) defiende junto a Ana en la ronda 1.
      final c = _partida(11, local: 'p1')
        ..ocultarAyudaDebate = true
        ..iniciarPartida();
      await _montar(tester, DebateRoleScreen(controller: c));
      for (var i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.text('Tu compañero defensor: Ana'), findsOneWidget);
      expect(find.text('Ana y Luis'), findsOneWidget);
      expect(find.text('Sofi y Diego'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });

    testWidgets('DebateTimerScreen: compañero en el Hold-to-Reveal', (
      tester,
    ) async {
      // p3 (Diego) detracta junto a Sofi.
      final c = _partida(11, local: 'p3')
        ..iniciarPartida()
        ..iniciarDebate();
      await _montar(tester, DebateTimerScreen(controller: c));
      // ABRE sigue mostrando a una sola persona (primer orador).
      expect(find.text('ABRE: ANA'), findsOneWidget);

      final gesto = await tester.startGesture(
        tester.getCenter(find.byType(HoldToRevealCard)),
      );
      await tester.pump(kPressTimeout);
      expect(find.text('ERES DETRACTOR · TU POSTURA'), findsOneWidget);
      expect(find.text('Tu compañero detractor: Sofi'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await gesto.up();
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });

    testWidgets('DebateDecisionScreen: cada opción muestra a la pareja', (
      tester,
    ) async {
      final c = _partida(11, local: 'p6')
        ..iniciarPartida()
        ..iniciarDebate()
        ..cerrarDebate();
      await _montar(tester, DebateDecisionScreen(controller: c));
      await tester.pump();
      expect(find.text('DEFENSORES'), findsOneWidget);
      expect(find.text('DETRACTORES'), findsOneWidget);
      expect(find.text('Ana y Luis'), findsOneWidget);
      expect(find.text('Sofi y Diego'), findsOneWidget);
      expect(
        find.byWidgetPredicate(
          (w) =>
              w is Semantics &&
              w.properties.label == 'Votar por DEFENSORES: Ana y Luis',
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Sofi y Diego'));
      await tester.pump();
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });

    testWidgets('resultado de debate 2 vs. 2: ganan los dos', (tester) async {
      final c = _partida(11, local: 'p10')
        ..iniciarPartida()
        ..iniciarDebate()
        ..cerrarDebate();
      final r = c.rondaEnCurso;
      for (final uid in r.publicoIds.where((u) => u != 'p10')) {
        r.votos[uid] = r.detractorId;
      }
      c.votar('p3');
      expect(c.faseActual, FaseJuego.resultados);
      await _montar(tester, RoundResultsScreen(controller: c));
      await tester.pump();
      expect(find.text('GANAN LOS DETRACTORES'), findsOneWidget);
      expect(find.text('Sofi y Diego'), findsWidgets);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });

    testWidgets('Señalados: 10 candidatos votables sin overflow', (
      tester,
    ) async {
      final c = _partida(11, modos: const {ModoJuego.senalados})
        ..ocultarAyudaSenalados = true
        ..iniciarPartida();
      expect(c.faseActual, FaseJuego.votacion);
      expect(c.candidatosSenalables, hasLength(10));
      await _montar(tester, SenaladosVotingScreen(controller: c));
      for (var i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      for (final alias in _alias.skip(1)) {
        expect(find.text(alias, skipOffstage: false), findsOneWidget);
      }
      expect(find.text('Ana', skipOffstage: false), findsNothing);
      expect(tester.takeException(), isNull);

      // El último candidato se alcanza con scroll y se puede señalar.
      await tester.ensureVisible(find.text('Teo'));
      await tester.pump();
      await tester.tap(find.text('Teo'));
      await tester.pump();
      expect(find.text('Señalar a Teo', skipOffstage: false), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });

    testWidgets('resultado de Señalados con 11 filas sin overflow', (
      tester,
    ) async {
      final c = _partida(11, modos: const {ModoJuego.senalados})
        ..iniciarPartida();
      final r = c.rondaEnCurso;
      for (var i = 1; i < 11; i++) {
        r.votos['p$i'] = 'p${i == 1 ? 2 : 1}';
      }
      c.votarSenalado('p1');
      expect(c.faseActual, FaseJuego.discusion);
      c.cerrarDiscusion();
      expect(c.faseActual, FaseJuego.resultados);
      await _montar(tester, RoundResultsScreen(controller: c));
      await tester.pump();
      expect(find.text('MÁS SEÑALADO • 10 VOTOS'), findsOneWidget);
      for (final alias in _alias) {
        expect(find.text(alias, skipOffstage: false), findsWidgets);
      }
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });

    testWidgets('sala de espera del anfitrión con 11 jugadores', (
      tester,
    ) async {
      final lobby = MockLobbyController()
        ..crearSala(
          sala: 'Mesa grande',
          hostAlias: 'Ana',
          categoriasSeleccionadas: const ['Mal Menor'],
          modos: const {ModoJuego.debateAbsurdo},
          tiempoSeg: 60,
        );
      for (var i = 0; i < 15; i++) {
        lobby.simularJugadorEntrando();
      }
      // El simulador también respeta el cupo.
      expect(lobby.jugadores, hasLength(11));
      await _montar(tester, HostWaitingRoomScreen(controller: lobby));
      await tester.pump();
      expect(find.text('11 / 11 máx.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox());
    });
  });
}
