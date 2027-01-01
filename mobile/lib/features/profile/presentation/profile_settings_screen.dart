import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/liquid_motion.dart';
import '../../../shared/widgets/lumiere_logo.dart';
import '../../cinemas/presentation/nearby_cinemas_screen.dart';

/// District-inspired clean rounded Settings & Profile screen containing:
/// Profile, Bookings/QR Tickets, Appearance (Light/Dark/Auto), Location, 3D Quality, Alerts, Auth!
class ProfileSettingsScreen extends ConsumerWidget {
  const ProfileSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final city = ref.watch(selectedCityProvider);
    final quality = ref.watch(graphicsQualityProvider);
    final notifEnabled = ref.watch(notificationsEnabledProvider);
    final localUser = ref.watch(localUserProvider);
    final repo = ref.read(cinemaRepositoryProvider);

    final displayName = repo.currentUser?.email?.split('@').first ?? localUser?.name ?? 'SriRam';
    final displayEmail = repo.currentUser?.email ?? localUser?.email ?? 'Sign in to sync bookings';
    final isSignedIn = repo.currentUser != null || localUser != null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Settings'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            onPressed: () => context.push('/auth'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
        children: [
          // Big District-style Oval Avatar Profile Header with Mood Bubble + 3D Clapperboard Badge + Pass Banner
          Center(
            child: Column(
              children: [
                SizedBox(
                  width: 170,
                  height: 138,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        width: 102,
                        height: 126,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: context.isDark
                                ? [const Color(0xFF282830), const Color(0xFF141418)]
                                : [const Color(0xFFF3F3F6), const Color(0xFFDCDCE3)],
                          ),
                          borderRadius: BorderRadius.circular(58),
                          border: Border.all(color: context.borderCol),
                        ),
                        child: const Center(child: LumiereLogo(size: 56, showGlow: false)),
                      ),
                      Positioned(
                        top: 0,
                        right: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: context.cardBg,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: context.borderCol),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.08),
                                blurRadius: 8,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: const Text('Mood Today?', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600)),
                        ),
                      ),
                      Positioned(
                        right: 12,
                        bottom: 22,
                        child: Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF6D4AFF).withValues(alpha: 0.25),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.asset('assets/icons/icon_movies.jpg', fit: BoxFit.cover),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Text(displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(displayEmail, style: TextStyle(fontSize: 12.5, color: context.mutedText)),
              ],
            ),
          ),

          const SizedBox(height: 18),
          // Luxury Monochrome Lumiere Pass Card (matching District screenshot #5)
          LiquidTap(
            onTap: () => context.push('/cinema-3d'),
            child: Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFF1F1F24), Color(0xFF0A0A0D)],
                ),
                border: Border.all(color: Colors.white.withValues(alpha: 0.14)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: context.isDark ? 0.5 : 0.16),
                    blurRadius: 18,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Lumiere 3D Pass',
                          style: TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Priority sofa seats • Free 3D preview',
                          style: TextStyle(color: Colors.white.withValues(alpha: 0.68), fontSize: 12),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Explore 3D Hall  ›',
                          style: TextStyle(color: Color(0xFFD4AF66), fontSize: 12.5, fontWeight: FontWeight.w700),
                        ),
                      ],
                    ),
                  ),
                  const LumiereLogo(size: 52, showGlow: true),
                ],
              ),
            ),
          ),

          const SizedBox(height: 26),
          const _Heading('Bookings & Tickets'),
          _GroupedCard(
            children: [
              _SettingRow(
                icon: Icons.confirmation_num_rounded,
                iconBg: const Color(0xFF6D4AFF),
                title: 'My Bookings & QR Tickets',
                onTap: () => context.push('/tickets'),
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.view_in_ar_rounded,
                iconBg: const Color(0xFFE50938),
                title: 'Open 3D Cinema Auditorium',
                onTap: () => context.push('/cinema-3d'),
              ),
            ],
          ),

          const SizedBox(height: 22),
          const _Heading('Manage'),
          _GroupedCard(
            children: [
              _SettingRow(
                icon: Icons.location_on_rounded,
                iconBg: const Color(0xFF0EA5E9),
                title: 'Location',
                trailingText: city,
                onTap: () => showCityPickerSheet(context, ref),
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.palette_rounded,
                iconBg: const Color(0xFFD97706),
                title: 'Appearance',
                trailingText: switch (themeMode) {
                  ThemeMode.light => 'Light',
                  ThemeMode.dark => 'Dark',
                  ThemeMode.system => 'Device',
                },
                onTap: () => _showThemeSheet(context, ref, themeMode),
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.speed_rounded,
                iconBg: const Color(0xFF10B981),
                title: '3D Graphics Quality',
                trailingText: quality == 'low' ? 'Eco' : quality == 'high' ? 'Ultra' : 'Balanced',
                onTap: () => _showQualitySheet(context, ref, quality),
              ),
              _Divider(),
              SwitchListTile(
                secondary: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEC4899).withValues(alpha: context.isDark ? 0.22 : 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.notifications_rounded, color: Color(0xFFEC4899), size: 19),
                ),
                title: const Text('Showtime Alerts', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                value: notifEnabled,
                onChanged: (v) => ref.read(notificationsEnabledProvider.notifier).state = v,
              ),
            ],
          ),

          const SizedBox(height: 22),
          const _Heading('Account & Support'),
          _GroupedCard(
            children: [
              _SettingRow(
                icon: isSignedIn ? Icons.logout_rounded : Icons.login_rounded,
                iconBg: const Color(0xFF6366F1),
                title: isSignedIn ? 'Sign Out' : 'Sign In / Create Account',
                onTap: () async {
                  if (isSignedIn) {
                    await repo.signOut();
                    await ref.read(localUserProvider.notifier).clear();
                  } else {
                    if (context.mounted) context.push('/auth');
                  }
                },
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.replay_rounded,
                iconBg: const Color(0xFF14B8A6),
                title: 'Replay Onboarding Intro',
                onTap: () async {
                  await ref.read(onboardingDoneProvider.notifier).reset();
                  if (context.mounted) context.go('/onboarding');
                },
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.delete_outline_rounded,
                iconBg: const Color(0xFFEF4444),
                title: 'Clear Local Ticket Cache',
                onTap: () async {
                  final p = await SharedPreferences.getInstance();
                  await p.remove('lumiere_local_tickets');
                  ref.invalidate(userTicketsProvider);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cleared cached tickets.')));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showThemeSheet(BuildContext context, WidgetRef ref, ThemeMode current) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Appearance', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ),
            for (final opt in [
              (ThemeMode.light, 'Light (Clean White)', Icons.light_mode_rounded),
              (ThemeMode.dark, 'Dark (Pure Black)', Icons.dark_mode_rounded),
              (ThemeMode.system, 'Device theme', Icons.brightness_auto_rounded),
            ])
              ListTile(
                leading: Icon(opt.$3),
                title: Text(opt.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: current == opt.$1 ? Icon(Icons.check_rounded, color: context.ink) : null,
                onTap: () {
                  ref.read(themeModeProvider.notifier).setMode(opt.$1);
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }

  void _showQualitySheet(BuildContext context, WidgetRef ref, String current) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: context.bg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(20, 20, 20, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('3D Auditorium Quality', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
              ),
            ),
            for (final opt in [
              ('low', 'Eco — Peak FPS & Battery'),
              ('medium', 'Balanced — Smooth Shadows'),
              ('high', 'Ultra — Maximum Sharpness'),
            ])
              ListTile(
                title: Text(opt.$2, style: const TextStyle(fontWeight: FontWeight.w600)),
                trailing: current == opt.$1 ? Icon(Icons.check_rounded, color: context.ink) : null,
                onTap: () {
                  ref.read(graphicsQualityProvider.notifier).state = opt.$1;
                  Navigator.pop(ctx);
                },
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 8),
        child: Text(text, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
      );
}

class _GroupedCard extends StatelessWidget {
  const _GroupedCard({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.borderCol),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      );
}

class _Divider extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Divider(height: 1, indent: 52, color: context.borderCol);
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.iconBg,
    required this.title,
    this.trailingText,
    required this.onTap,
  });
  final IconData icon;
  final Color iconBg;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Container(
          width: 34,
          height: 34,
          decoration: BoxDecoration(
            color: iconBg.withValues(alpha: context.isDark ? 0.22 : 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: iconBg, size: 19),
        ),
        title: Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (trailingText != null)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Text(trailingText!, style: TextStyle(fontSize: 12.5, color: context.mutedText)),
              ),
            Icon(Icons.chevron_right_rounded, color: context.mutedText, size: 20),
          ],
        ),
        onTap: onTap,
      );
}
