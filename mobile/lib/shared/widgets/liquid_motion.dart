import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Global iOS-style 120Hz bouncing spring scroll behavior across the entire app.
class IOSFluidScrollBehavior extends MaterialScrollBehavior {
  const IOSFluidScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics());
  }
}

/// Tactile iOS spring press micro-animation with subtle haptic feedback.
class LiquidTap extends StatefulWidget {
  const LiquidTap({
    super.key,
    required this.child,
    this.onTap,
    this.scaleDown = 0.95,
    this.haptic = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scaleDown;
  final bool haptic;

  @override
  State<LiquidTap> createState() => _LiquidTapState();
}

class _LiquidTapState extends State<LiquidTap> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    reverseDuration: const Duration(milliseconds: 240),
    lowerBound: 0.0,
    upperBound: 1.0,
  );

  late final Animation<double> _scale = Tween<double>(
    begin: 1.0,
    end: widget.scaleDown,
  ).animate(CurvedAnimation(
    parent: _ctrl,
    curve: Curves.easeOut,
    reverseCurve: Curves.elasticOut,
  ));

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: widget.onTap == null ? null : (_) => _ctrl.forward(),
      onTapUp: widget.onTap == null
          ? null
          : (_) {
              _ctrl.reverse();
              if (widget.haptic) HapticFeedback.lightImpact();
              widget.onTap?.call();
            },
      onTapCancel: () => _ctrl.reverse(),
      child: ScaleTransition(scale: _scale, child: widget.child),
    );
  }
}

/// Smooth staggered 120Hz entrance fade + gentle vertical lift.
class LiquidEntrance extends StatefulWidget {
  const LiquidEntrance({
    super.key,
    required this.child,
    this.delayMs = 0,
    this.offsetY = 18,
  });

  final Widget child;
  final int delayMs;
  final double offsetY;

  @override
  State<LiquidEntrance> createState() => _LiquidEntranceState();
}

class _LiquidEntranceState extends State<LiquidEntrance>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _opacity =
      CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic);
  late final Animation<Offset> _slide = Tween<Offset>(
    begin: Offset(0, widget.offsetY / 100),
    end: Offset.zero,
  ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutQuart));

  @override
  void initState() {
    super.initState();
    if (widget.delayMs == 0) {
      _ctrl.forward();
    } else {
      Future<void>.delayed(Duration(milliseconds: widget.delayMs), () {
        if (mounted) _ctrl.forward();
      });
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: _opacity,
      child: SlideTransition(position: _slide, child: widget.child),
    );
  }
}
