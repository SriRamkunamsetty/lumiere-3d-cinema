import 'dart:ui';

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Authentic iOS Fluid Liquid Glass surface (adaptive to Pure White Light & OLED Black Dark modes).
/// Uses a single GPU-friendly frosted blur layer + crisp specular hairline rim highlight.
class LiquidGlassSurface extends StatelessWidget {
  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = const BorderRadius.all(Radius.circular(20)),
    this.padding,
    this.sigma = 20,
    this.tintOpacity,
    this.showShadow = true,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final double sigma;
  final double? tintOpacity;
  final bool showShadow;

  @override
  Widget build(BuildContext context) {
    final dark = context.isDark;
    final bgColor = dark
        ? const Color(0xFF121218).withValues(alpha: tintOpacity ?? 0.68)
        : const Color(0xFFFFFFFF).withValues(alpha: tintOpacity ?? 0.78);
    final borderColor = dark
        ? Colors.white.withValues(alpha: 0.16)
        : Colors.white.withValues(alpha: 0.92);
    final outerStroke = dark
        ? Colors.white.withValues(alpha: 0.08)
        : Colors.black.withValues(alpha: 0.08);

    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(color: outerStroke, width: 0.7),
        boxShadow: showShadow
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: dark ? 0.36 : 0.09),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
          child: Container(
            padding: padding,
            decoration: BoxDecoration(
              borderRadius: borderRadius,
              color: bgColor,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: dark
                    ? [
                        Colors.white.withValues(alpha: 0.10),
                        Colors.white.withValues(alpha: 0.02),
                      ]
                    : [
                        Colors.white.withValues(alpha: 0.72),
                        Colors.white.withValues(alpha: 0.38),
                      ],
              ),
              border: Border.all(color: borderColor, width: 0.9),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Compact adaptive frosted glass pill for overlays (camera controls, Skip, trailer controls).
class LiquidGlassPill extends StatelessWidget {
  const LiquidGlassPill({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    this.forceDark = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final bool forceDark;

  @override
  Widget build(BuildContext context) {
    final dark = forceDark || context.isDark;
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            color: dark
                ? const Color(0xFF101016).withValues(alpha: 0.62)
                : Colors.white.withValues(alpha: 0.78),
            border: Border.all(
              color: dark
                  ? Colors.white.withValues(alpha: 0.22)
                  : Colors.black.withValues(alpha: 0.09),
              width: 0.9,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? 0.30 : 0.08),
                blurRadius: 14,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}
