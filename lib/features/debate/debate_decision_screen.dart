import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/thinker_avatars.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/esperando_votos_card.dart';
import '../../core/widgets/illustration_medallion.dart';
import '../../core/widgets/player_avatar_icon.dart';
import '../../core/widgets/sello_seleccionado.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../game_router/data/mock_partida_controller.dart';
import 'widgets/debate_role_visuals.dart';

/// Fase `votacion`: el público vota en secreto; los debatientes esperan.
///
/// Cada voto se escribe únicamente en `/rondas/{n}/votos/{uid_propio}`. Los
/// debatientes solo ven el avance (x de y votos), nunca el sentido del voto.
class DebateDecisionScreen extends StatefulWidget {
  final MockPartidaController controller;

  const DebateDecisionScreen({super.key, required this.controller});

  @override
  State<DebateDecisionScreen> createState() => _DebateDecisionScreenState();
}

class _DebateDecisionScreenState extends State<DebateDecisionScreen> {
  String? _seleccion;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final ronda = c.rondaEnCurso;
    final rol = c.rolLocal;
    final bool esPublico = rol == RolJugador.publico;
    final bool yaVoto = ronda.votos.containsKey(c.uidLocal);
    final bool debeVotar = esPublico && !yaVoto;

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: SegmentedRoundBar(
                rondaActual: c.rondaActual,
                totalRondas: MockPartidaController.totalRondas,
                modo: c.modoRondaActual,
              ),
            ),
            Expanded(
              child: debeVotar
                  ? _Votacion(
                      controller: c,
                      seleccion: _seleccion,
                      onSeleccion: (uid) => setState(() => _seleccion = uid),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: EsperandoVotosCard(
                        titulo: esPublico
                            ? 'VOTO REGISTRADO'
                            : 'EL PÚBLICO DELIBERA',
                        mensaje: esPublico
                            ? 'Nadie sabrá por quién votaste. Esperando al resto del público.'
                            : 'Ya dijiste todo lo que tenías que decir. Ahora te toca sufrir en silencio.',
                        // Público: su propio avatar. Debatientes: pensadores
                        // que rotan mientras el público delibera.
                        visual: esPublico
                            ? PlayerAvatarIcon(
                                colorIndex: c.avatarColorIndexDe(c.uidLocal),
                                size: 110,
                                borderColor: AppColors.cream,
                              )
                            : const PensadorRotativo(size: 110),
                        votosEmitidos: ronda.votos.length,
                        totalVotantes: ronda.publicoIds.length,
                      ),
                    ),
            ),
            if (debeVotar)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: BrutalistButton(
                  label: _seleccion == null
                      ? 'Elige a un debatiente'
                      : 'Confirmar voto',
                  icon: Icons.lock_outline_rounded,
                  onPressed: _seleccion == null
                      ? null
                      : () => c.votar(_seleccion!),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Vista del público: dos candidatos que se reparten todo el alto disponible.
class _Votacion extends StatelessWidget {
  final MockPartidaController controller;
  final String? seleccion;
  final ValueChanged<String> onSeleccion;

  const _Votacion({
    required this.controller,
    required this.seleccion,
    required this.onSeleccion,
  });

  @override
  Widget build(BuildContext context) {
    final ronda = controller.rondaEnCurso;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '¿QUIÉN DEFENDIÓ MEJOR SU POSTURA?',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.6,
              height: 1.1,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Voto secreto. Elige a quien argumentó mejor, no a quien tiene razón.',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          Expanded(
            child: _CandidatoCard(
              alias: controller.aliasDe(ronda.defensorId),
              rol: RolVisual.defensor.titulo,
              postura: ronda.posturaA ?? '',
              colorIndex: controller.avatarColorIndexDe(ronda.defensorId),
              seleccionado: seleccion == ronda.defensorId,
              onTap: () => onSeleccion(ronda.defensorId),
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: _CandidatoCard(
              alias: controller.aliasDe(ronda.detractorId),
              rol: RolVisual.detractor.titulo,
              postura: ronda.posturaB ?? '',
              colorIndex: controller.avatarColorIndexDe(ronda.detractorId),
              seleccionado: seleccion == ronda.detractorId,
              onTap: () => onSeleccion(ronda.detractorId),
            ),
          ),
        ],
      ),
    );
  }
}

class _CandidatoCard extends StatelessWidget {
  final String alias;
  final String rol;
  final String postura;
  final int colorIndex;
  final bool seleccionado;
  final VoidCallback onTap;

  const _CandidatoCard({
    required this.alias,
    required this.rol,
    required this.postura,
    required this.colorIndex,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = seleccionado ? AppColors.cream : AppColors.obsidian;

    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Votar por $alias, $rol',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        // Stack: el sello "SELECCIONADO" se superpone a la esquina superior
        // sin alterar el layout de la tarjeta.
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            _cuerpo(fg),
            if (seleccionado)
              Positioned(top: -10, right: 14, child: const SelloSeleccionado()),
          ],
        ),
      ),
    );
  }

  Widget _cuerpo(Color fg) {
    return BrutalistCard(
      backgroundColor: seleccionado ? AppColors.obsidian : AppColors.cream,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          PlayerAvatarIcon(
            colorIndex: colorIndex,
            size: 92,
            borderColor: seleccionado ? AppColors.cream : AppColors.obsidian,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Chip(
                  texto: rol,
                  fondo: AppColors.lavender,
                  tinta: AppColors.obsidian,
                ),
                const SizedBox(height: 6),
                Text(
                  alias,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: fg,
                    fontSize: 26,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    postura,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg.withValues(alpha: 0.85),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      height: 1.25,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String texto;
  final Color fondo;
  final Color tinta;

  const _Chip({required this.texto, required this.fondo, required this.tinta});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.obsidian, width: 2),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: tinta,
          fontSize: 10,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.5,
        ),
      ),
    );
  }
}

/// Ilustración de espera de los debatientes ("EL PÚBLICO DELIBERA"): cada
/// 1.4 s cambia a un pensador aleatorio de `assets/images/pensadores/`, sin
/// repetir el inmediato anterior, con un fundido de `AnimatedSwitcher`.
class PensadorRotativo extends StatefulWidget {
  final double size;
  static const Duration intervalo = Duration(milliseconds: 1400);

  const PensadorRotativo({super.key, this.size = 110});

  @override
  State<PensadorRotativo> createState() => _PensadorRotativoState();
}

class _PensadorRotativoState extends State<PensadorRotativo> {
  final Random _random = Random();
  late int _indice;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _indice = _random.nextInt(ThinkerAvatars.all.length);
    _timer = Timer.periodic(PensadorRotativo.intervalo, (_) {
      if (!mounted) return;
      setState(() => _indice = _siguienteIndice());
    });
  }

  /// Aleatorio entre los 13 restantes: nunca repite el que está en pantalla.
  int _siguienteIndice() {
    final total = ThinkerAvatars.all.length;
    final salto = 1 + _random.nextInt(total - 1);
    return (_indice + salto) % total;
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pensador = ThinkerAvatars.all[_indice];
    return SizedBox.square(
      dimension: widget.size,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: IllustrationMedallion(
          key: ValueKey(pensador.id),
          assetPath: pensador.assetPath,
          size: widget.size,
          borderColor: AppColors.cream,
        ),
      ),
    );
  }
}
