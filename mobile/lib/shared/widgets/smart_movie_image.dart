import 'package:flutter/material.dart';

/// Renders either bundled local assets (`asset:assets/posters/...`) with zero latency
/// or remote network URLs (`https://...`) with clean loading/error fallback.
class SmartMovieImage extends StatelessWidget {
  const SmartMovieImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
  });

  final String source;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final fallback = ColoredBox(
      color: Theme.of(context).brightness == Brightness.dark
          ? const Color(0xFF1A1A1F)
          : const Color(0xFFF0F0F4),
      child: const Center(
        child: Icon(Icons.movie_outlined, size: 32, color: Colors.grey),
      ),
    );

    if (source.startsWith('asset:')) {
      return Image.asset(
        source.substring(6),
        fit: fit,
        errorBuilder: (_, __, ___) => fallback,
      );
    }

    if (source.isEmpty) return fallback;

    return Image.network(
      source,
      fit: fit,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
