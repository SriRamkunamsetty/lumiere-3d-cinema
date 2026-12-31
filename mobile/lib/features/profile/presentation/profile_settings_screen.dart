import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/lumiere_logo.dart';
import '../../cinemas/presentation/nearby_cinemas_screen.dart';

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

    final displayName = repo.currentUser?.email?.split('@').first ?? localUser?.name ?? 'Guest Viewer';
    final displayEmail = repo.currentUser?.email ?? localUser?.email ?? 'Tap below to sign in';
    final isSignedIn = repo.currentUser != null || localUser != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        children: [
          // User Profile Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.burgundy,
                    child: Text(
                      displayName.isNotEmpty ? displayName[0].toUpperCase() : 'L',
                      style: const TextStyle(color: AppColors.gold, fontSize: 22, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(displayName, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                        const SizedBox(height: 2),
                        Text(displayEmail, style: TextStyle(fontSize: 12.5, color: context.mutedText)),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(Icons.location_on_rounded, size: 13, color: context.accentGold),
                            const SizedBox(width: 3),
                            Text(city, style: TextStyle(fontSize: 11.5, color: context.accentGold, fontWeight: FontWeight.w600)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () async {
                      if (isSignedIn) {
                        await repo.signOut();
                        await ref.read(localUserProvider.notifier).clear();
                      } else {
                        if (context.mounted) context.push('/auth');
                      }
                    },
                    child: Text(
                      isSignedIn ? 'Sign Out' : 'Sign In',
                      style: TextStyle(color: context.accentGold, fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          _SectionLabel('Appearance'),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Theme Mode', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(value: ThemeMode.dark, icon: Icon(Icons.dark_mode_rounded, size: 16), label: Text('Dark')),
                      ButtonSegment(value: ThemeMode.light, icon: Icon(Icons.light_mode_rounded, size: 16), label: Text('Light')),
                      ButtonSegment(value: ThemeMode.system, icon: Icon(Icons.brightness_auto_rounded, size: 16), label: Text('Auto')),
                    ],
                    selected: {themeMode},
                    onSelectionChanged: (sel) => ref.read(themeModeProvider.notifier).setMode(sel.first),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(height: 18),
          _SectionLabel('Theater & 3D Experience'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.location_city_rounded, color: context.accentGold),
                  title: const Text('Location / City'),
                  subtitle: Text(city, style: TextStyle(color: context.mutedText)),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showCityPickerSheet(context, ref),
                ),
                Divider(height: 1, color: context.borderCol),
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('3D Auditorium Quality', style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text('Choose Eco for older phones or Ultra for peak visual fidelity.', style: TextStyle(fontSize: 11.5, color: context.mutedText)),
                      const SizedBox(height: 10),
                      SegmentedButton<String>(
                        segments: const [
                          ButtonSegment(value: 'low', label: Text('Eco')),
                          ButtonSegment(value: 'medium', label: Text('Balanced')),
                          ButtonSegment(value: 'high', label: Text('Ultra')),
                        ],
                        selected: {quality},
                        onSelectionChanged: (s) => ref.read(graphicsQualityProvider.notifier).state = s.first,
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: context.borderCol),
                SwitchListTile(
                  secondary: Icon(Icons.notifications_outlined, color: context.accentGold),
                  title: const Text('Booking & Showtime Alerts'),
                  subtitle: Text('Reminders 45 min before showtime', style: TextStyle(color: context.mutedText, fontSize: 12)),
                  value: notifEnabled,
                  onChanged: (v) => ref.read(notificationsEnabledProvider.notifier).state = v,
                ),
              ],
            ),
          ),

          const SizedBox(height: 18),
          _SectionLabel('Account & App'),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.replay_rounded, color: context.accentGold),
                  title: const Text('Replay Onboarding Intro'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    await ref.read(onboardingDoneProvider.notifier).reset();
                    if (context.mounted) context.go('/onboarding');
                  },
                ),
                Divider(height: 1, color: context.borderCol),
                ListTile(
                  leading: const Icon(Icons.delete_outline_rounded, color: AppColors.error),
                  title: const Text('Clear Local Ticket Cache'),
                  onTap: () async {
                    final p = await SharedPreferences.getInstance();
                    await p.remove('lumiere_local_tickets');
                    ref.invalidate(userTicketsProvider);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Cleared locally cached tickets.')),
                      );
                    }
                  },
                ),
              ],
            ),
          ),

          const SizedBox(height: 28),
          Center(
            child: Column(
              children: [
                const LumiereLogo(size: 42, showGlow: false),
                const SizedBox(height: 8),
                Text('Lumiere 3D Cinema • v1.0.0', style: TextStyle(fontSize: 11.5, color: context.mutedText)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 11, letterSpacing: 1.4, fontWeight: FontWeight.w700, color: context.accentGold),
      ),
    );
  }
}
