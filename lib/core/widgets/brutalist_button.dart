import 'package:flutter/material.dart';

import '../constants/app_colors.dart';

class BrutalistButton extends StatefulWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool isPrimary;
  final IconData? icon;
  final bool fullWidth;

  const BrutalistButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.isPrimary = true,
    this.icon,
    this.fullWidth = true,
  });

  @override
  State<BrutalistButton> createState() => _BrutalistButtonState();
}

class _BrutalistButtonState extends State<BrutalistButton> {
  bool _isPressed = false;

  @override
  Widget build(BuildContext context) {
    final bool isEnabled = widget.onPressed != null;
    final Color bgColor = !isEnabled
        ? AppColors.obsidian.withValues(alpha: 0.35)
        : (widget.isPrimary ? AppColors.obsidian : AppColors.cream);
    final Color fgColor = !isEnabled
        ? AppColors.cream.withValues(alpha: 0.75)
        : (widget.isPrimary ? AppColors.cream : AppColors.obsidian);
    final Color shadowColor = widget.isPrimary
        ? AppColors.cream
        : AppColors.obsidian;

    const double offset = 4.0;

    return GestureDetector(
      onTapDown: isEnabled ? (_) => setState(() => _isPressed = true) : null,
      onTapUp: isEnabled
          ? (_) {
              setState(() => _isPressed = false);
              widget.onPressed?.call();
            }
          : null,
      onTapCancel: isEnabled ? () => setState(() => _isPressed = false) : null,
      child: Padding(
        padding: const EdgeInsets.only(right: offset, bottom: offset),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (isEnabled)
              Positioned.fill(
                child: Transform.translate(
                  offset: const Offset(offset, offset),
                  child: Container(
                    decoration: BoxDecoration(
                      color: shadowColor,
                      borderRadius: BorderRadius.circular(50),
                      border: Border.all(color: AppColors.obsidian, width: 2.5),
                    ),
                  ),
                ),
              ),
            AnimatedContainer(
              duration: const Duration(milliseconds: 80),
              width: widget.fullWidth ? double.infinity : null,
              transform: Matrix4.translationValues(
                _isPressed ? offset : 0,
                _isPressed ? offset : 0,
                0,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(50),
                border: Border.all(
                  color: isEnabled
                      ? AppColors.obsidian
                      : AppColors.obsidian.withValues(alpha: 0.4),
                  width: 2.5,
                ),
              ),
              child: Row(
                mainAxisSize: widget.fullWidth
                    ? MainAxisSize.max
                    : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: fgColor, size: 20),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      widget.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: fgColor,
                        fontSize: 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
