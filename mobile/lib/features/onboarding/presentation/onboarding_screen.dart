import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/liquid_glass.dart';
import '../../../shared/widgets/liquid_motion.dart';

class _CinematicSlide {
  const _CinematicSlide({
    required this.asset,
    required this.kicker,
    required this.title,
    required this.subtitle,
  });

  final String asset;
  final String kicker;
  final String title;
  final String subtitle;
}

/// Real cinematic full-bleed onboarding inspired by Apple TV+ / IMAX flagship launches.
/// Features photorealistic theater photography, Ken Burns slow motion, parallax transitions,
/// and authentic iOS Fluid Liquid Glass overlays.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with TickerProviderStateMixin {
  final PageController _pageCtrl = PageController();
  late final AnimationController _kenBurns = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 12),
  )..repeat(reverse: true);

  double _page = 0;
  int _index = 0;

  static const _slides = [
    _CinematicSlide(
      asset: 'assets/onboarding/hall.jpg',
      kicker: 'SPATIAL 3D AUDITORIUM',
      title: 'Step inside\nbefore you book.',
      subtitle:
          'Walk through photorealistic 3D halls, inspect every sofa row, and claim your ideal sightline.',
    ),
    _CinematicSlide(
      asset: 'assets/onboarding/projection.jpg',
      kicker: 'LIVE PROJECTION PREVIEW',
      title: 'Feel the screen\nfrom your exact seat.',
      subtitle:
          'Watch official trailers projected on the curved CinemaScope screen with real-time acoustics.',
    ),
    _CinematicSlide(
      asset: 'assets/onboarding/pass.jpg',
      kicker: 'INSTANT TICKETING',
      title: 'Reserve in seconds.\nShare your 3D view.',
      subtitle:
          'Live seat holds, UPI & card checkout, instant QR passes, and shareable 3D seat cards.',
    ),
  ];

  @override
  void initState() {
    super.initState();
    _pageCtrl.addListener(() {
      if (mounted) {
        setState(() => _page = _pageCtrl.page ?? 0);
      }
    });
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _kenBurns.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await ref.read(onboardingDoneProvider.notifier).markCompleted();
    if (mounted) context.go('/auth');
  }

  void _next() {
    HapticFeedback.lightImpact();
    if (_index == _slides.length - 1) {
      _finish();
    } else {
      _pageCtrl.nextPage(
        duration: const Duration(milliseconds: 520),
        curve: Curves.easeOutQuart,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _slides.length - 1;
    final topPad = MediaQuery.paddingOf(context).top;
    final botPad = MediaQuery.paddingOf(context).bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed Parallax Photorealistic Cinema Slides with Slow Ken Burns Motion
            PageView.builder(
              controller: _pageCtrl,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (i) => setState(() => _index = i),
              itemCount: _slides.length,
              itemBuilder: (context, i) {
                final slide = _slides[i];
                final delta = (i - _page).clamp(-1.0, 1.0);

                return ClipRect(
                  child: AnimatedBuilder(
                    animation: _kenBurns,
                    builder: (_, child) {
                      final zoom = 1.03 + 0.06 * _kenBurns.value;
                      return Transform.translate(
                        offset: Offset(delta * 42, 0),
                        child: Transform.scale(
                          scale: zoom,
                          child: child,
                        ),
                      );
                    },
                    child: Image.asset(
                      slide.asset,
                      fit: BoxFit.cover,
                      alignment: Alignment.center,
                      filterQuality: FilterQuality.medium,
                    ),
                  ),
                );
              },
            ),

            // Top cinematic vignette for wordmark & Liquid Glass Skip pill
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              height: topPad + 110,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        Color(0xA6000000),
                        Color(0x33000000),
                        Colors.transparent,
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Deep cinematic bottom scrim so white editorial typography glows crisply
            const Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              height: 460,
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [0.0, 0.35, 0.72, 1.0],
                      colors: [
                        Colors.transparent,
                        Color(0x88000000),
                        Color(0xDF000000),
                        Color(0xFA000000),
                      ],
                    ),
                  ),
                ),
              ),
            ),

            // Top Editorial Brand Bar
            Positioned(
              top: topPad + 14,
              left: 22,
              right: 20,
              child: Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Color(0xFFD4AF66),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(color: Color(0xFFD4AF66), blurRadius: 8),
                      ],
                    ),
                  ),
                  const SizedBox(width: 9),
                  const Text(
                    'LUMIERE',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 4.5,
                    ),
                  ),
                  const Spacer(),
                  LiquidTap(
                    onTap: _finish,
                    child: const LiquidGlassPill(
                      forceDark: true,
                      padding: EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                      child: Text(
                        'Skip',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Bottom Editorial Copy + Morphing Progress + Tactile Liquid Glass CTA
            Positioned(
              left: 24,
              right: 24,
              bottom: math.max(botPad, 16) + 20,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 380),
                    switchInCurve: Curves.easeOutQuart,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, anim) {
                      return FadeTransition(
                        opacity: anim,
                        child: SlideTransition(
                          position: Tween<Offset>(
                            begin: const Offset(0, 0.14),
                            end: Offset.zero,
                          ).animate(anim),
                          child: child,
                        ),
                      );
                    },
                    child: Column(
                      key: ValueKey(_index),
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _slides[_index].kicker,
                          style: const TextStyle(
                            color: Color(0xFFD4AF66),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _slides[_index].title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 36,
                            fontWeight: FontWeight.w800,
                            height: 1.06,
                            letterSpacing: -0.9,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          _slides[_index].subtitle,
                          style: TextStyle(
                            color: Colors.white.withValues(alpha: 0.78),
                            fontSize: 14.5,
                            fontWeight: FontWeight.w400,
                            height: 1.48,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 28),

                  // Bottom Controls Row: Morphing Dots + White Pill CTA
                  Row(
                    children: [
                      Row(
                        children: List.generate(_slides.length, (i) {
                          final active = i == _index;
                          return AnimatedContainer(
                            duration: const Duration(milliseconds: 280),
                            curve: Curves.easeOutCubic,
                            margin: const EdgeInsets.only(right: 7),
                            width: active ? 28 : 7,
                            height: 7,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(999),
                              color: active
                                  ? Colors.white
                                  : Colors.white.withValues(alpha: 0.30),
                            ),
                          );
                        }),
                      ),
                      const Spacer(),
                      LiquidTap(
                        scaleDown: 0.94,
                        onTap: _next,
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          padding: EdgeInsets.symmetric(
                            horizontal: isLast ? 26 : 22,
                            vertical: 15,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(999),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.white.withValues(alpha: 0.22),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                isLast ? 'Enter Lumiere' : 'Continue',
                                style: const TextStyle(
                                  color: Colors.black,
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(width: 6),
                              const Icon(
                                Icons.arrow_forward_rounded,
                                color: Colors.black,
                                size: 17,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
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
