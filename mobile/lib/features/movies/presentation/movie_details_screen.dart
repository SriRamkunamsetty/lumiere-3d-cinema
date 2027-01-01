import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/widgets/liquid_motion.dart';
import '../../../shared/widgets/smart_movie_image.dart';

/// 100% theme-aware Movie Details Screen (crisp pure white in Light Mode, OLED black in Dark Mode).
class MovieDetailsScreen extends StatelessWidget {
  const MovieDetailsScreen({super.key, required this.movie});

  final Movie movie;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 330,
            pinned: true,
            backgroundColor: context.bg,
            foregroundColor: context.ink,
            leading: Padding(
              padding: const EdgeInsets.all(8),
              child: CircleAvatar(
                backgroundColor: Colors.black.withValues(alpha: 0.48),
                child: IconButton(
                  icon: const Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                  onPressed: () => context.pop(),
                ),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  SmartMovieImage(source: movie.backdropUrl),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        stops: const [0.0, 0.45, 1.0],
                        colors: [
                          Colors.black.withValues(alpha: 0.28),
                          Colors.transparent,
                          Colors.black.withValues(alpha: 0.90),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${movie.certification}  •  ${movie.formattedDuration}  •  ${movie.languages.join(", ")}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFFFFD57A),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                movie.title,
                                style: const TextStyle(
                                  fontSize: 28,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.white,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            LiquidTap(
                              onTap: () => _openIn3DHall(context),
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: const Row(
                                  children: [
                                    Icon(Icons.play_arrow_rounded, size: 18, color: Colors.black),
                                    SizedBox(width: 2),
                                    Text('Trailer', style: TextStyle(color: Colors.black, fontWeight: FontWeight.w800, fontSize: 12)),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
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
                LiquidEntrance(
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ...movie.genres.map((g) => _MetaBadge(label: g)),
                      ...movie.formats.map((f) => _MetaBadge(label: f, highlight: true)),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                LiquidEntrance(
                  delayMs: 60,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Synopsis', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.ink)),
                      const SizedBox(height: 8),
                      Text(movie.synopsis, style: TextStyle(fontSize: 14, height: 1.55, color: context.mutedText)),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                LiquidEntrance(
                  delayMs: 110,
                  child: Row(
                    children: [
                      const Icon(Icons.movie_creation_rounded, size: 18, color: Color(0xFF7C3AED)),
                      const SizedBox(width: 8),
                      Text(
                        'Directed by ${movie.director}',
                        style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: context.ink),
                      ),
                    ],
                  ),
                ),
                if (movie.cast.isNotEmpty) ...[
                  const SizedBox(height: 22),
                  LiquidEntrance(
                    delayMs: 150,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cast', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: context.ink)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 10,
                          children: movie.cast
                              .map(
                                (c) => Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  decoration: BoxDecoration(
                                    color: context.elevBg,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(color: context.borderCol),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(c.name, style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700, color: context.ink)),
                                      const SizedBox(height: 2),
                                      Text(c.role, style: TextStyle(fontSize: 11.5, color: context.mutedText)),
                                    ],
                                  ),
                                ),
                              )
                              .toList(),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                LiquidTap(
                  onTap: () => _openIn3DHall(context),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.view_in_ar_rounded, size: 18),
                    label: const Text('Preview 3D Auditorium & Trailer'),
                    onPressed: () => _openIn3DHall(context),
                  ),
                ),
                const SizedBox(height: 100),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: LiquidTap(
            onTap: () => context.push('/showtimes/${movie.id}', extra: movie),
            child: ElevatedButton.icon(
              icon: const Icon(Icons.confirmation_num_rounded, size: 20),
              label: const Text('Book Movie Tickets'),
              onPressed: () => context.push('/showtimes/${movie.id}', extra: movie),
            ),
          ),
        ),
      ),
    );
  }

  void _openIn3DHall(BuildContext context) {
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
      language: movie.languages.isNotEmpty ? movie.languages.first : 'Telugu',
      format: movie.formats.isNotEmpty ? movie.formats.first : 'IMAX 3D',
      startsAt: DateTime(day.year, day.month, day.day, 19, 30),
      endsAt: DateTime(day.year, day.month, day.day, 22, 0),
      convenienceFeePaise: 3500,
      taxRatePercent: 18,
      holdDurationSeconds: 300,
    );
    context.push('/cinema-3d', extra: {'movie': movie, 'showtime': quickShow});
  }
}

class _MetaBadge extends StatelessWidget {
  const _MetaBadge({required this.label, this.highlight = false});
  final String label;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: highlight ? const Color(0xFF7C3AED).withValues(alpha: context.isDark ? 0.25 : 0.12) : context.elevBg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: highlight ? const Color(0xFF7C3AED).withValues(alpha: 0.45) : context.borderCol,
        ),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: highlight ? (context.isDark ? const Color(0xFFC4B5FD) : const Color(0xFF5B21B6)) : context.ink,
        ),
      ),
    );
  }
}
