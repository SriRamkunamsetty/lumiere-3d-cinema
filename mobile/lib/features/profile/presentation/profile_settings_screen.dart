import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';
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
          // Big District-style Oval Avatar Profile Header (matching screenshot #5)
          Center(
            child: Column(
              children: [
                Container(
                  width: 96,
                  height: 118,
                  decoration: BoxDecoration(
                    color: context.elevBg,
                    borderRadius: BorderRadius.circular(56),
                    border: Border.all(color: context.borderCol),
                  ),
                  child: const Center(child: LumiereLogo(size: 62, showGlow: false)),
                ),
                const SizedBox(height: 12),
                Text(displayName, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(displayEmail, style: TextStyle(fontSize: 12.5, color: context.mutedText)),
              ],
            ),
          ),

          const SizedBox(height: 26),
          const _Heading('Bookings & Tickets'),
          _GroupedCard(
            children: [
              _SettingRow(
                icon: Icons.confirmation_num_outlined,
                title: 'My Bookings & QR Tickets',
                onTap: () => context.push('/tickets'),
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.view_in_ar_rounded,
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
                icon: Icons.location_on_outlined,
                title: 'Location',
                trailingText: city,
                onTap: () => showCityPickerSheet(context, ref),
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.palette_outlined,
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
                title: '3D Graphics Quality',
                trailingText: quality == 'low' ? 'Eco' : quality == 'high' ? 'Ultra' : 'Balanced',
                onTap: () => _showQualitySheet(context, ref, quality),
              ),
              _Divider(),
              SwitchListTile(
                secondary: Icon(Icons.notifications_outlined, color: context.mutedText),
                title: const Text('Showtime Alerts', style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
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
                title: 'Replay Onboarding Intro',
                onTap: () async {
                  await ref.read(onboardingDoneProvider.notifier).reset();
                  if (context.mounted) context.go('/onboarding');
                },
              ),
              _Divider(),
              _SettingRow(
                icon: Icons.delete_outline_rounded,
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
  const _SettingRow({required this.icon, required this.title, this.trailingText, required this.onTap});
  final IconData icon;
  final String title;
  final String? trailingText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
        leading: Icon(icon, color: context.mutedText, size: 22),
        title: Text(title, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w500)),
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
