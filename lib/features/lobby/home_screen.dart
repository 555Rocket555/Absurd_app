import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_info_content.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/app_info_dialog.dart';
import '../../core/widgets/brutalist_card.dart';
import 'data/lobby_controller.dart';
import 'host_setup_screen.dart';
import 'player_join_screen.dart';
import 'widgets/collage_pensadores.dart';

/// Pantalla de inicio. Los 14 pensadores ocupan los tres huecos libres
/// (encima del logo, entre logo y botones, y entre botones y enlaces) con un
/// reparto fijo de [CollageHome]: sin sorteos, timers ni animación de
/// entrada, así que todo aparece en el primer frame.
///
/// Con [soloUnirse] (por defecto en la compilación web) la pantalla funciona
/// como cliente invitado: oculta *Crear Sala*, deja *Unirse a Sala* como
/// acción principal y explica que las salas se crean desde Android.
class HomeScreen extends StatelessWidget {
  final LobbyController controller;

  /// Solo permite unirse a salas existentes (sin crear ni ser anfitrión).
  final bool soloUnirse;

  const HomeScreen({
    super.key,
    required this.controller,
    this.soloUnirse = kIsWeb,
  });

  static const String notaSoloUnirse =
      'Para crear una sala usa la app de Android; aquí puedes unirte con tu PIN.';

  static const EdgeInsets _margenContenido = EdgeInsets.symmetric(
    horizontal: 24,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
          child: Column(
            children: [
              // Jerarquía 3 : 2 : 4 → logo en el tercio superior, botones en
              // el centro-bajo y enlaces anclados abajo. Cada hueco aloja
              // una franja de pensadores.
              const Expanded(
                flex: 3,
                child: FranjaPensadores(filas: CollageHome.superior),
              ),
              const Padding(
                padding: _margenContenido,
                child: _BrandHeaderCard(),
              ),
              const Expanded(
                flex: 2,
                child: FranjaPensadores(filas: CollageHome.media),
              ),
              Padding(
                padding: _margenContenido,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (soloUnirse) ...[
                      BrutalistButton(
                        label: 'Unirse a Sala',
                        isPrimary: true,
                        onPressed: () => _abrirUnirse(context),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        notaSoloUnirse,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                          color: AppColors.obsidian.withValues(alpha: 0.75),
                        ),
                      ),
                    ] else ...[
                      BrutalistButton(
                        label: 'Crear Sala',
                        isPrimary: true,
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  HostSetupScreen(controller: controller),
                            ),
                          );
                        },
                      ),
                      const SizedBox(height: 16),
                      BrutalistButton(
                        label: 'Unirse a Sala',
                        isPrimary: false,
                        onPressed: () => _abrirUnirse(context),
                      ),
                    ],
                  ],
                ),
              ),
              const Expanded(
                flex: 4,
                child: FranjaPensadores(filas: CollageHome.inferior),
              ),
              // Wrap: con texto grande los enlaces bajan de línea en lugar
              // de desbordar.
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  _SubtleLink(
                    label: 'Acerca de este juego',
                    onTap: () => showAppInfoDialog(
                      context: context,
                      titulo: AppInfoContent.acercaTitulo,
                      cuerpo: AppInfoContent.acercaCuerpo,
                    ),
                  ),
                  Text(
                    '·',
                    style: TextStyle(
                      color: AppColors.obsidian.withValues(alpha: 0.6),
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                  _SubtleLink(
                    label: 'Desarrolladores',
                    onTap: () => showAppInfoDialog(
                      context: context,
                      titulo: AppInfoContent.desarrolladoresTitulo,
                      cuerpo: AppInfoContent.desarrolladoresCuerpo,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _abrirUnirse(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => PlayerJoinScreen(controller: controller),
      ),
    );
  }
}

/// Enlace de texto discreto (sin borde ni sombra), estilo "Recordar contraseña".
class _SubtleLink extends StatelessWidget {
  final String label;
  final VoidCallback onTap;

  const _SubtleLink({required this.label, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onTap,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.obsidian,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        minimumSize: const Size(0, 36),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          color: AppColors.obsidian.withValues(alpha: 0.8),
          decoration: TextDecoration.underline,
          decorationColor: AppColors.obsidian.withValues(alpha: 0.5),
        ),
      ),
    );
  }
}

class _BrandHeaderCard extends StatelessWidget {
  const _BrandHeaderCard();

  @override
  Widget build(BuildContext context) {
    return BrutalistCard(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
      shadowOffset: const Offset(6, 6),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'ABSURD',
              style: TextStyle(
                fontSize: 44,
                fontWeight: FontWeight.w900,
                color: AppColors.obsidian,
                letterSpacing: -1.5,
              ),
            ),
            const SizedBox(width: 10),
            Transform.rotate(
              angle: -0.07,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'APP',
                  style: TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w900,
                    color: AppColors.cream,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
