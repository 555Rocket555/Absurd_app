import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/hold_to_reveal_card.dart';
import '../../core/widgets/pensador_rotativo.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../../core/widgets/waiting_host_banner.dart';
import '../game_router/data/partida_controller.dart';
import 'debate_role_screen.dart' show textoCompanero;
import 'widgets/debate_role_visuals.dart';

/// Fase `debate`: lienzo `Obsidian` ("Teléfonos abajo") con cuenta regresiva.
///
/// Bloque superior fijo: barra de ronda, título, subtítulo, `ABRE: <alias>`
/// en `Lavender`, medallón rotativo de pensadores (del último al primero)
/// pegado encima de la tarjeta `Lavender` del cronómetro (solo dígitos).
/// Mitad inferior: superficie Hold-to-Reveal idéntica para toda la mesa (candado);
/// mientras se mantiene presionada muestra una tarjeta `Cream` con el dilema,
/// la postura (o el rol de jurado) y los consejos del rol.
///
/// El tiempo restante se calcula localmente a partir de `tiempo_inicio_fase`;
/// nada se escribe cada segundo. Al llegar a 00:00 vibra con
/// `HapticFeedback.heavyImpact()`.
class DebateTimerScreen extends StatefulWidget {
  final PartidaController controller;

  const DebateTimerScreen({super.key, required this.controller});

  @override
  State<DebateTimerScreen> createState() => _DebateTimerScreenState();
}

class _DebateTimerScreenState extends State<DebateTimerScreen> {
  Timer? _ticker;
  bool _vibrado = false;

  /// Mientras se mantiene el Hold-to-Reveal en pantallas bajas, la
  /// ilustración cede su alto a la tarjeta para que se lea sin escalar.
  bool _revelando = false;

  /// Por debajo de este alto lógico el medallón usa su tamaño compacto y se
  /// oculta mientras se revela.
  static const double altoPantallaCompacta = 760;

  /// Estilo del título "TELÉFONOS ABAJO."; la línea "ABRE: ..." lo copia
  /// cambiando solo el color.
  static const TextStyle estiloTitulo = TextStyle(
    color: AppColors.cream,
    fontSize: 28,
    fontWeight: FontWeight.w900,
    letterSpacing: -1.0,
    height: 1.0,
  );

  /// Diámetro del medallón de pensadores (compacto / normal).
  static const double medallonCompacto = 76;
  static const double medallonNormal = 84;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (!mounted) return;
      if (widget.controller.segundosRestantes() == 0 && !_vibrado) {
        _vibrado = true;
        HapticFeedback.heavyImpact();
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _formato(int seg) {
    final m = (seg ~/ 60).toString().padLeft(2, '0');
    final s = (seg % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final ronda = c.rondaEnCurso;
    final rol = c.rolLocal;
    final visual = RolVisual.de(rol);
    final bool esDebatiente = rol != RolJugador.publico;
    final int restantes = c.segundosRestantes();
    final String primerOrador = ronda.primerOradorId == null
        ? ''
        : c.aliasDe(ronda.primerOradorId!);
    final String postura =
        (rol == RolJugador.defensor ? ronda.posturaA : ronda.posturaB) ?? '';
    final bool compacta =
        MediaQuery.sizeOf(context).height < altoPantallaCompacta;
    final bool plegarIlustracion = _revelando && compacta;

    return Scaffold(
      backgroundColor: AppColors.obsidian,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: SegmentedRoundBar(
                rondaActual: c.rondaActual,
                totalRondas: PartidaController.totalRondas,
                modo: c.modoRondaActual,
                sobreFondoOscuro: true,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('TELÉFONOS ABAJO.', style: estiloTitulo),
                  const SizedBox(height: 2),
                  Text(
                    'Debate en curso. Mírense a los ojos.',
                    style: TextStyle(
                      color: AppColors.cream.withValues(alpha: 0.75),
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  // Quién abre el debate: mismo estilo que el título, solo
                  // cambia el color. Sin fondo ni contorno.
                  if (primerOrador.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'ABRE: ${primerOrador.toUpperCase()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: estiloTitulo.copyWith(color: AppColors.lavender),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Bloque superior compacto: el medallón va pegado al
                    // cronómetro con alto fijo, así todo el alto sobrante es
                    // para el Hold-to-Reveal. En pantallas compactas se
                    // oculta mientras se revela; Offstage conserva su estado
                    // para que el recorrido no se reinicie al soltar.
                    Offstage(
                      offstage: plegarIlustracion,
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Center(
                          child: PensadorRotativo(
                            size: compacta ? medallonCompacto : medallonNormal,
                            intervalo: PensadorRotativo.intervaloCarga,
                            reverse: true,
                          ),
                        ),
                      ),
                    ),
                    _TarjetaCronometro(
                      texto: restantes == 0 ? '¡TIEMPO!' : _formato(restantes),
                    ),
                    SizedBox(height: compacta ? 10 : 12),
                    // Superficie idéntica para toda la mesa: desde fuera no
                    // se distingue quién es debatiente y quién público.
                    Expanded(
                      flex: 3,
                      child: HoldToRevealCard(
                        key: ValueKey('reveal_$rol'),
                        sobreFondoOscuro: true,
                        expandir: true,
                        alturaMinima: 0,
                        onRevealChanged: (v) => setState(() => _revelando = v),
                        child: _RevelarRol(
                          dilema: ronda.dilema,
                          etiquetaRol: esDebatiente
                              ? 'ERES ${visual.titulo} · TU POSTURA'
                              : 'ERES PÚBLICO · TU ROL',
                          textoRol: esDebatiente
                              ? postura
                              : RolVisual.publico.descripcion,
                          companero: textoCompanero(c),
                          consejos: esDebatiente
                              ? consejosDebatiente
                              : consejosJurado,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              child: c.esHostLocal
                  ? BrutalistButton(
                      label: 'Cerrar debate y votar',
                      icon: Icons.how_to_vote_outlined,
                      isPrimary: false,
                      onPressed: c.cerrarDebate,
                    )
                  : const EsperandoAnfitrionBanner(
                      texto: 'La votación empieza al terminar el tiempo.',
                      sobreFondoOscuro: true,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Consejo guía de Defensor/Detractor (el que ya acompañaba a la postura).
const List<String> consejosDebatiente = [
  'Defiéndela a muerte. No importa lo que pienses de verdad.',
];

/// Consejos fijos de jurado para el Público.
const List<String> consejosJurado = [
  'Elige a quien argumenta mejor, no a quien tiene razón.',
  'Si alguien acapara más tiempo del debido, párenlo.',
  'Premia la creatividad para sostener lo indefendible.',
];

/// Tarjeta del cronómetro: fondo `Lavender`, contorno `Obsidian`, sombra
/// dura `Cream` desplazada y solo los dígitos, centrados.
class _TarjetaCronometro extends StatelessWidget {
  final String texto;

  const _TarjetaCronometro({required this.texto});

  @override
  Widget build(BuildContext context) {
    return BrutalistCard(
      backgroundColor: AppColors.lavender,
      shadowColor: AppColors.cream,
      shadowOffset: const Offset(5, 5),
      borderRadius: 20,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      child: SizedBox(
        height: 54,
        child: Center(
          child: FittedBox(
            fit: BoxFit.contain,
            child: Text(
              texto,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.obsidian,
                fontSize: 72,
                fontWeight: FontWeight.w900,
                letterSpacing: 1,
                height: 1.0,
                fontFeatures: [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contenido de la tarjeta `Cream` revelada, repartido en tres bloques de
/// arriba abajo (`spaceBetween`): dilema, rol/postura y consejos guía.
///
/// Con el dedo apoyado no se puede hacer scroll: si el texto no cabe en el
/// alto disponible (360x640), primero se usan fuentes compactas y, como
/// último recurso, el bloque se escala hacia abajo. Nunca desborda.
class _RevelarRol extends StatelessWidget {
  final String dilema;
  final String etiquetaRol;
  final String textoRol;

  /// 2 vs. 2: `"Tu compañero defensor: <Alias>"` (ver `textoCompanero`).
  final String? companero;
  final List<String> consejos;

  const _RevelarRol({
    required this.dilema,
    required this.etiquetaRol,
    required this.textoRol,
    this.companero,
    required this.consejos,
  });

  /// Por debajo de este alto se usan los tamaños compactos.
  static const double altoCompacto = 330;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final bool compacto = c.maxHeight < altoCompacto;
        final etiqueta = TextStyle(
          color: AppColors.obsidian.withValues(alpha: 0.6),
          fontSize: compacto ? 11 : 12,
          fontWeight: FontWeight.w900,
          letterSpacing: 1.1,
        );
        final divisor = Container(
          height: 1,
          margin: EdgeInsets.only(bottom: compacto ? 8 : 12),
          color: AppColors.obsidian.withValues(alpha: 0.12),
        );

        final contenido = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('EL DILEMA', style: etiqueta),
                const SizedBox(height: 6),
                Text(
                  dilema,
                  style: TextStyle(
                    color: AppColors.obsidian,
                    fontSize: compacto ? 17 : 19,
                    fontWeight: FontWeight.w800,
                    height: 1.25,
                  ),
                ),
              ],
            ),
            Padding(
              padding: EdgeInsets.symmetric(vertical: compacto ? 8 : 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  divisor,
                  Text(etiquetaRol, style: etiqueta),
                  const SizedBox(height: 6),
                  Text(
                    textoRol,
                    style: TextStyle(
                      color: AppColors.obsidian,
                      fontSize: compacto ? 16 : 18,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                  if (companero != null) ...[
                    SizedBox(height: compacto ? 6 : 8),
                    Text(
                      companero!,
                      style: TextStyle(
                        color: AppColors.obsidian,
                        fontSize: compacto ? 13 : 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                divisor,
                for (final consejo in consejos)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      consejo,
                      style: TextStyle(
                        color: AppColors.obsidian.withValues(alpha: 0.75),
                        fontSize: compacto ? 13 : 14,
                        fontWeight: FontWeight.w600,
                        height: 1.35,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        );

        // minHeight = alto disponible: spaceBetween reparte el sobrante.
        // Si el contenido es más alto, FittedBox lo encoge en vez de
        // desbordar.
        return FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: c.maxWidth,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: c.maxHeight),
              child: contenido,
            ),
          ),
        );
      },
    );
  }
}
