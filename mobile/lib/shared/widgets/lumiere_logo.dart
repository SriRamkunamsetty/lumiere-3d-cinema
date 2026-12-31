import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Displays the bespoke generated Lumiere emblem with graceful vector fallback.
class LumiereLogo extends StatelessWidget {
  const LumiereLogo({super.key, this.size = 64, this.showGlow = true});

  final double size;
  final bool showGlow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(size * 0.26),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: AppColors.gold.withValues(alpha: 0.28),
                  blurRadius: size * 0.45,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size * 0.26),
        child: Image.asset(
          'assets/images/lumiere_logo.jpg',
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            decoration: BoxDecoration(
              color: AppColors.obsidian,
              borderRadius: BorderRadius.circular(size * 0.26),
              border: Border.all(color: AppColors.gold, width: 1.6),
            ),
            child: Icon(Icons.theaters_rounded, color: AppColors.gold, size: size * 0.52),
          ),
        ),
      ),
    );
  }
}
