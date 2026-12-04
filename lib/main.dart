import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';

import 'core/theme/app_theme.dart';
import 'features/lobby/data/firebase_lobby_controller.dart';
import 'features/lobby/data/lobby_controller.dart';
import 'features/lobby/data/mock_lobby_controller.dart';
import 'features/lobby/home_screen.dart';
import 'firebase_options.dart';
import 'services/firebase_room_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LobbyController lobby;
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    lobby = FirebaseLobbyController(FirebaseRoomService());
  } catch (e) {
    // Plataformas sin configuración (p. ej. `flutter run -d linux`): modo
    // de un solo dispositivo con jugadores simulados.
    debugPrint('[main] Firebase no disponible ($e): modo simulación.');
    lobby = MockLobbyController();
  }
  runApp(AbsurdApp(lobbyController: lobby));
}

class AbsurdApp extends StatefulWidget {
  /// Sin controlador (pruebas) se usa [MockLobbyController].
  final LobbyController? lobbyController;

  const AbsurdApp({super.key, this.lobbyController});

  @override
  State<AbsurdApp> createState() => _AbsurdAppState();
}

class _AbsurdAppState extends State<AbsurdApp> {
  late final LobbyController _lobbyController =
      widget.lobbyController ?? MockLobbyController();

  @override
  void dispose() {
    _lobbyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Absurd APP',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: HomeScreen(controller: _lobbyController),
    );
  }
}
