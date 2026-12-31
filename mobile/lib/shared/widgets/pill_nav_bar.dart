import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class PillNavItem {
  const PillNavItem({required this.icon, required this.activeIcon, required this.label});
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// Sleek 3-tab floating frosted Pill Nav Bar (Home, Cinemas, Settings)
/// Wrapped in RepaintBoundary with optimized blur so Light/Dark transitions stay fluid!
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
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final pillFill = isDark
        ? const Color(0xFF18181C).withValues(alpha: 0.86)
        : const Color(0xFFFFFFFF).withValues(alpha: 0.88);
    final activePill = isDark
        ? const Color(0xFF2C2C33)
        : const Color(0xFFEEEEF2);
    final activeFg = isDark ? Colors.white : AppColors.lightInk;
    final mutedFg = isDark ? const Color(0xFF8E8E98) : const Color(0xFF6B6B76);

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.4, 0.85, 1.0],
            colors: [
              bg.withValues(alpha: 0.0),
              bg.withValues(alpha: 0.35),
              bg.withValues(alpha: 0.78),
              bg.withValues(alpha: 0.96),
            ],
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          42,
          20,
          42,
          MediaQuery.of(context).padding.bottom + 14,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.12),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 14, sigmaY: 14),
              child: Container(
                height: 62,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: pillFill,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: isDark ? const Color(0xFF2E2E36) : const Color(0xFFE5E5EA),
                  ),
                ),
                child: Row(
                  children: List.generate(items.length, (i) {
                    final active = i == currentIndex;
                    final item = items[i];
                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTap(i),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          curve: Curves.easeOutCubic,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadii.pill),
                            color: active ? activePill : Colors.transparent,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                active ? item.activeIcon : item.icon,
                                size: 21,
                                color: active ? activeFg : mutedFg,
                              ),
                              const SizedBox(height: 2),
                              Text(
                                item.label,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                  color: active ? activeFg : mutedFg,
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
        ),
      ),
    );
  }
}
