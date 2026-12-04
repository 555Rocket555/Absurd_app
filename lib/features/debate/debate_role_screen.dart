import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/dilema_card.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../../core/widgets/waiting_host_banner.dart';
import '../game_router/data/partida_controller.dart';
import 'widgets/debate_role_visuals.dart';

/// Fase `roles`: dilema, rol y duelo de turnos, en ese orden.
///
/// Flujo (la postura secreta ya NO se muestra aquí; vive en el Hold-to-Reveal
/// de `DebateTimerScreen`):
/// 1. Al entrar se abre solo el modal de ayuda de Debate Absurdo, salvo que el
///    jugador marcara "No volver a mostrar" en esta partida
///    (`PartidaController.ocultarAyudaDebate`).
/// 2. Al cerrarlo (o de inmediato si se omitió) aparecen escalonados: EL
///    DILEMA → [pausaEntrePasos] → TU ROL → [pausaEntrePasos] → ¿QUIÉN ABRE EL
///    DEBATE?, cuyo duelo resalta al primer orador tras ~900 ms.
/// 3. El anfitrión tiene "Iniciar debate" habilitado desde el primer instante
///    y sin cuenta regresiva: la mesa lee con calma y el anfitrión pulsa
///    cuando estén listos, lo que escribe `fase_actual = debate`.
///
/// No navega: el cambio de pantalla lo provoca `fase_actual = debate`.
class DebateRoleScreen extends StatefulWidget {
  final PartidaController controller;

  static const Duration pausaEntrePasos = Duration(milliseconds: 750);

  const DebateRoleScreen({super.key, required this.controller});

  @override
  State<DebateRoleScreen> createState() => _DebateRoleScreenState();
}

class _DebateRoleScreenState extends State<DebateRoleScreen> {
  /// 0 = nada visible; 1 = dilema; 2 = + rol; 3 = + duelo.
  int _paso = 0;
  bool _modalAbierto = false;
  bool _secuenciaIniciada = false;

  Timer? _timerSecuencia;

  PartidaController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (_c.ocultarAyudaDebate) {
      _iniciarSecuencia();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _abrirAyuda();
      });
    }
  }

  @override
  void dispose() {
    _timerSecuencia?.cancel();
    super.dispose();
  }

  /// Modal de ayuda (automático o desde el `?`). Al cerrarlo arranca la
  /// secuencia si aún no había empezado.
  Future<void> _abrirAyuda() async {
    if (_modalAbierto) return;
    _modalAbierto = true;
    await showModeHelpDialog(
      context,
      ModoJuego.debateAbsurdo,
      noVolverAMostrar: _c.ocultarAyudaDebate,
      onNoVolverAMostrar: (v) => _c.ocultarAyudaDebate = v,
    );
    if (!mounted) return;
    _modalAbierto = false;
    if (!_secuenciaIniciada) _iniciarSecuencia();
  }

  void _iniciarSecuencia() {
    _secuenciaIniciada = true;
    setState(() => _paso = 1);
    _timerSecuencia = Timer(DebateRoleScreen.pausaEntrePasos, () {
      if (!mounted) return;
      setState(() => _paso = 2);
      _timerSecuencia = Timer(DebateRoleScreen.pausaEntrePasos, () {
        if (!mounted) return;
        setState(() => _paso = 3);
      });
    });
  }

  void _iniciarDebate() {
    _timerSecuencia?.cancel();
    _c.iniciarDebate();
  }

  @override
  Widget build(BuildContext context) {
    final ronda = _c.rondaEnCurso;
    final visual = RolVisual.de(_c.rolLocal);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: SegmentedRoundBar(
                rondaActual: _c.rondaActual,
                totalRondas: PartidaController.totalRondas,
                modo: _c.modoRondaActual,
                onAyuda: _abrirAyuda,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (_paso >= 1)
                      _Aparicion(
                        child: DilemaCard(
                          dilema: ronda.dilema,
                          origen: ronda.metaLlm,
                        ),
                      ),
                    if (_paso >= 2) ...[
                      const SizedBox(height: 16),
                      _Aparicion(
                        child: _TarjetaRol(
                          visual: visual,
                          companero: textoCompanero(_c),
                        ),
                      ),
                    ],
                    if (_paso >= 3) ...[
                      const SizedBox(height: 22),
                      _Aparicion(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              '¿QUIÉN ABRE EL DEBATE?',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                            const SizedBox(height: 10),
                            SpeakerFocusDuel(
                              key: ValueKey('duelo_${ronda.numero}'),
                              defensorAlias: _c.aliasBando(ronda.defensorId),
                              detractorAlias: _c.aliasBando(ronda.detractorId),
                              abreDefensor:
                                  ronda.primerOradorId == ronda.defensorId,
                              oradorAlias: ronda.primerOradorId == null
                                  ? null
                                  : _c.aliasDe(ronda.primerOradorId!),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Sin cuenta regresiva: el botón está habilitado desde el primer
            // frame y el debate empieza solo cuando el anfitrión lo pulsa.
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: _c.esHostLocal
                  ? BrutalistButton(
                      label: 'Iniciar debate',
                      icon: Icons.play_arrow_rounded,
                      onPressed: _iniciarDebate,
                    )
                  : const EsperandoAnfitrionBanner(
                      texto: 'Esperando a que el anfitrión inicie el debate...',
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Entrada animada (fade + ligero desplazamiento hacia arriba) al montarse.
class _Aparicion extends StatelessWidget {
  final Widget child;

  const _Aparicion({required this.child});

  static const Duration duracion = Duration(milliseconds: 380);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duracion,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(
          offset: Offset(0, (1 - t) * 18),
          child: child,
        ),
      ),
      child: child,
    );
  }
}

/// En 2 vs. 2: `"Tu compañero defensor: <Alias>"` (o detractor) para el
/// jugador local. `null` en 1 vs. 1 o si es público.
String? textoCompanero(PartidaController c) {
  final companero = c.rondaEnCurso.companeroDe(c.uidLocal);
  if (companero == null) return null;
  final bando = c.rolLocal == RolJugador.defensor ? 'defensor' : 'detractor';
  return 'Tu compañero $bando: ${c.aliasDe(companero)}';
}

class _TarjetaRol extends StatelessWidget {
  final RolVisual visual;

  /// Ver [textoCompanero].
  final String? companero;

  const _TarjetaRol({required this.visual, this.companero});

  @override
  Widget build(BuildContext context) {
    return BrutalistCard(
      backgroundColor: AppColors.obsidian,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'TU ROL',
            style: TextStyle(
              color: AppColors.cream.withValues(alpha: 0.7),
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            visual.titulo,
            style: const TextStyle(
              color: AppColors.cream,
              fontSize: 34,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.8,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            visual.descripcion,
            style: TextStyle(
              color: AppColors.cream.withValues(alpha: 0.85),
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              height: 1.3,
            ),
          ),
          if (companero != null) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.lavender,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                companero!,
                style: const TextStyle(
                  color: AppColors.obsidian,
                  fontSize: 13,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Alternancia visual de foco entre Defensor y Detractor que termina en quien
/// abre el debate (`primer_orador_id`). Elimina la indecisión de "¿quién
/// empieza?" (componente *Ability* del modelo de Fogg).
class SpeakerFocusDuel extends StatefulWidget {
  final String defensorAlias;
  final String detractorAlias;
  final bool abreDefensor;

  /// Alias de quien abre (`primer_orador_id`). En 2 vs. 2 las tarjetas
  /// muestran a la pareja ("Ana y Luis"), pero abre una sola persona.
  final String? oradorAlias;
  final VoidCallback? onResuelto;

  const SpeakerFocusDuel({
    super.key,
    required this.defensorAlias,
    required this.detractorAlias,
    required this.abreDefensor,
    this.oradorAlias,
    this.onResuelto,
  });

  @override
  State<SpeakerFocusDuel> createState() => _SpeakerFocusDuelState();
}

class _SpeakerFocusDuelState extends State<SpeakerFocusDuel> {
  /// Retardo entre saltos de foco: arranca rápido y frena (efecto ruleta).
  /// Suma 900 ms: el primer orador queda resaltado 0.9 s después de aparecer.
  static const List<int> _pasosMs = [50, 55, 60, 70, 85, 105, 135, 340];

  bool _focoDefensor = true;
  bool _resuelto = false;
  int _paso = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _programarSiguientePaso();
  }

  void _programarSiguientePaso() {
    if (_paso >= _pasosMs.length) {
      setState(() {
        _focoDefensor = widget.abreDefensor;
        _resuelto = true;
      });
      HapticFeedback.mediumImpact();
      widget.onResuelto?.call();
      return;
    }
    _timer = Timer(Duration(milliseconds: _pasosMs[_paso]), () {
      if (!mounted) return;
      setState(() => _focoDefensor = !_focoDefensor);
      _paso++;
      _programarSiguientePaso();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final abre =
        widget.oradorAlias ??
        (widget.abreDefensor ? widget.defensorAlias : widget.detractorAlias);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Dos Expanded = mismo ancho exacto; el alto de cada caja es fijo
        // porque su contenido (rol, alias y hueco de insignia) también lo es.
        Row(
          children: [
            Expanded(
              child: _DuelSlot(
                alias: widget.defensorAlias,
                rol: 'DEFENSOR',
                enFoco: _focoDefensor,
                abre: _resuelto && _focoDefensor,
              ),
            ),
            Container(
              width: 36,
              height: 36,
              margin: const EdgeInsets.symmetric(horizontal: 6),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: AppColors.lavender,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.obsidian, width: 2.5),
              ),
              child: const Text(
                'VS',
                style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
              ),
            ),
            Expanded(
              child: _DuelSlot(
                alias: widget.detractorAlias,
                rol: 'DETRACTOR',
                enFoco: !_focoDefensor,
                abre: _resuelto && !_focoDefensor,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          _resuelto
              ? '¡${abre.toUpperCase()} ABRE EL DEBATE!'
              : 'Sorteando turno...',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w900,
            letterSpacing: 0.3,
          ),
        ),
      ],
    );
  }
}

class _DuelSlot extends StatelessWidget {
  final String alias;
  final String rol;
  final bool enFoco;
  final bool abre;

  const _DuelSlot({
    required this.alias,
    required this.rol,
    required this.enFoco,
    required this.abre,
  });

  @override
  Widget build(BuildContext context) {
    final fg = enFoco ? AppColors.cream : AppColors.obsidian;

    // Mismo desplazamiento de sombra en ambos estados: el foco solo invierte
    // colores, nunca cambia el tamaño de la caja.
    return BrutalistCard(
      backgroundColor: enFoco ? AppColors.obsidian : AppColors.cream,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            rol,
            style: TextStyle(
              color: fg.withValues(alpha: 0.75),
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            alias,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: fg,
              fontSize: 19,
              fontWeight: FontWeight.w900,
            ),
          ),
          const SizedBox(height: 8),
          // Hueco reservado siempre: la insignia aparece sin mover el contenido.
          SizedBox(
            height: 20,
            child: abre
                ? Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    decoration: BoxDecoration(
                      color: AppColors.lavender,
                      borderRadius: BorderRadius.circular(50),
                    ),
                    // widthFactor 1: píldora del ancho del texto, centrada.
                    child: const Center(
                      widthFactor: 1,
                      child: Text(
                        'ABRE',
                        style: TextStyle(
                          color: AppColors.obsidian,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
