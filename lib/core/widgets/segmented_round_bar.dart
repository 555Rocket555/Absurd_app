import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'brutalist_button.dart';
import 'brutalist_card.dart';

/// Ficha de ayuda rápida de cada modo (se muestra con el botón `?`).
class ModoJuegoInfo {
  final String id;
  final String titulo;
  final String resumen;
  final List<String> reglas;

  const ModoJuegoInfo({
    required this.id,
    required this.titulo,
    required this.resumen,
    required this.reglas,
  });

  static const debateAbsurdo = ModoJuegoInfo(
    id: 'debate_absurdo',
    titulo: 'DEBATE ABSURDO',
    resumen:
        'Dos jugadores defienden a muerte posturas opuestas. El resto juzga.',
    reglas: [
      'Lee el dilema y tu rol. El duelo de turnos decide quién abre el debate.',
      'Teléfonos abajo: mantén presionada la pantalla para ver tu postura secreta (o el dilema y consejos, si eres público).',
      'Cuando suene el tiempo, el público vota en secreto quién argumentó mejor.',
    ],
  );

  static const senalados = ModoJuegoInfo(
    id: 'senalados',
    titulo: 'SEÑALADOS',
    resumen: 'Todos enfrentan el mismo dilema y señalan a quien mejor encaja.',
    reglas: [
      'Lee el dilema y vota en secreto, por instinto, antes de hablar.',
      'Careo de 13 s: justifiquen su voto (o su inocencia) sin saber aún quién fue el más señalado.',
      'Cuando todos estén listos, o se acabe el tiempo, se revela al más señalado.',
    ],
  );

  static ModoJuegoInfo de(String modo) =>
      modo == senalados.id ? senalados : debateAbsurdo;
}

/// Muestra la ayuda rápida del modo activo sin sacar al jugador de la ronda.
///
/// Si se pasa [onNoVolverAMostrar], el modal incluye la casilla
/// "No volver a mostrar" (estado inicial: [noVolverAMostrar]) y notifica cada
/// cambio para que el llamador guarde la preferencia de sesión.
Future<void> showModeHelpDialog(
  BuildContext context,
  String modo, {
  bool noVolverAMostrar = false,
  ValueChanged<bool>? onNoVolverAMostrar,
}) {
  final info = ModoJuegoInfo.de(modo);
  var marcado = noVolverAMostrar;
  return showDialog<void>(
    context: context,
    barrierColor: AppColors.obsidian.withValues(alpha: 0.65),
    builder: (context) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24),
        // Scroll de seguridad: en pantallas de 640 px (o con texto grande)
        // las reglas + la casilla pueden superar el alto disponible.
        child: SingleChildScrollView(
          child: BrutalistCard(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  info.titulo,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.3,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  info.resumen,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 14),
                for (var i = 0; i < info.reglas.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: AppColors.obsidian,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${i + 1}',
                            style: const TextStyle(
                              color: AppColors.cream,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            info.reglas[i],
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              height: 1.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                if (onNoVolverAMostrar != null)
                  StatefulBuilder(
                    builder: (context, setLocal) => _CasillaNoVolverAMostrar(
                      marcado: marcado,
                      onChanged: (v) {
                        setLocal(() => marcado = v);
                        onNoVolverAMostrar(v);
                      },
                    ),
                  ),
                const SizedBox(height: 8),
                BrutalistButton(
                  label: 'Entendido',
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Casilla neobrutalista compacta (sin `Checkbox` de Material para no heredar
/// colores del tema).
class _CasillaNoVolverAMostrar extends StatelessWidget {
  final bool marcado;
  final ValueChanged<bool> onChanged;

  const _CasillaNoVolverAMostrar({
    required this.marcado,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: marcado,
      label: 'No volver a mostrar',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!marcado),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Container(
                width: 20,
                height: 20,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: marcado ? AppColors.obsidian : AppColors.cream,
                  borderRadius: BorderRadius.circular(5),
                  border: Border.all(color: AppColors.obsidian, width: 2),
                ),
                child: marcado
                    ? const Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: AppColors.cream,
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              const Flexible(
                child: Text(
                  'No volver a mostrar',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Barra superior de partida: 5 bloques de progreso, insignia del modo activo
/// y botón `?` de ayuda rápida.
class SegmentedRoundBar extends StatelessWidget {
  /// Ronda en curso (1..[totalRondas]).
  final int rondaActual;
  final int totalRondas;

  /// `debate_absurdo` | `senalados` (valor de `estado/modo_ronda_actual`).
  final String modo;

  /// Invierte la paleta para pantallas con lienzo `Obsidian` (temporizador).
  final bool sobreFondoOscuro;

  /// Si es `null`, el botón `?` abre [showModeHelpDialog].
  final VoidCallback? onAyuda;

  const SegmentedRoundBar({
    super.key,
    required this.rondaActual,
    required this.modo,
    this.totalRondas = 5,
    this.sobreFondoOscuro = false,
    this.onAyuda,
  });

  @override
  Widget build(BuildContext context) {
    final fg = sobreFondoOscuro ? AppColors.cream : AppColors.obsidian;
    final info = ModoJuegoInfo.de(modo);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'RONDA $rondaActual/$totalRondas',
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(width: 10),
            // Expanded + Align: la insignia usa todo el hueco hasta el `?`
            // (con Flexible + Spacer solo tenía la mitad y se truncaba).
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: sobreFondoOscuro
                        ? AppColors.lavender
                        : AppColors.obsidian,
                    borderRadius: BorderRadius.circular(50),
                  ),
                  child: Text(
                    info.titulo,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: sobreFondoOscuro
                          ? AppColors.obsidian
                          : AppColors.cream,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Semantics(
              button: true,
              label: 'Ayuda rápida del modo ${info.titulo}',
              child: GestureDetector(
                onTap: onAyuda ?? () => showModeHelpDialog(context, modo),
                child: Container(
                  width: 34,
                  height: 34,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: sobreFondoOscuro
                        ? AppColors.lavender
                        : AppColors.cream,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.obsidian, width: 2.5),
                  ),
                  child: const Text(
                    '?',
                    style: TextStyle(
                      color: AppColors.obsidian,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      height: 1.0,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: List.generate(totalRondas, (i) {
            final numero = i + 1;
            final bool completada = numero < rondaActual;
            final bool actual = numero == rondaActual;

            final Color relleno;
            if (completada) {
              relleno = fg;
            } else if (actual) {
              relleno = sobreFondoOscuro ? AppColors.lavender : AppColors.cream;
            } else {
              relleno = Colors.transparent;
            }

            return Expanded(
              child: Padding(
                padding: EdgeInsets.only(right: i < totalRondas - 1 ? 6 : 0),
                child: Container(
                  height: 12,
                  decoration: BoxDecoration(
                    color: relleno,
                    borderRadius: BorderRadius.circular(4),
                    border: Border.all(
                      color: (completada || actual)
                          ? fg
                          : fg.withValues(alpha: 0.35),
                      width: actual ? 2.5 : 2,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ],
    );
  }
}
