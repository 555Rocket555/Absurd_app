import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:absurd_app/core/constants/app_colors.dart';
import 'package:absurd_app/core/constants/player_avatar_colors.dart';
import 'package:absurd_app/core/widgets/brutalist_card.dart';
import 'package:absurd_app/core/widgets/carga_game_master.dart';
import 'package:absurd_app/core/widgets/pensador_rotativo.dart';
import 'package:absurd_app/core/widgets/hold_to_reveal_card.dart';
import 'package:absurd_app/core/widgets/illustration_medallion.dart';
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
import 'package:absurd_app/features/lobby/widgets/collage_pensadores.dart';
import 'package:absurd_app/services/llm_game_master_service.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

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
    // onTapDown se dispara tras kPressTimeout (~100 ms).
    await tester.pump(kPressTimeout);
    expect(find.text('POSTURA SECRETA'), findsOneWidget);

    await gesto.up();
    await tester.pump();
    expect(find.text('POSTURA SECRETA'), findsNothing);
  });

  testWidgets('HoldToRevealCard sigue revelado tras la pulsación larga', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: HoldToRevealCard(child: Text('POSTURA SECRETA'))),
        ),
      ),
    );
    final gesto = await tester.startGesture(
      tester.getCenter(find.byType(HoldToRevealCard)),
    );
    await tester.pump(kPressTimeout);
    expect(find.text('POSTURA SECRETA'), findsOneWidget);

    // Cruza el umbral de long press (tap cancelado → onLongPressStart).
    await tester.pump(kLongPressTimeout);
    await tester.pump(const Duration(seconds: 2));
    expect(find.text('POSTURA SECRETA'), findsOneWidget);

    await gesto.up(); // onLongPressEnd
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
    expect(find.text('Iniciar debate'), findsOneWidget);

    await tester.tap(find.text('Iniciar debate'));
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

  testWidgets(
    'DebateRoleScreen: "No volver a mostrar" y sin cuenta regresiva',
    (tester) async {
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

      // Habilitado desde el primer instante, sin segundos en la etiqueta.
      expect(find.text('Iniciar debate'), findsOneWidget);
      expect(find.textContaining(RegExp(r'\(\d+s\)')), findsNothing);

      // Aunque pase mucho tiempo, el debate no arranca solo.
      await _avanzar(tester, const Duration(seconds: 15));
      expect(c.faseActual, FaseJuego.roles);
      expect(find.text('Iniciar debate'), findsOneWidget);

      await tester.tap(find.text('Iniciar debate'));
      await tester.pump();
      expect(c.faseActual, FaseJuego.debate);
      expect(find.text('TELÉFONOS ABAJO.'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      c.dispose();
    },
  );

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

  testWidgets('Hold-to-Reveal del público: candado → tarjeta → candado', (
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
    // Bloque superior fijo.
    expect(find.text('RONDA 3/5'), findsOneWidget);
    expect(find.text('DEBATE ABSURDO'), findsOneWidget);
    expect(find.text('Debate en curso. Mírense a los ojos.'), findsOneWidget);
    expect(find.text('01:00'), findsOneWidget);
    // Estado oculto: candado + instrucción, igual para toda la mesa.
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);
    expect(find.text('MANTÉN PARA REVELAR TU POSTURA'), findsOneWidget);
    expect(find.text('Mantén tu pantalla oculta de los demás'), findsOneWidget);
    expect(find.text(c.rondaEnCurso.dilema), findsNothing);

    final gesto = await tester.startGesture(
      tester.getCenter(find.byType(HoldToRevealCard)),
    );
    // onTapDown se dispara tras kPressTimeout (~100 ms).
    await tester.pump(kPressTimeout);
    expect(find.byIcon(Icons.lock_rounded), findsNothing);
    expect(find.text('EL DILEMA'), findsOneWidget);
    expect(find.text(c.rondaEnCurso.dilema), findsOneWidget);
    expect(find.text('ERES PÚBLICO · TU ROL'), findsOneWidget);
    expect(
      find.text('Elige a quien argumenta mejor, no a quien tiene razón.'),
      findsOneWidget,
    );
    // El cronómetro sigue visible mientras se revela.
    expect(find.text('TELÉFONOS ABAJO.'), findsOneWidget);
    expect(tester.takeException(), isNull);
    // La tarjeta crema ocupa todo el bloque Hold-to-Reveal.
    final zona = tester.getRect(find.byType(HoldToRevealCard));
    final tarjeta = tester.getRect(
      find
          .ancestor(
            of: find.text('EL DILEMA'),
            matching: find.byWidgetPredicate(
              (w) =>
                  w is Container &&
                  w.decoration is BoxDecoration &&
                  (w.decoration! as BoxDecoration).color == AppColors.cream,
            ),
          )
          .first,
    );
    expect(tarjeta, zona);

    await gesto.up();
    await tester.pump();
    expect(find.text(c.rondaEnCurso.dilema), findsNothing);
    expect(find.byIcon(Icons.lock_rounded), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  for (final tam in const [Size(360, 640), Size(411, 891)]) {
    testWidgets('TELÉFONOS ABAJO. muestra el medallón de pensadores en reversa '
        '(${tam.width.toInt()}x${tam.height.toInt()})', (tester) async {
      tester.view.physicalSize = tam;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final c = _crearPartida()..iniciarDebate();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: DebateTimerScreen(controller: c),
        ),
      );
      expect(tester.takeException(), isNull);

      final medallon = find.byType(PensadorRotativo);
      expect(medallon, findsOneWidget);
      final pr = tester.widget<PensadorRotativo>(medallon);
      expect(pr.reverse, isTrue);
      expect(pr.intervalo, PensadorRotativo.intervaloCarga);

      // Tamaño 76–84 px según el alto de pantalla.
      final rect = tester.getRect(medallon);
      expect(rect.width, tam.height < 760 ? 76 : 84);
      expect(rect.height, rect.width);

      // Pegado encima de la tarjeta lila del cronómetro.
      final tarjetaLila = find.byWidgetPredicate(
        (w) => w is BrutalistCard && w.backgroundColor == AppColors.lavender,
      );
      expect(tarjetaLila, findsOneWidget);
      final cronometro = tester.getRect(tarjetaLila);

      // La tarjeta lila solo lleva los dígitos: sin "Abre:" ni barra.
      expect(
        find.descendant(of: tarjetaLila, matching: find.byType(Text)),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: tarjetaLila,
          matching: find.byType(FractionallySizedBox),
        ),
        findsNothing,
      );
      final digitos = tester.getRect(
        find.descendant(of: tarjetaLila, matching: find.byType(Text)),
      );
      expect((digitos.center.dx - cronometro.center.dx).abs(), lessThan(4));
      expect((digitos.center.dy - cronometro.center.dy).abs(), lessThan(4));

      // "ABRE: <ALIAS>" en el encabezado: debajo del subtítulo, encima del
      // medallón, mismo estilo que el título salvo el color lavanda.
      final alias = c.aliasDe(c.rondaEnCurso.primerOradorId!).toUpperCase();
      final abre = find.text('ABRE: $alias');
      expect(abre, findsOneWidget);
      final titulo = tester.widget<Text>(find.text('TELÉFONOS ABAJO.'));
      final estiloAbre = tester.widget<Text>(abre).style!;
      expect(estiloAbre, titulo.style!.copyWith(color: AppColors.lavender));
      final rAbre = tester.getRect(abre);
      final rSub = tester.getRect(
        find.text('Debate en curso. Mírense a los ojos.'),
      );
      expect(rAbre.top, greaterThanOrEqualTo(rSub.bottom));
      expect(rAbre.left, rSub.left);
      expect(rAbre.bottom, lessThanOrEqualTo(rect.top));
      expect(
        find.ancestor(of: abre, matching: find.byType(DecoratedBox)),
        findsNothing,
      );

      // El Hold-to-Reveal conserva alto suficiente para leer la tarjeta.
      final zona = tester.getRect(find.byType(HoldToRevealCard));
      expect(zona.height, greaterThanOrEqualTo(tam.height < 760 ? 135 : 370));
      expect(rect.bottom, lessThanOrEqualTo(cronometro.top));
      expect(cronometro.top - rect.bottom, lessThanOrEqualTo(8));
      expect((rect.center.dx - cronometro.center.dx).abs(), lessThan(1));

      // El hijo vigente del AnimatedSwitcher es el último de su pila
      // (el saliente puede seguir montado un frame tras el fundido).
      String actual() => tester
          .widgetList<IllustrationMedallion>(
            find.descendant(
              of: medallon,
              matching: find.byType(IllustrationMedallion),
            ),
          )
          .last
          .assetPath;

      // Del último al primero y vuelta al último.
      final todos = ThinkerAvatars.all;
      expect(actual(), todos.last.assetPath);
      for (var i = todos.length - 2; i >= 0; i--) {
        await tester.pump(PensadorRotativo.intervaloCarga);
        expect(actual(), todos[i].assetPath, reason: 'paso hacia $i');
        expect(tester.takeException(), isNull);
      }
      await tester.pump(PensadorRotativo.intervaloCarga);
      expect(actual(), todos.last.assetPath);

      // Revelar no provoca overflow y al soltar el recorrido sigue
      // donde iba (el medallón conserva su estado).
      final gesto = await tester.startGesture(
        tester.getCenter(find.byType(HoldToRevealCard)),
      );
      await tester.pump(kPressTimeout);
      expect(find.text('EL DILEMA'), findsOneWidget);
      expect(tester.takeException(), isNull);
      // Revelada, la tarjeta crema tiene alto de sobra (en compacto el
      // medallón se pliega y le cede su espacio).
      expect(
        tester.getRect(find.byType(HoldToRevealCard)).height,
        greaterThanOrEqualTo(tam.height < 760 ? 215 : 370),
      );
      await gesto.up();
      await tester.pump(PensadorRotativo.fundido);
      expect(actual(), todos.last.assetPath);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox());
      c.dispose();
    });
  }

  testWidgets('Hold-to-Reveal del defensor muestra dilema, postura y consejo', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final c = _crearPartida()..iniciarDebate();
    expect(c.rolLocal, RolJugador.defensor);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: DebateTimerScreen(controller: c),
      ),
    );
    expect(find.text('Cerrar debate y votar'), findsOneWidget);
    // Camus estático ya no está: lo reemplaza el medallón rotativo.
    expect(
      find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.endsWith('camus.png'),
      ),
      findsNothing,
    );
    expect(find.byType(PensadorRotativo), findsOneWidget);

    final gesto = await tester.startGesture(
      tester.getCenter(find.byType(HoldToRevealCard)),
    );
    // onTapDown se dispara tras kPressTimeout (~100 ms).
    await tester.pump(kPressTimeout);
    expect(find.text('EL DILEMA'), findsOneWidget);
    expect(find.text('ERES DEFENSOR · TU POSTURA'), findsOneWidget);
    expect(find.text(c.rondaEnCurso.posturaA!), findsOneWidget);
    expect(
      find.text('Defiéndela a muerte. No importa lo que pienses de verdad.'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    // Un gesto cancelado por el sistema también oculta.
    await gesto.cancel();
    await tester.pump();
    expect(find.text('ERES DEFENSOR · TU POSTURA'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    c.dispose();
  });

  testWidgets('CargaGameMasterScreen rota pensadores cada 1.3 s', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: CargaGameMasterScreen(titulo: 'CARGANDO')),
    );
    String assetActual() {
      final img = tester.widget<Image>(
        find
            .descendant(
              of: find.byType(PensadorRotativo),
              matching: find.byType(Image),
            )
            .last,
      );
      return (img.image as AssetImage).assetName;
    }

    final vistos = <String>{assetActual()};
    for (var i = 0; i < 4; i++) {
      await tester.pump(PensadorRotativo.intervaloCarga);
      await tester.pump(const Duration(milliseconds: 400));
      vistos.add(assetActual());
    }
    // Nunca repite el inmediato anterior: 5 frames → varios pensadores.
    expect(vistos.length, greaterThan(1));
    expect(
      find.text('El Game Master está pensando. Nadie toque nada.'),
      findsOneWidget,
    );

    // Al desmontar se cancela el Timer.periodic (no quedan timers vivos).
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('RoomStateRouter mantiene la carga al menos 2.6 s (2 ciclos)', (
    tester,
  ) async {
    final respuesta = Completer<http.Response>();
    final lobby = _LobbyConApiLenta(respuesta.future)
      ..crearSala(
        sala: 'Noche',
        hostAlias: 'Lucía',
        categoriasSeleccionadas: const ['Mal Menor'],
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
    expect(find.byType(CargaGameMasterScreen), findsOneWidget);
    expect(find.byType(PensadorRotativo), findsOneWidget);

    // La API responde casi al instante...
    await tester.pump(const Duration(milliseconds: 100));
    respuesta.complete(
      _completion({
        'dilema': 'Que el microondas de la oficina tenga turnos por sorteo.',
        'postura_defensor': 'El sorteo es la única democracia real.',
        'postura_detractor': 'Mi sopa no depende de la suerte.',
      }),
    );
    await tester.pump();
    await tester.pump();
    expect(lobby.partida!.faseActual, FaseJuego.roles);

    // ...pero la carga sigue visible hasta cumplir el mínimo.
    expect(
      RoomStateRouter.duracionMinimaCarga,
      PensadorRotativo.intervaloCarga * 2,
    );
    await tester.pump(const Duration(milliseconds: 2300));
    expect(find.byType(CargaGameMasterScreen), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump();
    expect(find.byType(CargaGameMasterScreen), findsNothing);
    expect(find.byType(DebateRoleScreen), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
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

  for (final tamano in const [Size(360, 640), Size(390, 844), Size(412, 915)]) {
    testWidgets('HomeScreen ${tamano.width.toInt()}x${tamano.height.toInt()}: '
        '14 pensadores fijos en el primer frame, sin tapar marca ni botones', (
      tester,
    ) async {
      tester.view.physicalSize = tamano;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.lightTheme,
          home: HomeScreen(controller: MockLobbyController()),
        ),
      );
      // Sin timers ni animaciones de entrada: nada pendiente tras 1 frame.
      expect(tester.binding.transientCallbackCount, 0);

      final pensadores = find.byWidgetPredicate(
        (w) =>
            w is Image &&
            w.image is AssetImage &&
            (w.image as AssetImage).assetName.contains('pensadores/'),
      );
      final imagenes = pensadores.evaluate().toList();
      // Los 14 retratos, sin repetir.
      expect(imagenes.length, 14);
      expect(CollageHome.todas.length, 14);
      expect(
        imagenes
            .map((e) => ((e.widget as Image).image as AssetImage).assetName)
            .toSet()
            .length,
        14,
      );

      // Zonas protegidas: tarjeta de marca, bloque de botones y enlaces.
      final tarjeta = tester.getRect(
        find.ancestor(
          of: find.text('ABSURD'),
          matching: find.byType(BrutalistCard),
        ),
      );
      final botones = tester
          .getRect(find.text('Crear Sala'))
          .expandToInclude(tester.getRect(find.text('Unirse a Sala')))
          .inflate(16);
      final enlaces = tester
          .getRect(find.text('Acerca de este juego'))
          .expandToInclude(tester.getRect(find.text('Desarrolladores')));
      final protegidos = [tarjeta, botones, enlaces];

      final cajas = <Rect>[];
      final lados = <double>[];
      final pantalla = Offset.zero & tamano;
      for (final e in imagenes) {
        // Caja envolvente real (ya girada) a partir de las 4 esquinas.
        final box = e.renderObject! as RenderBox;
        final esquinas = [
          Offset.zero,
          Offset(box.size.width, 0),
          Offset(0, box.size.height),
          Offset(box.size.width, box.size.height),
        ].map(box.localToGlobal).toList();
        final caja = Rect.fromLTRB(
          esquinas.map((o) => o.dx).reduce(min),
          esquinas.map((o) => o.dy).reduce(min),
          esquinas.map((o) => o.dx).reduce(max),
          esquinas.map((o) => o.dy).reduce(max),
        );
        for (final p in protegidos) {
          expect(caja.overlaps(p), isFalse, reason: '$caja invade $p');
        }
        // Completamente en pantalla.
        expect(pantalla.intersect(caja), caja);
        cajas.add(caja);
        lados.add(box.size.width);
      }
      // Ninguno pegado a otro: al menos 10 dp de aire entre cajas giradas.
      for (var i = 0; i < cajas.length; i++) {
        for (var j = i + 1; j < cajas.length; j++) {
          expect(
            cajas[i].inflate(5).overlaps(cajas[j].inflate(5)),
            isFalse,
            reason: '${cajas[i]} pegado a ${cajas[j]}',
          );
        }
      }
      // Tamaños marcadamente distintos.
      lados.sort();
      expect(lados.last / lados.first, greaterThan(1.5));
      debugPrint(
        'collage ${tamano.width.toInt()}x${tamano.height.toInt()}: '
        '${lados.first.toStringAsFixed(0)}–${lados.last.toStringAsFixed(0)} dp',
      );
    });
  }
}

http.Response _completion(Object contenido) => http.Response.bytes(
  utf8.encode(
    jsonEncode({
      'choices': [
        {
          'message': {'role': 'assistant', 'content': jsonEncode(contenido)},
        },
      ],
    }),
  ),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Lobby cuyo Game Master responde cuando el test completa [respuesta].
class _LobbyConApiLenta extends MockLobbyController {
  final Future<http.Response> respuesta;
  MockPartidaController? partida;

  _LobbyConApiLenta(this.respuesta);

  @override
  MockPartidaController crearPartida() => partida = MockPartidaController(
    pin: pin,
    nombreSala: 'Noche',
    jugadores: jugadores,
    categorias: const ['Mal Menor'],
    modosActivos: const {ModoJuego.debateAbsurdo},
    tiempoDebateSeg: 60,
    uidLocal: jugadores.first.uid,
    hostId: jugadores.first.uid,
    gameMaster: LlmGameMasterService(
      cliente: MockClient((_) => respuesta),
      random: Random(1),
      groqApiKey: 'gsk_test',
      openRouterApiKey: '',
    ),
  );
}
