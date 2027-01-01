import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/city_landmark_icon.dart';
import '../../../shared/widgets/liquid_motion.dart';

/// District-inspired full-screen Location picker (search + popular city cards + full list)
Future<void> showCityPickerSheet(BuildContext context, WidgetRef ref) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: context.bg,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (ctx) => _CityPickerSheet(ref: ref),
  );
}

class _CityPickerSheet extends StatefulWidget {
  const _CityPickerSheet({required this.ref});
  final WidgetRef ref;

  @override
  State<_CityPickerSheet> createState() => _CityPickerSheetState();
}

class _CityPickerSheetState extends State<_CityPickerSheet> {
  String _query = '';

  static const _popular = [
    ('Hyderabad', Icons.account_balance_rounded),
    ('Ongole', Icons.location_city_rounded),
    ('Mumbai', Icons.apartment_rounded),
    ('Bengaluru', Icons.domain_rounded),
    ('Delhi NCR', Icons.museum_rounded),
    ('Chennai', Icons.temple_hindu_rounded),
  ];

  static const _allCities = [
    'Bengaluru', 'Chennai', 'Delhi NCR', 'Guntur', 'Hyderabad',
    'Kakinada', 'Kolkata', 'Kurnool', 'Mumbai', 'Nellore',
    'Ongole', 'Rajahmundry', 'Tirupati', 'Vijayawada', 'Visakhapatnam',
  ];

  @override
  Widget build(BuildContext context) {
    final current = widget.ref.watch(selectedCityProvider);
    final filtered = _allCities
        .where((c) => _query.isEmpty || c.toLowerCase().contains(_query.toLowerCase()))
        .toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.85,
      maxChildSize: 0.95,
      builder: (_, scrollCtrl) => ListView(
        controller: scrollCtrl,
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
        children: [
          Row(
            children: [
              IconButton(icon: const Icon(Icons.keyboard_arrow_down_rounded), onPressed: () => Navigator.pop(context)),
              const Text('Location', style: TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            onChanged: (v) => setState(() => _query = v),
            decoration: const InputDecoration(
              hintText: 'Search city, area or locality',
              prefixIcon: Icon(Icons.search_rounded),
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              gradient: LinearGradient(
                colors: context.isDark
                    ? [const Color(0xFF28121B), const Color(0xFF141418)]
                    : [const Color(0xFFFFE7EE), const Color(0xFFFFF5F8)],
              ),
              border: Border.all(
                color: context.isDark ? const Color(0xFF4A1D2B) : const Color(0xFFFBCAD8),
              ),
            ),
            child: Row(
              children: [
                const Icon(Icons.map_outlined, color: Color(0xFFE50938), size: 30),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Enable location permissions →', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
                      Text('for nearby theaters & showtimes', style: TextStyle(fontSize: 12, color: context.mutedText)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),
          const Text('Popular cities', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 12),
          GridView.count(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisCount: 3,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.0,
            children: _popular.map((p) {
              final active = current == p.$1;
              return LiquidTap(
                scaleDown: 0.92,
                onTap: () {
                  widget.ref.read(selectedCityProvider.notifier).setCity(p.$1);
                  Navigator.pop(context);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: context.isDark
                        ? (active ? const Color(0xFF28213D) : const Color(0xFF171520))
                        : (active ? const Color(0xFFEBE6FF) : const Color(0xFFF5F3FC)),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: active ? const Color(0xFF6D5BD0) : Colors.transparent,
                      width: active ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      CityLandmarkIcon(city: p.$1, size: 46),
                      const SizedBox(height: 6),
                      Text(
                        p.$1,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          const Text('All cities', style: TextStyle(fontSize: 15.5, fontWeight: FontWeight.w800)),
          const SizedBox(height: 8),
          ...filtered.map(
            (c) => Column(
              children: [
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(c, style: TextStyle(fontWeight: c == current ? FontWeight.w700 : FontWeight.w500)),
                  trailing: c == current ? Icon(Icons.check_rounded, color: context.ink) : null,
                  onTap: () {
                    widget.ref.read(selectedCityProvider.notifier).setCity(c);
                    Navigator.pop(context);
                  },
                ),
                Divider(height: 1, color: context.borderCol),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class NearbyCinemasScreen extends ConsumerWidget {
  const NearbyCinemasScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final city = ref.watch(selectedCityProvider);
    final cinemas = ref.watch(nearbyCinemasProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Cinemas'),
        actions: [
          TextButton.icon(
            icon: Icon(Icons.location_on_outlined, size: 17, color: context.ink),
            label: Text(city, style: TextStyle(color: context.ink, fontWeight: FontWeight.w600)),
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
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: context.elevBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.theaters_rounded, color: context.ink, size: 22),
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
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                            decoration: BoxDecoration(
                              color: context.elevBg,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(a, style: TextStyle(fontSize: 11, color: context.mutedText, fontWeight: FontWeight.w500)),
                          ),
                        )
                        .toList(),
                  ),
                  const SizedBox(height: 14),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.view_in_ar_rounded, size: 18),
                    label: const Text('Enter 3D Auditorium'),
                    onPressed: () => context.push('/cinema-3d'),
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
