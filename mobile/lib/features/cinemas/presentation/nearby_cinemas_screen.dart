import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';

Future<void> showCityPickerSheet(BuildContext context, WidgetRef ref) {
  final current = ref.read(selectedCityProvider);
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: context.cardBg,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: context.borderCol,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text('Select Your Location', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(
              'Theaters, showtimes, and 3D halls update based on your city.',
              style: TextStyle(fontSize: 12.5, color: context.mutedText),
            ),
            const SizedBox(height: 14),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: kSupportedCities.length,
                itemBuilder: (_, i) {
                  final c = kSupportedCities[i];
                  final active = c == current;
                  final count = (kCityCinemas[c] ?? const []).length;
                  return ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    leading: Icon(
                      active ? Icons.location_on_rounded : Icons.location_on_outlined,
                      color: active ? context.accentGold : context.mutedText,
                    ),
                    title: Text(
                      c,
                      style: TextStyle(
                        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                    subtitle: Text('$count nearby cinema(s)', style: TextStyle(fontSize: 11.5, color: context.mutedText)),
                    trailing: active ? Icon(Icons.check_circle_rounded, color: context.accentGold) : null,
                    onTap: () {
                      ref.read(selectedCityProvider.notifier).setCity(c);
                      Navigator.pop(ctx);
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class NearbyCinemasScreen extends ConsumerWidget {
  const NearbyCinemasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(selectedCityProvider);
    final cinemas = ref.watch(nearbyCinemasProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Nearby Theaters'),
        actions: [
          TextButton.icon(
            icon: Icon(Icons.location_on_outlined, size: 16, color: context.accentGold),
            label: Text(city, style: TextStyle(color: context.accentGold, fontSize: 12.5)),
            onPressed: () => showCityPickerSheet(context, ref),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
        itemCount: cinemas.length,
        itemBuilder: (context, idx) {
          final c = cinemas[idx];
          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: AppColors.burgundy.withValues(alpha: context.isDark ? 0.45 : 0.12),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: context.accentGold.withValues(alpha: 0.4)),
                        ),
                        child: Icon(Icons.theaters_rounded, color: context.accentGold, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(c.name, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w700)),
                            const SizedBox(height: 2),
                            Text(c.address, style: TextStyle(fontSize: 12, color: context.mutedText)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: c.amenities
                        .map(
                          (a) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                            decoration: BoxDecoration(
                              color: context.elevBg,
                              borderRadius: BorderRadius.circular(AppRadii.pill),
                              border: Border.all(color: context.borderCol),
                            ),
                            child: Text(a, style: TextStyle(fontSize: 10.5, color: context.mutedText)),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 40,
                    child: OutlinedButton.icon(
                      icon: const Icon(Icons.view_in_ar_rounded, size: 17),
                      label: const Text('EXPLORE 3D AUDITORIUM', style: TextStyle(fontSize: 12)),
                      onPressed: () => context.push('/cinema-3d'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
