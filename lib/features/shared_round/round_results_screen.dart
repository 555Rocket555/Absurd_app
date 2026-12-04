import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/etiqueta_origen_ia.dart';
import '../../core/widgets/exit_confirm_dialog.dart';
import '../../core/widgets/illustration_medallion.dart';
import '../../core/widgets/player_avatar_icon.dart';
import '../../core/widgets/segmented_round_bar.dart';
import '../../core/widgets/waiting_host_banner.dart';
import '../game_router/data/partida_controller.dart';
import '../debate/widgets/debate_role_visuals.dart';

/// Fase `resultados`: conteo de votos, ganador y veredicto del Game Master.
///
/// Compartida entre modos:
/// - `debate_absurdo`: ganador del debate y marcador Defensor vs Detractor.
/// - `senalados`: más señalado (o empate) y marcador de toda la mesa,
///   ordenado de más a menos señalamientos. Nunca muestra quién votó a quién.
///
/// *Ver diagnóstico final* (ronda 5) y *Terminar partida* (rondas 3–4) no
/// navegan: escriben `fase_actual = diagnostico` y `RoomStateRouter` monta
/// `FinalDiagnosisScreen` con los jugadores y las métricas de la sesión.
class RoundResultsScreen extends StatelessWidget {
  final PartidaController controller;

  const RoundResultsScreen({super.key, required this.controller});

  Future<void> _confirmarTerminar(BuildContext context) async {
    final ok = await showBrutalistConfirmDialog(
      context: context,
      title: '¿Terminar la partida ahora?',
      message: 'Se saltarán las rondas restantes y todos pasarán directo al diagnóstico final con lo jugado hasta aquí.',
      cancelText: 'Seguir jugando',
      confirmText: 'Terminar',
    );
    if (ok) controller.terminarPartida();
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final ronda = c.rondaEnCurso;
    final resultado = ronda.resultado;
    final bool ultimaRonda = c.rondaActual >= PartidaController.totalRondas;

    if (resultado == null) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppColors.obsidian),
        ),
      );
    }

    final ganadorId = resultado.ganadorId;
    final totalVotos = resultado.totalVotos;
    final bool senalados = ronda.esSenalados;
    final destacados = resultado.masVotadosIds;
    final List<String> filas = senalados
        ? (c.jugadores.map((j) => j.uid).toList()..sort(
            (a, b) =>
                (resultado.conteo[b] ?? 0).compareTo(resultado.conteo[a] ?? 0),
          ))
        : [ronda.defensorId, ronda.detractorId];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: SegmentedRoundBar(
                rondaActual: c.rondaActual,
                totalRondas: PartidaController.totalRondas,
                modo: c.modoRondaActual,
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'RONDA ${ronda.numero} • RESULTADO',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      senalados
                          ? 'LA MESA HA HABLADO'
                          : 'EL PÚBLICO HA HABLADO',
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -0.8,
                        height: 1.05,
                      ),
                    ),
                    const SizedBox(height: 16),
                    _TarjetaGanador(controller: c, ganadorId: ganadorId),
                    const SizedBox(height: 16),
                    BrutalistCard(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            senalados ? 'SEÑALAMIENTOS' : 'CONTEO DE VOTOS',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (var i = 0; i < filas.length; i++) ...[
                            if (i > 0) const SizedBox(height: 16),
                            _MarcadorVotos(
                              alias: senalados
                                  ? c.aliasDe(filas[i])
                                  : c.aliasBando(filas[i]),
                              etiqueta: senalados
                                  ? (filas[i] == c.uidLocal ? 'TÚ' : null)
                                  : RolVisual.de(ronda.roles[filas[i]]!).titulo,
                              votos: resultado.conteo[filas[i]] ?? 0,
                              total: totalVotos,
                              destacado: senalados
                                  ? destacados.contains(filas[i])
                                  : filas[i] == ganadorId,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    BrutalistCard(
                      backgroundColor: AppColors.lavender,
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'VEREDICTO DE ESTA RONDA:',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            '“${resultado.veredictoIa}”',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              fontStyle: FontStyle.italic,
                              height: 1.3,
                            ),
                          ),
                          if (kDebugMode && resultado.metaLlm != null) ...[
                            const SizedBox(height: 8),
                            EtiquetaOrigenIa(meta: resultado.metaLlm),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: !c.esHostLocal
                  ? const EsperandoAnfitrionBanner(
                      texto: 'Esperando a que el anfitrión continúe...',
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        BrutalistButton(
                          label: ultimaRonda
                              ? 'Ver diagnóstico final'
                              : 'Siguiente ronda',
                          icon: ultimaRonda
                              ? Icons.style_outlined
                              : Icons.arrow_forward_rounded,
                          onPressed: c.siguienteRonda,
                        ),
                        if (c.puedeTerminarAnticipado) ...[
                          const SizedBox(height: 8),
                          BrutalistButton(
                            label: 'Terminar partida',
                            isPrimary: false,
                            onPressed: () => _confirmarTerminar(context),
                          ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaGanador extends StatelessWidget {
  final PartidaController controller;
  final String? ganadorId;

  const _TarjetaGanador({required this.controller, required this.ganadorId});

  @override
  Widget build(BuildContext context) {
    final ronda = controller.rondaEnCurso;
    final id = ganadorId;
    final String etiqueta;
    final String titular;

    final resultado = ronda.resultado!;
    if (ronda.esSenalados) {
      final top = resultado.masVotadosIds;
      if (id == null) {
        etiqueta = 'EMPATE EN LA MESA';
        titular = top.map(controller.aliasDe).join(' · ');
      } else {
        etiqueta = 'MÁS SEÑALADO • ${resultado.conteo[id]} VOTOS';
        titular = controller.aliasDe(id);
      }
    } else if (id == null) {
      etiqueta = 'SIN GANADOR';
      titular = 'EMPATE';
    } else {
      final rol = RolVisual.de(ronda.roles[id]!).titulo;
      // 2 vs. 2: gana el bando completo.
      etiqueta = ronda.equipoDe(id).length > 1
          ? 'GANAN LOS ${rol}ES'
          : 'GANA EL $rol';
      titular = controller.aliasBando(id);
    }

    // Con ganador / más señalado: su avatar de jugador. En empate no hay una
    // persona que destacar, así que se mantiene la ilustración de pensador.
    final Widget visual = id == null
        ? const IllustrationMedallion(
            assetPath: 'assets/images/pensadores/kohlberg.png',
            size: 64,
            borderColor: AppColors.cream,
          )
        : PlayerAvatarIcon(
            colorIndex: controller.avatarColorIndexDe(id),
            size: 64,
            borderColor: AppColors.cream,
          );

    return BrutalistCard(
      backgroundColor: AppColors.obsidian,
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          visual,
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.lavender,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    etiqueta,
                    style: const TextStyle(
                      color: AppColors.obsidian,
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  titular,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: AppColors.cream,
                    fontSize: titular.length > 14 ? 22 : 30,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -0.5,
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

/// Marcador comparativo: conteo grande + porcentaje y barra continua ancha.
/// Deliberadamente distinto de los bloques segmentados de `SegmentedRoundBar`.
class _MarcadorVotos extends StatelessWidget {
  final String alias;

  /// Rol del debatiente o `TÚ` en Señalados; `null` = sin etiqueta.
  final String? etiqueta;
  final int votos;
  final int total;

  /// Ganador del debate o más señalado: barra `Obsidian`.
  final bool destacado;

  const _MarcadorVotos({
    required this.alias,
    required this.etiqueta,
    required this.votos,
    required this.total,
    required this.destacado,
  });

  /// Ancho mínimo del relleno `Obsidian` para que cubra el texto del
  /// porcentaje; por debajo, el número se lee sobre la pista `Cream`.
  static const double umbralContraste = 0.22;

  Color get _colorRelleno =>
      destacado ? AppColors.obsidian : AppColors.lavender;

  /// Contraste dinámico: `Cream` solo cuando hay relleno `Obsidian` suficiente
  /// debajo del número. Con relleno `Lavender` (no destacado) o relleno corto
  /// (< 22 %, incluido 0 %) el número va en `Obsidian`.
  Color _tintaPorcentaje(double fraccion) =>
      destacado && fraccion >= umbralContraste
      ? AppColors.cream
      : AppColors.obsidian;

  @override
  Widget build(BuildContext context) {
    final double fraccion = total == 0 ? 0 : votos / total;
    final int porcentaje = (fraccion * 100).round();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (etiqueta != null)
                    Text(
                      etiqueta!,
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.8,
                        color: AppColors.obsidian.withValues(alpha: 0.7),
                      ),
                    ),
                  Text(
                    alias,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
            ),
            Text(
              '$votos',
              style: const TextStyle(
                fontSize: 40,
                fontWeight: FontWeight.w900,
                height: 1.0,
                letterSpacing: -1,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          height: 26,
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: AppColors.obsidian, width: 2.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(50),
            child: Stack(
              fit: StackFit.expand,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: fraccion,
                    heightFactor: 1,
                    child: Container(color: _colorRelleno),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    child: Text(
                      '$porcentaje%',
                      style: TextStyle(
                        color: _tintaPorcentaje(fraccion),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w900,
                        height: 1.0,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
