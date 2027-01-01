import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/cinemas/presentation/nearby_cinemas_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/profile/presentation/profile_settings_screen.dart';
import '../providers/app_providers.dart';
import 'pill_nav_bar.dart';

/// Main app shell with EXACTLY 3 crisp screens in the floating Pill Nav Bar:
/// Home • Cinemas • Settings (Bookings, QR Tickets, Theme, Location, etc. live cleanly inside Settings!)
class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const _items = [
    PillNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    PillNavItem(icon: Icons.theaters_outlined, activeIcon: Icons.theaters_rounded, label: 'Cinemas'),
    PillNavItem(icon: Icons.settings_outlined, activeIcon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(navTabProvider).clamp(0, 2);

    const pages = [
      HomeScreen(),
      NearbyCinemasScreen(),
      ProfileSettingsScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            transitionBuilder: (child, anim) => FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.985, end: 1.0).animate(anim),
                child: child,
              ),
            ),
            child: KeyedSubtree(
              key: ValueKey<int>(tab),
              child: pages[tab],
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FoggyPillNavBar(
              currentIndex: tab,
              items: _items,
              onTap: (i) => ref.read(navTabProvider.notifier).state = i,
            ),
          ),
        ],
      ),
    );
  }
}
