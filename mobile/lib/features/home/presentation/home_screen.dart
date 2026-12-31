import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cinema_models.dart';
import '../../../shared/providers/app_providers.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final moviesAsync = ref.watch(moviesProvider);
    final city = ref.watch(selectedCityProvider);
    final genre = ref.watch(selectedGenreFilterProvider);
    final query = ref.watch(movieSearchQueryProvider);
    final repo = ref.read(cinemaRepositoryProvider);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'LUMIERE',
              style: TextStyle(letterSpacing: 4, fontSize: 15, color: AppColors.gold, fontWeight: FontWeight.w700),
            ),
            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 13, color: AppColors.textSecondary),
                const SizedBox(width: 2),
                Text(city, style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'My Tickets',
            icon: const Icon(Icons.confirmation_number_outlined),
            onPressed: () => context.push('/tickets'),
          ),
          IconButton(
            tooltip: repo.currentUser == null ? 'Sign In' : 'Profile',
            icon: const Icon(Icons.person_outline_rounded),
            onPressed: () => context.push(repo.currentUser == null ? '/auth' : '/tickets'),
          ),
        ],
      ),
      body: moviesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.gold)),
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
                m.genres.any((g) => g.toLowerCase().contains(query.toLowerCase()));
            final matchesGenre = genre == 'All' || m.genres.contains(genre);
            return matchesQuery && matchesGenre;
          }).toList();

          final featured = allMovies.where((m) => m.isFeatured).toList();
          final nowShowing = filtered.where((m) => m.status == 'now_showing').toList();
          final upcoming = filtered.where((m) => m.status == 'upcoming').toList();
          final genres = ['All', ...{for (final m in allMovies) ...m.genres}];

          return ListView(
            padding: const EdgeInsets.only(bottom: 32),
            children: [
              if (!repo.isConfigured)
                Container(
                  margin: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceElevated,
                    borderRadius: BorderRadius.circular(AppRadii.sm),
                    border: Border.all(color: AppColors.gold.withValues(alpha: 0.4)),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: AppColors.gold),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Showing sample catalog preview. Tap any movie to preview details or launch the 3D hall.',
                          style: TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                        ),
                      ),
                    ],
                  ),
                ),

              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                child: TextField(
                  onChanged: (v) => ref.read(movieSearchQueryProvider.notifier).state = v,
                  decoration: const InputDecoration(
                    hintText: 'Search movies, genres...',
                    prefixIcon: Icon(Icons.search_rounded, color: AppColors.goldMuted),
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // Featured Hero Carousel
              if (featured.isNotEmpty)
                SizedBox(
                  height: 220,
                  child: PageView.builder(
                    controller: PageController(viewportFraction: 0.88),
                    itemCount: featured.length,
                    itemBuilder: (context, idx) => _FeaturedBanner(
                      movie: featured[idx],
                      onTap: () => context.push('/movie/${featured[idx].id}', extra: featured[idx]),
                    ),
                  ),
                ),

              const SizedBox(height: 18),

              // Genre Chips
              SizedBox(
                height: 36,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  itemCount: genres.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 8),
                  itemBuilder: (context, idx) {
                    final g = genres[idx];
                    final active = g == genre;
                    return ChoiceChip(
                      label: Text(g, style: const TextStyle(fontSize: 12)),
                      selected: active,
                      selectedColor: AppColors.burgundy,
                      backgroundColor: AppColors.surface,
                      side: BorderSide(color: active ? AppColors.gold : AppColors.hairline),
                      onSelected: (_) => ref.read(selectedGenreFilterProvider.notifier).state = g,
                    );
                  },
                ),
              ),

              const SizedBox(height: 22),

              // Now Showing Section
              _SectionHeader(
                title: 'Now Showing',
                subtitle: 'Experience in interactive 3D',
                onAction: () => context.push('/cinema-3d'),
                actionLabel: 'Explore 3D Hall',
              ),
              SizedBox(
                height: 268,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                  itemCount: nowShowing.length,
                  separatorBuilder: (_, __) => const SizedBox(width: 14),
                  itemBuilder: (context, idx) => _MoviePosterCard(
                    movie: nowShowing[idx],
                    onTap: () => context.push('/movie/${nowShowing[idx].id}', extra: nowShowing[idx]),
                  ),
                ),
              ),

              if (upcoming.isNotEmpty) ...[
                const SizedBox(height: 24),
                const _SectionHeader(title: 'Coming Soon', subtitle: 'Reserve premieres early'),
                SizedBox(
                  height: 268,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
                    itemCount: upcoming.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 14),
                    itemBuilder: (context, idx) => _MoviePosterCard(
                      movie: upcoming[idx],
                      onTap: () => context.push('/movie/${upcoming[idx].id}', extra: upcoming[idx]),
                    ),
                  ),
                ),
              ],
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
      padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.headlineSmall),
                if (subtitle != null)
                  Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.textTertiary)),
              ],
            ),
          ),
          if (actionLabel != null && onAction != null)
            TextButton(
              onPressed: onAction,
              child: Text(actionLabel!, style: const TextStyle(color: AppColors.gold, fontSize: 12)),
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
          border: Border.all(color: AppColors.gold.withValues(alpha: 0.35)),
        ),
        child: Stack(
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
                    Colors.transparent,
                    AppColors.obsidian.withValues(alpha: 0.92),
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
                    movie.formats.join(' • ').toUpperCase(),
                    style: const TextStyle(fontSize: 10, letterSpacing: 1.6, color: AppColors.gold, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(movie.title, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded, size: 15, color: AppColors.gold),
                      const SizedBox(width: 4),
                      Text('${movie.rating.toStringAsFixed(1)}  •  ${movie.formattedDuration}',
                          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary)),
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
        width: 146,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Container(
                width: double.infinity,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadii.md),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: Image.network(
                  movie.posterUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => const ColoredBox(
                    color: AppColors.surfaceElevated,
                    child: Icon(Icons.movie_outlined, color: AppColors.goldMuted, size: 36),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              movie.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
            ),
            const SizedBox(height: 2),
            Row(
              children: [
                const Icon(Icons.star_rounded, size: 13, color: AppColors.gold),
                const SizedBox(width: 3),
                Text(
                  '${movie.rating.toStringAsFixed(1)} • ${movie.genres.first}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11.5, color: AppColors.textSecondary),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
