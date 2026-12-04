import 'package:flutter/material.dart';

import '../../core/constants/app_colors.dart';
import '../../core/constants/game_categories.dart';
import '../../core/widgets/brutalist_button.dart';
import '../../core/widgets/brutalist_card.dart';
import '../../core/widgets/exit_confirm_dialog.dart';
import 'data/lobby_controller.dart';
import 'host_waiting_room_screen.dart';

class HostSetupScreen extends StatefulWidget {
  final LobbyController controller;

  const HostSetupScreen({super.key, required this.controller});

  @override
  State<HostSetupScreen> createState() => _HostSetupScreenState();
}

class _HostSetupScreenState extends State<HostSetupScreen> {
  final _salaController = TextEditingController();
  final _aliasController = TextEditingController();

  final Set<String> _selectedCategories = {GameCategories.porDefecto};
  bool _debateAbsurdo = true;
  bool _senalados = true;
  int _tiempoSeg = 120;

  bool get _hasUnsavedChanges {
    return _salaController.text.trim().isNotEmpty ||
        _aliasController.text.trim().isNotEmpty ||
        _selectedCategories.length != 1 ||
        !_selectedCategories.contains(GameCategories.porDefecto) ||
        !_debateAbsurdo ||
        !_senalados ||
        _tiempoSeg != 120;
  }

  bool get _todasLasCategorias =>
      _selectedCategories.length == GameCategories.all.length;

  /// Un toque marca las 6 categorías; si ya están todas, las desmarca.
  void _alternarTodasLasCategorias() {
    setState(() {
      if (_todasLasCategorias) {
        _selectedCategories.clear();
      } else {
        _selectedCategories.addAll(GameCategories.all.map((c) => c.name));
      }
    });
  }

  String get _formattedTime {
    final mins = (_tiempoSeg ~/ 60).toString().padLeft(2, '0');
    final secs = (_tiempoSeg % 60).toString().padLeft(2, '0');
    return '$mins:$secs';
  }

  String get _roundMixLabel {
    if (_debateAbsurdo && _senalados) return '5 RONDAS MIXTAS';
    if (_debateAbsurdo) return '5 RONDAS DE DEBATE';
    if (_senalados) return '5 RONDAS DE SEÑALADOS';
    return 'ELIGE AL MENOS 1 MODO';
  }

  Future<void> _handleBackNavigation() async {
    if (!_hasUnsavedChanges) {
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final shouldLeave = await showBrutalistConfirmDialog(
      context: context,
      title: '¿Cancelar configuración?',
      message: 'Si regresas a la pantalla principal, perderás los ajustes seleccionados para esta partida.',
      cancelText: 'Seguir editando',
      confirmText: 'Salir',
    );

    if (shouldLeave && mounted) {
      Navigator.of(context).pop();
    }
  }

  bool _creando = false;

  Future<void> _submitSetup() async {
    if (_creando) return;
    final sala = _salaController.text.trim();
    final alias = _aliasController.text.trim();

    if (sala.isEmpty || alias.isEmpty) {
      _showError('Escribe un nombre para la sala y tu alias.');
      return;
    }
    if (_selectedCategories.isEmpty) {
      _showError('Selecciona al menos una categoría temática.');
      return;
    }
    if (!_debateAbsurdo && !_senalados) {
      _showError('Activa al menos un modo de juego.');
      return;
    }

    final modos = <String>{
      if (_debateAbsurdo) 'debate_absurdo',
      if (_senalados) 'senalados',
    };

    setState(() => _creando = true);
    final error = await widget.controller.crearSala(
      sala: sala,
      hostAlias: alias,
      categoriasSeleccionadas: _selectedCategories.toList(),
      modos: modos,
      tiempoSeg: _tiempoSeg,
    );
    if (!mounted) return;
    setState(() => _creando = false);
    if (error != null) {
      _showError(error);
      return;
    }

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => HostWaitingRoomScreen(controller: widget.controller),
      ),
    );
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.obsidian,
        content: Text(
          msg,
          style: const TextStyle(
            color: AppColors.cream,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _salaController.dispose();
    _aliasController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        _handleBackNavigation();
      },
      child: Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Cabecera editorial protagonista sin botón superior de regreso
                const _EditorialSetupHeader(),
                const SizedBox(height: 18),

                // 1. Datos de la sesión
                BrutalistCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'IDENTIDAD DE LA SALA',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _salaController,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: const InputDecoration(
                          labelText: 'Nombre de la sala',
                          hintText: 'Ej. Noche de Viernes',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _aliasController,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Tu alias (Anfitrión)',
                          hintText: 'Ej. Lucía',
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),

                // 2. Categorías temáticas con mini-cards ilustradas
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Flexible(
                      child: Text(
                        'CATEGORÍAS',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _SelectAllPill(
                          todasElegidas: _todasLasCategorias,
                          onTap: _alternarTodasLasCategorias,
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cream,
                            borderRadius: BorderRadius.circular(50),
                            border: Border.all(
                              color: AppColors.obsidian,
                              width: 2,
                            ),
                          ),
                          child: Text(
                            '${_selectedCategories.length} elegidas',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: GameCategories.all.length,
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                    childAspectRatio: 0.96,
                  ),
                  itemBuilder: (context, index) {
                    final category = GameCategories.all[index];
                    final isSelected = _selectedCategories.contains(
                      category.name,
                    );

                    return _CategoryMiniCard(
                      item: category,
                      isSelected: isSelected,
                      onTap: () {
                        setState(() {
                          if (isSelected) {
                            _selectedCategories.remove(category.name);
                          } else {
                            _selectedCategories.add(category.name);
                          }
                        });
                      },
                    );
                  },
                ),
                const SizedBox(height: 22),

                // 3. Modos de juego con personalidad visual
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'MODOS DE JUEGO',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.obsidian,
                        borderRadius: BorderRadius.circular(50),
                      ),
                      child: Text(
                        _roundMixLabel,
                        style: const TextStyle(
                          color: AppColors.cream,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _ModeSelectorCard(
                  title: 'Debate Absurdo',
                  description: 'Posturas opuestas e indefendibles cara a cara.',
                  isSelected: _debateAbsurdo,
                  onTap: () => setState(() => _debateAbsurdo = !_debateAbsurdo),
                ),
                const SizedBox(height: 12),
                _ModeSelectorCard(
                  title: 'Señalados',
                  description: 'Señala sin filtro a quien encaja en el dilema.',
                  isSelected: _senalados,
                  onTap: () => setState(() => _senalados = !_senalados),
                ),
                const SizedBox(height: 20),

                // 4. Tiempo de debate
                BrutalistCard(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'TIEMPO DE DEBATE',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 0.6,
                              ),
                            ),
                            SizedBox(height: 2),
                            Text(
                              'Reloj por ronda oral',
                              style: TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                      Row(
                        children: [
                          _StepperButton(
                            icon: Icons.remove,
                            onTap: _tiempoSeg > 60
                                ? () => setState(() => _tiempoSeg -= 30)
                                : null,
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                            child: Text(
                              _formattedTime,
                              style: const TextStyle(
                                fontSize: 22,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ),
                          _StepperButton(
                            icon: Icons.add,
                            onTap: _tiempoSeg < 300
                                ? () => setState(() => _tiempoSeg += 30)
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 26),

                BrutalistButton(
                  label: _creando ? 'Creando sala...' : 'Crear Sala',
                  onPressed: _creando ? null : _submitSetup,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Píldora de selección masiva junto al contador de categorías.
/// `Todas` → marca las 6; con las 6 marcadas pasa a `Desmarcar` (invertida).
class _SelectAllPill extends StatelessWidget {
  final bool todasElegidas;
  final VoidCallback onTap;

  const _SelectAllPill({required this.todasElegidas, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final fg = todasElegidas ? AppColors.cream : AppColors.obsidian;
    return Semantics(
      button: true,
      label: todasElegidas
          ? 'Desmarcar todas las categorías'
          : 'Seleccionar todas las categorías',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: todasElegidas ? AppColors.obsidian : AppColors.lavender,
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: AppColors.obsidian, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                todasElegidas
                    ? Icons.remove_done_rounded
                    : Icons.done_all_rounded,
                size: 13,
                color: fg,
              ),
              const SizedBox(width: 4),
              Text(
                todasElegidas ? 'Desmarcar' : 'Todas',
                style: TextStyle(
                  color: fg,
                  fontSize: 11,
                  fontWeight: FontWeight.w900,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EditorialSetupHeader extends StatelessWidget {
  const _EditorialSetupHeader();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppColors.cream,
            borderRadius: BorderRadius.circular(50),
            border: Border.all(color: AppColors.obsidian, width: 2),
          ),
          child: const Text(
            'NUEVA SESIÓN • ANFITRIÓN',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w900,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Text(
              'ARMA LA',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.w900,
                letterSpacing: -1.0,
                height: 1.0,
              ),
            ),
            const SizedBox(width: 8),
            Transform.rotate(
              angle: -0.05,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: AppColors.obsidian,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Text(
                  'MESA',
                  style: TextStyle(
                    fontSize: 28,
                    fontWeight: FontWeight.w900,
                    color: AppColors.cream,
                    letterSpacing: 0.5,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _CategoryMiniCard extends StatelessWidget {
  final GameCategoryItem item;
  final bool isSelected;
  final VoidCallback onTap;

  const _CategoryMiniCard({
    required this.item,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected ? AppColors.obsidian : AppColors.cream;
    final fgColor = isSelected ? AppColors.cream : AppColors.obsidian;

    return GestureDetector(
      onTap: onTap,
      child: BrutalistCard(
        backgroundColor: bgColor,
        padding: const EdgeInsets.all(12),
        shadowOffset: isSelected ? const Offset(4, 4) : const Offset(2, 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: isSelected ? AppColors.lavender : Colors.transparent,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppColors.cream : AppColors.obsidian,
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? const Icon(
                          Icons.check_rounded,
                          size: 14,
                          color: AppColors.obsidian,
                        )
                      : null,
                ),
              ],
            ),
            Expanded(
              child: Center(
                child: Container(
                  width: 68,
                  height: 68,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.lavender,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSelected ? AppColors.cream : AppColors.obsidian,
                      width: 2,
                    ),
                  ),
                  child: Image.asset(item.assetPath, fit: BoxFit.contain),
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              item.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w900,
                height: 1.15,
                color: fgColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeSelectorCard extends StatelessWidget {
  final String title;
  final String description;
  final bool isSelected;
  final VoidCallback onTap;

  const _ModeSelectorCard({
    required this.title,
    required this.description,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final bgColor = isSelected ? AppColors.obsidian : AppColors.cream;
    final fgColor = isSelected ? AppColors.cream : AppColors.obsidian;

    return Semantics(
      button: true,
      toggled: isSelected,
      label: 'Modo $title',
      child: GestureDetector(
        onTap: onTap,
        child: BrutalistCard(
          backgroundColor: bgColor,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          shadowOffset: isSelected ? const Offset(4, 4) : const Offset(2, 2),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w900,
                        color: fgColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      description,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: fgColor.withValues(alpha: 0.85),
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? AppColors.cream : Colors.transparent,
                  borderRadius: BorderRadius.circular(50),
                  border: Border.all(
                    color: isSelected ? AppColors.cream : AppColors.obsidian,
                    width: 2,
                  ),
                ),
                child: Text(
                  isSelected ? 'ON' : 'OFF',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w900,
                    color: isSelected ? AppColors.obsidian : fgColor,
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

class _StepperButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;

  const _StepperButton({required this.icon, this.onTap});

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 38,
        height: 38,
        decoration: BoxDecoration(
          color: enabled
              ? AppColors.obsidian
              : AppColors.obsidian.withValues(alpha: 0.25),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: AppColors.cream, size: 20),
      ),
    );
  }
}
