import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../services/llm_game_master_service.dart';
import '../constants/app_colors.dart';

/// Etiqueta de depuración con el origen de un texto del Game Master
/// (`GROQ · 120B · 680ms` o `BANCO LOCAL`). Solo existe en `kDebugMode` y
/// cuando hay [meta]; en release no ocupa espacio.
class EtiquetaOrigenIa extends StatelessWidget {
  final MetaLlm? meta;

  const EtiquetaOrigenIa({super.key, required this.meta});

  @override
  Widget build(BuildContext context) {
    final m = meta;
    if (!kDebugMode || m == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.cream,
        border: Border.all(color: AppColors.obsidian, width: 1),
      ),
      child: Text(
        m.etiqueta,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: AppColors.obsidian,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
