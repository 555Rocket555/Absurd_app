import 'package:flutter/material.dart';

import '../constants/app_colors.dart';
import 'brutalist_card.dart';

/// Modal neobrutalista de solo lectura con botón de cierre.
/// Los textos viven en `lib/core/constants/app_info_content.dart`.
Future<void> showAppInfoDialog({
  required BuildContext context,
  required String titulo,
  required String cuerpo,
}) {
  final parrafos = cuerpo
      .split('\n\n')
      .map((p) => p.trim())
      .where((p) => p.isNotEmpty)
      .toList();

  return showDialog<void>(
    context: context,
    barrierColor: AppColors.obsidian.withValues(alpha: 0.65),
    builder: (context) {
      return Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: BrutalistCard(
            padding: const EdgeInsets.fromLTRB(20, 16, 14, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        titulo,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                    Semantics(
                      button: true,
                      label: 'Cerrar',
                      child: GestureDetector(
                        onTap: () => Navigator.of(context).pop(),
                        child: Container(
                          width: 36,
                          height: 36,
                          decoration: BoxDecoration(
                            color: AppColors.obsidian,
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: AppColors.obsidian,
                              width: 2.5,
                            ),
                          ),
                          child: const Icon(
                            Icons.close_rounded,
                            color: AppColors.cream,
                            size: 20,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.only(right: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final p in parrafos)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Text(
                              p,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                height: 1.4,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
