import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/lumiere_logo.dart';

class _SlideData {
  const _SlideData({
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.accent,
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final IconData icon;
  final Color accent;
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _pageCtrl = PageController();
  int _index = 0;

  static const _slides = [
    _SlideData(
      eyebrow: 'WELCOME TO LUMIERE',
      title: 'Step Inside Before\nYou Book',
      subtitle:
          'Explore photorealistic 3D cinema auditoriums sculpted in Blender and rendered smoothly on your phone.',
      icon: Icons.view_in_ar_rounded,
      accent: AppColors.gold,
    ),
    _SlideData(
      eyebrow: 'LIVE PROJECTION',
      title: 'Watch Real Trailers\nOn The Big Screen',
      subtitle:
          'Stream authorized teasers right on the curved 2.39:1 CinemaScope screen while checking your exact seat view.',
      icon: Icons.live_tv_rounded,
      accent: AppColors.burgundyBright,
    ),
    _SlideData(
      eyebrow: 'SMART & INSTANT',
      title: 'Nearby Theaters &\nReal-Time Seat Locks',
      subtitle:
          'Pick your city, select luxury plush sofas with clear row & seat numbers, and receive instant digital QR tickets.',
      icon: Icons.confirmation_number_rounded,
      accent: AppColors.seatAvailable,
    ),
  ];

  Future<void> _finish() async {
    await ref.read(onboardingDoneProvider.notifier).markCompleted();
    if (mounted) context.go('/auth');
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isLast = _index == _slides.length - 1;
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -0.35),
            radius: 1.25,
            colors: [
              _slides[_index].accent.withValues(alpha: context.isDark ? 0.24 : 0.14),
              Theme.of(context).scaffoldBackgroundColor,
            ],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                child: Row(
                  children: [
                    const LumiereLogo(size: 36, showGlow: false),
                    const SizedBox(width: 10),
                    Text(
                      'LUMIERE',
                      style: TextStyle(
                        letterSpacing: 4,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: context.accentGold,
                      ),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: _finish,
                      child: Text('Skip', style: TextStyle(color: context.mutedText)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: PageView.builder(
                  controller: _pageCtrl,
                  onPageChanged: (i) => setState(() => _index = i),
                  itemCount: _slides.length,
                  itemBuilder: (context, i) {
                    final s = _slides[i];
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 28),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 148,
                            height: 148,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: s.accent.withValues(alpha: 0.14),
                              border: Border.all(color: s.accent.withValues(alpha: 0.55), width: 1.4),
                            ),
                            child: i == 0
                                ? const Center(child: LumiereLogo(size: 88))
                                : Icon(s.icon, size: 68, color: s.accent),
                          ),
                          const SizedBox(height: 40),
                          Text(
                            s.eyebrow,
                            style: TextStyle(
                              fontSize: 11,
                              letterSpacing: 2.6,
                              fontWeight: FontWeight.w700,
                              color: context.accentGold,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.title,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 30, height: 1.15, fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            s.subtitle,
                            textAlign: TextAlign.center,
                            style: TextStyle(fontSize: 14.5, height: 1.55, color: context.mutedText),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _slides.length,
                  (i) => AnimatedContainer(
                    duration: const Duration(milliseconds: 240),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: i == _index ? 28 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(99),
                      color: i == _index ? context.accentGold : context.borderCol,
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(24),
                child: ElevatedButton(
                  onPressed: () {
                    if (isLast) {
                      _finish();
                    } else {
                      _pageCtrl.nextPage(
                        duration: const Duration(milliseconds: 320),
                        curve: Curves.easeOutCubic,
                      );
                    }
                  },
                  child: Text(isLast ? 'GET STARTED' : 'NEXT'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
