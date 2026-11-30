import 'dart:math';

import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/app_info_content.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/app_info_dialog.dart';
import '../../core/widgets/brutalist_card.dart';
import 'data/mock_lobby_controller.dart';
import 'host_setup_screen.dart';
import 'player_join_screen.dart';

class HomeScreen extends StatefulWidget {
  final MockLobbyController controller;

  const HomeScreen({super.key, required this.controller});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  static const List<String> _pensadores = [
    'kant',
    'nietzsche',
    'sartre',
    'beauvoir',
    'camus',
    'foucault',
    'marx',
    'schopenhauer',
    'mill',
    'bauman',
    'haidt',
    'kohlberg',
    'greene',
    'bandura',
  ];

  /// Ancho mínimo de columna de la rejilla de cada zona.
  static const double _anchoMinCelda = 72;

  /// Lado mínimo de celda para que quepa un pensador reconocible.
  static const double _ladoMinCelda = 44;

  final GlobalKey _stackKey = GlobalKey();
  final GlobalKey _tarjetaKey = GlobalKey();
  final GlobalKey _botonesKey = GlobalKey();
  final GlobalKey _enlacesKey = GlobalKey();

  /// Semillas aleatorias (pensador, desplazamiento, escala, giro, opacidad):
  /// se sortean una sola vez en `initState`, así que cambian en cada apertura
  /// de la app pero no saltan al reconstruir. Entre 10 y 12 pensadores.
  late final List<_SemillaPensador> _semillas;

  /// Prioridad aleatoria de cada celda (ordena qué celdas se ocupan).
  late final List<double> _prioridadCeldas;

  /// Posiciones calculadas tras medir el layout real.
  List<_Colocacion> _colocaciones = const [];
  Size? _tamanoMedido;

  late final AnimationController _entrada;

  @override
  void initState() {
    super.initState();
    final random = Random();
    final pool = List<String>.from(_pensadores)..shuffle(random);
    final cantidad = 10 + random.nextInt(3); // 10..12
    _semillas = [
      for (var i = 0; i < cantidad; i++)
        _SemillaPensador.aleatoria(random, pool[i % pool.length]),
    ];
    _prioridadCeldas = List<double>.generate(64, (_) => random.nextDouble());
    _entrada = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1300),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _medirZonas());
  }

  @override
  void dispose() {
    _entrada.dispose();
    super.dispose();
  }

  /// Mide la tarjeta `ABSURD APP`, los botones y los enlaces, y reparte los
  /// pensadores en las tres zonas libres (con 10 px de margen):
  /// - **superior:** de la barra de estado a la tarjeta (bloque superior),
  /// - **media:** entre la tarjeta y los botones (bloque inferior),
  /// - **inferior:** entre los botones y los enlaces (bloque inferior).
  void _medirZonas() {
    if (!mounted) return;
    RenderBox? caja(GlobalKey k) =>
        k.currentContext?.findRenderObject() as RenderBox?;
    final stack = caja(_stackKey);
    final tarjeta = caja(_tarjetaKey);
    final botones = caja(_botonesKey);
    final enlaces = caja(_enlacesKey);
    if (stack == null ||
        tarjeta == null ||
        botones == null ||
        enlaces == null) {
      return;
    }
    if (!stack.hasSize || !tarjeta.hasSize || !botones.hasSize) return;

    Rect rectDe(RenderBox box) =>
        box.localToGlobal(Offset.zero, ancestor: stack) & box.size;
    final rTarjeta = rectDe(tarjeta);
    final rBotones = rectDe(botones);
    final rEnlaces = rectDe(enlaces);
    final double techo = MediaQuery.paddingOf(context).top + 4;
    final double ancho = stack.size.width;
    const double margen = 10;

    final zonas = <(Rect, _Bloque)>[
      (Rect.fromLTRB(0, techo, ancho, rTarjeta.top - margen), _Bloque.superior),
      (
        Rect.fromLTRB(
          0,
          rTarjeta.bottom + margen,
          ancho,
          rBotones.top - margen,
        ),
        _Bloque.inferior,
      ),
      (
        Rect.fromLTRB(0, rBotones.bottom + margen, ancho, rEnlaces.top - 6),
        _Bloque.inferior,
      ),
    ];

    setState(() {
      _tamanoMedido = stack.size;
      _colocaciones = _repartir(zonas);
    });
    if (_entrada.status == AnimationStatus.dismissed) _entrada.forward();
  }

  /// Rejilla de celdas disjuntas por zona; se reparten las semillas en
  /// proporción a la capacidad de cada zona y, dentro de ella, en las celdas
  /// de mayor prioridad sorteada. Cada pensador cabe entero (ya rotado) en su
  /// celda, así que nunca invade la tarjeta, los botones ni los enlaces.
  List<_Colocacion> _repartir(List<(Rect, _Bloque)> zonas) {
    final celdasPorZona = <List<Rect>>[];
    for (final (zona, _) in zonas) {
      final celdas = <Rect>[];
      if (zona.height >= _ladoMinCelda && zona.width >= _ladoMinCelda) {
        final columnas = max(4, (zona.width / _anchoMinCelda).floor());
        final anchoCelda = zona.width / columnas;
        final filas = (zona.height / anchoCelda).floor().clamp(1, 3);
        final altoCelda = zona.height / filas;
        if (min(anchoCelda, altoCelda) >= _ladoMinCelda) {
          for (var f = 0; f < filas; f++) {
            for (var c = 0; c < columnas; c++) {
              celdas.add(
                Rect.fromLTWH(
                  zona.left + c * anchoCelda,
                  zona.top + f * altoCelda,
                  anchoCelda,
                  altoCelda,
                ),
              );
            }
          }
        }
      }
      celdasPorZona.add(celdas);
    }

    // Cuotas proporcionales a la capacidad.
    final capacidad = celdasPorZona.map((c) => c.length).toList();
    final total = capacidad.fold(0, (a, b) => a + b);
    if (total == 0) return const [];
    final n = min(_semillas.length, total);
    final cuotas = [for (final c in capacidad) (n * c / total).floor()];
    while (cuotas.fold(0, (a, b) => a + b) < n) {
      var mejor = -1;
      for (var z = 0; z < cuotas.length; z++) {
        if (cuotas[z] >= capacidad[z]) continue;
        if (mejor == -1 ||
            capacidad[z] - cuotas[z] > capacidad[mejor] - cuotas[mejor]) {
          mejor = z;
        }
      }
      cuotas[mejor]++;
    }

    final resultado = <_Colocacion>[];
    var semilla = 0;
    var indiceGlobal = 0;
    for (var z = 0; z < zonas.length; z++) {
      final celdas = celdasPorZona[z];
      final orden = List<int>.generate(celdas.length, (i) => i)
        ..sort(
          (a, b) => _prioridadCeldas[(indiceGlobal + a) % 64].compareTo(
            _prioridadCeldas[(indiceGlobal + b) % 64],
          ),
        );
      indiceGlobal += celdas.length;
      for (var k = 0; k < cuotas[z]; k++) {
        resultado.add(
          _Colocacion.en(celdas[orden[k]], _semillas[semilla++], zonas[z].$2),
        );
      }
    }
    return resultado;
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          // Re-medir si cambia el tamaño (rotación, teclado, ventana).
          if (_tamanoMedido != null && _tamanoMedido != constraints.biggest) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _medirZonas());
          }
          return Stack(
            key: _stackKey,
            children: [
              _CapaPensadores(
                colocaciones: _colocaciones
                    .where((c) => c.bloque == _Bloque.superior)
                    .toList(),
                aparicion: CurvedAnimation(
                  parent: _entrada,
                  curve: const Interval(0.0, 0.55, curve: Curves.easeOut),
                ),
              ),
              _CapaPensadores(
                colocaciones: _colocaciones
                    .where((c) => c.bloque == _Bloque.inferior)
                    .toList(),
                aparicion: CurvedAnimation(
                  parent: _entrada,
                  curve: const Interval(0.4, 1.0, curve: Curves.easeOut),
                ),
              ),
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 20, 24, 8),
                  child: Column(
                    children: [
                      // Jerarquía 3 : 2 : 4 → logo en el tercio superior,
                      // botones en el centro-bajo y enlaces anclados abajo.
                      const Spacer(flex: 3),
                      KeyedSubtree(
                        key: _tarjetaKey,
                        child: const _BrandHeaderCard(),
                      ),
                      const Spacer(flex: 2),
                      Column(
                        key: _botonesKey,
                        mainAxisSize: MainAxisSize.min,
                        children: [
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
                            onPressed: () {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      PlayerJoinScreen(controller: controller),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const Spacer(flex: 4),
                      // Wrap: con texto grande los enlaces bajan de línea
                      // en lugar de desbordar.
                      Wrap(
                        key: _enlacesKey,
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
            ],
          );
        },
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

/// Sorteo de un pensador decorativo. Los valores son fracciones: se
/// convierten a píxeles dentro de la celda medida.
class _SemillaPensador {
  final String asset;

  /// Desplazamiento libre dentro de la celda (0..1).
  final double fx;
  final double fy;

  /// 0.85 .. 1.15
  final double escala;

  /// -0.14 .. +0.14 rad
  final double giro;

  /// 0.78 .. 0.90
  final double opacidad;

  const _SemillaPensador({
    required this.asset,
    required this.fx,
    required this.fy,
    required this.escala,
    required this.giro,
    required this.opacidad,
  });

  factory _SemillaPensador.aleatoria(Random r, String id) => _SemillaPensador(
    asset: 'assets/images/pensadores/$id.png',
    fx: r.nextDouble(),
    fy: r.nextDouble(),
    escala: 0.85 + r.nextDouble() * 0.30,
    giro: -0.14 + r.nextDouble() * 0.28,
    opacidad: 0.78 + r.nextDouble() * 0.12,
  );
}

enum _Bloque { superior, inferior }

/// Pensador ya colocado: cuadrado de lado `rect.width` dentro de su celda.
class _Colocacion {
  final Rect rect;
  final _SemillaPensador semilla;
  final _Bloque bloque;

  const _Colocacion(this.rect, this.semilla, this.bloque);

  static const double _escalaMax = 1.15;

  /// Caja envolvente de un cuadrado girado 0.14 rad
  /// (cos 0.14 + sin 0.14 ≈ 1.13), con un poco de holgura.
  static const double _factorGiro = 1.14;
  static const double _ladoMax = 120;

  /// Tamaño acotado para que la caja rotada a escala máxima quepa en la celda.
  factory _Colocacion.en(Rect celda, _SemillaPensador s, _Bloque bloque) {
    final double base = min(
      min(celda.width, celda.height) / (_escalaMax * _factorGiro),
      _ladoMax,
    );
    final double lado = base * s.escala;
    final double caja = lado * _factorGiro;
    final double left =
        celda.left + s.fx * (celda.width - caja) + (caja - lado) / 2;
    final double top =
        celda.top + s.fy * (celda.height - caja) + (caja - lado) / 2;
    return _Colocacion(Rect.fromLTWH(left, top, lado, lado), s, bloque);
  }
}

/// Un bloque de pensadores con su fundido de entrada.
class _CapaPensadores extends StatelessWidget {
  final List<_Colocacion> colocaciones;
  final Animation<double> aparicion;

  const _CapaPensadores({required this.colocaciones, required this.aparicion});

  @override
  Widget build(BuildContext context) {
    if (colocaciones.isEmpty) return const SizedBox.shrink();
    return Positioned.fill(
      child: IgnorePointer(
        child: FadeTransition(
          opacity: aparicion,
          child: Stack(
            children: [
              for (final c in colocaciones)
                Positioned.fromRect(
                  rect: c.rect,
                  child: Opacity(
                    opacity: c.semilla.opacidad,
                    child: Transform.rotate(
                      angle: c.semilla.giro,
                      child: Image.asset(
                        c.semilla.asset,
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
