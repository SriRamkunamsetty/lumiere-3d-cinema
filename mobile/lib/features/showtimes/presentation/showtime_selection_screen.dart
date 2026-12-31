import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';

class ShowtimeSelectionScreen extends ConsumerWidget {
  const ShowtimeSelectionScreen({super.key, required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final showsAsync = ref.watch(showtimesProvider(movie.id));
    final city = ref.watch(selectedCityProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(movie.title, style: const TextStyle(fontSize: 16)),
            Text('$city • Select cinema & showtime', style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary)),
          ],
        ),
      ),
      body: showsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
        error: (err, _) => Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 42, color: AppColors.goldMuted),
              const SizedBox(height: 12),
              Text(
                err.toString(),
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                icon: const Icon(Icons.view_in_ar_rounded),
                label: const Text('OPEN 3D AUDITORIUM PREVIEW'),
                onPressed: () => context.push('/cinema-3d', extra: {'movie': movie}),
              ),
            ],
          ),
        ),
        data: (shows) {
          if (shows.isEmpty) {
            return const Center(child: Text('No upcoming showtimes in this city.'));
          }
          final byCinema = <String, List<Showtime>>{};
          for (final s in shows) {
            byCinema.putIfAbsent(s.cinema.name, () => []).add(s);
          }

          return ListView(
            padding: const EdgeInsets.all(AppSpacing.md),
            children: byCinema.entries.map((entry) {
              final cinema = entry.value.first.cinema;
              return Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cinema.name, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(cinema.address, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: entry.value.map((show) {
                          final timeLabel = DateFormat('EEE d MMM • hh:mm a').format(show.startsAt);
                          return OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                            ),
                            onPressed: () => context.push(
                              '/cinema-3d',
                              extra: {'movie': movie, 'showtime': show},
                            ),
                            child: Column(
                              children: [
                                Text(timeLabel, style: const TextStyle(fontSize: 12, color: AppColors.textPrimary)),
                                const SizedBox(height: 2),
                                Text('${show.format} • ${show.hall.name}', style: const TextStyle(fontSize: 10, color: AppColors.gold)),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          );
        },
      ),
    );
  }
}
