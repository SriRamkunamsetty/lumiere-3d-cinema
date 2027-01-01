import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/liquid_motion.dart';
import '../../../shared/widgets/smart_movie_image.dart';
import '../../cinemas/presentation/nearby_cinemas_screen.dart';

/// District-inspired ultra-clean Pure White / Pure OLED Black Home Screen
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moviesAsync = ref.watch(moviesProvider);
    final city = ref.watch(selectedCityProvider);
    final genre = ref.watch(selectedGenreFilterProvider);
    final isDark = context.isDark;

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: moviesAsync.when(
          loading: () => Center(child: CircularProgressIndicator(color: context.ink)),
          error: (err, _) => Center(child: Text('Error loading movies: $err')),
          data: (allMovies) {
            final filtered = allMovies.where((m) {
              if (genre == 'All') return true;
              if (genre == 'Telugu' || genre == 'Hindi' || genre == 'English') {
                return m.languages.contains(genre);
              }
              if (genre == '3D') {
                return m.formats.any((f) => f.contains('3D') || f.contains('IMAX'));
              }
              return m.genres.contains(genre);
            }).toList();

            final nowShowing = allMovies.where((m) => m.status == 'now_showing').toList();
            final upcoming = allMovies.where((m) => m.status == 'upcoming').toList();
            final filters = ['All', 'Telugu', 'Hindi', 'English', '3D'];

            return CustomScrollView(
              slivers: [
                // Top Location Header matching District screenshot
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                    child: Row(
                      children: [
                        InkWell(
                          onTap: () => showCityPickerSheet(context, ref),
                          borderRadius: BorderRadius.circular(12),
                          child: Row(
                            children: [
                              Icon(Icons.location_on_rounded, size: 24, color: context.ink),
                              const SizedBox(width: 6),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(city, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                                      const SizedBox(width: 2),
                                      const Icon(Icons.keyboard_arrow_down_rounded, size: 18),
                                    ],
                                  ),
                                  Text(
                                    'Tap to change city',
                                    style: TextStyle(fontSize: 11.5, color: context.mutedText),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        IconButton(
                          tooltip: isDark ? 'Light mode' : 'Dark mode',
                          style: IconButton.styleFrom(
                            backgroundColor: context.elevBg,
                          ),
                          icon: Icon(isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded, size: 19),
                          onPressed: () => ref
                              .read(themeModeProvider.notifier)
                              .setMode(isDark ? ThemeMode.light : ThemeMode.dark),
                        ),
                        const SizedBox(width: 6),
                        InkWell(
                          onTap: () => ref.read(navTabProvider.notifier).state = 2,
                          child: CircleAvatar(
                            radius: 19,
                            backgroundColor: context.ink,
                            child: Icon(Icons.person_rounded, size: 20, color: context.bg),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Explore Quick Category Cards (matching screenshot #2)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Explore', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            _QuickTile(
                              label: '3D Hall',
                              assetPath: 'assets/icons/icon_3dhall.jpg',
                              tintLight: const Color(0xFFFFF1F3),
                              tintDark: const Color(0xFF281319),
                              onTap: () => context.push('/cinema-3d'),
                            ),
                            const SizedBox(width: 10),
                            _QuickTile(
                              label: 'Movies',
                              assetPath: 'assets/icons/icon_movies.jpg',
                              tintLight: const Color(0xFFF3F0FF),
                              tintDark: const Color(0xFF1D1730),
                              onTap: () => ref.read(selectedGenreFilterProvider.notifier).state = 'All',
                            ),
                            const SizedBox(width: 10),
                            _QuickTile(
                              label: 'Telugu',
                              assetPath: 'assets/icons/icon_telugu.jpg',
                              tintLight: const Color(0xFFFFF9E8),
                              tintDark: const Color(0xFF272010),
                              onTap: () => ref.read(selectedGenreFilterProvider.notifier).state = 'Telugu',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // "Movies in cinemas" large featured portrait cards with Book tickets pill
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Movies in cinemas  ›', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        Text('Now showing & open for 3D seat bookings', style: TextStyle(fontSize: 12.5, color: context.mutedText)),
                      ],
                    ),
                  ),
                ),
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: 368,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: nowShowing.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 14),
                      itemBuilder: (context, idx) => _HeroMovieCard(
                        movie: nowShowing[idx],
                        onOpenDetails: () => context.push('/movie/${nowShowing[idx].id}', extra: nowShowing[idx]),
                        onBook3D: () => _openIn3DHall(context, nowShowing[idx], city),
                      ),
                    ),
                  ),
                ),

                // Upcoming movies horizontal strip
                if (upcoming.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 26, 16, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Upcoming movies  ›', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                          Text('Latest Telugu, Hindi & Hollywood previews', style: TextStyle(fontSize: 12.5, color: context.mutedText)),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 256,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        itemCount: upcoming.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 12),
                        itemBuilder: (context, idx) => _GridMovieCard(
                          movie: upcoming[idx],
                          onTap: () => context.push('/movie/${upcoming[idx].id}', extra: upcoming[idx]),
                        ),
                      ),
                    ),
                  ),
                ],

                // "Explore all movies" 2-column grid with filter pills (matching screenshot #4)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 28, 16, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Explore all movies', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 12),
                        SizedBox(
                          height: 36,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            itemCount: filters.length,
                            separatorBuilder: (_, __) => const SizedBox(width: 8),
                            itemBuilder: (_, idx) {
                              final f = filters[idx];
                              final active = f == genre;
                              return ChoiceChip(
                                label: Text(
                                  f,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: active ? (isDark ? Colors.black : Colors.white) : context.ink,
                                  ),
                                ),
                                selected: active,
                                selectedColor: context.ink,
                                backgroundColor: context.bg,
                                side: BorderSide(color: active ? context.ink : context.borderCol),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(999)),
                                showCheckmark: false,
                                onSelected: (_) => ref.read(selectedGenreFilterProvider.notifier).state = f,
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 120),
                  sliver: SliverGrid(
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 2,
                      crossAxisSpacing: 12,
                      mainAxisSpacing: 14,
                      childAspectRatio: 0.62,
                    ),
                    delegate: SliverChildBuilderDelegate(
                      (context, idx) => _GridMovieCard(
                        movie: filtered[idx],
                        onTap: () => context.push('/movie/${filtered[idx].id}', extra: filtered[idx]),
                      ),
                      childCount: filtered.length,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  void _openIn3DHall(BuildContext context, Movie movie, String city) {
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day + 1);
    final show = Showtime(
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
      cinema: Cinema(
        id: 'local-cinema-1',
        name: 'Lumiere Royale',
        city: city,
        address: 'Interactive 3D Blender Auditorium',
        amenities: const ['Dolby Atmos', 'Laser 4K', 'Luxury Sofas'],
      ),
      language: movie.languages.isNotEmpty ? movie.languages.first : 'Telugu',
      format: movie.formats.isNotEmpty ? movie.formats.first : '2D',
      startsAt: DateTime(day.year, day.month, day.day, 19, 30),
      endsAt: DateTime(day.year, day.month, day.day, 22, 0),
      convenienceFeePaise: 3500,
      taxRatePercent: 18,
      holdDurationSeconds: 300,
    );
    context.push('/cinema-3d', extra: {'movie': movie, 'showtime': show});
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.label,
    required this.assetPath,
    required this.tintLight,
    required this.tintDark,
    required this.onTap,
  });

  final String label;
  final String assetPath;
  final Color tintLight;
  final Color tintDark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = context.isDark;
    return Expanded(
      child: LiquidTap(
        onTap: onTap,
        scaleDown: 0.93,
        child: Container(
          padding: const EdgeInsets.fromLTRB(8, 10, 8, 12),
          decoration: BoxDecoration(
            color: isDark ? tintDark : tintLight,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: context.borderCol.withValues(alpha: isDark ? 0.9 : 0.7)),
            boxShadow: isDark
                ? null
                : [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
          ),
          child: Column(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: isDark
                      ? Image.asset(assetPath, fit: BoxFit.cover)
                      : ColorFiltered(
                          // Seamlessly melts pure white icon background into pastel card!
                          colorFilter: ColorFilter.mode(tintLight, BlendMode.multiply),
                          child: Image.asset(assetPath, fit: BoxFit.cover),
                        ),
                ),
              ),
              const SizedBox(height: 6),
              Text(label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }
}

class _HeroMovieCard extends StatelessWidget {
  const _HeroMovieCard({
    required this.movie,
    required this.onOpenDetails,
    required this.onBook3D,
  });

  final Movie movie;
  final VoidCallback onOpenDetails;
  final VoidCallback onBook3D;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onOpenDetails,
      child: SizedBox(
        width: 242,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: context.borderCol),
                ),
                child: SmartMovieImage(source: movie.posterUrl),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(movie.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                      Text(
                        '${movie.certification} | ${movie.languages.first}',
                        style: TextStyle(fontSize: 12, color: context.mutedText),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    minimumSize: Size.zero,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    side: BorderSide(color: context.ink, width: 1.2),
                  ),
                  onPressed: onBook3D,
                  child: Text('Book tickets', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: context.ink)),
                ),
              ],
            ),
            const SizedBox(height: 2),
            Text(
              '${(movie.rating * 1.9).toStringAsFixed(1)}k+ are hyped!',
              style: const TextStyle(fontSize: 11.5, color: AppColors.hypeOrange, fontWeight: FontWeight.w600),
            ),
          ],
        ),
      ),
    );
  }
}

class _GridMovieCard extends StatelessWidget {
  const _GridMovieCard({required this.movie, required this.onTap});
  final Movie movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 154,
        decoration: BoxDecoration(
          color: context.cardBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: context.borderCol),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SizedBox(
                width: double.infinity,
                child: SmartMovieImage(source: movie.posterUrl),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(movie.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800)),
                  const SizedBox(height: 2),
                  Text(
                    '${movie.certification} | ${movie.languages.first}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: context.mutedText),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${(movie.rating * 1.4).toStringAsFixed(1)}k+ hyped',
                    style: const TextStyle(fontSize: 11, color: AppColors.hypeOrange, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
