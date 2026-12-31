import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';

class MovieDetailsScreen extends StatelessWidget {
  const MovieDetailsScreen({super.key, required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 300,
            pinned: true,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Image.network(
                    movie.backdropUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => Container(color: AppColors.surfaceElevated),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          AppColors.obsidian.withValues(alpha: 0.2),
                          AppColors.obsidian,
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 16,
                    right: 16,
                    bottom: 16,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${movie.certification}  •  ${movie.formattedDuration}  •  ${movie.languages.join(", ")}',
                          style: const TextStyle(fontSize: 11.5, color: AppColors.gold, fontWeight: FontWeight.w600),
                        ),
                        const SizedBox(height: 6),
                        Text(movie.title, style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.all(AppSpacing.md),
            sliver: SliverList.list(
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ...movie.genres.map((g) => _MetaBadge(label: g)),
                    ...movie.formats.map((f) => _MetaBadge(label: f, gold: true)),
                  ],
                ),
                const SizedBox(height: 20),
                const Text('Synopsis', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(movie.synopsis, style: const TextStyle(height: 1.55, color: AppColors.textSecondary)),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Icon(Icons.movie_creation_outlined, size: 16, color: AppColors.gold),
                    const SizedBox(width: 8),
                    Text('Directed by ${movie.director}', style: const TextStyle(color: AppColors.textPrimary)),
                  ],
                ),
                if (movie.cast.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  const Text('Cast', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: movie.cast
                        .map(
                          (c) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(AppRadii.md),
                              border: Border.all(color: AppColors.hairline),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(c.name, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                Text(c.role, style: const TextStyle(fontSize: 11, color: AppColors.textTertiary)),
                              ],
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const SizedBox(height: 28),
                OutlinedButton.icon(
                  icon: const Icon(Icons.view_in_ar_rounded),
                  label: const Text('PREVIEW 3D AUDITORIUM & TRAILER'),
                  onPressed: () => context.push('/cinema-3d', extra: {'movie': movie}),
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: ElevatedButton.icon(
            icon: const Icon(Icons.view_in_ar_rounded, size: 20),
            label: const Text('BOOK TICKETS IN 3D HALL'),
            onPressed: () {
              // Jump straight into the interactive 3D Blender cinema hall with a live default showtime!
              final now = DateTime.now();
              final day = DateTime(now.year, now.month, now.day + 1);
              final quickShow = Showtime(
                id: 'show-1930',
                movieId: movie.id,
                hall: const CinemaHall(
                  id: 'local-hall-1',
                  cinemaId: 'local-cinema-1',
                  name: 'Audi 1 — Grand Premiere (3D)',
                  auditoriumType: 'luxury',
                  totalSeats: 68,
                  screenAspectRatio: 2.39,
                ),
                cinema: const Cinema(
                  id: 'local-cinema-1',
                  name: 'Lumiere Royale',
                  city: 'Hyderabad',
                  address: 'Interactive 3D Blender Auditorium',
                  amenities: ['Dolby Atmos', 'Laser 4K', 'Luxury Sofas'],
                ),
                language: movie.languages.isNotEmpty ? movie.languages.first : 'English',
                format: movie.formats.isNotEmpty ? movie.formats.first : 'IMAX 3D',
                startsAt: DateTime(day.year, day.month, day.day, 19, 30),
                endsAt: DateTime(day.year, day.month, day.day, 22, 0),
                convenienceFeePaise: 3500,
                taxRatePercent: 18,
                holdDurationSeconds: 300,
              );
              context.push('/cinema-3d', extra: {'movie': movie, 'showtime': quickShow});
            },
          ),
        ),
      ),
    );
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, this.gold = false});

  final String label;
  final bool gold;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: gold ? AppColors.burgundy.withValues(alpha: 0.45) : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: Border.all(color: gold ? AppColors.gold.withValues(alpha: 0.55) : AppColors.hairline),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
          color: gold ? AppColors.gold : AppColors.textSecondary,
        ),
      ),
    );
  }
}
