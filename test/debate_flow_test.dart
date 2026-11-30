import 'dart:io';
import 'dart:math';

import 'package:absurd_app/core/constants/player_avatar_colors.dart';
import 'package:absurd_app/core/widgets/hold_to_reveal_card.dart';
import 'package:absurd_app/core/widgets/segmented_round_bar.dart';
import 'package:absurd_app/core/constants/game_categories.dart';
import 'package:absurd_app/core/constants/thinker_avatars.dart';
import 'package:absurd_app/core/theme/app_theme.dart';
import 'package:absurd_app/features/game_router/data/mock_partida_controller.dart';
import 'package:absurd_app/features/debate/debate_decision_screen.dart';
import 'package:absurd_app/features/debate/debate_role_screen.dart';
import 'package:absurd_app/features/debate/debate_timer_screen.dart';
import 'package:absurd_app/features/lobby/host_setup_screen.dart';
import 'package:absurd_app/features/game_router/room_state_router.dart';
import 'package:absurd_app/features/lobby/data/mock_lobby_controller.dart';
import 'package:absurd_app/features/lobby/home_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

MockPartidaController _crearPartida({int tiempoSeg = 60}) {
  const jugadores = [
    MockPlayer(uid: 'h', alias: 'Host', esHost: true, avatarColorIndex: 0),
    MockPlayer(uid: 'a', alias: 'Ana', esHost: false, avatarColorIndex: 1),
    MockPlayer(uid: 'b', alias: 'Beto', esHost: false, avatarColorIndex: 2),
  ];
  return MockPartidaController(
    pin: '1234',
    nombreSala: 'Test',
    jugadores: jugadores,
    categorias: const ['Mal Menor'],
    tiempoDebateSeg: tiempoSeg,
    uidLocal: 'h',
    hostId: 'h',
    modosActivos: const {ModoJuego.debateAbsurdo},
    random: Random(7),
  )..iniciarPartida();
}

/// Avanza el reloj en pasos de 100 ms para que cada frame monte los widgets
/// que arrancan sus propios timers (p. ej. el duelo de turnos).
Future<void> _avanzar(WidgetTester tester, Duration total) async {
  const paso = Duration(milliseconds: 100);
  for (var t = Duration.zero; t < total; t += paso) {
    await tester.pump(paso);
  }
}

void main() {
  test('precarga 5 rondas con 1 defensor, 1 detractor y rotación', () {
    final c = _crearPartida();
    expect(c.rondas.length, 5);
    for (final r in c.rondas.values) {
      expect(r.defensorId, isNot(r.detractorId));
      expect(r.publicoIds.length, 1);
    }
    // El anfitrión vive los tres roles en las rondas 1-3.
    expect(c.rondas[1]!.roles['h'], RolJugador.defensor);
    expect(c.rondas[2]!.roles['h'], RolJugador.detractor);
    expect(c.rondas[3]!.roles['h'], RolJugador.publico);
    // Prioriza la categoría elegida en la ronda 1.
    expect(c.rondas[1]!.categoria, 'Mal Menor');
    c.dispose();
  });

  testWidgets('FSM completa: roles → debate → votacion → resultados', (
    tester,
  ) async {
    final c = _crearPartida(tiempoSeg: 2);
    expect(c.faseActual, FaseJuego.roles);

    c.iniciarDebate();
    expect(c.faseActual, FaseJuego.debate);

    // El reloj del anfitrión cierra el debate solo (tiempo + gracia).
    await tester.pump(const Duration(milliseconds: 3600));
    expect(c.faseActual, FaseJuego.votacion);

    // Ronda 1: el anfitrión es defensor, el único público es un bot.
    await tester.pump(const Duration(seconds: 4));
    expect(c.faseActual, FaseJuego.resultados);
    expect(c.rondaEnCurso.resultado, isNotNull);
    expect(c.rondaEnCurso.votos.length, 1);

    // Ronda 3: el anfitrión es público y su voto cierra la votación.
    c.siguienteRonda();
    c.iniciarDebate();
    c.cerrarDebate();
    await tester.pump(const Duration(seconds: 4));
    c.siguienteRonda();
    expect(c.rondaActual, 3);
    expect(c.rolLocal, RolJugador.publico);
    c.iniciarDebate();
    c.cerrarDebate();
    c.votar(c.rondaEnCurso.detractorId);
    expect(c.faseActual, FaseJuego.resultados);
    expect(c.rondaEnCurso.resultado!.ganadorId, c.rondaEnCurso.detractorId);
    expect(c.puedeTerminarAnticipado, isTrue);

    c.terminarPartida();
    expect(c.faseActual, FaseJuego.diagnostico);
    c.dispose();
  });

  testWidgets('HoldToRevealCard solo revela mientras se mantiene presionado', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: HoldToRevealCard(child: Text('POSTURA SECRETA'))),
        ),
      ),
    );
    expect(find.text('POSTURA SECRETA'), findsNothing);

    final gesto = await tester.startGesture(
      tester.getCenter(find.byType(HoldToRevealCard)),
    );
    await tester.pump();
    expect(find.text('POSTURA SECRETA'), findsOneWidget);

    await gesto.up();
    await tester.pump();
    expect(find.text('POSTURA SECRETA'), findsNothing);
  });

  testWidgets('SegmentedRoundBar abre la ayuda del modo', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: SegmentedRoundBar(rondaActual: 2, modo: 'debate_absurdo'),
        ),
      ),
    );
    expect(find.text('RONDA 2/5'), findsOneWidget);
    await tester.tap(find.text('?'));
    await tester.pumpAndSettle();
    expect(find.text('Entendido'), findsOneWidget);
  });

  testWidgets('RoomStateRouter recorre la ronda 1 en pantalla de 360x640', (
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
        modos: const {'debate_absurdo'},
        tiempoSeg: 60,
      )
      ..simularJugadorEntrando()
      ..simularJugadorEntrando();

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: RoomStateRouter(lobbyController: lobby),
      ),
    );
    // El modal de instrucciones se abre solo al entrar.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('No volver a mostrar'), findsOneWidget);
    await tester.tap(find.text('Entendido'));
    await tester.pump(const Duration(milliseconds: 400));

    // Secuencia: dilema → 750 ms → rol → 750 ms → duelo (900 ms).
    await _avanzar(tester, const Duration(seconds: 3));
    expect(find.text('DEFENSOR'), findsWidgets);
    expect(find.text('TU POSTURA'), findsNothing); // ya no vive aquí
    expect(find.text('¡LUCÍA ABRE EL DEBATE!'), findsOneWidget);
    expect(
      find.textContaining(RegExp(r'Iniciar debate \([67]s\)')),
      findsOneWidget,
    );

    await tester.tap(find.textContaining('Iniciar debate'));
    await tester.pump();
    expect(find.text('TELÉFONOS ABAJO.'), findsOneWidget);
    expect(find.text('01:00'), findsOneWidget);

    await tester.ensureVisible(find.text('Cerrar debate y votar'));
    await tester.tap(find.text('Cerrar debate y votar'));
    await tester.pump();
    expect(find.text('EL PÚBLICO DELIBERA'), findsOneWidget);

    await tester.pump(const Duration(seconds: 4)); // votos de bots
    expect(find.text('EL PÚBLICO HA HABLADO'), findsOneWidget);
    expect(find.text('Siguiente ronda'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
  });

  test('regla de assets: avatares y categorías solo usan pensadores/', () {
    expect(ThinkerAvatars.all.length, 14);
    for (final t in ThinkerAvatars.all) {
      expect(t.assetPath, startsWith('assets/images/pensadores/'));
      expect(File(t.assetPath).existsSync(), isTrue, reason: t.assetPath);
    }
    for (final c in GameCategories.all) {
      expect(c.assetPath, startsWith('assets/images/pensadores/'));
      expect(File(c.assetPath).existsSync(), isTrue, reason: c.assetPath);
    }
    // Ningún archivo fuera del diagnóstico referencia personajes/.
    final usos = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((f) => f.path.endsWith('.dart'))
        .where((f) => !f.path.contains('diagnosis'))
        .where(
          (f) => f.readAsStringSync().contains("'assets/images/personajes/"),
        )
        .map((f) => f.path)
        .toList();
    expect(usos, isEmpty);
  });

  testWidgets('HomeScreen abre los modales informativos', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: HomeScreen(controller: MockLobbyController())),
    );
    await tester.tap(find.text('Acerca de este juego'));
    await tester.pumpAndSettle();
    expect(find.text('ACERCA DE ESTE JUEGO'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Desarrolladores'));
    await tester.pumpAndSettle();
    expect(find.text('DESARROLLADORES'), findsOneWidget);
  });

  testWidgets('votación del público marca SELECCIONADO a 360x640', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = _crearPartida();
    // Avanza a la ronda 3, donde el anfitrión es público.
    for (var r = 1; r <= 2; r++) {
      c.iniciarDebate();
      c.cerrarDebate();
      await tester.pump(const Duration(seconds: 4));
      c.siguienteRonda();
    }
    c.iniciarDebate();
    c.cerrarDebate();
    expect(c.rolLocal, RolJugador.publico);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DebateDecisionScreen(controller: c),
      ),
    );
    expect(find.text('SELECCIONADO'), findsNothing);
    await tester.tap(find.text(c.aliasDe(c.rondaEnCurso.defensorId)));
    await tester.pump();
    expect(find.text('SELECCIONADO'), findsOneWidget);
    expect(find.text('Confirmar voto'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  test('cada jugador recibe un avatarColorIndex único de la paleta', () {
    final lobby = MockLobbyController()
      ..crearSala(
        sala: 'Noche',
        hostAlias: 'Lucía',
        categoriasSeleccionadas: const ['Mal Menor'],
        modos: const {'debate_absurdo'},
        tiempoSeg: 60,
      );
    for (var i = 0; i < 5; i++) {
      lobby.simularJugadorEntrando();
    }
    final indices = lobby.jugadores.map((j) => j.avatarColorIndex).toList();
    expect(indices.length, 6);
    expect(indices.toSet().length, indices.length);
    expect(
      indices.every((i) => i >= 0 && i < PlayerAvatarColors.total),
      isTrue,
    );
    expect(PlayerAvatarColors.total, 8);
  });

  testWidgets('DebateRoleScreen: "No volver a mostrar" y auto-inicio a 0 s', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = _crearPartida();
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: ListenableBuilder(
          listenable: c,
          builder: (_, _) => c.faseActual == FaseJuego.roles
              ? DebateRoleScreen(controller: c)
              : DebateTimerScreen(controller: c),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('No volver a mostrar'));
    await tester.pump();
    expect(c.ocultarAyudaDebate, isTrue);
    await tester.tap(find.text('Entendido'));
    await tester.pump(const Duration(milliseconds: 400));

    // Antes del duelo no hay botón.
    expect(find.textContaining('Iniciar debate'), findsNothing);
    await _avanzar(tester, const Duration(milliseconds: 2600));
    expect(find.text('Iniciar debate (7s)'), findsOneWidget);

    // Abrir `?` pausa la cuenta regresiva.
    await _avanzar(tester, const Duration(seconds: 2));
    expect(find.text('Iniciar debate (5s)'), findsOneWidget);
    await tester.tap(find.text('?'));
    await _avanzar(tester, const Duration(seconds: 3));
    expect(find.text('Iniciar debate (5s)'), findsOneWidget);
    await tester.tap(find.text('Entendido'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Iniciar debate (5s)'), findsOneWidget);

    // Al llegar a 0 s pasa sola a la fase `debate`.
    await _avanzar(tester, const Duration(seconds: 5));
    expect(c.faseActual, FaseJuego.debate);
    await tester.pump();
    expect(find.text('TELÉFONOS ABAJO.'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('DebateRoleScreen omite el modal si ya se marcó la preferencia', (
    tester,
  ) async {
    final c = _crearPartida()..ocultarAyudaDebate = true;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DebateRoleScreen(controller: c),
      ),
    );
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Entendido'), findsNothing);
    expect(find.text('EL DILEMA'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('Hold-to-Reveal del público muestra dilema y consejos', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = _crearPartida();
    // Ronda 3: el anfitrión es público.
    for (var r = 1; r <= 2; r++) {
      c.iniciarDebate();
      c.cerrarDebate();
      await tester.pump(const Duration(seconds: 4));
      c.siguienteRonda();
    }
    c.iniciarDebate();
    expect(c.rolLocal, RolJugador.publico);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DebateTimerScreen(controller: c),
      ),
    );
    expect(find.text('MANTÉN PRESIONADO PARA VER EL DILEMA'), findsOneWidget);
    final gesto = await tester.startGesture(
      tester.getCenter(find.byType(HoldToRevealCard)),
    );
    await tester.pump();
    expect(find.text(c.rondaEnCurso.dilema), findsOneWidget);
    expect(
      find.text('Elige a quien argumenta mejor, no a quien tiene razón.'),
      findsOneWidget,
    );
    await gesto.up();
    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('HostSetupScreen: píldora Todas / Desmarcar', (tester) async {
    // Ancho holgado: la fuente de pruebas (Ahem) es mucho más ancha que la real.
    tester.view.physicalSize = const Size(700, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: HostSetupScreen(controller: MockLobbyController()),
      ),
    );
    expect(find.text('1 elegidas'), findsOneWidget);
    await tester.ensureVisible(find.text('Todas'));
    await tester.tap(find.text('Todas'));
    await tester.pump();
    expect(find.text('${GameCategories.all.length} elegidas'), findsOneWidget);
    await tester.tap(find.text('Desmarcar'));
    await tester.pump();
    expect(find.text('0 elegidas'), findsOneWidget);
  });

  for (final tamano in const [Size(360, 640), Size(412, 915)]) {
    testWidgets('HomeScreen ${tamano.width.toInt()}x${tamano.height.toInt()}: '
        '10–12 pensadores fuera de marca, botones y enlaces', (tester) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(controller: MockLobbyController()),
        ),
      );
      await tester.pumpAndSettle();

      final pensadores = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.contains('pensadores/'),
      );
      final n = pensadores.evaluate().length;
      expect(n, inInclusiveRange(10, 12));

      final protegidos = [
        tester.getRect(find.text('ABSURD').first).inflate(40),
        tester.getRect(find.text('Crear Sala')),
        tester.getRect(find.text('Unirse a Sala')),
        tester.getRect(find.text('Acerca de este juego')),
        tester.getRect(find.text('Desarrolladores')),
      ];
      for (final e in pensadores.evaluate()) {
        final r = tester.getRect(find.byWidget(e.widget));
        for (final p in protegidos) {
          expect(r.overlaps(p), isFalse, reason: '$r invade $p');
        }
      }
    });
  }
}
