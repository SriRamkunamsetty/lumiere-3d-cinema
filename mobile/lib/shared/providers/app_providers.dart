import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/cinema_models.dart';
import '../services/cinema_repository.dart';

final cinemaRepositoryProvider = Provider<CinemaRepository>((ref) {
  return CinemaRepository();
});

final selectedCityProvider = StateProvider<String>((ref) => 'Mumbai');

final moviesProvider = FutureProvider<List<Movie>>((ref) async {
  return ref.read(cinemaRepositoryProvider).fetchMovies();
});

final movieSearchQueryProvider = StateProvider<String>((ref) => '');
final selectedGenreFilterProvider = StateProvider<String>((ref) => 'All');

final showtimesProvider =
    FutureProvider.family<List<Showtime>, String>((ref, movieId) async {
  final city = ref.watch(selectedCityProvider);
  return ref.read(cinemaRepositoryProvider).fetchShowtimes(movieId, city: city);
});

final userTicketsProvider = FutureProvider<List<BookingTicketRecord>>((ref) async {
  return ref.read(cinemaRepositoryProvider).fetchUserTickets();
});
