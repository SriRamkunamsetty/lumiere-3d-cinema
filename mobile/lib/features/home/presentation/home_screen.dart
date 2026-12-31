import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';
import '../../../shared/widgets/lumiere_logo.dart';
import '../../cinemas/presentation/nearby_cinemas_screen.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moviesAsync = ref.watch(moviesProvider);
    final city = ref.watch(selectedCityProvider);
    final nearby = ref.watch(nearbyCinemasProvider);
    final genre = ref.watch(selectedGenreFilterProvider);
    final query = ref.watch(movieSearchQueryProvider);
    final isDark = context.isDark;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const LumiereLogo(size: 34, showGlow: false),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'LUMIERE',
                  style: TextStyle(
                    letterSpacing: 3.4,
                    fontSize: 14,
                    color: context.accentGold,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                InkWell(
                  onTap: () => showCityPickerSheet(context, ref),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.location_on_rounded, size: 12, color: context.accentGold),
                      const SizedBox(width: 2),
                      Text(
                        '$city ▾',
                        style: TextStyle(fontSize: 11.5, color: context.mutedText, fontWeight: FontWeight.w500),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(isDark ? Icons.light_mode_outlined : Icons.dark_mode_outlined),
            onPressed: () => ref
                .read(themeModeProvider.notifier)
                .setMode(isDark ? ThemeMode.light : ThemeMode.dark),
          ),
        ],
      ),
      body: moviesAsync.when(
        loading: () => Center(child: CircularProgressIndicator(color: context.accentGold)),
        error: (err, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Unable to load movies: $err', textAlign: TextAlign.center),
          ),
        ),
        data: (allMovies) {
          final filtered = allMovies.where((m) {
            final matchesQuery = query.isEmpty ||
                m.title.toLowerCase().contains(query.toLowerCase()) ||
                m.genres.any((g) => g.toLowerCase().contains(query.toLowerCase())) ||
                m.languages.any((l) => l.toLowerCase().contains(query.toLowerCase()));
            final matchesGenre = genre == 'All' || m.genres.contains(genre);
            return matchesQuery && matchesGenre;
          }).toList();

          final featured = allMovies.where((m) => m.isFeatured).toList();
          final nowShowing = filtered.where((m) => m.status == 'now_showing').toList();
          final trending = filtered.where((m) => m.isTrending).toList();
          final genres = ['All', ...{for (final m in allMovies) ...m.genres}];

          return ListView(
            padding: const EdgeInsets.only(bottom: 120),
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
                child: TextField(
                  onChanged: (v) => ref.read(movieSearchQueryProvider.notifier).state = v,
                  decoration: InputDecoration(
                    hintText: 'Search Avengers, Dune, King, Vrushakarma...',
                    prefixIcon: Icon(Icons.search_rounded, color: context.accentGold),
                  ),
                ),
              ),

              // Featured Hero Carousel
              if (featured.isNotEmpty)
                SizedBox(
                  height: 224,
                  child: PageView.builder(
                    controller: PageController(viewportFraction: 0.88),
                    itemCount: featured.length,
                    itemBuilder: (context, idx) => _FeaturedBanner(
                      movie: featured[idx],
                      onTap: () => context.push('/movie/${featured[idx].id}', extra: featured[idx]),
                    ),
                  ),
                ),

              const SizedBox(height: 16),

              // Genre Chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: genres.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final g = genres[idx];
                    final active = g == genre;
                    return ChoiceChip(
                      label: Text(g, style: TextStyle(fontSize: 12, color: active ? Colors.white : null)),
                      selected: active,
                      selectedColor: AppColors.burgundy,
                      backgroundColor: context.cardBg,
                      side: BorderSide(color: active ? AppColors.gold : context.borderCol),
                      onSelected: (_) => ref.read(selectedGenreFilterProvider.notifier).state = g,
                    );
                  },
                ),
              ),

              const SizedBox(height: 22),

              // Now Showing (Dec 2026 theatrical lineup)
              _SectionHeader(
                title: 'Now Showing',
                subtitle: 'Dec 2026 theatrical releases in $city',
                actionLabel: '3D Hall →',
                onAction: () => context.push('/cinema-3d'),
              ),
              SizedBox(
                height: 274,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: nowShowing.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, idx) => _MoviePosterCard(
                    movie: nowShowing[idx],
                    onTap: () => context.push('/movie/${nowShowing[idx].id}', extra: nowShowing[idx]),
                  ),
                ),
              ),

              if (trending.isNotEmpty) ...[
                const SizedBox(height: 24),
                const _SectionHeader(title: 'Box Office Trending', subtitle: 'Tap any title to enter 3D sofa hall'),
                SizedBox(
                  height: 274,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    itemCount: trending.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (context, idx) => _MoviePosterCard(
                      movie: trending[idx],
                      onTap: () => context.push('/movie/${trending[idx].id}', extra: trending[idx]),
                    ),
                  ),
                ),
              ],

              // Location-Based Nearby Cinemas Strip
              const SizedBox(height: 24),
              _SectionHeader(
                title: 'Theaters in $city',
                subtitle: 'Based on your selected location',
                actionLabel: 'Change City',
                onAction: () => showCityPickerSheet(context, ref),
              ),
              SizedBox(
                height: 112,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: nearby.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 12),
                  itemBuilder: (context, idx) {
                    final c = nearby[idx];
                    return GestureDetector(
                      onTap: () => context.push('/cinema-3d'),
                      child: Container(
                        width: 248,
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: context.cardBg,
                          borderRadius: BorderRadius.circular(AppRadii.md),
                          border: Border.all(color: context.borderCol),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              c.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              c.address,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 11.5, color: context.mutedText),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              c.amenities.take(2).join(' • '),
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w600, color: context.accentGold),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                if (subtitle != null)
                  Text(subtitle!, style: TextStyle(fontSize: 12, color: context.mutedText)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!, style: TextStyle(color: context.accentGold, fontSize: 12, fontWeight: FontWeight.w600)),
            ),
        ],
      ),
    );
  }
}

class _FeaturedBanner extends StatelessWidget {
  const _FeaturedBanner({required this.movie, required this.onTap});
  final Movie movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(right: 12),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.lg),
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.42)),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.network(
              movie.backdropUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Container(color: context.elevBg),
            ),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, AppColors.obsidian.withValues(alpha: 0.92)],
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
                    movie.formats.join(' • ').toUpperCase(),
                    style: const TextStyle(fontSize: 10, letterSpacing: 1.6, color: AppColors.gold, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  Text(movie.title, style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700, color: Colors.white)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 15, color: AppColors.gold),
                      const SizedBox(width: 4),
                      Text(
                        '${movie.rating.toStringAsFixed(1)}  •  ${movie.languages.take(2).join(", ")}',
                        style: const TextStyle(fontSize: 12, color: Colors.white70),
                      ),
                    ],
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

class _MoviePosterCard extends StatelessWidget {
  const _MoviePosterCard({required this.movie, required this.onTap});
  final Movie movie;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 148,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: context.borderCol),
                ),
                child: Image.network(
                  movie.posterUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => ColoredBox(
                    color: context.elevBg,
                    child: Icon(Icons.movie_outlined, color: context.accentGold, size: 36),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(movie.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
            const SizedBox(height: 2),
            Row(
              children: [
                Icon(Icons.star_rounded, size: 13, color: context.accentGold),
                const SizedBox(width: 3),
                Expanded(
                  child: Text(
                    '${movie.rating.toStringAsFixed(1)} • ${movie.genres.first}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: context.mutedText),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
