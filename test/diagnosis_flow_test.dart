import 'dart:io';
import 'dart:math';

import 'package:absurd_app/core/constants/diagnosis_catalog.dart';
import 'package:absurd_app/core/theme/app_theme.dart';
import 'package:absurd_app/features/diagnosis/data/mock_diagnosis_controller.dart';
import 'package:absurd_app/features/diagnosis/final_diagnosis_screen.dart';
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

MockPartidaController _crear() => MockPartidaController(
  pin: '1234',
  nombreSala: 'Test',
  jugadores: _jugadores,
  categorias: const ['Mal Menor'],
  modosActivos: const {ModoJuego.debateAbsurdo, ModoJuego.senalados},
  tiempoDebateSeg: 60,
  uidLocal: 'h',
  hostId: 'h',
  random: Random(7),
)..iniciarPartida();

/// Juega las 5 rondas con el controlador (el anfitrión vota cuando le toca).
Future<void> _jugarPartida(WidgetTester tester, MockPartidaController c) async {
  while (c.faseActual != FaseJuego.diagnostico) {
    if (c.faseActual == FaseJuego.roles) {
      c.iniciarDebate();
      c.cerrarDebate();
      if (c.rolLocal == RolJugador.publico) c.votar(c.rondaEnCurso.defensorId);
    } else if (c.faseActual == FaseJuego.votacion && c.esRondaSenalados) {
      c.votarSenalado('a');
    }
    await tester.pump(const Duration(seconds: 4)); // votos de los bots
    if (c.faseActual == FaseJuego.discusion) c.cerrarDiscusion();
    expect(c.faseActual, FaseJuego.resultados);
    c.siguienteRonda();
  }
}

void main() {
  test('catálogo cerrado: 16 arquetipos con PNG en personajes/', () {
    expect(DiagnosisCatalog.all.length, 16);
    for (final p in DiagnosisCatalog.all) {
      expect(p.assetPath, 'assets/images/personajes/${p.id}.png');
      expect(File(p.assetPath).existsSync(), isTrue, reason: p.assetPath);
      expect(p.marcoTeorico, isNotEmpty);
    }
  });

  testWidgets(
    'diagnóstico mock: 1 protagonista con carta y veredictos breves',
    (tester) async {
      final partida = _crear();
      await _jugarPartida(tester, partida);

      final diag = MockDiagnosisController.desdePartida(
        partida,
        random: Random(1),
      );
      expect(diag.rondasJugadas, 5);
      diag.generar();
      expect(diag.listo, isFalse);
      await tester.pump(MockDiagnosisController.latenciaSimulada);
      expect(diag.listo, isTrue);

      // 1 solo protagonista con carta: el de mayor victorias + señalamientos.
      final p = diag.protagonista;
      final puntos = {
        for (final j in partida.jugadores)
          j.uid:
              (partida.victorias[j.uid] ?? 0) +
              (partida.senalamientos[j.uid] ?? 0),
      };
      final maximo = puntos.values.reduce(max);
      expect(puntos[p.playerId], maximo);
      expect(DiagnosisCatalog.characters.containsKey(p.personajeId), isTrue);
      expect(p.personaje.assetPath, startsWith('assets/images/personajes/'));
      expect(p.metricas.debatesGanados, partida.victorias[p.playerId]);
      expect(p.metricas.senalamientos, partida.senalamientos[p.playerId]);
      expect(p.metricas.coherencia, inInclusiveRange(0, 100));
      expect(p.numeroCarta, matches(RegExp(r'^\d{3}$')));
      expect(['RARO', 'ÉPICO', 'LEGENDARIO'], contains(p.rareza));
      expect(p.analisis, contains(p.personaje.descripcionDemo));

      // El resto: veredicto breve sin personaje, uno por jugador.
      expect(diag.resto.length, 3);
      expect(diag.resto.map((v) => v.playerId), isNot(contains(p.playerId)));
      expect({
        p.playerId,
        ...diag.resto.map((v) => v.playerId),
      }, partida.jugadores.map((j) => j.uid).toSet());
      for (final v in diag.resto) {
        expect(v.etiqueta, 'SIN ARQUETIPO • PERFIL BAJO');
        expect(v.comentario, contains(v.alias));
        expect(v.comentario.length, lessThan(160));
      }
      // Sin repetir plantilla dentro de la mesa.
      final plantillas = diag.resto
          .map((v) => v.comentario.replaceAll(v.alias, '#'))
          .toSet();
      expect(plantillas.length, diag.resto.length);
      diag.dispose();
      partida.dispose();
    },
  );

  testWidgets(
    'FinalDiagnosisScreen a 360x640: protagonista, resto y captura PNG',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final partida = _crear();
      await _jugarPartida(tester, partida);
      final diag = MockDiagnosisController.desdePartida(partida);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: FinalDiagnosisScreen(controller: diag, onSalir: () {}),
        ),
      );
      expect(find.text('EL GAME MASTER REDACTA LOS EXPEDIENTES...'), findsOne);
      await tester.pump(MockDiagnosisController.latenciaSimulada);
      await tester.pump();

      expect(find.text('PARTIDA CONCLUIDA • 5 RONDAS'), findsOneWidget);
      expect(find.text('AUTOPSIA FILOSÓFICA'), findsOneWidget);
      expect(find.text('PROTAGONISTA DE LA PARTIDA'), findsOneWidget);
      expect(find.text('ABSURD APP • EXPEDIENTE MORAL'), findsOneWidget);
      expect(find.text(diag.protagonista.personaje.titulo), findsOneWidget);
      // El local aparece marcado (TÚ), sea protagonista o parte del resto.
      expect(find.text('Host (TÚ)'), findsOneWidget);

      // Expedientes menores en scroll vertical.
      await tester.ensureVisible(find.text('EL RESTO DE LA MESA'));
      expect(find.text('SIN ARQUETIPO • PERFIL BAJO'), findsNWidgets(3));
      for (final v in diag.resto) {
        expect(find.text(v.comentario), findsOneWidget);
      }

      // Captura real del RepaintBoundary. Sin plugin nativo en tests, compartir
      // falla y se avisa de que la carta quedó lista.
      await tester.ensureVisible(find.text('Compartir carta'));
      await tester.pump();
      await tester.tap(find.text('Compartir carta'));
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 800)),
      );
      await tester.pump();
      await tester.pump();
      expect(find.textContaining('Carta lista'), findsOneWidget);

      // Retroceso protegido: un único diálogo de confirmación.
      await tester.binding.handlePopRoute();
      await tester.pump();
      expect(find.text('¿Volver al inicio?'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      diag.dispose();
      partida.dispose();
    },
  );

  testWidgets('Terminar partida (ronda 3) lleva al diagnóstico por el router', (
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

    for (var ronda = 1; ronda <= 3; ronda++) {
      // Modal automático solo en la primera ronda (se marca la casilla).
      if (ronda == 1) {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('No volver a mostrar'));
        await tester.tap(find.text('Entendido'));
      }
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 400));
      }
      await tester.ensureVisible(find.text('Mateo'));
      await tester.pump();
      await tester.tap(find.text('Mateo'));
      await tester.pump();
      await tester.tap(find.text('Señalar a Mateo'));
      await tester.pump(const Duration(seconds: 4)); // bots votan
      await tester.tap(find.text('Simular listos restantes (mock)'));
      await tester.pump(const Duration(milliseconds: 100));
      if (ronda < 3) {
        await tester.tap(find.text('Siguiente ronda'));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    await tester.tap(find.text('Terminar partida'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terminar'));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('EL GAME MASTER REDACTA LOS EXPEDIENTES...'), findsOne);

    await tester.pump(MockDiagnosisController.latenciaSimulada);
    await tester.pump();
    expect(find.text('PARTIDA CONCLUIDA • 3 RONDAS'), findsOneWidget);
    expect(find.textContaining('Lucía (TÚ)'), findsOneWidget);

    await tester.tap(find.text('Volver al inicio'));
    await tester.pumpAndSettle();
    expect(find.text('¿Volver al inicio?'), findsOneWidget);
  });
}
