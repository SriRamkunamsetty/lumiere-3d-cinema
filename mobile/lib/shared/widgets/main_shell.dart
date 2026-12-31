import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/cinemas/presentation/nearby_cinemas_screen.dart';
import '../../features/home/presentation/home_screen.dart';
import '../../features/profile/presentation/profile_settings_screen.dart';
import '../../features/tickets/presentation/ticket_screen.dart';
import '../providers/app_providers.dart';
import 'pill_nav_bar.dart';

/// Main app shell featuring the floating foggy/smoky Pill Navigation Bar.
class MainShell extends ConsumerWidget {
  const MainShell({super.key});

  static const _items = [
    PillNavItem(icon: Icons.home_outlined, activeIcon: Icons.home_rounded, label: 'Home'),
    PillNavItem(icon: Icons.location_on_outlined, activeIcon: Icons.location_on_rounded, label: 'Cinemas'),
    PillNavItem(icon: Icons.view_in_ar_outlined, activeIcon: Icons.view_in_ar_rounded, label: '3D Hall'),
    PillNavItem(icon: Icons.confirmation_num_outlined, activeIcon: Icons.confirmation_num_rounded, label: 'Tickets'),
    PillNavItem(icon: Icons.settings_outlined, activeIcon: Icons.settings_rounded, label: 'Settings'),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tab = ref.watch(navTabProvider);

    final pages = const [
      HomeScreen(),
      NearbyCinemasScreen(),
      SizedBox.shrink(), // index 2 launches full-screen immersive 3D Blender auditorium!
      TicketsScreen(),
      ProfileSettingsScreen(),
    ];

    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          IndexedStack(
            index: tab == 2 ? 0 : tab,
            children: pages,
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: FoggyPillNavBar(
              currentIndex: tab,
              items: _items,
              onTap: (i) {
                if (i == 2) {
                  context.push('/cinema-3d');
                  return;
                }
                ref.read(navTabProvider.notifier).state = i;
              },
            ),
          ),
        ],
      ),
    );
  }
}
