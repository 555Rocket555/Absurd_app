import 'package:absurd_app/core/theme/app_theme.dart';
import 'package:absurd_app/features/lobby/data/mock_lobby_controller.dart';
import 'package:absurd_app/features/lobby/home_screen.dart';
import 'package:absurd_app/features/lobby/player_join_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Compilación web como cliente invitado: `HomeScreen(soloUnirse: true)`.
Future<MockLobbyController> _montar(
  WidgetTester tester, {
  required bool soloUnirse,
}) async {
  tester.view.physicalSize = const Size(360, 640);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  final lobby = MockLobbyController();
  addTearDown(lobby.dispose);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.lightTheme,
      home: HomeScreen(controller: lobby, soloUnirse: soloUnirse),
    ),
  );
  await tester.pump();
  return lobby;
}

void main() {
  testWidgets('soloUnirse: oculta Crear Sala, muestra la nota y no desborda '
      'a 360x640', (tester) async {
    await _montar(tester, soloUnirse: true);
    expect(find.text('Crear Sala'), findsNothing);
    expect(find.text('Unirse a Sala'), findsOneWidget);
    expect(find.text(HomeScreen.notaSoloUnirse), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('Unirse a Sala'));
    await tester.pumpAndSettle();
    expect(find.byType(PlayerJoinScreen), findsOneWidget);
  });

  testWidgets('móvil (soloUnirse: false): mantiene los dos botones', (
    tester,
  ) async {
    await _montar(tester, soloUnirse: false);
    expect(find.text('Crear Sala'), findsOneWidget);
    expect(find.text('Unirse a Sala'), findsOneWidget);
    expect(find.text(HomeScreen.notaSoloUnirse), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('fuera de web el valor por defecto es false', () {
    expect(HomeScreen(controller: MockLobbyController()).soloUnirse, isFalse);
  });
}
