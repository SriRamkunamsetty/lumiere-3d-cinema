import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';

import '../../core/theme/app_theme.dart';

class PillNavItem {
  const PillNavItem({required this.icon, required this.activeIcon, required this.label});
  final IconData icon;
  final IconData activeIcon;
  final String label;
}

/// True iOS 120Hz Fluid Liquid Pill Navigation Bar.
/// Drives a spring-physics sliding glass capsule with elastic horizontal stretch,
/// subtle icon overshoot bounce, haptic feedback, and soft smoky mist fade beneath.
class FoggyPillNavBar extends StatefulWidget {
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
  State<FoggyPillNavBar> createState() => _FoggyPillNavBarState();
}

class _FoggyPillNavBarState extends State<FoggyPillNavBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _posCtrl;
  double _targetIdx = 0;

  @override
  void initState() {
    super.initState();
    _targetIdx = widget.currentIndex.toDouble();
    _posCtrl = AnimationController.unbounded(vsync: this, value: _targetIdx);
  }

  @override
  void didUpdateWidget(covariant FoggyPillNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.currentIndex != widget.currentIndex) {
      _springTo(widget.currentIndex.toDouble());
    }
  }

  void _springTo(double target) {
    _targetIdx = target;
    const spring = SpringDescription(mass: 0.9, stiffness: 360, damping: 24);
    final sim = SpringSimulation(spring, _posCtrl.value, target, _posCtrl.velocity);
    _posCtrl.animateWith(sim);
  }

  @override
  void dispose() {
    _posCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    final bg = isDark ? AppColors.darkBg : AppColors.lightBg;
    final pillFill = isDark
        ? const Color(0xFF19191E).withValues(alpha: 0.84)
        : Colors.white.withValues(alpha: 0.88);
    final thumbFill = isDark
        ? const Color(0xFF2E2E37)
        : const Color(0xFFEDEDF2);
    final activeFg = isDark ? Colors.white : AppColors.lightInk;
    final mutedFg = isDark ? const Color(0xFF8C8C98) : const Color(0xFF6B6B76);
    final count = widget.items.length;

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0.0, 0.42, 0.85, 1.0],
            colors: [
              bg.withValues(alpha: 0.0),
              bg.withValues(alpha: 0.36),
              bg.withValues(alpha: 0.78),
              bg.withValues(alpha: 0.97),
            ],
          ),
        ),
        padding: EdgeInsets.fromLTRB(
          38,
          20,
          38,
          MediaQuery.of(context).padding.bottom + 14,
        ),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.55 : 0.14),
                blurRadius: 28,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(AppRadii.pill),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: Container(
                height: 64,
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: pillFill,
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  border: Border.all(
                    color: isDark ? const Color(0xFF32323B) : const Color(0xFFE6E6EC),
                    width: 1.0,
                  ),
                ),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final slotW = constraints.maxWidth / count;
                    return AnimatedBuilder(
                      animation: _posCtrl,
                      builder: (context, _) {
                        final clampedPos = _posCtrl.value.clamp(-0.15, count - 0.85);
                        // Elastic liquid stretch proportional to distance from rest target
                        final dist = (_targetIdx - _posCtrl.value).abs().clamp(0.0, 1.0);
                        final stretch = dist * slotW * 0.22;
                        final left = clampedPos * slotW - stretch / 2;
                        final width = slotW + stretch;

                        return Stack(
                          children: [
                            // Liquid sliding glass capsule indicator
                            Positioned(
                              left: left,
                              top: 0,
                              bottom: 0,
                              width: width,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: thumbFill,
                                  borderRadius: BorderRadius.circular(AppRadii.pill),
                                  border: Border.all(
                                    color: isDark
                                        ? Colors.white.withValues(alpha: 0.12)
                                        : Colors.white.withValues(alpha: 0.9),
                                    width: 1.0,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.06),
                                      blurRadius: 10,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            // Tab buttons with elastic pop icon scaling
                            Row(
                              children: List.generate(count, (i) {
                                final proximity = (1.0 - (_posCtrl.value - i).abs()).clamp(0.0, 1.0);
                                final active = i == widget.currentIndex;
                                final item = widget.items[i];
                                final color = Color.lerp(mutedFg, activeFg, proximity)!;
                                return Expanded(
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onTap: () {
                                      HapticFeedback.selectionClick();
                                      widget.onTap(i);
                                    },
                                    child: Transform.scale(
                                      scale: 1.0 + proximity * 0.08,
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            active ? item.activeIcon : item.icon,
                                            size: 21,
                                            color: color,
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            item.label,
                                            style: TextStyle(
                                              fontSize: 10.5,
                                              fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                                              color: color,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
