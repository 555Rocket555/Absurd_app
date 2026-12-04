import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/aparicion_animada.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/dilema_card.dart';
import '../../core/widgets/esperando_votos_card.dart';
import '../../core/widgets/player_avatar_icon.dart';
import '../../core/widgets/sello_seleccionado.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../game_router/data/partida_controller.dart';

/// Señalados · fase `votacion`: dilema + voto ciego **antes** de hablar.
///
/// Votar primero, por instinto, neutraliza el sesgo de conformidad: nadie
/// puede copiar el voto de la mayoría porque la discusión aún no empezó.
/// Cada jugador escribe solo `/rondas/{n}/votos/{uid_propio}` y no puede
/// señalarse a sí mismo.
///
/// Mismo ritmo de onboarding que `DebateRoleScreen`:
/// 1. Modal de ayuda automático (salvo "No volver a mostrar", guardado en
///    `PartidaController.ocultarAyudaSenalados`).
/// 2. Al cerrarlo (o de inmediato): dilema → [pausaEntrePasos] → candidatos →
///    [pausaEntrePasos] → botón de voto (bloqueado hasta elegir a alguien).
class SenaladosVotingScreen extends StatefulWidget {
  final PartidaController controller;

  static const Duration pausaEntrePasos = Duration(milliseconds: 750);

  const SenaladosVotingScreen({super.key, required this.controller});

  @override
  State<SenaladosVotingScreen> createState() => _SenaladosVotingScreenState();
}

class _SenaladosVotingScreenState extends State<SenaladosVotingScreen> {
  String? _seleccion;

  /// 0 = nada visible; 1 = dilema; 2 = + candidatos; 3 = + botón.
  int _paso = 0;
  bool _secuenciaIniciada = false;
  bool _modalAbierto = false;
  Timer? _timerSecuencia;

  PartidaController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    if (_c.ocultarAyudaSenalados) {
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

  Future<void> _abrirAyuda() async {
    if (_modalAbierto) return;
    _modalAbierto = true;
    await showModeHelpDialog(
      context,
      ModoJuego.senalados,
      noVolverAMostrar: _c.ocultarAyudaSenalados,
      onNoVolverAMostrar: (v) => _c.ocultarAyudaSenalados = v,
    );
    if (!mounted) return;
    _modalAbierto = false;
    if (!_secuenciaIniciada) _iniciarSecuencia();
  }

  void _iniciarSecuencia() {
    _secuenciaIniciada = true;
    setState(() => _paso = 1);
    _timerSecuencia = Timer(SenaladosVotingScreen.pausaEntrePasos, () {
      if (!mounted) return;
      setState(() => _paso = 2);
      _timerSecuencia = Timer(SenaladosVotingScreen.pausaEntrePasos, () {
        if (!mounted) return;
        setState(() => _paso = 3);
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    final ronda = c.rondaEnCurso;
    final bool yaVoto = ronda.votos.containsKey(c.uidLocal);

    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: SegmentedRoundBar(
                rondaActual: c.rondaActual,
                totalRondas: PartidaController.totalRondas,
                modo: c.modoRondaActual,
                onAyuda: _abrirAyuda,
              ),
            ),
            Expanded(
              child: yaVoto
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DilemaCard(
                            dilema: ronda.dilema,
                            origen: ronda.metaLlm,
                          ),
                          const SizedBox(height: 4),
                          EsperandoVotosCard(
                            titulo: 'VOTO REGISTRADO',
                            mensaje: 'Tu señalamiento es secreto. Cuando vote toda la mesa empieza el careo.',
                            visual: PlayerAvatarIcon(
                              colorIndex: c.avatarColorIndexDe(c.uidLocal),
                              size: 110,
                              borderColor: AppColors.cream,
                            ),
                            votosEmitidos: ronda.votos.length,
                            totalVotantes: ronda.votantesIds.length,
                          ),
                        ],
                      ),
                    )
                  : SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AparicionAnimada(
                            visible: _paso >= 1,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DilemaCard(
                                  etiqueta: 'SEÑALA EN SECRETO',
                                  dilema: ronda.dilema,
                                  origen: ronda.metaLlm,
                                ),
                                const SizedBox(height: 10),
                                const Text(
                                  'Vota por instinto, antes de hablar. Nadie sabrá a quién señalaste.',
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          AparicionAnimada(
                            visible: _paso >= 2,
                            child: GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              // Hueco superior para el sello de la 1.ª fila.
                              padding: const EdgeInsets.only(top: 4),
                              gridDelegate:
                                  const SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: 2,
                                    mainAxisExtent: 152,
                                    crossAxisSpacing: 12,
                                    // Hueco extra para el sello superpuesto.
                                    mainAxisSpacing: 18,
                                  ),
                              itemCount: c.candidatosSenalables.length,
                              itemBuilder: (context, i) {
                                final uid = c.candidatosSenalables[i];
                                return _CandidatoSenalable(
                                  alias: c.aliasDe(uid),
                                  colorIndex: c.avatarColorIndexDe(uid),
                                  seleccionado: _seleccion == uid,
                                  onTap: () => setState(() => _seleccion = uid),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
            ),
            if (!yaVoto)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: AparicionAnimada(
                  visible: _paso >= 3,
                  child: BrutalistButton(
                    label: _seleccion == null
                        ? 'Elige a alguien de la mesa'
                        : 'Señalar a ${c.aliasDe(_seleccion!)}',
                    icon: Icons.lock_outline_rounded,
                    onPressed: _seleccion == null || _paso < 3
                        ? null
                        : () => c.votarSenalado(_seleccion!),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CandidatoSenalable extends StatelessWidget {
  final String alias;
  final int colorIndex;
  final bool seleccionado;
  final VoidCallback onTap;

  const _CandidatoSenalable({
    required this.alias,
    required this.colorIndex,
    required this.seleccionado,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: seleccionado,
      label: 'Señalar a $alias',
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Stack(
          fit: StackFit.passthrough,
          clipBehavior: Clip.none,
          children: [
            BrutalistCard(
              backgroundColor: seleccionado
                  ? AppColors.obsidian
                  : AppColors.cream,
              padding: const EdgeInsets.all(12),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  PlayerAvatarIcon(
                    colorIndex: colorIndex,
                    size: 72,
                    borderColor: seleccionado
                        ? AppColors.cream
                        : AppColors.obsidian,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    alias,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: seleccionado
                          ? AppColors.cream
                          : AppColors.obsidian,
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            if (seleccionado)
              const Positioned(
                top: -12,
                left: 0,
                right: 4,
                child: Center(child: SelloSeleccionado(texto: 'SEÑALADO')),
              ),
          ],
        ),
      ),
    );
  }
}
