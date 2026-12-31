import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class PillNavItem {
  const PillNavItem({required this.icon, required this.activeIcon, required this.label});
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Floating frosted Pill Navigation Bar framed by a soft smoky/foggy gradient veil.
class FoggyPillNavBar extends StatelessWidget {
  const FoggyPillNavBar({
    super.key,
    required this.currentIndex,
    required this.onTap,
    required this.items,
  });

  final int currentIndex;
  final ValueChanged<int> onTap;
  final List<PillNavItem> items;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final fogBase = isDark ? AppColors.obsidian : AppColors.ivory;
    final pillTint = isDark
        ? const Color(0xFF1A1623).withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.76);
    final borderGlow = isDark
        ? AppColors.gold.withValues(alpha: 0.28)
        : AppColors.burgundy.withValues(alpha: 0.18);

    return IgnorePointer(
      ignoring: false,
      child: Container(
        // Soft smoke / fog fade rising gently behind the floating pill bar
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.35, 0.72, 1.0],
            colors: [
              fogBase.withValues(alpha: 0.0),
              fogBase.withValues(alpha: 0.38),
              fogBase.withValues(alpha: 0.78),
              fogBase.withValues(alpha: 0.96),
            ],
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          16,
          28,
          16,
          MediaQuery.of(context).padding.bottom + 14,
        ),
        child: Stack(
          alignment: Alignment.center,
          children: [
            // Soft diffused burgundy/gold mist halo beneath the pill
            Positioned(
              bottom: 6,
              left: 36,
              right: 36,
              child: Container(
                height: 36,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  boxShadow: [
                    BoxShadow(
                      color: (isDark ? AppColors.burgundy : AppColors.gold)
                          .withValues(alpha: isDark ? 0.36 : 0.25),
                      blurRadius: 34,
                      spreadRadius: 6,
                    ),
                    BoxShadow(
                      color: (isDark ? AppColors.gold : AppColors.burgundy)
                          .withValues(alpha: isDark ? 0.16 : 0.12),
                      blurRadius: 48,
                      spreadRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.pill),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: Container(
                  height: 64,
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  decoration: BoxDecoration(
                    color: pillTint,
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    border: Border.all(color: borderGlow, width: 1.1),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: isDark
                          ? [
                              Colors.white.withValues(alpha: 0.09),
                              const Color(0xFF1A1623).withValues(alpha: 0.72),
                              AppColors.burgundy.withValues(alpha: 0.20),
                            ]
                          : [
                              Colors.white.withValues(alpha: 0.88),
                              const Color(0xFFF6F1E9).withValues(alpha: 0.76),
                              AppColors.gold.withValues(alpha: 0.12),
                            ],
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: List.generate(items.length, (i) {
                      final active = i == currentIndex;
                      final item = items[i];
                      return Expanded(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(i),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 260),
                            curve: Curves.easeOutCubic,
                            padding: const EdgeInsets.symmetric(vertical: 6),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadii.pill),
                              color: active
                                  ? (isDark
                                      ? AppColors.burgundy.withValues(alpha: 0.72)
                                      : AppColors.burgundy)
                                  : Colors.transparent,
                              border: active
                                  ? Border.all(
                                      color: AppColors.gold.withValues(alpha: 0.5),
                                      width: 0.9,
                                    )
                                  : null,
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  active ? item.activeIcon : item.icon,
                                  size: 20,
                                  color: active
                                      ? (isDark ? AppColors.gold : Colors.white)
                                      : context.mutedText,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.5,
                                    fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                    color: active
                                        ? Colors.white
                                        : context.mutedText,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }),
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
