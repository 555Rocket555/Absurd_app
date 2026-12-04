import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import '../constants/thinker_avatars.dart';
import 'illustration_medallion.dart';

/// Medallón circular que rota en bucle entre los retratos de
/// `assets/images/pensadores/`, sin repetir el inmediato anterior, con un
/// fundido de `AnimatedSwitcher`.
///
/// Se usa en la espera de los debatientes ("EL PÚBLICO DELIBERA") y en la
/// carga del Game Master (1.3 s por retrato), siempre con un fundido de
/// [fundido]. El `Timer.periodic` se cancela siempre en `dispose()`.
///
/// Con [reverse] el recorrido es determinista: empieza en el último retrato
/// de [ThinkerAvatars.all] y en cada tick retrocede al anterior (con vuelta
/// al último tras el primero). Se usa en "TELÉFONOS ABAJO.".
class PensadorRotativo extends StatefulWidget {
  final double size;
  final Duration intervalo;
  final Color borderColor;

  /// Recorre los pensadores del último al primero en lugar de al azar.
  final bool reverse;

  static const Duration intervaloPausado = Duration(milliseconds: 1400);
  static const Duration intervaloCarga = Duration(milliseconds: 1300);

  /// Transición suave entre retratos.
  static const Duration fundido = Duration(milliseconds: 300);

  const PensadorRotativo({
    super.key,
    this.size = 110,
    this.intervalo = intervaloPausado,
    this.borderColor = AppColors.cream,
    this.reverse = false,
  });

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
    final total = ThinkerAvatars.all.length;
    _indice = widget.reverse ? total - 1 : _random.nextInt(total);
    _timer = Timer.periodic(widget.intervalo, (_) {
      if (!mounted) return;
      setState(() => _indice = _siguienteIndice());
    });
  }

  /// En [PensadorRotativo.reverse], el anterior de la lista (circular). Si
  /// no, aleatorio entre los 13 restantes: nunca repite el que está en
  /// pantalla.
  int _siguienteIndice() {
    final total = ThinkerAvatars.all.length;
    if (widget.reverse) return (_indice - 1 + total) % total;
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
        duration: PensadorRotativo.fundido,
        switchInCurve: Curves.easeOut,
        switchOutCurve: Curves.easeIn,
        child: IllustrationMedallion(
          key: ValueKey(pensador.id),
          assetPath: pensador.assetPath,
          size: widget.size,
          borderColor: widget.borderColor,
        ),
      ),
    );
  }
}
